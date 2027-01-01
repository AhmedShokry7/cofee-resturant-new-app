import { handleRequest, serverEnabledPaymentMethods } from "./index.ts";
import { handleRequest as chargeSaved } from "../moyasar-charge-saved-card/index.ts";
import { handleRequest as verify } from "../moyasar-verify-payment/index.ts";
import { handleRequest as webhook } from "../moyasar-webhook/index.ts";

const user = { id: "11111111-1111-4111-8111-111111111111" };
const branch = "22222222-2222-4222-8222-222222222222";
const envNames = [
  "SUPABASE_URL",
  "SUPABASE_SERVICE_ROLE_KEY",
  "MOYASAR_MODE",
  "MOYASAR_SECRET_KEY",
  "MOYASAR_ENABLED_PAYMENT_METHODS",
  "MOYASAR_MERCHANT_VERIFIED_METHODS",
  "MOYASAR_WEBHOOK_SECRET_TOKEN",
];

function request(body: unknown) {
  return new Request("https://local.test", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: "Bearer synthetic-user-token",
    },
    body: JSON.stringify({
      mode: "sandbox",
      ...(body as Record<string, unknown>),
    }),
  });
}

function checkout() {
  return {
    checkout: {
      branch_id: branch,
      lines: [{ product_id: "synthetic-product", quantity: 1 }],
      fulfillment_type: "pickup",
      payment_method_code: "card",
      idempotency_key: "synthetic-checkout-key",
      cart_revision: 0,
    },
  };
}

function assert(condition: unknown, message: string): asserts condition {
  if (!condition) throw new Error(message);
}

async function withMocks(
  fetchMock: typeof fetch,
  run: () => Promise<void>,
  entryState: unknown = { suspended: false },
) {
  const previousEnv = new Map(
    envNames.map((name) => [name, Deno.env.get(name)]),
  );
  const previousFetch = globalThis.fetch;
  Deno.env.set("SUPABASE_URL", "https://project.test");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "synthetic-service-key");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", "sk_test_synthetic");
  Deno.env.delete("MOYASAR_ENABLED_PAYMENT_METHODS");
  Deno.env.delete("MOYASAR_MERCHANT_VERIFIED_METHODS");
  globalThis.fetch = async (input, init) => {
    if (
      new URL(String(input)).pathname ===
        "/rest/v1/rpc/moyasar_payment_entry_gate"
    ) {
      return Response.json(entryState);
    }
    return await fetchMock(input, init);
  };
  try {
    await run();
  } finally {
    globalThis.fetch = previousFetch;
    for (const [name, value] of previousEnv) {
      if (value === undefined) Deno.env.delete(name);
      else Deno.env.set(name, value);
    }
  }
}

Deno.test("changed checkout totals and currencies stop both payment paths before reservation", async () => {
  let writes = 0;
  await withMocks(async (input) => {
    const path = new URL(String(input)).pathname;
    if (path === "/auth/v1/user") return Response.json(user);
    if (path.endsWith("/require_customer_verification")) {
      return Response.json({ ok: true });
    }
    if (path.endsWith("/payment_methods")) {
      return Response.json([{ is_active: true, is_online: true }]);
    }
    if (path.endsWith("/saved_card_provider")) {
      return Response.json([{
        id: "fixture",
        user_id: user.id,
        provider: "moyasar",
        is_active: true,
        moyasar_token_id: "fixture",
      }]);
    }
    if (path.endsWith("/quote_checkout")) {
      return Response.json([{
        grand_total: 15,
        currency_code: "SAR",
        cart_revision: 1,
      }]);
    }
    writes++;
    return Response.json({});
  }, async () => {
    for (const handler of [handleRequest, chargeSaved]) {
      for (
        const [total, currency] of [[14, "SAR"], [16, "SAR"], [15.001, "SAR"], [
          15,
          "USD",
        ]]
      ) {
        const response = await handler(request({
          savedCardId: "fixture",
          checkout: {
            ...checkout().checkout,
            expected_total: total,
            expected_currency: currency,
          },
        }));
        assert(response.status === 409, "stale payment was accepted");
        assert(
          (await response.json()).code === "checkout_quote_mismatch",
          "wrong conflict reason",
        );
      }
    }
    assert(writes === 0, "stale quote reached reservation or provider");
  });
});

const paymentId = "22222222-2222-4222-8222-222222222222";
const subscriptionId = "33333333-3333-4333-8333-333333333333";
const orderId = "44444444-4444-4444-8444-444444444444";

