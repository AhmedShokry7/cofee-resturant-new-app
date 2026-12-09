import { assert, assertEquals } from "jsr:@std/assert";
import { handleRequest, identifyCatalogCaller } from "./index.ts";
import type { CallerIdentity } from "../_shared/assistant-guard.ts";

const userIdentity: CallerIdentity = { kind: "user", key: "user:customer-1" };
const guestIdentity: CallerIdentity = {
  kind: "guest",
  key: "guest:8a9f1c",
};
const resetAt = "2026-12-07T04:00:00.000Z";

function createHarness(options: {
  identity?: CallerIdentity;
  quota?: unknown;
  quotaError?: unknown;
  search?: unknown;
  searchError?: unknown;
} = {}) {
  const calls: { name: string; args: Record<string, unknown> }[] = [];
  const telemetry: Record<string, string | number | null>[] = [];
  const deps = {
    identify: async () => options.identity ?? userIdentity,
    now: () => new Date("2026-12-07T03:00:00.000Z"),
    telemetry: (metrics: Record<string, string | number | null>) =>
      telemetry.push(metrics),
    store: {
      rpc: async (name: string, args: Record<string, unknown>) => {
        calls.push({ name, args });
        if (name === "increment_catalog_search_rate_limit") {
          return {
            data: options.quota ??
              [{ allowed: true, remaining: 119, reset_at: resetAt }],
            error: options.quotaError ?? null,
          };
        }
        return {
          data: options.search ?? [{ id: "product-1" }],
          error: options.searchError ?? null,
        };
      },
    },
  };
  return { deps: deps as any, calls, telemetry };
}

function request(body: unknown, method = "POST"): Request {
  return new Request("https://example.test/catalog-search", {
    method,
    headers: { "Content-Type": "application/json" },
    body: method === "POST" ? JSON.stringify(body) : undefined,
  });
}

Deno.test("the public bearer key is identified as a guest without an Auth call", async () => {
  let authLookups = 0;
  const req = new Request("https://example.test/catalog-search", {
    headers: {
      Authorization: "Bearer public-key",
      "cf-connecting-ip": "203.0.113.9",
    },
  });
  const identity = await identifyCatalogCaller(
    req,
    ["public-key"],
    async () => {
      authLookups++;
      return null;
    },
  );

  assertEquals(identity.kind, "guest");
  assertEquals(authLookups, 0);
});

Deno.test("a non-public bearer token is verified before assigning user quota", async () => {
  let authLookups = 0;
  const req = new Request("https://example.test/catalog-search", {
    headers: { Authorization: "Bearer user-access-token" },
  });
  const identity = await identifyCatalogCaller(
    req,
    ["public-key"],
    async () => {
      authLookups++;
      return { id: "customer-1" };
    },
  );

  assertEquals(identity.kind, "user");
  assertEquals(identity.key, "user:customer-1");
  assertEquals(authLookups, 1);
});

Deno.test("catalog search returns the bounded, parsed result rows", async () => {
  const { deps, calls, telemetry } = createHarness({ identity: guestIdentity });
  const response = await handleRequest(request({ query: " latte " }), deps);
  assertEquals(response.status, 200);
  assertEquals(await response.json(), [{ id: "product-1" }]);
  assertEquals(calls.map((call) => call.name), [
    "increment_catalog_search_rate_limit",
    "search_products",
  ]);
  assertEquals(calls[0].args.p_limit, 60);
  assertEquals(calls[0].args.p_bucket_key, "catalog-search:guest:8a9f1c");
  assertEquals(calls[1].args.p_query, "latte");
  assertEquals(calls[1].args.p_page_size, 100);
  assertEquals(telemetry.length, 1);
  assertEquals(telemetry[0].result_count, 1);
  assertEquals(typeof telemetry[0].quota_rpc_ms, "number");
  assertEquals(typeof telemetry[0].search_rpc_ms, "number");
  assertEquals(typeof telemetry[0].response_bytes, "number");
});

