import {
  getUserFromRequest,
  merchantVerifiedMoyasarMethods,
  serverEnabledMoyasarMethods,
  userRpc,
} from "../_shared/moyasar.ts";

const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status,
  headers: { ...headers, "Content-Type": "application/json" },
});

function runtimeCredentialStatus(): boolean | null {
  const mode = Deno.env.get("MOYASAR_MODE");
  const key = Deno.env.get("MOYASAR_SECRET_KEY");
  if (!mode || !key || (mode !== "sandbox" && mode !== "production")) return null;
  return mode === "sandbox" ? key.startsWith("sk_test_") : key.startsWith("sk_live_");
}

export async function handleRequest(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  if (!await getUserFromRequest(req)) return json({ error: "Unauthorized" }, 401);
  try {
    // This permission checked RPC supplies branch-scoped records and separately
    // reports management grants. No secret or provider payload crosses this API.
    const value = await userRpc(req, "admin_moyasar_control_status_v2", {});
    if (!value || typeof value !== "object" || Array.isArray(value)) {
      return json({ error: "Payment status unavailable" }, 503);
    }
    const result = value as Record<string, unknown>;
    const permissions = result.permissions && typeof result.permissions === "object"
      ? result.permissions as Record<string, unknown>
      : {};
    const canViewGlobal = permissions.view_global_config === true;
    const canViewMethods = canViewGlobal || permissions.manage_methods === true;
    const configuration = canViewMethods && result.configuration && typeof result.configuration === "object"
      ? result.configuration as Record<string, unknown>
      : {};
    const modeRaw = canViewGlobal ? Deno.env.get("MOYASAR_MODE") : undefined;
    const mode = modeRaw === "sandbox" ? "sandbox" : modeRaw === "production" ? "production" : null;
    const serverMethods = canViewMethods ? serverEnabledMoyasarMethods() : new Set<string>();
    const verifiedMethods = canViewMethods ? merchantVerifiedMoyasarMethods() : new Set<string>();
    const dbMethods = Array.isArray(configuration.available_methods)
      ? configuration.available_methods as Record<string, unknown>[]
      : [];
    const methods = dbMethods.map((method) => {
      const code = typeof method.code === "string" ? method.code : "";
      const serverEnabled = serverMethods.has(code);
      return { ...method, server_enabled: serverEnabled,
        merchant_verified: verifiedMethods.has(code),
        configuration_mismatch:
          (method.active === true && method.online === true && !serverEnabled) ||
          (serverEnabled && method.online !== true) };
    });
    return json({
      ...result,
      configuration: {
        ...configuration,
        mode,
        credentials_configured: canViewGlobal ? runtimeCredentialStatus() : null,
        server_enabled_methods: [...serverMethods].sort(),
        available_methods: methods,
        webhook_configured: canViewGlobal
          ? Boolean(Deno.env.get("MOYASAR_WEBHOOK_SECRET_TOKEN"))
          : null,
        merchant_capabilities: verifiedMethods.size ? "partially_verified" : "unknown",
        verified_at: new Date().toISOString(),
        secret_values_exposed: false,
      },
    });
  } catch {
    return json({ error: "Payment status unavailable" }, 503);
  }
}

if (import.meta.main) Deno.serve(handleRequest);