Deno.test("each eligible method uses the server price and reopens only an unsubmitted reservation", async () => {
  let method = "card";
  let status = "pending";
  let reused = false;
  let providerResult = 200;
  let providerReads = 0;
  let posts = 0;
  const methods = ["card", "mada", "apple_pay", "samsung_pay", "stc_pay"];
  await withMocks(async (input, init) => {
    const url = new URL(String(input));
    const path = url.pathname;
    if (path === "/auth/v1/user") return Response.json(user);
    if (path.endsWith("/require_customer_verification")) {
      return Response.json({ ok: true });
    }
    if (path.endsWith("/payment_methods")) {
      assert(
        url.searchParams.get("code") === "eq." + method,
        "wrong payment method",
      );
      return Response.json([{ is_active: true, is_online: true }]);
    }
    if (path.endsWith("/saved_card_provider")) {
      return Response.json([{
        id: "fixture",
        user_id: user.id,
        provider: "moyasar",
        is_active: true,
        moyasar_token_id: "fixture",
      }]);
    }
    if (path.endsWith("/quote_checkout")) {
      return Response.json([{
        grand_total: 12.34,
        currency_code: "SAR",
        cart_revision: 1,
      }]);
    }
    if (path.endsWith("/reserve_moyasar_checkout_intent")) {
      const body = JSON.parse(String(init?.body));
      assert(
        body.p_amount === 12.34 && body.p_currency_code === "SAR",
        "wrong reservation price",
      );
      assert(
        body.p_checkout_payload.payment_method_code === method,
        "lost payment method",
      );
      return Response.json({
        payment_id: paymentId,
        same_checkout: true,
        amount: 12.34,
        currency_code: "SAR",
        status,
        reused,
      });
    }
    if (url.hostname === "api.moyasar.com") {
      if (init?.method === "POST") {
        posts++;
        const body = JSON.parse(String(init.body));
        assert(
          body.given_id === paymentId && body.amount === 1234 &&
            body.currency === "SAR" && body.source["3ds"] === true,
          "unsafe saved-card charge",
        );
      } else providerReads++;
      return Response.json({
        id: paymentId,
        amount: 1234,
        currency: "SAR",
        status: "paid",
      }, { status: providerResult });
    }
    throw new Error("unexpected payment request");
  }, async () => {
    Deno.env.set("MOYASAR_ENABLED_PAYMENT_METHODS", methods.join(","));
    Deno.env.set("MOYASAR_MERCHANT_VERIFIED_METHODS", methods.join(","));
    const order = () =>
      request({
        savedCardId: "fixture",
        checkout: {
          ...checkout().checkout,
          expected_total: 12.34,
          expected_currency: "SAR",
          payment_method_code: method,
        },
      });
    for (method of methods) {
      const response = await handleRequest(order());
      const result = await response.json();
      assert(
        response.ok && result.paymentId === paymentId &&
          result.amount === 1234 &&
          result.currency === "SAR" && result.verificationOnly === false,
        "invalid intent for " + method,
      );
      const saved = await chargeSaved(order());
      if (["card", "mada"].includes(method)) {
        assert(
          saved.ok && (await saved.json()).chargeId === paymentId,
          "saved card rejected",
        );
      } else assert(!saved.ok, "wallet accepted a saved card");
    }
    assert(posts === 2 && providerReads === 0, "wrong number of saved charges");
    method = "card";
    reused = true;
    for (providerResult of [200, 503, 404]) {
      const prepared = await handleRequest(order());
      const body = await prepared.json();
      assert(
        prepared.ok && body.paymentId === paymentId &&
          body.verificationOnly === (providerResult !== 404),
        "provider reuse check failed",
      );
    }
    status = "captured";
    const recovered = await chargeSaved(order());
    assert(
      recovered.ok && (await recovered.json()).chargeId === paymentId,
      "lost captured ID",
    );
    assert(posts === 2, "captured checkout was charged again");
  });
});

