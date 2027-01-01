import {
  amountInMinorUnits,
  assertMoyasarEntryAllowed,
  eligibleMoyasarMethods,
  env,
  firstRecord,
  getUserFromRequest,
  isRecord,
  changedDisplayPrice,
  reservationMatchesPrice,
  verificationOnly,
  moyasarSecretKey,
  paymentEntryFailure,
  serviceFetch,
  UserRpcError,
  userRpc,
} from "../_shared/moyasar.ts";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
  });

export function serverEnabledPaymentMethods(): Set<string> {
  return eligibleMoyasarMethods();
}

export async function handleRequest(req: Request): Promise<Response> {
  try {
    return await preparePayment(req);
  } catch (error) {
    return paymentEntryFailure(error, json);
  }
}

async function preparePayment(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const user = await getUserFromRequest(req);
  if (!user) return json({ error: "Unauthorized" }, 401);
  let body: Record<string, unknown>;
  try {
    const parsedBody: unknown = await req.json();
    if (!isRecord(parsedBody)) {
      return json({ error: "Invalid request body" }, 400);
    }
    body = parsedBody;
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }
  if (body.mode !== env("MOYASAR_MODE")) {
    return json({ error: "Payment environment mismatch" }, 409);
  }
  try {
    // Fail closed before allocating a durable attempt when the verification
    // credential for this Moyasar environment is missing or mismatched.
    moyasarSecretKey();
  } catch {
    return json({ error: "Payment configuration unavailable" }, 503);
  }
  const enabledPaymentMethods = serverEnabledPaymentMethods();
  const orderId = String(body?.orderId ?? "").trim();
  const subscriptionId = String(body?.subscriptionId ?? "").trim();
  const checkout = isRecord(body.checkout) ? body.checkout : null;
  const isCheckout = checkout !== null;
  if (isCheckout && (orderId || subscriptionId)) {
    return json(
      { error: "Checkout cannot be combined with another target" },
      400,
    );
  }
  if (
    !isCheckout &&
    ((!orderId && !subscriptionId) || (orderId && subscriptionId))
  ) {
    return json({ error: "Provide one payment target" }, 400);
  }

  let amount: unknown;
  let currency: string;
  let targetId: string;

  if (isCheckout) {
    const branchId = String(checkout.branch_id ?? "").trim();
    const lines = checkout.lines;
    const fulfillmentType = String(checkout.fulfillment_type ?? "");
    const paymentMethodCode = String(checkout.payment_method_code ?? "card")
      .trim().toLowerCase();
    const idempotencyKey = String(checkout.idempotency_key ?? "").trim();
    const zoneId = String(checkout.delivery_zone_id ?? "").trim();
    const addressId = String(checkout.address_id ?? "").trim();
    const couponCode = String(checkout.coupon_code ?? "").trim();
    const scheduledPickupAt = String(checkout.scheduled_pickup_at ?? "").trim();
    const subscriptionRunId = String(checkout.subscription_run_id ?? "").trim();
    const cartRevision = typeof checkout.cart_revision === "number"
      ? checkout.cart_revision
      : NaN;
    if (
      !/^[0-9a-f-]{36}$/i.test(branchId) || !Array.isArray(lines) ||
      lines.length === 0 || lines.length > 100 || !idempotencyKey ||
      !["pickup", "delivery"].includes(fulfillmentType) ||
      !["card", "mada", "stc_pay", "apple_pay", "samsung_pay"].includes(
        paymentMethodCode,
      ) ||
      !Number.isSafeInteger(cartRevision) || cartRevision < 0
    ) {
      return json({ error: "Invalid checkout details" }, 400);
    }

    // The authenticated quote RPC enforces the current versioned policy.
    if (!enabledPaymentMethods.has(paymentMethodCode)) {
      return json({
        error: "Payment method is not enabled for this environment",
      }, 409);
    }
    if (
      fulfillmentType === "delivery" &&
      (!/^[0-9a-f-]{36}$/i.test(zoneId) || !/^[0-9a-f-]{36}$/i.test(addressId))
    ) {
      return json({ error: "Delivery details are incomplete" }, 400);
    }
    const methods = await serviceFetch(
      `/payment_methods?select=id,code,is_online,is_active,requires_saved_card&code=eq.${
        encodeURIComponent(paymentMethodCode)
      }&limit=1`,
    );
    const method = firstRecord(methods);
    if (!method?.is_active || !method?.is_online) {
      return json({ error: "Payment method is unavailable" }, 409);
    }
    if (method.requires_saved_card === true) {
      return json({ error: "Payment method requires a saved card" }, 409);
    }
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
        ? json(
          { error: "New electronic payments are temporarily suspended" },
          409,
        )
        : json({ error: "Payment availability cannot be verified" }, 503);
    }
    let quoteRows: unknown;
    try {
      quoteRows = await userRpc(req, "quote_checkout", {
        p_branch_id: branchId,
        p_lines: lines,
        p_fulfillment_type: fulfillmentType,
        p_delivery_zone_id: zoneId || null,
        p_coupon_code: couponCode || null,
        p_address_id: addressId || null,
        p_expected_cart_revision: cartRevision,
      });
    } catch (error) {
      if (
        error instanceof UserRpcError &&
        error.functionName === "quote_checkout" &&
        error.status === 409
      ) {
        return json({
          error: "The cart changed. Refresh checkout and try again.",
          code: "cart_revision_conflict",
        }, 409);
      }
      throw error;
    }
    const quote = firstRecord(quoteRows);
    if (!quote) return json({ error: "Checkout quote unavailable" }, 409);
    const quotedCartRevision = typeof quote.cart_revision === "number"
      ? quote.cart_revision
      : NaN;
    if (
      !Number.isSafeInteger(quotedCartRevision) ||
      quotedCartRevision < cartRevision
    ) {
      return json({ error: "Checkout cart revision unavailable" }, 409);
    }
    amount = quote.grand_total;
    currency = String(quote.currency_code ?? "").toUpperCase();
    targetId = branchId;
    const minorAmount = amountInMinorUnits(amount, currency);
    if (minorAmount < 100) {
      return json({ error: "Invalid payment amount" }, 400);
    }
    // Legacy form-only callers can still review the amount on the SDK form.
    if (changedDisplayPrice(checkout, minorAmount, currency)) {
      return json({ error: "Review the updated checkout price", code: "checkout_quote_mismatch" }, 409);
    }

    const paymentId = crypto.randomUUID();
    const checkoutPayload = {
      branch_id: branchId,
      lines,
      fulfillment_type: fulfillmentType,
      payment_method_code: paymentMethodCode,
      idempotency_key: idempotencyKey,
      cart_revision: quotedCartRevision,
      ...(zoneId ? { delivery_zone_id: zoneId } : {}),
      ...(addressId ? { address_id: addressId } : {}),
      ...(couponCode ? { coupon_code: couponCode } : {}),
      ...(scheduledPickupAt ? { scheduled_pickup_at: scheduledPickupAt } : {}),
      ...(subscriptionRunId ? { subscription_run_id: subscriptionRunId } : {}),
    };
    let reserved: unknown;
    try {
      reserved = await serviceFetch(
        "/rpc/reserve_moyasar_checkout_intent",
        {
          method: "POST",
          body: JSON.stringify({
            p_payment_id: paymentId,
            p_user_id: user.id,
            p_checkout_payload: checkoutPayload,
            p_checkout_key: idempotencyKey,
            p_amount: amount,
            p_currency_code: currency,
          }),
        },
      );
    } catch (error) {
      if (
        error instanceof Error &&
        error.message.includes("Supabase returned 409 (PT409)")
      ) {
        return json({
          error: "The cart changed. Refresh checkout and try again.",
          code: "cart_revision_conflict",
        }, 409);
      }
      throw error;
    }
    const reservation = isRecord(reserved) ? reserved : {};
    if (
      reservation.same_checkout !== true ||
      typeof reservation.payment_id !== "string" || !reservation.payment_id ||
      typeof reservation.reused !== "boolean" ||
      !["pending", "captured", "finalized"].includes(String(reservation.status)) ||
      (reservation.status === "pending" &&
        !reservationMatchesPrice(reservation, minorAmount, currency))
    ) {
      return json({
        error: "An earlier checkout requires recovery",
        paymentId: reservation.payment_id,
      }, 409);
    }
    return json({
      paymentId: reservation.payment_id,
      amount: amountInMinorUnits(
        reservation.amount,
        String(reservation.currency_code),
      ),
      currency: reservation.currency_code,
      description: `Coffee checkout ${targetId}`,
      reused: reservation.reused === true,
      verificationOnly: await verificationOnly(reservation),
    });
  }

  if (!isCheckout && !enabledPaymentMethods.has("card")) {
    return json(
      { error: "Card payments are not enabled for this environment" },
      409,
    );
  }

  if (!isCheckout) {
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
  }

  if (orderId) {
    const orderFilter = `id=eq.${encodeURIComponent(orderId)}`;
    let rows: unknown;
    try {
      rows = await serviceFetch(
        `/orders?select=id,user_id,grand_total,currency_code,payment_status,status,test_only&${orderFilter}`,
      );
    } catch (error) {
      // The optional test marker is absent in older production schemas. In
      // that case, retry the same owner and price lookup without the column.
      const message = error instanceof Error ? error.message : String(error);
      if (!message.includes("column orders.test_only does not exist")) {
        throw error;
      }
      rows = await serviceFetch(
        `/orders?select=id,user_id,grand_total,currency_code,payment_status,status&${orderFilter}`,
      );
    }
    const order = firstRecord(rows);
    if (!order || order.user_id !== user.id) {
      return json({ error: "Order not found" }, 404);
    }
    if (order.test_only === true) {
      return json({ error: "Test orders cannot use Moyasar" }, 409);
    }
    if (order.status === "cancelled" || !["unpaid", "pending", "failed"].includes(String(order.payment_status))) {
      return json({ error: "Order is not payable" }, 409);
    }
    amount = order.grand_total;
    currency = String(order.currency_code ?? "").toUpperCase();
    targetId = orderId;
  } else {
    const rows = await serviceFetch(
      `/subscriptions?select=id,user_id,status,plan&id=eq.${
        encodeURIComponent(subscriptionId)
      }`,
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
    amount = quote.amount;
    currency = String(quote.currency_code ?? plan.currency_code ?? "").toUpperCase();
    targetId = subscriptionId;
  }

  const methodRows = await serviceFetch(
    "/payment_methods?select=id,is_active,is_online,requires_saved_card&code=eq.card&limit=1",
  );
  if (!enabledPaymentMethods.has("card")) {
    return json({
      error: "Card payment method is not enabled for this environment",
    }, 409);
  }
  const cardMethod = firstRecord(methodRows);
  if (!cardMethod?.is_active || !cardMethod?.is_online || cardMethod.requires_saved_card === true) {
    return json({ error: "Card payment method is unavailable" }, 409);
  }
  const methodId = String(cardMethod.id ?? "");

  const minorAmount = amountInMinorUnits(amount, currency);
  if (minorAmount < 100) return json({ error: "Invalid payment amount" }, 400);
  if (changedDisplayPrice(body, minorAmount, currency)) {
    return json({ error: "Review the updated payment price", code: "checkout_quote_mismatch" }, 409);
  }

  // The target row is locked while the durable provider ID is allocated.
  // Repeated requests from any device receive the same unresolved attempt.
  try {
    await assertMoyasarEntryAllowed();
  } catch (error) {
    return error instanceof Error && error.name === "MoyasarPaymentsSuspended"
      ? json(
        { error: "New electronic payments are temporarily suspended" },
        409,
      )
      : json({ error: "Payment availability cannot be verified" }, 503);
  }
  const reservation = {
    p_user_id: user.id,
    p_payment_id: crypto.randomUUID(),
    p_order_id: orderId || null,
    p_subscription_id: subscriptionId || null,
    p_amount: amount,
    p_currency_code: currency,
  } as Record<string, unknown>;
  const reservationPath = subscriptionId
    ? "/rpc/reserve_moyasar_subscription_attempt"
    : "/rpc/reserve_moyasar_target_attempt";
  if (subscriptionId) reservation.p_zatca_environment = "production";
  const reserved = await serviceFetch(reservationPath, {
    method: "POST",
    body: JSON.stringify(reservation),
  });
  if (reserved?.same_price !== true ||
      !reservationMatchesPrice(reserved, minorAmount, currency) ||
      typeof reserved.reused !== "boolean" ||
      !["pending", "authorized", "captured"].includes(reserved.status)) {
    return json({
      error: "An earlier payment requires recovery",
      paymentId: reserved?.payment_id,
    }, 409);
  }
  const paymentId = String(reserved.payment_id);
  if (!/^[0-9a-f-]{36}$/i.test(paymentId)) {
    return json({ error: "Payment reservation unavailable" }, 503);
  }
  if (!reserved.reused && orderId && methodId) {
    await serviceFetch("/payment_attempts", {
      method: "POST",
      headers: { "Prefer": "return=minimal" },
      body: JSON.stringify({
        order_id: orderId,
        method_id: methodId,
        status: "initiated",
        client_initiated: true,
        idempotency_key: paymentId,
      }),
    });
  }
  return json({
    paymentId,
    amount: minorAmount,
    currency,
    description: `Coffee order ${targetId}`,
    reused: reserved.reused === true,
    verificationOnly: await verificationOnly(reserved),
  });
}

if (import.meta.main) Deno.serve(handleRequest);
