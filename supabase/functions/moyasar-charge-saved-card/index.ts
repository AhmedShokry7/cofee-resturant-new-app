import {
  amountInMinorUnits,
  assertMoyasarEntryAllowed,
  env,
  eligibleMoyasarMethods,
  firstRecord,
  getUserFromRequest,
  isRecord,
  MoyasarApiError,
  moyasarApiRequest,
  moyasarCallbackUrl,
  moyasarRequest,
  serviceFetch,
  userRpc,
} from "../_shared/moyasar.ts";

type ProviderPayment = {
  id?: string;
  status?: string;
  source?: { transaction_url?: string | null };
};

function parseProviderPayment(value: unknown): ProviderPayment {
  if (!isRecord(value)) return {};
  const source = isRecord(value.source) ? value.source : null;
  return {
    ...(typeof value.id === "string" ? { id: value.id } : {}),
    ...(typeof value.status === "string" ? { status: value.status } : {}),
    ...(source
      ? {
        source: {
          transaction_url: typeof source.transaction_url === "string"
            ? source.transaction_url
            : null,
        },
      }
      : {}),
  };
}

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status,
  headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
});

export async function savedCardAttemptId(target: string, failedId = ""): Promise<string> {
  const digest = new Uint8Array(await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(`moyasar-saved-card:${target}:${failedId}`),
  ));
  digest[6] = (digest[6] & 0x0f) | 0x50;
  digest[8] = (digest[8] & 0x3f) | 0x80;
  const hex = [...digest.slice(0, 16)].map((b) => b.toString(16).padStart(2, "0")).join("");
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
}