Deno.test("subscription uses approved server tax quotes and captured reservations verify without charging", async () => {
  let status = "captured";
  let reservations = 0;
  let providerCalls = 0;
  await withMocks(async (input, init) => {
    const url = new URL(String(input));
    const path = url.pathname;
    if (path === "/auth/v1/user") return Response.json(user);
    if (path.endsWith("/require_customer_verification")) {
      return Response.json({ ok: true });
    }
    if (path.endsWith("/payment_methods")) {
      return Response.json([{ is_active: true, is_online: true }]);
    }
    if (path.endsWith("/saved_card_provider")) {
      return Response.json([{
        id: "fixture",
        user_id: user.id,
        provider: "moyasar",
        is_active: true,
        moyasar_token_id: "fixture",
      }]);
    }
    if (path.endsWith("/subscriptions")) {
      assert(
        url.searchParams.get("select")?.split(",").includes("plan"),
        "plan must be a JSON column",
      );
      return Response.json([{
        id: subscriptionId,
        user_id: user.id,
        status: "pending_payment",
        plan: { price: 12.34, currency_code: "SAR" },
      }]);
    }
    if (path.endsWith("/rpc/subscription_payment_quote")) {
      return Response.json({ ready: true, amount: 12.34, currency_code: "SAR", environment: "production" });
    }
    if (path.endsWith("/reserve_moyasar_subscription_attempt")) {
      const body = JSON.parse(String(init?.body ?? "{}"));
      assert(body.p_zatca_environment === "production", "subscription reservation lost its production environment");
      reservations++;
      return Response.json({
        payment_id: paymentId,
        same_price: true,
        amount: 12.34,
        currency_code: "SAR",
        status,
        reused: true,
      });
    }
    if (path.endsWith("/reserve_moyasar_target_attempt")) {
      reservations++;
      return Response.json({
        payment_id: paymentId,
        same_price: true,
        amount: 12.34,
        currency_code: "SAR",
        status,
        reused: true,
      });
    }
    if (url.hostname === "api.moyasar.com") providerCalls++;
    throw new Error("unexpected request");
  }, async () => {
    for (const handler of [handleRequest, chargeSaved]) {
      const order = (total: number) =>
        request({
          subscriptionId,
          savedCardId: "fixture",
          expected_total: total,
          expected_currency: "SAR",
        });
      const stale = await handler(order(12.33));
      assert(stale.status === 409, "stale subscription price accepted");
      for (status of ["authorized", "captured"]) {
        const response = await handler(order(12.34));
        const body = await response.json();
        assert(
          response.ok &&
            (handler === chargeSaved
              ? body.chargeId === paymentId
              : body.paymentId === paymentId && body.verificationOnly === true),
          "charge form reopened",
        );
      }
    }
    assert(
      providerCalls === 0 && reservations === 4,
      "attempted new or stale charge",
    );
  });
});

Deno.test("subscription payment refuses unapproved tax policies and non-production routes", async () => {
  let quote: Record<string, unknown> = {
    ready: false,
    reason: "subscription_tax_policy_pending",
    amount: 12.34,
    currency_code: "SAR",
  };
  let reservations = 0;
  let providerCalls = 0;
  await withMocks(async (input) => {
    const url = new URL(String(input));
    const path = url.pathname;
    if (path === "/auth/v1/user") return Response.json(user);
    if (path.endsWith("/require_customer_verification")) return Response.json({ ok: true });
    if (path.endsWith("/payment_methods")) return Response.json([{ is_active: true, is_online: true }]);
    if (path.endsWith("/saved_card_provider")) return Response.json([{
      id: "fixture", user_id: user.id, provider: "moyasar", is_active: true,
      moyasar_token_id: "fixture",
    }]);
    if (path.endsWith("/subscriptions")) return Response.json([{
      id: subscriptionId, user_id: user.id, status: "pending_payment",
      plan: { price: 12.34, currency_code: "SAR" },
    }]);
    if (path.endsWith("/rpc/subscription_payment_quote")) return Response.json(quote);
    if (path.endsWith("/reserve_moyasar_target_attempt")) {
      reservations++;
      return Response.json({ payment_id: paymentId, same_price: true, amount: 12.34,
        currency_code: "SAR", status: "pending", reused: false });
    }
    if (url.hostname === "api.moyasar.com") providerCalls++;
    throw new Error(`Unexpected fixture request: ${url}`);
  }, async () => {
    for (const handler of [handleRequest, chargeSaved]) {
      for (quote of [
        { ready: false, reason: "subscription_tax_policy_pending", amount: 12.34, currency_code: "SAR" },
        { ready: true, amount: 12.34, currency_code: "SAR", environment: "sandbox" },
      ]) {
        const response = await handler(request({
          subscriptionId,
          savedCardId: "fixture",
          expected_total: 12.34,
          expected_currency: "SAR",
        }));
        assert(response.status === 409, "blocked subscription payment was accepted");
      }
    }
    assert(reservations === 0 && providerCalls === 0,
      "a blocked subscription quote reached reservation or provider");
  });
});

