const corsHeaders = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers":
    "authorization, apikey, content-type, x-client-info",
  "access-control-allow-methods": "POST, OPTIONS",
  "cache-control": "no-store",
  "content-type": "application/json; charset=utf-8",
};

export type AccountDeletionDependencies<TCaller = unknown> = {
  authenticate: (
    token: string,
  ) => Promise<{ id: string; client: TCaller } | null>;
  claimRequest: (
    caller: TCaller,
    requestId: string,
  ) => Promise<{ subjectId: string; claimToken: string } | null>;
  signOut: (subjectId: string) => Promise<void>;
  deleteUser: (subjectId: string) => Promise<void>;
  finishRequest: (
    requestId: string,
    subjectId: string,
    claimToken: string,
    errorMessage: string | null,
  ) => Promise<void>;
};

const MAX_REQUEST_BYTES = 4096;
const UUID_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export async function handleProcessAccountDeletion<TCaller>(
  request: Request,
  deps: AccountDeletionDependencies<TCaller>,
): Promise<Response> {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return reply({ error: "method_not_allowed" }, 405);
  }

  const token = bearerToken(request.headers.get("authorization"));
  if (!token) return reply({ error: "unauthorized" }, 401);

  let user: { id: string; client: TCaller } | null;
  try {
    user = await deps.authenticate(token);
  } catch {
    return reply({ error: "unauthorized" }, 401);
  }
  if (!user) return reply({ error: "unauthorized" }, 401);

  const body = await readBoundedBody(request);
  if (body === null) return reply({ error: "invalid_request" }, 400);
  let parsed: unknown;
  try {
    parsed = JSON.parse(body);
  } catch {
    return reply({ error: "invalid_request" }, 400);
  }
  const requestId =
    parsed && typeof parsed === "object" && !Array.isArray(parsed)
      ? (parsed as Record<string, unknown>).request_id
      : null;
  if (typeof requestId !== "string" || !UUID_PATTERN.test(requestId)) {
    return reply({ error: "request_id_required" }, 400);
  }

  let claim: { subjectId: string; claimToken: string } | null;
  try {
    // The RPC permits an administrator or the customer who owns a recently
    // reauthenticated request, and returns a lease token that must be
    // presented to finish; an active worker cannot be claimed a second time.
    claim = await deps.claimRequest(user.client, requestId);
  } catch {
    return reply({ error: "processing_unavailable" }, 503);
  }
  if (
    !claim || !UUID_PATTERN.test(claim.subjectId) ||
    !UUID_PATTERN.test(claim.claimToken)
  ) {
    return reply({ error: "not_allowed_or_request_closed" }, 403);
  }

  try {
    await deps.signOut(claim.subjectId);
    await deps.deleteUser(claim.subjectId);
    await deps.finishRequest(
      requestId,
      claim.subjectId,
      claim.claimToken,
      null,
    );
    return reply({ status: "completed" }, 200);
  } catch {
    try {
      await deps.finishRequest(
        requestId,
        claim.subjectId,
        claim.claimToken,
        "Account revocation failed; retry required",
      );
    } catch {
      // Keep provider and database details out of the response and logs.
    }
    return reply({
      status: "pending",
      error: "processing_failed_retry_available",
    }, 503);
  }
}

async function readBoundedBody(request: Request): Promise<string | null> {
  const declaredLength = Number(request.headers.get("content-length"));
  if (Number.isFinite(declaredLength) && declaredLength > MAX_REQUEST_BYTES) {
    return null;
  }
  if (!request.body) return null;
  const reader = request.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > MAX_REQUEST_BYTES) {
        await reader.cancel();
        return null;
      }
      chunks.push(value);
    }
  } catch {
    return null;
  }
  const bytes = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return new TextDecoder().decode(bytes);
}

function bearerToken(value: string | null): string | null {
  const match = value?.match(/^Bearer\s+(\S+)$/i);
  return match?.[1] ?? null;
}

function reply(body: Record<string, string>, status: number): Response {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}
