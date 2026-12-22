import { type AssistantDeps, handleRequest } from "../ai-assistant/handler.ts";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-correlation-id, x-ai-evaluation-authorization",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

type Handler = (
  request: Request,
  deps?: AssistantDeps,
  correlationId?: string,
) => Promise<Response>;

/** Adds request identity before any validation at the public admin boundary. */
export async function handleAdminAgentRequest(
  request: Request,
  handler: Handler = handleRequest,
): Promise<Response> {
  const correlationId = crypto.randomUUID();
  if (request.method !== "POST" && request.method !== "OPTIONS") {
    return rejected(405, "method_not_allowed", correlationId);
  }

  if (request.method === "OPTIONS") {
    return withCorrelation(
      await handler(request, undefined, correlationId),
      correlationId,
    );
  }

  let body: Record<string, unknown>;
  try {
    const value: unknown = await request.json();
    if (!value || typeof value !== "object" || Array.isArray(value)) {
      return rejected(400, "invalid_request_body", correlationId);
    }
    body = value as Record<string, unknown>;
  } catch {
    return rejected(400, "invalid_json", correlationId);
  }

  const headers = new Headers(request.headers);
  headers.set("Content-Type", "application/json");
  const agentRequest = new Request(request.url, {
    method: "POST",
    headers,
    body: JSON.stringify({ ...body, assistantMode: "admin_agent" }),
  });
  return withCorrelation(
    await handler(agentRequest, undefined, correlationId),
    correlationId,
  );
}

function rejected(
  status: number,
  errorCode: string,
  correlationId: string,
): Response {
  safeLog({
    event: "admin_agent_request_rejected",
    correlationId,
    category: "request",
    status,
    errorCode,
  });
  return new Response(JSON.stringify({ errorCode, correlationId }), {
    status,
    headers: {
      ...CORS_HEADERS,
      "Content-Type": "application/json",
      "X-Correlation-ID": correlationId,
    },
  });
}

function withCorrelation(response: Response, correlationId: string): Response {
  const headers = new Headers(response.headers);
  for (const [name, value] of Object.entries(CORS_HEADERS)) {
    if (!headers.has(name)) headers.set(name, value);
  }
  headers.set("X-Correlation-ID", correlationId);
  return new Response(response.body, {
    status: response.status,
    statusText: response.statusText,
    headers,
  });
}

function safeLog(event: Record<string, string | number>): void {
  try {
    console.log(JSON.stringify(event));
  } catch {
    // Request rejection logging must never affect the response.
  }
}
