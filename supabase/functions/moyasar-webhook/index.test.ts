import { handleRequest } from "./index.ts";

Deno.test("webhook rejects forged tokens and production events in sandbox; accepts setup without live flag", async () => {
  const previousToken = Deno.env.get("MOYASAR_WEBHOOK_SECRET_TOKEN");
  const previousMode = Deno.env.get("MOYASAR_MODE");
  const previousSecret = Deno.env.get("MOYASAR_SECRET_KEY");
  const originalFetch = globalThis.fetch;
  let verificationCalls = 0;
  Deno.env.set("MOYASAR_WEBHOOK_SECRET_TOKEN", "unit-test-token");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", "sk_test_unit-test-secret");
  globalThis.fetch = async (input, init) => {
    verificationCalls++;
    if (
      !String(input).endsWith(
        "/webhooks/11111111-1111-4111-8111-111111111111/verify",
      )
    ) {
      throw new Error("unexpected Moyasar endpoint");
    }
    if (init?.method !== "POST") throw new Error("verification must use POST");
    return Response.json({ received: true });
  };
  try {
    for (
      const [body, status] of [
        [{ type: "payment_paid", secret_token: "forged", live: false }, 401],
        [
          { type: "payment_paid", secret_token: "unit-test-token", live: true },
          403,
        ],
        [{
          type: "webhook_verification",
          secret_token: "unit-test-token",
          data: {
            webhook_id: "11111111-1111-4111-8111-111111111111",
            verification_code: "123456",
          },
        }, 200],
      ] as const
    ) {
      const result = await handleRequest(
        new Request("https://local.invalid", {
          method: "POST",
          body: JSON.stringify(body),
        }),
      );
      if (result.status !== status) {
        throw new Error(`Unexpected status ${result.status}`);
      }
      if (status === 200) {
        const answer = await result.json();
        if (answer.verification !== true) {
          throw new Error("verification was not acknowledged");
        }
      }
    }
    if (verificationCalls !== 1) {
      throw new Error(
        `Unexpected verification request count ${verificationCalls}`,
      );
    }
  } finally {
    globalThis.fetch = originalFetch;
    if (previousToken === undefined) {
      Deno.env.delete("MOYASAR_WEBHOOK_SECRET_TOKEN");
    } else Deno.env.set("MOYASAR_WEBHOOK_SECRET_TOKEN", previousToken);
    if (previousMode === undefined) Deno.env.delete("MOYASAR_MODE");
    else Deno.env.set("MOYASAR_MODE", previousMode);
    if (previousSecret === undefined) Deno.env.delete("MOYASAR_SECRET_KEY");
    else Deno.env.set("MOYASAR_SECRET_KEY", previousSecret);
  }
});

