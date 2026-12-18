// Supabase Edge Function: send-sms — handler
//
// Delivers the one-time code of a phone sign-in to the number GoTrue read from
// the account, through the SMS provider.
//
// The caller is GoTrue itself, not the app: Supabase calls this function as its
// "Send SMS" auth hook. Provider credentials are held only in Edge Function
// secrets. Infobip remains the default for existing deployments; 4Jawaly is
// selected explicitly with SMS_PROVIDER=4jawaly.
//
// Two rules shape everything below:
//
// 1. The hook decides whether a customer gets a code. A signature that does not
//    verify is refused, so nobody who guesses the URL can spend the account's
//    credit or text an arbitrary number on this brand.
// 2. Runtime logs carry only stable categories: no phone number, code, provider
//    response text, URL, or credential.
//
// Secrets (set them with `supabase secrets set`):
//   SEND_SMS_HOOK_SECRET - the signing secret the dashboard shows for the hook,
//                          with its `whsec_` prefix
//   INFOBIP_API_KEY      - the API key of the Infobip account
//   INFOBIP_BASE_URL     - the base URL the console prints, e.g. `xxx.infobip.com`
//   INFOBIP_SENDER       - optional, the registered sender ID; without it the
//                          account default (often a shared test sender) is used
//   SMS_PROVIDER         - set to 4jawaly to select that provider
//   FOURJAWALY_API_KEY / FOURJAWALY_API_SECRET / FOURJAWALY_SENDER

import { Webhook } from "https://esm.sh/standardwebhooks@1.0.0";
import {
  destinationOf,
  sendSms,
  type SmsMessage,
  type SmsResult,
} from "../_shared/infobip.ts";
import { sendSms as sendFourJawalySms } from "../_shared/fourjawaly.ts";
import { sendSms as sendTaqnyatSms } from "../_shared/taqnyat.ts";

/// The body GoTrue hands the hook.
export type SmsRequest = {
  /// The destination exactly as the provider needs it, or null when the
  /// account has no routable number.
  to: string | null;
  /// The code, already validated to be digits.
  otp: string;
  language: "ar" | "en";
  accountId: string;
};

/// Everything the handler needs from the outside world.
export type SmsDeps = {
  env: (name: string) => string | undefined;
  fetch: typeof fetch;
  /// Reads the raw text of a request before it is parsed, because the
  /// signature covers those exact bytes.
  readBody: (req: Request) => Promise<string>;
  /// Hands one message to the provider.
  send: (
    apiKey: string,
    baseUrl: string,
    message: SmsMessage,
  ) => Promise<SmsResult>;
  sendFourJawaly?: (
    apiKey: string,
    apiSecret: string,
    message: SmsMessage,
  ) => Promise<SmsResult>;
  sendTaqnyat?: (apiToken: string, message: SmsMessage) => Promise<SmsResult>;
  reserveDelivery?: (
    input: {
      webhookId: string;
      phoneHash: string;
      accountHash: string;
      providerName: string;
      providerConfigured: boolean;
    },
  ) => Promise<string>;
  authorizeDelivery?: (webhookId: string) => Promise<string>;
  finishDelivery?: (webhookId: string, state: string) => Promise<void>;
};

export type SmsOutcome = {
  status: number;
  body: Record<string, unknown>;
  reason?: string;
  state: "submitted" | "failed" | "rejected" | "uncertain";
};

/// The base64 key `standardwebhooks` wants, from whatever the dashboard
/// displayed.
///
/// Supabase presents the signing secret with its version and prefix attached
/// (`v1,whsec_…`) while the library takes only the base64 part, so both forms
/// arrive here as the same key. A value that is not base64 at all is refused
/// instead of being fed to the HMAC and reported as a bad signature.
export function webhookKeyOf(raw: string | undefined): string | null {
  const value = (raw ?? "").trim().replace(/^v1,/, "");
  const base64 = value.startsWith("whsec_")
    ? value.slice("whsec_".length)
    : value;
  if (!base64) return null;
  try {
    const decoded = atob(base64);
    // A 256-bit secret is what the generator issues; a shorter one would be a
    // copy-paste that lost characters.
    return decoded.length >= 32 ? base64 : null;
  } catch {
    return null;
  }
}

