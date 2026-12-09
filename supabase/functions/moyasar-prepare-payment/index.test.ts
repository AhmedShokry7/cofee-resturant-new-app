import { handleRequest } from "./index.ts";

const user = { id: "11111111-1111-4111-8111-111111111111" };
const branch = "22222222-2222-4222-8222-222222222222";
const envNames = ["SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY"];

function request(body: unknown) {
  return new Request("https://local.test", {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: "Bearer synthetic-user-token" },
    body: JSON.stringify(body),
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

async function withMocks(fetchMock: typeof fetch, run: () => Promise<void>) {
  const previousEnv = new Map(envNames.map((name) => [name, Deno.env.get(name)]));
  const previousFetch = globalThis.fetch;
  Deno.env.set("SUPABASE_URL", "https://project.test");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "synthetic-service-key");
  globalThis.fetch = fetchMock;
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

Deno.test("prepare payment quotes server-side and preserves idempotent reuse", async () => {
  const serviceCalls: Array<{ path: string; method: string; body?: Record<string, unknown> }> = [];
  const quoteCalls: Array<Record<string, unknown>> = [];
  let existing: Record<string, unknown> | null = {
    payment_id: "existing-payment",
    amount: 12.5,
    currency_code: "SAR",
    status: "captured",
  };
  await withMocks(async (input, init) => {
    const url = new URL(String(input));
    const method = String(init?.method ?? "GET").toUpperCase();
    if (url.pathname === "/auth/v1/user") return Response.json(user);
    if (url.pathname === "/rest/v1/rpc/quote_checkout") {
      assert(init?.headers && new Headers(init.headers).get("Authorization") === "Bearer synthetic-user-token", "quote must preserve the customer JWT");
      quoteCalls.push(JSON.parse(String(init?.body)));
      return Response.json([{ grand_total: 15, currency_code: "SAR", cart_revision: 1 }]);
    }
    if (url.pathname === "/rest/v1/payment_methods") {
      return Response.json([{ is_active: true, is_online: true }]);
    }
    if (url.pathname === "/rest/v1/moyasar_checkout_intents") {
      serviceCalls.push({ path: url.pathname, method, body: init?.body ? JSON.parse(String(init.body)) : undefined });
      if (method === "GET") return Response.json(existing ? [existing] : []);
      assert(method === "POST", "only the checkout intent may be written");
      return new Response(null, { status: 201 });
    }
    if (url.hostname === "api.moyasar.com") throw new Error("prepare-payment must not contact Moyasar");
    throw new Error(`unexpected mocked request: ${url}`);
  }, async () => {
    const replay = await handleRequest(request(checkout()));
    const replayBody = await replay.json();
    assert(replay.status === 200, "existing intent should be reusable");
    assert(replayBody.paymentId === "existing-payment", "must return the existing provider payment");
    assert(replayBody.amount === 1250, "replay must use the persisted amount");
    assert(!serviceCalls.some((call) => call.method === "POST"), "replay must not insert a second intent");

    existing = null;
    const fresh = await handleRequest(request(checkout()));
    const freshBody = await fresh.json();
    assert(fresh.status === 200, "valid checkout should prepare");
    assert(freshBody.amount === 1500, "fresh amount must use the server quote");
    const insert = serviceCalls.find((call) => call.method === "POST");
    assert(insert?.body?.user_id === user.id, "intent must be scoped to authenticated user");
    assert(insert?.body?.amount === 15, "intent must persist the server quote");
    assert((insert?.body?.checkout_payload as Record<string, unknown>)?.cart_revision === 1,
      "intent must persist the post-quote cart revision for idempotent finalization");
    assert(quoteCalls.every((call) => call.p_expected_cart_revision === 0),
      "quote must be conditional on the revision read by the Customer client");
    assert(typeof insert?.body?.payment_id === "string", "payment ID must be generated server-side");
  });
});

Deno.test("prepare payment rejects unauthenticated requests before backend access", async () => {
  let backendCalls = 0;
  await withMocks(async () => {
    backendCalls++;
    throw new Error("unauthenticated request reached backend");
  }, async () => {
    const response = await handleRequest(new Request("https://local.test", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(checkout()),
    }));
    assert(response.status === 401, "missing user should be unauthorized");
    assert(backendCalls === 0, "unauthorized request must not call backend");
  });
});

Deno.test("prepare payment answers browser preflight without backend access", async () => {
  const response = await handleRequest(new Request("https://local.test", {
    method: "OPTIONS",
    headers: {
      Origin: "http://127.0.0.1:8093",
      "Access-Control-Request-Method": "POST",
      "Access-Control-Request-Headers":
        "apikey, authorization, content-type, x-client-info",
    },
  }));
  assert(response.status === 204, "preflight should succeed without authentication");
  assert(response.headers.get("Access-Control-Allow-Origin") === "*", "preflight must allow browser origin");
  assert(response.headers.get("Access-Control-Allow-Methods") === "POST, OPTIONS", "preflight must allow POST");
});
