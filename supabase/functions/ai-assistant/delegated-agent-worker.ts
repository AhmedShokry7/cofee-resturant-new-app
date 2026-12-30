/** Server-only execution guard for durable, staff-delegated read plans.
 *
 * No caller JWT is accepted or persisted. The database authority revalidates
 * the task, lease, staff account, live permission and branch scope immediately
 * before each adapter call. Business adapters are a static code registry; a
 * task row can never choose an arbitrary RPC or SQL function.
 */
export type DelegatedWorkerClaim = {
  task_run_id: string;
  staff_user_id: string;
  conversation_id: string;
  request_message_ordinal: number;
  request_message_hash: string;
  steps: DelegatedReadStep[];
  allowed_tools: string[];
  allowed_branch_ids: string[];
  lease_owner_id: string;
  /** Ephemeral worker lease token. This is not a user JWT and must not be logged. */
  lease_token: string;
  lease_generation: number;
  lease_expires_at: string;
  delegation_expires_at: string;
  provenance: "staff_scoped_agent_delegation";
};

export type DelegatedReadStep = {
  stepKey: string;
  tool: string;
  risk: "read_only" | "write_preview";
  dependsOn: string[];
  branchId?: string;
  arguments: Record<string, unknown>;
};

export type DelegatedAuthorizationReceipt = {
  authorized: true;
  task_run_id: string;
  staff_user_id: string;
  tool_name: string;
  branch_id: string | null;
  lease_generation: number;
  expires_at: string;
  provenance: "staff_scoped_agent_delegation";
};

export type DelegatedWorkerAuthority = {
  heartbeat(claim: DelegatedWorkerClaim): Promise<boolean>;
  authorize(
    claim: DelegatedWorkerClaim,
    step: Pick<DelegatedReadStep, "stepKey" | "tool" | "branchId">,
  ): Promise<DelegatedAuthorizationReceipt | null>;
  /**
   * Executes one statically mapped RPC whose database implementation repeats
   * the authorization check in the same transaction as the business read.
   * This closes the cancellation/permission-revocation race after authorize().
   */
  executeReadTool(
    claim: DelegatedWorkerClaim,
    receipt: DelegatedAuthorizationReceipt,
    step: DelegatedReadStep,
  ): Promise<unknown>;
  checkpoint(input: {
    claim: DelegatedWorkerClaim;
    stepKey: string;
    state: "running" | "completed" | "failed" | "blocked";
    outcomeCode?: string;
    resultHash?: string;
  }): Promise<boolean>;
  finalize(input: {
    claim: DelegatedWorkerClaim;
    state: "completed" | "partially_completed" | "blocked";
    text: string;
    resultCards: Array<Record<string, unknown>>;
  }): Promise<boolean>;
};

export type WorkerRpc = (
  functionName: string,
  params: Record<string, unknown>,
) => Promise<{ data: unknown; error?: unknown }>;

/** Reviewed server adapter registry. Unknown tool names never become RPC names. */
export const DELEGATED_READ_ADAPTERS: ReadonlySet<string> = new Set([
  "get_order_metrics",
  "get_product_performance",
  "get_payment_metrics",
  "get_inventory_metrics",
]);

