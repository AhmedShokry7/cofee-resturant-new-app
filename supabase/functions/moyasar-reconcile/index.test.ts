import { handleRequest, reconcileCandidate } from "./index.ts";

const paymentId = "a6fc1e70-d080-4eb7-9570-9d6e5a267b9e";
const userId = "b7fc1e70-d080-4eb7-9570-9d6e5a267b9e";

async function withFixture(
  fetchMock: typeof fetch,
  run: () => Promise<void>,
) {
  const names = ["SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY", "MOYASAR_MODE", "MOYASAR_SECRET_KEY", "MOYASAR_RECONCILE_SECRET"];
  const previous = new Map(names.map((name) => [name, Deno.env.get(name)]));
  const originalFetch = globalThis.fetch;
  Deno.env.set("SUPABASE_URL", "https://fixture.supabase.co");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "synthetic-service-key");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", "sk_test_fixture");
  Deno.env.set("MOYASAR_RECONCILE_SECRET", "synthetic-reconcile-secret");
  globalThis.fetch = fetchMock;
  try { await run(); } finally {
    globalThis.fetch = originalFetch;
    for (const [name, value] of previous) {
      if (value === undefined) Deno.env.delete(name);
      else Deno.env.set(name, value);
    }
  }
}

function checkoutCandidate() {
  return {
    kind: "checkout" as const, payment_id: paymentId, entity_id: paymentId,
    amount: 10, currency_code: "SAR", status: "captured", user_id: userId,
  };
}

Deno.test("paid checkout survives a finalizer crash and is finalized on reconciliation retry", async () => {
  let finalizerCalls = 0;
  let providerWrites = 0;
  await withFixture(async (input, init) => {
    const url = new URL(String(input));
    if (url.hostname === "api.moyasar.com") {
      if (init?.method && init.method !== "GET") providerWrites++;
      return Response.json({ id: paymentId, amount: 1000, currency: "SAR", status: "paid" });
    }
    if (url.pathname === "/rest/v1/rpc/finalize_moyasar_checkout") {
      finalizerCalls++;
      return finalizerCalls === 1
        ? Response.json({ code: "injected_crash" }, { status: 503 })
        : Response.json({ order_id: "synthetic-order", order_number: "101",
          grand_total: 10, payment_status: "paid" });
    }
    if (url.pathname === "/rest/v1/moyasar_checkout_intents" ||
        url.pathname === "/rest/v1/moyasar_reconciliation_issues") {
      return new Response(null, { status: 204 });
    }
    throw new Error(`Unexpected fixture request: ${url}`);
  }, async () => {
    const first = await reconcileCandidate(checkoutCandidate());
    const second = await reconcileCandidate(checkoutCandidate());
    if (first !== "paid_unfinalized" || second !== "finalized") {
      throw new Error(`Unexpected recovery sequence: ${first}, ${second}`);
    }
    if (finalizerCalls !== 2 || providerWrites !== 0) {
      throw new Error("Recovery must retry finalization without issuing a charge or refund");
    }
  });
});

Deno.test("lost refund response is confirmed by cumulative provider amount without a second refund", async () => {
  let completions = 0;
  let providerWrites = 0;
  await withFixture(async (input, init) => {
    const url = new URL(String(input));
    if (url.hostname === "api.moyasar.com") {
      if (init?.method && init.method !== "GET") providerWrites++;
      return Response.json({ id: paymentId, amount: 1000, currency: "SAR",
        status: "refunded", refunded: 500 });
    }
    if (url.pathname === "/rest/v1/rpc/complete_payment_refund") {
      completions++;
      const body = JSON.parse(String(init?.body));
      if (body.p_confirmed_amount !== 3) throw new Error("Wrong refund amount");
      return Response.json({ ok: true });
    }
    if (url.pathname === "/rest/v1/moyasar_reconciliation_issues") {
      return new Response(null, { status: 204 });
    }
    throw new Error(`Unexpected fixture request: ${url}`);
  }, async () => {
    const result = await reconcileCandidate({
      kind: "refund", payment_id: paymentId,
      entity_id: "c6fc1e70-d080-4eb7-9570-9d6e5a267b9e",
      amount: 10, currency_code: "SAR", status: "unknown",
      prior_refunded: 2, refund_amount: 3, request_started: true,
    });
    if (result !== "refunded" || completions !== 1 || providerWrites !== 0) {
      throw new Error("Unknown refund was not safely recovered");
    }
  });
});

Deno.test("provider outage keeps a payment unknown and never starts another charge", async () => {
  let providerCalls = 0;
  let finalizerCalls = 0;
  await withFixture(async (input) => {
    const url = new URL(String(input));
    if (url.hostname === "api.moyasar.com") {
      providerCalls++;
      throw new Error("injected provider timeout");
    }
    if (url.pathname === "/rest/v1/moyasar_reconciliation_issues") {
      return new Response(null, { status: 204 });
    }
    finalizerCalls++;
    throw new Error(`Unexpected fixture request: ${url}`);
  }, async () => {
    const result = await reconcileCandidate(checkoutCandidate());
    if (result !== "unknown" || providerCalls !== 1 || finalizerCalls !== 0) {
      throw new Error("Provider outage incorrectly settled an unknown payment");
    }
  });
});

