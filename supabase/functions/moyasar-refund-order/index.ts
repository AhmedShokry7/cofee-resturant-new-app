import {
  amountInMinorUnits,
  getUserFromRequest,
  moyasarApiRequest,
  serviceFetch,
  userRpc,
} from "../_shared/moyasar.ts";

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status,
  headers: { "Content-Type": "application/json" },
});

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  let stage = "prepare";
  try {
    const user = await getUserFromRequest(req);
    if (!user) return json({ error: "unauthorized" }, 401);
    const {
      order_id: orderId,
      reason,
      refund_method: refundMethod,
    } = await req.json();
    if (typeof orderId !== "string") return json({ error: "invalid_order" }, 400);
    if (refundMethod !== "counter" && refundMethod !== "moyasar") {
      return json({ error: "invalid_refund_method" }, 400);
    }

    // This authenticated RPC checks staff permission, branch access, current
    // order state, and returns only the captured Moyasar charge to refund.
    const payment = await userRpc(req, "admin_prepare_order_refund", { p_order_id: orderId });
    const expectedMethod = payment.provider === "pos_counter" ? "counter"
      : payment.provider === "moyasar" ? "moyasar"
      : null;
    if (refundMethod !== expectedMethod) {
      return json({ error: "refund_method_mismatch" }, 409);
    }
    const amount = Number(payment.amount);
    const currency = String(payment.currency_code).toUpperCase();
    if (amount <= 0) {
      stage = "cancel_after_refund";
      await userRpc(req, "cancel_order", { p_order_id: orderId, p_reason: "Cancelled after Moyasar refund" });
      return json({ ok: true, status: "cancelled", already_refunded: true });
    }
    if (refundMethod === "counter") {
      // The admin confirmation is the staff attestation that cash/card-at-POS
      // was returned in person. Keep this out of Moyasar's provider API.
      stage = "counter_refund_record";
      await serviceFetch("/rpc/admin_complete_pos_counter_refund", {
        method: "POST",
        body: JSON.stringify({
          p_order_id: orderId,
          p_transaction_id: payment.transaction_id,
          p_amount: amount,
          p_reason: typeof reason === "string" && reason.trim()
            ? reason.trim().slice(0, 500)
            : "Staff confirmed in-person POS refund",
          p_idempotency_key: `admin-cancel-${orderId}`,
          p_staff_user_id: user.id,
        }),
      });
      stage = "cancel_after_refund";
      await userRpc(req, "cancel_order", {
        p_order_id: orderId,
        p_reason: "Cancelled after staff-confirmed POS refund",
      });
      return json({ ok: true, status: "cancelled", provider: "pos_counter" });
    }
    stage = "refund_reservation";
    const refund = await serviceFetch("/rpc/claim_payment_refund", {
      method: "POST",
      body: JSON.stringify({
        p_transaction_id: payment.transaction_id,
        p_amount: amount,
        p_reason: typeof reason === "string" && reason.trim() ? reason.trim().slice(0, 500) : "Staff cancelled order",
        p_idempotency_key: `admin-cancel-${orderId}`,
        p_staff_user_id: user.id,
      }),
    });
    if (refund.status === "succeeded") {
      stage = "cancel_after_refund";
      await userRpc(req, "cancel_order", { p_order_id: orderId, p_reason: "Cancelled after Moyasar refund" });
      return json({ ok: true, status: "cancelled", refund_id: refund.refund_id });
    }
    if (refund.status !== "pending") return json({ error: "refund_not_pending" }, 409);

    let providerResult: any;
    try {
      providerResult = await moyasarApiRequest(
        `payments/${encodeURIComponent(String(payment.provider_reference))}/refund`,
        { method: "POST", body: JSON.stringify({ amount: amountInMinorUnits(amount, currency) }) },
      );
    } catch (_) {
      // A timeout can mean Moyasar accepted the refund but the response was
      // lost. Mark it unknown and block retries until reconciliation.
      stage = "provider_refund_record";
      await serviceFetch("/rpc/complete_payment_refund", {
        method: "POST",
        body: JSON.stringify({ p_refund_id: refund.refund_id, p_status: "unknown", p_confirmed_amount: null, p_provider_refund_id: null, p_provider_metadata: { source: "moyasar_timeout_or_error" } }),
      });
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    const confirmedMinor = Number(providerResult?.refunded ?? 0);
    const confirmed = confirmedMinor / amountInMinorUnits(1, currency);
    if (confirmed !== amount) {
      stage = "provider_refund_record";
      await serviceFetch("/rpc/complete_payment_refund", {
        method: "POST",
        body: JSON.stringify({ p_refund_id: refund.refund_id, p_status: "unknown", p_confirmed_amount: null, p_provider_refund_id: String(providerResult?.id ?? ""), p_provider_metadata: { status: providerResult?.status ?? null } }),
      });
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    stage = "provider_refund_record";
    await serviceFetch("/rpc/complete_payment_refund", {
      method: "POST",
      body: JSON.stringify({ p_refund_id: refund.refund_id, p_status: "succeeded", p_confirmed_amount: amount, p_provider_refund_id: String(providerResult?.id ?? ""), p_provider_metadata: { status: providerResult?.status ?? null } }),
    });
    stage = "cancel_after_refund";
    await userRpc(req, "cancel_order", { p_order_id: orderId, p_reason: "Cancelled after Moyasar refund" });
    return json({ ok: true, status: "cancelled", refund_id: refund.refund_id });
  } catch (error) {
    // Provider/database exceptions may contain payment or customer details.
    // Keep only the operation stage in logs; callers receive stable codes.
    console.error("Moyasar order refund failed", stage);
    const errorCode = stage === "prepare"
      ? "refund_setup_failed"
      : stage === "counter_refund_record"
      ? "counter_refund_record_failed"
      : stage === "refund_reservation"
      ? "refund_reservation_failed"
      : stage === "provider_refund_record"
      ? "provider_refund_record_failed"
      : stage === "cancel_after_refund"
      ? "refund_recorded_cancel_failed"
      : "provider_refund_record_failed";
    return json({ error: errorCode }, 409);
  }
});
