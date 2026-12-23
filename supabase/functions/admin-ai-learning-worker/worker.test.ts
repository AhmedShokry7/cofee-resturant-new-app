import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  createLearningWorkerHandler,
  parseLeaseClaim,
  processClaimedJob,
} from "./worker.ts";
import { LEARNING_GENERATOR_VERSION } from "../ai-assistant/learning-dataset.ts";

const userId = "10000000-0000-4000-8000-000000000001";
const jobId = "20000000-0000-4000-8000-000000000002";
const leaseToken = "30000000-0000-4000-8000-000000000003";
const dispatchToken = "40000000-0000-4000-8000-000000000004";
const auth = "Bearer test-user-session-token-abcdefghijklmnop";

function jsonResponse(value: unknown, status = 200): Response {
  return new Response(JSON.stringify(value), {
    status,
    headers: { "content-type": "application/json" },
  });
}

function request(
  body: unknown = { job_id: jobId },
  authorization = auth,
): Request {
  return new Request("https://worker.test", {
    method: "POST",
    headers: { authorization, "content-type": "application/json" },
    body: JSON.stringify(body),
  });
}

function dependencies(fetch: typeof globalThis.fetch): Parameters<
  typeof createLearningWorkerHandler
>[0] {
  return {
    env: (name) => ({
      SUPABASE_URL: "https://project.supabase.co",
      SUPABASE_ANON_KEY: "public-key",
      SUPABASE_SERVICE_ROLE_KEY: "server-only-key",
    }[name]),
    fetch,
  };
}

Deno.test("staff worker processes bounded pages and checkpoints/yields durably", async () => {
  const calls: Array<{ path: string; body?: Record<string, unknown> }> = [];
  let ingestCount = 0;
  const handler = createLearningWorkerHandler(
    dependencies(async (input, init) => {
      const path = new URL(String(input)).pathname;
      const body = typeof init?.body === "string"
        ? JSON.parse(init.body) as Record<string, unknown>
        : undefined;
      calls.push({ path, body });
      if (path === "/auth/v1/user") return jsonResponse({ id: userId });
      if (path.endsWith("/admin_ai_learning_corpus_stats")) {
        return jsonResponse({ candidate: 0 });
      }
      if (path.endsWith("/admin_ai_learning_generation_job_list")) {
        return jsonResponse([{
          id: jobId,
          status: "pending",
          dataset_version: "admin-ai-capability-candidates-v1",
          generator_version: LEARNING_GENERATOR_VERSION,
        }]);
      }
      if (path.endsWith("/admin_ai_learning_dispatch_claim")) {
        return jsonResponse({
          job_id: jobId,
          lease_token: leaseToken,
          lease_generation: 1,
          cursor: null,
          dispatch_token: dispatchToken,
          dispatch_generation: 3,
          max_batches: 2,
        });
      }
      if (path.endsWith("/admin_ai_learning_dispatch_heartbeat")) {
        return jsonResponse(true);
      }
      if (path.endsWith("/admin_ai_learning_generation_job_heartbeat")) {
        return jsonResponse("2099-01-01T00:00:00Z");
      }
      if (path.endsWith("/admin_ai_learning_generation_job_ingest")) {
        ingestCount++;
        const batch = body?.p_batch as unknown[];
        return jsonResponse({
          job_id: jobId,
          cursor: body?.p_next_cursor,
          generated: batch.length,
          inserted: batch.length,
          duplicates: 0,
          done: false,
        });
      }
      if (path.endsWith("/admin_ai_learning_generation_job_yield")) {
        return jsonResponse(true);
      }
      if (path.endsWith("/admin_ai_learning_dispatch_release")) {
        return jsonResponse(true);
      }
      throw new Error(`unexpected request ${path}`);
    }),
  );

  const result = await handler(request());
  const payload = await result.json();
  assertEquals(result.status, 200, JSON.stringify({ payload, calls }));
  assertEquals(payload.status, "pending");
  assertEquals(payload.generated, 500);
  assertEquals(payload.inserted, 500);
  assertEquals(ingestCount, 2);
  assertEquals(
    calls.find((call) => call.path.endsWith("dispatch_claim"))?.body,
    { p_job_id: jobId, p_require_enabled: false },
  );
  assertEquals(
    calls.at(-2)?.path,
    "/rest/v1/rpc/admin_ai_learning_generation_job_yield",
  );
  assertEquals(
    calls.at(-1)?.path,
    "/rest/v1/rpc/admin_ai_learning_dispatch_release",
  );
  assertEquals(JSON.stringify(payload).includes(leaseToken), false);
  assertEquals(JSON.stringify(payload).includes(dispatchToken), false);
});

