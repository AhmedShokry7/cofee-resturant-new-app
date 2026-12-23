import {
  amountInMinorUnits,
  getUserFromRequest,
  moyasarApiRequest,
  moyasarRequest,
  serviceFetch,
  UserRpcError,
  userRpc,
} from "../_shared/moyasar.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status,
  headers: { ...cors, "Content-Type": "application/json" },
});

export async function handleRequest(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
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
    let payment: any;
    try {
      payment = await userRpc(req, "admin_prepare_order_refund", {
        p_order_id: orderId,
      });
    } catch (error) {
      if (error instanceof UserRpcError &&
          error.functionName === "admin_prepare_order_refund" &&
          error.code === "23514") {
        return json({ error: "refund_not_eligible" }, 409);
      }
      throw error;
    }
    if (payment?.already_refunded === true) {
      return json({
        ok: true,
        status: "cancelled",
        refund_id: payment.refund_id,
        already_refunded: true,
      });
    }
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
    await serviceFetch("/rpc/identify_moyasar_refund", {
      method: "POST",
      body: JSON.stringify({ p_refund_id: refund.refund_id }),
    });
    if (refund.status === "succeeded") {
      stage = "cancel_after_refund";
      await serviceFetch("/rpc/finalize_moyasar_refunded_order", {
        method: "POST", body: JSON.stringify({ p_refund_id: refund.refund_id }),
      });
      return json({ ok: true, status: "cancelled", refund_id: refund.refund_id });
    }
    if (refund.status !== "pending") return json({ error: "refund_not_pending" }, 409);

    const requestedMinor = amountInMinorUnits(amount, currency);
    let providerBefore: any;
    try {
      providerBefore = await moyasarRequest(String(payment.provider_reference));
    } catch {
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    const totalMinor = providerBefore?.amount;
    const alreadyRefundedMinor = providerBefore?.refunded;
    if (String(providerBefore?.id ?? "") !== String(payment.provider_reference) ||
        String(providerBefore?.currency ?? "").toUpperCase() !== currency ||
        !Number.isSafeInteger(totalMinor) || totalMinor < requestedMinor ||
        !["paid", "captured", "refunded"].includes(providerBefore?.status) ||
        !Number.isSafeInteger(alreadyRefundedMinor) || alreadyRefundedMinor < 0) {
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    // This endpoint cancels the entire remaining paid order. The provider's
    // refunded field is cumulative, so compare it with the original payment
    // amount. A duplicate invocation after a lost response only confirms.
    if (alreadyRefundedMinor === totalMinor) {
      if (refund.reused !== true || await serviceFetch("/rpc/moyasar_refund_was_dispatched", {
        method: "POST", body: JSON.stringify({ p_refund_id: refund.refund_id }),
      }) !== true) return json({ error: "refund_confirmation_pending" }, 409);
      await serviceFetch("/rpc/complete_payment_refund", {
        method: "POST",
        body: JSON.stringify({ p_refund_id: refund.refund_id, p_status: "succeeded",
          p_confirmed_amount: amount, p_provider_refund_id: null,
          p_provider_metadata: { source: "moyasar_recovered_before_retry" } }),
      });
      await serviceFetch("/rpc/finalize_moyasar_refunded_order", {
        method: "POST", body: JSON.stringify({ p_refund_id: refund.refund_id }),
      });
      return json({ ok: true, status: "cancelled", refund_id: refund.refund_id });
    }
    if (refund.reused === true) {
      // The first request may still be inside Moyasar. Never send the same
      // refund again merely because its response or our process disappeared.
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    if (alreadyRefundedMinor + requestedMinor !== totalMinor) {
      return json({ error: "refund_confirmation_pending" }, 409);
    }

    await serviceFetch("/rpc/mark_moyasar_refund_dispatched", {
      method: "POST", body: JSON.stringify({ p_refund_id: refund.refund_id }),
    });
    let providerResult: any;
    try {
      providerResult = await moyasarApiRequest(
        `payments/${encodeURIComponent(String(payment.provider_reference))}/refund`,
        { method: "POST", body: JSON.stringify({ amount: requestedMinor }) },
      );
    } catch (_) {
      // A timeout can mean Moyasar accepted the refund but the response was
      // lost. Mark it unknown and block retries until reconciliation.
      stage = "provider_refund_record";
      await serviceFetch("/rpc/complete_payment_refund", {
        method: "POST",
        body: JSON.stringify({ p_refund_id: refund.refund_id, p_status: "unknown", p_confirmed_amount: null, p_provider_refund_id: null, p_provider_metadata: { source: "moyasar_timeout_or_error", request_started: true } }),
      });
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    const confirmedMinor = providerResult?.refunded;
    if (String(providerResult?.id ?? "") !== String(payment.provider_reference) ||
        providerResult?.currency !== currency || providerResult?.amount !== totalMinor ||
        !["paid", "captured", "refunded"].includes(providerResult?.status) ||
        confirmedMinor !== totalMinor) {
      stage = "provider_refund_record";
      await serviceFetch("/rpc/complete_payment_refund", {
        method: "POST",
        body: JSON.stringify({ p_refund_id: refund.refund_id, p_status: "unknown", p_confirmed_amount: null, p_provider_refund_id: null, p_provider_metadata: { status: providerResult?.status ?? null, request_started: true } }),
      });
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    stage = "provider_refund_record";
    await serviceFetch("/rpc/complete_payment_refund", {
      method: "POST",
      body: JSON.stringify({ p_refund_id: refund.refund_id, p_status: "succeeded", p_confirmed_amount: amount, p_provider_refund_id: providerResult?.source?.refund_reference ?? null, p_provider_metadata: { status: providerResult?.status ?? null } }),
    });
    stage = "cancel_after_refund";
    await serviceFetch("/rpc/finalize_moyasar_refunded_order", {
      method: "POST", body: JSON.stringify({ p_refund_id: refund.refund_id }),
    });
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
}

if (import.meta.main) Deno.serve(handleRequest);