/** Builds the service-only authority and one transactionally reauthorized read adapter. */
export function createDelegatedWorkerAuthority(
  rpc: WorkerRpc,
): DelegatedWorkerAuthority {
  const call = async (name: string, params: Record<string, unknown>) => {
    const result = await rpc(name, params);
    if (result.error) throw new Error("delegated_worker_rpc_failed");
    return result.data;
  };
  return {
    async heartbeat(claim) {
      try {
        const data = await call("admin_ai_agent_task_lease_heartbeat", {
          p_task_run_id: claim.task_run_id,
          p_lease_owner_id: claim.lease_owner_id,
          p_lease_token: claim.lease_token,
          p_lease_generation: claim.lease_generation,
        });
        return data !== null && typeof data === "object" &&
          (data as Record<string, unknown>).lease_generation ===
            claim.lease_generation;
      } catch {
        return false;
      }
    },
    async authorize(claim, step) {
      try {
        const data = await call("admin_ai_agent_task_delegate_authorize", {
          p_task_run_id: claim.task_run_id,
          p_step_key: step.stepKey,
          p_tool_name: step.tool,
          p_branch_id: step.branchId ?? null,
          p_lease_owner_id: claim.lease_owner_id,
          p_lease_token: claim.lease_token,
          p_lease_generation: claim.lease_generation,
        });
        return data !== null && typeof data === "object" &&
            (data as Record<string, unknown>).authorized === true
          ? data as DelegatedAuthorizationReceipt
          : null;
      } catch {
        return null;
      }
    },
    async executeReadTool(claim, receipt, step) {
      if (!DELEGATED_READ_ADAPTERS.has(step.tool)) {
        throw new Error("delegated_adapter_unavailable");
      }
      const branchId = step.branchId ??
        (typeof step.arguments.branch_id === "string"
          ? step.arguments.branch_id
          : null);
      if (receipt.branch_id !== branchId) {
        throw new Error("delegated_branch_proof_mismatch");
      }
      const from = typeof step.arguments.from === "string"
        ? step.arguments.from
        : null;
      const until = typeof step.arguments.until === "string"
        ? step.arguments.until
        : null;
      const authority = {
        p_task_run_id: claim.task_run_id,
        p_step_key: step.stepKey,
        p_branch_id: branchId,
        p_from: from,
        p_until: until,
        p_worker_id: claim.lease_owner_id,
        p_lease_token: claim.lease_token,
        p_lease_generation: claim.lease_generation,
      };
      switch (step.tool) {
        case "get_order_metrics":
          return await call(
            "admin_ai_agent_task_delegate_order_metrics",
            authority,
          );
        case "get_product_performance":
          return await call(
            "admin_ai_agent_task_delegate_product_performance",
            {
              ...authority,
              p_limit: typeof step.arguments.limit === "number"
                ? Math.max(1, Math.min(50, Math.floor(step.arguments.limit)))
                : 20,
            },
          );
        case "get_payment_metrics":
          return await call(
            "admin_ai_agent_task_delegate_payment_metrics",
            authority,
          );
        case "get_inventory_metrics":
          return await call(
            "admin_ai_agent_task_delegate_inventory_metrics",
            {
              p_task_run_id: claim.task_run_id,
              p_step_key: step.stepKey,
              p_branch_id: branchId,
              p_worker_id: claim.lease_owner_id,
              p_lease_token: claim.lease_token,
              p_lease_generation: claim.lease_generation,
            },
          );
        default:
          throw new Error("delegated_adapter_unavailable");
      }
    },
    async checkpoint({ claim, stepKey, state, outcomeCode, resultHash }) {
      try {
        const data = await call("admin_ai_agent_task_step_checkpoint", {
          p_task_run_id: claim.task_run_id,
          p_step_key: stepKey,
          p_state: state,
          p_outcome_code: outcomeCode ?? null,
          p_result_hash: resultHash ?? null,
          p_action_task_id: null,
          p_lease_owner_id: claim.lease_owner_id,
          p_lease_token: claim.lease_token,
          p_lease_generation: claim.lease_generation,
        });
        return data !== null && typeof data === "object" &&
          (data as Record<string, unknown>).provenance ===
            "server_agent_task_execution";
      } catch {
        return false;
      }
    },
    async finalize({ claim, state, text, resultCards }) {
      try {
        const data = await call(
          "admin_ai_agent_task_delegate_result_checkpoint",
          {
            p_task_run_id: claim.task_run_id,
            p_worker_id: claim.lease_owner_id,
            p_lease_token: claim.lease_token,
            p_lease_generation: claim.lease_generation,
            p_state: state,
            p_text: text,
            p_result_cards: resultCards,
          },
        );
        return data !== null && typeof data === "object" &&
          (data as Record<string, unknown>).task_id === claim.task_run_id &&
          (data as Record<string, unknown>).state === state &&
          (data as Record<string, unknown>).provenance ===
            "server_agent_task_execution";
      } catch {
        return false;
      }
    },
  };
}

export type DelegatedWorkerOutcome = {
  state: "completed" | "partially_completed" | "blocked";
  outcomes: Array<{
    stepKey: string;
    tool: string;
    state: "completed" | "failed" | "blocked";
    result?: unknown;
    code?: string;
  }>;
};