Deno.test("learning worker refuses missing or unauthorized staff before service use", async () => {
  let serviceCalls = 0;
  const handler = createLearningWorkerHandler(dependencies(async (input) => {
    const path = new URL(String(input)).pathname;
    if (path.endsWith("/auth/v1/user")) return jsonResponse({ id: userId });
    if (path.endsWith("/admin_ai_learning_corpus_stats")) {
      return jsonResponse({ message: "permission denied" }, 403);
    }
    serviceCalls++;
    return jsonResponse({});
  }));
  assertEquals((await handler(request({}, ""))).status, 401);
  assertEquals((await handler(request())).status, 403);
  assertEquals(serviceCalls, 0);
});

Deno.test("capacity pause does not yield or fail the rolled-back page", async () => {
  const calls: string[] = [];
  const handler = createLearningWorkerHandler(dependencies(async (input) => {
    const path = new URL(String(input)).pathname;
    calls.push(path);
    if (path === "/auth/v1/user") return jsonResponse({ id: userId });
    if (path.endsWith("/admin_ai_learning_corpus_stats")) {
      return jsonResponse({});
    }
    if (path.endsWith("/admin_ai_learning_generation_job_list")) {
      return jsonResponse([{
        id: jobId,
        status: "pending",
        dataset_version: "admin-ai-capability-candidates-v1",
        generator_version: LEARNING_GENERATOR_VERSION,
      }]);
    }
    if (path.endsWith("/admin_ai_learning_dispatch_claim")) {
      return jsonResponse({
        job_id: jobId,
        lease_token: leaseToken,
        lease_generation: 1,
        cursor: null,
        dispatch_token: dispatchToken,
        dispatch_generation: 3,
        max_batches: 2,
      });
    }
    if (path.endsWith("/admin_ai_learning_dispatch_heartbeat")) {
      return jsonResponse(true);
    }
    if (path.endsWith("/admin_ai_learning_generation_job_heartbeat")) {
      return jsonResponse("2099-01-01T00:00:00Z");
    }
    if (path.endsWith("/admin_ai_learning_generation_job_ingest")) {
      return jsonResponse({
        job_id: jobId,
        status: "paused",
        reason: "database_size_limit",
        generated: 0,
        inserted: 0,
        duplicates: 0,
      });
    }
    if (path.endsWith("/admin_ai_learning_dispatch_release")) {
      return jsonResponse(false);
    }
    throw new Error(`unexpected request ${path}`);
  }));

  const result = await handler(request());
  const payload = await result.json();
  assertEquals(result.status, 200);
  assertEquals(payload.status, "paused");
  assertEquals(payload.generated, 0);
  assertEquals(payload.inserted, 0);
  assertEquals(
    calls.filter((path) =>
      path.endsWith("admin_ai_learning_generation_job_ingest")
    ).length,
    1,
  );
  assertEquals(
    calls.some((path) =>
      path.endsWith("admin_ai_learning_generation_job_yield")
    ),
    false,
  );
  assertEquals(
    calls.some((path) =>
      path.endsWith("admin_ai_learning_generation_job_fail")
    ),
    false,
  );
  assertEquals(calls.at(-1), "/rest/v1/rpc/admin_ai_learning_dispatch_release");
});

const claim = {
  job_id: jobId,
  lease_token: leaseToken,
  lease_generation: 1,
  cursor: null,
  dispatch_token: dispatchToken,
  dispatch_generation: 3,
  max_batches: 2,
};

Deno.test("worker rejects invalid generations and malformed resume cursors", () => {
  assertEquals(parseLeaseClaim(claim), claim);
  for (
    const invalid of [
      { lease_generation: -1 },
      { dispatch_generation: 0 },
      { cursor: "zzz" },
    ]
  ) {
    assertEquals(parseLeaseClaim({ ...claim, ...invalid }), undefined);
  }
});

Deno.test("worker handles authentication transport outages without exposing details", async () => {
  const handler = createLearningWorkerHandler(dependencies(async () => {
    throw new Error("private transport details");
  }));
  const result = await handler(request());
  assertEquals(result.status, 503);
  assertEquals(await result.json(), { error: "worker_unavailable" });
});