Deno.test("verification requires a paid receipt matching the reserved total and order, even on replay", async () => {
  const paidOrder = {
    order_id: orderId,
    order_number: "1",
    payment_status: "paid",
    grand_total: 12.34,
  };
  let receipt: unknown;
  let providerStatus = "paid";
  let providerRefund = 0;
  let intentStatus = "captured";
  let finalizations = 0;
  let recoveryWrites = 0;
  let webhookFinished = false;
  await withMocks(async (input, init) => {
    const url = new URL(String(input));
    const path = url.pathname;
    if (path === "/auth/v1/user") return Response.json(user);
    if (path.endsWith("/moyasar_checkout_intents")) {
      if (init?.method === "PATCH") {
        recoveryWrites++;
        intentStatus = JSON.parse(String(init.body)).status;
        return Response.json([{ payment_id: paymentId, status: intentStatus }]);
      }
      return Response.json([{
        payment_id: paymentId,
        user_id: user.id,
        amount: 12.34,
        currency_code: "SAR",
        status: intentStatus,
        order_id: intentStatus === "finalized" ? orderId : null,
      }]);
    }
    if (url.hostname === "api.moyasar.com") {
      assert(
        !init?.method || init.method === "GET",
        "provider mutation during verification",
      );
      return Response.json({
        id: paymentId,
        amount: 1234,
        currency: "SAR",
        status: providerStatus,
        refunded: providerRefund,
      });
    }
    if (path.endsWith("/finalize_moyasar_checkout")) {
      finalizations++;
      assert(
        JSON.parse(String(init?.body)).p_payment_id === paymentId,
        "wrong payment finalized",
      );
      if (receipt === undefined) return Response.json({}, { status: 503 });
      return Response.json(receipt);
    }
    if (path.endsWith("/record_moyasar_webhook_receipt")) {
      return Response.json({
        id: 1,
        duplicate: webhookFinished,
        already_complete: webhookFinished,
        claim_token: paymentId,
      });
    }
    if (path.endsWith("/finish_moyasar_webhook_receipt_v2")) {
      webhookFinished =
        JSON.parse(String(init?.body)).p_outcome === "processed";
      return Response.json(null);
    }
    if (path.endsWith("/payment_events")) {
      return new Response(null, { status: 204 });
    }
    throw new Error("unexpected verification request");
  }, async () => {
    const check = () => verify(request({ paymentId }));
    intentStatus = "pending";
    for (
      const status of [
        "declined",
        "cancelled",
        "canceled",
        "expired",
        "failed",
        "initiated",
        "authorized",
      ]
    ) {
      providerStatus = status;
      intentStatus = "pending";
      const expected = ["initiated", "authorized"].includes(status)
        ? "pending"
        : "failed";
      const body = await (await check()).json();
      assert(
        body.verified === false && body.orderPaymentStatus === expected &&
          intentStatus === expected,
        "wrong result for " + status,
      );
    }
    assert(!finalizations, "unpaid attempt finalized");
    providerStatus = "paid";
    assert(
      (await check()).status === 503 && String(intentStatus) === "captured",
      "capture lost on failure",
    );
    for (
      receipt of [null, {}, { ...paidOrder, grand_total: 12.35 }, {
        ...paidOrder,
        payment_status: "unpaid",
      }]
    ) {
      assert(
        (await check()).status === 503,
        "invalid finalization treated as success",
      );
    }
    intentStatus = "finalized";
    receipt = { ...paidOrder, order_id: user.id };
    assert((await check()).status === 503, "another order accepted");
    receipt = paidOrder;
    const recovered = await (await check()).json();
    assert(
      recovered.verified && recovered.finalizedOrder.order_id === orderId,
      "recovery lost paid order",
    );
    Deno.env.set("MOYASAR_WEBHOOK_SECRET_TOKEN", "fixture");
    const notify = () =>
      webhook(
        request({
          id: "evt",
          type: "payment_paid",
          live: false,
          secret_token: "fixture",
          data: { id: paymentId },
        }),
      );
    const before = finalizations;
    assert((await notify()).ok && webhookFinished, "webhook failed");
    assert(
      (await (await notify()).json()).duplicate && finalizations === before + 1,
      "duplicate event reprocessed",
    );
    const after = finalizations;
    for (providerStatus of ["refunded", "failed", "initiated", "paid"]) {
      providerRefund = providerStatus === "paid" ? 100 : 0;
      const result = await (await check()).json();
      assert(
        !result.verified && finalizations === after,
        "stale/refunded status confirmed an order",
      );
    }
    assert(recoveryWrites > 0, "never recorded provider status");
  });
});