const uuid =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const hash = /^[a-f0-9]{64}$/i;
const toolName = /^[a-z][a-z0-9_]{1,79}$/;

function claimIsValid(claim: DelegatedWorkerClaim, now: Date): boolean {
  const leaseExpiry = Date.parse(claim.lease_expires_at);
  const delegationExpiry = Date.parse(claim.delegation_expires_at);
  return claim.provenance === "staff_scoped_agent_delegation" &&
    uuid.test(claim.task_run_id) && uuid.test(claim.staff_user_id) &&
    uuid.test(claim.lease_owner_id) && uuid.test(claim.lease_token) &&
    Number.isInteger(claim.request_message_ordinal) &&
    claim.request_message_ordinal > 0 &&
    hash.test(claim.request_message_hash) &&
    Number.isInteger(claim.lease_generation) && claim.lease_generation > 0 &&
    Array.isArray(claim.steps) && claim.steps.length > 0 &&
    claim.steps.length <= 6 &&
    claim.steps.every((step) =>
      step && toolName.test(step.tool) &&
      /^step_[a-z0-9_]{1,72}$/.test(step.stepKey) &&
      step.risk === "read_only" &&
      Array.isArray(step.dependsOn) && step.dependsOn.length <= 6 &&
      step.dependsOn.every((dependency) =>
        /^step_[a-z0-9_]{1,72}$/.test(dependency)
      ) &&
      step.arguments !== null && typeof step.arguments === "object" &&
      !Array.isArray(step.arguments)
    ) &&
    Array.isArray(claim.allowed_tools) && claim.allowed_tools.length > 0 &&
    claim.allowed_tools.length <= 6 &&
    claim.allowed_tools.every((tool) => toolName.test(tool)) &&
    new Set(claim.allowed_tools).size === claim.allowed_tools.length &&
    Array.isArray(claim.allowed_branch_ids) &&
    claim.allowed_branch_ids.length <= 50 &&
    claim.allowed_branch_ids.every((branch) => uuid.test(branch)) &&
    Number.isFinite(leaseExpiry) && leaseExpiry > now.getTime() &&
    Number.isFinite(delegationExpiry) && delegationExpiry > now.getTime();
}

async function sha256(value: unknown): Promise<string> {
  const bytes = new TextEncoder().encode(JSON.stringify(value));
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(
    new Uint8Array(digest),
    (byte) => byte.toString(16).padStart(2, "0"),
  ).join("");
}

