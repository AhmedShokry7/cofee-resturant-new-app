import { assertEquals } from "jsr:@std/assert@1";
import { createDispatcherHandler } from "./dispatcher.ts";

const token = "a".repeat(64);

function result(value: unknown, status = 200): Response {
  return new Response(JSON.stringify(value), {
    status,
    headers: { "content-type": "application/json" },
  });
}

function request(dispatchToken: string): Request {
  return new Request("https://dispatch.test", {
    method: "POST",
    headers: { "x-admin-ai-dispatch-token": dispatchToken },
    body: "{}",
  });
}

Deno.test("dispatcher rejects missing and malformed internal credentials", async () => {
  let calls = 0;
  const handler = createDispatcherHandler({
    env: (name) => ({
      SUPABASE_URL: "https://project.supabase.co",
      SUPABASE_SERVICE_ROLE_KEY: "server-only-key",
    }[name]),
    fetch: async () => {
      calls++;
      return result(true);
    },
  });
  assertEquals((await handler(request(""))).status, 401);
  assertEquals((await handler(request("short"))).status, 401);
  assertEquals(calls, 0);
});

Deno.test("dispatcher verifies token in database and returns idle without a due job", async () => {
  const calls: string[] = [];
  const handler = createDispatcherHandler({
    env: (name) => ({
      SUPABASE_URL: "https://project.supabase.co",
      SUPABASE_SERVICE_ROLE_KEY: "server-only-key",
    }[name]),
    fetch: async (input, init) => {
      const path = new URL(String(input)).pathname;
      calls.push(path);
      const body = JSON.parse(String(init?.body)) as Record<string, unknown>;
      if (path.endsWith("dispatch_authorize")) {
        assertEquals(body.p_token, token);
        return result(true);
      }
      if (path.endsWith("dispatch_claim")) {
        assertEquals(body, { p_job_id: null, p_require_enabled: true });
        return result(null);
      }
      throw new Error(`unexpected ${path}`);
    },
  });
  const response = await handler(request(token));
  assertEquals(response.status, 200);
  assertEquals(await response.json(), { ok: true, status: "idle" });
  assertEquals(calls.length, 2);
});

Deno.test("dispatcher does not treat a malformed claim response as idle", async () => {
  const handler = createDispatcherHandler({
    env: () => "https://project.test",
    fetch: async (input) =>
      String(input).endsWith("dispatch_authorize")
        ? result(true)
        : new Response("{"),
  });
  const response = await handler(request(token));
  assertEquals(response.status, 503);
  assertEquals(await response.json(), { error: "dispatch_claim_invalid" });
});

Deno.test("dispatcher refuses an invalid stored token before claiming a job", async () => {
  let claimCalls = 0;
  const handler = createDispatcherHandler({
    env: (name) => ({
      SUPABASE_URL: "https://project.supabase.co",
      SUPABASE_SERVICE_ROLE_KEY: "server-only-key",
    }[name]),
    fetch: async (input) => {
      if (String(input).endsWith("dispatch_authorize")) return result(false);
      claimCalls++;
      return result(null);
    },
  });
  const response = await handler(request(token));
  assertEquals(response.status, 401);
  assertEquals(claimCalls, 0);
});
