import {
  amountInMinorUnits,
  assertPaidCheckout,
  providerRefunded,
  targetStatus,
  env,
  MoyasarApiError,
  moyasarApiRequest,
  moyasarRequest,
  serviceFetch,
} from "../_shared/moyasar.ts";
import {
  intentStatusUpdatePath,
  monotonicPaymentStatus,
  paymentMatchesTransaction,
} from "../moyasar-verify-payment/index.ts";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

function safeEqual(left: string, right: string): boolean {
  let difference = left.length ^ right.length;
  const length = Math.max(left.length, right.length);
  for (let index = 0; index < length; index++) {
    difference |= (left.charCodeAt(index) || 0) ^
      (right.charCodeAt(index) || 0);
  }
  return difference === 0;
}

export async function handleRequest(req: Request): Promise<Response> {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  let event: any;
  try {
    event = await req.json();
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }

  const expectedToken = env("MOYASAR_WEBHOOK_SECRET_TOKEN");
  if (
    typeof event?.secret_token !== "string" ||
    !safeEqual(event.secret_token, expectedToken)
  ) return json({ error: "Unauthorized" }, 401);

  const mode = env("MOYASAR_MODE");
  if (event.type !== "webhook_verification" &&
      (typeof event?.live !== "boolean" || event.live !== (mode === "production"))) {
    return json({ error: "Wrong payment environment" }, 403);
  }
  // Provider setup verification contains a one-time verification code and is
  // not a payment event; never persist metadata derived from that request.
  if (event.type === "webhook_verification") {
    return await processAuthenticatedEvent(event, mode);
  }
  const paymentId = typeof event?.data?.id === "string" &&
      /^[0-9a-f-]{36}$/i.test(event.data.id) ? event.data.id : null;
  const eventType = typeof event?.type === "string" &&
      /^[a-zA-Z0-9_:-]{1,100}$/.test(event.type) ? event.type : "unknown";
  const rawId = typeof event?.id === "string" && event.id.length <= 160 &&
      /^[a-zA-Z0-9._:-]+$/.test(event.id)
    ? event.id
    : `${eventType}:${paymentId ?? "none"}:${String(event?.created_at ?? "")}`;
  const eventId = rawId.length <= 160 ? rawId : `sha256:${await crypto.subtle.digest(
    "SHA-256", new TextEncoder().encode(rawId),
  ).then((value) => [...new Uint8Array(value)].map((byte) => byte.toString(16).padStart(2, "0")).join(""))}`;
  const receipt = await serviceFetch("/rpc/record_moyasar_webhook_receipt", {
    method: "POST",
    body: JSON.stringify({ p_environment: mode, p_event_id: eventId,
      p_event_type: eventType, p_payment_reference: paymentId }),
  }).catch(() => null);
  const receiptId = typeof receipt?.id === "number" ? receipt.id : null;
  if (receiptId == null) return json({ error: "Webhook receipt unavailable" }, 503);
  if (receipt.duplicate === true && receipt.already_complete === true) {
    return json({ received: true, duplicate: true });
  }
  if (receipt.in_progress === true) {
    return new Response(JSON.stringify({ error: "Webhook event is already processing" }), {
      status: 503,
      headers: { "Content-Type": "application/json", "Retry-After": "15" },
    });
  }
  const claimToken = typeof receipt.claim_token === "string" ? receipt.claim_token : null;
  if (!claimToken) return json({ error: "Webhook claim unavailable" }, 503);
  const startedAt = Date.now();
  let response: Response;
  let caughtFailure: string | null = null;
  try {
    response = await processAuthenticatedEvent(event, mode, eventId);
  } catch (error) {
    caughtFailure = error instanceof MoyasarApiError ? "provider_unavailable"
      : error instanceof Error && error.message.startsWith("Supabase")
      ? "storage_unavailable" : "processing_error";
    response = json({ error: "Webhook processing unavailable" }, 503);
  }
  const body = await response.clone().json().catch(() => ({}));
  const outcome = response.status >= 500 ? "failed" : response.status >= 400
    ? "rejected" : body?.ignored ? "ignored" : "processed";
  const failureClass = body?.rejected === "payment_mismatch"
    ? "payment_mismatch"
    : outcome === "failed" ? caughtFailure ?? "processing_error" : null;
  const reconciliationStatus = eventType === "webhook_verification" || body?.ignored
    ? "not_required"
    : body?.rejected === "payment_mismatch"
    ? "discrepancy"
    : typeof body?.status === "string" && body.status !== "refund_confirmation_pending"
    ? "verified"
    : outcome === "failed" ? "unknown" : "pending";
  const finished = await serviceFetch("/rpc/finish_moyasar_webhook_receipt_v2", {
    method: "POST",
    body: JSON.stringify({ p_id: receiptId, p_claim_token: claimToken, p_outcome: outcome,
      p_failure_class: failureClass, p_reconciliation_status: reconciliationStatus,
      p_processing_ms: Math.max(0, Date.now() - startedAt) }),
  }).then(() => true).catch(() => false);
  return finished ? response : json({ error: "Webhook processing acknowledgement unavailable" }, 503);
}

