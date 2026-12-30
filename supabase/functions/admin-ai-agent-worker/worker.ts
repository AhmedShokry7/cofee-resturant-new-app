import {
  createDelegatedWorkerAuthority,
  DELEGATED_READ_ADAPTERS,
  type DelegatedWorkerClaim,
  executeDelegatedReadPlan,
  type WorkerRpc,
} from "../ai-assistant/delegated-agent-worker.ts";

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

function constantTimeEqual(left: string, right: string): boolean {
  let difference = left.length ^ right.length;
  const width = Math.max(left.length, right.length);
  for (let index = 0; index < width; index++) {
    difference |= (left.charCodeAt(index) || 0) ^
      (right.charCodeAt(index) || 0);
  }
  return difference === 0;
}

function validSecret(value: string): boolean {
  return /^[a-f0-9]{64}$/.test(value);
}

export function createAgentWorkerHandler(input: {
  env: (name: string) => string | undefined;
  fetch: typeof fetch;
  now?: () => Date;
}): (request: Request) => Promise<Response> {
  return async (request) => {
    if (request.method !== "POST") {
      return json({ error: "method_not_allowed" }, 405);
    }
    if (Number(request.headers.get("content-length") ?? 0) > 512) {
      return json({ error: "request_too_large" }, 413);
    }
    const secret = input.env("ADMIN_AI_AGENT_DISPATCH_SECRET") ?? "";
    const supplied = request.headers.get("x-admin-ai-agent-dispatch-secret") ??
      "";
    if (
      !validSecret(secret) || !validSecret(supplied) ||
      !constantTimeEqual(secret, supplied)
    ) {
      return json({ error: "unauthorized" }, 401);
    }
    const baseUrl = input.env("SUPABASE_URL")?.replace(/\/+$/, "");
    const serviceKey = input.env("SUPABASE_SERVICE_ROLE_KEY");
    if (!baseUrl || !serviceKey) {
      return json({ error: "worker_configuration_unavailable" }, 503);
    }

    const rpc: WorkerRpc = async (name, params) => {
      const response = await input.fetch(`${baseUrl}/rest/v1/rpc/${name}`, {
        method: "POST",
        headers: {
          apikey: serviceKey,
          authorization: `Bearer ${serviceKey}`,
          "content-type": "application/json",
        },
        body: JSON.stringify(params),
        signal: AbortSignal.timeout(10_000),
      });
      let data: unknown;
      try {
        data = await response.json();
      } catch {
        data = undefined;
      }
      return response.ok ? { data } : { data, error: true };
    };

    try {
      const claimResult = await rpc("admin_ai_agent_task_worker_claim", {
        p_worker_id: crypto.randomUUID(),
      });
      if (claimResult.error) {
        return json({ error: "worker_claim_unavailable" }, 503);
      }
      if (claimResult.data === null) return json({ ok: true, status: "idle" });
      if (
        !claimResult.data || typeof claimResult.data !== "object" ||
        Array.isArray(claimResult.data)
      ) {
        return json({ error: "worker_claim_invalid" }, 503);
      }
      const claim = claimResult.data as DelegatedWorkerClaim;
      const outcome = await executeDelegatedReadPlan({
        claim,
        steps: claim.steps,
        adapters: DELEGATED_READ_ADAPTERS,
        authority: createDelegatedWorkerAuthority(rpc),
        now: input.now,
      });
      return json({
        ok: outcome.state === "completed",
        status: outcome.state,
      }, outcome.state === "blocked" ? 409 : 200);
    } catch {
      return json({ error: "worker_unavailable" }, 503);
    }
  };
}
