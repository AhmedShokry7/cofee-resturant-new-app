import {
  parseLeaseClaim,
  processClaimedJob,
  type WorkerDeps,
} from "../admin-ai-learning-worker/worker.ts";

function response(status: number, value: unknown): Response {
  return new Response(JSON.stringify(value), {
    status,
    headers: { "content-type": "application/json" },
  });
}

function object(value: unknown): Record<string, unknown> | undefined {
  return value && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown>
    : undefined;
}

async function readJson(result: Response): Promise<unknown> {
  try {
    return await result.json();
  } catch {
    return undefined;
  }
}

async function serviceRpc(
  deps: WorkerDeps,
  baseUrl: string,
  serviceKey: string,
  name: string,
  params: Record<string, unknown>,
): Promise<{ ok: boolean; value: unknown }> {
  const result = await deps.fetch(`${baseUrl}/rest/v1/rpc/${name}`, {
    method: "POST",
    headers: {
      apikey: serviceKey,
      authorization: `Bearer ${serviceKey}`,
      "content-type": "application/json",
    },
    body: JSON.stringify(params),
    signal: AbortSignal.timeout(8_000),
  });
  return { ok: result.ok, value: await readJson(result) };
}

async function run(request: Request, deps: WorkerDeps): Promise<Response> {
  if (request.method !== "POST") {
    return response(405, { error: "method_not_allowed" });
  }
  if (Number(request.headers.get("content-length") ?? 0) > 1024) {
    return response(413, { error: "request_too_large" });
  }
  const token = request.headers.get("x-admin-ai-dispatch-token") ?? "";
  if (!/^[a-f0-9]{64}$/.test(token)) {
    return response(401, { error: "unauthorized" });
  }
  const baseUrl = deps.env("SUPABASE_URL")?.replace(/\/+$/, "");
  const serviceKey = deps.env("SUPABASE_SERVICE_ROLE_KEY");
  if (!baseUrl || !serviceKey) {
    return response(503, { error: "dispatcher_configuration_unavailable" });
  }

  try {
    const authorization = await serviceRpc(
      deps,
      baseUrl,
      serviceKey,
      "admin_ai_learning_dispatch_authorize",
      { p_token: token },
    );
    if (!authorization.ok || authorization.value !== true) {
      return response(401, { error: "unauthorized" });
    }
    const claimed = await serviceRpc(
      deps,
      baseUrl,
      serviceKey,
      "admin_ai_learning_dispatch_claim",
      { p_job_id: null, p_require_enabled: true },
    );
    if (!claimed.ok) {
      return response(503, { error: "dispatch_claim_unavailable" });
    }
    if (claimed.value === null) {
      return response(200, { ok: true, status: "idle" });
    }
    const claim = parseLeaseClaim(claimed.value);
    if (!claim) return response(503, { error: "dispatch_claim_invalid" });
    const jobResponse = await processClaimedJob(
      deps,
      baseUrl,
      serviceKey,
      claim,
    );
    const result = object(await readJson(jobResponse));
    const {
      dispatch_token: _dispatchToken,
      lease_token: _leaseToken,
      ...safe
    } = result ?? {};
    return response(jobResponse.status, safe);
  } catch {
    return response(503, { error: "dispatcher_unavailable" });
  }
}

export function createDispatcherHandler(
  deps: WorkerDeps,
): (request: Request) => Promise<Response> {
  return (request) => run(request, deps);
}
