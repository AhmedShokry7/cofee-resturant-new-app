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
// 2. Nothing a customer can be identified by is written to the runtime log: no
//    phone number, no code. The log line carries the provider's reason only.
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

/// The body GoTrue hands the hook.
export type SmsRequest = {
  /// The destination exactly as the provider needs it, or null when the
  /// account has no routable number.
  to: string | null;
  /// The code, already validated to be digits.
  otp: string;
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
};

export type SmsOutcome = {
  status: number;
  body: Record<string, unknown>;
  reason?: string;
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
  const otp = String(body?.sms?.otp ?? "");
  if (!/^[0-9]{4,10}$/.test(otp)) return null;
  return { to: destinationOf(typeof phone === "string" ? phone : ""), otp };
}

/// The text of the message.
///
/// Arabic first, because that is the language the app is written in, and short:
/// Arabic is not in the GSM-7 alphabet, so every message leaves as UCS-2 and
/// anything past 70 characters is billed and delivered as a second part.
export function smsTextOf(otp: string): string {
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
    };
  }

  const provider = (deps.env("SMS_PROVIDER") ?? "infobip").trim().toLowerCase();
  const isFourJawaly = provider === "4jawaly";
  if (provider !== "infobip" && !isFourJawaly) {
    return {
      status: 503,
      body: { error: "sms_provider_not_supported" },
      reason: "sms_provider_not_supported",
    };
  }

  const apiKey =
    deps.env(isFourJawaly ? "FOURJAWALY_API_KEY" : "INFOBIP_API_KEY") ?? "";
  const credentialTwo = deps.env(
    isFourJawaly ? "FOURJAWALY_API_SECRET" : "INFOBIP_BASE_URL",
  ) ?? "";
  if (!apiKey || !credentialTwo) {
    // Configured later is not broken now: the answer says the provider is
    // missing, and GoTrue turns that into a failure the app can report.
    return {
      status: 503,
      body: { error: "sms_not_configured" },
      reason: "sms_not_configured",
    };
  }

  const message: SmsMessage = {
    to: request.to,
    sender: deps.env(isFourJawaly ? "FOURJAWALY_SENDER" : "INFOBIP_SENDER") ??
      null,
    text: smsTextOf(request.otp),
  };

  const result = isFourJawaly
    ? await (deps.sendFourJawaly ?? (() =>
      Promise.resolve({
        ok: false,
        error: "4jawaly_sender_not_configured",
      })))(apiKey, credentialTwo, message)
    : await deps.send(apiKey, credentialTwo, message);
  if (result.ok) {
    return {
      status: 200,
      body: { sent: true, messageId: result.messageId ?? null },
    };
  }
  return {
    status: 502,
    body: {
      error: "sms_provider_rejected",
      detail: result.error ?? "unknown_error",
    },
    reason: result.error,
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
  };

  try {
    const outcome = await deliverSms(request, resolved);
    console.log(
      `sms sent=${outcome.status < 300 ? 1 : 0} reason=${outcome.reason ?? ""}`,
    );
    return jsonResponse(outcome.body, outcome.status);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error("sms delivery failed:", message);
    return jsonResponse(
      { error: "sms_delivery_failed", detail: message.slice(0, 160) },
      502,
    );
  }
}