Deno.test("a lost saved charge response recovers by ID and a second user cannot verify or charge it", async () => {
  let owner = user.id;
  let reservationCalls = 0;
  let reads = 0;
  const postedIds: string[] = [];
  await withMocks(async (input, init) => {
    const url = new URL(String(input));
    const path = url.pathname;
    if (path === "/auth/v1/user") return Response.json({ id: owner });
    if (path.endsWith("/require_customer_verification")) {
      return Response.json({ ok: true });
    }
    if (path.endsWith("/payment_methods")) {
      return Response.json([{ is_active: true, is_online: true }]);
    }
    if (path.endsWith("/saved_card_provider")) {
      return Response.json([{
        id: "fixture",
        user_id: user.id,
        provider: "moyasar",
        is_active: true,
        moyasar_token_id: "fixture",
      }]);
    }
    if (path.endsWith("/quote_checkout")) {
      return Response.json([{
        grand_total: 12.34,
        currency_code: "SAR",
        cart_revision: 1,
      }]);
    }
    if (path.endsWith("/reserve_moyasar_checkout_intent")) {
      return Response.json({
        payment_id: paymentId,
        same_checkout: true,
        amount: 12.34,
        currency_code: "SAR",
        status: "pending",
        reused: reservationCalls++ !== 0,
      });
    }
    if (path.endsWith("/moyasar_checkout_intents")) {
      return Response.json([{
        payment_id: paymentId,
        user_id: user.id,
        amount: 12.34,
        currency_code: "SAR",
        status: "pending",
      }]);
    }
    if (url.hostname === "api.moyasar.com") {
      if (init?.method === "POST") {
        postedIds.push(JSON.parse(String(init.body)).given_id);
        throw new Error("fixture: response lost after provider receipt");
      }
      reads++;
      return Response.json({
        id: paymentId,
        amount: 1234,
        currency: "SAR",
        status: "paid",
      });
    }
    throw new Error("unexpected saved-card request");
  }, async () => {
    const submit = () =>
      chargeSaved(
        request({
          savedCardId: "fixture",
          checkout: { ...checkout().checkout, expected_total: 12.34 },
        }),
      );
    const lost = await (await submit()).json();
    assert(
      lost.status === "pending" && lost.chargeId === paymentId,
      "lost retry identity",
    );
    const retries = await Promise.all([submit(), submit()]);
    for (const response of retries) {
      const retry = await response.json();
      assert(
        response.ok && retry.chargeId === paymentId && retry.reused,
        "retry did not reuse reservation",
      );
    }
    owner = orderId;
    assert(
      (await submit()).status === 404,
      "another user could charge the saved card",
    );
    assert(
      (await verify(request({ paymentId }))).status === 403,
      "another user could verify the payment",
    );
    assert(
      reservationCalls === 3 && reads === 2 && postedIds.length === 1 &&
        postedIds[0] === paymentId,
      "failed owner check or duplicate saved-card charge",
    );
  });
});

Deno.test("target capture requires the original subscription and accepts only committed status", async () => {
  let providerStatus = "paid";
  let result: unknown;
  let statusSent = "";
  await withMocks(async (input, init) => {
    const url = new URL(String(input));
    const path = url.pathname;
    if (path === "/auth/v1/user") return Response.json(user);
    if (path.endsWith("/moyasar_checkout_intents")) return Response.json([]);
    if (path.endsWith("/payment_transactions")) {
      return Response.json([{
        provider_reference: paymentId,
        subscription_id: subscriptionId,
        order_id: null,
        amount: 12.34,
        currency_code: "SAR",
        status: "pending",
      }]);
    }
    if (path.endsWith("/subscriptions")) {
      return Response.json([{ id: subscriptionId, user_id: user.id }]);
    }
    if (url.hostname === "api.moyasar.com") {
      return Response.json({
        id: paymentId,
        amount: 1234,
        currency: "SAR",
        status: providerStatus,
      });
    }
    if (path.endsWith("/finalize_moyasar_target_attempt")) {
      statusSent = JSON.parse(String(init?.body)).p_provider_status;
      return Response.json(result);
    }
    throw new Error("unexpected target request");
  }, async () => {
    const check = () => verify(request({ paymentId }));
    for (
      result of [null, { status: "pending" }, {
        status: "captured",
        subscription_id: orderId,
      }]
    ) {
      assert((await check()).status === 503, "target mismatch accepted");
    }
    result = { status: "captured", subscription_id: subscriptionId };
    assert(
      (await (await check()).json()).verified === true,
      "valid target capture rejected",
    );
    providerStatus = "cancelled";
    assert((await check()).status === 503, "concurrent capture downgraded");
    result = { status: "failed" };
    assert(
      (await (await check()).json()).orderPaymentStatus === "failed" &&
        statusSent === "failed",
      "cancelled provider target did not close",
    );
  });
});

Deno.test("suspension and unverifiable gate stop new reservations", async () => {
  for (
    const [gateState, expected] of [[{ suspended: true }, 409], [
      {},
      503,
    ]] as const
  ) {
    let reservations = 0;
    await withMocks(async (input) => {
      const url = new URL(String(input));
      if (url.pathname === "/auth/v1/user") return Response.json(user);
      if (url.pathname === "/rest/v1/payment_methods") {
        return Response.json([{ is_active: true, is_online: true }]);
      }
      if (url.pathname === "/rest/v1/rpc/require_customer_verification") {
        return Response.json({ ok: true, policy_version: 1 });
      }
      if (url.pathname === "/rest/v1/rpc/moyasar_payment_entry_gate") {
        return Response.json(gateState);
      }
      if (url.pathname === "/rest/v1/rpc/quote_checkout") {
        throw new Error("payment entry gate must stop before quote");
      }
      if (url.pathname === "/rest/v1/rpc/reserve_moyasar_checkout_intent") {
        reservations++;
      }
      throw new Error(
        `unexpected request reached payment state: ${url.pathname}`,
      );
    }, async () => {
      const response = await handleRequest(request(checkout()));
      assert(
        response.status === expected,
        "payment entry gate did not fail closed",
      );
      assert(
        reservations === 0,
        "reservation occurred while suspended or unverifiable",
      );
    }, gateState);
  }
});

