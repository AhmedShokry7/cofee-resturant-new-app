// Middleware-style Edge Function for rate limiting.
//
// Quota buckets are keyed by the authenticated caller. The request body may
// choose an endpoint and cost, but can never choose another user's bucket.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { getUserFromRequest } from "../_shared/moyasar.ts";

const LIMITS: Record<string, number> = {
  place_order: 10,
  replace_cart: 60,
  search: 120,
  default: 60,
};
const WINDOW_SECONDS = 3600;

type RateLimitDependencies = {
  caller: (req: Request) => Promise<string | null>;
  store: {
    rpc: (name: string, args: Record<string, unknown>) => PromiseLike<{
      data: any;
      error: unknown;
    }>;
  };
  now?: () => string;
};

export function getLimit(endpoint: string): number {
  return LIMITS[endpoint] ?? LIMITS.default;
}

export async function handleRequest(
  req: Request,
  deps: RateLimitDependencies,
): Promise<Response> {
  if (req.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }

  let body: any;
  try {
    body = await req.json();
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }

  let userId: string | null;
  try {
    userId = await deps.caller(req);
  } catch {
    userId = null;
  }
  if (!userId) return json({ error: "Authentication required" }, 401);

  const endpoint = String(body?.endpoint ?? "default").trim() || "default";
  const parsedCost = Number(body?.cost ?? 1);
  const cost = Number.isFinite(parsedCost) && parsedCost > 0
    ? Math.min(Math.ceil(parsedCost), 100)
    : 1;
  const limit = getLimit(endpoint);
  const now = deps.now ?? (() => new Date().toISOString());

  try {
    const { data, error } = await deps.store.rpc("increment_rate_limit", {
      p_user_id: userId,
      p_endpoint: endpoint,
      p_cost: cost,
      p_limit: limit,
      p_window_seconds: WINDOW_SECONDS,
    });
    if (error) throw error;

    const result = data?.[0] ?? {
      allowed: false,
      remaining: 0,
      reset_at: now(),
    };
    if (!result.allowed) {
      const retryAfter = Math.max(
        0,
        Math.ceil((new Date(result.reset_at).getTime() - Date.now()) / 1000),
      );
      return json(
        {
          error: "Too many requests",
          limit,
          remaining: result.remaining,
          reset_at: result.reset_at,
        },
        429,
        { "Retry-After": String(retryAfter) },
      );
    }

    return json({
      allowed: true,
      limit,
      remaining: result.remaining,
      reset_at: result.reset_at,
    });
  } catch {
    // Preserve the existing availability policy without logging provider or
    // database response text.
    console.warn("rate-limit counter unavailable");
    return json({ allowed: true, remaining: limit - 1, reset_at: now() });
  }
}

function json(
  body: unknown,
  status = 200,
  headers: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", ...headers },
  });
}

if (import.meta.main) {
  const url = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const supabase = createClient(url, serviceRoleKey, {
    auth: { persistSession: false },
  });
  Deno.serve((req) =>
    handleRequest(req, {
      caller: async (request) =>
        (await getUserFromRequest(request))?.id ?? null,
      store: supabase,
    })
  );
}
