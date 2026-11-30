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
  try {
    const user = await getUserFromRequest(req);
    if (!user) return json({ error: "unauthorized" }, 401);
    const { order_id: orderId, reason } = await req.json();
    if (typeof orderId !== "string") return json({ error: "invalid_order" }, 400);

    // This authenticated RPC checks staff permission, branch access, current
    // order state, and returns only the captured Moyasar charge to refund.
    const payment = await userRpc(req, "admin_prepare_order_refund", { p_order_id: orderId });
    const amount = Number(payment.amount);
    const currency = String(payment.currency_code).toUpperCase();
    if (amount <= 0) {
      await userRpc(req, "cancel_order", { p_order_id: orderId, p_reason: "Cancelled after Moyasar refund" });
      return json({ ok: true, status: "cancelled", already_refunded: true });
    }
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
      await serviceFetch("/rpc/complete_payment_refund", {
        method: "POST",
        body: JSON.stringify({ p_refund_id: refund.refund_id, p_status: "unknown", p_confirmed_amount: null, p_provider_refund_id: null, p_provider_metadata: { source: "moyasar_timeout_or_error" } }),
      });
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    const confirmedMinor = Number(providerResult?.refunded ?? 0);
    const confirmed = confirmedMinor / amountInMinorUnits(1, currency);
    if (confirmed !== amount) {
      await serviceFetch("/rpc/complete_payment_refund", {
        method: "POST",
        body: JSON.stringify({ p_refund_id: refund.refund_id, p_status: "unknown", p_confirmed_amount: null, p_provider_refund_id: String(providerResult?.id ?? ""), p_provider_metadata: { status: providerResult?.status ?? null } }),
      });
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    await serviceFetch("/rpc/complete_payment_refund", {
      method: "POST",
      body: JSON.stringify({ p_refund_id: refund.refund_id, p_status: "succeeded", p_confirmed_amount: amount, p_provider_refund_id: String(providerResult?.id ?? ""), p_provider_metadata: { status: providerResult?.status ?? null } }),
    });
    await userRpc(req, "cancel_order", { p_order_id: orderId, p_reason: "Cancelled after Moyasar refund" });
    return json({ ok: true, status: "cancelled", refund_id: refund.refund_id });
  } catch (error) {
    console.error("Moyasar order refund failed", error instanceof Error ? error.message : "unknown error");
    return json({ error: "refund_or_cancellation_failed" }, 400);
  }
});
