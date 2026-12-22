import { handleRequest as preparePayment } from "../moyasar-prepare-payment/index.ts";
import { handleRequest as chargeSavedCard } from "../moyasar-charge-saved-card/index.ts";

const userId = "b7fc1e70-d080-4eb7-9570-9d6e5a267b9e";
const branchId = "c7fc1e70-d080-4eb7-9570-9d6e5a267b9e";
const savedCardId = "d7fc1e70-d080-4eb7-9570-9d6e5a267b9e";
const paymentId = "a6fc1e70-d080-4eb7-9570-9d6e5a267b9e";

async function runGuard(kind: "prepare" | "saved_card") {
  const envNames = [
    "SUPABASE_URL",
    "SUPABASE_SERVICE_ROLE_KEY",
    "MOYASAR_MODE",
    "MOYASAR_SECRET_KEY",
  ];
  const oldEnv = new Map(envNames.map((name) => [name, Deno.env.get(name)]));
  const oldFetch = globalThis.fetch;
  const calls: Array<{ pathname: string; hostname: string; method: string }> =
    [];
  Deno.env.set("SUPABASE_URL", "https://project.test");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "service-test-key");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", "sk_test_synthetic");
  globalThis.fetch = async (input, init) => {
    const url = new URL(String(input));
    calls.push({
      pathname: url.pathname,
      hostname: url.hostname,
      method: String(init?.method ?? "GET").toUpperCase(),
    });
    if (url.pathname === "/auth/v1/user") {
      return Response.json({ id: userId });
    }
    if (url.pathname === "/rest/v1/rpc/require_customer_verification") {
      return Response.json({ ok: true, policy_version: 1 });
    }
    if (url.pathname === "/rest/v1/saved_card_provider") {
      return Response.json([{
        id: savedCardId,
        user_id: userId,
        provider: "moyasar",
        moyasar_token_id: "token-test",
        is_active: true,
      }]);
    }
    if (url.pathname === "/rest/v1/rpc/quote_checkout") {
      return Response.json([{
        grand_total: 10,
        currency_code: "SAR",
        cart_revision: 1,
      }]);
    }
    if (url.pathname === "/rest/v1/rpc/moyasar_payment_entry_gate") {
      return Response.json({ suspended: false });
    }
    if (url.pathname === "/rest/v1/payment_methods") {
      return Response.json([{
        id: "method-test",
        code: "card",
        is_online: true,
        is_active: true,
      }]);
    }
    if (url.pathname === "/rest/v1/rpc/reserve_moyasar_checkout_intent") {
      return Response.json({
        payment_id: paymentId,
        amount: 10,
        currency_code: "SAR",
        status: "refunding",
        same_checkout: true,
        reused: true,
      });
    }
    if (url.hostname === "api.moyasar.com") {
      throw new Error("A quarantined checkout must not contact Moyasar");
    }
    throw new Error(`Unexpected mocked request: ${url}`);
  };
  try {
    const request = new Request("https://local.test", {
      method: "POST",
      headers: { Authorization: "Bearer user-test-token" },
      body: JSON.stringify(
        kind === "prepare"
          ? {
            mode: "sandbox",
            checkout: {
              branch_id: branchId,
              expected_total: 10,
              lines: [{ product_id: "product-test", quantity: 1 }],
              fulfillment_type: "pickup",
              payment_method_code: "card",
              idempotency_key: "checkout-key-test",
              cart_revision: 0,
            },
          }
          : {
            mode: "sandbox",
            savedCardId,
            checkout: {
              branch_id: branchId,
              expected_total: 10,
              lines: [{ product_id: "product-test", quantity: 1 }],
              fulfillment_type: "pickup",
              payment_method_code: "card",
              idempotency_key: "checkout-key-test",
              cart_revision: 0,
            },
          },
      ),
    });
    const response = await (kind === "prepare"
      ? preparePayment(request)
      : chargeSavedCard(request));
    if (!calls.some((call) => call.pathname.endsWith("/reserve_moyasar_checkout_intent"))) {
      throw new Error("Refunding guard fixture never reached the reservation");
    }
    return { response, calls };
  } finally {
    globalThis.fetch = oldFetch;
    for (const [name, value] of oldEnv) {
      if (value === undefined) Deno.env.delete(name);
      else Deno.env.set(name, value);
    }
  }
}

Deno.test("checkout preparation blocks a key with an unresolved refund", async () => {
  const { response, calls } = await runGuard("prepare");
  if (response.status !== 409) {
    throw new Error(`Unexpected status ${response.status}`);
  }
  if (
    calls.some((call) =>
      call.pathname === "/rest/v1/moyasar_checkout_intents" &&
      call.method !== "GET"
    )
  ) {
    throw new Error("A second checkout intent was inserted");
  }
  if (calls.some((call) => call.hostname === "api.moyasar.com")) {
    throw new Error("A second provider payment was created");
  }
});

Deno.test("saved-card charging blocks a key with an unresolved refund", async () => {
  const { response, calls } = await runGuard("saved_card");
  if (response.status !== 409) {
    throw new Error(`Unexpected status ${response.status}`);
  }
  if (
    calls.some((call) =>
      call.pathname === "/rest/v1/moyasar_checkout_intents" &&
      call.method !== "GET"
    )
  ) {
    throw new Error("A second checkout intent was inserted");
  }
  if (calls.some((call) => call.hostname === "api.moyasar.com")) {
    throw new Error("A second provider payment was created");
  }
});
