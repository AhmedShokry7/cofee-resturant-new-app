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
import { destinationOf, sendSms } from "../_shared/infobip.ts";
import { sendSms as sendFourJawalySms } from "../_shared/fourjawaly.ts";
/// The base64 key `standardwebhooks` wants, from whatever the dashboard
/// displayed.
///
/// Supabase presents the signing secret with its version and prefix attached
/// (`v1,whsec_…`) while the library takes only the base64 part, so both forms
/// arrive here as the same key. A value that is not base64 at all is refused
/// instead of being fed to the HMAC and reported as a bad signature.
export function webhookKeyOf(raw) {
  const value = (raw ?? "").trim().replace(/^v1,/, "");
  const base64 = value.startsWith("whsec_") ? value.slice("whsec_".length) : value;
  if (!base64) return null;
  try {
    const decoded = atob(base64);
    // A 256-bit secret is what the generator issues; a shorter one would be a
    // copy-paste that lost characters.
    return decoded.length >= 32 ? base64 : null;
  } catch  {
    return null;
  }
}
/// The hook body, read from the *verified* payload.
///
/// The OTP is checked rather than trusted: this text goes out under a registered
/// sender ID, so a body that was not signed by GoTrue must not be able to put a
/// link, or a sentence, into a message that looks like it came from this brand.
export function parseSmsRequest(payload) {
  if (!payload || typeof payload !== "object") return null;
  const body = payload;
  const phone = body?.user?.phone;
  const otp = String(body?.sms?.otp ?? "");
  if (!/^[0-9]{4,10}$/.test(otp)) return null;
  return {
    to: destinationOf(typeof phone === "string" ? phone : ""),
    otp
  };
}
/// The text of the message.
///
/// Arabic first, because that is the language the app is written in, and short:
/// Arabic is not in the GSM-7 alphabet, so every message leaves as UCS-2 and
/// anything past 70 characters is billed and delivered as a second part.
export function smsTextOf(otp) {
  return String.fromCharCode(1585, 1605, 1586, 32, 1575, 1604, 1578, 1581, 1602, 1602, 32, 1604, 1578, 1587, 1580, 1610, 1604, 32, 1575, 1604, 1583, 1582, 1608, 1604, 58, 32) + otp + String.fromCharCode(46, 32, 1604, 1575, 32, 1578, 1588, 1575, 1585, 1603, 1607, 32, 1605, 1593, 32, 1571, 1610, 32, 1571, 1581, 1583, 46);
}
/// Checks the signature of one hook call and returns its parsed body.
///
/// The raw text is what was signed, so it is verified first and parsed second -
/// re-serialising the JSON would change the bytes and break the digest.
export async function verifyHookPayload(rawBody, headers, secret) {
  const key = webhookKeyOf(secret);
  if (!key) return {
    error: "hook_secret_not_configured"
  };
  let wh;
  try {
    wh = new Webhook(key);
  } catch  {
    return {
      error: "hook_secret_invalid"
    };
  }
  try {
    return {
      payload: wh.verify(rawBody, headers)
    };
  } catch (error) {
    const name = error instanceof Error ? error.name : "";
    // An old timestamp means the request was captured and replayed, which is a
    // different answer from "someone signed with another key".
    const reason = name === "WebhookExpiredError" ? "signature_expired" : "signature_mismatch";
    return {
      error: reason
    };
  }
}
/// The whole delivery of one code.
export async function deliverSms(request, deps) {
  if (request.to === null) {
    return {
      status: 400,
      body: {
        error: "invalid_phone_number"
      },
      reason: "invalid_phone_number"
    };
  }
  const provider = (deps.env("SMS_PROVIDER") ?? "infobip").trim().toLowerCase();
  const isFourJawaly = provider === "4jawaly";
  if (provider !== "infobip" && !isFourJawaly) {
    return {
      status: 503,
      body: {
        error: "sms_provider_not_supported"
      },
      reason: "sms_provider_not_supported"
    };
  }
  const apiKey = deps.env(isFourJawaly ? "FOURJAWALY_API_KEY" : "INFOBIP_API_KEY") ?? "";
  const credentialTwo = deps.env(isFourJawaly ? "FOURJAWALY_API_SECRET" : "INFOBIP_BASE_URL") ?? "";
  if (!apiKey || !credentialTwo) {
    // Configured later is not broken now: the answer says the provider is
    // missing, and GoTrue turns that into a failure the app can report.
    return {
      status: 503,
      body: {
        error: "sms_not_configured"
      },
      reason: "sms_not_configured"
    };
  }
  const message = {
    to: request.to,
    sender: deps.env(isFourJawaly ? "FOURJAWALY_SENDER" : "INFOBIP_SENDER") ?? null,
    text: smsTextOf(request.otp)
  };
  const result = isFourJawaly ? await (deps.sendFourJawaly ?? (()=>Promise.resolve({
      ok: false,
      error: "4jawaly_sender_not_configured"
    })))(apiKey, credentialTwo, message) : await deps.send(apiKey, credentialTwo, message);
  if (result.ok) {
    return {
      status: 200,
      body: {
        sent: true,
        messageId: result.messageId ?? null
      }
    };
  }
  return {
    status: 502,
    body: {
      error: "sms_provider_rejected",
      detail: result.error ?? "unknown_error"
    },
    reason: result.error
  };
}
function headerRecord(req) {
  const out = {};
  req.headers.forEach((value, name)=>{
    out[name] = value;
  });
  return out;
}
function jsonResponse(body, status) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json"
    }
  });
}
/// The entry point of the function.
export async function handleSmsRequest(req, deps) {
  if (req.method !== "POST") {
    return jsonResponse({
      error: "method_not_allowed"
    }, 405);
  }
  const env = deps?.env ?? ((name)=>Deno.env.get(name));
  let rawBody = "";
  try {
    rawBody = await (deps?.readBody ?? ((r)=>r.text()))(req);
  } catch  {
    return jsonResponse({
      error: "unreadable_body"
    }, 400);
  }
  const verified = await verifyHookPayload(rawBody, headerRecord(req), env("SEND_SMS_HOOK_SECRET") ?? "");
  if ("error" in verified) {
    // The reason is technical, so it goes to the runtime log the person
    // debugging the hook reads, and not into a body a customer might see.
    console.warn(`sms hook refused a request: ${verified.error}`);
    return jsonResponse({
      error: "unauthorized"
    }, 401);
  }
  const request = parseSmsRequest(verified.payload);
  if (!request) {
    return jsonResponse({
      error: "invalid_payload"
    }, 400);
  }
  const resolved = {
    env,
    fetch: deps?.fetch ?? fetch,
    readBody: deps?.readBody ?? ((r)=>r.text()),
    send: deps?.send ?? ((apiKey, baseUrl, message)=>sendSms(apiKey, baseUrl, message, deps?.fetch ?? fetch)),
    sendFourJawaly: deps?.sendFourJawaly ?? ((apiKey, apiSecret, message)=>sendFourJawalySms(apiKey, apiSecret, message, deps?.fetch ?? fetch))
  };
  try {
    const outcome = await deliverSms(request, resolved);
    console.log(`sms sent=${outcome.status < 300 ? 1 : 0} reason=${outcome.reason ?? ""}`);
    return jsonResponse(outcome.body, outcome.status);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error("sms delivery failed:", message);
    return jsonResponse({
      error: "sms_delivery_failed",
      detail: message.slice(0, 160)
    }, 502);
  }
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9zZW5kLXNtcy9oYW5kbGVyLnRzIl0sInNvdXJjZXNDb250ZW50IjpbIi8vIFN1cGFiYXNlIEVkZ2UgRnVuY3Rpb246IHNlbmQtc21zIOKAlCBoYW5kbGVyXG4vL1xuLy8gRGVsaXZlcnMgdGhlIG9uZS10aW1lIGNvZGUgb2YgYSBwaG9uZSBzaWduLWluIHRvIHRoZSBudW1iZXIgR29UcnVlIHJlYWQgZnJvbVxuLy8gdGhlIGFjY291bnQsIHRocm91Z2ggdGhlIFNNUyBwcm92aWRlci5cbi8vXG4vLyBUaGUgY2FsbGVyIGlzIEdvVHJ1ZSBpdHNlbGYsIG5vdCB0aGUgYXBwOiBTdXBhYmFzZSBjYWxscyB0aGlzIGZ1bmN0aW9uIGFzIGl0c1xuLy8gXCJTZW5kIFNNU1wiIGF1dGggaG9vay4gUHJvdmlkZXIgY3JlZGVudGlhbHMgYXJlIGhlbGQgb25seSBpbiBFZGdlIEZ1bmN0aW9uXG4vLyBzZWNyZXRzLiBJbmZvYmlwIHJlbWFpbnMgdGhlIGRlZmF1bHQgZm9yIGV4aXN0aW5nIGRlcGxveW1lbnRzOyA0SmF3YWx5IGlzXG4vLyBzZWxlY3RlZCBleHBsaWNpdGx5IHdpdGggU01TX1BST1ZJREVSPTRqYXdhbHkuXG4vL1xuLy8gVHdvIHJ1bGVzIHNoYXBlIGV2ZXJ5dGhpbmcgYmVsb3c6XG4vL1xuLy8gMS4gVGhlIGhvb2sgZGVjaWRlcyB3aGV0aGVyIGEgY3VzdG9tZXIgZ2V0cyBhIGNvZGUuIEEgc2lnbmF0dXJlIHRoYXQgZG9lcyBub3Rcbi8vICAgIHZlcmlmeSBpcyByZWZ1c2VkLCBzbyBub2JvZHkgd2hvIGd1ZXNzZXMgdGhlIFVSTCBjYW4gc3BlbmQgdGhlIGFjY291bnQnc1xuLy8gICAgY3JlZGl0IG9yIHRleHQgYW4gYXJiaXRyYXJ5IG51bWJlciBvbiB0aGlzIGJyYW5kLlxuLy8gMi4gTm90aGluZyBhIGN1c3RvbWVyIGNhbiBiZSBpZGVudGlmaWVkIGJ5IGlzIHdyaXR0ZW4gdG8gdGhlIHJ1bnRpbWUgbG9nOiBub1xuLy8gICAgcGhvbmUgbnVtYmVyLCBubyBjb2RlLiBUaGUgbG9nIGxpbmUgY2FycmllcyB0aGUgcHJvdmlkZXIncyByZWFzb24gb25seS5cbi8vXG4vLyBTZWNyZXRzIChzZXQgdGhlbSB3aXRoIGBzdXBhYmFzZSBzZWNyZXRzIHNldGApOlxuLy8gICBTRU5EX1NNU19IT09LX1NFQ1JFVCAtIHRoZSBzaWduaW5nIHNlY3JldCB0aGUgZGFzaGJvYXJkIHNob3dzIGZvciB0aGUgaG9vayxcbi8vICAgICAgICAgICAgICAgICAgICAgICAgICB3aXRoIGl0cyBgd2hzZWNfYCBwcmVmaXhcbi8vICAgSU5GT0JJUF9BUElfS0VZICAgICAgLSB0aGUgQVBJIGtleSBvZiB0aGUgSW5mb2JpcCBhY2NvdW50XG4vLyAgIElORk9CSVBfQkFTRV9VUkwgICAgIC0gdGhlIGJhc2UgVVJMIHRoZSBjb25zb2xlIHByaW50cywgZS5nLiBgeHh4LmluZm9iaXAuY29tYFxuLy8gICBJTkZPQklQX1NFTkRFUiAgICAgICAtIG9wdGlvbmFsLCB0aGUgcmVnaXN0ZXJlZCBzZW5kZXIgSUQ7IHdpdGhvdXQgaXQgdGhlXG4vLyAgICAgICAgICAgICAgICAgICAgICAgICAgYWNjb3VudCBkZWZhdWx0IChvZnRlbiBhIHNoYXJlZCB0ZXN0IHNlbmRlcikgaXMgdXNlZFxuLy8gICBTTVNfUFJPVklERVIgICAgICAgICAtIHNldCB0byA0amF3YWx5IHRvIHNlbGVjdCB0aGF0IHByb3ZpZGVyXG4vLyAgIEZPVVJKQVdBTFlfQVBJX0tFWSAvIEZPVVJKQVdBTFlfQVBJX1NFQ1JFVCAvIEZPVVJKQVdBTFlfU0VOREVSXG5cbmltcG9ydCB7IFdlYmhvb2sgfSBmcm9tIFwiaHR0cHM6Ly9lc20uc2gvc3RhbmRhcmR3ZWJob29rc0AxLjAuMFwiO1xuaW1wb3J0IHtcbiAgZGVzdGluYXRpb25PZixcbiAgc2VuZFNtcyxcbiAgdHlwZSBTbXNNZXNzYWdlLFxuICB0eXBlIFNtc1Jlc3VsdCxcbn0gZnJvbSBcIi4uL19zaGFyZWQvaW5mb2JpcC50c1wiO1xuaW1wb3J0IHsgc2VuZFNtcyBhcyBzZW5kRm91ckphd2FseVNtcyB9IGZyb20gXCIuLi9fc2hhcmVkL2ZvdXJqYXdhbHkudHNcIjtcblxuLy8vIFRoZSBib2R5IEdvVHJ1ZSBoYW5kcyB0aGUgaG9vay5cbmV4cG9ydCB0eXBlIFNtc1JlcXVlc3QgPSB7XG4gIC8vLyBUaGUgZGVzdGluYXRpb24gZXhhY3RseSBhcyB0aGUgcHJvdmlkZXIgbmVlZHMgaXQsIG9yIG51bGwgd2hlbiB0aGVcbiAgLy8vIGFjY291bnQgaGFzIG5vIHJvdXRhYmxlIG51bWJlci5cbiAgdG86IHN0cmluZyB8IG51bGw7XG4gIC8vLyBUaGUgY29kZSwgYWxyZWFkeSB2YWxpZGF0ZWQgdG8gYmUgZGlnaXRzLlxuICBvdHA6IHN0cmluZztcbn07XG5cbi8vLyBFdmVyeXRoaW5nIHRoZSBoYW5kbGVyIG5lZWRzIGZyb20gdGhlIG91dHNpZGUgd29ybGQuXG5leHBvcnQgdHlwZSBTbXNEZXBzID0ge1xuICBlbnY6IChuYW1lOiBzdHJpbmcpID0+IHN0cmluZyB8IHVuZGVmaW5lZDtcbiAgZmV0Y2g6IHR5cGVvZiBmZXRjaDtcbiAgLy8vIFJlYWRzIHRoZSByYXcgdGV4dCBvZiBhIHJlcXVlc3QgYmVmb3JlIGl0IGlzIHBhcnNlZCwgYmVjYXVzZSB0aGVcbiAgLy8vIHNpZ25hdHVyZSBjb3ZlcnMgdGhvc2UgZXhhY3QgYnl0ZXMuXG4gIHJlYWRCb2R5OiAocmVxOiBSZXF1ZXN0KSA9PiBQcm9taXNlPHN0cmluZz47XG4gIC8vLyBIYW5kcyBvbmUgbWVzc2FnZSB0byB0aGUgcHJvdmlkZXIuXG4gIHNlbmQ6IChcbiAgICBhcGlLZXk6IHN0cmluZyxcbiAgICBiYXNlVXJsOiBzdHJpbmcsXG4gICAgbWVzc2FnZTogU21zTWVzc2FnZSxcbiAgKSA9PiBQcm9taXNlPFNtc1Jlc3VsdD47XG4gIHNlbmRGb3VySmF3YWx5PzogKFxuICAgIGFwaUtleTogc3RyaW5nLFxuICAgIGFwaVNlY3JldDogc3RyaW5nLFxuICAgIG1lc3NhZ2U6IFNtc01lc3NhZ2UsXG4gICkgPT4gUHJvbWlzZTxTbXNSZXN1bHQ+O1xufTtcblxuZXhwb3J0IHR5cGUgU21zT3V0Y29tZSA9IHtcbiAgc3RhdHVzOiBudW1iZXI7XG4gIGJvZHk6IFJlY29yZDxzdHJpbmcsIHVua25vd24+O1xuICByZWFzb24/OiBzdHJpbmc7XG59O1xuXG4vLy8gVGhlIGJhc2U2NCBrZXkgYHN0YW5kYXJkd2ViaG9va3NgIHdhbnRzLCBmcm9tIHdoYXRldmVyIHRoZSBkYXNoYm9hcmRcbi8vLyBkaXNwbGF5ZWQuXG4vLy9cbi8vLyBTdXBhYmFzZSBwcmVzZW50cyB0aGUgc2lnbmluZyBzZWNyZXQgd2l0aCBpdHMgdmVyc2lvbiBhbmQgcHJlZml4IGF0dGFjaGVkXG4vLy8gKGB2MSx3aHNlY1/igKZgKSB3aGlsZSB0aGUgbGlicmFyeSB0YWtlcyBvbmx5IHRoZSBiYXNlNjQgcGFydCwgc28gYm90aCBmb3Jtc1xuLy8vIGFycml2ZSBoZXJlIGFzIHRoZSBzYW1lIGtleS4gQSB2YWx1ZSB0aGF0IGlzIG5vdCBiYXNlNjQgYXQgYWxsIGlzIHJlZnVzZWRcbi8vLyBpbnN0ZWFkIG9mIGJlaW5nIGZlZCB0byB0aGUgSE1BQyBhbmQgcmVwb3J0ZWQgYXMgYSBiYWQgc2lnbmF0dXJlLlxuZXhwb3J0IGZ1bmN0aW9uIHdlYmhvb2tLZXlPZihyYXc6IHN0cmluZyB8IHVuZGVmaW5lZCk6IHN0cmluZyB8IG51bGwge1xuICBjb25zdCB2YWx1ZSA9IChyYXcgPz8gXCJcIikudHJpbSgpLnJlcGxhY2UoL152MSwvLCBcIlwiKTtcbiAgY29uc3QgYmFzZTY0ID0gdmFsdWUuc3RhcnRzV2l0aChcIndoc2VjX1wiKVxuICAgID8gdmFsdWUuc2xpY2UoXCJ3aHNlY19cIi5sZW5ndGgpXG4gICAgOiB2YWx1ZTtcbiAgaWYgKCFiYXNlNjQpIHJldHVybiBudWxsO1xuICB0cnkge1xuICAgIGNvbnN0IGRlY29kZWQgPSBhdG9iKGJhc2U2NCk7XG4gICAgLy8gQSAyNTYtYml0IHNlY3JldCBpcyB3aGF0IHRoZSBnZW5lcmF0b3IgaXNzdWVzOyBhIHNob3J0ZXIgb25lIHdvdWxkIGJlIGFcbiAgICAvLyBjb3B5LXBhc3RlIHRoYXQgbG9zdCBjaGFyYWN0ZXJzLlxuICAgIHJldHVybiBkZWNvZGVkLmxlbmd0aCA+PSAzMiA/IGJhc2U2NCA6IG51bGw7XG4gIH0gY2F0Y2gge1xuICAgIHJldHVybiBudWxsO1xuICB9XG59XG5cbi8vLyBUaGUgaG9vayBib2R5LCByZWFkIGZyb20gdGhlICp2ZXJpZmllZCogcGF5bG9hZC5cbi8vL1xuLy8vIFRoZSBPVFAgaXMgY2hlY2tlZCByYXRoZXIgdGhhbiB0cnVzdGVkOiB0aGlzIHRleHQgZ29lcyBvdXQgdW5kZXIgYSByZWdpc3RlcmVkXG4vLy8gc2VuZGVyIElELCBzbyBhIGJvZHkgdGhhdCB3YXMgbm90IHNpZ25lZCBieSBHb1RydWUgbXVzdCBub3QgYmUgYWJsZSB0byBwdXQgYVxuLy8vIGxpbmssIG9yIGEgc2VudGVuY2UsIGludG8gYSBtZXNzYWdlIHRoYXQgbG9va3MgbGlrZSBpdCBjYW1lIGZyb20gdGhpcyBicmFuZC5cbmV4cG9ydCBmdW5jdGlvbiBwYXJzZVNtc1JlcXVlc3QocGF5bG9hZDogdW5rbm93bik6IFNtc1JlcXVlc3QgfCBudWxsIHtcbiAgaWYgKCFwYXlsb2FkIHx8IHR5cGVvZiBwYXlsb2FkICE9PSBcIm9iamVjdFwiKSByZXR1cm4gbnVsbDtcbiAgY29uc3QgYm9keSA9IHBheWxvYWQgYXMgYW55O1xuICBjb25zdCBwaG9uZSA9IGJvZHk/LnVzZXI/LnBob25lO1xuICBjb25zdCBvdHAgPSBTdHJpbmcoYm9keT8uc21zPy5vdHAgPz8gXCJcIik7XG4gIGlmICghL15bMC05XXs0LDEwfSQvLnRlc3Qob3RwKSkgcmV0dXJuIG51bGw7XG4gIHJldHVybiB7IHRvOiBkZXN0aW5hdGlvbk9mKHR5cGVvZiBwaG9uZSA9PT0gXCJzdHJpbmdcIiA/IHBob25lIDogXCJcIiksIG90cCB9O1xufVxuXG4vLy8gVGhlIHRleHQgb2YgdGhlIG1lc3NhZ2UuXG4vLy9cbi8vLyBBcmFiaWMgZmlyc3QsIGJlY2F1c2UgdGhhdCBpcyB0aGUgbGFuZ3VhZ2UgdGhlIGFwcCBpcyB3cml0dGVuIGluLCBhbmQgc2hvcnQ6XG4vLy8gQXJhYmljIGlzIG5vdCBpbiB0aGUgR1NNLTcgYWxwaGFiZXQsIHNvIGV2ZXJ5IG1lc3NhZ2UgbGVhdmVzIGFzIFVDUy0yIGFuZFxuLy8vIGFueXRoaW5nIHBhc3QgNzAgY2hhcmFjdGVycyBpcyBiaWxsZWQgYW5kIGRlbGl2ZXJlZCBhcyBhIHNlY29uZCBwYXJ0LlxuZXhwb3J0IGZ1bmN0aW9uIHNtc1RleHRPZihvdHA6IHN0cmluZyk6IHN0cmluZyB7XG4gIHJldHVybiBTdHJpbmcuZnJvbUNoYXJDb2RlKFxuICAgIDE1ODUsXG4gICAgMTYwNSxcbiAgICAxNTg2LFxuICAgIDMyLFxuICAgIDE1NzUsXG4gICAgMTYwNCxcbiAgICAxNTc4LFxuICAgIDE1ODEsXG4gICAgMTYwMixcbiAgICAxNjAyLFxuICAgIDMyLFxuICAgIDE2MDQsXG4gICAgMTU3OCxcbiAgICAxNTg3LFxuICAgIDE1ODAsXG4gICAgMTYxMCxcbiAgICAxNjA0LFxuICAgIDMyLFxuICAgIDE1NzUsXG4gICAgMTYwNCxcbiAgICAxNTgzLFxuICAgIDE1ODIsXG4gICAgMTYwOCxcbiAgICAxNjA0LFxuICAgIDU4LFxuICAgIDMyLFxuICApICsgb3RwICtcbiAgICBTdHJpbmcuZnJvbUNoYXJDb2RlKFxuICAgICAgNDYsXG4gICAgICAzMixcbiAgICAgIDE2MDQsXG4gICAgICAxNTc1LFxuICAgICAgMzIsXG4gICAgICAxNTc4LFxuICAgICAgMTU4OCxcbiAgICAgIDE1NzUsXG4gICAgICAxNTg1LFxuICAgICAgMTYwMyxcbiAgICAgIDE2MDcsXG4gICAgICAzMixcbiAgICAgIDE2MDUsXG4gICAgICAxNTkzLFxuICAgICAgMzIsXG4gICAgICAxNTcxLFxuICAgICAgMTYxMCxcbiAgICAgIDMyLFxuICAgICAgMTU3MSxcbiAgICAgIDE1ODEsXG4gICAgICAxNTgzLFxuICAgICAgNDYsXG4gICAgKTtcbn1cblxuLy8vIENoZWNrcyB0aGUgc2lnbmF0dXJlIG9mIG9uZSBob29rIGNhbGwgYW5kIHJldHVybnMgaXRzIHBhcnNlZCBib2R5LlxuLy8vXG4vLy8gVGhlIHJhdyB0ZXh0IGlzIHdoYXQgd2FzIHNpZ25lZCwgc28gaXQgaXMgdmVyaWZpZWQgZmlyc3QgYW5kIHBhcnNlZCBzZWNvbmQgLVxuLy8vIHJlLXNlcmlhbGlzaW5nIHRoZSBKU09OIHdvdWxkIGNoYW5nZSB0aGUgYnl0ZXMgYW5kIGJyZWFrIHRoZSBkaWdlc3QuXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gdmVyaWZ5SG9va1BheWxvYWQoXG4gIHJhd0JvZHk6IHN0cmluZyxcbiAgaGVhZGVyczogUmVjb3JkPHN0cmluZywgc3RyaW5nPixcbiAgc2VjcmV0OiBzdHJpbmcsXG4pOiBQcm9taXNlPHsgcGF5bG9hZDogdW5rbm93biB9IHwgeyBlcnJvcjogc3RyaW5nIH0+IHtcbiAgY29uc3Qga2V5ID0gd2ViaG9va0tleU9mKHNlY3JldCk7XG4gIGlmICgha2V5KSByZXR1cm4geyBlcnJvcjogXCJob29rX3NlY3JldF9ub3RfY29uZmlndXJlZFwiIH07XG4gIGxldCB3aDogV2ViaG9vaztcbiAgdHJ5IHtcbiAgICB3aCA9IG5ldyBXZWJob29rKGtleSk7XG4gIH0gY2F0Y2gge1xuICAgIHJldHVybiB7IGVycm9yOiBcImhvb2tfc2VjcmV0X2ludmFsaWRcIiB9O1xuICB9XG4gIHRyeSB7XG4gICAgcmV0dXJuIHsgcGF5bG9hZDogd2gudmVyaWZ5KHJhd0JvZHksIGhlYWRlcnMpIH07XG4gIH0gY2F0Y2ggKGVycm9yKSB7XG4gICAgY29uc3QgbmFtZSA9IGVycm9yIGluc3RhbmNlb2YgRXJyb3IgPyBlcnJvci5uYW1lIDogXCJcIjtcbiAgICAvLyBBbiBvbGQgdGltZXN0YW1wIG1lYW5zIHRoZSByZXF1ZXN0IHdhcyBjYXB0dXJlZCBhbmQgcmVwbGF5ZWQsIHdoaWNoIGlzIGFcbiAgICAvLyBkaWZmZXJlbnQgYW5zd2VyIGZyb20gXCJzb21lb25lIHNpZ25lZCB3aXRoIGFub3RoZXIga2V5XCIuXG4gICAgY29uc3QgcmVhc29uID0gbmFtZSA9PT0gXCJXZWJob29rRXhwaXJlZEVycm9yXCJcbiAgICAgID8gXCJzaWduYXR1cmVfZXhwaXJlZFwiXG4gICAgICA6IFwic2lnbmF0dXJlX21pc21hdGNoXCI7XG4gICAgcmV0dXJuIHsgZXJyb3I6IHJlYXNvbiB9O1xuICB9XG59XG5cbi8vLyBUaGUgd2hvbGUgZGVsaXZlcnkgb2Ygb25lIGNvZGUuXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gZGVsaXZlclNtcyhcbiAgcmVxdWVzdDogU21zUmVxdWVzdCxcbiAgZGVwczogU21zRGVwcyxcbik6IFByb21pc2U8U21zT3V0Y29tZT4ge1xuICBpZiAocmVxdWVzdC50byA9PT0gbnVsbCkge1xuICAgIHJldHVybiB7XG4gICAgICBzdGF0dXM6IDQwMCxcbiAgICAgIGJvZHk6IHsgZXJyb3I6IFwiaW52YWxpZF9waG9uZV9udW1iZXJcIiB9LFxuICAgICAgcmVhc29uOiBcImludmFsaWRfcGhvbmVfbnVtYmVyXCIsXG4gICAgfTtcbiAgfVxuXG4gIGNvbnN0IHByb3ZpZGVyID0gKGRlcHMuZW52KFwiU01TX1BST1ZJREVSXCIpID8/IFwiaW5mb2JpcFwiKS50cmltKCkudG9Mb3dlckNhc2UoKTtcbiAgY29uc3QgaXNGb3VySmF3YWx5ID0gcHJvdmlkZXIgPT09IFwiNGphd2FseVwiO1xuICBpZiAocHJvdmlkZXIgIT09IFwiaW5mb2JpcFwiICYmICFpc0ZvdXJKYXdhbHkpIHtcbiAgICByZXR1cm4ge1xuICAgICAgc3RhdHVzOiA1MDMsXG4gICAgICBib2R5OiB7IGVycm9yOiBcInNtc19wcm92aWRlcl9ub3Rfc3VwcG9ydGVkXCIgfSxcbiAgICAgIHJlYXNvbjogXCJzbXNfcHJvdmlkZXJfbm90X3N1cHBvcnRlZFwiLFxuICAgIH07XG4gIH1cblxuICBjb25zdCBhcGlLZXkgPVxuICAgIGRlcHMuZW52KGlzRm91ckphd2FseSA/IFwiRk9VUkpBV0FMWV9BUElfS0VZXCIgOiBcIklORk9CSVBfQVBJX0tFWVwiKSA/PyBcIlwiO1xuICBjb25zdCBjcmVkZW50aWFsVHdvID0gZGVwcy5lbnYoXG4gICAgaXNGb3VySmF3YWx5ID8gXCJGT1VSSkFXQUxZX0FQSV9TRUNSRVRcIiA6IFwiSU5GT0JJUF9CQVNFX1VSTFwiLFxuICApID8/IFwiXCI7XG4gIGlmICghYXBpS2V5IHx8ICFjcmVkZW50aWFsVHdvKSB7XG4gICAgLy8gQ29uZmlndXJlZCBsYXRlciBpcyBub3QgYnJva2VuIG5vdzogdGhlIGFuc3dlciBzYXlzIHRoZSBwcm92aWRlciBpc1xuICAgIC8vIG1pc3NpbmcsIGFuZCBHb1RydWUgdHVybnMgdGhhdCBpbnRvIGEgZmFpbHVyZSB0aGUgYXBwIGNhbiByZXBvcnQuXG4gICAgcmV0dXJuIHtcbiAgICAgIHN0YXR1czogNTAzLFxuICAgICAgYm9keTogeyBlcnJvcjogXCJzbXNfbm90X2NvbmZpZ3VyZWRcIiB9LFxuICAgICAgcmVhc29uOiBcInNtc19ub3RfY29uZmlndXJlZFwiLFxuICAgIH07XG4gIH1cblxuICBjb25zdCBtZXNzYWdlOiBTbXNNZXNzYWdlID0ge1xuICAgIHRvOiByZXF1ZXN0LnRvLFxuICAgIHNlbmRlcjogZGVwcy5lbnYoaXNGb3VySmF3YWx5ID8gXCJGT1VSSkFXQUxZX1NFTkRFUlwiIDogXCJJTkZPQklQX1NFTkRFUlwiKSA/P1xuICAgICAgbnVsbCxcbiAgICB0ZXh0OiBzbXNUZXh0T2YocmVxdWVzdC5vdHApLFxuICB9O1xuXG4gIGNvbnN0IHJlc3VsdCA9IGlzRm91ckphd2FseVxuICAgID8gYXdhaXQgKGRlcHMuc2VuZEZvdXJKYXdhbHkgPz8gKCgpID0+XG4gICAgICBQcm9taXNlLnJlc29sdmUoe1xuICAgICAgICBvazogZmFsc2UsXG4gICAgICAgIGVycm9yOiBcIjRqYXdhbHlfc2VuZGVyX25vdF9jb25maWd1cmVkXCIsXG4gICAgICB9KSkpKGFwaUtleSwgY3JlZGVudGlhbFR3bywgbWVzc2FnZSlcbiAgICA6IGF3YWl0IGRlcHMuc2VuZChhcGlLZXksIGNyZWRlbnRpYWxUd28sIG1lc3NhZ2UpO1xuICBpZiAocmVzdWx0Lm9rKSB7XG4gICAgcmV0dXJuIHtcbiAgICAgIHN0YXR1czogMjAwLFxuICAgICAgYm9keTogeyBzZW50OiB0cnVlLCBtZXNzYWdlSWQ6IHJlc3VsdC5tZXNzYWdlSWQgPz8gbnVsbCB9LFxuICAgIH07XG4gIH1cbiAgcmV0dXJuIHtcbiAgICBzdGF0dXM6IDUwMixcbiAgICBib2R5OiB7XG4gICAgICBlcnJvcjogXCJzbXNfcHJvdmlkZXJfcmVqZWN0ZWRcIixcbiAgICAgIGRldGFpbDogcmVzdWx0LmVycm9yID8/IFwidW5rbm93bl9lcnJvclwiLFxuICAgIH0sXG4gICAgcmVhc29uOiByZXN1bHQuZXJyb3IsXG4gIH07XG59XG5cbmZ1bmN0aW9uIGhlYWRlclJlY29yZChyZXE6IFJlcXVlc3QpOiBSZWNvcmQ8c3RyaW5nLCBzdHJpbmc+IHtcbiAgY29uc3Qgb3V0OiBSZWNvcmQ8c3RyaW5nLCBzdHJpbmc+ID0ge307XG4gIHJlcS5oZWFkZXJzLmZvckVhY2goKHZhbHVlLCBuYW1lKSA9PiB7XG4gICAgb3V0W25hbWVdID0gdmFsdWU7XG4gIH0pO1xuICByZXR1cm4gb3V0O1xufVxuXG5mdW5jdGlvbiBqc29uUmVzcG9uc2UoYm9keTogdW5rbm93biwgc3RhdHVzOiBudW1iZXIpOiBSZXNwb25zZSB7XG4gIHJldHVybiBuZXcgUmVzcG9uc2UoSlNPTi5zdHJpbmdpZnkoYm9keSksIHtcbiAgICBzdGF0dXMsXG4gICAgaGVhZGVyczogeyBcIkNvbnRlbnQtVHlwZVwiOiBcImFwcGxpY2F0aW9uL2pzb25cIiB9LFxuICB9KTtcbn1cblxuLy8vIFRoZSBlbnRyeSBwb2ludCBvZiB0aGUgZnVuY3Rpb24uXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gaGFuZGxlU21zUmVxdWVzdChcbiAgcmVxOiBSZXF1ZXN0LFxuICBkZXBzPzogUGFydGlhbDxTbXNEZXBzPixcbik6IFByb21pc2U8UmVzcG9uc2U+IHtcbiAgaWYgKHJlcS5tZXRob2QgIT09IFwiUE9TVFwiKSB7XG4gICAgcmV0dXJuIGpzb25SZXNwb25zZSh7IGVycm9yOiBcIm1ldGhvZF9ub3RfYWxsb3dlZFwiIH0sIDQwNSk7XG4gIH1cblxuICBjb25zdCBlbnYgPSBkZXBzPy5lbnYgPz8gKChuYW1lOiBzdHJpbmcpID0+IERlbm8uZW52LmdldChuYW1lKSk7XG4gIGxldCByYXdCb2R5ID0gXCJcIjtcbiAgdHJ5IHtcbiAgICByYXdCb2R5ID0gYXdhaXQgKGRlcHM/LnJlYWRCb2R5ID8/ICgocikgPT4gci50ZXh0KCkpKShyZXEpO1xuICB9IGNhdGNoIHtcbiAgICByZXR1cm4ganNvblJlc3BvbnNlKHsgZXJyb3I6IFwidW5yZWFkYWJsZV9ib2R5XCIgfSwgNDAwKTtcbiAgfVxuXG4gIGNvbnN0IHZlcmlmaWVkID0gYXdhaXQgdmVyaWZ5SG9va1BheWxvYWQoXG4gICAgcmF3Qm9keSxcbiAgICBoZWFkZXJSZWNvcmQocmVxKSxcbiAgICBlbnYoXCJTRU5EX1NNU19IT09LX1NFQ1JFVFwiKSA/PyBcIlwiLFxuICApO1xuICBpZiAoXCJlcnJvclwiIGluIHZlcmlmaWVkKSB7XG4gICAgLy8gVGhlIHJlYXNvbiBpcyB0ZWNobmljYWwsIHNvIGl0IGdvZXMgdG8gdGhlIHJ1bnRpbWUgbG9nIHRoZSBwZXJzb25cbiAgICAvLyBkZWJ1Z2dpbmcgdGhlIGhvb2sgcmVhZHMsIGFuZCBub3QgaW50byBhIGJvZHkgYSBjdXN0b21lciBtaWdodCBzZWUuXG4gICAgY29uc29sZS53YXJuKGBzbXMgaG9vayByZWZ1c2VkIGEgcmVxdWVzdDogJHt2ZXJpZmllZC5lcnJvcn1gKTtcbiAgICByZXR1cm4ganNvblJlc3BvbnNlKHsgZXJyb3I6IFwidW5hdXRob3JpemVkXCIgfSwgNDAxKTtcbiAgfVxuXG4gIGNvbnN0IHJlcXVlc3QgPSBwYXJzZVNtc1JlcXVlc3QodmVyaWZpZWQucGF5bG9hZCk7XG4gIGlmICghcmVxdWVzdCkge1xuICAgIHJldHVybiBqc29uUmVzcG9uc2UoeyBlcnJvcjogXCJpbnZhbGlkX3BheWxvYWRcIiB9LCA0MDApO1xuICB9XG5cbiAgY29uc3QgcmVzb2x2ZWQ6IFNtc0RlcHMgPSB7XG4gICAgZW52LFxuICAgIGZldGNoOiBkZXBzPy5mZXRjaCA/PyBmZXRjaCxcbiAgICByZWFkQm9keTogZGVwcz8ucmVhZEJvZHkgPz8gKChyKSA9PiByLnRleHQoKSksXG4gICAgc2VuZDogZGVwcz8uc2VuZCA/P1xuICAgICAgKChhcGlLZXksIGJhc2VVcmwsIG1lc3NhZ2UpID0+XG4gICAgICAgIHNlbmRTbXMoYXBpS2V5LCBiYXNlVXJsLCBtZXNzYWdlLCBkZXBzPy5mZXRjaCA/PyBmZXRjaCkpLFxuICAgIHNlbmRGb3VySmF3YWx5OiBkZXBzPy5zZW5kRm91ckphd2FseSA/P1xuICAgICAgKChhcGlLZXksIGFwaVNlY3JldCwgbWVzc2FnZSkgPT5cbiAgICAgICAgc2VuZEZvdXJKYXdhbHlTbXMoYXBpS2V5LCBhcGlTZWNyZXQsIG1lc3NhZ2UsIGRlcHM/LmZldGNoID8/IGZldGNoKSksXG4gIH07XG5cbiAgdHJ5IHtcbiAgICBjb25zdCBvdXRjb21lID0gYXdhaXQgZGVsaXZlclNtcyhyZXF1ZXN0LCByZXNvbHZlZCk7XG4gICAgY29uc29sZS5sb2coXG4gICAgICBgc21zIHNlbnQ9JHtvdXRjb21lLnN0YXR1cyA8IDMwMCA/IDEgOiAwfSByZWFzb249JHtvdXRjb21lLnJlYXNvbiA/PyBcIlwifWAsXG4gICAgKTtcbiAgICByZXR1cm4ganNvblJlc3BvbnNlKG91dGNvbWUuYm9keSwgb3V0Y29tZS5zdGF0dXMpO1xuICB9IGNhdGNoIChlcnJvcikge1xuICAgIGNvbnN0IG1lc3NhZ2UgPSBlcnJvciBpbnN0YW5jZW9mIEVycm9yID8gZXJyb3IubWVzc2FnZSA6IFN0cmluZyhlcnJvcik7XG4gICAgY29uc29sZS5lcnJvcihcInNtcyBkZWxpdmVyeSBmYWlsZWQ6XCIsIG1lc3NhZ2UpO1xuICAgIHJldHVybiBqc29uUmVzcG9uc2UoXG4gICAgICB7IGVycm9yOiBcInNtc19kZWxpdmVyeV9mYWlsZWRcIiwgZGV0YWlsOiBtZXNzYWdlLnNsaWNlKDAsIDE2MCkgfSxcbiAgICAgIDUwMixcbiAgICApO1xuICB9XG59XG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEsNkNBQTZDO0FBQzdDLEVBQUU7QUFDRiwrRUFBK0U7QUFDL0UseUNBQXlDO0FBQ3pDLEVBQUU7QUFDRixnRkFBZ0Y7QUFDaEYsNEVBQTRFO0FBQzVFLDRFQUE0RTtBQUM1RSxpREFBaUQ7QUFDakQsRUFBRTtBQUNGLG9DQUFvQztBQUNwQyxFQUFFO0FBQ0YsZ0ZBQWdGO0FBQ2hGLDhFQUE4RTtBQUM5RSx1REFBdUQ7QUFDdkQsK0VBQStFO0FBQy9FLDZFQUE2RTtBQUM3RSxFQUFFO0FBQ0Ysa0RBQWtEO0FBQ2xELGdGQUFnRjtBQUNoRixvREFBb0Q7QUFDcEQsOERBQThEO0FBQzlELG1GQUFtRjtBQUNuRiw4RUFBOEU7QUFDOUUsZ0ZBQWdGO0FBQ2hGLGtFQUFrRTtBQUNsRSxtRUFBbUU7QUFFbkUsU0FBUyxPQUFPLFFBQVEsd0NBQXdDO0FBQ2hFLFNBQ0UsYUFBYSxFQUNiLE9BQU8sUUFHRix3QkFBd0I7QUFDL0IsU0FBUyxXQUFXLGlCQUFpQixRQUFRLDJCQUEyQjtBQXFDeEUsd0VBQXdFO0FBQ3hFLGNBQWM7QUFDZCxHQUFHO0FBQ0gsNkVBQTZFO0FBQzdFLDhFQUE4RTtBQUM5RSw2RUFBNkU7QUFDN0UscUVBQXFFO0FBQ3JFLE9BQU8sU0FBUyxhQUFhLEdBQXVCO0VBQ2xELE1BQU0sUUFBUSxDQUFDLE9BQU8sRUFBRSxFQUFFLElBQUksR0FBRyxPQUFPLENBQUMsUUFBUTtFQUNqRCxNQUFNLFNBQVMsTUFBTSxVQUFVLENBQUMsWUFDNUIsTUFBTSxLQUFLLENBQUMsU0FBUyxNQUFNLElBQzNCO0VBQ0osSUFBSSxDQUFDLFFBQVEsT0FBTztFQUNwQixJQUFJO0lBQ0YsTUFBTSxVQUFVLEtBQUs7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
// denoCacheMetadata=2901690433153091682,9102443110304192550