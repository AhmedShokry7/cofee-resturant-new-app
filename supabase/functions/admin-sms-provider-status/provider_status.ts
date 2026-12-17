import { infobipHostOf } from "../_shared/infobip.ts";

export type ProviderObservation = {
  provider_name: "infobip" | "4jawaly" | "taqnyat" | "unknown";
  configured: boolean;
  availability: "unknown" | "available" | "unavailable";
  balance: number | null;
  currency: string | null;
};

export type SmsStatusEnv = (name: string) => string | undefined;

/// Queries only Taqnyat's documented account-balance API. Infobip and the
/// currently selected 4Jawaly adapter have no balance contract verified for
/// this application, so they remain honest `unknown`/unavailable observations.
/// This function is read-only: it never submits an SMS or changes provider state.
export async function readProviderObservation(
  env: SmsStatusEnv,
  fetchImpl: typeof fetch = fetch,
): Promise<ProviderObservation> {
  const selected = (env("SMS_PROVIDER") ?? "infobip").trim().toLowerCase();
  const provider = selected === "infobip" || selected === "4jawaly" ||
      selected === "taqnyat"
    ? selected
    : "unknown";

  if (provider === "infobip") {
    const configured = Boolean(
      env("INFOBIP_API_KEY")?.trim() && infobipHostOf(env("INFOBIP_BASE_URL")),
    );
    return {
      provider_name: provider,
      configured,
      availability: "unknown",
      balance: null,
      currency: null,
    };
  }

  if (provider === "4jawaly") {
    const configured = Boolean(
      env("FOURJAWALY_API_KEY")?.trim() &&
        env("FOURJAWALY_API_SECRET")?.trim(),
    );
    return {
      provider_name: provider,
      configured,
      availability: "unknown",
      balance: null,
      currency: null,
    };
  }

  if (provider !== "taqnyat") {
    return {
      provider_name: "unknown",
      configured: false,
      availability: "unknown",
      balance: null,
      currency: null,
    };
  }

  const token = env("TAQNYAT_API_TOKEN")?.trim() ?? "";
  const sender = env("TAQNYAT_SENDER")?.trim() ?? "";
  const configured = Boolean(token && sender);
  if (!token) {
    return {
      provider_name: provider,
      configured,
      availability: "unknown",
      balance: null,
      currency: null,
    };
  }

  let response: Response;
  try {
    response = await fetchImpl("https://api.taqnyat.sa/account/balance", {
      method: "GET",
      signal: AbortSignal.timeout(6_000),
      headers: { Authorization: `Bearer ${token}`, Accept: "application/json" },
    });
  } catch {
    return {
      provider_name: provider,
      configured,
      availability: "unavailable",
      balance: null,
      currency: null,
    };
  }

  let body: unknown;
  try {
    body = await response.json();
  } catch {
    return {
      provider_name: provider,
      configured,
      availability: "unknown",
      balance: null,
      currency: null,
    };
  }
  if (!response.ok || !isRecord(body) || Number(body.statusCode) !== 200) {
    return {
      provider_name: provider,
      configured,
      availability: "unavailable",
      balance: null,
      currency: null,
    };
  }

  const accountStatus = typeof body.accountStatus === "string"
    ? body.accountStatus.trim().toLowerCase()
    : "";
  const balanceValue =
    typeof body.balance === "string" || typeof body.balance === "number"
      ? Number(body.balance)
      : Number.NaN;
  const currency = typeof body.currency === "string"
    ? body.currency.trim().toUpperCase()
    : "";
  const validBalance = Number.isFinite(balanceValue) && balanceValue >= 0 &&
    /^[A-Z]{3}$/.test(currency);

  return {
    provider_name: provider,
    configured,
    availability: accountStatus === "active" ? "available" : "unavailable",
    balance: validBalance ? balanceValue : null,
    currency: validBalance ? currency : null,
  };
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}
