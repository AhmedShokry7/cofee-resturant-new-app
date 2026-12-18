import { handleRequest } from "./index.ts";

const orderId = "22222222-2222-4222-8222-222222222222";
const requestId = "33333333-3333-4333-8333-333333333333";
const paymentId = "44444444-4444-4444-8444-444444444444";

async function fixture(
  mode: "success" | "lost_response" | "reused_unknown" | "recovered" | "wrong_currency" | "external",
  run: (read: () => { posts: number; completions: string[] }) => Promise<void>,
) {
  const names = ["SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY", "MOYASAR_MODE", "MOYASAR_SECRET_KEY"];
  const previous = new Map(names.map((name) => [name, Deno.env.get(name)]));
  const originalFetch = globalThis.fetch;
  let posts = 0;
  const completions: string[] = [];
  Deno.env.set("SUPABASE_URL", "https://fixture.supabase.co");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "fixture-service");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", "sk_test_fixture");
  globalThis.fetch = async (input, init) => {
    const url = new URL(String(input));
    if (url.pathname === "/auth/v1/user") return Response.json({ id: "staff-fixture" });
    if (url.pathname === "/rest/v1/rpc/admin_prepare_moyasar_partial_refund") {
      return Response.json({ transaction_id: "tx-fixture", provider_reference: paymentId,
        transaction_amount: 10, prior_refunded: 2, remaining_amount: 8,
        currency_code: "SAR", order_id: orderId });
    }
    if (url.pathname === "/rest/v1/rpc/claim_payment_refund") {
      return Response.json({ refund_id: "refund-fixture", status: "pending",
        reused: mode === "reused_unknown" || mode === "recovered" });
    }
    if (url.pathname === "/rest/v1/rpc/identify_moyasar_refund") return Response.json(null);
    if (url.pathname.endsWith("/moyasar_refund_was_dispatched")) return Response.json(mode === "recovered");
    if (url.pathname === "/rest/v1/rpc/mark_moyasar_refund_dispatched") return Response.json(null);
    if (url.pathname === "/rest/v1/rpc/complete_payment_refund") {
      completions.push(JSON.parse(String(init?.body)).p_status);
      return Response.json({ fully_refunded: false });
    }
    if (url.hostname === "api.moyasar.com") {
      if (init?.method === "POST") {
        posts++;
        if (mode === "lost_response") throw new Error("injected timeout after provider accepted refund");
        return Response.json({ id: paymentId, amount: 1000, currency: mode === "wrong_currency" ? "USD" : "SAR",
          status: "paid", refunded: 500 });
      }
      return Response.json({ id: paymentId, amount: 1000, currency: "SAR",
        status: "paid", refunded: mode === "recovered" || mode === "external" ? 500 : 200 });
    }
    throw new Error(`Unexpected fixture request: ${url}`);
  };
  try { await run(() => ({ posts, completions })); } finally {
    globalThis.fetch = originalFetch;
    for (const [name, value] of previous) {
      if (value === undefined) Deno.env.delete(name); else Deno.env.set(name, value);
    }
  }
}

function request(amountMinor = 300) {
  return new Request("https://fixture.invalid", {
    method: "POST",
    headers: { Authorization: "Bearer fixture", "Content-Type": "application/json" },
    body: JSON.stringify({ order_id: orderId, amount_minor: amountMinor,
      request_id: requestId }),
  });
}

Deno.test("partial refund posts only the reserved amount and leaves order open", async () => {
  await fixture("success", async (read) => {
    const response = await handleRequest(request());
    const body = await response.json();
    if (response.status !== 200 || body.status !== "partially_refunded" ||
        read().posts !== 1 || read().completions.join() !== "succeeded") {
      throw new Error("Partial refund did not settle exactly once");
    }
  });
});

Deno.test("lost partial refund response stays unknown and a reused claim never reposts", async () => {
  await fixture("lost_response", async (read) => {
    const response = await handleRequest(request());
    if (response.status !== 409 || read().posts !== 1 ||
        read().completions.join() !== "unknown") {
      throw new Error("Lost refund response was not quarantined");
    }
  });
  await fixture("reused_unknown", async (read) => {
    const response = await handleRequest(request());
    if (response.status !== 409 || read().posts !== 0 || read().completions.length !== 0) {
      throw new Error("Reused unknown refund issued another provider POST");
    }
  });
  await fixture("recovered", async (read) => {
    const response = await handleRequest(request());
    if (response.status !== 200 || read().posts !== 0 ||
        read().completions.join() !== "succeeded") {
      throw new Error("Prior partial refund was not recovered from Moyasar cumulative amount");
    }
  });
});

Deno.test("external or mismatched refunds never settle a partial claim", async () => {
  for (const mode of ["external", "wrong_currency"] as const) {
    await fixture(mode, async (read) => {
      const response = await handleRequest(request());
      if (response.status !== 409 || read().completions.includes("succeeded") ||
          read().posts !== (mode === "external" ? 0 : 1)) throw new Error(mode);
    });
  }
});

Deno.test("partial refund cannot consume the full remaining balance", async () => {
  await fixture("success", async (read) => {
    const response = await handleRequest(request(800));
    if (response.status !== 400 || read().posts !== 0) {
      throw new Error("Partial action accepted a full-balance refund");
    }
  });
});
