export function env(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing environment variable ${name}`);
  return value;
}

export function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

export function firstRecord(value: unknown): Record<string, unknown> | null {
  if (!Array.isArray(value)) return null;
  return isRecord(value[0]) ? value[0] : null;
}

export function moyasarSecretKey(): string {
  const mode = env("MOYASAR_MODE");
  const key = env("MOYASAR_SECRET_KEY");
  if (mode === "sandbox" && !key.startsWith("sk_test_")) {
    throw new Error("MOYASAR_MODE=sandbox requires a Moyasar test secret key");
  }
  if (mode === "production" && !key.startsWith("sk_live_")) {
    throw new Error(
      "MOYASAR_MODE=production requires a Moyasar live secret key",
    );
  }
  if (mode !== "sandbox" && mode !== "production") {
    throw new Error("MOYASAR_MODE must be sandbox or production");
  }
  return key;
}

const SUPPORTED_MOYASAR_METHODS = new Set([
  "card",
  "mada",
  "stc_pay",
  "apple_pay",
  "samsung_pay",
]);

export function serverEnabledMoyasarMethods(): Set<string> {
  const configured = Deno.env.get("MOYASAR_ENABLED_PAYMENT_METHODS");
  const values = configured === undefined ? ["card", "mada"] : configured.split(",");
  return new Set(values.map((value) => value.trim().toLowerCase()).filter((value) => SUPPORTED_MOYASAR_METHODS.has(value)));
}

export function merchantVerifiedMoyasarMethods(): Set<string> {
  const configured = Deno.env.get("MOYASAR_MERCHANT_VERIFIED_METHODS") ?? "";
  return new Set(configured.split(",").map((value) => value.trim().toLowerCase())
    .filter((value) => SUPPORTED_MOYASAR_METHODS.has(value)));
}

export function eligibleMoyasarMethods(): Set<string> {
  const configured = serverEnabledMoyasarMethods();
  const verified = merchantVerifiedMoyasarMethods();
  return new Set([...configured].filter((method) =>
    ["card", "mada"].includes(method) || verified.has(method)
  ));
}

/// Fails closed if the persisted emergency payment state cannot be verified.
/// Called only by new payment-entry handlers; verification and recovery paths
/// must continue to operate while new attempts are suspended.
export async function assertMoyasarEntryAllowed(): Promise<void> {
  const state = await serviceFetch("/rpc/moyasar_payment_entry_gate", {
    method: "POST",
    body: "{}",
  });
  if (!isRecord(state) || typeof state.suspended !== "boolean") {
    throw new Error("Payment entry state unavailable");
  }
  if (state.suspended) {
    const error = new Error("New electronic payment attempts are suspended");
    error.name = "MoyasarPaymentsSuspended";
    throw error;
  }
}

export function moyasarPaymentUrl(paymentId: string): string {
  return `https://api.moyasar.com/v1/payments/${encodeURIComponent(paymentId)}`;
}

export class MoyasarApiError extends Error {
  constructor(readonly status: number) {
    super(`Moyasar API returned ${status}`);
  }
}

export async function moyasarApiRequest(
  path: string,
  init: RequestInit = {},
): Promise<any> {
  const credentials = btoa(`${moyasarSecretKey()}:`);
  const response = await fetch(`https://api.moyasar.com/v1/${path}`, {
    ...init,
    signal: init.signal ?? AbortSignal.timeout(12000),
    headers: {
      "Authorization": `Basic ${credentials}`,
      "Content-Type": "application/json",
      ...(init.headers ?? {}),
    },
  });
  const text = await response.text();
  let json: any;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = null;
  }
  if (!response.ok) {
    // Keep provider response bodies out of logs and client-visible exceptions.
    throw new MoyasarApiError(response.status);
  }
  return json;
}

export async function moyasarRequest(paymentId: string, signal?: AbortSignal): Promise<any> {
  return await moyasarApiRequest(
    `payments/${encodeURIComponent(paymentId)}`,
    { signal },
  );
}

export function supabaseUrl(): string {
  return env("SUPABASE_URL");
}

export function moyasarCallbackUrl(): string {
  return `${supabaseUrl()}/functions/v1/moyasar-token-callback`;
}

export function serviceRoleKey(): string {
  return env("SUPABASE_SERVICE_ROLE_KEY");
}

export async function getUserFromRequest(
  req: Request,
): Promise<{ id: string; email?: string } | null> {
  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) return null;
  const response = await fetch(`${supabaseUrl()}/auth/v1/user`, {
    headers: {
      "Authorization": authHeader,
      "apikey": Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? serviceRoleKey(),
    },
  });
  if (!response.ok) return null;
  const user = await response.json();
  return user?.id ? { id: user.id, email: user.email } : null;
}

function serviceHeaders(): Record<string, string> {
  const key = serviceRoleKey();
  return {
    "apikey": key,
    "Authorization": `Bearer ${key}`,
    "Content-Type": "application/json",
  };
}

export async function serviceFetch(
  path: string,
  init: RequestInit = {},
): Promise<any> {
  const response = await fetch(`${supabaseUrl()}/rest/v1${path}`, {
    ...init,
    headers: { ...serviceHeaders(), ...(init.headers ?? {}) },
  });
  const text = await response.text();
  let json: any = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = null;
  }
  if (!response.ok) {
    throw new Error(
      `Supabase returned ${response.status} (${json?.code ?? "unknown"}): ${
        json?.message ?? "request failed"
      }`,
    );
  }
  return json;
}

/// Calls an authenticated RPC with the customer's JWT preserved. This keeps
/// auth.uid() meaningful for checkout quoting/finalization while still using
/// the configured Supabase project key.
export async function userRpc(
  req: Request,
  functionName: string,
  body: Record<string, unknown>,
): Promise<any> {
  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    throw new Error("Authenticated request required");
  }
  const response = await fetch(
    `${supabaseUrl()}/rest/v1/rpc/${encodeURIComponent(functionName)}`,
    {
      method: "POST",
      headers: {
        "apikey": serviceRoleKey(),
        "Authorization": authorization,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(body),
    },
  );
  const text = await response.text();
  let json: any;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = null;
  }
  if (!response.ok) {
    throw new UserRpcError(
      functionName,
      response.status,
      typeof json?.code === "string" ? json.code : null,
    );
  }
  return json;
}

export class UserRpcError extends Error {
  constructor(
    readonly functionName: string,
    readonly status: number,
    readonly code: string | null,
  ) {
    super(`Supabase RPC ${functionName} returned ${status}`);
  }
}

export function amountInMinorUnits(amount: unknown, currency: string): number {
  const code = currency.toUpperCase();
  const decimals =
    ["BHD", "IQD", "JOD", "KWD", "LYD", "OMR", "TND"].includes(code) ? 3 : [
        "BIF",
        "CLP",
        "DJF",
        "GNF",
        "ISK",
        "JPY",
        "KMF",
        "KRW",
        "PYG",
        "RWF",
        "UGX",
        "VND",
        "VUV",
        "XAF",
        "XOF",
        "XPF",
      ].includes(code)
      ? 0
      : 2;
  if (!/^[A-Z]{3}$/.test(code) ||
      (typeof amount !== "string" && typeof amount !== "number")) return 0;
  const parts = /^(\d+)(?:\.(\d+))?$/.exec(String(amount));
  if (!parts) return 0;
  const fraction = parts[2] ?? "";
  if (/[1-9]/.test(fraction.slice(decimals))) return 0;
  const minor = Number(parts[1] + fraction.slice(0, decimals).padEnd(decimals, "0"));
  return Number.isSafeInteger(minor) ? minor : 0;
}