Deno.test("refund webhook settles a claimed checkout only after provider confirmation", async () => {
  const names = [
    "SUPABASE_URL",
    "SUPABASE_SERVICE_ROLE_KEY",
    "MOYASAR_WEBHOOK_SECRET_TOKEN",
    "MOYASAR_MODE",
    "MOYASAR_SECRET_KEY",
  ];
  const oldEnv = new Map(names.map((name) => [name, Deno.env.get(name)]));
  const oldFetch = globalThis.fetch;
  let completionCalls = 0;
  Deno.env.set("SUPABASE_URL", "https://project.test");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "service-test-key");
  Deno.env.set("MOYASAR_WEBHOOK_SECRET_TOKEN", "unit-test-token");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", "sk_test_unit-test-secret");
  globalThis.fetch = async (input, init) => {
    const url = new URL(String(input));
    if (url.pathname === "/rest/v1/rpc/record_moyasar_webhook_receipt") {
      return Response.json({ id: 1, duplicate: false, already_complete: false,
        in_progress: false, claim_token: "00000000-0000-4000-8000-000000000001" });
    }
    if (url.pathname === "/rest/v1/rpc/finish_moyasar_webhook_receipt_v2") {
      return Response.json(null);
    }
    if (url.pathname === "/rest/v1/moyasar_checkout_intents") {
      return Response.json([{
        payment_id: "a6fc1e70-d080-4eb7-9570-9d6e5a267b9e",
        user_id: "b7fc1e70-d080-4eb7-9570-9d6e5a267b9e",
        amount: 10,
        currency_code: "SAR",
        status: "refunding",
        order_id: null,
      }]);
    }
    if (url.pathname === "/rest/v1/rpc/complete_moyasar_checkout_refund") {
      if (init?.method !== "POST") {
        throw new Error("Refund completion must use POST");
      }
      completionCalls++;
      return Response.json(true);
    }
    if (url.hostname === "api.moyasar.com") {
      return Response.json({
        id: "a6fc1e70-d080-4eb7-9570-9d6e5a267b9e",
        amount: 1000,
        currency: "SAR",
        status: "refunded",
        refunded: 1000,
      });
    }
    throw new Error(`Unexpected mocked request: ${url}`);
  };
  try {
    const response = await handleRequest(
      new Request("https://local.test/webhook", {
        method: "POST",
        body: JSON.stringify({
          type: "payment_refunded",
          secret_token: "unit-test-token",
          live: false,
          data: { id: "a6fc1e70-d080-4eb7-9570-9d6e5a267b9e" },
        }),
      }),
    );
    if (response.status !== 200) {
      throw new Error(`Unexpected webhook status ${response.status}`);
    }
    const result = await response.json();
    if (result.status !== "refunded" || completionCalls !== 1) {
      throw new Error("Confirmed refund webhook did not settle its claim");
    }
  } finally {
    globalThis.fetch = oldFetch;
    for (const [name, value] of oldEnv) {
      if (value === undefined) Deno.env.delete(name);
      else Deno.env.set(name, value);
    }
  }
});

Deno.test("a partial-refund webhook leaves target capture to the refund ledger", async () => {
  const names = ["SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY",
    "MOYASAR_WEBHOOK_SECRET_TOKEN", "MOYASAR_MODE", "MOYASAR_SECRET_KEY"];
  const oldEnv = new Map(names.map((name) => [name, Deno.env.get(name)]));
  const oldFetch = globalThis.fetch;
  const paymentId = "a6fc1e70-d080-4eb7-9570-9d6e5a267b9e";
  let finalizerCalls = 0;
  Deno.env.set("SUPABASE_URL", "https://project.test");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "service-test-key");
  Deno.env.set("MOYASAR_WEBHOOK_SECRET_TOKEN", "unit-test-token");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", "sk_test_unit-test-secret");
  globalThis.fetch = async (input) => {
    const url = new URL(String(input));
    if (url.pathname === "/rest/v1/rpc/record_moyasar_webhook_receipt") {
      return Response.json({ id: 1, duplicate: false, already_complete: false,
        in_progress: false, claim_token: "00000000-0000-4000-8000-000000000002" });
    }
    if (url.pathname === "/rest/v1/rpc/finish_moyasar_webhook_receipt_v2") {
      return Response.json(null);
    }
    if (url.pathname === "/rest/v1/moyasar_checkout_intents") return Response.json([]);
    if (url.pathname === "/rest/v1/payment_transactions") {
      return Response.json([{ id: "tx-fixture", order_id: "order-fixture",
        subscription_id: null, status: "captured", amount: 10,
        currency_code: "SAR", provider_reference: paymentId }]);
    }
    if (url.pathname === "/rest/v1/rpc/finalize_moyasar_target_attempt") {
      finalizerCalls++;
      return Response.json({ error: "should_not_run" }, { status: 503 });
    }
    if (url.pathname === "/rest/v1/payment_events") {
      return new Response(null, { status: 204 });
    }
    if (url.hostname === "api.moyasar.com") {
      return Response.json({ id: paymentId, amount: 1000,
        currency: "SAR", status: "refunded", refunded: 300 });
    }
    throw new Error(`Unexpected fixture request: ${url}`);
  };
  try {
    const response = await handleRequest(new Request("https://local.test/webhook", {
      method: "POST", body: JSON.stringify({ type: "payment_refunded",
        secret_token: "unit-test-token", live: false,
        data: { id: paymentId } }),
    }));
    if (response.status !== 200 || finalizerCalls !== 0) {
      throw new Error("Refund webhook incorrectly retried target capture");
    }
  } finally {
    globalThis.fetch = oldFetch;
    for (const [name, value] of oldEnv) {
      if (value === undefined) Deno.env.delete(name); else Deno.env.set(name, value);
    }
  }
});