/// The hook body, read from the *verified* payload.
///
/// The OTP is checked rather than trusted: this text goes out under a registered
/// sender ID, so a body that was not signed by GoTrue must not be able to put a
/// link, or a sentence, into a message that looks like it came from this brand.
export function parseSmsRequest(payload: unknown): SmsRequest | null {
  if (!payload || typeof payload !== "object") return null;
  const body = payload as any;
  const phone = body?.user?.phone;
  const accountId = body?.user?.id;
  if (typeof accountId !== "string" || !/^[0-9a-f-]{36}$/i.test(accountId)) {
    return null;
  }
  const otp = String(body?.sms?.otp ?? "");
  if (!/^[0-9]{4,10}$/.test(otp)) return null;
  const metadata = body?.user?.user_metadata ?? body?.user?.raw_user_meta_data;
  const languageValue = [
    metadata?.locale,
    metadata?.language,
    metadata?.app_locale,
  ]
    .find((value) => typeof value === "string")?.toLowerCase();
  return {
    to: destinationOf(typeof phone === "string" ? phone : ""),
    otp,
    language: languageValue === "en" || languageValue?.startsWith("en-") ||
        languageValue?.startsWith("en_")
      ? "en"
      : "ar",
    accountId,
  };
}

/// The text of the message.
///
/// Arabic first, because that is the language the app is written in, and short:
/// Arabic is not in the GSM-7 alphabet, so every message leaves as UCS-2 and
/// anything past 70 characters is billed and delivered as a second part.
export function smsTextOf(otp: string, language: "ar" | "en" = "ar"): string {
  if (language === "en") {
    return `Ghem & Sohob verification code: ${otp}. Do not share it.`;
  }
  return String.fromCharCode(
    1585,
    1605,
    1586,
    32,
    1575,
    1604,
    1578,
    1581,
    1602,
    1602,
    32,
    1604,
    1578,
    1587,
    1580,
    1610,
    1604,
    32,
    1575,
    1604,
    1583,
    1582,
    1608,
    1604,
    58,
    32,
  ) + otp +
    String.fromCharCode(
      46,
      32,
      1604,
      1575,
      32,
      1578,
      1588,
      1575,
      1585,
      1603,
      1607,
      32,
      1605,
      1593,
      32,
      1571,
      1610,
      32,
      1571,
      1581,
      1583,
      46,
    );
}

/// Checks the signature of one hook call and returns its parsed body.
///
/// The raw text is what was signed, so it is verified first and parsed second -
/// re-serialising the JSON would change the bytes and break the digest.
export async function verifyHookPayload(
  rawBody: string,
  headers: Record<string, string>,
  secret: string,
): Promise<{ payload: unknown } | { error: string }> {
  const key = webhookKeyOf(secret);
  if (!key) return { error: "hook_secret_not_configured" };
  let wh: Webhook;
  try {
    wh = new Webhook(key);
  } catch {
    return { error: "hook_secret_invalid" };
  }
  try {
    return { payload: wh.verify(rawBody, headers) };
  } catch (error) {
    const name = error instanceof Error ? error.name : "";
    // An old timestamp means the request was captured and replayed, which is a
    // different answer from "someone signed with another key".
    const reason = name === "WebhookExpiredError"
      ? "signature_expired"
      : "signature_mismatch";
    return { error: reason };
  }
}