export async function handleRequest(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const user = await getUserFromRequest(req);
  if (!user) return json({ error: "Unauthorized" }, 401);
  let verification: unknown;
  try {
    verification = await userRpc(req, "require_customer_verification", {
      p_service: "online_payment",
    });
  } catch {
    return json({ error: "Customer verification policy unavailable" }, 503);
  }
  if (!isRecord(verification) || verification.ok !== true) {
    return json({ error: "Customer verification policy unavailable" }, 503);
  }
  try {
    await assertMoyasarEntryAllowed();
  } catch (error) {
    return error instanceof Error && error.name === "MoyasarPaymentsSuspended"
      ? json({ error: "New electronic payments are temporarily suspended" }, 409)
      : json({ error: "Payment availability cannot be verified" }, 503);
  }

  let body: Record<string, unknown>;
  try {
    const parsedBody: unknown = await req.json();
    if (!isRecord(parsedBody)) return json({ error: "Invalid request body" }, 400);
    body = parsedBody;
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }
  if (body.mode !== env("MOYASAR_MODE")) {
    return json({ error: "Payment environment mismatch" }, 409);
  }
  const checkout = isRecord(body.checkout) ? body.checkout : null;
  const savedCardId = String(body?.savedCardId ?? "").trim();
  const subscriptionId = String(body?.subscriptionId ?? "").trim();
  if (!savedCardId || (!subscriptionId && !checkout)) {
    return json({ error: "Checkout and saved card are required" }, 400);
  }
  const requestedMethod = subscriptionId ? "card" :
    String(checkout?.payment_method_code ?? "card").trim().toLowerCase();
  if (!eligibleMoyasarMethods().has(requestedMethod)) {
    return json({ error: "Payment method is not enabled or merchant verified" }, 409);
  }
  const methodRows = await serviceFetch(
    `/payment_methods?select=is_active,is_online&code=eq.${encodeURIComponent(requestedMethod)}&limit=1`,
  );
  const requestedPaymentMethod = firstRecord(methodRows);
  if (!requestedPaymentMethod?.is_active || !requestedPaymentMethod?.is_online) {
    return json({ error: "Payment method is unavailable" }, 409);
  }

  const cardRows = await serviceFetch(
    `/saved_card_provider?select=id,user_id,provider,moyasar_token_id,is_active` +
      `&id=eq.${encodeURIComponent(savedCardId)}&user_id=eq.${encodeURIComponent(user.id)}` +
      `&provider=eq.moyasar&limit=1`,
  );
  const card = firstRecord(cardRows);
  if (!card?.is_active || !String(card.moyasar_token_id ?? "")) {
    return json({ error: "Saved card not found" }, 404);
  }

  if (subscriptionId) {
    if (!/^[0-9a-f-]{36}$/i.test(subscriptionId) || body?.orderId || body?.checkout) {
      return json({ error: "Invalid subscription details" }, 400);
    }
    const rows = await serviceFetch(
      `/subscriptions?select=id,user_id,status,plan(price,currency_code)` +
        `&id=eq.${encodeURIComponent(subscriptionId)}&limit=1`,
    );
    const subscription = firstRecord(rows);
    if (!subscription || subscription.user_id !== user.id) {
      return json({ error: "Subscription not found" }, 404);
    }
    if (subscription.status !== "pending_payment") {
      return json({ error: "Subscription is not pending payment" }, 409);
    }
    const plan = isRecord(subscription.plan) ? subscription.plan : {};
    const amount = Number(plan.price ?? 0);
    const currency = String(plan.currency_code ?? "SAR").toUpperCase();
    const minorAmount = amountInMinorUnits(amount, currency);
    if (minorAmount < 100) return json({ error: "Invalid payment amount" }, 400);

    const reserveSubscription = () => serviceFetch("/rpc/reserve_moyasar_target_attempt", {
      method: "POST",
      body: JSON.stringify({
        p_user_id: user.id,
        p_payment_id: crypto.randomUUID(),
        p_order_id: null,
        p_subscription_id: subscriptionId,
        p_amount: amount,
        p_currency_code: currency,
      }),
    });
    let reservation = await reserveSubscription();
    if (reservation?.same_price !== true) {
      return json({ error: "An earlier payment requires recovery", chargeId: reservation?.payment_id }, 409);
    }
    let paymentId = String(reservation.payment_id);
    if (reservation.reused) {
      try {
        const prior = parseProviderPayment(await moyasarRequest(paymentId));
        if (prior.status !== "failed") {
          return json({ chargeId: paymentId, status: prior.status ?? "pending",
            transactionUrl: prior.source?.transaction_url ?? null,
            requiresRedirect: Boolean(prior.source?.transaction_url), reused: true });
        }
        await serviceFetch(`/payment_transactions?provider=eq.moyasar&provider_reference=eq.${encodeURIComponent(paymentId)}&status=eq.pending`, {
          method: "PATCH", body: JSON.stringify({ status: "failed" }),
        });
        reservation = await reserveSubscription();
        paymentId = String(reservation.payment_id);
        if (reservation.reused) {
          return json({ chargeId: paymentId, status: "pending", reused: true });
        }
      } catch (error) {
        if (!(error instanceof MoyasarApiError && error.status === 404)) {
          return json({ chargeId: paymentId, status: "pending", reused: true });
        }
        // A provider 404 does not prove a failed charge. Retry the exact
        // same given_id; Moyasar deduplicates it if creation was in flight.
      }
    }
    try {
      await assertMoyasarEntryAllowed();
    } catch (error) {
      return error instanceof Error && error.name === "MoyasarPaymentsSuspended"
        ? json({ error: "New electronic payments are temporarily suspended" }, 409)
        : json({ error: "Payment availability cannot be verified" }, 503);
    }
    try {
      const payment = parseProviderPayment(await moyasarApiRequest("payments", {
        method: "POST",
        body: JSON.stringify({
          given_id: paymentId,
          amount: minorAmount,
          currency,
          description: `Saved card subscription ${subscriptionId}`,
          callback_url: moyasarCallbackUrl(),
          metadata: { user_id: user.id, subscription_id: subscriptionId },
          source: { type: "token", token: card.moyasar_token_id, "3ds": true },
        }),
      }));
      return json({
        chargeId: payment?.id ?? paymentId,
        status: payment?.status ?? "pending",
        transactionUrl: payment?.source?.transaction_url ?? null,
        requiresRedirect: Boolean(payment?.source?.transaction_url),
      });
    } catch {
      // Keep the provider reference for verification/retry after a network
      // timeout; the provider may have accepted the charge already.
      return json({ chargeId: paymentId, status: "pending", reused: true });
    }
  }

  if (!checkout) return json({ error: "Checkout and saved card are required" }, 400);
  const branchId = String(checkout.branch_id ?? "").trim();
  const lines = checkout.lines;
  const fulfillmentType = String(checkout.fulfillment_type ?? "");
  const methodCode = String(checkout.payment_method_code ?? "card").toLowerCase();
  const checkoutKey = String(checkout.idempotency_key ?? "").trim();
  const zoneId = String(checkout.delivery_zone_id ?? "").trim();
  const addressId = String(checkout.address_id ?? "").trim();
  const couponCode = String(checkout.coupon_code ?? "").trim();
  const cartRevision = typeof checkout.cart_revision === "number"
    ? checkout.cart_revision : NaN;
  if (!/^[0-9a-f-]{36}$/i.test(branchId) || !Array.isArray(lines) || !lines.length ||
    lines.length > 100 || !checkoutKey || !["pickup", "delivery"].includes(fulfillmentType) ||
    !["card", "mada"].includes(methodCode) ||
    !Number.isSafeInteger(cartRevision) || cartRevision < 0 ||
    (fulfillmentType === "delivery" && (!zoneId || !addressId))) {
    return json({ error: "Invalid checkout details" }, 400);
  }
  const quoteRows = await userRpc(req, "quote_checkout", {
    p_branch_id: branchId,
    p_lines: lines,
    p_fulfillment_type: fulfillmentType,
    p_delivery_zone_id: zoneId || null,
    p_address_id: addressId || null,
    p_coupon_code: couponCode || null,
    p_expected_cart_revision: cartRevision,
  });
  const quote = firstRecord(quoteRows);
  if (!quote) return json({ error: "Checkout quote unavailable" }, 409);
  const quotedCartRevision = typeof quote.cart_revision === "number"
    ? quote.cart_revision : NaN;
  if (!Number.isSafeInteger(quotedCartRevision) || quotedCartRevision < cartRevision) {
    return json({ error: "Checkout cart revision unavailable" }, 409);
  }
  const amount = quote.grand_total;
  const currency = String(quote.currency_code ?? "SAR").toUpperCase();
  const minorAmount = amountInMinorUnits(amount, currency);
  if (minorAmount < 100) return json({ error: "Invalid payment amount" }, 400);

  const reserveCheckout = () => serviceFetch("/rpc/reserve_moyasar_checkout_intent", {
    method: "POST",
    body: JSON.stringify({
      p_user_id: user.id,
      p_payment_id: crypto.randomUUID(),
      p_checkout_key: checkoutKey,
      p_checkout_payload: { ...checkout, cart_revision: quotedCartRevision },
      p_amount: amount,
      p_currency_code: currency,
    }),
  });
  let reservation = await reserveCheckout();
  if (reservation?.same_checkout !== true) {
    return json({ error: "An earlier checkout requires recovery", chargeId: reservation?.payment_id }, 409);
  }
  if (reservation.status === "finalized" || reservation.status === "refunding") {
    return json({ error: "Checkout already settled or refunding", chargeId: reservation.payment_id }, 409);
  }
  let paymentId = String(reservation.payment_id);
  let payment: ProviderPayment;
  if (reservation.reused) {
    try {
      payment = parseProviderPayment(await moyasarRequest(paymentId));
    } catch (error) {
      if (!(error instanceof MoyasarApiError && error.status === 404)) {
        return json({ chargeId: paymentId, status: "pending", reused: true }, 200);
      }
      payment = {};
    }
    if (payment?.status === "paid") {
      return json({ chargeId: paymentId, status: "paid", reused: true }, 200);
    }
    if (payment?.status === "initiated") {
      return json({
        chargeId: paymentId,
        status: "initiated",
        transactionUrl: payment?.source?.transaction_url ?? null,
        requiresRedirect: Boolean(payment?.source?.transaction_url),
        reused: true,
      }, 200);
    }
    if (payment?.status && payment.status !== "failed") {
      return json({ chargeId: paymentId, status: "pending", reused: true }, 200);
    }
    if (payment?.status === "failed") {
      await serviceFetch(`/moyasar_checkout_intents?payment_id=eq.${encodeURIComponent(paymentId)}&status=eq.pending`, {
        method: "PATCH", body: JSON.stringify({ status: "failed" }),
      });
      reservation = await reserveCheckout();
      paymentId = String(reservation.payment_id);
      if (reservation.reused) {
        return json({ chargeId: paymentId, status: "pending", reused: true });
      }
    }
  }

  try {
    await assertMoyasarEntryAllowed();
  } catch (error) {
    return error instanceof Error && error.name === "MoyasarPaymentsSuspended"
      ? json({ error: "New electronic payments are temporarily suspended" }, 409)
      : json({ error: "Payment availability cannot be verified" }, 503);
  }
  try {
    payment = parseProviderPayment(await moyasarApiRequest("payments", {
      method: "POST",
      body: JSON.stringify({
        given_id: paymentId,
        amount: minorAmount,
        currency,
        description: `Saved card checkout ${branchId}`,
        callback_url: moyasarCallbackUrl(),
        metadata: { user_id: user.id },
        source: { type: "token", token: card.moyasar_token_id, "3ds": true },
      }),
    }));
    return json({
      chargeId: payment?.id ?? paymentId,
      status: payment?.status ?? "pending",
      transactionUrl: payment?.source?.transaction_url ?? null,
      requiresRedirect: Boolean(payment?.source?.transaction_url),
    });
  } catch {
    // Reconcile by the same id on retry; never mint a second charge on timeout.
    return json({ chargeId: paymentId, status: "pending", reused: true });
  }
}

if (import.meta.main) Deno.serve(handleRequest);
