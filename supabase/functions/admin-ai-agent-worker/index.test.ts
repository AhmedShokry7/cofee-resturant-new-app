import { assertEquals } from "jsr:@std/assert@1";
import { createAgentWorkerHandler } from "./worker.ts";

const secret = "a".repeat(64);
function response(value: unknown, status = 200): Response {
  return new Response(JSON.stringify(value), { status });
}
function request(value: string): Request {
  return new Request("https://worker.test", {
    method: "POST",
    headers: { "x-admin-ai-agent-dispatch-secret": value },
    body: "{}",
  });
}

Deno.test("worker refuses requests without its dedicated internal secret", async () => {
  let calls = 0;
  const handler = createAgentWorkerHandler({
    env: (name) => ({
      ADMIN_AI_AGENT_DISPATCH_SECRET: secret,
      SUPABASE_URL: "https://project.test",
      SUPABASE_SERVICE_ROLE_KEY: "server-only",
    }[name]),
    fetch: async () => {
      calls++;
      return response(null);
    },
  });
  assertEquals((await handler(request("bad"))).status, 401);
  assertEquals(calls, 0);
});

Deno.test("worker claims one durable task and only calls the static read RPC", async () => {
  const paths: string[] = [];
  const claim = {
    task_run_id: "11111111-1111-4111-8111-111111111111",
    staff_user_id: "22222222-2222-4222-8222-222222222222",
    conversation_id: "owned-admin-chat",
    request_message_ordinal: 1,
    request_message_hash: "b".repeat(64),
    steps: [{
      stepKey: "step_metrics",
      tool: "get_order_metrics",
      risk: "read_only",
      dependsOn: [],
      arguments: {},
    }],
    allowed_tools: ["get_order_metrics"],
    allowed_branch_ids: ["33333333-3333-4333-8333-333333333333"],
    lease_owner_id: "44444444-4444-4444-8444-444444444444",
    lease_token: "55555555-5555-4555-8555-555555555555",
    lease_generation: 5,
    lease_expires_at: "2030-01-01T00:00:00Z",
    delegation_expires_at: "2030-01-01T00:00:00Z",
    provenance: "staff_scoped_agent_delegation",
  };
  const handler = createAgentWorkerHandler({
    env: (name) => ({
      ADMIN_AI_AGENT_DISPATCH_SECRET: secret,
      SUPABASE_URL: "https://project.test",
      SUPABASE_SERVICE_ROLE_KEY: "server-only",
    }[name]),
    now: () => new Date("2029-01-01T00:00:00Z"),
    fetch: async (input) => {
      const path = new URL(String(input)).pathname;
      paths.push(path);
      if (path.endsWith("task_worker_claim")) return response(claim);
      if (path.endsWith("task_lease_heartbeat")) {
        return response({ lease_generation: 5 });
      }
      if (path.endsWith("task_delegate_authorize")) {
        return response({
          authorized: true,
          task_run_id: claim.task_run_id,
          staff_user_id: claim.staff_user_id,
          tool_name: "get_order_metrics",
          branch_id: null,
          lease_generation: 5,
          expires_at: "2030-01-01T00:00:00Z",
          provenance: "staff_scoped_agent_delegation",
        });
      }
      if (path.endsWith("task_delegate_order_metrics")) {
        return response({ orders: 2 });
      }
      if (path.endsWith("task_step_checkpoint")) {
        return response({ provenance: "server_agent_task_execution" });
      }
      if (path.endsWith("task_delegate_result_checkpoint")) {
        return response({
          task_id: claim.task_run_id,
          state: "completed",
          provenance: "server_agent_task_execution",
        });
      }
      throw new Error("unexpected RPC");
    },
  });
  const result = await handler(request(secret));
  assertEquals(result.status, 200);
  const body = await result.json();
  assertEquals(body.status, "completed");
  assertEquals("outcomes" in body, false);
  assertEquals(paths.some((path) => path.endsWith("task_delegate_result_checkpoint")), true);
  assertEquals(
    paths.filter((path) => path.endsWith("task_delegate_order_metrics")).length,
    1,
  );
});

Deno.test("worker fails closed for missing service configuration", async () => {
  const handler = createAgentWorkerHandler({
    env: (name) =>
      name === "ADMIN_AI_AGENT_DISPATCH_SECRET" ? secret : undefined,
    fetch: async () => response(null),
  });
  assertEquals((await handler(request(secret))).status, 503);
});