/// The whole delivery of one code.
export async function deliverSms(
  request: SmsRequest,
  deps: SmsDeps,
): Promise<SmsOutcome> {
  if (request.to === null) {
    return {
      status: 400,
      body: { error: "invalid_phone_number" },
      reason: "invalid_phone_number",
      state: "failed",
    };
  }

  const provider = (deps.env("SMS_PROVIDER") ?? "infobip").trim().toLowerCase();
  const isFourJawaly = provider === "4jawaly";
  const isTaqnyat = provider === "taqnyat";
  if (provider !== "infobip" && !isFourJawaly && !isTaqnyat) {
    return {
      status: 503,
      body: { error: "sms_provider_not_supported" },
      reason: "sms_provider_not_supported",
      state: "failed",
    };
  }

  const apiKey = isTaqnyat
    ? deps.env("TAQNYAT_API_TOKEN") ?? ""
    : deps.env(isFourJawaly ? "FOURJAWALY_API_KEY" : "INFOBIP_API_KEY") ?? "";
  const credentialTwo = isFourJawaly
    ? deps.env("FOURJAWALY_API_SECRET") ?? ""
    : deps.env("INFOBIP_BASE_URL") ?? "";
  const sender = deps.env(
    isTaqnyat
      ? "TAQNYAT_SENDER"
      : isFourJawaly
      ? "FOURJAWALY_SENDER"
      : "INFOBIP_SENDER",
  ) ?? null;
  if (
    !apiKey || (!isTaqnyat && !credentialTwo) ||
    ((isTaqnyat || isFourJawaly) && !sender?.trim())
  ) {
    // Configured later is not broken now: the answer says the provider is
    // missing, and GoTrue turns that into a failure the app can report.
    return {
      status: 503,
      body: { error: "sms_not_configured" },
      reason: "sms_not_configured",
      state: "failed",
    };
  }

  const message: SmsMessage = {
    to: request.to,
    sender,
    text: smsTextOf(request.otp, request.language),
  };

  const result = isTaqnyat
    ? await (deps.sendTaqnyat ??
      (() =>
        Promise.resolve({
          ok: false,
          error: "taqnyat_sender_not_configured",
          outcome: "failed" as const,
        })))(
        apiKey,
        message,
      )
    : isFourJawaly
    ? await (deps.sendFourJawaly ?? (() =>
      Promise.resolve({
        ok: false,
        error: "4jawaly_sender_not_configured",
        outcome: "failed" as const,
      })))(apiKey, credentialTwo, message)
    : await deps.send(apiKey, credentialTwo, message);
  if (result.ok) {
    return {
      status: 200,
      body: { sent: true, messageId: result.messageId ?? null },
      state: "submitted",
    };
  }
  const state = result.outcome ?? "rejected";
  return {
    status: 502,
    body: {
      error: state === "rejected"
        ? "sms_provider_rejected"
        : "sms_delivery_not_confirmed",
      detail: state === "rejected"
        ? "sms_provider_rejected"
        : "sms_delivery_not_confirmed",
    },
    reason: state === "rejected"
      ? "sms_provider_rejected"
      : state === "uncertain"
      ? "provider_transport_uncertain"
      : "provider_not_ready",
    state,
  };
}

function headerRecord(req: Request): Record<string, string> {
  const out: Record<string, string> = {};
  req.headers.forEach((value, name) => {
    out[name] = value;
  });
  return out;
}

