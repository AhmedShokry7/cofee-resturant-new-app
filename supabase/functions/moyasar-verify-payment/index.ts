import {
  amountInMinorUnits,
  assertPaidCheckout,
  isTerminalFailure,
  providerRefunded,
  targetStatus,
  getUserFromRequest,
  moyasarApiRequest,
  MoyasarApiError,
  moyasarRequest,
  serviceFetch,
  userRpc,
} from "../_shared/moyasar.ts";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export function normalizedStatus(
  status: unknown,
): "captured" | "failed" | "pending" {
  if (status === "paid" || status === "captured") return "captured";
  if (isTerminalFailure(status)) {
    return "failed";
  }
  return "pending";
}

export function monotonicPaymentStatus(
  priorStatus: unknown,
  nextStatus: unknown,
): "captured" | "failed" | "pending" {
  const current = normalizedStatus(nextStatus);
  const prior = normalizedStatus(priorStatus);
  if (prior === "captured") return "captured";
  if (prior === "failed" && current === "pending") return "failed";
  return current;
}

export function intentStatusUpdatePath(
  paymentId: string,
  nextStatus: "captured" | "failed" | "pending",
): string {
  // Pending responses may update only pending rows. Failed and captured
  // responses may advance pending/failed rows, never captured/finalized rows.
  const allowedCurrentStatus = nextStatus === "pending"
    ? "(pending)"
    : "(pending,failed)";
  return `/moyasar_checkout_intents?payment_id=eq.${
    encodeURIComponent(paymentId)
  }` +
    `&status=in.${allowedCurrentStatus}`;
}

export function paymentMatchesTransaction(
  payment: any,
  transaction: any,
  paymentId: string,
): boolean {
  const currency = String(transaction?.currency_code ?? "").toUpperCase();
  const expected = amountInMinorUnits(transaction?.amount, currency);
  return expected > 0 && paymentId.length > 0 && payment?.id === paymentId &&
    payment.amount === expected &&
    String(payment?.currency ?? "").toUpperCase() === currency;
}

export const UNATTEMPTED_CHECKOUT_GRACE_MS = 5 * 60 * 1000;

export function isExpiredUnsubmittedCheckoutIntent(
  intent: unknown,
  nowMs = Date.now(),
): boolean {
  if (!intent || typeof intent !== "object" || Array.isArray(intent)) return false;
  const value = intent as Record<string, unknown>;
  if (value.status !== "pending" || value.order_id != null) return false;
  const createdAt = typeof value.created_at === "string"
    ? Date.parse(value.created_at)
    : Number.NaN;
  return Number.isFinite(createdAt) && createdAt <= nowMs &&
    nowMs - createdAt >= UNATTEMPTED_CHECKOUT_GRACE_MS;
}

/// Retires only an old, still-pending checkout reservation that the provider
/// explicitly reports as missing. A timeout or any other provider error keeps
/// the attempt unresolved. Existing transactions and linked orders also keep
/// the attempt untouched.
export async function expireUnsubmittedCheckoutIntent(
  paymentId: string,
  now = new Date(),
): Promise<boolean> {
  const encodedId = encodeURIComponent(paymentId);
  const rows = await serviceFetch(
    `/moyasar_checkout_intents?select=payment_id,status,created_at,order_id&payment_id=eq.${encodedId}&limit=1`,
  );
  const intent = Array.isArray(rows) ? rows[0] : null;
  if (!isExpiredUnsubmittedCheckoutIntent(intent, now.getTime())) return false;

  const transactions = await serviceFetch(
    `/payment_transactions?select=id&provider=eq.moyasar&provider_reference=eq.${encodedId}&limit=1`,
  );
  if (!Array.isArray(transactions) || transactions.length !== 0) return false;

  const timestamp = now.toISOString();
  const updated = await serviceFetch(
    `/moyasar_checkout_intents?payment_id=eq.${encodedId}&status=eq.pending&order_id=is.null`,
    {
      method: "PATCH",
      headers: { Prefer: "return=representation" },
      body: JSON.stringify({
        status: "failed",
        updated_at: timestamp,
        last_reconciled_at: timestamp,
      }),
    },
  );
  if (!Array.isArray(updated) || updated.length === 0) return false;

  await serviceFetch(
    `/moyasar_reconciliation_issues?payment_id=eq.${encodedId}&kind=eq.provider_unavailable&resolved_at=is.null`,
    {
      method: "PATCH",
      body: JSON.stringify({ resolved_at: timestamp }),
    },
  );
  return true;
}

export async function handleRequest(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: cors });
  }
  try {
    return await verifyRequest(req);
  } catch {
    return json({error: "Payment verification unavailable"}, 503);
  }
}

