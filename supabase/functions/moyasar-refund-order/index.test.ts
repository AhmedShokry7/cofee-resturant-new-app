import { handleRequest as refund } from "./index.ts";
import { handleRequest as partial } from "../moyasar-partial-refund/index.ts";
import { handleRequest as save } from "../moyasar-save-card/index.ts";
import { handleRequest as remove } from "../moyasar-delete-card/index.ts";
import { handleRequest as verify } from "../moyasar-verify-payment/index.ts";

for (const [name, handler] of Object.entries({ refund, partial, save, remove, verify })) {
  Deno.test(`${name} supports browser preflight but denies unauthenticated POST`, async () => {
    const url = "https://example.invalid/" + name;
    const headers = {
      Origin: "https://admin.example.invalid",
      "Access-Control-Request-Method": "POST",
      "Access-Control-Request-Headers": "authorization,apikey,x-client-info,content-type",
    };
    const response = await handler(new Request(url, { method: "OPTIONS", headers }));
    if (response.status !== 204 || response.body !== null) throw Error("Preflight refused");
    const allowed = response.headers.get("access-control-allow-headers")?.toLowerCase().split(/,\s*/);
    for (const header of headers["Access-Control-Request-Headers"].split(",")) {
      if (!allowed?.includes(header)) throw Error("Missing allowed header " + header);
    }
    if (!response.headers.get("access-control-allow-methods")?.includes("POST")) {
      throw Error("POST missing");
    }
    const denied = await handler(new Request(url, { method: "POST", body: "{}" }));
    if (denied.status !== 401 || denied.headers.get("access-control-allow-origin") !== "*") {
      throw Error("Must return a readable authentication error");
    }
    if (denied.headers.has("access-control-allow-credentials")) throw Error("Unexpected cookies");
  });
}

const orderId = "22222222-2222-4222-8222-222222222222";
const user = { id: "11111111-1111-4111-8111-111111111111" };
const envNames = ["SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY", "MOYASAR_MODE", "MOYASAR_SECRET_KEY"];

const handler = refund;

function request(refundMethod = "moyasar") {
  return new Request("https://local.test", {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: "Bearer synthetic-staff-token" },
    body: JSON.stringify({ order_id: orderId, refund_method: refundMethod, reason: "synthetic test" }),
  });
}

function assert(condition: unknown, message: string): asserts condition {
  if (!condition) throw new Error(message);
}

async function withMocks(fetchMock: typeof fetch, run: () => Promise<void>) {
  const previousEnv = new Map(envNames.map((name) => [name, Deno.env.get(name)]));
  const previousFetch = globalThis.fetch;
  Deno.env.set("SUPABASE_URL", "https://project.test");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "synthetic-service-key");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", "sk_test_synthetic-only");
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

function mockFetch(options: { provider?: "success" | "timeout" | "already_refunded"; paymentProvider?: "moyasar" | "pos_counter"; reused?: boolean }) {
  const serviceCalls: Array<{ path: string; body?: Record<string, unknown> }> = [];
  const userRpcCalls: string[] = [];
  let providerCalls = 0;
  const fetchMock: typeof fetch = async (input, init) => {
    const url = new URL(String(input));
    if (url.pathname === "/auth/v1/user") return Response.json(user);
    if (url.pathname === "/rest/v1/rpc/admin_prepare_order_refund") {
      userRpcCalls.push("admin_prepare_order_refund");
      return Response.json({
        provider: options.paymentProvider ?? "moyasar",
        amount: 10,
        currency_code: "SAR",
        transaction_id: "synthetic-transaction",
        provider_reference: "synthetic-charge",
      });
    }
    if (url.pathname === "/rest/v1/rpc/cancel_order") {
      userRpcCalls.push("cancel_order");
      return Response.json(null);
    }
    if (url.pathname.startsWith("/rest/v1/rpc/")) {
      const body = init?.body ? JSON.parse(String(init.body)) : undefined;
      serviceCalls.push({ path: url.pathname, body });
      if (url.pathname.endsWith("/moyasar_refund_was_dispatched")) return Response.json(options.reused === true);
      if (url.pathname === "/rest/v1/rpc/claim_payment_refund") {
        return Response.json({ status: "pending", refund_id: "synthetic-refund", reused: options.reused ?? false });
      }
      return Response.json(null);
    }
    if (url.hostname === "api.moyasar.com") {
      providerCalls++;
      if (init?.method === "POST") {
        if (options.provider === "timeout") throw new Error("synthetic timeout");
        return Response.json({ id: "synthetic-charge", amount: 1000, currency: "SAR", status: "refunded", refunded: 1000 });
      }
      return Response.json({ id: "synthetic-charge", status: options.provider === "already_refunded" ? "refunded" : "paid", amount: 1000,
        currency: "SAR", refunded: options.provider === "already_refunded" ? 1000 : 0 });
    }
    throw new Error(`unexpected mocked request: ${url}`);
  };
  return { fetchMock, serviceCalls, userRpcCalls, get providerCalls() { return providerCalls; } };
}