Deno.test("non-numeric revisions cannot become an initial cart revision", async () => {
  await withMocks(async (input) => {
    if (new URL(String(input)).pathname === "/auth/v1/user") {
      return Response.json(user);
    }
    throw new Error("unexpected quote or reservation");
  }, async () => {
    for (
      const value of [
        null,
        false,
        "",
        "0",
        [],
        -1,
        0.1,
        Number.MAX_SAFE_INTEGER + 1,
      ]
    ) {
      const response = await handleRequest(request({
        checkout: { ...checkout().checkout, cart_revision: value },
      }));
      assert(response.status === 400, "invalid revision accepted");
    }
  });
});

Deno.test("prepare payment quotes server-side and preserves idempotent reuse", async () => {
  const serviceCalls: Array<
    { path: string; method: string; body?: Record<string, unknown> }
  > = [];
  const quoteCalls: Array<Record<string, unknown>> = [];
  let existing: Record<string, unknown> | null = {
    payment_id: "existing-payment",
    amount: 12.5,
    currency_code: "SAR",
    status: "captured",
    same_checkout: true,
    reused: true,
  };
  await withMocks(async (input, init) => {
    const url = new URL(String(input));
    const method = String(init?.method ?? "GET").toUpperCase();
    if (url.pathname === "/auth/v1/user") return Response.json(user);
    if (url.pathname === "/rest/v1/rpc/require_customer_verification") {
      return Response.json({ ok: true, policy_version: 1 });
    }
    if (url.pathname === "/rest/v1/rpc/quote_checkout") {
      assert(
        init?.headers &&
          new Headers(init.headers).get("Authorization") ===
            "Bearer synthetic-user-token",
        "quote must preserve the customer JWT",
      );
      quoteCalls.push(JSON.parse(String(init?.body)));
      return Response.json([{
        grand_total: 15,
        currency_code: "SAR",
        cart_revision: 1,
      }]);
    }
    if (url.pathname === "/rest/v1/payment_methods") {
      return Response.json([{
        is_active: true,
        is_online: true,
        requires_saved_card: false,
      }]);
    }
    if (url.pathname === "/rest/v1/rpc/reserve_moyasar_checkout_intent") {
      serviceCalls.push({
        path: url.pathname,
        method,
        body: init?.body ? JSON.parse(String(init.body)) : undefined,
      });
      assert(method === "POST", "reservation must be an RPC");
      const body = JSON.parse(String(init?.body));
      return Response.json(
        existing ?? {
          payment_id: body.p_payment_id,
          amount: body.p_amount,
          currency_code: body.p_currency_code,
          status: "pending",
          same_checkout: true,
          reused: false,
        },
      );
    }
    if (url.hostname === "api.moyasar.com") {
      throw new Error("prepare-payment must not contact Moyasar");
    }
    throw new Error(`unexpected mocked request: ${url}`);
  }, async () => {
    const replay = await handleRequest(request(checkout()));
    const replayBody = await replay.json();
    assert(replay.status === 200, "existing intent should be reusable");
    assert(
      replayBody.paymentId === "existing-payment",
      "must return the existing provider payment",
    );
    assert(replayBody.amount === 1250, "replay must use the persisted amount");
    assert(
      replayBody.verificationOnly === true,
      "captured attempt reopened a charge form",
    );
    assert(
      replayBody.reused === true,
      "replay must return the durable reservation",
    );

    existing = null;
    const fresh = await handleRequest(request(checkout()));
    const freshBody = await fresh.json();
    assert(fresh.status === 200, "valid checkout should prepare");
    assert(freshBody.amount === 1500, "fresh amount must use the server quote");
    const insert = serviceCalls.at(-1);
    assert(
      insert?.body?.p_user_id === user.id,
      "intent must be scoped to authenticated user",
    );
    assert(
      insert?.body?.p_amount === 15,
      "intent must persist the server quote",
    );
    assert(
      (insert?.body?.p_checkout_payload as Record<string, unknown>)
        ?.cart_revision === 1,
      "intent must persist the post-quote cart revision for idempotent finalization",
    );
    assert(
      quoteCalls.every((call) => call.p_expected_cart_revision === 0),
      "quote must be conditional on the revision read by the Customer client",
    );
    assert(
      typeof insert?.body?.p_payment_id === "string",
      "payment ID must be generated server-side",
    );
  });
});

