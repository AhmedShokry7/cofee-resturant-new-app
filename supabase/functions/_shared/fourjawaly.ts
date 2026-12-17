// 4Jawaly SMS REST client. Credentials stay in Supabase Edge Function secrets.
// The app and database never call this API directly.

import type { SmsMessage, SmsResult } from "./infobip.ts";

const SEND_URL = "https://api-sms.4jawaly.com/api/v1/account/area/sms/send";

export async function sendSms(
  apiKey: string,
  apiSecret: string,
  message: SmsMessage,
  fetchImpl: typeof fetch = fetch,
): Promise<SmsResult> {
  if (!apiKey.trim() || !apiSecret.trim()) {
    return {
      ok: false,
      error: "4jawaly_credentials_missing",
      outcome: "failed",
    };
  }

  const credentials = new TextEncoder().encode(`${apiKey}:${apiSecret}`);
  const basic = btoa(String.fromCharCode(...credentials));
  const body = {
    messages: [
      {
        text: message.text,
        numbers: [message.to],
        ...(message.sender ? { sender: message.sender } : {}),
      },
    ],
  };

  let response: Response;
  try {
    response = await fetchImpl(SEND_URL, {
      method: "POST",
      signal: AbortSignal.timeout(8_000),
      headers: {
        Authorization: `Basic ${basic}`,
        "Content-Type": "application/json",
        Accept: "application/json",
      },
      body: JSON.stringify(body),
    });
  } catch (error) {
    return {
      ok: false,
      error: error instanceof Error ? error.message : String(error),
      outcome: "uncertain",
    };
  }

  const raw = await response.text();
  const parsed = parseJson(raw);
  if (!response.ok) {
    return {
      ok: false,
      error: `4jawaly ${response.status}: ${safeDescription(parsed, raw)}`,
      outcome: response.status >= 500 || response.status === 408
        ? "uncertain"
        : "rejected",
    };
  }

  const refusal = refusalOf(parsed);
  if (refusal) {
    return {
      ok: false,
      error: `4jawaly refused: ${refusal}`,
      outcome: "rejected",
    };
  }

  const messageId = firstString(
    parsed?.data?.job_ids?.[0],
    parsed?.job_ids?.[0],
    parsed?.data?.message_id,
    parsed?.message_id,
    parsed?.messageId,
    parsed?.id,
  );
  return { ok: true, ...(messageId ? { messageId } : {}) };
}

function parseJson(raw: string): any {
  try {
    return raw ? JSON.parse(raw) : null;
  } catch {
    return null;
  }
}

function refusalOf(body: any): string | null {
  if (!body || typeof body !== "object") return null;
  if (body.success === false || body.status === false || body.ok === false) {
    return safeDescription(body, "provider_rejected") || "provider_rejected";
  }
  if (body.error || (Array.isArray(body.errors) && body.errors.length > 0)) {
    return safeDescription(body, "provider_rejected") || "provider_rejected";
  }
  return null;
}

function firstString(...values: unknown[]): string | null {
  for (const value of values) {
    if (typeof value === "string" || typeof value === "number") {
      const text = String(value).trim();
      if (text) return text;
    }
  }
  return null;
}

function safeDescription(body: any, _raw: string): string {
  // Provider messages can echo a recipient or message body. Only return a
  // short machine code; never relay a possible phone number or OTP to logs.
  return firstString(body?.errorCode, body?.code) ?? "provider_error";
}