function jsonResponse(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

/// The entry point of the function.
export async function handleSmsRequest(
  req: Request,
  deps?: Partial<SmsDeps>,
): Promise<Response> {
  if (req.method !== "POST") {
    return jsonResponse({ error: "method_not_allowed" }, 405);
  }

  const env = deps?.env ?? ((name: string) => Deno.env.get(name));
  let rawBody = "";
  try {
    rawBody = await (deps?.readBody ?? ((r) => r.text()))(req);
  } catch {
    return jsonResponse({ error: "unreadable_body" }, 400);
  }

  const verified = await verifyHookPayload(
    rawBody,
    headerRecord(req),
    env("SEND_SMS_HOOK_SECRET") ?? "",
  );
  if ("error" in verified) {
    // The reason is technical, so it goes to the runtime log the person
    // debugging the hook reads, and not into a body a customer might see.
    console.warn(`sms hook refused a request: ${verified.error}`);
    return jsonResponse({ error: "unauthorized" }, 401);
  }

  const request = parseSmsRequest(verified.payload);
  if (!request) {
    return jsonResponse({ error: "invalid_payload" }, 400);
  }

  const webhookId = headerRecord(req)["webhook-id"]?.trim() ?? "";
  if (!/^[A-Za-z0-9._-]{8,128}$/.test(webhookId)) {
    return jsonResponse({ error: "invalid_webhook_id" }, 400);
  }

  const resolved: SmsDeps = {
    env,
    fetch: deps?.fetch ?? fetch,
    readBody: deps?.readBody ?? ((r) => r.text()),
    send: deps?.send ??
      ((apiKey, baseUrl, message) =>
        sendSms(apiKey, baseUrl, message, deps?.fetch ?? fetch)),
    sendFourJawaly: deps?.sendFourJawaly ??
      ((apiKey, apiSecret, message) =>
        sendFourJawalySms(apiKey, apiSecret, message, deps?.fetch ?? fetch)),
    sendTaqnyat: deps?.sendTaqnyat ??
      ((apiToken, message) =>
        sendTaqnyatSms(apiToken, message, deps?.fetch ?? fetch)),
    reserveDelivery: deps?.reserveDelivery ??
      ((input) => reserveSmsDelivery(input, env, deps?.fetch ?? fetch)),
    authorizeDelivery: deps?.authorizeDelivery ??
      ((id) => authorizeSmsDelivery(id, env, deps?.fetch ?? fetch)),
    finishDelivery: deps?.finishDelivery ??
      ((id, state) => finishSmsDelivery(id, state, env, deps?.fetch ?? fetch)),
  };

  let reservationCompleted = false;
  let providerAttempted = false;
  try {
    const reservation = await resolved.reserveDelivery!({
      webhookId,
      phoneHash: await keyedHash(request.to!, env),
      accountHash: await keyedHash(request.accountId, env),
      ...providerReadiness(env),
    });
    if (reservation === "duplicate_submitted") {
      console.log("sms duplicate=1");
      return jsonResponse({
        submitted: true,
        duplicate: true,
        delivery: "pending",
      }, 200);
    }
    if (reservation === "duplicate_rejected") {
      return jsonResponse({ error: "sms_rate_limited" }, 429);
    }
    if (reservation !== "reserved") {
      return jsonResponse({
        error: reservation === "limited"
          ? "sms_rate_limited"
          : "sms_temporarily_unavailable",
      }, reservation === "limited" ? 429 : 503);
    }
    reservationCompleted = true;
    const authorization = await resolved.authorizeDelivery!(webhookId);
    if (authorization === "suspended") {
      await resolved.finishDelivery!(webhookId, "rejected");
      reservationCompleted = false;
      console.log("sms refused: suspended_before_submission");
      return jsonResponse({ error: "sms_temporarily_unavailable" }, 503);
    }
    if (authorization !== "authorized") {
      throw new Error("sms_submission_not_authorized");
    }
    providerAttempted = true;
    const outcome = await deliverSms(request, resolved);
    const state = outcome.state;
    await resolved.finishDelivery!(webhookId, state);
    console.log(
      `sms state=${state} reason=${outcome.reason ?? ""}`,
    );
    return jsonResponse(
      state === "submitted"
        ? { submitted: true, delivery: "pending" }
        : outcome.body,
      state === "submitted" ? 200 : outcome.status,
    );
  } catch (error) {
    console.error(
      `sms delivery failed: ${
        providerAttempted ? "delivery_uncertain" : "control_plane_failure"
      }`,
    );
    if (reservationCompleted) {
      try {
        await resolved.finishDelivery!(
          webhookId,
          providerAttempted ? "uncertain" : "failed",
        );
      } catch { /* retain the reservation; never retry it */ }
    }
    return jsonResponse(
      {
        error: "sms_delivery_failed",
        detail: "provider_transport_failure",
      },
      502,
    );
  }
}

async function keyedHash(
  value: string,
  env: (name: string) => string | undefined,
): Promise<string> {
  const key = (env("SMS_BUDGET_HASH_SECRET") ?? "").trim();
  if (key.length < 32) throw new Error("sms_budget_hash_secret_missing");
  const cryptoKey = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(key),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const bytes = await crypto.subtle.sign(
    "HMAC",
    cryptoKey,
    new TextEncoder().encode(value),
  );
  return Array.from(
    new Uint8Array(bytes),
    (v) => v.toString(16).padStart(2, "0"),
  ).join("");
}

async function reserveSmsDelivery(
  input: {
    webhookId: string;
    phoneHash: string;
    accountHash: string;
    providerName: string;
    providerConfigured: boolean;
  },
  env: (name: string) => string | undefined,
  fetchImpl: typeof fetch,
): Promise<string> {
  const result = await smsRpc(
    "reserve_auth_sms_delivery",
    {
      p_webhook_id: input.webhookId,
      p_phone_hash: input.phoneHash,
      p_account_hash: input.accountHash,
      p_ip_hash: null,
      p_provider_name: input.providerName,
      p_provider_configured: input.providerConfigured,
    },
    env,
    fetchImpl,
  );
  if (typeof result !== "string") {
    throw new Error("sms_reservation_unavailable");
  }
  return result;
}

async function authorizeSmsDelivery(
  webhookId: string,
  env: (name: string) => string | undefined,
  fetchImpl: typeof fetch,
): Promise<string> {
  const result = await smsRpc(
    "begin_auth_sms_delivery",
    { p_webhook_id: webhookId },
    env,
    fetchImpl,
  );
  if (typeof result !== "string") {
    throw new Error("sms_submission_control_unavailable");
  }
  return result;
}

function providerReadiness(
  env: (name: string) => string | undefined,
): { providerName: string; providerConfigured: boolean } {
  const providerName = (env("SMS_PROVIDER") ?? "infobip").trim().toLowerCase();
  const apiKey = providerName === "4jawaly"
    ? env("FOURJAWALY_API_KEY")
    : providerName === "taqnyat"
    ? env("TAQNYAT_API_TOKEN")
    : providerName === "infobip"
    ? env("INFOBIP_API_KEY")
    : undefined;
  const secondCredential = providerName === "4jawaly"
    ? env("FOURJAWALY_API_SECRET")
    : providerName === "infobip"
    ? env("INFOBIP_BASE_URL")
    : undefined;
  const senderReady = providerName === "taqnyat"
    ? Boolean(env("TAQNYAT_SENDER")?.trim())
    : providerName === "4jawaly"
    ? Boolean(env("FOURJAWALY_SENDER")?.trim())
    : true;
  const known = ["infobip", "taqnyat", "4jawaly"].includes(providerName);
  return {
    providerName: known ? providerName : "unknown",
    providerConfigured: Boolean(
      known && apiKey?.trim() && senderReady &&
        (providerName === "taqnyat" || secondCredential?.trim()),
    ),
  };
}

async function finishSmsDelivery(
  id: string,
  state: string,
  env: (name: string) => string | undefined,
  fetchImpl: typeof fetch,
): Promise<void> {
  await smsRpc(
    "finish_auth_sms_delivery",
    { p_webhook_id: id, p_state: state },
    env,
    fetchImpl,
  );
}

async function smsRpc(
  name: string,
  body: unknown,
  env: (name: string) => string | undefined,
  fetchImpl: typeof fetch,
): Promise<unknown> {
  const rawUrl = env("SUPABASE_URL") ?? "",
    serviceKey = env("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  let url: URL;
  try {
    url = new URL(rawUrl);
  } catch {
    throw new Error("sms_control_unavailable");
  }
  const allowed = url.protocol === "https:" &&
    /^[a-z0-9-]+\.supabase\.co$/i.test(url.hostname);
  const local = url.protocol === "http:" &&
    (url.hostname === "127.0.0.1" || url.hostname === "localhost");
  if ((!allowed && !local) || !serviceKey) {
    throw new Error("sms_control_unavailable");
  }
  const response = await fetchImpl(`${url.origin}/rest/v1/rpc/${name}`, {
    method: "POST",
    signal: AbortSignal.timeout(4000),
    headers: {
      apikey: serviceKey,
      Authorization: `Bearer ${serviceKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
  });
  if (!response.ok) throw new Error("sms_control_unavailable");
  const raw = await response.text();
  if (!raw.trim()) return null;
  try {
    return JSON.parse(raw);
  } catch {
    throw new Error("sms_control_invalid_response");
  }
}