Deno.test("refund handler authorizes and settles only confirmed or staff-attested refunds", async () => {
  if (!handler) throw new Error("refund handler was not captured from Deno.serve");
  await withMocks(async () => { throw new Error("unauthenticated request reached backend"); }, async () => {
    const response = await handler!(new Request("https://local.test", { method: "POST", body: "{}" }));
    assert(response.status === 401, "unauthenticated refund should be rejected");
  });

  const success = mockFetch({ provider: "success" });
  await withMocks(success.fetchMock, async () => {
    const response = await handler!(request());
    const body = await response.json();
    assert(response.status === 200 && body.status === "cancelled", "confirmed refund should cancel order");
    assert(success.providerCalls === 2, "refund should fetch provider state before posting");
    assert(success.serviceCalls.map((call) => call.path).join(",") === "/rest/v1/rpc/claim_payment_refund,/rest/v1/rpc/identify_moyasar_refund,/rest/v1/rpc/mark_moyasar_refund_dispatched,/rest/v1/rpc/complete_payment_refund,/rest/v1/rpc/finalize_moyasar_refunded_order", "refund must reserve, identify, mark dispatch, record and finalize");
    assert(success.userRpcCalls.join(",") === "admin_prepare_order_refund", "refund must require staff authorization");
  });

  const timeout = mockFetch({ provider: "timeout" });
  await withMocks(timeout.fetchMock, async () => {
    const response = await handler!(request());
    const body = await response.json();
    assert(response.status === 409 && body.error === "refund_confirmation_pending", "ambiguous provider result remains pending");
    const completion = timeout.serviceCalls.find((call) => call.path === "/rest/v1/rpc/complete_payment_refund");
    assert(completion?.body?.p_status === "unknown", "ambiguous refund should be quarantined");
    assert(!timeout.userRpcCalls.includes("cancel_order"), "unconfirmed refund must not cancel order");
  });

  const repeated = mockFetch({ reused: true });
  await withMocks(repeated.fetchMock, async () => {
    const response = await handler!(request());
    assert(response.status === 409, "reused unresolved refund must remain pending");
    assert(repeated.providerCalls === 1, "reused refund may fetch but must not POST");
    assert(!repeated.serviceCalls.some((call) => call.path === "/rest/v1/rpc/complete_payment_refund"), "reused unresolved refund stays unconfirmed");
  });

  const unrelated = mockFetch({ provider: "already_refunded" });
  await withMocks(unrelated.fetchMock, async () => {
    const response = await handler!(request());
    assert(response.status === 409 && unrelated.providerCalls === 1,
      "a fresh claim cannot take credit for an external refund");
  });

  const recovered = mockFetch({ provider: "already_refunded", reused: true });
  await withMocks(recovered.fetchMock, async () => {
    const response = await handler!(request());
    assert(response.status === 200, "lost refund response should recover from provider cumulative amount");
    assert(recovered.providerCalls === 1, "recovery must not issue another refund POST");
  });

  const counter = mockFetch({ paymentProvider: "pos_counter" });
  await withMocks(counter.fetchMock, async () => {
    const response = await handler!(request("counter"));
    const body = await response.json();
    assert(response.status === 200 && body.provider === "pos_counter", "counter refund should use dedicated RPC");
    assert(counter.providerCalls === 0, "counter refund must never contact Moyasar");
    assert(counter.serviceCalls[0]?.path === "/rest/v1/rpc/admin_complete_pos_counter_refund", "counter refund uses staff-confirmation RPC");
    assert(counter.userRpcCalls.includes("cancel_order"), "cancellation follows recorded counter refund");
  });
});
