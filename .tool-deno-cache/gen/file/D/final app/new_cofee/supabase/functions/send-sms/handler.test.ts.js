// supabase/functions/send-sms/handler.test.ts
//
// The rules of the SMS hook, tested without a provider account and without
// sending anything: the environment, the reader and the provider are injected,
// and the requests are signed the way GoTrue signs them.
import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { deliverSms, handleSmsRequest, parseSmsRequest, smsTextOf, verifyHookPayload, webhookKeyOf } from "./handler.ts";
import { destinationOf, infobipHostOf, sendSms } from "../_shared/infobip.ts";
import { sendSms as sendFourJawalySms } from "../_shared/fourjawaly.ts";
/// A 32-byte secret in the base64 form the dashboard generates.
const SECRET = "JclN8JPCT/A4c21ISz18aNo/PJTvjD36/6F6hGnMTKs=";
const HOOK_URL = "https://project.supabase.co/functions/v1/send-sms";
const PHONE = "+966501234567";
const OTP = "123456";
function hookBody(overrides = {}) {
  return JSON.stringify({
    user: {
      id: "u1",
      phone: PHONE,
      ...overrides
    },
    sms: {
      otp: OTP
    }
  });
}
/// The headers of a signed hook call, built the way the standard defines it:
/// the HMAC of `<id>.<timestamp>.<raw body>` with the shared secret.
async function signedHeaders(payload, secret = SECRET, options = {}) {
  const key = await crypto.subtle.importKey("raw", Uint8Array.from(atob(secret), (c)=>c.charCodeAt(0)), {
    name: "HMAC",
    hash: "SHA-256"
  }, false, [
    "sign"
  ]);
  const id = options.id ?? crypto.randomUUID();
  const timestamp = String(options.timestamp ?? Math.floor(Date.now() / 1000));
  const signature = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(`${id}.${timestamp}.${payload}`));
  const encoded = btoa(String.fromCharCode(...new Uint8Array(signature)));
  return {
    "content-type": "application/json",
    "webhook-id": id,
    "webhook-timestamp": timestamp,
    "webhook-signature": `v1,${encoded},t=${timestamp}`
  };
}
function makeDeps(options = {}) {
  const envValues = {
    SEND_SMS_HOOK_SECRET: `v1,whsec_${SECRET}`,
    INFOBIP_API_KEY: "infobip-key",
    INFOBIP_BASE_URL: "acme.infobip.com",
    INFOBIP_SENDER: "GhaimSohob",
    ...options.env
  };
  const sent = [];
  const keys = [];
  return {
    sent,
    keys,
    env: (name)=>envValues[name],
    fetch: globalThis.fetch,
    readBody: (req)=>req.text(),
    async send (apiKey, baseUrl, message) {
      keys.push(`${apiKey}@${baseUrl}`);
      sent.push(message);
      return options.result ?? {
        ok: true,
        messageId: "777"
      };
    },
    async sendFourJawaly (apiKey, apiSecret, message) {
      keys.push(`${apiKey}@${apiSecret}`);
      sent.push(message);
      return options.result ?? {
        ok: true,
        messageId: "777"
      };
    }
  };
}
// --- the signature -----------------------------------------------------------
Deno.test("a request signed by this project is accepted and delivers", async ()=>{
  const body = hookBody();
  const deps = makeDeps();
  const response = await handleSmsRequest(new Request(HOOK_URL, {
    method: "POST",
    body,
    headers: await signedHeaders(body)
  }), deps);
  assertEquals(response.status, 200);
  assertEquals(deps.sent.length, 1);
  assertEquals(deps.sent[0].to, "966501234567");
  assertEquals(deps.sent[0].text.includes(OTP), true);
});
Deno.test("a request signed with another secret is refused before the provider", async ()=>{
  const body = hookBody();
  const other = "0IM2z8BpYQnEjO7yL3oE4cG9ZpF1sW2vX6hN8kR0tYs=";
  const deps = makeDeps();
  const response = await handleSmsRequest(new Request(HOOK_URL, {
    method: "POST",
    body,
    headers: await signedHeaders(body, other)
  }), deps);
  assertEquals(response.status, 401);
  assertEquals(deps.sent.length, 0);
});
Deno.test("a body changed after signing is refused", async ()=>{
  const body = hookBody();
  const headers = await signedHeaders(body);
  const tampered = hookBody({
    phone: "+966509999999"
  });
  const deps = makeDeps();
  const response = await handleSmsRequest(new Request(HOOK_URL, {
    method: "POST",
    body: tampered,
    headers
  }), deps);
  assertEquals(response.status, 401);
  assertEquals(deps.sent.length, 0);
});
Deno.test("a captured request is refused once it is old", async ()=>{
  const body = hookBody();
  const headers = await signedHeaders(body, SECRET, {
    timestamp: Math.floor(Date.now() / 1000) - 3600
  });
  const deps = makeDeps();
  const response = await handleSmsRequest(new Request(HOOK_URL, {
    method: "POST",
    body,
    headers
  }), deps);
  assertEquals(response.status, 401);
  assertEquals(deps.sent.length, 0);
});
Deno.test("an unsigned request is refused", async ()=>{
  const deps = makeDeps();
  const response = await handleSmsRequest(new Request(HOOK_URL, {
    method: "POST",
    body: hookBody(),
    headers: {
      "content-type": "application/json"
    }
  }), deps);
  assertEquals(response.status, 401);
  assertEquals(deps.sent.length, 0);
});
Deno.test("a missing hook secret refuses every request", async ()=>{
  const body = hookBody();
  const deps = makeDeps({
    env: {
      SEND_SMS_HOOK_SECRET: undefined
    }
  });
  const response = await handleSmsRequest(new Request(HOOK_URL, {
    method: "POST",
    body,
    headers: await signedHeaders(body)
  }), deps);
  assertEquals(response.status, 401);
  assertEquals(deps.sent.length, 0);
});
Deno.test("only a POST is a hook call", async ()=>{
  const response = await handleSmsRequest(new Request(HOOK_URL), makeDeps());
  assertEquals(response.status, 405);
});
Deno.test("the secret is read from every form the dashboard shows it in", ()=>{
  assertEquals(webhookKeyOf(SECRET), SECRET);
  assertEquals(webhookKeyOf(`whsec_${SECRET}`), SECRET);
  assertEquals(webhookKeyOf(`v1,whsec_${SECRET}`), SECRET);
  assertEquals(webhookKeyOf(`  v1,whsec_${SECRET}  `), SECRET);
});
Deno.test("a secret that is not a key is refused rather than half-trusted", ()=>{
  assertEquals(webhookKeyOf(undefined), null);
  assertEquals(webhookKeyOf(""), null);
  assertEquals(webhookKeyOf("whsec_"), null);
  assertEquals(webhookKeyOf("not base64 at all !!"), null);
  // Copy-paste that lost characters decodes to a short key.
  assertEquals(webhookKeyOf(btoa("too short")), null);
});
Deno.test("verification names a replay apart from a wrong key", async ()=>{
  const body = hookBody();
  const stale = await signedHeaders(body, SECRET, {
    timestamp: Math.floor(Date.now() / 1000) - 3600
  });
  const expired = await verifyHookPayload(body, stale, SECRET);
  assertEquals("error" in expired, true);
  const other = "0IM2z8BpYQnEjO7yL3oE4cG9ZpF1sW2vX6hN8kR0tYs=";
  const wrongKey = await signedHeaders(body, other);
  assertEquals((await verifyHookPayload(body, wrongKey, SECRET)).error, "signature_mismatch");
});
// --- the payload -------------------------------------------------------------
Deno.test("the code and the number are taken from the hook body", ()=>{
  assertEquals(parseSmsRequest({
    user: {
      phone: PHONE
    },
    sms: {
      otp: OTP
    }
  }), {
    to: "966501234567",
    otp: OTP
  });
});
Deno.test("an empty or foreign destination is refused", ()=>{
  assertEquals(parseSmsRequest({
    user: {},
    sms: {
      otp: OTP
    }
  })?.to, null);
  assertEquals(parseSmsRequest({
    user: {
      phone: "call me"
    },
    sms: {
      otp: OTP
    }
  })?.to, null);
});
Deno.test("a code that is not digits is refused outright", ()=>{
  // The text goes out under a registered sender ID, so nothing that is not a
  // code may be composed into it.
  assertEquals(parseSmsRequest({
    user: {
      phone: PHONE
    },
    sms: {
      otp: ""
    }
  }), null);
  assertEquals(parseSmsRequest({
    user: {
      phone: PHONE
    },
    sms: {
      otp: "https://example.com"
    }
  }), null);
  assertEquals(parseSmsRequest({
    user: {
      phone: PHONE
    },
    sms: {
      otp: "12"
    }
  }), null);
  assertEquals(parseSmsRequest({
    user: {
      phone: PHONE
    },
    sms: {
      otp: "1234"
    }
  })?.otp, "1234");
});
Deno.test("a signed body without the two fields is a 400, not a send", async ()=>{
  const body = JSON.stringify({
    user: {},
    sms: {}
  });
  const deps = makeDeps();
  const response = await handleSmsRequest(new Request(HOOK_URL, {
    method: "POST",
    body,
    headers: await signedHeaders(body)
  }), deps);
  assertEquals(response.status, 400);
  assertEquals(deps.sent.length, 0);
});
Deno.test("the message is Arabic, carries the code, and fits one segment", ()=>{
  const text = smsTextOf(OTP);
  assertEquals(text.includes(OTP), true);
  assertEquals(text.includes("+966"), false);
  // UCS-2 parts at 70 characters: a longer text is billed twice.
  assertEquals(text.length <= 70, true);
  assertEquals(/[؀-ۿ]/.test(text), true);
});
// --- the delivery ------------------------------------------------------------
const request = {
  to: "966501234567",
  otp: OTP
};
Deno.test("a number the hook cannot route is refused before the provider", async ()=>{
  const deps = makeDeps();
  const outcome = await deliverSms({
    to: null,
    otp: OTP
  }, deps);
  assertEquals(outcome.status, 400);
  assertEquals(outcome.body.error, "invalid_phone_number");
  assertEquals(deps.sent.length, 0);
});
Deno.test("a provider without its key is a 503, and nothing is sent", async ()=>{
  const deps = makeDeps({
    env: {
      INFOBIP_API_KEY: ""
    }
  });
  const outcome = await deliverSms(request, deps);
  assertEquals(outcome.status, 503);
  assertEquals(outcome.body.error, "sms_not_configured");
  assertEquals(deps.sent.length, 0);
  const noHost = makeDeps({
    env: {
      INFOBIP_BASE_URL: ""
    }
  });
  assertEquals((await deliverSms(request, noHost)).status, 503);
});
Deno.test("the sender ID is passed when the account has one", async ()=>{
  const deps = makeDeps();
  await deliverSms(request, deps);
  assertEquals(deps.sent[0].sender, "GhaimSohob");
  const bare = makeDeps({
    env: {
      INFOBIP_SENDER: undefined
    }
  });
  await deliverSms(request, bare);
  assertEquals(bare.sent[0].sender, null);
});
Deno.test("4Jawaly is selected only when explicitly configured", async ()=>{
  const deps = makeDeps({
    env: {
      SMS_PROVIDER: "4jawaly",
      FOURJAWALY_API_KEY: "jawaly-key",
      FOURJAWALY_API_SECRET: "jawaly-secret",
      FOURJAWALY_SENDER: "ApprovedSender"
    }
  });
  const outcome = await deliverSms(request, deps);
  assertEquals(outcome.status, 200);
  assertEquals(deps.keys, [
    "jawaly-key@jawaly-secret"
  ]);
  assertEquals(deps.sent[0].sender, "ApprovedSender");
  assertEquals(deps.sent[0].to, "966501234567");
});
Deno.test("unknown SMS provider fails closed instead of choosing a gateway", async ()=>{
  const deps = makeDeps({
    env: {
      SMS_PROVIDER: "unknown"
    }
  });
  const outcome = await deliverSms(request, deps);
  assertEquals(outcome.status, 503);
  assertEquals(outcome.body.error, "sms_provider_not_supported");
  assertEquals(deps.sent.length, 0);
});
Deno.test("a provider refusal is answered as a failure", async ()=>{
  const deps = makeDeps({
    result: {
      ok: false,
      error: "infobip 400: invalid destination address"
    }
  });
  const outcome = await deliverSms(request, deps);
  assertEquals(outcome.status, 502);
  assertEquals(outcome.body.error, "sms_provider_rejected");
  assertEquals(outcome.body.detail, "infobip 400: invalid destination address");
});
Deno.test("the answer never repeats the credential", async ()=>{
  const body = hookBody();
  const deps = makeDeps({
    result: {
      ok: false,
      error: "infobip 401: unauthorized"
    }
  });
  const response = await handleSmsRequest(new Request(HOOK_URL, {
    method: "POST",
    body,
    headers: await signedHeaders(body)
  }), deps);
  const text = await response.text();
  assertEquals(response.status, 502);
  assertEquals(text.includes("infobip-key"), false);
});
// --- the Infobip client ------------------------------------------------------
Deno.test("the provider call is one JSON POST with the key only in the App header", async ()=>{
  const calls = [];
  const result = await sendSms("infobip-key", "acme.infobip.com", {
    to: "966501234567",
    sender: "GhaimSohob",
    text: "كود التحقق: 123456"
  }, (input, init)=>{
    calls.push({
      url: String(input),
      init: init ?? {}
    });
    return Promise.resolve(new Response(JSON.stringify({
      smsCount: 1,
      messages: [
        {
          status: {
            name: "MESSAGE_SENT"
          },
          messageId: 777
        }
      ]
    }), {
      status: 200
    }));
  });
  assertEquals(result.ok, true);
  assertEquals(calls[0].url, "https://acme.infobip.com/sms/3/messages");
  const headers = calls[0].init.headers;
  assertEquals(headers.Authorization, "App infobip-key");
  const body = JSON.parse(String(calls[0].init.body));
  assertEquals(body.messages[0].destinations, [
    {
      to: "966501234567"
    }
  ]);
  assertEquals(body.messages[0].sender, "GhaimSohob");
  assertEquals(body.messages[0].content.text, "كود التحقق: 123456");
});
Deno.test("a sender the account does not override is left out of the body", async ()=>{
  let sent = null;
  await sendSms("infobip-key", "https://acme.infobip.com", {
    to: "966501234567",
    sender: null,
    text: "x"
  }, (_input, init)=>{
    sent = JSON.parse(String(init?.body));
    return Promise.resolve(new Response("{}", {
      status: 200
    }));
  });
  assertEquals("sender" in sent.messages[0], false);
});
Deno.test("the key is only ever sent to an Infobip host", ()=>{
  assertEquals(infobipHostOf("acme.infobip.com"), "acme.infobip.com");
  assertEquals(infobipHostOf("https://acme.infobip.com"), "acme.infobip.com");
  assertEquals(infobipHostOf("acme.infobip.com/sms/3/messages"), "acme.infobip.com");
  assertEquals(infobipHostOf("ACME.Infobip.COM"), "acme.infobip.com");
  assertEquals(infobipHostOf("evil.example.com"), null);
  assertEquals(infobipHostOf("acme.infobip.com.evil.example"), null);
  assertEquals(infobipHostOf("infobip.com"), null);
  assertEquals(infobipHostOf(undefined), null);
});
Deno.test("a host that is not Infobip stops the call before the key", async ()=>{
  let called = 0;
  const result = await sendSms("infobip-key", "evil.example.com", {
    to: "966501234567",
    sender: null,
    text: "x"
  }, ()=>{
    called++;
    return Promise.resolve(new Response("{}", {
      status: 200
    }));
  });
  assertEquals(called, 0);
  assertEquals(result, {
    ok: false,
    error: "infobip_base_url_invalid"
  });
});
Deno.test("a 200 whose destination was rejected is not reported as sent", async ()=>{
  const result = await sendSms("infobip-key", "acme.infobip.com", {
    to: "966501234567",
    sender: null,
    text: "x"
  }, ()=>Promise.resolve(new Response(JSON.stringify({
      smsCount: 1,
      messageStatus: [
        {
          to: 966501234567,
          status: {
            description: "ERROR",
            name: "error"
          }
        }
      ]
    }), {
      status: 200
    })));
  assertEquals(result.ok, false);
  assertEquals(result.error, "infobip refused: ERROR");
});
Deno.test("a queued destination is a success", async ()=>{
  const result = await sendSms("infobip-key", "acme.infobip.com", {
    to: "966501234567",
    sender: null,
    text: "x"
  }, ()=>Promise.resolve(new Response(JSON.stringify({
      smsCount: 1,
      groupId: 777,
      messageStatus: [
        {
          status: {
            description: "MESSAGE_QUEUED"
          }
        }
      ]
    }), {
      status: 200
    })));
  assertEquals(result.ok, true);
  assertEquals(result.messageId, "777");
});
Deno.test("a provider error keeps a short description and no key", async ()=>{
  const body = JSON.stringify({
    errorCode: 1001,
    errorMessage: "the free trial only sends to the verified number",
    traceId: "x".repeat(400)
  });
  const result = await sendSms("infobip-key", "acme.infobip.com", {
    to: "966501234567",
    sender: null,
    text: "x"
  }, ()=>Promise.resolve(new Response(body, {
      status: 400
    })));
  assertEquals(result.ok, false);
  assertEquals(result.error, "infobip 400: the free trial only sends to the verified number");
  assertEquals(result.error.includes("infobip-key"), false);
});
Deno.test("a non-json provider answer still gives a bounded reason", async ()=>{
  const result = await sendSms("infobip-key", "acme.infobip.com", {
    to: "966501234567",
    sender: null,
    text: "x"
  }, ()=>Promise.resolve(new Response("<html>503</html>".repeat(40), {
      status: 503
    })));
  assertEquals(result.ok, false);
  assertEquals(result.error.length <= "infobip 503: ".length + 160, true);
});
Deno.test("a destination arrives as bare digits and nothing else passes", ()=>{
  assertEquals(destinationOf("+966 50 123 4567"), "966501234567");
  assertEquals(destinationOf("966501234567"), "966501234567");
  assertEquals(destinationOf("+96650123456789012345"), null);
  assertEquals(destinationOf(""), null);
  assertEquals(destinationOf(undefined), null);
});
// --- the 4Jawaly client ------------------------------------------------------
Deno.test("4Jawaly gets its Basic credentials and documented SMS body", async ()=>{
  const calls = [];
  const result = await sendFourJawalySms("key", "secret", {
    to: "966501234567",
    sender: "ApprovedSender",
    text: "رمز التحقق: 123456"
  }, (input, init)=>{
    calls.push({
      url: String(input),
      init: init ?? {}
    });
    return Promise.resolve(new Response(JSON.stringify({
      success: true,
      data: {
        job_ids: [
          88
        ]
      }
    }), {
      status: 200
    }));
  });
  assertEquals(result, {
    ok: true,
    messageId: "88"
  });
  assertEquals(calls[0].url, "https://api-sms.4jawaly.com/api/v1/account/area/sms/send");
  const headers = calls[0].init.headers;
  assertEquals(headers.Authorization, `Basic ${btoa("key:secret")}`);
  const body = JSON.parse(String(calls[0].init.body));
  assertEquals(body.messages[0], {
    text: "رمز التحقق: 123456",
    numbers: [
      "966501234567"
    ],
    sender: "ApprovedSender"
  });
});
Deno.test("4Jawaly refuses missing credentials and provider errors", async ()=>{
  let called = 0;
  const missing = await sendFourJawalySms("", "secret", {
    to: "966501234567",
    sender: null,
    text: "x"
  }, ()=>{
    called++;
    return Promise.resolve(new Response("{}"));
  });
  assertEquals(missing, {
    ok: false,
    error: "4jawaly_credentials_missing"
  });
  assertEquals(called, 0);
  const rejected = await sendFourJawalySms("key", "secret", {
    to: "966501234567",
    sender: null,
    text: "x"
  }, ()=>Promise.resolve(new Response(JSON.stringify({
      success: false,
      message: "not authorized"
    }), {
      status: 200
    })));
  assertEquals(rejected.ok, false);
  assertEquals(rejected.error, "4jawaly refused: provider_error");
  assertEquals(rejected.error?.includes("secret"), false);
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9zZW5kLXNtcy9oYW5kbGVyLnRlc3QudHMiXSwic291cmNlc0NvbnRlbnQiOlsiLy8gc3VwYWJhc2UvZnVuY3Rpb25zL3NlbmQtc21zL2hhbmRsZXIudGVzdC50c1xuLy9cbi8vIFRoZSBydWxlcyBvZiB0aGUgU01TIGhvb2ssIHRlc3RlZCB3aXRob3V0IGEgcHJvdmlkZXIgYWNjb3VudCBhbmQgd2l0aG91dFxuLy8gc2VuZGluZyBhbnl0aGluZzogdGhlIGVudmlyb25tZW50LCB0aGUgcmVhZGVyIGFuZCB0aGUgcHJvdmlkZXIgYXJlIGluamVjdGVkLFxuLy8gYW5kIHRoZSByZXF1ZXN0cyBhcmUgc2lnbmVkIHRoZSB3YXkgR29UcnVlIHNpZ25zIHRoZW0uXG5pbXBvcnQgeyBhc3NlcnRFcXVhbHMgfSBmcm9tIFwiaHR0cHM6Ly9kZW5vLmxhbmQvc3RkQDAuMjI0LjAvYXNzZXJ0L21vZC50c1wiO1xuaW1wb3J0IHtcbiAgZGVsaXZlclNtcyxcbiAgaGFuZGxlU21zUmVxdWVzdCxcbiAgcGFyc2VTbXNSZXF1ZXN0LFxuICB0eXBlIFNtc0RlcHMsXG4gIHR5cGUgU21zUmVxdWVzdCxcbiAgc21zVGV4dE9mLFxuICB2ZXJpZnlIb29rUGF5bG9hZCxcbiAgd2ViaG9va0tleU9mLFxufSBmcm9tIFwiLi9oYW5kbGVyLnRzXCI7XG5pbXBvcnQge1xuICBkZXN0aW5hdGlvbk9mLFxuICBpbmZvYmlwSG9zdE9mLFxuICBzZW5kU21zLFxuICB0eXBlIFNtc01lc3NhZ2UsXG59IGZyb20gXCIuLi9fc2hhcmVkL2luZm9iaXAudHNcIjtcbmltcG9ydCB7IHNlbmRTbXMgYXMgc2VuZEZvdXJKYXdhbHlTbXMgfSBmcm9tIFwiLi4vX3NoYXJlZC9mb3VyamF3YWx5LnRzXCI7XG5cbi8vLyBBIDMyLWJ5dGUgc2VjcmV0IGluIHRoZSBiYXNlNjQgZm9ybSB0aGUgZGFzaGJvYXJkIGdlbmVyYXRlcy5cbmNvbnN0IFNFQ1JFVCA9IFwiSmNsTjhKUENUL0E0YzIxSVN6MThhTm8vUEpUdmpEMzYvNkY2aEduTVRLcz1cIjtcbmNvbnN0IEhPT0tfVVJMID0gXCJodHRwczovL3Byb2plY3Quc3VwYWJhc2UuY28vZnVuY3Rpb25zL3YxL3NlbmQtc21zXCI7XG5jb25zdCBQSE9ORSA9IFwiKzk2NjUwMTIzNDU2N1wiO1xuY29uc3QgT1RQID0gXCIxMjM0NTZcIjtcblxuZnVuY3Rpb24gaG9va0JvZHkob3ZlcnJpZGVzOiBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPiA9IHt9KTogc3RyaW5nIHtcbiAgcmV0dXJuIEpTT04uc3RyaW5naWZ5KHtcbiAgICB1c2VyOiB7IGlkOiBcInUxXCIsIHBob25lOiBQSE9ORSwgLi4ub3ZlcnJpZGVzIH0sXG4gICAgc21zOiB7IG90cDogT1RQIH0sXG4gIH0pO1xufVxuXG4vLy8gVGhlIGhlYWRlcnMgb2YgYSBzaWduZWQgaG9vayBjYWxsLCBidWlsdCB0aGUgd2F5IHRoZSBzdGFuZGFyZCBkZWZpbmVzIGl0OlxuLy8vIHRoZSBITUFDIG9mIGA8aWQ+Ljx0aW1lc3RhbXA+LjxyYXcgYm9keT5gIHdpdGggdGhlIHNoYXJlZCBzZWNyZXQuXG5hc3luYyBmdW5jdGlvbiBzaWduZWRIZWFkZXJzKFxuICBwYXlsb2FkOiBzdHJpbmcsXG4gIHNlY3JldDogc3RyaW5nID0gU0VDUkVULFxuICBvcHRpb25zOiB7IGlkPzogc3RyaW5nOyB0aW1lc3RhbXA/OiBudW1iZXIgfSA9IHt9LFxuKTogUHJvbWlzZTxSZWNvcmQ8c3RyaW5nLCBzdHJpbmc+PiB7XG4gIGNvbnN0IGtleSA9IGF3YWl0IGNyeXB0by5zdWJ0bGUuaW1wb3J0S2V5KFxuICAgIFwicmF3XCIsXG4gICAgVWludDhBcnJheS5mcm9tKGF0b2Ioc2VjcmV0KSwgKGMpID0+IGMuY2hhckNvZGVBdCgwKSksXG4gICAgeyBuYW1lOiBcIkhNQUNcIiwgaGFzaDogXCJTSEEtMjU2XCIgfSxcbiAgICBmYWxzZSxcbiAgICBbXCJzaWduXCJdLFxuICApO1xuICBjb25zdCBpZCA9IG9wdGlvbnMuaWQgPz8gY3J5cHRvLnJhbmRvbVVVSUQoKTtcbiAgY29uc3QgdGltZXN0YW1wID0gU3RyaW5nKG9wdGlvbnMudGltZXN0YW1wID8/IE1hdGguZmxvb3IoRGF0ZS5ub3coKSAvIDEwMDApKTtcbiAgY29uc3Qgc2lnbmF0dXJlID0gYXdhaXQgY3J5cHRvLnN1YnRsZS5zaWduKFxuICAgIFwiSE1BQ1wiLFxuICAgIGtleSxcbiAgICBuZXcgVGV4dEVuY29kZXIoKS5lbmNvZGUoYCR7aWR9LiR7dGltZXN0YW1wfS4ke3BheWxvYWR9YCksXG4gICk7XG4gIGNvbnN0IGVuY29kZWQgPSBidG9hKFxuICAgIFN0cmluZy5mcm9tQ2hhckNvZGUoLi4ubmV3IFVpbnQ4QXJyYXkoc2lnbmF0dXJlKSksXG4gICk7XG4gIHJldHVybiB7XG4gICAgXCJjb250ZW50LXR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIsXG4gICAgXCJ3ZWJob29rLWlkXCI6IGlkLFxuICAgIFwid2ViaG9vay10aW1lc3RhbXBcIjogdGltZXN0YW1wLFxuICAgIFwid2ViaG9vay1zaWduYXR1cmVcIjogYHYxLCR7ZW5jb2RlZH0sdD0ke3RpbWVzdGFtcH1gLFxuICB9O1xufVxuXG50eXBlIEZha2VEZXBzID0gU21zRGVwcyAmIHsgc2VudDogU21zTWVzc2FnZVtdOyBrZXlzOiBzdHJpbmdbXSB9O1xuXG5mdW5jdGlvbiBtYWtlRGVwcyhcbiAgb3B0aW9uczoge1xuICAgIGVudj86IFJlY29yZDxzdHJpbmcsIHN0cmluZyB8IHVuZGVmaW5lZD47XG4gICAgcmVzdWx0PzogeyBvazogYm9vbGVhbjsgbWVzc2FnZUlkPzogc3RyaW5nOyBlcnJvcj86IHN0cmluZyB9O1xuICB9ID0ge30sXG4pOiBGYWtlRGVwcyB7XG4gIGNvbnN0IGVudlZhbHVlczogUmVjb3JkPHN0cmluZywgc3RyaW5nIHwgdW5kZWZpbmVkPiA9IHtcbiAgICBTRU5EX1NNU19IT09LX1NFQ1JFVDogYHYxLHdoc2VjXyR7U0VDUkVUfWAsXG4gICAgSU5GT0JJUF9BUElfS0VZOiBcImluZm9iaXAta2V5XCIsXG4gICAgSU5GT0JJUF9CQVNFX1VSTDogXCJhY21lLmluZm9iaXAuY29tXCIsXG4gICAgSU5GT0JJUF9TRU5ERVI6IFwiR2hhaW1Tb2hvYlwiLFxuICAgIC4uLm9wdGlvbnMuZW52LFxuICB9O1xuICBjb25zdCBzZW50OiBTbXNNZXNzYWdlW10gPSBbXTtcbiAgY29uc3Qga2V5czogc3RyaW5nW10gPSBbXTtcbiAgcmV0dXJuIHtcbiAgICBzZW50LFxuICAgIGtleXMsXG4gICAgZW52OiAobmFtZSkgPT4gZW52VmFsdWVzW25hbWVdLFxuICAgIGZldGNoOiBnbG9iYWxUaGlzLmZldGNoLFxuICAgIHJlYWRCb2R5OiAocmVxKSA9PiByZXEudGV4dCgpLFxuICAgIGFzeW5jIHNlbmQoYXBpS2V5LCBiYXNlVXJsLCBtZXNzYWdlKSB7XG4gICAgICBrZXlzLnB1c2goYCR7YXBpS2V5fUAke2Jhc2VVcmx9YCk7XG4gICAgICBzZW50LnB1c2gobWVzc2FnZSk7XG4gICAgICByZXR1cm4gb3B0aW9ucy5yZXN1bHQgPz8geyBvazogdHJ1ZSwgbWVzc2FnZUlkOiBcIjc3N1wiIH07XG4gICAgfSxcbiAgICBhc3luYyBzZW5kRm91ckphd2FseShhcGlLZXksIGFwaVNlY3JldCwgbWVzc2FnZSkge1xuICAgICAga2V5cy5wdXNoKGAke2FwaUtleX1AJHthcGlTZWNyZXR9YCk7XG4gICAgICBzZW50LnB1c2gobWVzc2FnZSk7XG4gICAgICByZXR1cm4gb3B0aW9ucy5yZXN1bHQgPz8geyBvazogdHJ1ZSwgbWVzc2FnZUlkOiBcIjc3N1wiIH07XG4gICAgfSxcbiAgfTtcbn1cblxuLy8gLS0tIHRoZSBzaWduYXR1cmUgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS1cblxuRGVuby50ZXN0KFwiYSByZXF1ZXN0IHNpZ25lZCBieSB0aGlzIHByb2plY3QgaXMgYWNjZXB0ZWQgYW5kIGRlbGl2ZXJzXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgYm9keSA9IGhvb2tCb2R5KCk7XG4gIGNvbnN0IGRlcHMgPSBtYWtlRGVwcygpO1xuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVNtc1JlcXVlc3QoXG4gICAgbmV3IFJlcXVlc3QoSE9PS19VUkwsIHtcbiAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICBib2R5LFxuICAgICAgaGVhZGVyczogYXdhaXQgc2lnbmVkSGVhZGVycyhib2R5KSxcbiAgICB9KSxcbiAgICBkZXBzLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCAyMDApO1xuICBhc3NlcnRFcXVhbHMoZGVwcy5zZW50Lmxlbmd0aCwgMSk7XG4gIGFzc2VydEVxdWFscyhkZXBzLnNlbnRbMF0udG8sIFwiOTY2NTAxMjM0NTY3XCIpO1xuICBhc3NlcnRFcXVhbHMoZGVwcy5zZW50WzBdLnRleHQuaW5jbHVkZXMoT1RQKSwgdHJ1ZSk7XG59KTtcblxuRGVuby50ZXN0KFwiYSByZXF1ZXN0IHNpZ25lZCB3aXRoIGFub3RoZXIgc2VjcmV0IGlzIHJlZnVzZWQgYmVmb3JlIHRoZSBwcm92aWRlclwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGJvZHkgPSBob29rQm9keSgpO1xuICBjb25zdCBvdGhlciA9IFwiMElNMno4QnBZUW5Fak83eUwzb0U0Y0c5WnBGMXNXMnZYNmhOOGtSMHRZcz1cIjtcbiAgY29uc3QgZGVwcyA9IG1ha2VEZXBzKCk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlU21zUmVxdWVzdChcbiAgICBuZXcgUmVxdWVzdChIT09LX1VSTCwge1xuICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgIGJvZHksXG4gICAgICBoZWFkZXJzOiBhd2FpdCBzaWduZWRIZWFkZXJzKGJvZHksIG90aGVyKSxcbiAgICB9KSxcbiAgICBkZXBzLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCA0MDEpO1xuICBhc3NlcnRFcXVhbHMoZGVwcy5zZW50Lmxlbmd0aCwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwiYSBib2R5IGNoYW5nZWQgYWZ0ZXIgc2lnbmluZyBpcyByZWZ1c2VkXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgYm9keSA9IGhvb2tCb2R5KCk7XG4gIGNvbnN0IGhlYWRlcnMgPSBhd2FpdCBzaWduZWRIZWFkZXJzKGJvZHkpO1xuICBjb25zdCB0YW1wZXJlZCA9IGhvb2tCb2R5KHsgcGhvbmU6IFwiKzk2NjUwOTk5OTk5OVwiIH0pO1xuICBjb25zdCBkZXBzID0gbWFrZURlcHMoKTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVTbXNSZXF1ZXN0KFxuICAgIG5ldyBSZXF1ZXN0KEhPT0tfVVJMLCB7IG1ldGhvZDogXCJQT1NUXCIsIGJvZHk6IHRhbXBlcmVkLCBoZWFkZXJzIH0pLFxuICAgIGRlcHMsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDQwMSk7XG4gIGFzc2VydEVxdWFscyhkZXBzLnNlbnQubGVuZ3RoLCAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIGNhcHR1cmVkIHJlcXVlc3QgaXMgcmVmdXNlZCBvbmNlIGl0IGlzIG9sZFwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGJvZHkgPSBob29rQm9keSgpO1xuICBjb25zdCBoZWFkZXJzID0gYXdhaXQgc2lnbmVkSGVhZGVycyhib2R5LCBTRUNSRVQsIHtcbiAgICB0aW1lc3RhbXA6IE1hdGguZmxvb3IoRGF0ZS5ub3coKSAvIDEwMDApIC0gMzYwMCxcbiAgfSk7XG4gIGNvbnN0IGRlcHMgPSBtYWtlRGVwcygpO1xuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVNtc1JlcXVlc3QoXG4gICAgbmV3IFJlcXVlc3QoSE9PS19VUkwsIHsgbWV0aG9kOiBcIlBPU1RcIiwgYm9keSwgaGVhZGVycyB9KSxcbiAgICBkZXBzLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCA0MDEpO1xuICBhc3NlcnRFcXVhbHMoZGVwcy5zZW50Lmxlbmd0aCwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwiYW4gdW5zaWduZWQgcmVxdWVzdCBpcyByZWZ1c2VkXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgZGVwcyA9IG1ha2VEZXBzKCk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlU21zUmVxdWVzdChcbiAgICBuZXcgUmVxdWVzdChIT09LX1VSTCwge1xuICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgIGJvZHk6IGhvb2tCb2R5KCksXG4gICAgICBoZWFkZXJzOiB7IFwiY29udGVudC10eXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiIH0sXG4gICAgfSksXG4gICAgZGVwcyxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNDAxKTtcbiAgYXNzZXJ0RXF1YWxzKGRlcHMuc2VudC5sZW5ndGgsIDApO1xufSk7XG5cbkRlbm8udGVzdChcImEgbWlzc2luZyBob29rIHNlY3JldCByZWZ1c2VzIGV2ZXJ5IHJlcXVlc3RcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBib2R5ID0gaG9va0JvZHkoKTtcbiAgY29uc3QgZGVwcyA9IG1ha2VEZXBzKHsgZW52OiB7IFNFTkRfU01TX0hPT0tfU0VDUkVUOiB1bmRlZmluZWQgfSB9KTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVTbXNSZXF1ZXN0KFxuICAgIG5ldyBSZXF1ZXN0KEhPT0tfVVJMLCB7XG4gICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgYm9keSxcbiAgICAgIGhlYWRlcnM6IGF3YWl0IHNpZ25lZEhlYWRlcnMoYm9keSksXG4gICAgfSksXG4gICAgZGVwcyxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNDAxKTtcbiAgYXNzZXJ0RXF1YWxzKGRlcHMuc2VudC5sZW5ndGgsIDApO1xufSk7XG5cbkRlbm8udGVzdChcIm9ubHkgYSBQT1NUIGlzIGEgaG9vayBjYWxsXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVTbXNSZXF1ZXN0KG5ldyBSZXF1ZXN0KEhPT0tfVVJMKSwgbWFrZURlcHMoKSk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDQwNSk7XG59KTtcblxuRGVuby50ZXN0KFwidGhlIHNlY3JldCBpcyByZWFkIGZyb20gZXZlcnkgZm9ybSB0aGUgZGFzaGJvYXJkIHNob3dzIGl0IGluXCIsICgpID0+IHtcbiAgYXNzZXJ0RXF1YWxzKHdlYmhvb2tLZXlPZihTRUNSRVQpLCBTRUNSRVQpO1xuICBhc3NlcnRFcXVhbHMod2ViaG9va0tleU9mKGB3aHNlY18ke1NFQ1JFVH1gKSwgU0VDUkVUKTtcbiAgYXNzZXJ0RXF1YWxzKHdlYmhvb2tLZXlPZihgdjEsd2hzZWNfJHtTRUNSRVR9YCksIFNFQ1JFVCk7XG4gIGFzc2VydEVxdWFscyh3ZWJob29rS2V5T2YoYCAgdjEsd2hzZWNfJHtTRUNSRVR9ICBgKSwgU0VDUkVUKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHNlY3JldCB0aGF0IGlzIG5vdCBhIGtleSBpcyByZWZ1c2VkIHJhdGhlciB0aGFuIGhhbGYtdHJ1c3RlZFwiLCAoKSA9PiB7XG4gIGFzc2VydEVxdWFscyh3ZWJob29rS2V5T2YodW5kZWZpbmVkKSwgbnVsbCk7XG4gIGFzc2VydEVxdWFscyh3ZWJob29rS2V5T2YoXCJcIiksIG51bGwpO1xuICBhc3NlcnRFcXVhbHMod2ViaG9va0tleU9mKFwid2hzZWNfXCIpLCBudWxsKTtcbiAgYXNzZXJ0RXF1YWxzKHdlYmhvb2tLZXlPZihcIm5vdCBiYXNlNjQgYXQgYWxsICEhXCIpLCBudWxsKTtcbiAgLy8gQ29weS1wYXN0ZSB0aGF0IGxvc3QgY2hhcmFjdGVycyBkZWNvZGVzIHRvIGEgc2hvcnQga2V5LlxuICBhc3NlcnRFcXVhbHMod2ViaG9va0tleU9mKGJ0b2EoXCJ0b28gc2hvcnRcIikpLCBudWxsKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ2ZXJpZmljYXRpb24gbmFtZXMgYSByZXBsYXkgYXBhcnQgZnJvbSBhIHdyb25nIGtleVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGJvZHkgPSBob29rQm9keSgpO1xuICBjb25zdCBzdGFsZSA9IGF3YWl0IHNpZ25lZEhlYWRlcnMoYm9keSwgU0VDUkVULCB7XG4gICAgdGltZXN0YW1wOiBNYXRoLmZsb29yKERhdGUubm93KCkgLyAxMDAwKSAtIDM2MDAsXG4gIH0pO1xuICBjb25zdCBleHBpcmVkID0gYXdhaXQgdmVyaWZ5SG9va1BheWxvYWQoYm9keSwgc3RhbGUsIFNFQ1JFVCk7XG4gIGFzc2VydEVxdWFscyhcImVycm9yXCIgaW4gZXhwaXJlZCwgdHJ1ZSk7XG5cbiAgY29uc3Qgb3RoZXIgPSBcIjBJTTJ6OEJwWVFuRWpPN3lMM29FNGNHOVpwRjFzVzJ2WDZoTjhrUjB0WXM9XCI7XG4gIGNvbnN0IHdyb25nS2V5ID0gYXdhaXQgc2lnbmVkSGVhZGVycyhib2R5LCBvdGhlcik7XG4gIGFzc2VydEVxdWFscyhcbiAgICAoYXdhaXQgdmVyaWZ5SG9va1BheWxvYWQoYm9keSwgd3JvbmdLZXksIFNFQ1JFVCkgYXMgeyBlcnJvcjogc3RyaW5nIH0pXG4gICAgICAuZXJyb3IsXG4gICAgXCJzaWduYXR1cmVfbWlzbWF0Y2hcIixcbiAgKTtcbn0pO1xuXG4vLyAtLS0gdGhlIHBheWxvYWQgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLVxuXG5EZW5vLnRlc3QoXCJ0aGUgY29kZSBhbmQgdGhlIG51bWJlciBhcmUgdGFrZW4gZnJvbSB0aGUgaG9vayBib2R5XCIsICgpID0+IHtcbiAgYXNzZXJ0RXF1YWxzKHBhcnNlU21zUmVxdWVzdCh7IHVzZXI6IHsgcGhvbmU6IFBIT05FIH0sIHNtczogeyBvdHA6IE9UUCB9IH0pLCB7XG4gICAgdG86IFwiOTY2NTAxMjM0NTY3XCIsXG4gICAgb3RwOiBPVFAsXG4gIH0pO1xufSk7XG5cbkRlbm8udGVzdChcImFuIGVtcHR5IG9yIGZvcmVpZ24gZGVzdGluYXRpb24gaXMgcmVmdXNlZFwiLCAoKSA9PiB7XG4gIGFzc2VydEVxdWFscyhwYXJzZVNtc1JlcXVlc3QoeyB1c2VyOiB7fSwgc21zOiB7IG90cDogT1RQIH0gfSk/LnRvLCBudWxsKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHBhcnNlU21zUmVxdWVzdCh7IHVzZXI6IHsgcGhvbmU6IFwiY2FsbCBtZVwiIH0sIHNtczogeyBvdHA6IE9UUCB9IH0pPy50byxcbiAgICBudWxsLFxuICApO1xufSk7XG5cbkRlbm8udGVzdChcImEgY29kZSB0aGF0IGlzIG5vdCBkaWdpdHMgaXMgcmVmdXNlZCBvdXRyaWdodFwiLCAoKSA9PiB7XG4gIC8vIFRoZSB0ZXh0IGdvZXMgb3V0IHVuZGVyIGEgcmVnaXN0ZXJlZCBzZW5kZXIgSUQsIHNvIG5vdGhpbmcgdGhhdCBpcyBub3QgYVxuICAvLyBjb2RlIG1heSBiZSBjb21wb3NlZCBpbnRvIGl0LlxuICBhc3NlcnRFcXVhbHMoXG4gICAgcGFyc2VTbXNSZXF1ZXN0KHsgdXNlcjogeyBwaG9uZTogUEhPTkUgfSwgc21zOiB7IG90cDogXCJcIiB9IH0pLFxuICAgIG51bGwsXG4gICk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBwYXJzZVNtc1JlcXVlc3Qoe1xuICAgICAgdXNlcjogeyBwaG9uZTogUEhPTkUgfSxcbiAgICAgIHNtczogeyBvdHA6IFwiaHR0cHM6Ly9leGFtcGxlLmNvbVwiIH0sXG4gICAgfSksXG4gICAgbnVsbCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHBhcnNlU21zUmVxdWVzdCh7IHVzZXI6IHsgcGhvbmU6IFBIT05FIH0sIHNtczogeyBvdHA6IFwiMTJcIiB9IH0pLFxuICAgIG51bGwsXG4gICk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBwYXJzZVNtc1JlcXVlc3QoeyB1c2VyOiB7IHBob25lOiBQSE9ORSB9LCBzbXM6IHsgb3RwOiBcIjEyMzRcIiB9IH0pPy5vdHAsXG4gICAgXCIxMjM0XCIsXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwiYSBzaWduZWQgYm9keSB3aXRob3V0IHRoZSB0d28gZmllbGRzIGlzIGEgNDAwLCBub3QgYSBzZW5kXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgYm9keSA9IEpTT04uc3RyaW5naWZ5KHsgdXNlcjoge30sIHNtczoge30gfSk7XG4gIGNvbnN0IGRlcHMgPSBtYWtlRGVwcygpO1xuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVNtc1JlcXVlc3QoXG4gICAgbmV3IFJlcXVlc3QoSE9PS19VUkwsIHtcbiAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICBib2R5LFxuICAgICAgaGVhZGVyczogYXdhaXQgc2lnbmVkSGVhZGVycyhib2R5KSxcbiAgICB9KSxcbiAgICBkZXBzLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCA0MDApO1xuICBhc3NlcnRFcXVhbHMoZGVwcy5zZW50Lmxlbmd0aCwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwidGhlIG1lc3NhZ2UgaXMgQXJhYmljLCBjYXJyaWVzIHRoZSBjb2RlLCBhbmQgZml0cyBvbmUgc2VnbWVudFwiLCAoKSA9PiB7XG4gIGNvbnN0IHRleHQgPSBzbXNUZXh0T2YoT1RQKTtcbiAgYXNzZXJ0RXF1YWxzKHRleHQuaW5jbHVkZXMoT1RQKSwgdHJ1ZSk7XG4gIGFzc2VydEVxdWFscyh0ZXh0LmluY2x1ZGVzKFwiKzk2NlwiKSwgZmFsc2UpO1xuICAvLyBVQ1MtMiBwYXJ0cyBhdCA3MCBjaGFyYWN0ZXJzOiBhIGxvbmdlciB0ZXh0IGlzIGJpbGxlZCB0d2ljZS5cbiAgYXNzZXJ0RXF1YWxzKHRleHQubGVuZ3RoIDw9IDcwLCB0cnVlKTtcbiAgYXNzZXJ0RXF1YWxzKC9b2IAt279dLy50ZXN0KHRleHQpLCB0cnVlKTtcbn0pO1xuXG4vLyAtLS0gdGhlIGRlbGl2ZXJ5IC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLVxuXG5jb25zdCByZXF1ZXN0OiBTbXNSZXF1ZXN0ID0geyB0bzogXCI5NjY1MDEyMzQ1NjdcIiwgb3RwOiBPVFAgfTtcblxuRGVuby50ZXN0KFwiYSBudW1iZXIgdGhlIGhvb2sgY2Fubm90IHJvdXRlIGlzIHJlZnVzZWQgYmVmb3JlIHRoZSBwcm92aWRlclwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGRlcHMgPSBtYWtlRGVwcygpO1xuICBjb25zdCBvdXRjb21lID0gYXdhaXQgZGVsaXZlclNtcyh7IHRvOiBudWxsLCBvdHA6IE9UUCB9LCBkZXBzKTtcbiAgYXNzZXJ0RXF1YWxzKG91dGNvbWUuc3RhdHVzLCA0MDApO1xuICBhc3NlcnRFcXVhbHMob3V0Y29tZS5ib2R5LmVycm9yLCBcImludmFsaWRfcGhvbmVfbnVtYmVyXCIpO1xuICBhc3NlcnRFcXVhbHMoZGVwcy5zZW50Lmxlbmd0aCwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwiYSBwcm92aWRlciB3aXRob3V0IGl0cyBrZXkgaXMgYSA1MDMsIGFuZCBub3RoaW5nIGlzIHNlbnRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBkZXBzID0gbWFrZURlcHMoeyBlbnY6IHsgSU5GT0JJUF9BUElfS0VZOiBcIlwiIH0gfSk7XG4gIGNvbnN0IG91dGNvbWUgPSBhd2FpdCBkZWxpdmVyU21zKHJlcXVlc3QsIGRlcHMpO1xuICBhc3NlcnRFcXVhbHMob3V0Y29tZS5zdGF0dXMsIDUwMyk7XG4gIGFzc2VydEVxdWFscyhvdXRjb21lLmJvZHkuZXJyb3IsIFwic21zX25vdF9jb25maWd1cmVkXCIpO1xuICBhc3NlcnRFcXVhbHMoZGVwcy5zZW50Lmxlbmd0aCwgMCk7XG5cbiAgY29uc3Qgbm9Ib3N0ID0gbWFrZURlcHMoeyBlbnY6IHsgSU5GT0JJUF9CQVNFX1VSTDogXCJcIiB9IH0pO1xuICBhc3NlcnRFcXVhbHMoKGF3YWl0IGRlbGl2ZXJTbXMocmVxdWVzdCwgbm9Ib3N0KSkuc3RhdHVzLCA1MDMpO1xufSk7XG5cbkRlbm8udGVzdChcInRoZSBzZW5kZXIgSUQgaXMgcGFzc2VkIHdoZW4gdGhlIGFjY291bnQgaGFzIG9uZVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGRlcHMgPSBtYWtlRGVwcygpO1xuICBhd2FpdCBkZWxpdmVyU21zKHJlcXVlc3QsIGRlcHMpO1xuICBhc3NlcnRFcXVhbHMoZGVwcy5zZW50WzBdLnNlbmRlciwgXCJHaGFpbVNvaG9iXCIpO1xuXG4gIGNvbnN0IGJhcmUgPSBtYWtlRGVwcyh7IGVudjogeyBJTkZPQklQX1NFTkRFUjogdW5kZWZpbmVkIH0gfSk7XG4gIGF3YWl0IGRlbGl2ZXJTbXMocmVxdWVzdCwgYmFyZSk7XG4gIGFzc2VydEVxdWFscyhiYXJlLnNlbnRbMF0uc2VuZGVyLCBudWxsKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCI0SmF3YWx5IGlzIHNlbGVjdGVkIG9ubHkgd2hlbiBleHBsaWNpdGx5IGNvbmZpZ3VyZWRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBkZXBzID0gbWFrZURlcHMoe1xuICAgIGVudjoge1xuICAgICAgU01TX1BST1ZJREVSOiBcIjRqYXdhbHlcIixcbiAgICAgIEZPVVJKQVdBTFlfQVBJX0tFWTogXCJqYXdhbHkta2V5XCIsXG4gICAgICBGT1VSSkFXQUxZX0FQSV9TRUNSRVQ6IFwiamF3YWx5LXNlY3JldFwiLFxuICAgICAgRk9VUkpBV0FMWV9TRU5ERVI6IFwiQXBwcm92ZWRTZW5kZXJcIixcbiAgICB9LFxuICB9KTtcbiAgY29uc3Qgb3V0Y29tZSA9IGF3YWl0IGRlbGl2ZXJTbXMocmVxdWVzdCwgZGVwcyk7XG4gIGFzc2VydEVxdWFscyhvdXRjb21lLnN0YXR1cywgMjAwKTtcbiAgYXNzZXJ0RXF1YWxzKGRlcHMua2V5cywgW1wiamF3YWx5LWtleUBqYXdhbHktc2VjcmV0XCJdKTtcbiAgYXNzZXJ0RXF1YWxzKGRlcHMuc2VudFswXS5zZW5kZXIsIFwiQXBwcm92ZWRTZW5kZXJcIik7XG4gIGFzc2VydEVxdWFscyhkZXBzLnNlbnRbMF0udG8sIFwiOTY2NTAxMjM0NTY3XCIpO1xufSk7XG5cbkRlbm8udGVzdChcInVua25vd24gU01TIHByb3ZpZGVyIGZhaWxzIGNsb3NlZCBpbnN0ZWFkIG9mIGNob29zaW5nIGEgZ2F0ZXdheVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGRlcHMgPSBtYWtlRGVwcyh7IGVudjogeyBTTVNfUFJPVklERVI6IFwidW5rbm93blwiIH0gfSk7XG4gIGNvbnN0IG91dGNvbWUgPSBhd2FpdCBkZWxpdmVyU21zKHJlcXVlc3QsIGRlcHMpO1xuICBhc3NlcnRFcXVhbHMob3V0Y29tZS5zdGF0dXMsIDUwMyk7XG4gIGFzc2VydEVxdWFscyhvdXRjb21lLmJvZHkuZXJyb3IsIFwic21zX3Byb3ZpZGVyX25vdF9zdXBwb3J0ZWRcIik7XG4gIGFzc2VydEVxdWFscyhkZXBzLnNlbnQubGVuZ3RoLCAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHByb3ZpZGVyIHJlZnVzYWwgaXMgYW5zd2VyZWQgYXMgYSBmYWlsdXJlXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgZGVwcyA9IG1ha2VEZXBzKHtcbiAgICByZXN1bHQ6IHsgb2s6IGZhbHNlLCBlcnJvcjogXCJpbmZvYmlwIDQwMDogaW52YWxpZCBkZXN0aW5hdGlvbiBhZGRyZXNzXCIgfSxcbiAgfSk7XG4gIGNvbnN0IG91dGNvbWUgPSBhd2FpdCBkZWxpdmVyU21zKHJlcXVlc3QsIGRlcHMpO1xuICBhc3NlcnRFcXVhbHMob3V0Y29tZS5zdGF0dXMsIDUwMik7XG4gIGFzc2VydEVxdWFscyhvdXRjb21lLmJvZHkuZXJyb3IsIFwic21zX3Byb3ZpZGVyX3JlamVjdGVkXCIpO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgb3V0Y29tZS5ib2R5LmRldGFpbCxcbiAgICBcImluZm9iaXAgNDAwOiBpbnZhbGlkIGRlc3RpbmF0aW9uIGFkZHJlc3NcIixcbiAgKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ0aGUgYW5zd2VyIG5ldmVyIHJlcGVhdHMgdGhlIGNyZWRlbnRpYWxcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBib2R5ID0gaG9va0JvZHkoKTtcbiAgY29uc3QgZGVwcyA9IG1ha2VEZXBzKHtcbiAgICByZXN1bHQ6IHsgb2s6IGZhbHNlLCBlcnJvcjogXCJpbmZvYmlwIDQwMTogdW5hdXRob3JpemVkXCIgfSxcbiAgfSk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlU21zUmVxdWVzdChcbiAgICBuZXcgUmVxdWVzdChIT09LX1VSTCwge1xuICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgIGJvZHksXG4gICAgICBoZWFkZXJzOiBhd2FpdCBzaWduZWRIZWFkZXJzKGJvZHkpLFxuICAgIH0pLFxuICAgIGRlcHMsXG4gICk7XG4gIGNvbnN0IHRleHQgPSBhd2FpdCByZXNwb25zZS50ZXh0KCk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDUwMik7XG4gIGFzc2VydEVxdWFscyh0ZXh0LmluY2x1ZGVzKFwiaW5mb2JpcC1rZXlcIiksIGZhbHNlKTtcbn0pO1xuXG4vLyAtLS0gdGhlIEluZm9iaXAgY2xpZW50IC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLVxuXG5EZW5vLnRlc3QoXCJ0aGUgcHJvdmlkZXIgY2FsbCBpcyBvbmUgSlNPTiBQT1NUIHdpdGggdGhlIGtleSBvbmx5IGluIHRoZSBBcHAgaGVhZGVyXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgY2FsbHM6IHsgdXJsOiBzdHJpbmc7IGluaXQ6IFJlcXVlc3RJbml0IH1bXSA9IFtdO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBzZW5kU21zKFxuICAgIFwiaW5mb2JpcC1rZXlcIixcbiAgICBcImFjbWUuaW5mb2JpcC5jb21cIixcbiAgICB7IHRvOiBcIjk2NjUwMTIzNDU2N1wiLCBzZW5kZXI6IFwiR2hhaW1Tb2hvYlwiLCB0ZXh0OiBcItmD2YjYryDYp9mE2KrYrdmC2YI6IDEyMzQ1NlwiIH0sXG4gICAgKGlucHV0LCBpbml0KSA9PiB7XG4gICAgICBjYWxscy5wdXNoKHsgdXJsOiBTdHJpbmcoaW5wdXQpLCBpbml0OiBpbml0ID8/IHt9IH0pO1xuICAgICAgcmV0dXJuIFByb21pc2UucmVzb2x2ZShcbiAgICAgICAgbmV3IFJlc3BvbnNlKFxuICAgICAgICAgIEpTT04uc3RyaW5naWZ5KHtcbiAgICAgICAgICAgIHNtc0NvdW50OiAxLFxuICAgICAgICAgICAgbWVzc2FnZXM6IFt7IHN0YXR1czogeyBuYW1lOiBcIk1FU1NBR0VfU0VOVFwiIH0sIG1lc3NhZ2VJZDogNzc3IH1dLFxuICAgICAgICAgIH0pLFxuICAgICAgICAgIHsgc3RhdHVzOiAyMDAgfSxcbiAgICAgICAgKSxcbiAgICAgICk7XG4gICAgfSxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5vaywgdHJ1ZSk7XG4gIGFzc2VydEVxdWFscyhjYWxsc1swXS51cmwsIFwiaHR0cHM6Ly9hY21lLmluZm9iaXAuY29tL3Ntcy8zL21lc3NhZ2VzXCIpO1xuICBjb25zdCBoZWFkZXJzID0gY2FsbHNbMF0uaW5pdC5oZWFkZXJzIGFzIFJlY29yZDxzdHJpbmcsIHN0cmluZz47XG4gIGFzc2VydEVxdWFscyhoZWFkZXJzLkF1dGhvcml6YXRpb24sIFwiQXBwIGluZm9iaXAta2V5XCIpO1xuICBjb25zdCBib2R5ID0gSlNPTi5wYXJzZShTdHJpbmcoY2FsbHNbMF0uaW5pdC5ib2R5KSk7XG4gIGFzc2VydEVxdWFscyhib2R5Lm1lc3NhZ2VzWzBdLmRlc3RpbmF0aW9ucywgW3sgdG86IFwiOTY2NTAxMjM0NTY3XCIgfV0pO1xuICBhc3NlcnRFcXVhbHMoYm9keS5tZXNzYWdlc1swXS5zZW5kZXIsIFwiR2hhaW1Tb2hvYlwiKTtcbiAgYXNzZXJ0RXF1YWxzKGJvZHkubWVzc2FnZXNbMF0uY29udGVudC50ZXh0LCBcItmD2YjYryDYp9mE2KrYrdmC2YI6IDEyMzQ1NlwiKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHNlbmRlciB0aGUgYWNjb3VudCBkb2VzIG5vdCBvdmVycmlkZSBpcyBsZWZ0IG91dCBvZiB0aGUgYm9keVwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBzZW50OiBhbnkgPSBudWxsO1xuICBhd2FpdCBzZW5kU21zKFxuICAgIFwiaW5mb2JpcC1rZXlcIixcbiAgICBcImh0dHBzOi8vYWNtZS5pbmZvYmlwLmNvbVwiLFxuICAgIHsgdG86IFwiOTY2NTAxMjM0NTY3XCIsIHNlbmRlcjogbnVsbCwgdGV4dDogXCJ4XCIgfSxcbiAgICAoX2lucHV0LCBpbml0KSA9PiB7XG4gICAgICBzZW50ID0gSlNPTi5wYXJzZShTdHJpbmcoaW5pdD8uYm9keSkpO1xuICAgICAgcmV0dXJuIFByb21pc2UucmVzb2x2ZShuZXcgUmVzcG9uc2UoXCJ7fVwiLCB7IHN0YXR1czogMjAwIH0pKTtcbiAgICB9LFxuICApO1xuICBhc3NlcnRFcXVhbHMoXCJzZW5kZXJcIiBpbiBzZW50Lm1lc3NhZ2VzWzBdLCBmYWxzZSk7XG59KTtcblxuRGVuby50ZXN0KFwidGhlIGtleSBpcyBvbmx5IGV2ZXIgc2VudCB0byBhbiBJbmZvYmlwIGhvc3RcIiwgKCkgPT4ge1xuICBhc3NlcnRFcXVhbHMoaW5mb2JpcEhvc3RPZihcImFjbWUuaW5mb2JpcC5jb21cIiksIFwiYWNtZS5pbmZvYmlwLmNvbVwiKTtcbiAgYXNzZXJ0RXF1YWxzKGluZm9iaXBIb3N0T2YoXCJodHRwczovL2FjbWUuaW5mb2JpcC5jb21cIiksIFwiYWNtZS5pbmZvYmlwLmNvbVwiKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGluZm9iaXBIb3N0T2YoXCJhY21lLmluZm9iaXAuY29tL3Ntcy8zL21lc3NhZ2VzXCIpLFxuICAgIFwiYWNtZS5pbmZvYmlwLmNvbVwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoaW5mb2JpcEhvc3RPZihcIkFDTUUuSW5mb2JpcC5DT01cIiksIFwiYWNtZS5pbmZvYmlwLmNvbVwiKTtcbiAgYXNzZXJ0RXF1YWxzKGluZm9iaXBIb3N0T2YoXCJldmlsLmV4YW1wbGUuY29tXCIpLCBudWxsKTtcbiAgYXNzZXJ0RXF1YWxzKGluZm9iaXBIb3N0T2YoXCJhY21lLmluZm9iaXAuY29tLmV2aWwuZXhhbXBsZVwiKSwgbnVsbCk7XG4gIGFzc2VydEVxdWFscyhpbmZvYmlwSG9zdE9mKFwiaW5mb2JpcC5jb21cIiksIG51bGwpO1xuICBhc3NlcnRFcXVhbHMoaW5mb2JpcEhvc3RPZih1bmRlZmluZWQpLCBudWxsKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIGhvc3QgdGhhdCBpcyBub3QgSW5mb2JpcCBzdG9wcyB0aGUgY2FsbCBiZWZvcmUgdGhlIGtleVwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBjYWxsZWQgPSAwO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBzZW5kU21zKFxuICAgIFwiaW5mb2JpcC1rZXlcIixcbiAgICBcImV2aWwuZXhhbXBsZS5jb21cIixcbiAgICB7IHRvOiBcIjk2NjUwMTIzNDU2N1wiLCBzZW5kZXI6IG51bGwsIHRleHQ6IFwieFwiIH0sXG4gICAgKCkgPT4ge1xuICAgICAgY2FsbGVkKys7XG4gICAgICByZXR1cm4gUHJvbWlzZS5yZXNvbHZlKG5ldyBSZXNwb25zZShcInt9XCIsIHsgc3RhdHVzOiAyMDAgfSkpO1xuICAgIH0sXG4gICk7XG4gIGFzc2VydEVxdWFscyhjYWxsZWQsIDApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LCB7IG9rOiBmYWxzZSwgZXJyb3I6IFwiaW5mb2JpcF9iYXNlX3VybF9pbnZhbGlkXCIgfSk7XG59KTtcblxuRGVuby50ZXN0KFwiYSAyMDAgd2hvc2UgZGVzdGluYXRpb24gd2FzIHJlamVjdGVkIGlzIG5vdCByZXBvcnRlZCBhcyBzZW50XCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgc2VuZFNtcyhcbiAgICBcImluZm9iaXAta2V5XCIsXG4gICAgXCJhY21lLmluZm9iaXAuY29tXCIsXG4gICAgeyB0bzogXCI5NjY1MDEyMzQ1NjdcIiwgc2VuZGVyOiBudWxsLCB0ZXh0OiBcInhcIiB9LFxuICAgICgpID0+XG4gICAgICBQcm9taXNlLnJlc29sdmUoXG4gICAgICAgIG5ldyBSZXNwb25zZShcbiAgICAgICAgICBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgICBzbXNDb3VudDogMSxcbiAgICAgICAgICAgIG1lc3NhZ2VTdGF0dXM6IFtcbiAgICAgICAgICAgICAge1xuICAgICAgICAgICAgICAgIHRvOiA5NjY1MDEyMzQ1NjcsXG4gICAgICAgICAgICAgICAgc3RhdHVzOiB7IGRlc2NyaXB0aW9uOiBcIkVSUk9SXCIsIG5hbWU6IFwiZXJyb3JcIiB9LFxuICAgICAgICAgICAgICB9LFxuICAgICAgICAgICAgXSxcbiAgICAgICAgICB9KSxcbiAgICAgICAgICB7IHN0YXR1czogMjAwIH0sXG4gICAgICAgICksXG4gICAgICApLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0Lm9rLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuZXJyb3IsIFwiaW5mb2JpcCByZWZ1c2VkOiBFUlJPUlwiKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHF1ZXVlZCBkZXN0aW5hdGlvbiBpcyBhIHN1Y2Nlc3NcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBzZW5kU21zKFxuICAgIFwiaW5mb2JpcC1rZXlcIixcbiAgICBcImFjbWUuaW5mb2JpcC5jb21cIixcbiAgICB7IHRvOiBcIjk2NjUwMTIzNDU2N1wiLCBzZW5kZXI6IG51bGwsIHRleHQ6IFwieFwiIH0sXG4gICAgKCkgPT5cbiAgICAgIFByb21pc2UucmVzb2x2ZShcbiAgICAgICAgbmV3IFJlc3BvbnNlKFxuICAgICAgICAgIEpTT04uc3RyaW5naWZ5KHtcbiAgICAgICAgICAgIHNtc0NvdW50OiAxLFxuICAgICAgICAgICAgZ3JvdXBJZDogNzc3LFxuICAgICAgICAgICAgbWVzc2FnZVN0YXR1czogW3sgc3RhdHVzOiB7IGRlc2NyaXB0aW9uOiBcIk1FU1NBR0VfUVVFVUVEXCIgfSB9XSxcbiAgICAgICAgICB9KSxcbiAgICAgICAgICB7IHN0YXR1czogMjAwIH0sXG4gICAgICAgICksXG4gICAgICApLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0Lm9rLCB0cnVlKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5tZXNzYWdlSWQsIFwiNzc3XCIpO1xufSk7XG5cbkRlbm8udGVzdChcImEgcHJvdmlkZXIgZXJyb3Iga2VlcHMgYSBzaG9ydCBkZXNjcmlwdGlvbiBhbmQgbm8ga2V5XCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgYm9keSA9IEpTT04uc3RyaW5naWZ5KHtcbiAgICBlcnJvckNvZGU6IDEwMDEsXG4gICAgZXJyb3JNZXNzYWdlOiBcInRoZSBmcmVlIHRyaWFsIG9ubHkgc2VuZHMgdG8gdGhlIHZlcmlmaWVkIG51bWJlclwiLFxuICAgIHRyYWNlSWQ6IFwieFwiLnJlcGVhdCg0MDApLFxuICB9KTtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgc2VuZFNtcyhcbiAgICBcImluZm9iaXAta2V5XCIsXG4gICAgXCJhY21lLmluZm9iaXAuY29tXCIsXG4gICAgeyB0bzogXCI5NjY1MDEyMzQ1NjdcIiwgc2VuZGVyOiBudWxsLCB0ZXh0OiBcInhcIiB9LFxuICAgICgpID0+IFByb21pc2UucmVzb2x2ZShuZXcgUmVzcG9uc2UoYm9keSwgeyBzdGF0dXM6IDQwMCB9KSksXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQub2ssIGZhbHNlKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHJlc3VsdC5lcnJvcixcbiAgICBcImluZm9iaXAgNDAwOiB0aGUgZnJlZSB0cmlhbCBvbmx5IHNlbmRzIHRvIHRoZSB2ZXJpZmllZCBudW1iZXJcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5lcnJvciEuaW5jbHVkZXMoXCJpbmZvYmlwLWtleVwiKSwgZmFsc2UpO1xufSk7XG5cbkRlbm8udGVzdChcImEgbm9uLWpzb24gcHJvdmlkZXIgYW5zd2VyIHN0aWxsIGdpdmVzIGEgYm91bmRlZCByZWFzb25cIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBzZW5kU21zKFxuICAgIFwiaW5mb2JpcC1rZXlcIixcbiAgICBcImFjbWUuaW5mb2JpcC5jb21cIixcbiAgICB7IHRvOiBcIjk2NjUwMTIzNDU2N1wiLCBzZW5kZXI6IG51bGwsIHRleHQ6IFwieFwiIH0sXG4gICAgKCkgPT5cbiAgICAgIFByb21pc2UucmVzb2x2ZShcbiAgICAgICAgbmV3IFJlc3BvbnNlKFwiPGh0bWw+NTAzPC9odG1sPlwiLnJlcGVhdCg0MCksIHsgc3RhdHVzOiA1MDMgfSksXG4gICAgICApLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0Lm9rLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuZXJyb3IhLmxlbmd0aCA8PSBcImluZm9iaXAgNTAzOiBcIi5sZW5ndGggKyAxNjAsIHRydWUpO1xufSk7XG5cbkRlbm8udGVzdChcImEgZGVzdGluYXRpb24gYXJyaXZlcyBhcyBiYXJlIGRpZ2l0cyBhbmQgbm90aGluZyBlbHNlIHBhc3Nlc1wiLCAoKSA9PiB7XG4gIGFzc2VydEVxdWFscyhkZXN0aW5hdGlvbk9mKFwiKzk2NiA1MCAxMjMgNDU2N1wiKSwgXCI5NjY1MDEyMzQ1NjdcIik7XG4gIGFzc2VydEVxdWFscyhkZXN0aW5hdGlvbk9mKFwiOTY2NTAxMjM0NTY3XCIpLCBcIjk2NjUwMTIzNDU2N1wiKTtcbiAgYXNzZXJ0RXF1YWxzKGRlc3RpbmF0aW9uT2YoXCIrOTY2NTAxMjM0NTY3ODkwMTIzNDVcIiksIG51bGwpO1xuICBhc3NlcnRFcXVhbHMoZGVzdGluYXRpb25PZihcIlwiKSwgbnVsbCk7XG4gIGFzc2VydEVxdWFscyhkZXN0aW5hdGlvbk9mKHVuZGVmaW5lZCksIG51bGwpO1xufSk7XG5cbi8vIC0tLSB0aGUgNEphd2FseSBjbGllbnQgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tXG5cbkRlbm8udGVzdChcIjRKYXdhbHkgZ2V0cyBpdHMgQmFzaWMgY3JlZGVudGlhbHMgYW5kIGRvY3VtZW50ZWQgU01TIGJvZHlcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBjYWxsczogeyB1cmw6IHN0cmluZzsgaW5pdDogUmVxdWVzdEluaXQgfVtdID0gW107XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHNlbmRGb3VySmF3YWx5U21zKFxuICAgIFwia2V5XCIsXG4gICAgXCJzZWNyZXRcIixcbiAgICB7XG4gICAgICB0bzogXCI5NjY1MDEyMzQ1NjdcIixcbiAgICAgIHNlbmRlcjogXCJBcHByb3ZlZFNlbmRlclwiLFxuICAgICAgdGV4dDogXCLYsdmF2LIg2KfZhNiq2K3ZgtmCOiAxMjM0NTZcIixcbiAgICB9LFxuICAgIChpbnB1dCwgaW5pdCkgPT4ge1xuICAgICAgY2FsbHMucHVzaCh7IHVybDogU3RyaW5nKGlucHV0KSwgaW5pdDogaW5pdCA/PyB7fSB9KTtcbiAgICAgIHJldHVybiBQcm9taXNlLnJlc29sdmUoXG4gICAgICAgIG5ldyBSZXNwb25zZShcbiAgICAgICAgICBKU09OLnN0cmluZ2lmeSh7IHN1Y2Nlc3M6IHRydWUsIGRhdGE6IHsgam9iX2lkczogWzg4XSB9IH0pLFxuICAgICAgICAgIHtcbiAgICAgICAgICAgIHN0YXR1czogMjAwLFxuICAgICAgICAgIH0sXG4gICAgICAgICksXG4gICAgICApO1xuICAgIH0sXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQsIHsgb2s6IHRydWUsIG1lc3NhZ2VJZDogXCI4OFwiIH0pO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2FsbHNbMF0udXJsLFxuICAgIFwiaHR0cHM6Ly9hcGktc21zLjRqYXdhbHkuY29tL2FwaS92MS9hY2NvdW50L2FyZWEvc21zL3NlbmRcIixcbiAgKTtcbiAgY29uc3QgaGVhZGVycyA9IGNhbGxzWzBdLmluaXQuaGVhZGVycyBhcyBSZWNvcmQ8c3RyaW5nLCBzdHJpbmc+O1xuICBhc3NlcnRFcXVhbHMoaGVhZGVycy5BdXRob3JpemF0aW9uLCBgQmFzaWMgJHtidG9hKFwia2V5OnNlY3JldFwiKX1gKTtcbiAgY29uc3QgYm9keSA9IEpTT04ucGFyc2UoU3RyaW5nKGNhbGxzWzBdLmluaXQuYm9keSkpO1xuICBhc3NlcnRFcXVhbHMoYm9keS5tZXNzYWdlc1swXSwge1xuICAgIHRleHQ6IFwi2LHZhdiyINin2YTYqtit2YLZgjogMTIzNDU2XCIsXG4gICAgbnVtYmVyczogW1wiOTY2NTAxMjM0NTY3XCJdLFxuICAgIHNlbmRlcjogXCJBcHByb3ZlZFNlbmRlclwiLFxuICB9KTtcbn0pO1xuXG5EZW5vLnRlc3QoXCI0SmF3YWx5IHJlZnVzZXMgbWlzc2luZyBjcmVkZW50aWFscyBhbmQgcHJvdmlkZXIgZXJyb3JzXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGNhbGxlZCA9IDA7XG4gIGNvbnN0IG1pc3NpbmcgPSBhd2FpdCBzZW5kRm91ckphd2FseVNtcyhcbiAgICBcIlwiLFxuICAgIFwic2VjcmV0XCIsXG4gICAgeyB0bzogXCI5NjY1MDEyMzQ1NjdcIiwgc2VuZGVyOiBudWxsLCB0ZXh0OiBcInhcIiB9LFxuICAgICgpID0+IHtcbiAgICAgIGNhbGxlZCsrO1xuICAgICAgcmV0dXJuIFByb21pc2UucmVzb2x2ZShuZXcgUmVzcG9uc2UoXCJ7fVwiKSk7XG4gICAgfSxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKG1pc3NpbmcsIHsgb2s6IGZhbHNlLCBlcnJvcjogXCI0amF3YWx5X2NyZWRlbnRpYWxzX21pc3NpbmdcIiB9KTtcbiAgYXNzZXJ0RXF1YWxzKGNhbGxlZCwgMCk7XG5cbiAgY29uc3QgcmVqZWN0ZWQgPSBhd2FpdCBzZW5kRm91ckphd2FseVNtcyhcbiAgICBcImtleVwiLFxuICAgIFwic2VjcmV0XCIsXG4gICAgeyB0bzogXCI5NjY1MDEyMzQ1NjdcIiwgc2VuZGVyOiBudWxsLCB0ZXh0OiBcInhcIiB9LFxuICAgICgpID0+XG4gICAgICBQcm9taXNlLnJlc29sdmUoXG4gICAgICAgIG5ldyBSZXNwb25zZShcbiAgICAgICAgICBKU09OLnN0cmluZ2lmeSh7IHN1Y2Nlc3M6IGZhbHNlLCBtZXNzYWdlOiBcIm5vdCBhdXRob3JpemVkXCIgfSksXG4gICAgICAgICAge1xuICAgICAgICAgICAgc3RhdHVzOiAyMDAsXG4gICAgICAgICAgfSxcbiAgICAgICAgKSxcbiAgICAgICksXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZWplY3RlZC5vaywgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMocmVqZWN0ZWQuZXJyb3IsIFwiNGphd2FseSByZWZ1c2VkOiBwcm92aWRlcl9lcnJvclwiKTtcbiAgYXNzZXJ0RXF1YWxzKHJlamVjdGVkLmVycm9yPy5pbmNsdWRlcyhcInNlY3JldFwiKSwgZmFsc2UpO1xufSk7XG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEsOENBQThDO0FBQzlDLEVBQUU7QUFDRiwyRUFBMkU7QUFDM0UsK0VBQStFO0FBQy9FLHlEQUF5RDtBQUN6RCxTQUFTLFlBQVksUUFBUSw4Q0FBOEM7QUFDM0UsU0FDRSxVQUFVLEVBQ1YsZ0JBQWdCLEVBQ2hCLGVBQWUsRUFHZixTQUFTLEVBQ1QsaUJBQWlCLEVBQ2pCLFlBQVksUUFDUCxlQUFlO0FBQ3RCLFNBQ0UsYUFBYSxFQUNiLGFBQWEsRUFDYixPQUFPLFFBRUYsd0JBQXdCO0FBQy9CLFNBQVMsV0FBVyxpQkFBaUIsUUFBUSwyQkFBMkI7QUFFeEUsZ0VBQWdFO0FBQ2hFLE1BQU0sU0FBUztBQUNmLE1BQU0sV0FBVztBQUNqQixNQUFNLFFBQVE7QUFDZCxNQUFNLE1BQU07QUFFWixTQUFTLFNBQVMsWUFBcUMsQ0FBQyxDQUFDO0VBQ3ZELE9BQU8sS0FBSyxTQUFTLENBQUM7SUFDcEIsTUFBTTtNQUFFLElBQUk7TUFBTSxPQUFPO01BQU8sR0FBRyxTQUFTO0lBQUM7SUFDN0MsS0FBSztNQUFFLEtBQUs7SUFBSTtFQUNsQjtBQUNGO0FBRUEsNkVBQTZFO0FBQzdFLHFFQUFxRTtBQUNyRSxlQUFlLGNBQ2IsT0FBZSxFQUNmLFNBQWlCLE1BQU0sRUFDdkIsVUFBK0MsQ0FBQyxDQUFDO0VBRWpELE1BQU0sTUFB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
// denoCacheMetadata=896181017313150649,18029557009958739281