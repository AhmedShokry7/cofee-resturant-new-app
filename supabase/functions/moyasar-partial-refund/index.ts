import {
  amountInMinorUnits,
  getUserFromRequest,
  moyasarApiRequest,
  moyasarRequest,
  serviceFetch,
  userRpc,
} from "../_shared/moyasar.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...cors, "Content-Type": "application/json" },
});

export async function handleRequest(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  const user = await getUserFromRequest(req);
  if (!user) return json({ error: "unauthorized" }, 401);
  let stage = "prepare";
  try {
    const body = await req.json();
    const orderId = body.order_id;
    const transactionId = body.transaction_id;
    const amountMinor = body.amount_minor;
    const requestId = body.request_id;
    const isSubscriptionRefund = typeof transactionId === "string";
    const targetId = isSubscriptionRefund ? transactionId : orderId;
    if ((isSubscriptionRefund && typeof orderId === "string") ||
        typeof targetId !== "string" ||
        !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(targetId) ||
        !Number.isSafeInteger(amountMinor) || amountMinor < 1 ||
        typeof requestId !== "string" ||
        !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(requestId)) {
      return json({ error: "invalid_partial_refund" }, 400);
    }
    const payment = isSubscriptionRefund
      ? await userRpc(req, "admin_prepare_subscription_refund", {
        p_transaction_id: transactionId,
      })
      : await userRpc(req, "admin_prepare_moyasar_partial_refund", {
        p_order_id: orderId,
      });
    const currency = String(payment.currency_code ?? "").toUpperCase();
    if (currency !== "SAR") return json({ error: "unsupported_currency" }, 409);
    const totalMinor = amountInMinorUnits(Number(payment.transaction_amount), currency);
    const priorMinor = amountInMinorUnits(Number(payment.prior_refunded), currency);
    const remainingMinor = amountInMinorUnits(Number(payment.remaining_amount), currency);
    if (amountMinor > remainingMinor || priorMinor + remainingMinor !== totalMinor) {
      return json({ error: "invalid_partial_refund" }, 400);
    }
    stage = "refund_reservation";
    const refund = await serviceFetch("/rpc/claim_payment_refund", {
      method: "POST",
      body: JSON.stringify({
        p_transaction_id: payment.transaction_id,
        p_amount: amountMinor / 100,
        p_reason: typeof body.reason === "string" && body.reason.trim()
          ? body.reason.trim().slice(0, 500) : "Staff partial refund",
        p_idempotency_key: `admin-partial-${requestId}`,
        p_staff_user_id: user.id,
      }),
    });
    await serviceFetch("/rpc/identify_moyasar_refund", {
      method: "POST", body: JSON.stringify({ p_refund_id: refund.refund_id }),
    });
    if (refund.status === "succeeded") {
      const creditNote = isSubscriptionRefund
        ? await serviceFetch("/rpc/record_subscription_refund_credit_note", {
          method: "POST", body: JSON.stringify({ p_refund_id: refund.refund_id }),
        })
        : null;
      return json({ status: "refunded", refund_id: refund.refund_id, credit_note: creditNote });
    }
    if (refund.status !== "pending") return json({ error: "refund_confirmation_pending" }, 409);
    stage = "provider_refund";
    let provider: any;
    try {
      provider = await moyasarRequest(String(payment.provider_reference), AbortSignal.timeout(5000));
    } catch {
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    if (String(provider?.id ?? "") !== String(payment.provider_reference) ||
        String(provider?.currency ?? "").toUpperCase() !== currency ||
        Number(provider?.amount) !== totalMinor ||
        !["paid", "captured", "refunded"].includes(String(provider?.status ?? ""))) {
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    const refundedMinor = provider.refunded;
    if (!Number.isSafeInteger(refundedMinor)) return json({ error: "refund_confirmation_pending" }, 409);
    const expectedMinor = priorMinor + amountMinor;
    if (refundedMinor === expectedMinor && (refund.reused !== true ||
        await serviceFetch("/rpc/moyasar_refund_was_dispatched", {
          method: "POST", body: JSON.stringify({ p_refund_id: refund.refund_id }),
        }) !== true)) {
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    if (refundedMinor !== priorMinor && refundedMinor !== expectedMinor) {
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    if (refundedMinor === priorMinor && refund.reused === true) {
      return json({ error: "refund_confirmation_pending" }, 409);
    }
    let result: any = provider;
    if (refundedMinor === priorMinor) {
      await serviceFetch("/rpc/mark_moyasar_refund_dispatched", {
        method: "POST", body: JSON.stringify({ p_refund_id: refund.refund_id }),
      });
      try {
        result = await moyasarApiRequest(
          `payments/${encodeURIComponent(String(payment.provider_reference))}/refund`,
          { method: "POST", body: JSON.stringify({ amount: amountMinor }),
            signal: AbortSignal.timeout(15000) },
        );
      } catch {
        await serviceFetch("/rpc/complete_payment_refund", {
          method: "POST",
          body: JSON.stringify({ p_refund_id: refund.refund_id, p_status: "unknown",
            p_confirmed_amount: null, p_provider_refund_id: null,
            p_provider_metadata: { source: "partial_refund_unknown", request_started: true } }),
        });
        return json({ error: "refund_confirmation_pending" }, 409);
      }
      if (String(result?.id ?? "") !== String(payment.provider_reference) ||
          result?.currency !== currency || result?.amount !== totalMinor ||
          !["paid", "captured", "refunded"].includes(result?.status) ||
          result?.refunded !== expectedMinor) {
        await serviceFetch("/rpc/complete_payment_refund", {
          method: "POST",
          body: JSON.stringify({ p_refund_id: refund.refund_id, p_status: "unknown",
            p_confirmed_amount: null, p_provider_refund_id: null,
            p_provider_metadata: { source: "partial_refund_response_mismatch", request_started: true } }),
        });
        return json({ error: "refund_confirmation_pending" }, 409);
      }
    }
    stage = "refund_record";
    const completion = await serviceFetch("/rpc/complete_payment_refund", {
      method: "POST",
      body: JSON.stringify({
        p_refund_id: refund.refund_id, p_status: "succeeded",
        p_confirmed_amount: amountMinor / 100,
        p_provider_refund_id: result?.source?.refund_reference ?? null,
        p_provider_metadata: { source: refundedMinor === expectedMinor
          ? "partial_refund_recovered" : "partial_refund_post" },
      }),
    });
    const creditNote = isSubscriptionRefund
      ? await serviceFetch("/rpc/record_subscription_refund_credit_note", {
        method: "POST", body: JSON.stringify({ p_refund_id: refund.refund_id }),
      })
      : null;
    return json({
      status: completion?.fully_refunded === true ? "refunded" : "partially_refunded",
      refund_id: refund.refund_id,
      credit_note: creditNote,
    });
  } catch {
    console.error("Moyasar partial refund failed", stage);
    return json({ error: "refund_confirmation_pending" }, 409);
  }
}

if (import.meta.main) Deno.serve(handleRequest);