Deno.test("completed duplicate webhook is acknowledged without repeating payment work", async () => {
  const names = ["SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY",
    "MOYASAR_WEBHOOK_SECRET_TOKEN", "MOYASAR_MODE"];
  const oldEnv = new Map(names.map((name) => [name, Deno.env.get(name)]));
  const oldFetch = globalThis.fetch;
  let paymentReads = 0;
  Deno.env.set("SUPABASE_URL", "https://project.test");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "service-test-key");
  Deno.env.set("MOYASAR_WEBHOOK_SECRET_TOKEN", "unit-test-token");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  globalThis.fetch = async (input, init) => {
    const url = new URL(String(input));
    if (url.pathname === "/rest/v1/rpc/record_moyasar_webhook_receipt") {
      const body = JSON.parse(String(init?.body));
      if (body.p_event_id !== "evt-duplicate" || "secret_token" in body) {
        throw new Error("unsafe webhook receipt metadata");
      }
      return Response.json({ id: 55, duplicate: true, already_complete: true });
    }
    if (url.hostname === "api.moyasar.com" || url.pathname.includes("checkout_intents")) {
      paymentReads++;
    }
    throw new Error(`duplicate should not reach payment processing: ${url}`);
  };
  try {
    const response = await handleRequest(new Request("https://local.test/webhook", {
      method: "POST",
      body: JSON.stringify({ id: "evt-duplicate", type: "payment_paid",
        secret_token: "unit-test-token", live: false,
        data: { id: "a6fc1e70-d080-4eb7-9570-9d6e5a267b9e" } }),
    }));
    const body = await response.json();
    if (response.status !== 200 || body.duplicate !== true || paymentReads !== 0) {
      throw new Error("completed duplicate did not short-circuit idempotently");
    }
  } finally {
    globalThis.fetch = oldFetch;
    for (const [name, value] of oldEnv) {
      if (value === undefined) Deno.env.delete(name); else Deno.env.set(name, value);
    }
  }
});

Deno.test("concurrent webhook duplicate asks provider to retry without processing twice", async () => {
  const oldEnv = new Map(["SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY", "MOYASAR_WEBHOOK_SECRET_TOKEN", "MOYASAR_MODE"]
    .map((name) => [name, Deno.env.get(name)]));
  const oldFetch = globalThis.fetch;
  let paymentReads = 0;
  Deno.env.set("SUPABASE_URL", "https://project.test");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "service-test-key");
  Deno.env.set("MOYASAR_WEBHOOK_SECRET_TOKEN", "unit-test-token");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  globalThis.fetch = async (input) => {
    const url = new URL(String(input));
    if (url.pathname === "/rest/v1/rpc/record_moyasar_webhook_receipt") {
      return Response.json({ id: 56, duplicate: true, already_complete: false,
        in_progress: true, claim_token: null });
    }
    if (url.hostname === "api.moyasar.com" || url.pathname.includes("checkout_intents")) paymentReads++;
    throw new Error(`in-progress duplicate must not process: ${url}`);
  };
  try {
    const response = await handleRequest(new Request("https://local.test/webhook", {
      method: "POST", body: JSON.stringify({ id: "evt-in-progress", type: "payment_paid",
        secret_token: "unit-test-token", live: false,
        data: { id: "a6fc1e70-d080-4eb7-9570-9d6e5a267b9e" } }),
    }));
    if (response.status !== 503 || response.headers.get("Retry-After") !== "15" || paymentReads !== 0) {
      throw new Error("in-progress duplicate did not preserve provider retry and single processing");
    }
  } finally {
    globalThis.fetch = oldFetch;
    for (const [name, value] of oldEnv) {
      if (value === undefined) Deno.env.delete(name); else Deno.env.set(name, value);
    }
  }
});