Deno.test("email-first delivery uses the server quote and immutable payment reservation", async () => {
  let quoteBody: Record<string, unknown> | null = null;
  let reservationBody: Record<string, unknown> | null = null;
  await withMocks(async (input, init) => {
    const url = new URL(String(input));
    if (url.pathname === "/auth/v1/user") return Response.json(user);
    if (url.pathname === "/rest/v1/payment_methods") {
      return Response.json([{
        is_active: true,
        is_online: true,
        requires_saved_card: false,
      }]);
    }
    if (url.pathname === "/rest/v1/rpc/require_customer_verification") {
      return Response.json({ ok: true, policy_version: 1 });
    }
    if (url.pathname === "/rest/v1/rpc/moyasar_payment_entry_gate") {
      return Response.json({ suspended: false });
    }
    if (url.pathname === "/rest/v1/rpc/quote_checkout") {
      quoteBody = JSON.parse(String(init?.body));
      return Response.json([{
        grand_total: 15,
        currency_code: "SAR",
        cart_revision: 1,
      }]);
    }
    if (url.pathname === "/rest/v1/rpc/reserve_moyasar_checkout_intent") {
      reservationBody = JSON.parse(String(init?.body));
      return Response.json({
        payment_id: "33333333-3333-4333-8333-333333333333",
        amount: 15,
        currency_code: "SAR",
        status: "pending",
        same_checkout: true,
        reused: false,
      });
    }
    throw new Error(`unexpected mocked request: ${url}`);
  }, async () => {
    const response = await handleRequest(
      request({
        checkout: {
          ...checkout().checkout,
          fulfillment_type: "delivery",
          delivery_zone_id: "44444444-4444-4444-8444-444444444444",
          address_id: "55555555-5555-4555-8555-555555555555",
        },
      }),
    );
    assert(
      response.status === 200,
      "email-first prepaid delivery must remain eligible after server quote and policy verification",
    );
    assert(
      quoteBody?.p_fulfillment_type === "delivery",
      "server quote must bind delivery fulfillment",
    );
    assert(
      reservationBody?.p_checkout_payload &&
        (reservationBody.p_checkout_payload as Record<string, unknown>)
            .fulfillment_type === "delivery",
      "immutable payment reservation must bind delivery fulfillment",
    );
  });
});

Deno.test("prepare payment rejects unauthenticated requests before backend access", async () => {
  let backendCalls = 0;
  await withMocks(async () => {
    backendCalls++;
    throw new Error("unauthenticated request reached backend");
  }, async () => {
    const response = await handleRequest(
      new Request("https://local.test", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(checkout()),
      }),
    );
    assert(response.status === 401, "missing user should be unauthorized");
    assert(backendCalls === 0, "unauthorized request must not call backend");
  });
});

Deno.test("prepare payment fails closed when the customer policy is unavailable", async () => {
  let quoteCalls = 0;
  let reservations = 0;
  await withMocks(async (input) => {
    const url = new URL(String(input));
    if (url.pathname === "/auth/v1/user") return Response.json(user);
    if (url.pathname === "/rest/v1/payment_methods") {
      return Response.json([{
        is_active: true,
        is_online: true,
        requires_saved_card: false,
      }]);
    }
    if (url.pathname === "/rest/v1/rpc/require_customer_verification") {
      return new Response("policy unavailable", { status: 503 });
    }
    if (url.pathname === "/rest/v1/rpc/moyasar_payment_entry_gate") {
      return Response.json({ suspended: false });
    }
    if (url.pathname === "/rest/v1/rpc/quote_checkout") quoteCalls++;
    if (url.pathname === "/rest/v1/rpc/reserve_moyasar_checkout_intent") {
      reservations++;
    }
    throw new Error(`unexpected request: ${url.pathname}`);
  }, async () => {
    const response = await handleRequest(request(checkout()));
    assert(
      response.status === 503,
      "missing verification policy must fail closed",
    );
    assert(
      quoteCalls === 0 && reservations === 0,
      "policy failure reached quote/reservation",
    );
  });
});

Deno.test("prepare payment rejects unconfigured wallet methods before quoting", async () => {
  let quoteCalls = 0;
  await withMocks(async (input) => {
    const url = new URL(String(input));
    if (url.pathname === "/auth/v1/user") return Response.json(user);
    if (url.pathname === "/rest/v1/rpc/quote_checkout") quoteCalls++;
    throw new Error("disabled payment method reached checkout backend");
  }, async () => {
    const response = await handleRequest(request({
      checkout: { ...checkout().checkout, payment_method_code: "stc_pay" },
    }));
    assert(
      response.status === 409,
      "wallet outside the server allowlist must fail closed",
    );
    assert(
      quoteCalls === 0,
      "disabled wallet must not quote or reserve checkout",
    );
  });
});

