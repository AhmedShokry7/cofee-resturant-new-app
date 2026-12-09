import {
  amountInMinorUnits,
  firstRecord,
  getUserFromRequest,
  isRecord,
  moyasarApiRequest,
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

  let body: Record<string, unknown>;
  try {
    const parsedBody: unknown = await req.json();
    if (!isRecord(parsedBody)) return json({ error: "Invalid request body" }, 400);
    body = parsedBody;
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }
  const checkout = isRecord(body.checkout) ? body.checkout : null;
  const savedCardId = String(body?.savedCardId ?? "").trim();
  const subscriptionId = String(body?.subscriptionId ?? "").trim();
  if (!savedCardId || (!subscriptionId && !checkout)) {
    return json({ error: "Checkout and saved card are required" }, 400);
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

    const paymentId = crypto.randomUUID();
    await serviceFetch("/payment_transactions", {
      method: "POST",
      headers: { "Prefer": "return=minimal" },
      body: JSON.stringify({
        subscription_id: subscriptionId,
        provider: "moyasar",
        provider_reference: paymentId,
        amount,
        currency_code: currency,
        status: "pending",
        verified_by_server: false,
      }),
    });
    try {
      const payment = parseProviderPayment(await moyasarApiRequest("payments", {
        method: "POST",
        body: JSON.stringify({
          given_id: paymentId,
          amount: minorAmount,
          currency,
          description: `Saved card subscription ${subscriptionId}`,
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
  const cartRevision = Number(checkout.cart_revision);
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
  const quotedCartRevision = Number(quote.cart_revision);
  if (!Number.isSafeInteger(quotedCartRevision) || quotedCartRevision < 0) {
    return json({ error: "Checkout cart revision unavailable" }, 409);
  }
  const methodRows = await serviceFetch(
    `/payment_methods?select=id,code,is_online,is_active&code=eq.${methodCode}&limit=1`,
  );
  const method = firstRecord(methodRows);
  if (!method?.is_active || !method?.is_online) return json({ error: "Payment method unavailable" }, 409);

  const amount = quote.grand_total;
  const currency = String(quote.currency_code ?? "SAR").toUpperCase();
  const minorAmount = amountInMinorUnits(amount, currency);
  if (minorAmount < 100) return json({ error: "Invalid payment amount" }, 400);

  const oldRows = await serviceFetch(
    `/moyasar_checkout_intents?select=payment_id,status,amount,currency_code` +
      `&user_id=eq.${encodeURIComponent(user.id)}&checkout_key=eq.${encodeURIComponent(checkoutKey)}` +
      `&status=in.(pending,captured,refunding,finalized)&limit=1`,
  );
  const old = firstRecord(oldRows);
  if (old?.status === "finalized") return json({ error: "Checkout already paid" }, 409);
  if (old?.status === "refunding") {
    return json({ error: "Refund confirmation is pending" }, 409);
  }

  let paymentId = String(old?.payment_id ?? crypto.randomUUID());
  let payment: ProviderPayment;
  if (old?.status === "pending") {
    try {
      payment = parseProviderPayment(await moyasarRequest(paymentId));
    } catch {
      return json({ chargeId: paymentId, status: "pending", reused: true }, 200);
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
    if (payment?.status !== "failed") {
      return json({ chargeId: paymentId, status: "pending", reused: true }, 200);
    }
    paymentId = crypto.randomUUID();
  }

  if (!old || paymentId !== String(old.payment_id)) {
    await serviceFetch("/moyasar_checkout_intents", {
      method: "POST",
      headers: { "Prefer": "return=minimal" },
      body: JSON.stringify({
        payment_id: paymentId,
        user_id: user.id,
        checkout_key: checkoutKey,
        checkout_payload: {
          ...checkout,
          cart_revision: quotedCartRevision,
        },
        amount,
        currency_code: currency,
        status: "pending",
      }),
    });
  }

  try {
    payment = parseProviderPayment(await moyasarApiRequest("payments", {
      method: "POST",
      body: JSON.stringify({
        given_id: paymentId,
        amount: minorAmount,
        currency,
        description: `Saved card checkout ${branchId}`,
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
