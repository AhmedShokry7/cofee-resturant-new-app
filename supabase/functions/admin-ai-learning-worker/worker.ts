import {
  generateCapabilityLearningPage,
  isLearningCursor,
  LEARNING_GENERATOR_VERSION,
} from "../ai-assistant/learning-dataset.ts";

export const DATASET_VERSION = "admin-ai-capability-candidates-v1";
const BATCH_SIZE = 250;
const UUID =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-correlation-id",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export type WorkerDeps = {
  env: (name: string) => string | undefined;
  fetch: typeof fetch;
};

export type LeaseClaim = {
  job_id: string;
  lease_token: string;
  lease_generation: number;
  cursor: string | null;
  dispatch_token: string;
  dispatch_generation: number;
  max_batches: number;
};

class RpcFailure extends Error {
  constructor(readonly status: number, readonly code: string) {
    super(code);
  }
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
  });
}

function record(value: unknown): Record<string, unknown> | undefined {
  return value && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown>
    : undefined;
}

async function readJson(response: Response): Promise<unknown> {
  try {
    return await response.json();
  } catch {
    return undefined;
  }
}

async function rpc(
  deps: WorkerDeps,
  baseUrl: string,
  serviceKey: string,
  name: string,
  params: Record<string, unknown>,
): Promise<unknown> {
  const response = await deps.fetch(`${baseUrl}/rest/v1/rpc/${name}`, {
    method: "POST",
    headers: {
      apikey: serviceKey,
      authorization: `Bearer ${serviceKey}`,
      "content-type": "application/json",
    },
    body: JSON.stringify(params),
    signal: AbortSignal.timeout(8_000),
  });
  if (!response.ok) throw new RpcFailure(response.status, `${name}_failed`);
  return await readJson(response);
}

export function parseLeaseClaim(raw: unknown): LeaseClaim | undefined {
  const value = record(raw);
  if (!value) return undefined;
  if (
    typeof value.job_id !== "string" || !UUID.test(value.job_id) ||
    typeof value.lease_token !== "string" || !UUID.test(value.lease_token) ||
    typeof value.lease_generation !== "number" ||
    !Number.isSafeInteger(value.lease_generation) ||
    value.lease_generation < 1 ||
    !(value.cursor === null || isLearningCursor(value.cursor)) ||
    typeof value.dispatch_token !== "string" ||
    !UUID.test(value.dispatch_token) ||
    typeof value.dispatch_generation !== "number" ||
    !Number.isSafeInteger(value.dispatch_generation) ||
    value.dispatch_generation < 1 ||
    typeof value.max_batches !== "number" ||
    !Number.isSafeInteger(value.max_batches) || value.max_batches < 1 ||
    value.max_batches > 4
  ) return undefined;
  return value as unknown as LeaseClaim;
}

function failureClass(error: unknown): string {
  if (error instanceof RpcFailure) {
    if (error.status === 429) return "rate_limit";
    if (error.status === 408) return "timeout";
    if (error.status >= 500) return "upstream_5xx";
    return "permanent";
  }
  return "transient";
}