Deno.test("server payment allowlist defaults to cards and only enables explicit supported methods", async () => {
  await withMocks(async () => {
    throw new Error("allowlist inspection must not call a backend");
  }, async () => {
    const defaults = serverEnabledPaymentMethods();
    assert(
      defaults.has("card") && defaults.has("mada"),
      "card methods should remain enabled by default",
    );
    assert(!defaults.has("stc_pay"), "wallets must remain disabled by default");

    Deno.env.set(
      "MOYASAR_ENABLED_PAYMENT_METHODS",
      "stc_pay,apple_pay,unknown",
    );
    const configuredWithoutMerchantVerification = serverEnabledPaymentMethods();
    assert(
      !configuredWithoutMerchantVerification.has("stc_pay") &&
        !configuredWithoutMerchantVerification.has("apple_pay"),
      "wallets cannot become eligible from an environment allowlist alone",
    );
    Deno.env.set("MOYASAR_MERCHANT_VERIFIED_METHODS", "stc_pay,unknown");
    const configured = serverEnabledPaymentMethods();
    assert(
      configured.has("stc_pay") && !configured.has("apple_pay"),
      "wallets require both server allowlisting and merchant verification",
    );
    assert(
      !configured.has("unknown"),
      "unsupported method codes must never enter the allowlist",
    );
    assert(
      !configured.has("card"),
      "an explicit allowlist must not silently add card methods",
    );
  });
});

Deno.test("prepare payment rejects an inactive checkout method before reservation", async () => {
  let reservations = 0;
  await withMocks(async (input) => {
    const url = new URL(String(input));
    if (url.pathname === "/auth/v1/user") return Response.json(user);
    if (url.pathname === "/rest/v1/rpc/quote_checkout") {
      return Response.json([{
        grand_total: 15,
        currency_code: "SAR",
        cart_revision: 1,
      }]);
    }
    if (url.pathname === "/rest/v1/payment_methods") {
      return Response.json([{ is_active: false, is_online: true }]);
    }
    if (url.pathname === "/rest/v1/rpc/reserve_moyasar_checkout_intent") {
      reservations++;
    }
    throw new Error("inactive method must not reserve a payment");
  }, async () => {
    const response = await handleRequest(request(checkout()));
    assert(
      response.status === 409,
      "inactive database method must be rejected",
    );
    assert(
      reservations === 0,
      "inactive method must not create a durable payment attempt",
    );
  });
});

Deno.test("prepare payment does not bypass a saved-card-only merchant method", async () => {
  let quoteCalls = 0;
  let reservations = 0;
  await withMocks(async (input) => {
    const url = new URL(String(input));
    if (url.pathname === "/auth/v1/user") return Response.json(user);
    if (url.pathname === "/rest/v1/payment_methods") {
      return Response.json([{
        is_active: true,
        is_online: true,
        requires_saved_card: true,
      }]);
    }
    if (url.pathname === "/rest/v1/rpc/quote_checkout") quoteCalls++;
    if (url.pathname === "/rest/v1/rpc/reserve_moyasar_checkout_intent") {
      reservations++;
    }
    throw new Error("saved-card-only card method reached payment preparation");
  }, async () => {
    const response = await handleRequest(request(checkout()));
    assert(
      response.status === 409,
      "a saved-card-only method must reject a fresh card form",
    );
    assert(
      quoteCalls === 0,
      "rejected method must not request a checkout quote",
    );
    assert(
      reservations === 0,
      "rejected method must not reserve a payment attempt",
    );
  });
});

Deno.test("prepare payment rejects missing verification credentials before backend access", async () => {
  let paymentBackendCalls = 0;
  await withMocks(async (input) => {
    const url = new URL(String(input));
    if (url.pathname === "/auth/v1/user") return Response.json(user);
    paymentBackendCalls++;
    throw new Error("unconfigured payment reached backend");
  }, async () => {
    Deno.env.delete("MOYASAR_SECRET_KEY");
    const response = await handleRequest(request(checkout()));
    assert(
      response.status === 503,
      "missing secret must be a configuration error",
    );
    assert(
      paymentBackendCalls === 0,
      "missing secret must not quote or reserve a payment",
    );
  });
});

Deno.test("prepare payment rejects a client from another Moyasar environment", async () => {
  let databaseCalls = 0;
  await withMocks(async (input) => {
    if (new URL(String(input)).pathname === "/auth/v1/user") {
      return Response.json(user);
    }
    databaseCalls++;
    throw new Error("environment mismatch reached database");
  }, async () => {
    const response = await handleRequest(
      request({ ...checkout(), mode: "production" }),
    );
    assert(response.status === 409, "mismatched environment must be rejected");
    assert(
      databaseCalls === 0,
      "mismatched environment must not create a payment intent",
    );
  });
});

Deno.test("prepare payment answers browser preflight without backend access", async () => {
  const response = await handleRequest(
    new Request("https://local.test", {
      method: "OPTIONS",
      headers: {
        Origin: "http://127.0.0.1:8093",
        "Access-Control-Request-Method": "POST",
        "Access-Control-Request-Headers":
          "apikey, authorization, content-type, x-client-info",
      },
    }),
  );
  assert(
    response.status === 204,
    "preflight should succeed without authentication",
  );
  assert(
    response.headers.get("Access-Control-Allow-Origin") === "*",
    "preflight must allow browser origin",
  );
  assert(
    response.headers.get("Access-Control-Allow-Methods") === "POST, OPTIONS",
    "preflight must allow POST",
  );
});
