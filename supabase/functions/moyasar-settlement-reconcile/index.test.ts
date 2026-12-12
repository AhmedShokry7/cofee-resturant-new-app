import { handleRequest, lineFields, settlementFields } from "./index.ts";

const settlementId = "3fa85f64-5717-4562-b3fc-2c963f66afa6";
const paymentId = "a6fc1e70-d080-4eb7-9570-9d6e5a267b9e";
const settlement = {
  id: settlementId, currency: "SAR", source_currency: "SAR",
  invoicing_currency: "SAR", amount: 960, fee: 4, tax: 1,
  invoicing_fee: 4, invoicing_tax: 1, settlement_count: 1,
  created_at: "2026-12-12T00:00:00Z", source: { number: "4111111111111111" },
};
const line = {
  payment_id: paymentId, type: "payment", currency: "SAR",
  source_currency: "SAR", invoicing_currency: "SAR",
  payment_amount: 1000, amount: 960, settlement_amount: 960,
  fee: 40, tax: 5, invoicing_fee: 40, invoicing_tax: 5,
  transacted_at: "2026-12-11T00:00:00Z",
  source: { number: "4111111111111111" }, ip: "127.0.0.1",
};

function assert(value: boolean, message: string) {
  if (!value) throw new Error(message);
}

Deno.test("settlement parser permits only documented non-sensitive fields", () => {
  const saved = settlementFields(settlement);
  const savedLine = lineFields(line);
  assert(!JSON.stringify(saved).includes("411111"), "card data copied from settlement");
  assert(!JSON.stringify(savedLine).includes("411111"), "card data copied from line");
  assert(!JSON.stringify(savedLine).includes("127.0.0.1"), "payer IP copied");
  assert(savedLine.settlement_amount === 960, "net amount lost");
});

Deno.test("leased scan resumes after outage and never posts to Moyasar", async () => {
  const originalFetch = globalThis.fetch;
  const names = ["SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY", "MOYASAR_MODE",
    "MOYASAR_SECRET_KEY", "MOYASAR_RECONCILE_SECRET"];
  const previous = names.map((name) => [name, Deno.env.get(name)] as const);
  Deno.env.set("SUPABASE_URL", "https://fixture.supabase.co");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "fixture-service-role");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", "sk_test_fixture");
  Deno.env.set("MOYASAR_RECONCILE_SECRET", "fixture-reconcile-secret");
  let providerUnavailable = true;
  let pageCursor = 1;
  let settlementCursor = 1;
  const calls: string[] = [];
  globalThis.fetch = async (input, init) => {
    const url = String(input);
    calls.push(`${init?.method ?? "GET"} ${url}`);
    if (url.includes("api.moyasar.com")) {
      assert((init?.method ?? "GET") === "GET", "provider mutation attempted");
      if (providerUnavailable) throw new Error("fixture outage");
      if (url.includes(`/settlements?page=${pageCursor}&`)) {
        return Response.json({ settlements: [settlement], meta: {
          current_page: pageCursor, next_page: null, total_pages: 1,
        }});
      }
      return Response.json({ lines: [line], meta: {
        current_page: settlementCursor, next_page: null, total_pages: 1,
      }});
    }
    if (url.endsWith("/rpc/claim_moyasar_settlement_scan")) {
      return Response.json({ lease_id: paymentId, next_page: pageCursor,
        next_index: 0, scan_cutoff: "2026-12-12T00:00:00Z" });
    }
    if (url.endsWith("/rpc/moyasar_settlement_next_page")) {
      return Response.json(settlementCursor);
    }
    if (url.endsWith("/rpc/record_moyasar_settlement_page")) {
      const body = JSON.parse(String(init?.body));
      assert(!JSON.stringify(body).includes("411111"), "sensitive provider data persisted");
      settlementCursor = 2;
      return Response.json({ status: "recorded" });
    }
    if (url.endsWith("/rpc/finish_moyasar_settlement_scan")) {
      const body = JSON.parse(String(init?.body));
      pageCursor = body.p_next_page;
      return Response.json(null);
    }
    return Response.json({ status: "complete", issues: 0 });
  };
  try {
    const request = () => new Request("https://fixture/functions/v1/reconcile", {
      method: "POST", headers: { "x-reconcile-secret": "fixture-reconcile-secret" },
    });
    const first = await handleRequest(request());
    assert(first.status === 503, "provider outage was treated as success");
    assert(pageCursor === 1, "cursor advanced after outage");
    providerUnavailable = false;
    const second = await handleRequest(request());
    assert(second.status === 200, "scan did not recover");
    assert(calls.some((call) => call.includes("/rpc/finalize_moyasar_settlement")),
      "settlement was not finalized");
    assert(calls.filter((call) => call.includes("api.moyasar.com") &&
      call.startsWith("POST")).length === 0, "provider write occurred");
  } finally {
    globalThis.fetch = originalFetch;
    for (const [name, value] of previous) {
      if (value === undefined) Deno.env.delete(name); else Deno.env.set(name, value);
    }
  }
});