/** Runs only a server-claimed job. Client trace fields never enter this path. */
export async function processClaimedJob(
  deps: WorkerDeps,
  baseUrl: string,
  serviceKey: string,
  claim: LeaseClaim,
): Promise<Response> {
  let cursor = claim.cursor;
  let generated = 0;
  let inserted = 0;
  let duplicates = 0;
  let status = "running";
  let errorResponse: Response | undefined;
  try {
    for (let batchIndex = 0; batchIndex < claim.max_batches; batchIndex++) {
      const dispatchHeartbeat = await rpc(
        deps,
        baseUrl,
        serviceKey,
        "admin_ai_learning_dispatch_heartbeat",
        {
          p_token: claim.dispatch_token,
          p_generation: claim.dispatch_generation,
        },
      );
      if (dispatchHeartbeat !== true) {
        status = "superseded";
        break;
      }

      const jobHeartbeat = await rpc(
        deps,
        baseUrl,
        serviceKey,
        "admin_ai_learning_generation_job_heartbeat",
        {
          p_job_id: claim.job_id,
          p_lease_token: claim.lease_token,
          p_lease_generation: claim.lease_generation,
        },
      );
      if (typeof jobHeartbeat !== "string") {
        status = "superseded";
        break;
      }

      const page = generateCapabilityLearningPage({
        afterCursor: cursor,
        limit: BATCH_SIZE,
      });
      if (page.candidates.length === 0 && page.has_more) {
        throw new RpcFailure(422, "learning_cursor_did_not_advance");
      }
      const result = record(
        await rpc(
          deps,
          baseUrl,
          serviceKey,
          "admin_ai_learning_generation_job_ingest",
          {
            p_job_id: claim.job_id,
            p_lease_token: claim.lease_token,
            p_lease_generation: claim.lease_generation,
            p_start_cursor: cursor,
            p_next_cursor: page.next_cursor,
            p_batch: page.candidates,
            p_done: !page.has_more,
          },
        ),
      );
      if (!result || result.job_id !== claim.job_id) {
        throw new RpcFailure(502, "learning_batch_result_invalid");
      }
      if (
        result.status === "paused" &&
        result.reason === "database_size_limit" &&
        result.generated === 0 && result.inserted === 0 &&
        result.duplicates === 0
      ) {
        status = "paused";
        break;
      }
      // A 2xx alone cannot attest that the requested page was checkpointed.
      if (
        result.status !== undefined ||
        result.cursor !== page.next_cursor || result.done !== !page.has_more ||
        result.generated !== page.candidates.length ||
        typeof result.inserted !== "number" ||
        !Number.isSafeInteger(result.inserted) || result.inserted < 0 ||
        typeof result.duplicates !== "number" ||
        !Number.isSafeInteger(result.duplicates) || result.duplicates < 0 ||
        result.inserted + result.duplicates !== result.generated
      ) {
        throw new RpcFailure(502, "learning_batch_result_invalid");
      }
      generated += result.generated;
      inserted += result.inserted;
      duplicates += result.duplicates;
      cursor = page.next_cursor;
      if (!page.has_more) {
        status = "completed";
        break;
      }
    }

    if (status === "running") {
      const yielded = await rpc(
        deps,
        baseUrl,
        serviceKey,
        "admin_ai_learning_generation_job_yield",
        {
          p_job_id: claim.job_id,
          p_lease_token: claim.lease_token,
          p_lease_generation: claim.lease_generation,
        },
      );
      status = yielded === true ? "pending" : "superseded";
    }
  } catch (error) {
    const kind = failureClass(error);
    try {
      await rpc(
        deps,
        baseUrl,
        serviceKey,
        "admin_ai_learning_generation_job_fail",
        {
          p_job_id: claim.job_id,
          p_lease_token: claim.lease_token,
          p_lease_generation: claim.lease_generation,
          p_error_code: error instanceof RpcFailure
            ? error.code.replace(/[^a-z0-9_]/g, "_").slice(0, 80)
            : "worker_transport_failed",
          p_failure_class: kind,
        },
      );
    } catch {
      // A lost or cancelled lease is already fenced by its generation/token.
    }
    errorResponse = json(
      { error: "worker_batch_failed", job_id: claim.job_id },
      503,
    );
  } finally {
    try {
      await rpc(
        deps,
        baseUrl,
        serviceKey,
        "admin_ai_learning_dispatch_release",
        {
          p_token: claim.dispatch_token,
          p_generation: claim.dispatch_generation,
        },
      );
    } catch {
      // Expiry provides recovery if the release request itself is unavailable.
    }
  }
  if (errorResponse) return errorResponse;
  return json({
    ok: true,
    job_id: claim.job_id,
    status,
    generated,
    inserted,
    duplicates,
  });
}

