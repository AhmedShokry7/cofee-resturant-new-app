import {
  amountInMinorUnits,
  changedDisplayPrice,
  reservationMatchesPrice,
  assertMoyasarEntryAllowed,
  env,
  eligibleMoyasarMethods,
  firstRecord,
  getUserFromRequest,
  isRecord,
  matchesDisplayedQuote,
  moyasarSecretKey,
  MoyasarApiError,
  moyasarApiRequest,
  moyasarCallbackUrl,
  moyasarRequest,
  paymentEntryFailure,
  serviceFetch,
  userRpc,
} from "../_shared/moyasar.ts";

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
  try {
    return await chargeSavedCard(req);
  } catch (error) {
    return paymentEntryFailure(error, json);
  }
}

async function chargeSavedCard(req: Request): Promise<Response> {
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
  if (body.orderId || !savedCardId || (!subscriptionId && !checkout)) {
    return json({ error: "Checkout and saved card are required" }, 400);
  }
  const requestedMethod = subscriptionId ? "card" :
    String(checkout?.payment_method_code ?? "card").trim().toLowerCase();
  if (!eligibleMoyasarMethods().has(requestedMethod)) {
    return json({ error: "Payment method is not enabled or merchant verified" }, 409);
  }
  try {
    moyasarSecretKey();
  } catch {
    return json({ error: "Payment configuration unavailable" }, 503);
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
  if (card?.is_active !== true || card.id !== savedCardId ||
      card.user_id !== user.id || card.provider !== "moyasar" ||
      typeof card.moyasar_token_id !== "string" || !card.moyasar_token_id.trim()) {
    return json({ error: "Saved card not found" }, 404);
  }

  if (subscriptionId) {
    if (!/^[0-9a-f-]{36}$/i.test(subscriptionId) || body?.orderId || body?.checkout) {
      return json({ error: "Invalid subscription details" }, 400);
    }
    const rows = await serviceFetch(
      `/subscriptions?select=id,user_id,status,plan` +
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
    const quote = await serviceFetch("/rpc/subscription_payment_quote", {
      method: "POST",
      body: JSON.stringify({ p_subscription_id: subscriptionId }),
    });
    if (!isRecord(quote) || quote.ready !== true) {
      return json({ error: "Subscription tax configuration is not ready", code: "subscription_tax_policy_pending" }, 409);
    }
    if (quote.environment !== "production") {
      return json({ error: "Subscription provider payments require an authorized production route", code: "subscription_environment_blocked" }, 409);
    }
    const amount = quote.amount;
    const currency = String(quote.currency_code ?? plan.currency_code ?? "").toUpperCase();
    const minorAmount = amountInMinorUnits(amount, currency);
    if (minorAmount < 100) return json({ error: "Invalid payment amount" }, 400);

    if (changedDisplayPrice(body, minorAmount, currency)) {
      return json({ error: "Review the updated subscription price", code: "checkout_quote_mismatch" }, 409);
    }
    const reservation = await serviceFetch("/rpc/reserve_moyasar_subscription_attempt", {
      method: "POST",
      body: JSON.stringify({
        p_user_id: user.id,
        p_payment_id: crypto.randomUUID(),
        p_subscription_id: subscriptionId,
        p_amount: amount,
        p_currency_code: currency,
        p_zatca_environment: "production",
      }),
    });
    return await submitSavedCharge({
      reservation, minorAmount, currency, token: card.moyasar_token_id,
      description: `Saved card subscription ${subscriptionId}`,
      metadata: { user_id: user.id, subscription_id: subscriptionId },
    });
  }

  if (!checkout) return json({ error: "Checkout and saved card are required" }, 400);
  const branchId = String(checkout.branch_id ?? "").trim();
  const lines = checkout.lines;
  const fulfillmentType = String(checkout.fulfillment_type ?? "");
  const methodCode = requestedMethod;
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
    (fulfillmentType === "delivery" &&
      (!/^[0-9a-f-]{36}$/i.test(zoneId) || !/^[0-9a-f-]{36}$/i.test(addressId)))) {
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
  const currency = String(quote.currency_code ?? "").toUpperCase();
  const minorAmount = amountInMinorUnits(amount, currency);
  if (minorAmount < 100) return json({ error: "Invalid payment amount" }, 400);

  if (!matchesDisplayedQuote(checkout, minorAmount, currency)) {
    return json({ error: "Review the updated checkout price", code: "checkout_quote_mismatch" }, 409);
  }

  const reservation = await serviceFetch("/rpc/reserve_moyasar_checkout_intent", {
    method: "POST",
    body: JSON.stringify({
      p_user_id: user.id,
      p_payment_id: crypto.randomUUID(),
      p_checkout_key: checkoutKey,
      p_checkout_payload: {
        branch_id: branchId, lines, fulfillment_type: fulfillmentType,
        payment_method_code: methodCode, idempotency_key: checkoutKey,
        cart_revision: quotedCartRevision,
        ...(zoneId ? { delivery_zone_id: zoneId } : {}),
        ...(addressId ? { address_id: addressId } : {}),
        ...(couponCode ? { coupon_code: couponCode } : {}),
        ...(checkout.scheduled_pickup_at ? { scheduled_pickup_at: checkout.scheduled_pickup_at } : {}),
        ...(checkout.subscription_run_id ? { subscription_run_id: checkout.subscription_run_id } : {}),
      },
      p_amount: amount,
      p_currency_code: currency,
    }),
  });
  return await submitSavedCharge({
    reservation, minorAmount, currency, token: card.moyasar_token_id,
    description: `Saved card checkout ${branchId}`,
    metadata: { user_id: user.id },
  });
}

// Both targets use the same provider rules. Only verification may transition
// an earlier attempt to failed. Never allocate a second ID inside a retry.
async function submitSavedCharge({
  reservation, minorAmount, currency, token, description, metadata,
}: {
  reservation: unknown;
  minorAmount: number;
  currency: string;
  token: string;
  description: string;
  metadata: { user_id: string; subscription_id?: string };
}): Promise<Response> {
  const binding = metadata.subscription_id ? "same_price" : "same_checkout";
  if (!isRecord(reservation) || reservation[binding] !== true ||
      typeof reservation.reused !== "boolean" ||
      typeof reservation.payment_id !== "string" ||
      !/^[0-9a-f-]{36}$/i.test(reservation.payment_id) ||
      !reservationMatchesPrice(reservation, minorAmount, currency)) {
    return json({ error: "An earlier payment requires recovery" }, 409);
  }
  const paymentId = reservation.payment_id;
  const recover = () => json({ chargeId: paymentId, status: "pending", reused: true });
  if (["captured", "authorized", "finalized"].includes(String(reservation.status))) {
    return recover();
  }
  if (reservation.status !== "pending") {
    return json({ error: "Payment is not pending" }, 409);
  }
  const reservationReused = reservation.reused;
  function result(payment: unknown): Response {
    if (!isRecord(payment) || payment.id !== paymentId ||
        payment.amount !== minorAmount || payment.currency !== currency) return recover();
    const source = isRecord(payment.source) ? payment.source : {};
    const url = payment.status === "initiated" && typeof source.transaction_url === "string"
      ? source.transaction_url : null;
    return json({
      chargeId: paymentId,
      status: payment.status ?? "pending",
      transactionUrl: url,
      requiresRedirect: Boolean(url),
      reused: reservationReused,
    });
  }
  if (reservationReused) {
    try {
      return result(await moyasarRequest(paymentId));
    } catch (error) {
      if (!(error instanceof MoyasarApiError && error.status === 404)) return recover();
      // Missing at provider: retry the *same* given_id after a lost POST.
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
    return result(await moyasarApiRequest("payments", {
      method: "POST",
      body: JSON.stringify({
        given_id: paymentId,
        amount: minorAmount,
        currency,
        description,
        callback_url: moyasarCallbackUrl(),
        metadata,
        source: { type: "token", token, "3ds": true },
      }),
    }));
  } catch {
    return recover();
  }
}

if (import.meta.main) Deno.serve(handleRequest);
