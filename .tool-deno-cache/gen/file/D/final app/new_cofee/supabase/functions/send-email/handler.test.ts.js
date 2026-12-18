// supabase/functions/send-email/handler.test.ts
//
// The delivery rules of the mail function, tested without a database and
// without sending anything: the store, the provider and the environment are
// injected.
import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { sendEmail } from "../_shared/brevo.ts";
import { deliverEmail, emailContentOf, emailHtmlOf, handleEmailRequest, handleInvitationRequest, handleUnsubscribe, parseEmailNotification, unsubscribeTokenFor, unsubscribeUrlOf } from "./handler.ts";
const STORAGE_HOST = "project.supabase.co";
const PUBLIC_IMAGE = `https://${STORAGE_HOST}/storage/v1/object/public/product-images/products/notifications/offer.jpg`;
const USER_ID = "22222222-2222-2222-2222-222222222222";
const NOTIFICATION_ID = "11111111-1111-1111-1111-111111111111";
const FUNCTION_URL = "https://project.supabase.co/functions/v1/send-email";
function makeNotification(overrides = {}) {
  return {
    notificationId: NOTIFICATION_ID,
    userId: USER_ID,
    type: "order_status",
    titleAr: "تحديث حالة الطلب",
    titleEn: "Order updated",
    bodyAr: "حالة طلبك الآن: جاهز",
    bodyEn: "Your order status is now: ready",
    imageUrl: null,
    ...overrides
  };
}
function makeStore(overrides = {}) {
  const store = {
    customer: overrides.customer === undefined ? {
      address: "customer@example.com",
      language: "ar"
    } : overrides.customer ?? null,
    preferences: "preferences" in overrides ? overrides.preferences ?? null : {
      emailEnabled: true,
      orderStatus: true,
      promo: true,
      loyalty: true,
      system: true
    },
    deliveries: [],
    disabled: [],
    async readCustomer () {
      return store.customer;
    },
    async readPreferences () {
      return store.preferences;
    },
    async recordDelivery (delivery) {
      store.deliveries.push(delivery);
    },
    async setEmailDisabled (userId) {
      store.disabled.push(userId);
      return true;
    },
    async readMarketingConsent () {
      return {
        status: "granted"
      };
    },
    async readMarketingRecipient () {
      return null;
    },
    async readVerifiedEmail () {
      const address = store.customer?.address.trim() ?? "customer@example.com";
      return {
        address,
        authEmail: address,
        verified: true,
        matchesProfile: true
      };
    }
  };
  return store;
}
/// The deps of a delivery that never touches the network.
function makeDeps(store, options = {}) {
  const envValues = {
    BREVO_API_KEY: "brevo_secret",
    EMAIL_FROM: "New Coffee <mail@example.com>",
    EMAIL_WEBHOOK_SECRET: "webhook-secret",
    ...options.env
  };
  const sent = [];
  const keys = [];
  return {
    sent,
    keys,
    env: (name)=>envValues[name],
    fetch: fetch,
    store,
    async send (apiKey, email) {
      keys.push(apiKey);
      sent.push(email);
      return options.send ? options.send(apiKey, email) : Promise.resolve({
        ok: true,
        id: "brevo-id"
      });
    },
    unsubscribeToken: unsubscribeTokenFor
  };
}
Deno.test("a customer without an address is skipped, not failed", async ()=>{
  const store = makeStore({
    customer: null
  });
  const deps = makeDeps(store);
  const result = await deliverEmail(makeNotification(), deps, FUNCTION_URL);
  assertEquals(result, {
    sent: 0,
    failed: 0,
    skipped: true,
    reason: "no_address"
  });
  assertEquals(store.deliveries[0]?.status, "skipped");
  assertEquals(store.deliveries[0]?.error, "no_address");
  assertEquals(deps.sent.length, 0);
});
Deno.test("an empty address is a skip too", async ()=>{
  const store = makeStore({
    customer: {
      address: "  ",
      language: "ar"
    }
  });
  const result = await deliverEmail(makeNotification(), makeDeps(store), FUNCTION_URL);
  assertEquals(result.reason, "no_address");
});
Deno.test("the mail gate is off by default, so a customer without a row gets nothing", async ()=>{
  const store = makeStore({
    preferences: null
  });
  const deps = makeDeps(store);
  const result = await deliverEmail(makeNotification(), deps, FUNCTION_URL);
  assertEquals(result.reason, "email_disabled");
  assertEquals(deps.sent.length, 0);
});
Deno.test("the type switch closes one kind and leaves the others open", async ()=>{
  const store = makeStore();
  store.preferences = {
    emailEnabled: true,
    orderStatus: false,
    promo: true,
    loyalty: true,
    system: true
  };
  const skipped = makeDeps(store);
  assertEquals((await deliverEmail(makeNotification(), skipped, FUNCTION_URL)).reason, "type_disabled");
  assertEquals(skipped.sent.length, 0);
  const other = makeDeps(store);
  assertEquals((await deliverEmail(makeNotification({
    type: "promo"
  }), other, FUNCTION_URL)).sent, 1);
});
Deno.test("promo without explicit marketing consent is skipped", async ()=>{
  const store = makeStore();
  store.readMarketingConsent = async ()=>({
      status: "missing"
    });
  const deps = makeDeps(store);
  const result = await deliverEmail(makeNotification({
    type: "promo"
  }), deps, FUNCTION_URL);
  assertEquals(result.reason, "marketing_consent_required");
  assertEquals(deps.sent.length, 0);
  assertEquals(store.deliveries[0]?.status, "skipped");
  assertEquals(store.deliveries[0]?.error, "marketing_consent_required");
});
Deno.test("promo with an unverified email is skipped even if consented", async ()=>{
  const store = makeStore();
  store.readVerifiedEmail = async ()=>({
      address: "customer@example.com",
      authEmail: "customer@example.com",
      verified: false,
      matchesProfile: true
    });
  const deps = makeDeps(store);
  const result = await deliverEmail(makeNotification({
    type: "promo"
  }), deps, FUNCTION_URL);
  assertEquals(result.reason, "email_not_verified");
  assertEquals(deps.sent.length, 0);
});
Deno.test("promo with mismatched profile and auth email is skipped", async ()=>{
  const store = makeStore();
  store.readVerifiedEmail = async ()=>({
      address: "customer@example.com",
      authEmail: "other@example.com",
      verified: true,
      matchesProfile: false
    });
  const deps = makeDeps(store);
  const result = await deliverEmail(makeNotification({
    type: "promo"
  }), deps, FUNCTION_URL);
  assertEquals(result.reason, "email_not_verified");
  assertEquals(deps.sent.length, 0);
});
Deno.test("notification targeted to another channel is not sent by email", async ()=>{
  const store = makeStore();
  store.readMarketingRecipient = async ()=>({
      channel: "push",
      purpose: "promotions"
    });
  const deps = makeDeps(store);
  const result = await deliverEmail(makeNotification({
    type: "promo"
  }), deps, FUNCTION_URL);
  assertEquals(result.reason, "channel_not_targeted");
  assertEquals(deps.sent.length, 0);
});
Deno.test("the customer's language decides the subject and the body", async ()=>{
  const arabic = makeDeps(makeStore());
  await deliverEmail(makeNotification(), arabic, FUNCTION_URL);
  assertEquals(arabic.sent[0].subject, "تحديث حالة الطلب");
  assertEquals(arabic.sent[0].text.startsWith("تحديث حالة الطلب"), true);
  const english = makeDeps(makeStore({
    customer: {
      address: "a@example.com",
      language: "en"
    }
  }));
  await deliverEmail(makeNotification(), english, FUNCTION_URL);
  assertEquals(english.sent[0].subject, "Order updated");
});
Deno.test("a missing translation falls back to the other language", ()=>{
  const content = emailContentOf(makeNotification({
    titleAr: "",
    bodyAr: ""
  }), "ar");
  assertEquals(content.subject, "Order updated");
  assertEquals(content.body, "Your order status is now: ready");
});
Deno.test("the picture is shown only when it is a public object of this project", ()=>{
  const withImage = emailHtmlOf(makeNotification({
    imageUrl: PUBLIC_IMAGE
  }), "en", "https://project.supabase.co/functions/v1/send-email/unsubscribe");
  assertEquals(withImage.includes(`<img src="${PUBLIC_IMAGE}"`), true);
  const textOnly = emailHtmlOf(makeNotification(), "en", "https://x/y");
  assertEquals(textOnly.includes("<img"), false);
  const parsed = parseEmailNotification({
    notification_id: NOTIFICATION_ID,
    user_id: USER_ID,
    type: "promo",
    payload: {
      image_url: "https://evil.example.com/offer.jpg"
    }
  }, STORAGE_HOST);
  assertEquals(parsed?.imageUrl, null);
});
Deno.test("text written by an admin cannot open a tag in the mail", ()=>{
  const html = emailHtmlOf(makeNotification({
    titleEn: `</h1><script>alert(1)</script>`,
    bodyEn: `a"b`
  }), "en", "https://project.supabase.co/functions/v1/send-email/unsubscribe");
  assertEquals(html.includes("<script>"), false);
  assertEquals(html.includes("&lt;script&gt;"), true);
  assertEquals(html.includes("a&quot;b"), true);
});
Deno.test("the Arabic mail is written right to left and the English one left to right", ()=>{
  const url = "https://project.supabase.co/functions/v1/send-email/unsubscribe";
  assertEquals(emailHtmlOf(makeNotification(), "ar", url).includes('dir="rtl"'), true);
  assertEquals(emailHtmlOf(makeNotification(), "en", url).includes('dir="ltr"'), true);
});
Deno.test("one-click unsubscribe rides in the headers and matches the link in the body", async ()=>{
  const store = makeStore();
  const deps = makeDeps(store);
  await deliverEmail(makeNotification(), deps, FUNCTION_URL);
  const email = deps.sent[0];
  const token = await unsubscribeTokenFor(USER_ID, "webhook-secret");
  const expected = unsubscribeUrlOf(FUNCTION_URL, USER_ID, token);
  assertEquals(email.headers?.["List-Unsubscribe"], `<${expected}>`);
  assertEquals(email.headers?.["List-Unsubscribe-Post"], "List-Unsubscribe=One-Click");
  assertEquals(email.html.includes(expected.replace(/&/g, "&amp;")), true);
  assertEquals(email.text.includes(expected), true);
});
Deno.test("an unconfigured provider is a recorded failure, not a crash", async ()=>{
  const store = makeStore();
  const result = await deliverEmail(makeNotification(), makeDeps(store, {
    env: {
      BREVO_API_KEY: "",
      EMAIL_FROM: ""
    }
  }), FUNCTION_URL);
  assertEquals(result.reason, "email_not_configured");
  assertEquals(store.deliveries[0]?.status, "failed");
  assertEquals(store.deliveries[0]?.error, "email_not_configured");
});
Deno.test("a provider refusal is stored with its reason", async ()=>{
  const store = makeStore();
  const result = await deliverEmail(makeNotification(), makeDeps(store, {
    send: ()=>Promise.resolve({
        ok: false,
        error: "brevo 422: invalid sender"
      })
  }), FUNCTION_URL);
  assertEquals(result.failed, 1);
  assertEquals(store.deliveries[0]?.status, "failed");
  assertEquals(store.deliveries[0]?.error, "brevo 422: invalid sender");
});
Deno.test("the request route checks the shared secret", async ()=>{
  const store = makeStore();
  const deps = makeDeps(store, {
    env: {}
  });
  const body = JSON.stringify({
    notification_id: NOTIFICATION_ID,
    user_id: USER_ID,
    type: "promo",
    payload: {}
  });
  const noHeader = await handleEmailRequest(new Request(FUNCTION_URL, {
    method: "POST",
    body,
    headers: {
      "Content-Type": "application/json"
    }
  }), deps);
  assertEquals(noHeader.status, 401);
  const wrong = await handleEmailRequest(new Request(FUNCTION_URL, {
    method: "POST",
    body,
    headers: {
      "Content-Type": "application/json",
      "x-email-secret": "guess"
    }
  }), deps);
  assertEquals(wrong.status, 401);
  const accepted = await handleEmailRequest(new Request(FUNCTION_URL, {
    method: "POST",
    body,
    headers: {
      "Content-Type": "application/json",
      "x-email-secret": "webhook-secret"
    }
  }), deps);
  assertEquals(accepted.status, 200);
  assertEquals(deps.sent.length, 1);
});
Deno.test("a body without the two ids is refused before anything is read", async ()=>{
  const deps = makeDeps(makeStore());
  const response = await handleEmailRequest(new Request(FUNCTION_URL, {
    method: "POST",
    body: JSON.stringify({
      type: "promo"
    }),
    headers: {
      "Content-Type": "application/json",
      "x-email-secret": "webhook-secret"
    }
  }), deps);
  assertEquals(response.status, 400);
});
Deno.test("a valid unsubscribe link switches the mail off once", async ()=>{
  const store = makeStore();
  const token = await unsubscribeTokenFor(USER_ID, "webhook-secret");
  const url = unsubscribeUrlOf(FUNCTION_URL, USER_ID, token);
  const response = await handleUnsubscribe(new Request(url), {
    env: (name)=>name === "EMAIL_WEBHOOK_SECRET" ? "webhook-secret" : undefined,
    store,
    unsubscribeToken: unsubscribeTokenFor
  });
  assertEquals(response.status, 200);
  assertEquals(store.disabled, [
    USER_ID
  ]);
  assertEquals((await response.text()).includes("تم إيقاف رسائل البريد"), true);
});
Deno.test("a forged unsubscribe link changes nothing", async ()=>{
  const store = makeStore();
  const response = await handleUnsubscribe(new Request(`${FUNCTION_URL}/unsubscribe?user_id=${USER_ID}&token=${"0".repeat(64)}`), {
    env: (name)=>name === "EMAIL_WEBHOOK_SECRET" ? "webhook-secret" : undefined,
    store,
    unsubscribeToken: unsubscribeTokenFor
  });
  assertEquals(response.status, 400);
  assertEquals(store.disabled, []);
});
Deno.test("the token of one customer does not open the link of another", async ()=>{
  const other = "33333333-3333-3333-3333-333333333333";
  const token = await unsubscribeTokenFor(other, "webhook-secret");
  const store = makeStore();
  const response = await handleUnsubscribe(new Request(unsubscribeUrlOf(FUNCTION_URL, USER_ID, token)), {
    env: (name)=>name === "EMAIL_WEBHOOK_SECRET" ? "webhook-secret" : undefined,
    store,
    unsubscribeToken: unsubscribeTokenFor
  });
  assertEquals(response.status, 400);
  assertEquals(store.disabled, []);
});
Deno.test("a missing secret refuses every unsubscribe click", async ()=>{
  const store = makeStore();
  const token = await unsubscribeTokenFor(USER_ID, "webhook-secret");
  const response = await handleUnsubscribe(new Request(unsubscribeUrlOf(FUNCTION_URL, USER_ID, token)), {
    env: ()=>undefined,
    store,
    unsubscribeToken: unsubscribeTokenFor
  });
  assertEquals(response.status, 400);
  assertEquals(store.disabled, []);
});
Deno.test("the Brevo provider call sends one transactional email with the key in its API header", async ()=>{
  const calls = [];
  const result = await sendEmail("brevo_secret", {
    from: "New Coffee <mail@example.com>",
    to: "customer@example.com",
    subject: "Order updated",
    text: "ready",
    html: "<p>ready</p>"
  }, (input, init)=>{
    calls.push({
      url: String(input),
      init: init ?? {}
    });
    return Promise.resolve(new Response(JSON.stringify({
      messageId: "brevo-id"
    }), {
      status: 201
    }));
  });
  assertEquals(result, {
    ok: true,
    id: "brevo-id"
  });
  assertEquals(calls[0].url, "https://api.brevo.com/v3/smtp/email");
  const headers = calls[0].init.headers;
  assertEquals(headers["api-key"], "brevo_secret");
  const requestBody = JSON.parse(String(calls[0].init.body));
  assertEquals(requestBody.sender, {
    name: "New Coffee",
    email: "mail@example.com"
  });
  assertEquals(requestBody.to, [
    {
      email: "customer@example.com"
    }
  ]);
  assertEquals(requestBody.textContent, "ready");
  assertEquals(requestBody.htmlContent, "<p>ready</p>");
});
Deno.test("a provider error keeps a short description of its own", async ()=>{
  const body = JSON.stringify({
    name: "validation_error",
    message: "the sending domain is not verified",
    extra: "x".repeat(500)
  });
  const result = await sendEmail("brevo_secret", {
    from: "a@example.com",
    to: "b@example.com",
    subject: "s",
    text: "t",
    html: "h"
  }, ()=>Promise.resolve(new Response(body, {
      status: 422
    })));
  assertEquals(result.ok, false);
  assertEquals(result.error, "brevo 422: the sending domain is not verified");
});
Deno.test("invitation route uses caller JWT for the permission-checked RPC and emails the invite URL", async ()=>{
  const calls = [];
  const sent = [];
  const token = "3f6a2b1e-8c4d-4e5f-9a0b-1c2d3e4f5a6b";
  const response = await handleInvitationRequest(new Request("https://project.supabase.co/functions/v1/send-email/send-invitation", {
    method: "POST",
    headers: {
      Authorization: "Bearer caller-jwt",
      "Content-Type": "application/json"
    },
    body: JSON.stringify({
      email: "chef@example.com",
      full_name: "Chef One",
      role_code: "manager",
      branch_id: null
    })
  }), {
    env: (name)=>({
        SUPABASE_URL: "https://project.supabase.co/",
        SUPABASE_PUBLISHABLE_KEY: "public-key",
        BREVO_API_KEY: "brevo-key",
        EMAIL_FROM: "New Coffee <mail@example.com>",
        ADMIN_APP_URL: "https://admin.example.test/admin/"
      })[name],
    fetch: async (input, init)=>{
      const url = String(input);
      calls.push({
        url,
        authorization: new Headers(init?.headers).get("Authorization"),
        body: typeof init?.body === "string" ? init.body : null
      });
      if (url.endsWith("/auth/v1/user")) {
        return new Response("{}", {
          status: 200
        });
      }
      if (url.endsWith("/rpc/admin_invite_staff")) {
        return Response.json({
          ok: true,
          invitation_id: NOTIFICATION_ID,
          token,
          email: "chef@example.com",
          full_name: "Chef One",
          expires_at: "2030-01-01T00:00:00Z"
        });
      }
      throw new Error("unexpected request");
    },
    send: async (_key, email)=>{
      sent.push(email);
      return {
        ok: true
      };
    }
  });
  const payload = await response.json();
  assertEquals(response.status, 200);
  assertEquals(payload.ok, true);
  assertEquals(payload.email_sent, true);
  assertEquals(payload.acceptance_url, `https://admin.example.test/admin/?invite=${token}`);
  assertEquals(calls[1].authorization, "Bearer caller-jwt");
  assertEquals(calls[1].body, JSON.stringify({
    p_email: "chef@example.com",
    p_full_name: "Chef One",
    p_role_code: "manager",
    p_branch_id: null
  }));
  assertEquals(sent.length, 1);
  assertEquals(sent[0].to, "chef@example.com");
  assertEquals(sent[0].text.includes(payload.acceptance_url), true);
  assertEquals(sent[0].html.includes(payload.acceptance_url), true);
});
Deno.test("invitation route never sends mail after the permission-checked RPC refuses", async ()=>{
  let sendCount = 0;
  const response = await handleInvitationRequest(new Request("https://project.supabase.co/functions/v1/send-email/send-invitation", {
    method: "POST",
    headers: {
      Authorization: "Bearer caller-jwt",
      "Content-Type": "application/json"
    },
    body: JSON.stringify({
      email: "chef@example.com",
      full_name: "Chef One",
      role_code: "manager",
      branch_id: null
    })
  }), {
    env: (name)=>({
        SUPABASE_URL: "https://project.supabase.co",
        SUPABASE_PUBLISHABLE_KEY: "public-key",
        BREVO_API_KEY: "brevo-key",
        EMAIL_FROM: "mail@example.com",
        ADMIN_APP_URL: "https://admin.example.test/"
      })[name],
    fetch: async (input)=>String(input).endsWith("/auth/v1/user") ? new Response("{}", {
        status: 200
      }) : Response.json({
        ok: false,
        reason: "not_your_branch"
      }),
    send: async ()=>{
      sendCount++;
      return {
        ok: true
      };
    }
  });
  assertEquals(await response.json(), {
    ok: false,
    reason: "not_your_branch",
    invitation_id: null
  });
  assertEquals(sendCount, 0);
});
Deno.test("invitation route fails closed without a configured HTTPS app URL", async ()=>{
  let fetchCount = 0;
  const response = await handleInvitationRequest(new Request("https://project.supabase.co/functions/v1/send-email/send-invitation", {
    method: "POST",
    headers: {
      Authorization: "Bearer caller-jwt",
      "Content-Type": "application/json"
    },
    body: JSON.stringify({
      email: "chef@example.com",
      full_name: "Chef One",
      role_code: "manager",
      branch_id: null
    })
  }), {
    env: (name)=>({
        SUPABASE_URL: "https://project.supabase.co",
        SUPABASE_PUBLISHABLE_KEY: "public-key",
        BREVO_API_KEY: "brevo-key",
        EMAIL_FROM: "mail@example.com"
      })[name],
    fetch: async ()=>{
      fetchCount++;
      return new Response("{}", {
        status: 200
      });
    },
    send: async ()=>({
        ok: true
      })
  });
  assertEquals(await response.json(), {
    ok: false,
    reason: "email_not_configured"
  });
  assertEquals(fetchCount, 0);
});
Deno.test("a body that is not json still gives a bounded reason", async ()=>{
  const result = await sendEmail("brevo_secret", {
    from: "a@example.com",
    to: "b@example.com",
    subject: "s",
    text: "t",
    html: "h"
  }, ()=>Promise.resolve(new Response("<html>502</html>".repeat(30), {
      status: 502
    })));
  assertEquals(result.ok, false);
  assertEquals(result.error.length <= "brevo 502: ".length + 200, true);
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9zZW5kLWVtYWlsL2hhbmRsZXIudGVzdC50cyJdLCJzb3VyY2VzQ29udGVudCI6WyIvLyBzdXBhYmFzZS9mdW5jdGlvbnMvc2VuZC1lbWFpbC9oYW5kbGVyLnRlc3QudHNcbi8vXG4vLyBUaGUgZGVsaXZlcnkgcnVsZXMgb2YgdGhlIG1haWwgZnVuY3Rpb24sIHRlc3RlZCB3aXRob3V0IGEgZGF0YWJhc2UgYW5kXG4vLyB3aXRob3V0IHNlbmRpbmcgYW55dGhpbmc6IHRoZSBzdG9yZSwgdGhlIHByb3ZpZGVyIGFuZCB0aGUgZW52aXJvbm1lbnQgYXJlXG4vLyBpbmplY3RlZC5cbmltcG9ydCB7IGFzc2VydEVxdWFscyB9IGZyb20gXCJodHRwczovL2Rlbm8ubGFuZC9zdGRAMC4yMjQuMC9hc3NlcnQvbW9kLnRzXCI7XG5pbXBvcnQgeyB0eXBlIEJyZXZvRW1haWwsIHNlbmRFbWFpbCB9IGZyb20gXCIuLi9fc2hhcmVkL2JyZXZvLnRzXCI7XG5pbXBvcnQge1xuICBkZWxpdmVyRW1haWwsXG4gIGVtYWlsQ29udGVudE9mLFxuICB0eXBlIEVtYWlsRGVsaXZlcnlSZWNvcmQsXG4gIHR5cGUgRW1haWxEZXBzLFxuICBlbWFpbEh0bWxPZixcbiAgdHlwZSBFbWFpbE5vdGlmaWNhdGlvbixcbiAgdHlwZSBFbWFpbFByZWZlcmVuY2VzLFxuICB0eXBlIEVtYWlsU3RvcmUsXG4gIGhhbmRsZUVtYWlsUmVxdWVzdCxcbiAgaGFuZGxlSW52aXRhdGlvblJlcXVlc3QsXG4gIGhhbmRsZVVuc3Vic2NyaWJlLFxuICBwYXJzZUVtYWlsTm90aWZpY2F0aW9uLFxuICB1bnN1YnNjcmliZVRva2VuRm9yLFxuICB1bnN1YnNjcmliZVVybE9mLFxufSBmcm9tIFwiLi9oYW5kbGVyLnRzXCI7XG5cbmNvbnN0IFNUT1JBR0VfSE9TVCA9IFwicHJvamVjdC5zdXBhYmFzZS5jb1wiO1xuY29uc3QgUFVCTElDX0lNQUdFID1cbiAgYGh0dHBzOi8vJHtTVE9SQUdFX0hPU1R9L3N0b3JhZ2UvdjEvb2JqZWN0L3B1YmxpYy9wcm9kdWN0LWltYWdlcy9wcm9kdWN0cy9ub3RpZmljYXRpb25zL29mZmVyLmpwZ2A7XG5jb25zdCBVU0VSX0lEID0gXCIyMjIyMjIyMi0yMjIyLTIyMjItMjIyMi0yMjIyMjIyMjIyMjJcIjtcbmNvbnN0IE5PVElGSUNBVElPTl9JRCA9IFwiMTExMTExMTEtMTExMS0xMTExLTExMTEtMTExMTExMTExMTExXCI7XG5jb25zdCBGVU5DVElPTl9VUkwgPSBcImh0dHBzOi8vcHJvamVjdC5zdXBhYmFzZS5jby9mdW5jdGlvbnMvdjEvc2VuZC1lbWFpbFwiO1xuXG5mdW5jdGlvbiBtYWtlTm90aWZpY2F0aW9uKFxuICBvdmVycmlkZXM6IFBhcnRpYWw8RW1haWxOb3RpZmljYXRpb24+ID0ge30sXG4pOiBFbWFpbE5vdGlmaWNhdGlvbiB7XG4gIHJldHVybiB7XG4gICAgbm90aWZpY2F0aW9uSWQ6IE5PVElGSUNBVElPTl9JRCxcbiAgICB1c2VySWQ6IFVTRVJfSUQsXG4gICAgdHlwZTogXCJvcmRlcl9zdGF0dXNcIixcbiAgICB0aXRsZUFyOiBcItiq2K3Yr9mK2Ksg2K3Yp9mE2Kkg2KfZhNi32YTYqFwiLFxuICAgIHRpdGxlRW46IFwiT3JkZXIgdXBkYXRlZFwiLFxuICAgIGJvZHlBcjogXCLYrdin2YTYqSDYt9mE2KjZgyDYp9mE2KLZhjog2KzYp9mH2LJcIixcbiAgICBib2R5RW46IFwiWW91ciBvcmRlciBzdGF0dXMgaXMgbm93OiByZWFkeVwiLFxuICAgIGltYWdlVXJsOiBudWxsLFxuICAgIC4uLm92ZXJyaWRlcyxcbiAgfTtcbn1cblxudHlwZSBGYWtlU3RvcmUgPSBFbWFpbFN0b3JlICYge1xuICBkZWxpdmVyaWVzOiBFbWFpbERlbGl2ZXJ5UmVjb3JkW107XG4gIGRpc2FibGVkOiBzdHJpbmdbXTtcbiAgY3VzdG9tZXI6IHsgYWRkcmVzczogc3RyaW5nOyBsYW5ndWFnZTogc3RyaW5nIHwgbnVsbCB9IHwgbnVsbDtcbiAgcHJlZmVyZW5jZXM6IEVtYWlsUHJlZmVyZW5jZXMgfCBudWxsO1xufTtcblxuZnVuY3Rpb24gbWFrZVN0b3JlKFxuICBvdmVycmlkZXM6IFBhcnRpYWw8e1xuICAgIGN1c3RvbWVyOiB7IGFkZHJlc3M6IHN0cmluZzsgbGFuZ3VhZ2U6IHN0cmluZyB8IG51bGwgfSB8IG51bGw7XG4gICAgcHJlZmVyZW5jZXM6IEVtYWlsUHJlZmVyZW5jZXMgfCBudWxsO1xuICB9PiA9IHt9LFxuKTogRmFrZVN0b3JlIHtcbiAgY29uc3Qgc3RvcmU6IEZha2VTdG9yZSA9IHtcbiAgICBjdXN0b21lcjogb3ZlcnJpZGVzLmN1c3RvbWVyID09PSB1bmRlZmluZWRcbiAgICAgID8geyBhZGRyZXNzOiBcImN1c3RvbWVyQGV4YW1wbGUuY29tXCIsIGxhbmd1YWdlOiBcImFyXCIgfVxuICAgICAgOiBvdmVycmlkZXMuY3VzdG9tZXIgPz8gbnVsbCxcbiAgICBwcmVmZXJlbmNlczogXCJwcmVmZXJlbmNlc1wiIGluIG92ZXJyaWRlcyA/IG92ZXJyaWRlcy5wcmVmZXJlbmNlcyA/PyBudWxsIDoge1xuICAgICAgZW1haWxFbmFibGVkOiB0cnVlLFxuICAgICAgb3JkZXJTdGF0dXM6IHRydWUsXG4gICAgICBwcm9tbzogdHJ1ZSxcbiAgICAgIGxveWFsdHk6IHRydWUsXG4gICAgICBzeXN0ZW06IHRydWUsXG4gICAgfSxcbiAgICBkZWxpdmVyaWVzOiBbXSxcbiAgICBkaXNhYmxlZDogW10sXG4gICAgYXN5bmMgcmVhZEN1c3RvbWVyKCkge1xuICAgICAgcmV0dXJuIHN0b3JlLmN1c3RvbWVyO1xuICAgIH0sXG4gICAgYXN5bmMgcmVhZFByZWZlcmVuY2VzKCkge1xuICAgICAgcmV0dXJuIHN0b3JlLnByZWZlcmVuY2VzO1xuICAgIH0sXG4gICAgYXN5bmMgcmVjb3JkRGVsaXZlcnkoZGVsaXZlcnkpIHtcbiAgICAgIHN0b3JlLmRlbGl2ZXJpZXMucHVzaChkZWxpdmVyeSk7XG4gICAgfSxcbiAgICBhc3luYyBzZXRFbWFpbERpc2FibGVkKHVzZXJJZCkge1xuICAgICAgc3RvcmUuZGlzYWJsZWQucHVzaCh1c2VySWQpO1xuICAgICAgcmV0dXJuIHRydWU7XG4gICAgfSxcbiAgICBhc3luYyByZWFkTWFya2V0aW5nQ29uc2VudCgpIHtcbiAgICAgIHJldHVybiB7IHN0YXR1czogXCJncmFudGVkXCIgYXMgY29uc3QgfTtcbiAgICB9LFxuICAgIGFzeW5jIHJlYWRNYXJrZXRpbmdSZWNpcGllbnQoKSB7XG4gICAgICByZXR1cm4gbnVsbDtcbiAgICB9LFxuICAgIGFzeW5jIHJlYWRWZXJpZmllZEVtYWlsKCkge1xuICAgICAgY29uc3QgYWRkcmVzcyA9IHN0b3JlLmN1c3RvbWVyPy5hZGRyZXNzLnRyaW0oKSA/PyBcImN1c3RvbWVyQGV4YW1wbGUuY29tXCI7XG4gICAgICByZXR1cm4ge1xuICAgICAgICBhZGRyZXNzLFxuICAgICAgICBhdXRoRW1haWw6IGFkZHJlc3MsXG4gICAgICAgIHZlcmlmaWVkOiB0cnVlLFxuICAgICAgICBtYXRjaGVzUHJvZmlsZTogdHJ1ZSxcbiAgICAgIH07XG4gICAgfSxcbiAgfTtcbiAgcmV0dXJuIHN0b3JlO1xufVxuXG4vLy8gVGhlIGRlcHMgb2YgYSBkZWxpdmVyeSB0aGF0IG5ldmVyIHRvdWNoZXMgdGhlIG5ldHdvcmsuXG5mdW5jdGlvbiBtYWtlRGVwcyhcbiAgc3RvcmU6IEZha2VTdG9yZSxcbiAgb3B0aW9uczoge1xuICAgIGVudj86IFJlY29yZDxzdHJpbmcsIHN0cmluZz47XG4gICAgc2VuZD86IChcbiAgICAgIGFwaUtleTogc3RyaW5nLFxuICAgICAgZW1haWw6IEJyZXZvRW1haWwsXG4gICAgKSA9PiBQcm9taXNlPHsgb2s6IGJvb2xlYW47IGlkPzogc3RyaW5nOyBlcnJvcj86IHN0cmluZyB9PjtcbiAgfSA9IHt9LFxuKTogRW1haWxEZXBzICYgeyBzZW50OiBCcmV2b0VtYWlsW107IGtleXM6IHN0cmluZ1tdIH0ge1xuICBjb25zdCBlbnZWYWx1ZXM6IFJlY29yZDxzdHJpbmcsIHN0cmluZz4gPSB7XG4gICAgQlJFVk9fQVBJX0tFWTogXCJicmV2b19zZWNyZXRcIixcbiAgICBFTUFJTF9GUk9NOiBcIk5ldyBDb2ZmZWUgPG1haWxAZXhhbXBsZS5jb20+XCIsXG4gICAgRU1BSUxfV0VCSE9PS19TRUNSRVQ6IFwid2ViaG9vay1zZWNyZXRcIixcbiAgICAuLi5vcHRpb25zLmVudixcbiAgfTtcbiAgY29uc3Qgc2VudDogQnJldm9FbWFpbFtdID0gW107XG4gIGNvbnN0IGtleXM6IHN0cmluZ1tdID0gW107XG4gIHJldHVybiB7XG4gICAgc2VudCxcbiAgICBrZXlzLFxuICAgIGVudjogKG5hbWUpID0+IGVudlZhbHVlc1tuYW1lXSxcbiAgICBmZXRjaDogZmV0Y2gsXG4gICAgc3RvcmUsXG4gICAgYXN5bmMgc2VuZChhcGlLZXksIGVtYWlsKSB7XG4gICAgICBrZXlzLnB1c2goYXBpS2V5KTtcbiAgICAgIHNlbnQucHVzaChlbWFpbCk7XG4gICAgICByZXR1cm4gb3B0aW9ucy5zZW5kXG4gICAgICAgID8gb3B0aW9ucy5zZW5kKGFwaUtleSwgZW1haWwpXG4gICAgICAgIDogUHJvbWlzZS5yZXNvbHZlKHsgb2s6IHRydWUsIGlkOiBcImJyZXZvLWlkXCIgfSk7XG4gICAgfSxcbiAgICB1bnN1YnNjcmliZVRva2VuOiB1bnN1YnNjcmliZVRva2VuRm9yLFxuICB9O1xufVxuXG5EZW5vLnRlc3QoXCJhIGN1c3RvbWVyIHdpdGhvdXQgYW4gYWRkcmVzcyBpcyBza2lwcGVkLCBub3QgZmFpbGVkXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3Qgc3RvcmUgPSBtYWtlU3RvcmUoeyBjdXN0b21lcjogbnVsbCB9KTtcbiAgY29uc3QgZGVwcyA9IG1ha2VEZXBzKHN0b3JlKTtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVsaXZlckVtYWlsKG1ha2VOb3RpZmljYXRpb24oKSwgZGVwcywgRlVOQ1RJT05fVVJMKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdCwge1xuICAgIHNlbnQ6IDAsXG4gICAgZmFpbGVkOiAwLFxuICAgIHNraXBwZWQ6IHRydWUsXG4gICAgcmVhc29uOiBcIm5vX2FkZHJlc3NcIixcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhzdG9yZS5kZWxpdmVyaWVzWzBdPy5zdGF0dXMsIFwic2tpcHBlZFwiKTtcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXNbMF0/LmVycm9yLCBcIm5vX2FkZHJlc3NcIik7XG4gIGFzc2VydEVxdWFscyhkZXBzLnNlbnQubGVuZ3RoLCAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhbiBlbXB0eSBhZGRyZXNzIGlzIGEgc2tpcCB0b29cIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSh7IGN1c3RvbWVyOiB7IGFkZHJlc3M6IFwiICBcIiwgbGFuZ3VhZ2U6IFwiYXJcIiB9IH0pO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBkZWxpdmVyRW1haWwoXG4gICAgbWFrZU5vdGlmaWNhdGlvbigpLFxuICAgIG1ha2VEZXBzKHN0b3JlKSxcbiAgICBGVU5DVElPTl9VUkwsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQucmVhc29uLCBcIm5vX2FkZHJlc3NcIik7XG59KTtcblxuRGVuby50ZXN0KFwidGhlIG1haWwgZ2F0ZSBpcyBvZmYgYnkgZGVmYXVsdCwgc28gYSBjdXN0b21lciB3aXRob3V0IGEgcm93IGdldHMgbm90aGluZ1wiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHN0b3JlID0gbWFrZVN0b3JlKHsgcHJlZmVyZW5jZXM6IG51bGwgfSk7XG4gIGNvbnN0IGRlcHMgPSBtYWtlRGVwcyhzdG9yZSk7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGRlbGl2ZXJFbWFpbChtYWtlTm90aWZpY2F0aW9uKCksIGRlcHMsIEZVTkNUSU9OX1VSTCk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQucmVhc29uLCBcImVtYWlsX2Rpc2FibGVkXCIpO1xuICBhc3NlcnRFcXVhbHMoZGVwcy5zZW50Lmxlbmd0aCwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwidGhlIHR5cGUgc3dpdGNoIGNsb3NlcyBvbmUga2luZCBhbmQgbGVhdmVzIHRoZSBvdGhlcnMgb3BlblwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHN0b3JlID0gbWFrZVN0b3JlKCk7XG4gIHN0b3JlLnByZWZlcmVuY2VzID0ge1xuICAgIGVtYWlsRW5hYmxlZDogdHJ1ZSxcbiAgICBvcmRlclN0YXR1czogZmFsc2UsXG4gICAgcHJvbW86IHRydWUsXG4gICAgbG95YWx0eTogdHJ1ZSxcbiAgICBzeXN0ZW06IHRydWUsXG4gIH07XG4gIGNvbnN0IHNraXBwZWQgPSBtYWtlRGVwcyhzdG9yZSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICAoYXdhaXQgZGVsaXZlckVtYWlsKG1ha2VOb3RpZmljYXRpb24oKSwgc2tpcHBlZCwgRlVOQ1RJT05fVVJMKSkucmVhc29uLFxuICAgIFwidHlwZV9kaXNhYmxlZFwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoc2tpcHBlZC5zZW50Lmxlbmd0aCwgMCk7XG5cbiAgY29uc3Qgb3RoZXIgPSBtYWtlRGVwcyhzdG9yZSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICAoYXdhaXQgZGVsaXZlckVtYWlsKFxuICAgICAgbWFrZU5vdGlmaWNhdGlvbih7IHR5cGU6IFwicHJvbW9cIiB9KSxcbiAgICAgIG90aGVyLFxuICAgICAgRlVOQ1RJT05fVVJMLFxuICAgICkpLnNlbnQsXG4gICAgMSxcbiAgKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJwcm9tbyB3aXRob3V0IGV4cGxpY2l0IG1hcmtldGluZyBjb25zZW50IGlzIHNraXBwZWRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSgpO1xuICBzdG9yZS5yZWFkTWFya2V0aW5nQ29uc2VudCA9IGFzeW5jICgpID0+ICh7IHN0YXR1czogXCJtaXNzaW5nXCIgYXMgY29uc3QgfSk7XG4gIGNvbnN0IGRlcHMgPSBtYWtlRGVwcyhzdG9yZSk7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGRlbGl2ZXJFbWFpbChcbiAgICBtYWtlTm90aWZpY2F0aW9uKHsgdHlwZTogXCJwcm9tb1wiIH0pLFxuICAgIGRlcHMsXG4gICAgRlVOQ1RJT05fVVJMLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnJlYXNvbiwgXCJtYXJrZXRpbmdfY29uc2VudF9yZXF1aXJlZFwiKTtcbiAgYXNzZXJ0RXF1YWxzKGRlcHMuc2VudC5sZW5ndGgsIDApO1xuICBhc3NlcnRFcXVhbHMoc3RvcmUuZGVsaXZlcmllc1swXT8uc3RhdHVzLCBcInNraXBwZWRcIik7XG4gIGFzc2VydEVxdWFscyhzdG9yZS5kZWxpdmVyaWVzWzBdPy5lcnJvciwgXCJtYXJrZXRpbmdfY29uc2VudF9yZXF1aXJlZFwiKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJwcm9tbyB3aXRoIGFuIHVudmVyaWZpZWQgZW1haWwgaXMgc2tpcHBlZCBldmVuIGlmIGNvbnNlbnRlZFwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHN0b3JlID0gbWFrZVN0b3JlKCk7XG4gIHN0b3JlLnJlYWRWZXJpZmllZEVtYWlsID0gYXN5bmMgKCkgPT4gKHtcbiAgICBhZGRyZXNzOiBcImN1c3RvbWVyQGV4YW1wbGUuY29tXCIsXG4gICAgYXV0aEVtYWlsOiBcImN1c3RvbWVyQGV4YW1wbGUuY29tXCIsXG4gICAgdmVyaWZpZWQ6IGZhbHNlLFxuICAgIG1hdGNoZXNQcm9maWxlOiB0cnVlLFxuICB9KTtcbiAgY29uc3QgZGVwcyA9IG1ha2VEZXBzKHN0b3JlKTtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVsaXZlckVtYWlsKFxuICAgIG1ha2VOb3RpZmljYXRpb24oeyB0eXBlOiBcInByb21vXCIgfSksXG4gICAgZGVwcyxcbiAgICBGVU5DVElPTl9VUkwsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQucmVhc29uLCBcImVtYWlsX25vdF92ZXJpZmllZFwiKTtcbiAgYXNzZXJ0RXF1YWxzKGRlcHMuc2VudC5sZW5ndGgsIDApO1xufSk7XG5cbkRlbm8udGVzdChcInByb21vIHdpdGggbWlzbWF0Y2hlZCBwcm9maWxlIGFuZCBhdXRoIGVtYWlsIGlzIHNraXBwZWRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSgpO1xuICBzdG9yZS5yZWFkVmVyaWZpZWRFbWFpbCA9IGFzeW5jICgpID0+ICh7XG4gICAgYWRkcmVzczogXCJjdXN0b21lckBleGFtcGxlLmNvbVwiLFxuICAgIGF1dGhFbWFpbDogXCJvdGhlckBleGFtcGxlLmNvbVwiLFxuICAgIHZlcmlmaWVkOiB0cnVlLFxuICAgIG1hdGNoZXNQcm9maWxlOiBmYWxzZSxcbiAgfSk7XG4gIGNvbnN0IGRlcHMgPSBtYWtlRGVwcyhzdG9yZSk7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGRlbGl2ZXJFbWFpbChcbiAgICBtYWtlTm90aWZpY2F0aW9uKHsgdHlwZTogXCJwcm9tb1wiIH0pLFxuICAgIGRlcHMsXG4gICAgRlVOQ1RJT05fVVJMLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnJlYXNvbiwgXCJlbWFpbF9ub3RfdmVyaWZpZWRcIik7XG4gIGFzc2VydEVxdWFscyhkZXBzLnNlbnQubGVuZ3RoLCAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJub3RpZmljYXRpb24gdGFyZ2V0ZWQgdG8gYW5vdGhlciBjaGFubmVsIGlzIG5vdCBzZW50IGJ5IGVtYWlsXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3Qgc3RvcmUgPSBtYWtlU3RvcmUoKTtcbiAgc3RvcmUucmVhZE1hcmtldGluZ1JlY2lwaWVudCA9IGFzeW5jICgpID0+ICh7XG4gICAgY2hhbm5lbDogXCJwdXNoXCIsXG4gICAgcHVycG9zZTogXCJwcm9tb3Rpb25zXCIsXG4gIH0pO1xuICBjb25zdCBkZXBzID0gbWFrZURlcHMoc3RvcmUpO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBkZWxpdmVyRW1haWwoXG4gICAgbWFrZU5vdGlmaWNhdGlvbih7IHR5cGU6IFwicHJvbW9cIiB9KSxcbiAgICBkZXBzLFxuICAgIEZVTkNUSU9OX1VSTCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5yZWFzb24sIFwiY2hhbm5lbF9ub3RfdGFyZ2V0ZWRcIik7XG4gIGFzc2VydEVxdWFscyhkZXBzLnNlbnQubGVuZ3RoLCAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ0aGUgY3VzdG9tZXIncyBsYW5ndWFnZSBkZWNpZGVzIHRoZSBzdWJqZWN0IGFuZCB0aGUgYm9keVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGFyYWJpYyA9IG1ha2VEZXBzKG1ha2VTdG9yZSgpKTtcbiAgYXdhaXQgZGVsaXZlckVtYWlsKG1ha2VOb3RpZmljYXRpb24oKSwgYXJhYmljLCBGVU5DVElPTl9VUkwpO1xuICBhc3NlcnRFcXVhbHMoYXJhYmljLnNlbnRbMF0uc3ViamVjdCwgXCLYqtit2K/ZitirINit2KfZhNipINin2YTYt9mE2KhcIik7XG4gIGFzc2VydEVxdWFscyhhcmFiaWMuc2VudFswXS50ZXh0LnN0YXJ0c1dpdGgoXCLYqtit2K/ZitirINit2KfZhNipINin2YTYt9mE2KhcIiksIHRydWUpO1xuXG4gIGNvbnN0IGVuZ2xpc2ggPSBtYWtlRGVwcyhcbiAgICBtYWtlU3RvcmUoeyBjdXN0b21lcjogeyBhZGRyZXNzOiBcImFAZXhhbXBsZS5jb21cIiwgbGFuZ3VhZ2U6IFwiZW5cIiB9IH0pLFxuICApO1xuICBhd2FpdCBkZWxpdmVyRW1haWwobWFrZU5vdGlmaWNhdGlvbigpLCBlbmdsaXNoLCBGVU5DVElPTl9VUkwpO1xuICBhc3NlcnRFcXVhbHMoZW5nbGlzaC5zZW50WzBdLnN1YmplY3QsIFwiT3JkZXIgdXBkYXRlZFwiKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIG1pc3NpbmcgdHJhbnNsYXRpb24gZmFsbHMgYmFjayB0byB0aGUgb3RoZXIgbGFuZ3VhZ2VcIiwgKCkgPT4ge1xuICBjb25zdCBjb250ZW50ID0gZW1haWxDb250ZW50T2YoXG4gICAgbWFrZU5vdGlmaWNhdGlvbih7IHRpdGxlQXI6IFwiXCIsIGJvZHlBcjogXCJcIiB9KSxcbiAgICBcImFyXCIsXG4gICk7XG4gIGFzc2VydEVxdWFscyhjb250ZW50LnN1YmplY3QsIFwiT3JkZXIgdXBkYXRlZFwiKTtcbiAgYXNzZXJ0RXF1YWxzKGNvbnRlbnQuYm9keSwgXCJZb3VyIG9yZGVyIHN0YXR1cyBpcyBub3c6IHJlYWR5XCIpO1xufSk7XG5cbkRlbm8udGVzdChcInRoZSBwaWN0dXJlIGlzIHNob3duIG9ubHkgd2hlbiBpdCBpcyBhIHB1YmxpYyBvYmplY3Qgb2YgdGhpcyBwcm9qZWN0XCIsICgpID0+IHtcbiAgY29uc3Qgd2l0aEltYWdlID0gZW1haWxIdG1sT2YoXG4gICAgbWFrZU5vdGlmaWNhdGlvbih7IGltYWdlVXJsOiBQVUJMSUNfSU1BR0UgfSksXG4gICAgXCJlblwiLFxuICAgIFwiaHR0cHM6Ly9wcm9qZWN0LnN1cGFiYXNlLmNvL2Z1bmN0aW9ucy92MS9zZW5kLWVtYWlsL3Vuc3Vic2NyaWJlXCIsXG4gICk7XG4gIGFzc2VydEVxdWFscyh3aXRoSW1hZ2UuaW5jbHVkZXMoYDxpbWcgc3JjPVwiJHtQVUJMSUNfSU1BR0V9XCJgKSwgdHJ1ZSk7XG5cbiAgY29uc3QgdGV4dE9ubHkgPSBlbWFpbEh0bWxPZihtYWtlTm90aWZpY2F0aW9uKCksIFwiZW5cIiwgXCJodHRwczovL3gveVwiKTtcbiAgYXNzZXJ0RXF1YWxzKHRleHRPbmx5LmluY2x1ZGVzKFwiPGltZ1wiKSwgZmFsc2UpO1xuXG4gIGNvbnN0IHBhcnNlZCA9IHBhcnNlRW1haWxOb3RpZmljYXRpb24oXG4gICAge1xuICAgICAgbm90aWZpY2F0aW9uX2lkOiBOT1RJRklDQVRJT05fSUQsXG4gICAgICB1c2VyX2lkOiBVU0VSX0lELFxuICAgICAgdHlwZTogXCJwcm9tb1wiLFxuICAgICAgcGF5bG9hZDogeyBpbWFnZV91cmw6IFwiaHR0cHM6Ly9ldmlsLmV4YW1wbGUuY29tL29mZmVyLmpwZ1wiIH0sXG4gICAgfSxcbiAgICBTVE9SQUdFX0hPU1QsXG4gICk7XG4gIGFzc2VydEVxdWFscyhwYXJzZWQ/LmltYWdlVXJsLCBudWxsKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ0ZXh0IHdyaXR0ZW4gYnkgYW4gYWRtaW4gY2Fubm90IG9wZW4gYSB0YWcgaW4gdGhlIG1haWxcIiwgKCkgPT4ge1xuICBjb25zdCBodG1sID0gZW1haWxIdG1sT2YoXG4gICAgbWFrZU5vdGlmaWNhdGlvbih7XG4gICAgICB0aXRsZUVuOiBgPC9oMT48c2NyaXB0PmFsZXJ0KDEpPC9zY3JpcHQ+YCxcbiAgICAgIGJvZHlFbjogYGFcImJgLFxuICAgIH0pLFxuICAgIFwiZW5cIixcbiAgICBcImh0dHBzOi8vcHJvamVjdC5zdXBhYmFzZS5jby9mdW5jdGlvbnMvdjEvc2VuZC1lbWFpbC91bnN1YnNjcmliZVwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoaHRtbC5pbmNsdWRlcyhcIjxzY3JpcHQ+XCIpLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhodG1sLmluY2x1ZGVzKFwiJmx0O3NjcmlwdCZndDtcIiksIHRydWUpO1xuICBhc3NlcnRFcXVhbHMoaHRtbC5pbmNsdWRlcyhcImEmcXVvdDtiXCIpLCB0cnVlKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ0aGUgQXJhYmljIG1haWwgaXMgd3JpdHRlbiByaWdodCB0byBsZWZ0IGFuZCB0aGUgRW5nbGlzaCBvbmUgbGVmdCB0byByaWdodFwiLCAoKSA9PiB7XG4gIGNvbnN0IHVybCA9IFwiaHR0cHM6Ly9wcm9qZWN0LnN1cGFiYXNlLmNvL2Z1bmN0aW9ucy92MS9zZW5kLWVtYWlsL3Vuc3Vic2NyaWJlXCI7XG4gIGFzc2VydEVxdWFscyhcbiAgICBlbWFpbEh0bWxPZihtYWtlTm90aWZpY2F0aW9uKCksIFwiYXJcIiwgdXJsKS5pbmNsdWRlcygnZGlyPVwicnRsXCInKSxcbiAgICB0cnVlLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgZW1haWxIdG1sT2YobWFrZU5vdGlmaWNhdGlvbigpLCBcImVuXCIsIHVybCkuaW5jbHVkZXMoJ2Rpcj1cImx0clwiJyksXG4gICAgdHJ1ZSxcbiAgKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJvbmUtY2xpY2sgdW5zdWJzY3JpYmUgcmlkZXMgaW4gdGhlIGhlYWRlcnMgYW5kIG1hdGNoZXMgdGhlIGxpbmsgaW4gdGhlIGJvZHlcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSgpO1xuICBjb25zdCBkZXBzID0gbWFrZURlcHMoc3RvcmUpO1xuICBhd2FpdCBkZWxpdmVyRW1haWwobWFrZU5vdGlmaWNhdGlvbigpLCBkZXBzLCBGVU5DVElPTl9VUkwpO1xuICBjb25zdCBlbWFpbCA9IGRlcHMuc2VudFswXTtcbiAgY29uc3QgdG9rZW4gPSBhd2FpdCB1bnN1YnNjcmliZVRva2VuRm9yKFVTRVJfSUQsIFwid2ViaG9vay1zZWNyZXRcIik7XG4gIGNvbnN0IGV4cGVjdGVkID0gdW5zdWJzY3JpYmVVcmxPZihGVU5DVElPTl9VUkwsIFVTRVJfSUQsIHRva2VuKTtcbiAgYXNzZXJ0RXF1YWxzKGVtYWlsLmhlYWRlcnM/LltcIkxpc3QtVW5zdWJzY3JpYmVcIl0sIGA8JHtleHBlY3RlZH0+YCk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBlbWFpbC5oZWFkZXJzPy5bXCJMaXN0LVVuc3Vic2NyaWJlLVBvc3RcIl0sXG4gICAgXCJMaXN0LVVuc3Vic2NyaWJlPU9uZS1DbGlja1wiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoZW1haWwuaHRtbC5pbmNsdWRlcyhleHBlY3RlZC5yZXBsYWNlKC8mL2csIFwiJmFtcDtcIikpLCB0cnVlKTtcbiAgYXNzZXJ0RXF1YWxzKGVtYWlsLnRleHQuaW5jbHVkZXMoZXhwZWN0ZWQpLCB0cnVlKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhbiB1bmNvbmZpZ3VyZWQgcHJvdmlkZXIgaXMgYSByZWNvcmRlZCBmYWlsdXJlLCBub3QgYSBjcmFzaFwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHN0b3JlID0gbWFrZVN0b3JlKCk7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGRlbGl2ZXJFbWFpbChcbiAgICBtYWtlTm90aWZpY2F0aW9uKCksXG4gICAgbWFrZURlcHMoc3RvcmUsIHsgZW52OiB7IEJSRVZPX0FQSV9LRVk6IFwiXCIsIEVNQUlMX0ZST006IFwiXCIgfSB9KSxcbiAgICBGVU5DVElPTl9VUkwsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQucmVhc29uLCBcImVtYWlsX25vdF9jb25maWd1cmVkXCIpO1xuICBhc3NlcnRFcXVhbHMoc3RvcmUuZGVsaXZlcmllc1swXT8uc3RhdHVzLCBcImZhaWxlZFwiKTtcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXNbMF0/LmVycm9yLCBcImVtYWlsX25vdF9jb25maWd1cmVkXCIpO1xufSk7XG5cbkRlbm8udGVzdChcImEgcHJvdmlkZXIgcmVmdXNhbCBpcyBzdG9yZWQgd2l0aCBpdHMgcmVhc29uXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3Qgc3RvcmUgPSBtYWtlU3RvcmUoKTtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVsaXZlckVtYWlsKFxuICAgIG1ha2VOb3RpZmljYXRpb24oKSxcbiAgICBtYWtlRGVwcyhzdG9yZSwge1xuICAgICAgc2VuZDogKCkgPT5cbiAgICAgICAgUHJvbWlzZS5yZXNvbHZlKHsgb2s6IGZhbHNlLCBlcnJvcjogXCJicmV2byA0MjI6IGludmFsaWQgc2VuZGVyXCIgfSksXG4gICAgfSksXG4gICAgRlVOQ1RJT05fVVJMLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LmZhaWxlZCwgMSk7XG4gIGFzc2VydEVxdWFscyhzdG9yZS5kZWxpdmVyaWVzWzBdPy5zdGF0dXMsIFwiZmFpbGVkXCIpO1xuICBhc3NlcnRFcXVhbHMoc3RvcmUuZGVsaXZlcmllc1swXT8uZXJyb3IsIFwiYnJldm8gNDIyOiBpbnZhbGlkIHNlbmRlclwiKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ0aGUgcmVxdWVzdCByb3V0ZSBjaGVja3MgdGhlIHNoYXJlZCBzZWNyZXRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSgpO1xuICBjb25zdCBkZXBzID0gbWFrZURlcHMoc3RvcmUsIHsgZW52OiB7fSB9KTtcbiAgY29uc3QgYm9keSA9IEpTT04uc3RyaW5naWZ5KHtcbiAgICBub3RpZmljYXRpb25faWQ6IE5PVElGSUNBVElPTl9JRCxcbiAgICB1c2VyX2lkOiBVU0VSX0lELFxuICAgIHR5cGU6IFwicHJvbW9cIixcbiAgICBwYXlsb2FkOiB7fSxcbiAgfSk7XG5cbiAgY29uc3Qgbm9IZWFkZXIgPSBhd2FpdCBoYW5kbGVFbWFpbFJlcXVlc3QoXG4gICAgbmV3IFJlcXVlc3QoRlVOQ1RJT05fVVJMLCB7XG4gICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgYm9keSxcbiAgICAgIGhlYWRlcnM6IHsgXCJDb250ZW50LVR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIgfSxcbiAgICB9KSxcbiAgICBkZXBzLFxuICApO1xuICBhc3NlcnRFcXVhbHMobm9IZWFkZXIuc3RhdHVzLCA0MDEpO1xuXG4gIGNvbnN0IHdyb25nID0gYXdhaXQgaGFuZGxlRW1haWxSZXF1ZXN0KFxuICAgIG5ldyBSZXF1ZXN0KEZVTkNUSU9OX1VSTCwge1xuICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgIGJvZHksXG4gICAgICBoZWFkZXJzOiB7XG4gICAgICAgIFwiQ29udGVudC1UeXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiLFxuICAgICAgICBcIngtZW1haWwtc2VjcmV0XCI6IFwiZ3Vlc3NcIixcbiAgICAgIH0sXG4gICAgfSksXG4gICAgZGVwcyxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHdyb25nLnN0YXR1cywgNDAxKTtcblxuICBjb25zdCBhY2NlcHRlZCA9IGF3YWl0IGhhbmRsZUVtYWlsUmVxdWVzdChcbiAgICBuZXcgUmVxdWVzdChGVU5DVElPTl9VUkwsIHtcbiAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICBib2R5LFxuICAgICAgaGVhZGVyczoge1xuICAgICAgICBcIkNvbnRlbnQtVHlwZVwiOiBcImFwcGxpY2F0aW9uL2pzb25cIixcbiAgICAgICAgXCJ4LWVtYWlsLXNlY3JldFwiOiBcIndlYmhvb2stc2VjcmV0XCIsXG4gICAgICB9LFxuICAgIH0pLFxuICAgIGRlcHMsXG4gICk7XG4gIGFzc2VydEVxdWFscyhhY2NlcHRlZC5zdGF0dXMsIDIwMCk7XG4gIGFzc2VydEVxdWFscyhkZXBzLnNlbnQubGVuZ3RoLCAxKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIGJvZHkgd2l0aG91dCB0aGUgdHdvIGlkcyBpcyByZWZ1c2VkIGJlZm9yZSBhbnl0aGluZyBpcyByZWFkXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgZGVwcyA9IG1ha2VEZXBzKG1ha2VTdG9yZSgpKTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVFbWFpbFJlcXVlc3QoXG4gICAgbmV3IFJlcXVlc3QoRlVOQ1RJT05fVVJMLCB7XG4gICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoeyB0eXBlOiBcInByb21vXCIgfSksXG4gICAgICBoZWFkZXJzOiB7XG4gICAgICAgIFwiQ29udGVudC1UeXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiLFxuICAgICAgICBcIngtZW1haWwtc2VjcmV0XCI6IFwid2ViaG9vay1zZWNyZXRcIixcbiAgICAgIH0sXG4gICAgfSksXG4gICAgZGVwcyxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNDAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHZhbGlkIHVuc3Vic2NyaWJlIGxpbmsgc3dpdGNoZXMgdGhlIG1haWwgb2ZmIG9uY2VcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSgpO1xuICBjb25zdCB0b2tlbiA9IGF3YWl0IHVuc3Vic2NyaWJlVG9rZW5Gb3IoVVNFUl9JRCwgXCJ3ZWJob29rLXNlY3JldFwiKTtcbiAgY29uc3QgdXJsID0gdW5zdWJzY3JpYmVVcmxPZihGVU5DVElPTl9VUkwsIFVTRVJfSUQsIHRva2VuKTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVVbnN1YnNjcmliZShuZXcgUmVxdWVzdCh1cmwpLCB7XG4gICAgZW52OiAobmFtZSkgPT5cbiAgICAgIG5hbWUgPT09IFwiRU1BSUxfV0VCSE9PS19TRUNSRVRcIiA/IFwid2ViaG9vay1zZWNyZXRcIiA6IHVuZGVmaW5lZCxcbiAgICBzdG9yZSxcbiAgICB1bnN1YnNjcmliZVRva2VuOiB1bnN1YnNjcmliZVRva2VuRm9yLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgMjAwKTtcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRpc2FibGVkLCBbVVNFUl9JRF0pO1xuICBhc3NlcnRFcXVhbHMoKGF3YWl0IHJlc3BvbnNlLnRleHQoKSkuaW5jbHVkZXMoXCLYqtmFINil2YrZgtin2YEg2LHYs9in2KbZhCDYp9mE2KjYsdmK2K9cIiksIHRydWUpO1xufSk7XG5cbkRlbm8udGVzdChcImEgZm9yZ2VkIHVuc3Vic2NyaWJlIGxpbmsgY2hhbmdlcyBub3RoaW5nXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3Qgc3RvcmUgPSBtYWtlU3RvcmUoKTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVVbnN1YnNjcmliZShcbiAgICBuZXcgUmVxdWVzdChcbiAgICAgIGAke0ZVTkNUSU9OX1VSTH0vdW5zdWJzY3JpYmU/dXNlcl9pZD0ke1VTRVJfSUR9JnRva2VuPSR7XCIwXCIucmVwZWF0KDY0KX1gLFxuICAgICksXG4gICAge1xuICAgICAgZW52OiAobmFtZSkgPT5cbiAgICAgICAgbmFtZSA9PT0gXCJFTUFJTF9XRUJIT09LX1NFQ1JFVFwiID8gXCJ3ZWJob29rLXNlY3JldFwiIDogdW5kZWZpbmVkLFxuICAgICAgc3RvcmUsXG4gICAgICB1bnN1YnNjcmliZVRva2VuOiB1bnN1YnNjcmliZVRva2VuRm9yLFxuICAgIH0sXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDQwMCk7XG4gIGFzc2VydEVxdWFscyhzdG9yZS5kaXNhYmxlZCwgW10pO1xufSk7XG5cbkRlbm8udGVzdChcInRoZSB0b2tlbiBvZiBvbmUgY3VzdG9tZXIgZG9lcyBub3Qgb3BlbiB0aGUgbGluayBvZiBhbm90aGVyXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3Qgb3RoZXIgPSBcIjMzMzMzMzMzLTMzMzMtMzMzMy0zMzMzLTMzMzMzMzMzMzMzM1wiO1xuICBjb25zdCB0b2tlbiA9IGF3YWl0IHVuc3Vic2NyaWJlVG9rZW5Gb3Iob3RoZXIsIFwid2ViaG9vay1zZWNyZXRcIik7XG4gIGNvbnN0IHN0b3JlID0gbWFrZVN0b3JlKCk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlVW5zdWJzY3JpYmUoXG4gICAgbmV3IFJlcXVlc3QodW5zdWJzY3JpYmVVcmxPZihGVU5DVElPTl9VUkwsIFVTRVJfSUQsIHRva2VuKSksXG4gICAge1xuICAgICAgZW52OiAobmFtZSkgPT5cbiAgICAgICAgbmFtZSA9PT0gXCJFTUFJTF9XRUJIT09LX1NFQ1JFVFwiID8gXCJ3ZWJob29rLXNlY3JldFwiIDogdW5kZWZpbmVkLFxuICAgICAgc3RvcmUsXG4gICAgICB1bnN1YnNjcmliZVRva2VuOiB1bnN1YnNjcmliZVRva2VuRm9yLFxuICAgIH0sXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDQwMCk7XG4gIGFzc2VydEVxdWFscyhzdG9yZS5kaXNhYmxlZCwgW10pO1xufSk7XG5cbkRlbm8udGVzdChcImEgbWlzc2luZyBzZWNyZXQgcmVmdXNlcyBldmVyeSB1bnN1YnNjcmliZSBjbGlja1wiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHN0b3JlID0gbWFrZVN0b3JlKCk7XG4gIGNvbnN0IHRva2VuID0gYXdhaXQgdW5zdWJzY3JpYmVUb2tlbkZvcihVU0VSX0lELCBcIndlYmhvb2stc2VjcmV0XCIpO1xuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVVuc3Vic2NyaWJlKFxuICAgIG5ldyBSZXF1ZXN0KHVuc3Vic2NyaWJlVXJsT2YoRlVOQ1RJT05fVVJMLCBVU0VSX0lELCB0b2tlbikpLFxuICAgIHtcbiAgICAgIGVudjogKCkgPT4gdW5kZWZpbmVkLFxuICAgICAgc3RvcmUsXG4gICAgICB1bnN1YnNjcmliZVRva2VuOiB1bnN1YnNjcmliZVRva2VuRm9yLFxuICAgIH0sXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDQwMCk7XG4gIGFzc2VydEVxdWFscyhzdG9yZS5kaXNhYmxlZCwgW10pO1xufSk7XG5cbkRlbm8udGVzdChcInRoZSBCcmV2byBwcm92aWRlciBjYWxsIHNlbmRzIG9uZSB0cmFuc2FjdGlvbmFsIGVtYWlsIHdpdGggdGhlIGtleSBpbiBpdHMgQVBJIGhlYWRlclwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGNhbGxzOiB7IHVybDogc3RyaW5nOyBpbml0OiBSZXF1ZXN0SW5pdCB9W10gPSBbXTtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgc2VuZEVtYWlsKFxuICAgIFwiYnJldm9fc2VjcmV0XCIsXG4gICAge1xuICAgICAgZnJvbTogXCJOZXcgQ29mZmVlIDxtYWlsQGV4YW1wbGUuY29tPlwiLFxuICAgICAgdG86IFwiY3VzdG9tZXJAZXhhbXBsZS5jb21cIixcbiAgICAgIHN1YmplY3Q6IFwiT3JkZXIgdXBkYXRlZFwiLFxuICAgICAgdGV4dDogXCJyZWFkeVwiLFxuICAgICAgaHRtbDogXCI8cD5yZWFkeTwvcD5cIixcbiAgICB9LFxuICAgIChpbnB1dCwgaW5pdCkgPT4ge1xuICAgICAgY2FsbHMucHVzaCh7IHVybDogU3RyaW5nKGlucHV0KSwgaW5pdDogaW5pdCA/PyB7fSB9KTtcbiAgICAgIHJldHVybiBQcm9taXNlLnJlc29sdmUoXG4gICAgICAgIG5ldyBSZXNwb25zZShKU09OLnN0cmluZ2lmeSh7IG1lc3NhZ2VJZDogXCJicmV2by1pZFwiIH0pLCB7XG4gICAgICAgICAgc3RhdHVzOiAyMDEsXG4gICAgICAgIH0pLFxuICAgICAgKTtcbiAgICB9LFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LCB7IG9rOiB0cnVlLCBpZDogXCJicmV2by1pZFwiIH0pO1xuICBhc3NlcnRFcXVhbHMoY2FsbHNbMF0udXJsLCBcImh0dHBzOi8vYXBpLmJyZXZvLmNvbS92My9zbXRwL2VtYWlsXCIpO1xuICBjb25zdCBoZWFkZXJzID0gY2FsbHNbMF0uaW5pdC5oZWFkZXJzIGFzIFJlY29yZDxzdHJpbmcsIHN0cmluZz47XG4gIGFzc2VydEVxdWFscyhoZWFkZXJzW1wiYXBpLWtleVwiXSwgXCJicmV2b19zZWNyZXRcIik7XG4gIGNvbnN0IHJlcXVlc3RCb2R5ID0gSlNPTi5wYXJzZShTdHJpbmcoY2FsbHNbMF0uaW5pdC5ib2R5KSk7XG4gIGFzc2VydEVxdWFscyhyZXF1ZXN0Qm9keS5zZW5kZXIsIHtcbiAgICBuYW1lOiBcIk5ldyBDb2ZmZWVcIixcbiAgICBlbWFpbDogXCJtYWlsQGV4YW1wbGUuY29tXCIsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMocmVxdWVzdEJvZHkudG8sIFt7IGVtYWlsOiBcImN1c3RvbWVyQGV4YW1wbGUuY29tXCIgfV0pO1xuICBhc3NlcnRFcXVhbHMocmVxdWVzdEJvZHkudGV4dENvbnRlbnQsIFwicmVhZHlcIik7XG4gIGFzc2VydEVxdWFscyhyZXF1ZXN0Qm9keS5odG1sQ29udGVudCwgXCI8cD5yZWFkeTwvcD5cIik7XG59KTtcblxuRGVuby50ZXN0KFwiYSBwcm92aWRlciBlcnJvciBrZWVwcyBhIHNob3J0IGRlc2NyaXB0aW9uIG9mIGl0cyBvd25cIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBib2R5ID0gSlNPTi5zdHJpbmdpZnkoe1xuICAgIG5hbWU6IFwidmFsaWRhdGlvbl9lcnJvclwiLFxuICAgIG1lc3NhZ2U6IFwidGhlIHNlbmRpbmcgZG9tYWluIGlzIG5vdCB2ZXJpZmllZFwiLFxuICAgIGV4dHJhOiBcInhcIi5yZXBlYXQoNTAwKSxcbiAgfSk7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHNlbmRFbWFpbChcbiAgICBcImJyZXZvX3NlY3JldFwiLFxuICAgIHtcbiAgICAgIGZyb206IFwiYUBleGFtcGxlLmNvbVwiLFxuICAgICAgdG86IFwiYkBleGFtcGxlLmNvbVwiLFxuICAgICAgc3ViamVjdDogXCJzXCIsXG4gICAgICB0ZXh0OiBcInRcIixcbiAgICAgIGh0bWw6IFwiaFwiLFxuICAgIH0sXG4gICAgKCkgPT4gUHJvbWlzZS5yZXNvbHZlKG5ldyBSZXNwb25zZShib2R5LCB7IHN0YXR1czogNDIyIH0pKSxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5vaywgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgcmVzdWx0LmVycm9yLFxuICAgIFwiYnJldm8gNDIyOiB0aGUgc2VuZGluZyBkb21haW4gaXMgbm90IHZlcmlmaWVkXCIsXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwiaW52aXRhdGlvbiByb3V0ZSB1c2VzIGNhbGxlciBKV1QgZm9yIHRoZSBwZXJtaXNzaW9uLWNoZWNrZWQgUlBDIGFuZCBlbWFpbHMgdGhlIGludml0ZSBVUkxcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBjYWxsczogQXJyYXk8XG4gICAgeyB1cmw6IHN0cmluZzsgYXV0aG9yaXphdGlvbjogc3RyaW5nIHwgbnVsbDsgYm9keTogc3RyaW5nIHwgbnVsbCB9XG4gID4gPSBbXTtcbiAgY29uc3Qgc2VudDogQnJldm9FbWFpbFtdID0gW107XG4gIGNvbnN0IHRva2VuID0gXCIzZjZhMmIxZS04YzRkLTRlNWYtOWEwYi0xYzJkM2U0ZjVhNmJcIjtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVJbnZpdGF0aW9uUmVxdWVzdChcbiAgICBuZXcgUmVxdWVzdChcbiAgICAgIFwiaHR0cHM6Ly9wcm9qZWN0LnN1cGFiYXNlLmNvL2Z1bmN0aW9ucy92MS9zZW5kLWVtYWlsL3NlbmQtaW52aXRhdGlvblwiLFxuICAgICAge1xuICAgICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgICBoZWFkZXJzOiB7XG4gICAgICAgICAgQXV0aG9yaXphdGlvbjogXCJCZWFyZXIgY2FsbGVyLWp3dFwiLFxuICAgICAgICAgIFwiQ29udGVudC1UeXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiLFxuICAgICAgICB9LFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgZW1haWw6IFwiY2hlZkBleGFtcGxlLmNvbVwiLFxuICAgICAgICAgIGZ1bGxfbmFtZTogXCJDaGVmIE9uZVwiLFxuICAgICAgICAgIHJvbGVfY29kZTogXCJtYW5hZ2VyXCIsXG4gICAgICAgICAgYnJhbmNoX2lkOiBudWxsLFxuICAgICAgICB9KSxcbiAgICAgIH0sXG4gICAgKSxcbiAgICB7XG4gICAgICBlbnY6IChuYW1lKSA9PlxuICAgICAgICAoe1xuICAgICAgICAgIFNVUEFCQVNFX1VSTDogXCJodHRwczovL3Byb2plY3Quc3VwYWJhc2UuY28vXCIsXG4gICAgICAgICAgU1VQQUJBU0VfUFVCTElTSEFCTEVfS0VZOiBcInB1YmxpYy1rZXlcIixcbiAgICAgICAgICBCUkVWT19BUElfS0VZOiBcImJyZXZvLWtleVwiLFxuICAgICAgICAgIEVNQUlMX0ZST006IFwiTmV3IENvZmZlZSA8bWFpbEBleGFtcGxlLmNvbT5cIixcbiAgICAgICAgICBBRE1JTl9BUFBfVVJMOiBcImh0dHBzOi8vYWRtaW4uZXhhbXBsZS50ZXN0L2FkbWluL1wiLFxuICAgICAgICB9IGFzIFJlY29yZDxzdHJpbmcsIHN0cmluZz4pW25hbWVdLFxuICAgICAgZmV0Y2g6IGFzeW5jIChpbnB1dCwgaW5pdCkgPT4ge1xuICAgICAgICBjb25zdCB1cmwgPSBTdHJpbmcoaW5wdXQpO1xuICAgICAgICBjYWxscy5wdXNoKHtcbiAgICAgICAgICB1cmwsXG4gICAgICAgICAgYXV0aG9yaXphdGlvbjogbmV3IEhlYWRlcnMoaW5pdD8uaGVhZGVycykuZ2V0KFwiQXV0aG9yaXphdGlvblwiKSxcbiAgICAgICAgICBib2R5OiB0eXBlb2YgaW5pdD8uYm9keSA9PT0gXCJzdHJpbmdcIiA/IGluaXQuYm9keSA6IG51bGwsXG4gICAgICAgIH0pO1xuICAgICAgICBpZiAodXJsLmVuZHNXaXRoKFwiL2F1dGgvdjEvdXNlclwiKSkge1xuICAgICAgICAgIHJldHVybiBuZXcgUmVzcG9uc2UoXCJ7fVwiLCB7IHN0YXR1czogMjAwIH0pO1xuICAgICAgICB9XG4gICAgICAgIGlmICh1cmwuZW5kc1dpdGgoXCIvcnBjL2FkbWluX2ludml0ZV9zdGFmZlwiKSkge1xuICAgICAgICAgIHJldHVybiBSZXNwb25zZS5qc29uKHtcbiAgICAgICAgICAgIG9rOiB0cnVlLFxuICAgICAgICAgICAgaW52aXRhdGlvbl9pZDogTk9USUZJQ0FUSU9OX0lELFxuICAgICAgICAgICAgdG9rZW4sXG4gICAgICAgICAgICBlbWFpbDogXCJjaGVmQGV4YW1wbGUuY29tXCIsXG4gICAgICAgICAgICBmdWxsX25hbWU6IFwiQ2hlZiBPbmVcIixcbiAgICAgICAgICAgIGV4cGlyZXNfYXQ6IFwiMjAzMC0wMS0wMVQwMDowMDowMFpcIixcbiAgICAgICAgICB9KTtcbiAgICAgICAgfVxuICAgICAgICB0aHJvdyBuZXcgRXJyb3IoXCJ1bmV4cGVjdGVkIHJlcXVlc3RcIik7XG4gICAgICB9LFxuICAgICAgc2VuZDogYXN5bmMgKF9rZXksIGVtYWlsKSA9PiB7XG4gICAgICAgIHNlbnQucHVzaChlbWFpbCk7XG4gICAgICAgIHJldHVybiB7IG9rOiB0cnVlIH07XG4gICAgICB9LFxuICAgIH0sXG4gICk7XG4gIGNvbnN0IHBheWxvYWQgPSBhd2FpdCByZXNwb25zZS5qc29uKCk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDIwMCk7XG4gIGFzc2VydEVxdWFscyhwYXlsb2FkLm9rLCB0cnVlKTtcbiAgYXNzZXJ0RXF1YWxzKHBheWxvYWQuZW1haWxfc2VudCwgdHJ1ZSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBwYXlsb2FkLmFjY2VwdGFuY2VfdXJsLFxuICAgIGBodHRwczovL2FkbWluLmV4YW1wbGUudGVzdC9hZG1pbi8/aW52aXRlPSR7dG9rZW59YCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKGNhbGxzWzFdLmF1dGhvcml6YXRpb24sIFwiQmVhcmVyIGNhbGxlci1qd3RcIik7XG4gIGFzc2VydEVxdWFscyhcbiAgICBjYWxsc1sxXS5ib2R5LFxuICAgIEpTT04uc3RyaW5naWZ5KHtcbiAgICAgIHBfZW1haWw6IFwiY2hlZkBleGFtcGxlLmNvbVwiLFxuICAgICAgcF9mdWxsX25hbWU6IFwiQ2hlZiBPbmVcIixcbiAgICAgIHBfcm9sZV9jb2RlOiBcIm1hbmFnZXJcIixcbiAgICAgIHBfYnJhbmNoX2lkOiBudWxsLFxuICAgIH0pLFxuICApO1xuICBhc3NlcnRFcXVhbHMoc2VudC5sZW5ndGgsIDEpO1xuICBhc3NlcnRFcXVhbHMoc2VudFswXS50bywgXCJjaGVmQGV4YW1wbGUuY29tXCIpO1xuICBhc3NlcnRFcXVhbHMoc2VudFswXS50ZXh0LmluY2x1ZGVzKHBheWxvYWQuYWNjZXB0YW5jZV91cmwpLCB0cnVlKTtcbiAgYXNzZXJ0RXF1YWxzKHNlbnRbMF0uaHRtbC5pbmNsdWRlcyhwYXlsb2FkLmFjY2VwdGFuY2VfdXJsKSwgdHJ1ZSk7XG59KTtcblxuRGVuby50ZXN0KFwiaW52aXRhdGlvbiByb3V0ZSBuZXZlciBzZW5kcyBtYWlsIGFmdGVyIHRoZSBwZXJtaXNzaW9uLWNoZWNrZWQgUlBDIHJlZnVzZXNcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgc2VuZENvdW50ID0gMDtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVJbnZpdGF0aW9uUmVxdWVzdChcbiAgICBuZXcgUmVxdWVzdChcbiAgICAgIFwiaHR0cHM6Ly9wcm9qZWN0LnN1cGFiYXNlLmNvL2Z1bmN0aW9ucy92MS9zZW5kLWVtYWlsL3NlbmQtaW52aXRhdGlvblwiLFxuICAgICAge1xuICAgICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgICBoZWFkZXJzOiB7XG4gICAgICAgICAgQXV0aG9yaXphdGlvbjogXCJCZWFyZXIgY2FsbGVyLWp3dFwiLFxuICAgICAgICAgIFwiQ29udGVudC1UeXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiLFxuICAgICAgICB9LFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgZW1haWw6IFwiY2hlZkBleGFtcGxlLmNvbVwiLFxuICAgICAgICAgIGZ1bGxfbmFtZTogXCJDaGVmIE9uZVwiLFxuICAgICAgICAgIHJvbGVfY29kZTogXCJtYW5hZ2VyXCIsXG4gICAgICAgICAgYnJhbmNoX2lkOiBudWxsLFxuICAgICAgICB9KSxcbiAgICAgIH0sXG4gICAgKSxcbiAgICB7XG4gICAgICBlbnY6IChuYW1lKSA9PlxuICAgICAgICAoe1xuICAgICAgICAgIFNVUEFCQVNFX1VSTDogXCJodHRwczovL3Byb2plY3Quc3VwYWJhc2UuY29cIixcbiAgICAgICAgICBTVVBBQkFTRV9QVUJMSVNIQUJMRV9LRVk6IFwicHVibGljLWtleVwiLFxuICAgICAgICAgIEJSRVZPX0FQSV9LRVk6IFwiYnJldm8ta2V5XCIsXG4gICAgICAgICAgRU1BSUxfRlJPTTogXCJtYWlsQGV4YW1wbGUuY29tXCIsXG4gICAgICAgICAgQURNSU5fQVBQX1VSTDogXCJodHRwczovL2FkbWluLmV4YW1wbGUudGVzdC9cIixcbiAgICAgICAgfSBhcyBSZWNvcmQ8c3RyaW5nLCBzdHJpbmc+KVtuYW1lXSxcbiAgICAgIGZldGNoOiBhc3luYyAoaW5wdXQpID0+XG4gICAgICAgIFN0cmluZyhpbnB1dCkuZW5kc1dpdGgoXCIvYXV0aC92MS91c2VyXCIpXG4gICAgICAgICAgPyBuZXcgUmVzcG9uc2UoXCJ7fVwiLCB7IHN0YXR1czogMjAwIH0pXG4gICAgICAgICAgOiBSZXNwb25zZS5qc29uKHsgb2s6IGZhbHNlLCByZWFzb246IFwibm90X3lvdXJfYnJhbmNoXCIgfSksXG4gICAgICBzZW5kOiBhc3luYyAoKSA9PiB7XG4gICAgICAgIHNlbmRDb3VudCsrO1xuICAgICAgICByZXR1cm4geyBvazogdHJ1ZSB9O1xuICAgICAgfSxcbiAgICB9LFxuICApO1xuICBhc3NlcnRFcXVhbHMoYXdhaXQgcmVzcG9uc2UuanNvbigpLCB7XG4gICAgb2s6IGZhbHNlLFxuICAgIHJlYXNvbjogXCJub3RfeW91cl9icmFuY2hcIixcbiAgICBpbnZpdGF0aW9uX2lkOiBudWxsLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHNlbmRDb3VudCwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwiaW52aXRhdGlvbiByb3V0ZSBmYWlscyBjbG9zZWQgd2l0aG91dCBhIGNvbmZpZ3VyZWQgSFRUUFMgYXBwIFVSTFwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBmZXRjaENvdW50ID0gMDtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVJbnZpdGF0aW9uUmVxdWVzdChcbiAgICBuZXcgUmVxdWVzdChcbiAgICAgIFwiaHR0cHM6Ly9wcm9qZWN0LnN1cGFiYXNlLmNvL2Z1bmN0aW9ucy92MS9zZW5kLWVtYWlsL3NlbmQtaW52aXRhdGlvblwiLFxuICAgICAge1xuICAgICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgICBoZWFkZXJzOiB7XG4gICAgICAgICAgQXV0aG9yaXphdGlvbjogXCJCZWFyZXIgY2FsbGVyLWp3dFwiLFxuICAgICAgICAgIFwiQ29udGVudC1UeXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiLFxuICAgICAgICB9LFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgZW1haWw6IFwiY2hlZkBleGFtcGxlLmNvbVwiLFxuICAgICAgICAgIGZ1bGxfbmFtZTogXCJDaGVmIE9uZVwiLFxuICAgICAgICAgIHJvbGVfY29kZTogXCJtYW5hZ2VyXCIsXG4gICAgICAgICAgYnJhbmNoX2lkOiBudWxsLFxuICAgICAgICB9KSxcbiAgICAgIH0sXG4gICAgKSxcbiAgICB7XG4gICAgICBlbnY6IChuYW1lKSA9PlxuICAgICAgICAoe1xuICAgICAgICAgIFNVUEFCQVNFX1VSTDogXCJodHRwczovL3Byb2plY3Quc3VwYWJhc2UuY29cIixcbiAgICAgICAgICBTVVBBQkFTRV9QVUJMSVNIQUJMRV9LRVk6IFwicHVibGljLWtleVwiLFxuICAgICAgICAgIEJSRVZPX0FQSV9LRVk6IFwiYnJldm8ta2V5XCIsXG4gICAgICAgICAgRU1BSUxfRlJPTTogXCJtYWlsQGV4YW1wbGUuY29tXCIsXG4gICAgICAgIH0gYXMgUmVjb3JkPHN0cmluZywgc3RyaW5nPilbbmFtZV0sXG4gICAgICBmZXRjaDogYXN5bmMgKCkgPT4ge1xuICAgICAgICBmZXRjaENvdW50Kys7XG4gICAgICAgIHJldHVybiBuZXcgUmVzcG9uc2UoXCJ7fVwiLCB7IHN0YXR1czogMjAwIH0pO1xuICAgICAgfSxcbiAgICAgIHNlbmQ6IGFzeW5jICgpID0+ICh7IG9rOiB0cnVlIH0pLFxuICAgIH0sXG4gICk7XG4gIGFzc2VydEVxdWFscyhhd2FpdCByZXNwb25zZS5qc29uKCksIHtcbiAgICBvazogZmFsc2UsXG4gICAgcmVhc29uOiBcImVtYWlsX25vdF9jb25maWd1cmVkXCIsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoZmV0Y2hDb3VudCwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwiYSBib2R5IHRoYXQgaXMgbm90IGpzb24gc3RpbGwgZ2l2ZXMgYSBib3VuZGVkIHJlYXNvblwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHNlbmRFbWFpbChcbiAgICBcImJyZXZvX3NlY3JldFwiLFxuICAgIHtcbiAgICAgIGZyb206IFwiYUBleGFtcGxlLmNvbVwiLFxuICAgICAgdG86IFwiYkBleGFtcGxlLmNvbVwiLFxuICAgICAgc3ViamVjdDogXCJzXCIsXG4gICAgICB0ZXh0OiBcInRcIixcbiAgICAgIGh0bWw6IFwiaFwiLFxuICAgIH0sXG4gICAgKCkgPT5cbiAgICAgIFByb21pc2UucmVzb2x2ZShcbiAgICAgICAgbmV3IFJlc3BvbnNlKFwiPGh0bWw+NTAyPC9odG1sPlwiLnJlcGVhdCgzMCksIHsgc3RhdHVzOiA1MDIgfSksXG4gICAgICApLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0Lm9rLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuZXJyb3IhLmxlbmd0aCA8PSBcImJyZXZvIDUwMjogXCIubGVuZ3RoICsgMjAwLCB0cnVlKTtcbn0pO1xuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLGdEQUFnRDtBQUNoRCxFQUFFO0FBQ0YseUVBQXlFO0FBQ3pFLDRFQUE0RTtBQUM1RSxZQUFZO0FBQ1osU0FBUyxZQUFZLFFBQVEsOENBQThDO0FBQzNFLFNBQTBCLFNBQVMsUUFBUSxzQkFBc0I7QUFDakUsU0FDRSxZQUFZLEVBQ1osY0FBYyxFQUdkLFdBQVcsRUFJWCxrQkFBa0IsRUFDbEIsdUJBQXVCLEVBQ3ZCLGlCQUFpQixFQUNqQixzQkFBc0IsRUFDdEIsbUJBQW1CLEVBQ25CLGdCQUFnQixRQUNYLGVBQWU7QUFFdEIsTUFBTSxlQUFlO0FBQ3JCLE1BQU0sZUFDSixDQUFDLFFBQVEsRUFBRSxhQUFhLHlFQUF5RSxDQUFDO0FBQ3BHLE1BQU0sVUFBVTtBQUNoQixNQUFNLGtCQUFrQjtBQUN4QixNQUFNLGVBQWU7QUFFckIsU0FBUyxpQkFDUCxZQUF3QyxDQUFDLENBQUM7RUFFMUMsT0FBTztJQUNMLGdCQUFnQjtJQUNoQixRQUFRO0lBQ1IsTUFBTTtJQUNOLFNBQVM7SUFDVCxTQUFTO0lBQ1QsUUFBUTtJQUNSLFFBQVE7SUFDUixVQUFVO0lBQ1YsR0FBRyxTQUFTO0VBQ2Q7QUFDRjtBQVNBLFNBQVMsVUFDUCxZQUdLLENBQUMsQ0FBQztFQUVQLE1BQU0sUUFBbUI7SUFDdkIsVUFBVSxVQUFVLFFBQVEsS0FBSyxZQUM3QjtNQUFFLFNBQVM7TUFBd0IsVUFBVTtJQUFLLElBQ2xELFVBQVUsUUFBUSxJQUFJO0lBQzFCLGFBQWEsaUJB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
// denoCacheMetadata=14274402608013628967,8443204539982910047