async function verifyRequest(req: Request): Promise<Response> {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const user = await getUserFromRequest(req);
  if (!user) return json({ error: "Unauthorized" }, 401);
  let body: any;
  let savedCard = false;
  try {
    body = await req.json();
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }
  const paymentId = String(body?.paymentId ?? "").trim();
  if (!/^[0-9a-f-]{36}$/i.test(paymentId)) {
    return json({ error: "Invalid payment id" }, 400);
  }

  // Checkout payments gain a transaction when the order is finalized. Always
  // prefer the intent, including after that transaction exists, so callers
  // receive the finalized order and can finish the UI flow.
  const intents = await serviceFetch(
    `/moyasar_checkout_intents?select=payment_id,user_id,amount,currency_code,status,order_id,created_at&payment_id=eq.${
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
  if (!intent && !tx) return json({ error: "Payment not found" }, 404);
  let ownerId: string | null = null;
  if (intent) {
    ownerId = intent.user_id ?? null;
  } else if (tx.order_id) {
    const orders = await serviceFetch(
      `/orders?select=id,user_id&id=eq.${encodeURIComponent(tx.order_id)}`,
    );
    ownerId = Array.isArray(orders) ? orders[0]?.user_id ?? null : null;
  } else if (tx.subscription_id) {
    const subscriptions = await serviceFetch(
      `/subscriptions?select=id,user_id&id=eq.${
        encodeURIComponent(tx.subscription_id)
      }`,
    );
    ownerId = Array.isArray(subscriptions)
      ? subscriptions[0]?.user_id ?? null
      : null;
  }
  if (ownerId !== user.id) return json({ error: "Forbidden" }, 403);
  if (intent?.status === "refunded" || tx?.status === "refunded") {
    return json({
      paymentId,
      status: "refunded",
      verified: false,
      orderPaymentStatus: "failed",
      finalizedOrder: null,
      savedCardStatus: "not_requested",
    });
  }

  let payment: any;
  try {
    payment = await moyasarRequest(paymentId);
  } catch (error) {
    if (error instanceof MoyasarApiError && error.status === 404 && intent) {
      try {
        if (await expireUnsubmittedCheckoutIntent(paymentId)) {
          return json({
            paymentId,
            status: "failed",
            verified: false,
            orderPaymentStatus: "failed",
            finalizedOrder: null,
            savedCardStatus: "not_requested",
            reason: "provider_payment_not_found",
          });
        }
      } catch {
        return json({ error: "Payment recovery unavailable" }, 503);
      }
      return json({ error: "Payment is not available yet" }, 503);
    }
    return json({ error: "Payment verification unavailable" }, 502);
  }
  if (!paymentMatchesTransaction(payment, intent ?? tx, paymentId)) {
    return json(
      { error: "Payment amount, currency or reference mismatch" },
      409,
    );
  }

  // An automatic compensation already owns this captured intent. Never retry
  // order finalization or issue another refund while its provider result is
  // unresolved. A later verification or refund webhook can settle it.
  if (intent?.status === "refunding") {
    const expectedRefundMinor = amountInMinorUnits(
      intent.amount,
      String(intent.currency_code ?? ""),
    );
    const fullRefundConfirmed = expectedRefundMinor > 0 &&
      payment?.refunded === expectedRefundMinor;
    if (fullRefundConfirmed) {
      try {
        await serviceFetch("/rpc/complete_moyasar_checkout_refund", {
          method: "POST",
          body: JSON.stringify({ p_payment_id: paymentId }),
        });
        return json({
          paymentId,
          status: "refunded",
          verified: false,
          orderPaymentStatus: "failed",
          finalizedOrder: null,
          savedCardStatus: "not_requested",
        });
      } catch {
        return json({ error: "Refund confirmation is pending" }, 503);
      }
    }
    return json({ error: "Refund confirmation is pending" }, 503);
  }

  // Partial and full refunds belong to the refund ledger. Replaying the
  // original capture here could turn a refunded order back into a paid one.
  if (providerRefunded(payment)) {
    return json({ error: "Payment requires refund reconciliation" }, 409);
  }
  // A delayed verification request must never turn an already captured
  // transaction back into pending/failed. Refunds have their own ledger and
  // must not be represented by regressing the original payment.
  const priorStatus = intent
    ? intent.status === "finalized" ? "captured" : intent.status
    : tx.status;
  const status = monotonicPaymentStatus(priorStatus, payment?.status);
  const verified = status === "captured";
  if (verified && normalizedStatus(payment.status) !== "captured") {
    return json({ error: "Provider confirmation is pending" }, 503);
  }
  const targetPaymentStatus = verified
    ? "paid"
    : status === "failed"
    ? "failed"
    : "pending";
  const now = new Date().toISOString();
  let finalizedOrder: any = null;
  try {
    if (intent) {
      if (intent.status !== "finalized" && intent.status !== "captured") {
        const changed = await serviceFetch(
          intentStatusUpdatePath(paymentId, status),
          {
            method: "PATCH",
            headers: { Prefer: "return=representation" },
            body: JSON.stringify({ status, updated_at: now }),
          },
        );
        // The row may have advanced between the provider GET and this CAS.
        // Never invite a retry of a payment that another worker captured.
        if (!verified && (!Array.isArray(changed) || changed.length !== 1 ||
            changed[0]?.status !== status || changed[0]?.payment_id !== paymentId)) {
          return json({ error: "Payment state is being reconciled" }, 503);
        }
      }
      if (verified) {
        finalizedOrder = await userRpc(req, "finalize_moyasar_checkout", {
          p_payment_id: paymentId,
        });
        assertPaidCheckout(finalizedOrder, intent);
      }
    } else {
      const providerStatus = targetStatus(payment.status);
      if (!providerStatus) return json({ error: "Payment state unknown" }, 503);
      const result = await serviceFetch("/rpc/finalize_moyasar_target_attempt", {
        method: "POST",
        body: JSON.stringify({
          p_payment_id: paymentId,
          p_provider_status: providerStatus,
        }),
      });
      if (verified && (result?.status !== "captured" ||
          (result.order_id ?? null) !== (tx.order_id ?? null) ||
          (result.subscription_id ?? null) !== (tx.subscription_id ?? null))) {
        throw new Error("Payment target finalization mismatch");
      }
      if (!verified && (status === "failed" ? result?.status !== "failed" :
          !["pending", "authorized"].includes(result?.status))) {
        return json({ error: "A concurrent payment confirmation is being reconciled" }, 503);
      }
    }
  } catch {
    // A provider-confirmed charge is never converted into a failed checkout
    // or refunded because local order finalization temporarily failed. The
    // durable attempt remains captured for the recovery worker to retry.
    return json({
      error: verified
        ? "Payment captured; checkout confirmation is being retried"
        : "Payment recorded by provider; local confirmation pending",
    }, 503);
  }
  // Saving a reusable token is an optional post-payment step. It must never
  // turn a verified payment into a failed checkout if card storage is delayed.
  let savedCardStatus = "not_requested";
  if (verified && payment?.metadata?.save_card_requested === "true") {
    savedCardStatus = "token_unavailable";
    try {
      let cardSource = payment?.source ?? {};
      let tokenId = String(cardSource.token ?? "").trim();
      if (!/^token_[A-Za-z0-9_-]+$/.test(tokenId)) {
        // The regular payment response can omit the token. Moyasar exposes
        // the token created by this exact payment through the extended source
        // endpoint, which lets us persist it without trusting a client value.
        const extendedSource = await moyasarApiRequest(
          `payments/${encodeURIComponent(paymentId)}/source`,
        );
        cardSource = { ...cardSource, ...extendedSource };
        tokenId = String(cardSource.token ?? "").trim();
      }
      if (/^token_[A-Za-z0-9_-]+$/.test(tokenId)) {
        savedCardStatus = "storage_failed";
        const existing = await serviceFetch(
          `/saved_card_provider?select=id&user_id=eq.${
            encodeURIComponent(user.id)
          }` +
            `&provider=eq.moyasar&moyasar_token_id=eq.${
              encodeURIComponent(tokenId)
            }&limit=1`,
        );
        if (!Array.isArray(existing) || existing.length === 0) {
          const maskedNumber = String(cardSource.number ?? "");
          const last4 = maskedNumber.replace(/\D/g, "").slice(-4);
          const rows = await serviceFetch("/saved_card_provider", {
            method: "POST",
            headers: { "Prefer": "return=representation" },
            body: JSON.stringify({
              user_id: user.id,
              provider: "moyasar",
              moyasar_token_id: tokenId,
              brand: cardSource.company === "master"
                ? "mastercard"
                : cardSource.company ?? null,
              last4: last4.length === 4 ? last4 : null,
              holder_name: cardSource.name ?? null,
              is_active: true,
            }),
          });
          savedCard = Array.isArray(rows) && rows.length > 0;
        } else {
          savedCard = true;
        }
        savedCardStatus = savedCard ? "saved" : "storage_failed";
      }
    } catch {
      savedCard = false;
      savedCardStatus = "storage_failed";
    }
  }
  return json({
    paymentId,
    status: payment?.status ?? "unknown",
    verified,
    savedCard,
    savedCardStatus,
    orderPaymentStatus: targetPaymentStatus,
    finalizedOrder,
    transactionUrl: status === "pending" && payment?.status === "initiated"
      ? payment?.source?.transaction_url ?? null
      : null,
  });
}

if (import.meta.main) Deno.serve(handleRequest);
