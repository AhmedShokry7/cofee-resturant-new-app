import { handleRequest, serverEnabledPaymentMethods } from "./index.ts";

const user = { id: "11111111-1111-4111-8111-111111111111" };
const branch = "22222222-2222-4222-8222-222222222222";
const envNames = [
  "SUPABASE_URL",
  "SUPABASE_SERVICE_ROLE_KEY",
  "MOYASAR_MODE",
  "MOYASAR_SECRET_KEY",
  "MOYASAR_ENABLED_PAYMENT_METHODS",
  "MOYASAR_MERCHANT_VERIFIED_METHODS",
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
    assert(quoteBody?.p_fulfillment_type === "delivery", "server quote must bind delivery fulfillment");
    assert(reservationBody?.p_checkout_payload && (reservationBody.p_checkout_payload as Record<string, unknown>).fulfillment_type === "delivery", "immutable payment reservation must bind delivery fulfillment");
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