async function processUserJob(
  request: Request,
  deps: WorkerDeps,
): Promise<Response> {
  if (request.method === "OPTIONS") return json({ ok: true });
  if (request.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }

  const authHeader = request.headers.get("authorization") ?? "";
  const match = /^Bearer ([^\s]{16,8192})$/.exec(authHeader);
  if (!match) return json({ error: "unauthorized" }, 401);
  const contentLength = Number(request.headers.get("content-length") ?? 0);
  if (Number.isFinite(contentLength) && contentLength > 4096) {
    return json({ error: "request_too_large" }, 413);
  }
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json({ error: "invalid_request" }, 400);
  }
  const jobId = record(body)?.job_id;
  if (typeof jobId !== "string" || !UUID.test(jobId)) {
    return json({ error: "invalid_job_id" }, 400);
  }

  const baseUrl = deps.env("SUPABASE_URL")?.replace(/\/+$/, "");
  const anonKey = deps.env("SUPABASE_ANON_KEY");
  const serviceKey = deps.env("SUPABASE_SERVICE_ROLE_KEY");
  if (!baseUrl || !anonKey || !serviceKey) {
    return json({ error: "worker_configuration_unavailable" }, 503);
  }

  // Verify through GoTrue and caller-scoped staff RPCs before service use.
  const userResponse = await deps.fetch(`${baseUrl}/auth/v1/user`, {
    headers: { apikey: anonKey, authorization: authHeader },
    signal: AbortSignal.timeout(8_000),
  });
  if (!userResponse.ok) return json({ error: "unauthorized" }, 401);
  const user = record(await readJson(userResponse));
  if (typeof user?.id !== "string" || !UUID.test(user.id)) {
    return json({ error: "unauthorized" }, 401);
  }
  const permission = await deps.fetch(
    `${baseUrl}/rest/v1/rpc/admin_ai_learning_corpus_stats`,
    {
      method: "POST",
      headers: {
        apikey: anonKey,
        authorization: authHeader,
        "content-type": "application/json",
      },
      body: "{}",
      signal: AbortSignal.timeout(8_000),
    },
  );
  if (!permission.ok) return json({ error: "forbidden" }, 403);
  const jobsResponse = await deps.fetch(
    `${baseUrl}/rest/v1/rpc/admin_ai_learning_generation_job_list`,
    {
      method: "POST",
      headers: {
        apikey: anonKey,
        authorization: authHeader,
        "content-type": "application/json",
      },
      body: JSON.stringify({ p_limit: 100 }),
      signal: AbortSignal.timeout(8_000),
    },
  );
  if (!jobsResponse.ok) return json({ error: "forbidden" }, 403);
  const jobs = await readJson(jobsResponse);
  if (!Array.isArray(jobs)) {
    return json({ error: "job_state_unavailable" }, 503);
  }
  const job = jobs.map(record).find((item) => item?.id === jobId);
  if (!job) return json({ error: "job_not_found" }, 404);
  if (
    job.dataset_version !== DATASET_VERSION ||
    job.generator_version !== LEARNING_GENERATOR_VERSION
  ) return json({ error: "unsupported_generator_version" }, 409);
  if (!(["pending", "running"].includes(String(job.status)))) {
    return json({ error: "job_not_runnable" }, 409);
  }

  let claim: LeaseClaim | undefined;
  try {
    claim = parseLeaseClaim(
      await rpc(
        deps,
        baseUrl,
        serviceKey,
        "admin_ai_learning_dispatch_claim",
        { p_job_id: jobId, p_require_enabled: false },
      ),
    );
  } catch {
    return json({ error: "job_claim_failed" }, 409);
  }
  if (!claim || claim.job_id !== jobId) {
    return json({ error: "job_lease_invalid" }, 503);
  }
  return await processClaimedJob(deps, baseUrl, serviceKey, claim);
}

export function createLearningWorkerHandler(
  deps: WorkerDeps,
): (request: Request) => Promise<Response> {
  return (request) =>
    processUserJob(request, deps).catch(() =>
      json({ error: "worker_unavailable" }, 503)
    );
}

export function handleLearningWorkerRequest(
  request: Request,
): Promise<Response> {
  return createLearningWorkerHandler({
    env: (name) => Deno.env.get(name),
    fetch: globalThis.fetch,
  })(request);
}
