import type { SmsMessage, SmsResult } from "./infobip.ts";

const SEND_URL = "https://api.taqnyat.sa/v1/messages";
const TIMEOUT_MS = 8_000;

/// Taqnyat transactional SMS transport. The token is sent only to the fixed
/// HTTPS vendor endpoint; sender registration is required by their API.
export async function sendSms(
  apiToken: string,
  message: SmsMessage,
  fetchImpl: typeof fetch = fetch,
): Promise<SmsResult> {
  if (!apiToken.trim()) {
    return { ok: false, error: "taqnyat_token_missing", outcome: "failed" };
  }
  if (!message.sender?.trim()) {
    return { ok: false, error: "taqnyat_sender_missing", outcome: "failed" };
  }
  if (!/^[0-9]{8,15}$/.test(message.to)) {
    return {
      ok: false,
      error: "taqnyat_destination_invalid",
      outcome: "failed",
    };
  }

  let response: Response;
  try {
    response = await fetchImpl(SEND_URL, {
      method: "POST",
      signal: AbortSignal.timeout(TIMEOUT_MS),
      headers: {
        Authorization: `Bearer ${apiToken}`,
        "Content-Type": "application/json; charset=UTF-8",
        Accept: "application/json",
      },
      body: JSON.stringify({
        recipients: [message.to],
        body: message.text,
        sender: message.sender.trim(),
      }),
    });
  } catch (error) {
    return {
      ok: false,
      error: error instanceof DOMException && error.name === "TimeoutError"
        ? "taqnyat_timeout"
        : "taqnyat_transport_failure",
      outcome: "uncertain",
    };
  }

  let body: any = null;
  try {
    body = await response.json();
  } catch {
    return {
      ok: false,
      error: "taqnyat_response_invalid",
      outcome: "uncertain",
    };
  }
  if (!response.ok || body?.statusCode !== 201) {
    return {
      ok: false,
      error: `taqnyat_rejected_${
        safeCode(body?.statusCode ?? response.status)
      }`,
      outcome: response.status >= 500 || response.status === 408
        ? "uncertain"
        : "rejected",
    };
  }
  const rejected = String(body?.rejected ?? "").trim();
  if (rejected && rejected !== "[]") {
    return {
      ok: false,
      error: "taqnyat_destination_rejected",
      outcome: "rejected",
    };
  }
  const messageId = body?.messageId;
  if (
    messageId === undefined || messageId === null || String(messageId) === ""
  ) {
    return {
      ok: false,
      error: "taqnyat_response_missing_message_id",
      outcome: "uncertain",
    };
  }
  return { ok: true, messageId: String(messageId) };
}

function safeCode(value: unknown): string {
  const text = String(value ?? "unknown");
  return /^[0-9]{3}$/.test(text) ? text : "unknown";
}
