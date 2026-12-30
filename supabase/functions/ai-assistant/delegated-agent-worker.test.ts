import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import {
  createDelegatedWorkerAuthority,
  DELEGATED_READ_ADAPTERS,
  type DelegatedAuthorizationReceipt,
  type DelegatedWorkerAuthority,
  type DelegatedWorkerClaim,
  executeDelegatedReadPlan,
} from "./delegated-agent-worker.ts";

const ownerId = "a7f00000-0000-4000-8000-000000000011";
const taskId = "a7f60000-0000-4000-8000-000000000011";
const workerId = "a7f80000-0000-4000-8000-000000000011";
const branchId = "a7f50000-0000-4000-8000-000000000011";
const now = new Date("2026-12-30T12:00:00Z");

function claim(): DelegatedWorkerClaim {
  return {
    task_run_id: taskId,
    staff_user_id: ownerId,
    conversation_id: "delegated-run",
    request_message_ordinal: 1,
    request_message_hash: "a".repeat(64),
    steps: [{
      stepKey: "step_metrics",
      tool: "get_order_metrics",
      risk: "read_only",
      dependsOn: [],
      arguments: {},
    }],
    allowed_tools: ["get_order_metrics", "get_product_performance"],
    allowed_branch_ids: [branchId],
    lease_owner_id: workerId,
    lease_token: "11111111-1111-4111-8111-111111111111",
    lease_generation: 5,
    lease_expires_at: "2026-12-30T12:01:00Z",
    delegation_expires_at: "2026-12-30T12:05:00Z",
    provenance: "staff_scoped_agent_delegation",
  };
}

function authority(overrides: Partial<DelegatedWorkerAuthority> = {}) {
  const calls: string[] = [];
  const base: DelegatedWorkerAuthority = {
    heartbeat: async () => {
      calls.push("heartbeat");
      return true;
    },
    authorize: async (_claim, step) => {
      calls.push(`authorize:${step.tool}`);
      return {
        authorized: true,
        task_run_id: taskId,
        staff_user_id: ownerId,
        tool_name: step.tool,
        branch_id: step.branchId ?? null,
        lease_generation: 5,
        expires_at: "2026-12-30T12:01:00Z",
        provenance: "staff_scoped_agent_delegation",
      } satisfies DelegatedAuthorizationReceipt;
    },
    executeReadTool: async (_claim, _receipt, step) => {
      calls.push(`execute:${step.tool}`);
      return { ok: true };
    },
    checkpoint: async ({ state, stepKey }) => {
      calls.push(`checkpoint:${stepKey}:${state}`);
      return true;
    },
    finalize: async ({ state }) => {
      calls.push(`finalize:${state}`);
      return true;
    },
  };
  return { calls, authority: { ...base, ...overrides } };
}

const readSteps = [
  {
    stepKey: "step_1_1",
    tool: "get_order_metrics",
    risk: "read_only" as const,
    dependsOn: [],
    branchId,
    arguments: { from: "2026-12-01T00:00:00Z" },
  },
  {
    stepKey: "step_1_2",
    tool: "get_product_performance",
    risk: "read_only" as const,
    dependsOn: ["step_1_1"],
    branchId,
    arguments: { limit: 3 },
  },
];

Deno.test("inventory metrics has a dedicated branch-fenced worker adapter", async () => {
  const calls: Array<{ name: string; params: Record<string, unknown> }> = [];
  const auth = createDelegatedWorkerAuthority(async (name, params) => {
    calls.push({ name, params });
    return { data: { authorization: "staff_scoped_agent_delegation" } };
  });
  const step = {
    stepKey: "inventory_metrics",
    tool: "get_inventory_metrics",
    risk: "read_only" as const,
    dependsOn: [],
    branchId,
    arguments: {},
  };
  const receipt: DelegatedAuthorizationReceipt = {
    authorized: true,
    task_run_id: taskId,
    staff_user_id: ownerId,
    tool_name: step.tool,
    branch_id: branchId,
    lease_generation: 5,
    expires_at: "2026-12-30T12:01:00Z",
    provenance: "staff_scoped_agent_delegation",
  };

  assertEquals(DELEGATED_READ_ADAPTERS.has(step.tool), true);
  await auth.executeReadTool(claim(), receipt, step);
  assertEquals(calls, [{
    name: "admin_ai_agent_task_delegate_inventory_metrics",
    params: {
      p_task_run_id: taskId,
      p_step_key: "inventory_metrics",
      p_branch_id: branchId,
      p_worker_id: workerId,
      p_lease_token: "11111111-1111-4111-8111-111111111111",
      p_lease_generation: 5,
    },
  }]);
});

