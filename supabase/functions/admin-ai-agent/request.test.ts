import {
  assertEquals,
  assertMatch,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import { handleAdminAgentRequest } from "./request.ts";

Deno.test("admin request boundary correlates malformed JSON without logging its body", async () => {
  const response = await handleAdminAgentRequest(
    new Request("https://example.test/admin-ai-agent", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: "not-json-private-marker",
    }),
    async () => {
      throw new Error("malformed request must not reach the agent");
    },
  );

  assertEquals(response.status, 400);
  const body = await response.json();
  assertEquals(body.errorCode, "invalid_json");
  assertMatch(body.correlationId, /^[0-9a-f-]{36}$/i);
  assertEquals(response.headers.get("X-Correlation-ID"), body.correlationId);
});

Deno.test("admin request boundary correlates valid requests into the agent pipeline", async () => {
  let passedCorrelationId: string | undefined;
  const response = await handleAdminAgentRequest(
    new Request("https://example.test/admin-ai-agent", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        messages: [{ role: "user", content: "read-only" }],
      }),
    }),
    async (request, _deps, correlationId) => {
      passedCorrelationId = correlationId;
      const requestBody = await request.json();
      assertEquals(requestBody.assistantMode, "admin_agent");
      return new Response(JSON.stringify({ ok: true }), { status: 200 });
    },
  );

  assertEquals(response.status, 200);
  assertMatch(passedCorrelationId ?? "", /^[0-9a-f-]{36}$/i);
  assertEquals(response.headers.get("X-Correlation-ID"), passedCorrelationId);
});

Deno.test("admin request boundary gives unsupported methods a safe correlated code", async () => {
  const response = await handleAdminAgentRequest(
    new Request("https://example.test/admin-ai-agent", { method: "PUT" }),
    async () => {
      throw new Error("unsupported method must not reach the agent");
    },
  );

  assertEquals(response.status, 405);
  const body = await response.json();
  assertEquals(body.errorCode, "method_not_allowed");
  assertEquals(response.headers.get("X-Correlation-ID"), body.correlationId);
});

Deno.test("real admin assistant handler accepts the browser preflight", async () => {
  const response = await handleAdminAgentRequest(
    new Request("https://example.test/admin-ai-agent", { method: "OPTIONS" }),
  );
  assertEquals(response.status, 204);
  assertEquals(response.body, null);
  assertEquals(response.headers.get("Access-Control-Allow-Origin"), "*");
  assertEquals(Boolean(response.headers.get("X-Correlation-ID")), true);
});

Deno.test("admin request CORS allows the isolated evaluation session header", async () => {
  const response = await handleAdminAgentRequest(
    new Request("https://example.test/admin-ai-agent", { method: "OPTIONS" }),
    async () => new Response(null, { status: 204 }),
  );

  assertEquals(response.status, 204);
  assertEquals(
    response.headers.get("Access-Control-Allow-Headers")?.includes(
      "x-ai-evaluation-authorization",
    ),
    true,
  );
});