Deno.test("worker stops and releases its lease on unverified ingest results", async () => {
  for (
    const invalid of [
      { job_id: userId },
      { done: true },
      { cursor: null },
      { generated: "250" },
      { duplicates: 1 },
      { inserted: -1, duplicates: 251 },
      { status: "paused", reason: "database_size_limit" },
    ]
  ) {
    const calls: string[] = [];
    let errorCode: string | undefined;
    const deps = dependencies(async (input, init) => {
      const name = String(input).split("admin_ai_learning_").at(-1)!;
      calls.push(name);
      const body = JSON.parse(String(init?.body));
      if (name === "generation_job_heartbeat") {
        return jsonResponse("2099-01-01T00:00:00Z");
      }
      if (name === "generation_job_ingest") {
        return jsonResponse({
          job_id: jobId,
          cursor: body.p_next_cursor,
          generated: 250,
          inserted: 250,
          duplicates: 0,
          done: false,
          ...invalid,
        });
      }
      if (name === "generation_job_fail") errorCode = body.p_error_code;
      return jsonResponse(true);
    });
    const result = await processClaimedJob(
      deps,
      "https://project.test",
      "fixture",
      claim,
    );
    assertEquals(result.status, 503);
    assertEquals(errorCode, "learning_batch_result_invalid");
    assertEquals(calls, [
      "dispatch_heartbeat",
      "generation_job_heartbeat",
      "generation_job_ingest",
      "generation_job_fail",
      "dispatch_release",
    ]);
  }
});

Deno.test("worker rejects unsupported generator versions before claiming", async () => {
  let claimCalls = 0;
  const handler = createLearningWorkerHandler(dependencies(async (input) => {
    const path = new URL(String(input)).pathname;
    if (path.endsWith("/auth/v1/user")) return jsonResponse({ id: userId });
    if (path.endsWith("/admin_ai_learning_corpus_stats")) {
      return jsonResponse({});
    }
    if (path.endsWith("/admin_ai_learning_generation_job_list")) {
      return jsonResponse([{
        id: jobId,
        status: "pending",
        dataset_version: "unsupported-v999",
        generator_version: LEARNING_GENERATOR_VERSION,
      }]);
    }
    claimCalls++;
    return jsonResponse({});
  }));
  const result = await handler(request());
  assertEquals(result.status, 409);
  assertEquals(claimCalls, 0);
});

Deno.test("transient database failure is classified for a bounded retry", async () => {
  const rpcBodies: Array<{ name: string; body: Record<string, unknown> }> = [];
  const handler = createLearningWorkerHandler(
    dependencies(async (input, init) => {
      const path = new URL(String(input)).pathname;
      const body = typeof init?.body === "string"
        ? JSON.parse(init.body) as Record<string, unknown>
        : {};
      const name = path.split("/").at(-1) ?? "";
      rpcBodies.push({ name, body });
      if (path === "/auth/v1/user") return jsonResponse({ id: userId });
      if (path.endsWith("/admin_ai_learning_corpus_stats")) {
        return jsonResponse({});
      }
      if (path.endsWith("/admin_ai_learning_generation_job_list")) {
        return jsonResponse([{
          id: jobId,
          status: "pending",
          dataset_version: "admin-ai-capability-candidates-v1",
          generator_version: LEARNING_GENERATOR_VERSION,
        }]);
      }
      if (path.endsWith("/admin_ai_learning_dispatch_claim")) {
        return jsonResponse({
          job_id: jobId,
          lease_token: leaseToken,
          lease_generation: 1,
          cursor: null,
          dispatch_token: dispatchToken,
          dispatch_generation: 3,
          max_batches: 1,
        });
      }
      if (path.endsWith("/admin_ai_learning_dispatch_heartbeat")) {
        return jsonResponse(true);
      }
      if (path.endsWith("/admin_ai_learning_generation_job_heartbeat")) {
        return jsonResponse("2099-01-01T00:00:00Z");
      }
      if (path.endsWith("/admin_ai_learning_generation_job_ingest")) {
        return jsonResponse({ message: "temporary" }, 503);
      }
      return jsonResponse(true);
    }),
  );
  const result = await handler(request());
  assertEquals(result.status, 503);
  const fail = rpcBodies.find((entry) =>
    entry.name === "admin_ai_learning_generation_job_fail"
  );
  assertEquals(fail?.body.p_failure_class, "upstream_5xx");
  assertStringIncludes(
    String(fail?.body.p_error_code),
    "admin_ai_learning_generation_job_ingest_failed",
  );
});