Deno.test("a signed-in customer uses the customer quota", async () => {
  const { deps, calls } = createHarness();
  const response = await handleRequest(request({}), deps);
  assertEquals(response.status, 200);
  assertEquals(calls[0].args.p_limit, 120);
  assertEquals(calls[0].args.p_bucket_key, "catalog-search:user:customer-1");
});

Deno.test("quota exhaustion blocks search before the catalogue RPC", async () => {
  const { deps, calls } = createHarness({
    quota: [{ allowed: false, remaining: 0, reset_at: resetAt }],
  });
  const response = await handleRequest(request({ query: "latte" }), deps);
  assertEquals(response.status, 429);
  assertEquals(response.headers.get("Retry-After"), "3600");
  assertEquals(calls.map((call) => call.name), [
    "increment_catalog_search_rate_limit",
  ]);
});

Deno.test("a counter error fails closed and does not expose database details", async () => {
  const { deps } = createHarness({
    quotaError: { message: "private db detail" },
  });
  const response = await handleRequest(request({ query: "latte" }), deps);
  assertEquals(response.status, 503);
  const body = await response.text();
  assert(body.includes("temporarily unavailable"));
  assertEquals(body.includes("private db detail"), false);
});

Deno.test("a malformed counter answer is not treated as an allowance", async () => {
  const { deps, calls } = createHarness({ quota: [{ remaining: 100 }] });
  const response = await handleRequest(request({}), deps);
  assertEquals(response.status, 503);
  assertEquals(calls.length, 1);
});

Deno.test("an unidentified guest is refused without touching the counter", async () => {
  const { deps, calls } = createHarness({
    identity: { kind: "unidentified", key: null },
  });
  const response = await handleRequest(request({}), deps);
  assertEquals(response.status, 503);
  assertEquals(calls.length, 0);
});

Deno.test("invalid and unbounded inputs are rejected before consuming quota", async () => {
  const invalid = [
    { page: 0 },
    { pageSize: 101 },
    { query: "x".repeat(121) },
    { sort: "p_query); drop table catalog.products; --" },
    { branchId: "not-a-uuid" },
    { minPrice: 100, maxPrice: 1 },
  ];
  for (const body of invalid) {
    const { deps, calls } = createHarness();
    const response = await handleRequest(request(body), deps);
    assertEquals(response.status, 400, JSON.stringify(body));
    assertEquals(calls.length, 0, JSON.stringify(body));
  }
});

Deno.test("only POST requests are accepted", async () => {
  const { deps, calls } = createHarness();
  const response = await handleRequest(request({}, "GET"), deps);
  assertEquals(response.status, 405);
  assertEquals(response.headers.get("Access-Control-Allow-Origin"), "*");
  assertEquals(calls.length, 0);
});

Deno.test("browser preflight accepts the Supabase invoke headers", async () => {
  const { deps, calls } = createHarness();
  const req = new Request("https://example.test/catalog-search", {
    method: "OPTIONS",
    headers: {
      Origin: "http://127.0.0.1:8093",
      "Access-Control-Request-Method": "POST",
      "Access-Control-Request-Headers":
        "apikey, authorization, content-type, x-client-info",
    },
  });

  const response = await handleRequest(req, deps);
  assertEquals(response.status, 204);
  assertEquals(response.headers.get("Access-Control-Allow-Origin"), "*");
  assertEquals(response.headers.get("Access-Control-Allow-Methods"), "POST, OPTIONS");
  assertEquals(
    response.headers.get("Access-Control-Allow-Headers"),
    "authorization, x-client-info, apikey, content-type",
  );
  assertEquals(calls.length, 0);
});

Deno.test("search responses include browser CORS headers", async () => {
  const { deps } = createHarness();
  const response = await handleRequest(request({ query: "latte" }), deps);
  assertEquals(response.status, 200);
  assertEquals(response.headers.get("Access-Control-Allow-Origin"), "*");
});

Deno.test("catalogue RPC errors are masked from the caller", async () => {
  const { deps } = createHarness({
    searchError: { message: "private db detail" },
  });
  const response = await handleRequest(request({}), deps);
  assertEquals(response.status, 503);
  assertEquals((await response.text()).includes("private db detail"), false);
});