/** Executes a claimed plan only through explicitly registered read adapters. */
export async function executeDelegatedReadPlan(input: {
  claim: DelegatedWorkerClaim;
  steps: DelegatedReadStep[];
  adapters: ReadonlySet<string>;
  authority: DelegatedWorkerAuthority;
  now?: () => Date;
}): Promise<DelegatedWorkerOutcome> {
  const now = input.now ?? (() => new Date());
  const outcomes: DelegatedWorkerOutcome["outcomes"] = [];
  const completed = new Set<string>();
  const fail = (
    stepKey: string,
    tool: string,
    code: string,
  ): DelegatedWorkerOutcome => ({
    state: outcomes.some((outcome) => outcome.state === "completed")
      ? "partially_completed"
      : "blocked",
    outcomes: [...outcomes, { stepKey, tool, state: "blocked", code }],
  });

  if (
    !claimIsValid(input.claim, now()) || input.steps.length < 1 ||
    input.steps.length > 6
  ) {
    return {
      state: "blocked",
      outcomes: [{
        stepKey: "",
        tool: "",
        state: "blocked",
        code: "invalid_delegated_claim",
      }],
    };
  }
  for (const step of input.steps) {
    const branchId = step.branchId ??
      (typeof step.arguments?.branch_id === "string"
        ? step.arguments.branch_id
        : undefined);
    if (
      !toolName.test(step.tool) ||
      !/^step_[a-z0-9_]{1,72}$/.test(step.stepKey) ||
      step.risk !== "read_only" ||
      !input.claim.allowed_tools.includes(step.tool) ||
      (branchId !== undefined && (!uuid.test(branchId) ||
        !input.claim.allowed_branch_ids.includes(branchId))) ||
      step.dependsOn.some((dependency) => !completed.has(dependency))
    ) {
      return fail(step.stepKey, step.tool, "delegated_step_out_of_scope");
    }
    if (!input.adapters.has(step.tool)) {
      return fail(step.stepKey, step.tool, "delegated_adapter_unavailable");
    }
    if (!await input.authority.heartbeat(input.claim)) {
      return fail(step.stepKey, step.tool, "delegated_lease_lost");
    }
    let authorization: DelegatedAuthorizationReceipt | null;
    try {
      authorization = await input.authority.authorize(input.claim, {
        ...step,
        branchId,
      });
    } catch {
      authorization = null;
    }
    if (
      !authorization || authorization.task_run_id !== input.claim.task_run_id ||
      authorization.staff_user_id !== input.claim.staff_user_id ||
      authorization.tool_name !== step.tool ||
      authorization.branch_id !== (branchId ?? null) ||
      authorization.lease_generation !== input.claim.lease_generation ||
      authorization.provenance !== "staff_scoped_agent_delegation" ||
      Date.parse(authorization.expires_at) <= now().getTime()
    ) {
      return fail(step.stepKey, step.tool, "delegated_authorization_denied");
    }
    if (
      !await input.authority.checkpoint({
        claim: input.claim,
        stepKey: step.stepKey,
        state: "running",
      })
    ) return fail(step.stepKey, step.tool, "delegated_checkpoint_denied");

    try {
      const result = await input.authority.executeReadTool(
        input.claim,
        authorization,
        step,
      );
      const encoded = JSON.stringify(result);
      if (encoded.length > 24000) {
        await input.authority.checkpoint({
          claim: input.claim,
          stepKey: step.stepKey,
          state: "failed",
          outcomeCode: "delegated_result_too_large",
        });
        outcomes.push({
          stepKey: step.stepKey,
          tool: step.tool,
          state: "failed",
          code: "delegated_result_too_large",
        });
        continue;
      }
      const resultHash = await sha256(result);
      if (
        !await input.authority.checkpoint({
          claim: input.claim,
          stepKey: step.stepKey,
          state: "completed",
          resultHash,
        })
      ) return fail(step.stepKey, step.tool, "delegated_checkpoint_denied");
      completed.add(step.stepKey);
      outcomes.push({
        stepKey: step.stepKey,
        tool: step.tool,
        state: "completed",
        result,
      });
    } catch {
      await input.authority.checkpoint({
        claim: input.claim,
        stepKey: step.stepKey,
        state: "failed",
        outcomeCode: "delegated_tool_failed",
      });
      outcomes.push({
        stepKey: step.stepKey,
        tool: step.tool,
        state: "failed",
        code: "delegated_tool_failed",
      });
    }
  }
  const state = outcomes.every((outcome) => outcome.state === "completed")
    ? "completed"
    : outcomes.some((outcome) => outcome.state === "completed")
    ? "partially_completed"
    : "blocked";
  let resultCards: Array<Record<string, unknown>> = outcomes
    .filter((outcome) => outcome.state === "completed")
    .map((outcome) => ({
      step_key: outcome.stepKey,
      tool: outcome.tool,
      result: outcome.result,
    }));
  if (JSON.stringify(resultCards).length > 22_000) {
    resultCards = resultCards.map((card) => ({
      step_key: card.step_key,
      tool: card.tool,
      result: {
        summary:
          "Aggregate result omitted because the saved payload limit was reached.",
      },
    }));
  }
  const text = state === "completed"
    ? "تم إكمال المهمة وحفظ النتائج المجمعة بأمان. / The background task completed and its aggregate results were saved."
    : state === "partially_completed"
    ? "اكتمل جزء من المهمة؛ راجع الخطوات المتعذرة والنتائج المحفوظة. / The task partially completed; review its blocked steps and saved results."
    : "تعذّر إكمال المهمة؛ راجع الخطوات المحفوظة. / The task could not complete; review its saved steps.";
  if (
    !await input.authority.finalize({
      claim: input.claim,
      state,
      text,
      resultCards,
    })
  ) return fail("", "", "delegated_result_checkpoint_denied");
  return { state, outcomes };
}