async function processAuthenticatedEvent(event: any, mode: string, eventId?: string): Promise<Response> {

  if (event.type === "webhook_verification") {
    const webhookId = String(event?.data?.webhook_id ?? "");
    const code = String(event?.data?.verification_code ?? "");
    if (!/^[0-9a-f-]{36}$/i.test(webhookId) || !/^\d{6}$/.test(code)) {
      return json({ error: "Invalid verification event" }, 400);
    }
    try {
      await moyasarApiRequest(
        `webhooks/${encodeURIComponent(webhookId)}/verify`,
        {
          method: "POST",
          body: JSON.stringify({ code }),
        },
      );
      return json({ received: true, verification: true });
    } catch {
      return json({ error: "Webhook verification failed" }, 502);
    }
  }
  if (
    typeof event?.live !== "boolean" || event.live !== (mode === "production")
  ) {
    return json({ error: "Wrong payment environment" }, 403);
  }
  if (!String(event?.type ?? "").startsWith("payment_")) {
    return json({ received: true, ignored: true });
  }

  const paymentId = String(event?.data?.id ?? "").trim();
  if (!/^[0-9a-f-]{36}$/i.test(paymentId)) {
    return json({ received: true, ignored: true });
  }
  const intents = await serviceFetch(
    `/moyasar_checkout_intents?select=payment_id,user_id,amount,currency_code,status,order_id&payment_id=eq.${
      encodeURIComponent(paymentId)
    }&limit=1`,
  );
  const intent: any = Array.isArray(intents) ? intents[0] : null;
  const rows = intent ? [] : await serviceFetch(
    `/payment_transactions?select=id,order_id,subscription_id,status,amount,currency_code,provider_reference&provider=eq.moyasar&provider_reference=eq.${
      encodeURIComponent(paymentId)
    }&limit=1`,
  );
  const tx = Array.isArray(rows) ? rows[0] : null;
  if (!intent && !tx) return json({ received: true, ignored: true });
  if (intent?.status === "refunded" || tx?.status === "refunded") {
    return json({ received: true, ignored: true, status: "refunded" });
  }

  // The notification is only a prompt to reconcile. Confirm the payment with
  // Moyasar directly and bind it to the server-priced internal transaction.
  const payment = await moyasarRequest(paymentId);
  if (!paymentMatchesTransaction(payment, intent ?? tx, paymentId)) {
    return json({ received: true, rejected: "payment_mismatch" }, 409);
  }
  if (intent?.status === "refunding") {
    const expectedRefundMinor = amountInMinorUnits(
      intent.amount,
      String(intent.currency_code ?? ""),
    );
    if (
      expectedRefundMinor > 0 &&
      payment?.refunded === expectedRefundMinor
    ) {
      await serviceFetch("/rpc/complete_moyasar_checkout_refund", {
        method: "POST",
        body: JSON.stringify({ p_payment_id: paymentId }),
      });
      return json({ received: true, status: "refunded" });
    }
    return json({ received: true, status: "refund_confirmation_pending" });
  }
  const priorStatus = intent
    ? intent.status === "finalized" ? "captured" : intent.status
    : tx.status;
  const status = monotonicPaymentStatus(priorStatus, payment.status);
  const verified = status === "captured";
  const refund = providerRefunded(payment);
  if (!refund && verified && !["paid", "captured"].includes(payment.status)) {
    return json({ error: "Provider confirmation pending" }, 503);
  }
  if (intent && !refund) {
    if (intent.status !== "finalized") {
      await serviceFetch(
        intentStatusUpdatePath(paymentId, status),
        {
          method: "PATCH",
          body: JSON.stringify({
            status,
            updated_at: new Date().toISOString(),
          }),
        },
      );
    }
    if (verified) {
      const order = await serviceFetch("/rpc/finalize_moyasar_checkout", {
        method: "POST",
        body: JSON.stringify({
          p_payment_id: paymentId,
          p_user_id: intent.user_id,
        }),
      });
      assertPaidCheckout(order, intent);
    }
  } else if (!refund) {
    const providerStatus = targetStatus(payment.status);
    if (!providerStatus) return json({ error: "Payment state unknown" }, 503);
    const target = await serviceFetch("/rpc/finalize_moyasar_target_attempt", {
      method: "POST",
      body: JSON.stringify({
        p_payment_id: paymentId,
        p_provider_status: providerStatus,
      }),
    });
    if (verified && (target?.status !== "captured" ||
        (target.order_id ?? null) !== (tx.order_id ?? null) ||
        (target.subscription_id ?? null) !== (tx.subscription_id ?? null))) {
      return json({ error: "Payment target confirmation pending" }, 503);
    }
  }
  // Moyasar also reports a partially refunded payment as `refunded`.
  // The refund ledger and scheduled reconciliation own that transition;
  // re-running target capture here would reject a valid refund webhook.
  // Persist only a small allowlist. The provider payload can contain a saved
  // token and is deliberately never written to the event table.
  try {
    await serviceFetch("/payment_events", {
      method: "POST",
      body: JSON.stringify({
        provider: "moyasar",
        event_id: eventId,
        charge_id: paymentId,
        payload: {
          type: event.type,
          payment_id: paymentId,
          status: payment.status,
          amount: payment.amount,
          currency: payment.currency,
        },
      }),
    });
  } catch (error) {
    if (!String(error).includes("23505")) throw error;
  }
  return json({ received: true, status: payment.status });
}

if (import.meta.main) Deno.serve(handleRequest);
