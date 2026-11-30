// Dedicated authenticated endpoint for the administration agent. Keeping this
// route separate ensures an older customer assistant deployment can never
// interpret an admin-agent request as a customer conversation.
import { handleRequest } from "../ai-assistant/handler.ts";

const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function errorResponse(error: string, status: number) {
  return new Response(JSON.stringify({ error }), { status, headers });
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return await handleRequest(request);
  if (request.method !== "POST") {
    return errorResponse("Method not allowed", 405);
  }

  let body: Record<string, unknown>;
  try {
    const value: unknown = await request.json();
    if (!value || typeof value !== "object" || Array.isArray(value)) {
      return errorResponse("Invalid request body", 400);
    }
    body = value as Record<string, unknown>;
  } catch {
    return errorResponse("Invalid request body", 400);
  }

  const headers = new Headers(request.headers);
  headers.set("Content-Type", "application/json");
  const agentRequest = new Request(request.url, {
    method: "POST",
    headers,
    body: JSON.stringify({ ...body, assistantMode: "admin_agent" }),
  });
  return await handleRequest(agentRequest);
});
