import {
  getUserFromRequest,
  serviceFetch,
  serviceRoleKey,
  supabaseUrl,
} from "../_shared/moyasar.ts";
import {
  handleAdminSmsProviderStatus,
  ProviderStatusGateError,
} from "./handler.ts";
import { readProviderObservation } from "./provider_status.ts";

async function claimRefresh(accessToken: string): Promise<void> {
  const response = await fetch(
    `${supabaseUrl()}/rest/v1/rpc/admin_begin_sms_provider_status_refresh`,
    {
      method: "POST",
      headers: {
        apikey: serviceRoleKey(),
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: "{}",
      signal: AbortSignal.timeout(4_000),
    },
  );
  if (response.ok) return;
  let code = "";
  try {
    const body = await response.json();
    code = typeof body?.code === "string" ? body.code : "";
  } catch {
    // Classify by HTTP status below.
  }
  if (response.status === 401 || response.status === 403 || code === "42501") {
    throw new ProviderStatusGateError("forbidden");
  }
  if (code === "55006") throw new ProviderStatusGateError("rate_limited");
  throw new ProviderStatusGateError("unavailable");
}

export async function handleRequest(request: Request): Promise<Response> {
  return await handleAdminSmsProviderStatus(request, {
    authenticate: async (token) => {
      const user = await getUserFromRequest(
        new Request(request.url, {
          method: "POST",
          headers: { Authorization: `Bearer ${token}` },
        }),
      );
      return user ? { id: user.id } : null;
    },
    claimRefresh: async (actor) => await claimRefresh(actor.accessToken),
    readObservation: async () =>
      await readProviderObservation((name) => Deno.env.get(name)),
    persistObservation: async (actorId, observation) => {
      await serviceFetch("/rpc/service_finish_sms_provider_status_refresh", {
        method: "POST",
        body: JSON.stringify({
          p_actor_id: actorId,
          p_provider_name: observation.provider_name,
          p_configured: observation.configured,
          p_availability: observation.availability,
          p_balance: observation.balance,
          p_currency: observation.currency,
        }),
      });
    },
  });
}

if (import.meta.main) Deno.serve(handleRequest);