Deno.test("a stale checkout missing from Moyasar is failed without finalizing an order", async () => {
  let intentPatches = 0;
  let issuePatches = 0;
  let finalizerCalls = 0;
  await withFixture(async (input, init) => {
    const url = new URL(String(input));
    if (url.hostname === "api.moyasar.com") {
      return new Response(JSON.stringify({ error: "not found" }), { status: 404 });
    }
    if (url.pathname === "/rest/v1/moyasar_checkout_intents") {
      if (init?.method === "PATCH") {
        intentPatches++;
        return Response.json([{ payment_id: paymentId, status: "failed" }]);
      }
      return Response.json([{
        payment_id: paymentId,
        status: "pending",
        order_id: null,
        created_at: new Date(Date.now() - 10 * 60 * 1000).toISOString(),
      }]);
    }
    if (url.pathname === "/rest/v1/payment_transactions") {
      return Response.json([]);
    }
    if (url.pathname === "/rest/v1/moyasar_reconciliation_issues") {
      if (init?.method === "PATCH") issuePatches++;
      return new Response(null, { status: 204 });
    }
    if (url.pathname === "/rest/v1/rpc/finalize_moyasar_checkout") {
      finalizerCalls++;
      return Response.json({ order_id: "unexpected" });
    }
    throw new Error(`Unexpected fixture request: ${url}`);
  }, async () => {
    const result = await reconcileCandidate({
      ...checkoutCandidate(),
      status: "pending",
    });
    if (result !== "failed_unsubmitted" || intentPatches !== 1 ||
        issuePatches !== 1 || finalizerCalls !== 0) {
      throw new Error(
        `Stale checkout result=${result}, intent=${intentPatches}, ` +
          `issues=${issuePatches}, finalizers=${finalizerCalls}`,
      );
    }
  });
});

Deno.test("an unmarked external refund is a discrepancy, not a confirmed claim", async () => {
  let completions = 0;
  await withFixture(async (input) => {
    const url = new URL(String(input));
    if (url.hostname === "api.moyasar.com") {
      return Response.json({ id: paymentId, amount: 1000, currency: "SAR",
        status: "refunded", refunded: 300 });
    }
    if (url.pathname === "/rest/v1/rpc/complete_payment_refund") {
      completions++;
      return Response.json({ fully_refunded: false });
    }
    if (url.pathname === "/rest/v1/moyasar_reconciliation_issues") {
      return new Response(null, { status: 204 });
    }
    throw new Error(`Unexpected fixture request: ${url}`);
  }, async () => {
    const result = await reconcileCandidate({
      kind: "refund", payment_id: paymentId,
      entity_id: "c6fc1e70-d080-4eb7-9570-9d6e5a267b9e",
      amount: 10, currency_code: "SAR", status: "pending",
      prior_refunded: 0, refund_amount: 3, request_started: false,
    });
    if (result !== "discrepancy" || completions !== 0) {
      throw new Error("Unmarked provider refund was incorrectly attributed");
    }
  });
});

Deno.test("a confirmed refund finishes cancellation after the original request disappears", async () => {
  let cancellations = 0;
  let providerCalls = 0;
  await withFixture(async (input) => {
    const url = new URL(String(input));
    if (url.hostname === "api.moyasar.com") {
      providerCalls++;
      throw new Error("no provider call required after ledger confirmation");
    }
    if (url.pathname === "/rest/v1/rpc/finalize_moyasar_refunded_order") {
      cancellations++;
      return Response.json({ status: "cancelled" });
    }
    if (url.pathname === "/rest/v1/moyasar_reconciliation_issues") {
      return new Response(null, { status: 204 });
    }
    throw new Error(`Unexpected fixture request: ${url}`);
  }, async () => {
    const result = await reconcileCandidate({
      kind: "refund_finalization", payment_id: paymentId,
      entity_id: "c6fc1e70-d080-4eb7-9570-9d6e5a267b9e",
      amount: 10, currency_code: "SAR", status: "succeeded",
    });
    if (result !== "order_cancelled" || cancellations !== 1 || providerCalls !== 0) {
      throw new Error("Confirmed refund did not finish without a second provider call");
    }
  });
});

Deno.test("scheduler endpoint requires its secret before reading payment data", async () => {
  await withFixture(async () => {
    throw new Error("Unauthorized scheduler reached the database");
  }, async () => {
    const response = await handleRequest(new Request("https://fixture.invalid", {
      method: "POST", headers: { "x-reconcile-secret": "wrong" },
    }));
    if (response.status !== 401) throw new Error("Scheduler authentication failed");
  });
});