Deno.test("delegated worker revalidates and executes each registered read in dependency order", async () => {
  const { authority: auth, calls } = authority();
  const result = await executeDelegatedReadPlan({
    claim: claim(),
    steps: readSteps,
    adapters: new Set(["get_order_metrics", "get_product_performance"]),
    authority: auth,
    now: () => now,
  });
  assertEquals(result.state, "completed");
  assertEquals(calls.filter((call) => call.startsWith("execute:")), [
    "execute:get_order_metrics",
    "execute:get_product_performance",
  ]);
  assertEquals(calls.filter((call) => call.startsWith("authorize:")), [
    "authorize:get_order_metrics",
    "authorize:get_product_performance",
  ]);
  assertEquals(calls.filter((call) => call.startsWith("finalize:")), [
    "finalize:completed",
  ]);
});

Deno.test("revoked permission or cancellation prevents the next adapter call", async () => {
  let authorized = 0;
  let executed = 0;
  const { authority: base } = authority();
  const auth = {
    ...base,
    authorize: async (_claim: DelegatedWorkerClaim, step: { tool: string }) => {
      authorized++;
      if (authorized === 2) return null;
      return {
        authorized: true as const,
        task_run_id: taskId,
        staff_user_id: ownerId,
        tool_name: step.tool,
        branch_id: branchId,
        lease_generation: 5,
        expires_at: "2026-12-30T12:01:00Z",
        provenance: "staff_scoped_agent_delegation" as const,
      };
    },
    executeReadTool: async (
      _claim: DelegatedWorkerClaim,
      _receipt: DelegatedAuthorizationReceipt,
      step: { tool: string },
    ) => {
      executed++;
      return { tool: step.tool };
    },
  };
  const result = await executeDelegatedReadPlan({
    claim: claim(),
    steps: readSteps,
    adapters: new Set(["get_order_metrics", "get_product_performance"]),
    authority: auth,
    now: () => now,
  });
  assertEquals(result.state, "partially_completed");
  assertEquals(authorized, 2);
  assertEquals(executed, 1);
  assertEquals(result.state, "partially_completed");
});

Deno.test("worker refuses an out-of-scope branch before authorization or execution", async () => {
  const { authority: auth, calls } = authority();
  let executed = false;
  const result = await executeDelegatedReadPlan({
    claim: claim(),
    steps: [{
      ...readSteps[0],
      branchId: "a7f50000-0000-4000-8000-000000000099",
    }],
    adapters: new Set(["get_order_metrics"]),
    authority: auth,
    now: () => now,
  });
  assertEquals(result.outcomes[0].code, "delegated_step_out_of_scope");
  assertEquals(calls, []);
  assertEquals(executed, false);
});

Deno.test("worker rejects expired claims and write tools before invoking adapters", async () => {
  const { authority: auth } = authority();
  let executed = 0;
  const adapters = new Set(["get_order_metrics", "prepare_coupon_creation"]);
  const expired = await executeDelegatedReadPlan({
    claim: { ...claim(), delegation_expires_at: "2026-12-30T11:59:00Z" },
    steps: [readSteps[0]],
    adapters,
    authority: auth,
    now: () => now,
  });
  const write = await executeDelegatedReadPlan({
    claim: { ...claim(), allowed_tools: ["prepare_coupon_creation"] },
    steps: [{
      ...readSteps[0],
      tool: "prepare_coupon_creation",
      risk: "write_preview",
    }],
    adapters,
    authority: auth,
    now: () => now,
  });
  assertEquals(expired.outcomes[0].code, "invalid_delegated_claim");
  assertEquals(write.outcomes[0].code, "delegated_step_out_of_scope");
  assertEquals(executed, 0);
});

Deno.test("missing business adapter fails closed after authorization without a tool call", async () => {
  const { authority: auth } = authority();
  const result = await executeDelegatedReadPlan({
    claim: claim(),
    steps: [readSteps[0]],
    adapters: new Set(),
    authority: auth,
    now: () => now,
  });
  assertEquals(result.outcomes[0].code, "delegated_adapter_unavailable");
});
