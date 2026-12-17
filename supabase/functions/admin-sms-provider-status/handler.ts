import type { ProviderObservation } from "./provider_status.ts";

const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

type SmsStatusActor = { id: string; accessToken: string };
export type SmsStatusGateError = "forbidden" | "rate_limited" | "unavailable";

export type SmsProviderStatusDeps = {
  authenticate: (token: string) => Promise<{ id: string } | null>;
  claimRefresh: (actor: SmsStatusActor) => Promise<void>;
  readObservation: () => Promise<ProviderObservation>;
  persistObservation: (
    actorId: string,
    observation: ProviderObservation,
  ) => Promise<void>;
};

export class ProviderStatusGateError extends Error {
  constructor(readonly kind: SmsStatusGateError) {
    super(kind);
  }
}

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...headers, "Content-Type": "application/json" },
  });

export async function handleAdminSmsProviderStatus(
  request: Request,
  deps: SmsProviderStatusDeps,
): Promise<Response> {
  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers });
  }
  if (request.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }

  const authorization = request.headers.get("Authorization") ?? "";
  const token = authorization.startsWith("Bearer ")
    ? authorization.slice("Bearer ".length).trim()
    : "";
  if (!token) return json({ error: "unauthorized" }, 401);

  let user: { id: string } | null;
  try {
    user = await deps.authenticate(token);
  } catch {
    return json({ error: "authentication_unavailable" }, 503);
  }
  if (!user?.id) return json({ error: "unauthorized" }, 401);

  const actor = { id: user.id, accessToken: token };
  try {
    // The authenticated RPC checks settings.write and atomically claims the
    // provider-query cooldown before any provider request is made.
    await deps.claimRefresh(actor);
  } catch (error) {
    if (error instanceof ProviderStatusGateError) {
      if (error.kind === "forbidden") return json({ error: "forbidden" }, 403);
      if (error.kind === "rate_limited") {
        return json({ error: "refresh_rate_limited" }, 429);
      }
    }
    return json({ error: "operational_status_unavailable" }, 503);
  }

  try {
    const observation = await deps.readObservation();
    await deps.persistObservation(user.id, observation);
    return json({ provider_status: observation });
  } catch {
    // Never return a provider result that the permissioned audit/status store
    // failed to persist; the Admin page then keeps its last known state.
    return json({ error: "provider_status_unavailable" }, 503);
  }
}
