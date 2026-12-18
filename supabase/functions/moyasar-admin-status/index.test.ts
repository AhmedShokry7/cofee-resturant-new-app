import { handleRequest } from "./index.ts";

Deno.test("admin status exposes effective nonsecret configuration only to authorized RPC", async () => {
  const names = ["SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY",
    "SUPABASE_PUBLISHABLE_KEY", "MOYASAR_MODE", "MOYASAR_SECRET_KEY",
    "MOYASAR_WEBHOOK_SECRET_TOKEN", "MOYASAR_ENABLED_PAYMENT_METHODS"];
  const oldEnv = new Map(names.map((name) => [name, Deno.env.get(name)]));
  const oldFetch = globalThis.fetch;
  const secret = "sk_test_never_return_this_value";
  Deno.env.set("SUPABASE_URL", "https://fixture.supabase.co");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "fixture-role-key");
  Deno.env.set("SUPABASE_PUBLISHABLE_KEY", "fixture-public-key");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", secret);
  Deno.env.set("MOYASAR_WEBHOOK_SECRET_TOKEN", "webhook-secret-fixture");
  Deno.env.set("MOYASAR_ENABLED_PAYMENT_METHODS", "card,mada,apple_pay");
  globalThis.fetch = async (input, init) => {
    const url = new URL(String(input));
    if (url.pathname === "/auth/v1/user") return Response.json({ id: "staff-id" });
    if (url.pathname === "/rest/v1/rpc/admin_moyasar_control_status_v2") {
      if (new Headers(init?.headers).get("Authorization") !== "Bearer user-token") {
        throw new Error("staff JWT was not forwarded");
      }
      return Response.json({
        configuration: { available_methods: [
          { code: "card", active: true, online: true },
          { code: "apple_pay", active: true, online: true },
        ] },
        permissions: { view_global_config: true, manage_methods: true },
        workers: [], webhook: { visible: true, receipts: 0, failures: 0, duplicates: 0 },
      });
    }
    throw new Error(`unexpected request ${url}`);
  };
  try {
    const response = await handleRequest(new Request("https://fixture/functions/v1/moyasar-admin-status", {
      method: "POST",
      headers: { Authorization: "Bearer user-token" },
    }));
    const body = await response.text();
    if (response.status !== 200 || body.includes(secret) || body.includes("webhook-secret-fixture")) {
      throw new Error("runtime secrets were returned to Admin");
    }
    const value = JSON.parse(body);
    if (value.configuration.mode !== "sandbox" ||
        value.configuration.credentials_configured !== true ||
        value.configuration.webhook_configured !== true ||
        value.configuration.available_methods.find((m: any) => m.code === "apple_pay").server_enabled !== true) {
      throw new Error("effective runtime configuration was not reported");
    }
  } finally {
    globalThis.fetch = oldFetch;
    for (const [name, value] of oldEnv) {
      if (value === undefined) Deno.env.delete(name); else Deno.env.set(name, value);
    }
  }
});

Deno.test("admin status rejects a request without an authenticated user", async () => {
  const oldEnv = Deno.env.get("SUPABASE_URL");
  const oldFetch = globalThis.fetch;
  Deno.env.set("SUPABASE_URL", "https://fixture.supabase.co");
  globalThis.fetch = async () => new Response(null, { status: 401 });
  try {
    const response = await handleRequest(new Request("https://fixture/functions/v1/moyasar-admin-status", { method: "POST" }));
    if (response.status !== 401) throw new Error("anonymous runtime config was permitted");
  } finally {
    globalThis.fetch = oldFetch;
    if (oldEnv === undefined) Deno.env.delete("SUPABASE_URL"); else Deno.env.set("SUPABASE_URL", oldEnv);
  }
});
