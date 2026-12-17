import {
  handleRequest,
  isExpiredUnsubmittedCheckoutIntent,
  intentStatusUpdatePath,
  monotonicPaymentStatus,
  normalizedStatus,
  paymentMatchesTransaction,
  UNATTEMPTED_CHECKOUT_GRACE_MS,
} from "./index.ts";

const checkoutPaymentId = "a6fc1e70-d080-4eb7-9570-9d6e5a267b9e";
const checkoutUserId = "b7fc1e70-d080-4eb7-9570-9d6e5a267b9e";

async function verifyRefundingCheckout(refunded: number) {
  const envNames = [
    "SUPABASE_URL",
    "SUPABASE_SERVICE_ROLE_KEY",
    "MOYASAR_MODE",
    "MOYASAR_SECRET_KEY",
  ];
  const oldEnv = new Map(envNames.map((name) => [name, Deno.env.get(name)]));
  const oldFetch = globalThis.fetch;
  let completionCalls = 0;
  let refundCalls = 0;
  let finalizerCalls = 0;
  Deno.env.set("SUPABASE_URL", "https://project.test");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "service-test-key");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", "sk_test_unit-test-secret");
  globalThis.fetch = async (input, init) => {
    const url = new URL(String(input));
    if (url.pathname === "/auth/v1/user") {
      return Response.json({ id: checkoutUserId });
    }
    if (url.pathname === "/rest/v1/moyasar_checkout_intents") {
      return Response.json([{
        payment_id: checkoutPaymentId,
        user_id: checkoutUserId,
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
    if (url.pathname === "/rest/v1/rpc/finalize_moyasar_checkout") {
      finalizerCalls++;
      return Response.json({ order_id: "unexpected" });
    }
    if (url.hostname === "api.moyasar.com") {
      if (url.pathname.endsWith("/refund")) refundCalls++;
      return Response.json({
        id: checkoutPaymentId,
        amount: 1000,
        currency: "SAR",
        status: refunded >= 1000 ? "refunded" : "captured",
        refunded,
      });
    }
    throw new Error(`Unexpected mocked request: ${url}`);
  };
  try {
    const response = await handleRequest(
      new Request("https://local.test/verify", {
        method: "POST",
        headers: { Authorization: "Bearer test-user-token" },
        body: JSON.stringify({ paymentId: checkoutPaymentId }),
      }),
    );
    return {
      response,
      completionCalls,
      refundCalls,
      finalizerCalls,
    };
  } finally {
    globalThis.fetch = oldFetch;
    for (const [name, value] of oldEnv) {
      if (value === undefined) Deno.env.delete(name);
      else Deno.env.set(name, value);
    }
  }
}

async function verifyMissingCheckout(options: {
  createdAt: string;
  providerStatus: number;
  transactions?: unknown[];
}) {
  const envNames = [
    "SUPABASE_URL",
    "SUPABASE_SERVICE_ROLE_KEY",
    "MOYASAR_MODE",
    "MOYASAR_SECRET_KEY",
  ];
  const oldEnv = new Map(envNames.map((name) => [name, Deno.env.get(name)]));
  const oldFetch = globalThis.fetch;
  const writes: string[] = [];
  Deno.env.set("SUPABASE_URL", "https://project.test");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "service-test-key");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", "sk_test_unit-test-secret");
  globalThis.fetch = async (input, init) => {
    const url = new URL(String(input));
    if (url.pathname === "/auth/v1/user") {
      return Response.json({ id: checkoutUserId });
    }
    if (url.pathname === "/rest/v1/moyasar_checkout_intents") {
      if (init?.method === "PATCH") {
        writes.push("intent_failed");
        return Response.json([{
          payment_id: checkoutPaymentId,
          status: "failed",
          order_id: null,
        }]);
      }
      return Response.json([{
        payment_id: checkoutPaymentId,
        user_id: checkoutUserId,
        amount: 10,
        currency_code: "SAR",
        status: "pending",
        order_id: null,
        created_at: options.createdAt,
      }]);
    }
    if (url.pathname === "/rest/v1/payment_transactions") {
      return Response.json(options.transactions ?? []);
    }
    if (url.pathname === "/rest/v1/moyasar_reconciliation_issues") {
      if (init?.method === "PATCH") writes.push("issue_resolved");
      return new Response(null, { status: 204 });
    }
    if (url.hostname === "api.moyasar.com") {
      return new Response(JSON.stringify({ error: "not found" }), {
        status: options.providerStatus,
      });
    }
    throw new Error(`Unexpected mocked request: ${url}`);
  };
  try {
    const response = await handleRequest(
      new Request("https://local.test/verify", {
        method: "POST",
        headers: { Authorization: "Bearer test-user-token" },
        body: JSON.stringify({ paymentId: checkoutPaymentId }),
      }),
    );
    return { response, writes };
  } finally {
    globalThis.fetch = oldFetch;
    for (const [name, value] of oldEnv) {
      if (value === undefined) Deno.env.delete(name);
      else Deno.env.set(name, value);
    }
  }
}

function assertEquals(actual: unknown, expected: unknown): void {
  if (actual !== expected) {
    throw new Error(`Expected ${String(expected)}, got ${String(actual)}`);
  }
}

Deno.test("missing, over-precise and unsafe totals cannot verify", () => {
  for (const amount of [null, false, "", "0.001", "1.005", 1e18, -1]) {
    const tx = { amount, currency_code: "SAR" };
    for (const minor of [0, 1, 100, 101, 1e20]) {
      assertEquals(paymentMatchesTransaction(
        { id: "p", amount: minor, currency: "SAR" }, tx, "p"), false);
    }
  }
});

Deno.test("Moyasar payment must match server price, currency, and ID", () => {
  const id = "a6fc1e70-d080-4eb7-9570-9d6e5a267b9e";
  const tx = { amount: 12.5, currency_code: "SAR" };
  const payment = { id, amount: 1250, currency: "SAR" };
  assertEquals(paymentMatchesTransaction(payment, tx, id), true);
  assertEquals(
    paymentMatchesTransaction({ ...payment, amount: 1249 }, tx, id),
    false,
  );
  assertEquals(
    paymentMatchesTransaction({ ...payment, currency: "USD" }, tx, id),
    false,
  );
  assertEquals(
    paymentMatchesTransaction(payment, tx, "another-payment-id"),
    false,
  );
});

Deno.test("Moyasar minor units handle three and zero decimal currencies", () => {
  assertEquals(
    paymentMatchesTransaction(
      { id: "jod-id", amount: 12345, currency: "JOD" },
      { amount: 12.345, currency_code: "JOD" },
      "jod-id",
    ),
    true,
  );
  assertEquals(
    paymentMatchesTransaction(
      { id: "jpy-id", amount: 10, currency: "JPY" },
      { amount: 10, currency_code: "JPY" },
      "jpy-id",
    ),
    true,
  );
});

Deno.test("Only completed Moyasar payments are captured", () => {
  assertEquals(normalizedStatus("paid"), "captured");
  assertEquals(normalizedStatus("failed"), "failed");
  assertEquals(normalizedStatus("expired"), "failed");
  assertEquals(normalizedStatus("initiated"), "pending");
  assertEquals(normalizedStatus("authorized"), "pending");
});

Deno.test("A captured payment cannot be downgraded by a stale verification", () => {
  assertEquals(monotonicPaymentStatus("captured", "initiated"), "captured");
  assertEquals(monotonicPaymentStatus("captured", "failed"), "captured");
  assertEquals(monotonicPaymentStatus("pending", "failed"), "failed");
  assertEquals(monotonicPaymentStatus("failed", "initiated"), "failed");
  assertEquals(monotonicPaymentStatus("failed", "paid"), "captured");
  assertEquals(monotonicPaymentStatus("pending", "paid"), "captured");
});

Deno.test("Pending intent updates cannot replace failed, captured, or finalized state", () => {
  const path = intentStatusUpdatePath("payment/id", "pending");
  assertEquals(
    path,
    "/moyasar_checkout_intents?payment_id=eq.payment%2Fid" +
      "&status=in.(pending)",
  );
});

Deno.test("Failed and captured updates may advance only pending or failed intents", () => {
  const failedPath = intentStatusUpdatePath("payment-id", "failed");
  const capturedPath = intentStatusUpdatePath("payment-id", "captured");
  const allowed = "&status=in.(pending,failed)";
  assertEquals(failedPath.endsWith(allowed), true);
  assertEquals(capturedPath.endsWith(allowed), true);
  assertEquals(failedPath.includes("captured"), false);
  assertEquals(capturedPath.includes("finalized"), false);
});

Deno.test("only an old pending checkout without an order is eligible for expiry", () => {
  const now = Date.now();
  const old = new Date(now - UNATTEMPTED_CHECKOUT_GRACE_MS - 1).toISOString();
  const recent = new Date(now - 1000).toISOString();
  assertEquals(isExpiredUnsubmittedCheckoutIntent({
    status: "pending", created_at: old, order_id: null,
  }, now), true);
  assertEquals(isExpiredUnsubmittedCheckoutIntent({
    status: "pending", created_at: recent, order_id: null,
  }, now), false);
  assertEquals(isExpiredUnsubmittedCheckoutIntent({
    status: "captured", created_at: old, order_id: null,
  }, now), false);
  assertEquals(isExpiredUnsubmittedCheckoutIntent({
    status: "pending", created_at: old, order_id: "order-1",
  }, now), false);
});

Deno.test("a stale provider 404 retires only the unused checkout reservation", async () => {
  const result = await verifyMissingCheckout({
    createdAt: new Date(Date.now() - UNATTEMPTED_CHECKOUT_GRACE_MS - 1000)
      .toISOString(),
    providerStatus: 404,
  });
  assertEquals(result.response.status, 200);
  assertEquals(result.writes.includes("intent_failed"), true);
  assertEquals(result.writes.includes("issue_resolved"), true);
  const body = await result.response.json();
  assertEquals(body.status, "failed");
  assertEquals(body.verified, false);
  assertEquals(body.reason, "provider_payment_not_found");
});

Deno.test("a fresh provider 404 remains pending so the same given ID can be retried", async () => {
  const result = await verifyMissingCheckout({
    createdAt: new Date(Date.now() - 1000).toISOString(),
    providerStatus: 404,
  });
  assertEquals(result.response.status, 503);
  assertEquals(result.writes.length, 0);
});

Deno.test("provider timeouts and existing payment rows never release an intent", async () => {
  const old = new Date(Date.now() - UNATTEMPTED_CHECKOUT_GRACE_MS - 1000)
    .toISOString();
  const timeout = await verifyMissingCheckout({
    createdAt: old,
    providerStatus: 503,
  });
  assertEquals(timeout.response.status, 502);
  assertEquals(timeout.writes.length, 0);

  const transaction = await verifyMissingCheckout({
    createdAt: old,
    providerStatus: 404,
    transactions: [{ id: "existing-transaction" }],
  });
  assertEquals(transaction.response.status, 503);
  assertEquals(transaction.writes.length, 0);
});

Deno.test("An unresolved checkout refund cannot race into order finalization", async () => {
  const result = await verifyRefundingCheckout(0);
  assertEquals(result.response.status, 503);
  assertEquals(result.completionCalls, 0);
  assertEquals(result.refundCalls, 0);
  assertEquals(result.finalizerCalls, 0);
});

Deno.test("A confirmed checkout refund settles its claim without finalizing an order", async () => {
  const result = await verifyRefundingCheckout(1000);
  assertEquals(result.response.status, 200);
  assertEquals(result.completionCalls, 1);
  assertEquals(result.refundCalls, 0);
  assertEquals(result.finalizerCalls, 0);
  const body = await result.response.json();
  assertEquals(body.status, "refunded");
  assertEquals(body.verified, false);
});
