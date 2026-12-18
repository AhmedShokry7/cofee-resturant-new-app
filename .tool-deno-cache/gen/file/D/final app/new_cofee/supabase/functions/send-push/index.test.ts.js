// supabase/functions/send-push/index.test.ts
//
// The delivery rules of the Edge Function, tested without a database and
// without sending anything: the store and the sender are injected.
import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { deliver, destinationOf, handleRequest, parseNotification, pushImageUrlOf, storageHostOf } from "./handler.ts";
/// The host of this project's storage, the only place a push picture may come
/// from.
const STORAGE_HOST = "project.supabase.co";
const PUBLIC_IMAGE = `https://${STORAGE_HOST}/storage/v1/object/public/product-images/products/notifications/offer.jpg`;
function makeNotification(overrides = {}) {
  return {
    notificationId: "11111111-1111-1111-1111-111111111111",
    userId: "22222222-2222-2222-2222-222222222222",
    type: "order_status",
    titleAr: "تحديث حالة الطلب",
    titleEn: "Order updated",
    bodyAr: "حالة طلبك الآن: جاهز",
    bodyEn: "Your order status is now: ready",
    relatedEntityType: "order",
    relatedEntityId: "33333333-3333-3333-3333-333333333333",
    imageUrl: null,
    destination: null,
    ...overrides
  };
}
function makeStore(overrides = {}) {
  const deliveries = [];
  const deletedTokens = [];
  const store = {
    deliveries,
    deletedTokens,
    preferences: overrides.preferences === undefined ? {
      pushEnabled: true,
      orderStatus: true,
      promo: true,
      loyalty: true,
      system: true
    } : overrides.preferences,
    tokens: overrides.tokens ?? [
      {
        token: "device-token-1",
        platform: "android",
        locale: "ar"
      }
    ],
    async readPreferences () {
      return store.preferences;
    },
    async readTokens () {
      return store.tokens;
    },
    async recordDelivery (delivery) {
      deliveries.push(delivery);
    },
    async deleteToken (token) {
      deletedTokens.push(token);
    },
    async readMarketingConsent () {
      return {
        status: "granted"
      };
    },
    async readMarketingRecipient () {
      return null;
    }
  };
  return store;
}
function makeDeps(store, send) {
  return {
    env: (name)=>name === "PUSH_WEBHOOK_SECRET" ? "secret" : name === "SUPABASE_URL" ? `https://${STORAGE_HOST}` : name === "FIREBASE_SERVICE_ACCOUNT" ? JSON.stringify({
        project_id: "project",
        client_email: "sa@project.iam.gserviceaccount.com",
        private_key: "-----BEGIN PRIVATE KEY-----\nx\n-----END PRIVATE KEY-----"
      }) : undefined,
    fetch: fetch,
    store,
    send: send ?? (async ()=>({
        ok: true,
        messageId: "message-1"
      })),
    accessToken: async ()=>"access-token"
  };
}
Deno.test("parseNotification reads the body of the trigger", ()=>{
  const parsed = parseNotification({
    notification_id: "a",
    user_id: "b",
    type: "promo",
    title_ar: "ar",
    title_en: "en"
  });
  assertEquals(parsed?.notificationId, "a");
  assertEquals(parsed?.userId, "b");
  assertEquals(parsed?.type, "promo");
});
Deno.test("a campaign picture and screen come out of the payload", ()=>{
  const parsed = parseNotification({
    notification_id: "a",
    user_id: "b",
    type: "promo",
    payload: {
      image_url: PUBLIC_IMAGE,
      destination: "offers"
    }
  }, STORAGE_HOST);
  assertEquals(parsed?.imageUrl, PUBLIC_IMAGE);
  assertEquals(parsed?.destination, "offers");
});
Deno.test("a payload without a picture keeps the message plain", ()=>{
  const parsed = parseNotification({
    notification_id: "a",
    user_id: "b",
    payload: {}
  }, STORAGE_HOST);
  assertEquals(parsed?.imageUrl, null);
  assertEquals(parsed?.destination, null);
});
Deno.test("parseNotification rejects a body without ids", ()=>{
  assertEquals(parseNotification({}), null);
  assertEquals(parseNotification(null), null);
});
Deno.test("a request without the secret is refused", async ()=>{
  const store = makeStore();
  const response = await handleRequest(new Request("http://localhost/send-push", {
    method: "POST",
    body: "{}"
  }), makeDeps(store));
  assertEquals(response.status, 401);
});
Deno.test("only POST is accepted", async ()=>{
  const store = makeStore();
  const response = await handleRequest(new Request("http://localhost/send-push", {
    method: "GET"
  }), makeDeps(store));
  assertEquals(response.status, 405);
});
Deno.test("a customer who switched push off gets a skipped log row", async ()=>{
  // The row is the decision: a device is registered, yet push stays off.
  const store = makeStore({
    preferences: {
      pushEnabled: false,
      orderStatus: true,
      promo: true,
      loyalty: true,
      system: true
    }
  });
  const result = await deliver(makeNotification(), makeDeps(store));
  assertEquals(result.skipped, true);
  assertEquals(result.reason, "push_disabled");
  assertEquals(store.deliveries.length, 1);
  assertEquals(store.deliveries[0].status, "skipped");
  assertEquals(store.deliveries[0].error, "push_disabled");
});
Deno.test("a device that never saw the switches is delivered to", async ()=>{
  // The app only registers a token once the operating system allowed
  // notifications, so a customer with a token and no preference row has
  // already opted in by the only means available to them.
  const store = makeStore({
    preferences: null
  });
  const result = await deliver(makeNotification(), makeDeps(store));
  assertEquals(result.skipped, false);
  assertEquals(result.sent, 1);
  assertEquals(store.deliveries[0].status, "sent");
});
Deno.test("a switched off type is not delivered and says so", async ()=>{
  const store = makeStore({
    preferences: {
      pushEnabled: true,
      orderStatus: false,
      promo: true,
      loyalty: true,
      system: true
    }
  });
  const result = await deliver(makeNotification(), makeDeps(store));
  assertEquals(result.skipped, true);
  assertEquals(result.reason, "type_disabled");
  assertEquals(store.deliveries[0].status, "skipped");
  assertEquals(store.deliveries[0].error, "type_disabled");
});
Deno.test("a skip is logged on every device of the customer", async ()=>{
  const store = makeStore({
    preferences: {
      pushEnabled: true,
      orderStatus: true,
      promo: false,
      loyalty: true,
      system: true
    },
    tokens: [
      {
        token: "a",
        platform: "android",
        locale: "ar"
      },
      {
        token: "b",
        platform: "ios",
        locale: "en"
      }
    ]
  });
  const result = await deliver(makeNotification({
    type: "promo"
  }), makeDeps(store));
  assertEquals(result.reason, "type_disabled");
  assertEquals(store.deliveries.map((row)=>row.platform), [
    "android",
    "ios"
  ]);
});
Deno.test("promo without explicit marketing consent is skipped", async ()=>{
  const store = makeStore();
  store.readMarketingConsent = async ()=>({
      status: "missing"
    });
  const result = await deliver(makeNotification({
    type: "promo"
  }), makeDeps(store));
  assertEquals(result.skipped, true);
  assertEquals(result.reason, "marketing_consent_required");
  assertEquals(store.deliveries[0].status, "skipped");
  assertEquals(store.deliveries[0].error, "marketing_consent_required");
});
Deno.test("promo with revoked consent is skipped", async ()=>{
  const store = makeStore();
  store.readMarketingConsent = async ()=>({
      status: "revoked"
    });
  const result = await deliver(makeNotification({
    type: "promo"
  }), makeDeps(store));
  assertEquals(result.skipped, true);
  assertEquals(result.reason, "marketing_consent_revoked");
});
Deno.test("notification targeted to another channel is not sent by push", async ()=>{
  const store = makeStore();
  store.readMarketingRecipient = async ()=>({
      channel: "email",
      purpose: "promotions"
    });
  const result = await deliver(makeNotification({
    type: "promo"
  }), makeDeps(store));
  assertEquals(result.reason, "channel_not_targeted");
  assertEquals(store.deliveries[0].error, "channel_not_targeted");
});
Deno.test("a customer without a device gets a skipped log row", async ()=>{
  const store = makeStore({
    tokens: []
  });
  const result = await deliver(makeNotification(), makeDeps(store));
  assertEquals(result.skipped, true);
  assertEquals(result.reason, "no_device_token");
  assertEquals(store.deliveries.length, 1);
  assertEquals(store.deliveries[0].status, "skipped");
});
Deno.test("no device and no row is the missing device, not a decision", async ()=>{
  const store = makeStore({
    preferences: null,
    tokens: []
  });
  const result = await deliver(makeNotification(), makeDeps(store));
  assertEquals(result.reason, "no_device_token");
});
Deno.test("the message is written in the language of the device", async ()=>{
  const store = makeStore();
  let sentTitle = "";
  let sentBody = "";
  const deps = makeDeps(store, async (_token, _project, _device, message)=>{
    sentTitle = message.title;
    sentBody = message.body;
    return {
      ok: true,
      messageId: "message-1"
    };
  });
  const result = await deliver(makeNotification(), deps);
  assertEquals(result.sent, 1);
  assertEquals(sentTitle, "تحديث حالة الطلب");
  assertEquals(sentBody, "حالة طلبك الآن: جاهز");
  assertEquals(store.deliveries[0].status, "sent");
  assertEquals(store.deliveries[0].providerMessageId, "message-1");
});
Deno.test("an english device gets the english text", async ()=>{
  const store = makeStore({
    tokens: [
      {
        token: "device-token-1",
        platform: "android",
        locale: "en"
      }
    ]
  });
  let sentTitle = "";
  const deps = makeDeps(store, async (_token, _project, _device, message)=>{
    sentTitle = message.title;
    return {
      ok: true
    };
  });
  await deliver(makeNotification(), deps);
  assertEquals(sentTitle, "Order updated");
});
Deno.test("a dead token is removed instead of retried", async ()=>{
  const store = makeStore();
  const deps = makeDeps(store, async ()=>({
      ok: false,
      invalidToken: true,
      error: "FCM 404: UNREGISTERED"
    }));
  const result = await deliver(makeNotification(), deps);
  assertEquals(result.failed, 1);
  assertEquals(store.deletedTokens, [
    "device-token-1"
  ]);
  assertEquals(store.deliveries[0].status, "invalid_token");
});
Deno.test("one broken device does not stop the others", async ()=>{
  const store = makeStore({
    tokens: [
      {
        token: "broken",
        platform: "android",
        locale: "en"
      },
      {
        token: "working",
        platform: "android",
        locale: "en"
      }
    ]
  });
  const deps = makeDeps(store, async (_token, _project, device)=>device === "broken" ? {
      ok: false,
      error: "FCM 500"
    } : {
      ok: true,
      messageId: "message-2"
    });
  const result = await deliver(makeNotification(), deps);
  assertEquals(result.sent, 1);
  assertEquals(result.failed, 1);
  assertEquals(store.deliveries.length, 2);
});
Deno.test("a missing service account is reported, not hidden", async ()=>{
  const store = makeStore();
  const deps = makeDeps(store);
  const result = await deliver(makeNotification(), {
    ...deps,
    env: (name)=>name === "PUSH_WEBHOOK_SECRET" ? "secret" : undefined
  });
  assertEquals(result.failed, 1);
  assertEquals(result.reason, "service_account_not_configured");
  assertEquals(store.deliveries[0].error, "service_account_not_configured");
});
Deno.test("the host of the project storage is read from its url", ()=>{
  assertEquals(storageHostOf(`https://${STORAGE_HOST}`), STORAGE_HOST);
  assertEquals(storageHostOf(`https://${STORAGE_HOST}/`), STORAGE_HOST);
  assertEquals(storageHostOf("not a url"), null);
  assertEquals(storageHostOf(undefined), null);
});
Deno.test("only an anonymously readable picture of this project is kept", ()=>{
  assertEquals(pushImageUrlOf(PUBLIC_IMAGE, STORAGE_HOST), PUBLIC_IMAGE);
  // Another host: the admin would be handing out a link to somebody else's
  // file, and the phone would fetch it from there.
  assertEquals(pushImageUrlOf(`https://elsewhere.example/storage/v1/object/public/product-images/a.jpg`, STORAGE_HOST), null);
  // A private bucket: the phone has no credential, so the banner would fail.
  assertEquals(pushImageUrlOf(`https://${STORAGE_HOST}/storage/v1/object/public/avatars/a.jpg`, STORAGE_HOST), null);
  // A signed url carries its own token in the query and dies in an hour.
  assertEquals(pushImageUrlOf(`https://${STORAGE_HOST}/storage/v1/object/sign/avatars/a.jpg?token=abc`, STORAGE_HOST), null);
  // Credentials in the url are a secret in the payload.
  assertEquals(pushImageUrlOf(`https://user:pass@${STORAGE_HOST}/storage/v1/object/public/product-images/a.jpg`, STORAGE_HOST), null);
  assertEquals(pushImageUrlOf(`http://${STORAGE_HOST}/storage/v1/object/public/product-images/a.jpg`, STORAGE_HOST), null);
  assertEquals(pushImageUrlOf("", STORAGE_HOST), null);
  assertEquals(pushImageUrlOf(undefined, STORAGE_HOST), null);
  assertEquals(pushImageUrlOf({
    url: PUBLIC_IMAGE
  }, STORAGE_HOST), null);
  // Without a known host nothing is trusted.
  assertEquals(pushImageUrlOf(PUBLIC_IMAGE, null), null);
});
Deno.test("a screen code is kept only when it cannot be a path", ()=>{
  assertEquals(destinationOf("offers"), "offers");
  assertEquals(destinationOf("  Loyalty  "), "loyalty");
  assertEquals(destinationOf("/orders"), null);
  assertEquals(destinationOf("orders?id=1"), null);
  assertEquals(destinationOf("a".repeat(65)), null);
  assertEquals(destinationOf(null), null);
});
Deno.test("the picture and the screen travel in the message", async ()=>{
  const store = makeStore();
  const sentMessages = [];
  const deps = makeDeps(store, async (_token, _project, _device, message)=>{
    sentMessages.push(message);
    return {
      ok: true,
      messageId: "message-1"
    };
  });
  const result = await deliver(makeNotification({
    type: "promo",
    imageUrl: PUBLIC_IMAGE,
    destination: "offers"
  }), deps);
  assertEquals(result.sent, 1);
  assertEquals(sentMessages.length, 1);
  assertEquals(sentMessages[0].imageUrl, PUBLIC_IMAGE);
  assertEquals(sentMessages[0].data.image_url, PUBLIC_IMAGE);
  assertEquals(sentMessages[0].data.destination, "offers");
});
Deno.test("a plain message sends no picture keys at all", async ()=>{
  const store = makeStore();
  const sentMessages = [];
  const deps = makeDeps(store, async (_token, _project, _device, message)=>{
    sentMessages.push(message);
    return {
      ok: true
    };
  });
  await deliver(makeNotification(), deps);
  assertEquals(sentMessages.length, 1);
  assertEquals(sentMessages[0].imageUrl, null);
  assertEquals("image_url" in sentMessages[0].data, false);
  assertEquals("destination" in sentMessages[0].data, false);
});
Deno.test("a request whose payload carries a foreign picture is delivered as text", async ()=>{
  const store = makeStore();
  const response = await handleRequest(new Request("http://localhost/send-push", {
    method: "POST",
    headers: {
      "x-push-secret": "secret",
      "Content-Type": "application/json"
    },
    body: JSON.stringify({
      notification_id: "a",
      user_id: "b",
      type: "promo",
      title_ar: "ar",
      body_ar: "body",
      payload: {
        image_url: "https://elsewhere.example/a.jpg"
      }
    })
  }), {
    ...makeDeps(store),
    store
  });
  assertEquals(response.status, 200);
  // The notification is still delivered: a bad picture is a cosmetic loss,
  // not a reason to leave the customer without the message.
  assertEquals(store.deliveries[0].status, "sent");
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9zZW5kLXB1c2gvaW5kZXgudGVzdC50cyJdLCJzb3VyY2VzQ29udGVudCI6WyIvLyBzdXBhYmFzZS9mdW5jdGlvbnMvc2VuZC1wdXNoL2luZGV4LnRlc3QudHNcclxuLy9cclxuLy8gVGhlIGRlbGl2ZXJ5IHJ1bGVzIG9mIHRoZSBFZGdlIEZ1bmN0aW9uLCB0ZXN0ZWQgd2l0aG91dCBhIGRhdGFiYXNlIGFuZFxyXG4vLyB3aXRob3V0IHNlbmRpbmcgYW55dGhpbmc6IHRoZSBzdG9yZSBhbmQgdGhlIHNlbmRlciBhcmUgaW5qZWN0ZWQuXHJcbmltcG9ydCB7IGFzc2VydEVxdWFscyB9IGZyb20gXCJodHRwczovL2Rlbm8ubGFuZC9zdGRAMC4yMjQuMC9hc3NlcnQvbW9kLnRzXCI7XHJcbmltcG9ydCB0eXBlIHsgRmNtTWVzc2FnZSB9IGZyb20gXCIuLi9fc2hhcmVkL2ZjbS50c1wiO1xyXG5pbXBvcnQge1xyXG4gIGRlbGl2ZXIsXHJcbiAgZGVzdGluYXRpb25PZixcclxuICBoYW5kbGVSZXF1ZXN0LFxyXG4gIHBhcnNlTm90aWZpY2F0aW9uLFxyXG4gIHB1c2hJbWFnZVVybE9mLFxyXG4gIHN0b3JhZ2VIb3N0T2YsXHJcbiAgdHlwZSBEZWxpdmVyeVJlY29yZCxcclxuICB0eXBlIERldmljZVRva2VuLFxyXG4gIHR5cGUgUHVzaERlcHMsXHJcbiAgdHlwZSBQdXNoTm90aWZpY2F0aW9uLFxyXG4gIHR5cGUgUHVzaFByZWZlcmVuY2VzLFxyXG4gIHR5cGUgUHVzaFN0b3JlLFxyXG59IGZyb20gXCIuL2hhbmRsZXIudHNcIjtcclxuXHJcbi8vLyBUaGUgaG9zdCBvZiB0aGlzIHByb2plY3QncyBzdG9yYWdlLCB0aGUgb25seSBwbGFjZSBhIHB1c2ggcGljdHVyZSBtYXkgY29tZVxyXG4vLy8gZnJvbS5cclxuY29uc3QgU1RPUkFHRV9IT1NUID0gXCJwcm9qZWN0LnN1cGFiYXNlLmNvXCI7XHJcblxyXG5jb25zdCBQVUJMSUNfSU1BR0UgPVxyXG4gIGBodHRwczovLyR7U1RPUkFHRV9IT1NUfS9zdG9yYWdlL3YxL29iamVjdC9wdWJsaWMvcHJvZHVjdC1pbWFnZXMvcHJvZHVjdHMvbm90aWZpY2F0aW9ucy9vZmZlci5qcGdgO1xyXG5cclxuZnVuY3Rpb24gbWFrZU5vdGlmaWNhdGlvbihcclxuICBvdmVycmlkZXM6IFBhcnRpYWw8UHVzaE5vdGlmaWNhdGlvbj4gPSB7fSxcclxuKTogUHVzaE5vdGlmaWNhdGlvbiB7XHJcbiAgcmV0dXJuIHtcclxuICAgIG5vdGlmaWNhdGlvbklkOiBcIjExMTExMTExLTExMTEtMTExMS0xMTExLTExMTExMTExMTExMVwiLFxyXG4gICAgdXNlcklkOiBcIjIyMjIyMjIyLTIyMjItMjIyMi0yMjIyLTIyMjIyMjIyMjIyMlwiLFxyXG4gICAgdHlwZTogXCJvcmRlcl9zdGF0dXNcIixcclxuICAgIHRpdGxlQXI6IFwi2KrYrdiv2YrYqyDYrdin2YTYqSDYp9mE2LfZhNioXCIsXHJcbiAgICB0aXRsZUVuOiBcIk9yZGVyIHVwZGF0ZWRcIixcclxuICAgIGJvZHlBcjogXCLYrdin2YTYqSDYt9mE2KjZgyDYp9mE2KLZhjog2KzYp9mH2LJcIixcclxuICAgIGJvZHlFbjogXCJZb3VyIG9yZGVyIHN0YXR1cyBpcyBub3c6IHJlYWR5XCIsXHJcbiAgICByZWxhdGVkRW50aXR5VHlwZTogXCJvcmRlclwiLFxyXG4gICAgcmVsYXRlZEVudGl0eUlkOiBcIjMzMzMzMzMzLTMzMzMtMzMzMy0zMzMzLTMzMzMzMzMzMzMzM1wiLFxyXG4gICAgaW1hZ2VVcmw6IG51bGwsXHJcbiAgICBkZXN0aW5hdGlvbjogbnVsbCxcclxuICAgIC4uLm92ZXJyaWRlcyxcclxuICB9O1xyXG59XHJcblxyXG50eXBlIEZha2VTdG9yZSA9IFB1c2hTdG9yZSAmIHtcclxuICBkZWxpdmVyaWVzOiBEZWxpdmVyeVJlY29yZFtdO1xyXG4gIGRlbGV0ZWRUb2tlbnM6IHN0cmluZ1tdO1xyXG4gIHByZWZlcmVuY2VzOiBQdXNoUHJlZmVyZW5jZXMgfCBudWxsO1xyXG4gIHRva2VuczogRGV2aWNlVG9rZW5bXTtcclxufTtcclxuXHJcbmZ1bmN0aW9uIG1ha2VTdG9yZShcclxuICBvdmVycmlkZXM6IFBhcnRpYWw8e1xyXG4gICAgcHJlZmVyZW5jZXM6IFB1c2hQcmVmZXJlbmNlcyB8IG51bGw7XHJcbiAgICB0b2tlbnM6IERldmljZVRva2VuW107XHJcbiAgfT4gPSB7fSxcclxuKTogRmFrZVN0b3JlIHtcclxuICBjb25zdCBkZWxpdmVyaWVzOiBEZWxpdmVyeVJlY29yZFtdID0gW107XHJcbiAgY29uc3QgZGVsZXRlZFRva2Vuczogc3RyaW5nW10gPSBbXTtcclxuICBjb25zdCBzdG9yZTogRmFrZVN0b3JlID0ge1xyXG4gICAgZGVsaXZlcmllcyxcclxuICAgIGRlbGV0ZWRUb2tlbnMsXHJcbiAgICBwcmVmZXJlbmNlczogb3ZlcnJpZGVzLnByZWZlcmVuY2VzID09PSB1bmRlZmluZWRcclxuICAgICAgPyB7XHJcbiAgICAgICAgcHVzaEVuYWJsZWQ6IHRydWUsXHJcbiAgICAgICAgb3JkZXJTdGF0dXM6IHRydWUsXHJcbiAgICAgICAgcHJvbW86IHRydWUsXHJcbiAgICAgICAgbG95YWx0eTogdHJ1ZSxcclxuICAgICAgICBzeXN0ZW06IHRydWUsXHJcbiAgICAgIH1cclxuICAgICAgOiBvdmVycmlkZXMucHJlZmVyZW5jZXMsXHJcbiAgICB0b2tlbnM6IG92ZXJyaWRlcy50b2tlbnMgPz8gW3tcclxuICAgICAgdG9rZW46IFwiZGV2aWNlLXRva2VuLTFcIixcclxuICAgICAgcGxhdGZvcm06IFwiYW5kcm9pZFwiLFxyXG4gICAgICBsb2NhbGU6IFwiYXJcIixcclxuICAgIH1dLFxyXG4gICAgYXN5bmMgcmVhZFByZWZlcmVuY2VzKCkge1xyXG4gICAgICByZXR1cm4gc3RvcmUucHJlZmVyZW5jZXM7XHJcbiAgICB9LFxyXG4gICAgYXN5bmMgcmVhZFRva2VucygpIHtcclxuICAgICAgcmV0dXJuIHN0b3JlLnRva2VucztcclxuICAgIH0sXHJcbiAgICBhc3luYyByZWNvcmREZWxpdmVyeShkZWxpdmVyeSkge1xyXG4gICAgICBkZWxpdmVyaWVzLnB1c2goZGVsaXZlcnkpO1xyXG4gICAgfSxcclxuICAgIGFzeW5jIGRlbGV0ZVRva2VuKHRva2VuKSB7XHJcbiAgICAgIGRlbGV0ZWRUb2tlbnMucHVzaCh0b2tlbik7XHJcbiAgICB9LFxyXG4gICAgYXN5bmMgcmVhZE1hcmtldGluZ0NvbnNlbnQoKSB7XHJcbiAgICAgIHJldHVybiB7IHN0YXR1czogXCJncmFudGVkXCIgYXMgY29uc3QgfTtcclxuICAgIH0sXHJcbiAgICBhc3luYyByZWFkTWFya2V0aW5nUmVjaXBpZW50KCkge1xyXG4gICAgICByZXR1cm4gbnVsbDtcclxuICAgIH0sXHJcbiAgfTtcclxuICByZXR1cm4gc3RvcmU7XHJcbn1cclxuXHJcbmZ1bmN0aW9uIG1ha2VEZXBzKHN0b3JlOiBGYWtlU3RvcmUsIHNlbmQ/OiBQdXNoRGVwc1tcInNlbmRcIl0pOiBQdXNoRGVwcyB7XHJcbiAgcmV0dXJuIHtcclxuICAgIGVudjogKG5hbWU6IHN0cmluZykgPT5cclxuICAgICAgbmFtZSA9PT0gXCJQVVNIX1dFQkhPT0tfU0VDUkVUXCJcclxuICAgICAgICA/IFwic2VjcmV0XCJcclxuICAgICAgICA6IG5hbWUgPT09IFwiU1VQQUJBU0VfVVJMXCJcclxuICAgICAgICA/IGBodHRwczovLyR7U1RPUkFHRV9IT1NUfWBcclxuICAgICAgICA6IG5hbWUgPT09IFwiRklSRUJBU0VfU0VSVklDRV9BQ0NPVU5UXCJcclxuICAgICAgICA/IEpTT04uc3RyaW5naWZ5KHtcclxuICAgICAgICAgIHByb2plY3RfaWQ6IFwicHJvamVjdFwiLFxyXG4gICAgICAgICAgY2xpZW50X2VtYWlsOiBcInNhQHByb2plY3QuaWFtLmdzZXJ2aWNlYWNjb3VudC5jb21cIixcclxuICAgICAgICAgIHByaXZhdGVfa2V5OiBcIi0tLS0tQkVHSU4gUFJJVkFURSBLRVktLS0tLVxcbnhcXG4tLS0tLUVORCBQUklWQVRFIEtFWS0tLS0tXCIsXHJcbiAgICAgICAgfSlcclxuICAgICAgICA6IHVuZGVmaW5lZCxcclxuICAgIGZldGNoOiBmZXRjaCxcclxuICAgIHN0b3JlLFxyXG4gICAgc2VuZDogc2VuZCA/PyAoYXN5bmMgKCkgPT4gKHsgb2s6IHRydWUsIG1lc3NhZ2VJZDogXCJtZXNzYWdlLTFcIiB9KSksXHJcbiAgICBhY2Nlc3NUb2tlbjogYXN5bmMgKCkgPT4gXCJhY2Nlc3MtdG9rZW5cIixcclxuICB9O1xyXG59XHJcblxyXG5EZW5vLnRlc3QoXCJwYXJzZU5vdGlmaWNhdGlvbiByZWFkcyB0aGUgYm9keSBvZiB0aGUgdHJpZ2dlclwiLCAoKSA9PiB7XHJcbiAgY29uc3QgcGFyc2VkID0gcGFyc2VOb3RpZmljYXRpb24oe1xyXG4gICAgbm90aWZpY2F0aW9uX2lkOiBcImFcIixcclxuICAgIHVzZXJfaWQ6IFwiYlwiLFxyXG4gICAgdHlwZTogXCJwcm9tb1wiLFxyXG4gICAgdGl0bGVfYXI6IFwiYXJcIixcclxuICAgIHRpdGxlX2VuOiBcImVuXCIsXHJcbiAgfSk7XHJcbiAgYXNzZXJ0RXF1YWxzKHBhcnNlZD8ubm90aWZpY2F0aW9uSWQsIFwiYVwiKTtcclxuICBhc3NlcnRFcXVhbHMocGFyc2VkPy51c2VySWQsIFwiYlwiKTtcclxuICBhc3NlcnRFcXVhbHMocGFyc2VkPy50eXBlLCBcInByb21vXCIpO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcImEgY2FtcGFpZ24gcGljdHVyZSBhbmQgc2NyZWVuIGNvbWUgb3V0IG9mIHRoZSBwYXlsb2FkXCIsICgpID0+IHtcclxuICBjb25zdCBwYXJzZWQgPSBwYXJzZU5vdGlmaWNhdGlvbih7XHJcbiAgICBub3RpZmljYXRpb25faWQ6IFwiYVwiLFxyXG4gICAgdXNlcl9pZDogXCJiXCIsXHJcbiAgICB0eXBlOiBcInByb21vXCIsXHJcbiAgICBwYXlsb2FkOiB7IGltYWdlX3VybDogUFVCTElDX0lNQUdFLCBkZXN0aW5hdGlvbjogXCJvZmZlcnNcIiB9LFxyXG4gIH0sIFNUT1JBR0VfSE9TVCk7XHJcbiAgYXNzZXJ0RXF1YWxzKHBhcnNlZD8uaW1hZ2VVcmwsIFBVQkxJQ19JTUFHRSk7XHJcbiAgYXNzZXJ0RXF1YWxzKHBhcnNlZD8uZGVzdGluYXRpb24sIFwib2ZmZXJzXCIpO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcImEgcGF5bG9hZCB3aXRob3V0IGEgcGljdHVyZSBrZWVwcyB0aGUgbWVzc2FnZSBwbGFpblwiLCAoKSA9PiB7XHJcbiAgY29uc3QgcGFyc2VkID0gcGFyc2VOb3RpZmljYXRpb24oe1xyXG4gICAgbm90aWZpY2F0aW9uX2lkOiBcImFcIixcclxuICAgIHVzZXJfaWQ6IFwiYlwiLFxyXG4gICAgcGF5bG9hZDoge30sXHJcbiAgfSwgU1RPUkFHRV9IT1NUKTtcclxuICBhc3NlcnRFcXVhbHMocGFyc2VkPy5pbWFnZVVybCwgbnVsbCk7XHJcbiAgYXNzZXJ0RXF1YWxzKHBhcnNlZD8uZGVzdGluYXRpb24sIG51bGwpO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcInBhcnNlTm90aWZpY2F0aW9uIHJlamVjdHMgYSBib2R5IHdpdGhvdXQgaWRzXCIsICgpID0+IHtcclxuICBhc3NlcnRFcXVhbHMocGFyc2VOb3RpZmljYXRpb24oe30pLCBudWxsKTtcclxuICBhc3NlcnRFcXVhbHMocGFyc2VOb3RpZmljYXRpb24obnVsbCksIG51bGwpO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcImEgcmVxdWVzdCB3aXRob3V0IHRoZSBzZWNyZXQgaXMgcmVmdXNlZFwiLCBhc3luYyAoKSA9PiB7XHJcbiAgY29uc3Qgc3RvcmUgPSBtYWtlU3RvcmUoKTtcclxuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXHJcbiAgICBuZXcgUmVxdWVzdChcImh0dHA6Ly9sb2NhbGhvc3Qvc2VuZC1wdXNoXCIsIHsgbWV0aG9kOiBcIlBPU1RcIiwgYm9keTogXCJ7fVwiIH0pLFxyXG4gICAgbWFrZURlcHMoc3RvcmUpLFxyXG4gICk7XHJcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNDAxKTtcclxufSk7XHJcblxyXG5EZW5vLnRlc3QoXCJvbmx5IFBPU1QgaXMgYWNjZXB0ZWRcIiwgYXN5bmMgKCkgPT4ge1xyXG4gIGNvbnN0IHN0b3JlID0gbWFrZVN0b3JlKCk7XHJcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxyXG4gICAgbmV3IFJlcXVlc3QoXCJodHRwOi8vbG9jYWxob3N0L3NlbmQtcHVzaFwiLCB7IG1ldGhvZDogXCJHRVRcIiB9KSxcclxuICAgIG1ha2VEZXBzKHN0b3JlKSxcclxuICApO1xyXG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDQwNSk7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwiYSBjdXN0b21lciB3aG8gc3dpdGNoZWQgcHVzaCBvZmYgZ2V0cyBhIHNraXBwZWQgbG9nIHJvd1wiLCBhc3luYyAoKSA9PiB7XHJcbiAgLy8gVGhlIHJvdyBpcyB0aGUgZGVjaXNpb246IGEgZGV2aWNlIGlzIHJlZ2lzdGVyZWQsIHlldCBwdXNoIHN0YXlzIG9mZi5cclxuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSh7XHJcbiAgICBwcmVmZXJlbmNlczoge1xyXG4gICAgICBwdXNoRW5hYmxlZDogZmFsc2UsXHJcbiAgICAgIG9yZGVyU3RhdHVzOiB0cnVlLFxyXG4gICAgICBwcm9tbzogdHJ1ZSxcclxuICAgICAgbG95YWx0eTogdHJ1ZSxcclxuICAgICAgc3lzdGVtOiB0cnVlLFxyXG4gICAgfSxcclxuICB9KTtcclxuICBjb25zdCByZXN1bHQgPSBhd2FpdCBkZWxpdmVyKG1ha2VOb3RpZmljYXRpb24oKSwgbWFrZURlcHMoc3RvcmUpKTtcclxuICBhc3NlcnRFcXVhbHMocmVzdWx0LnNraXBwZWQsIHRydWUpO1xyXG4gIGFzc2VydEVxdWFscyhyZXN1bHQucmVhc29uLCBcInB1c2hfZGlzYWJsZWRcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXMubGVuZ3RoLCAxKTtcclxuICBhc3NlcnRFcXVhbHMoc3RvcmUuZGVsaXZlcmllc1swXS5zdGF0dXMsIFwic2tpcHBlZFwiKTtcclxuICBhc3NlcnRFcXVhbHMoc3RvcmUuZGVsaXZlcmllc1swXS5lcnJvciwgXCJwdXNoX2Rpc2FibGVkXCIpO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcImEgZGV2aWNlIHRoYXQgbmV2ZXIgc2F3IHRoZSBzd2l0Y2hlcyBpcyBkZWxpdmVyZWQgdG9cIiwgYXN5bmMgKCkgPT4ge1xyXG4gIC8vIFRoZSBhcHAgb25seSByZWdpc3RlcnMgYSB0b2tlbiBvbmNlIHRoZSBvcGVyYXRpbmcgc3lzdGVtIGFsbG93ZWRcclxuICAvLyBub3RpZmljYXRpb25zLCBzbyBhIGN1c3RvbWVyIHdpdGggYSB0b2tlbiBhbmQgbm8gcHJlZmVyZW5jZSByb3cgaGFzXHJcbiAgLy8gYWxyZWFkeSBvcHRlZCBpbiBieSB0aGUgb25seSBtZWFucyBhdmFpbGFibGUgdG8gdGhlbS5cclxuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSh7IHByZWZlcmVuY2VzOiBudWxsIH0pO1xyXG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGRlbGl2ZXIobWFrZU5vdGlmaWNhdGlvbigpLCBtYWtlRGVwcyhzdG9yZSkpO1xyXG4gIGFzc2VydEVxdWFscyhyZXN1bHQuc2tpcHBlZCwgZmFsc2UpO1xyXG4gIGFzc2VydEVxdWFscyhyZXN1bHQuc2VudCwgMSk7XHJcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXNbMF0uc3RhdHVzLCBcInNlbnRcIik7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwiYSBzd2l0Y2hlZCBvZmYgdHlwZSBpcyBub3QgZGVsaXZlcmVkIGFuZCBzYXlzIHNvXCIsIGFzeW5jICgpID0+IHtcclxuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSh7XHJcbiAgICBwcmVmZXJlbmNlczoge1xyXG4gICAgICBwdXNoRW5hYmxlZDogdHJ1ZSxcclxuICAgICAgb3JkZXJTdGF0dXM6IGZhbHNlLFxyXG4gICAgICBwcm9tbzogdHJ1ZSxcclxuICAgICAgbG95YWx0eTogdHJ1ZSxcclxuICAgICAgc3lzdGVtOiB0cnVlLFxyXG4gICAgfSxcclxuICB9KTtcclxuICBjb25zdCByZXN1bHQgPSBhd2FpdCBkZWxpdmVyKG1ha2VOb3RpZmljYXRpb24oKSwgbWFrZURlcHMoc3RvcmUpKTtcclxuICBhc3NlcnRFcXVhbHMocmVzdWx0LnNraXBwZWQsIHRydWUpO1xyXG4gIGFzc2VydEVxdWFscyhyZXN1bHQucmVhc29uLCBcInR5cGVfZGlzYWJsZWRcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXNbMF0uc3RhdHVzLCBcInNraXBwZWRcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXNbMF0uZXJyb3IsIFwidHlwZV9kaXNhYmxlZFwiKTtcclxufSk7XHJcblxyXG5EZW5vLnRlc3QoXCJhIHNraXAgaXMgbG9nZ2VkIG9uIGV2ZXJ5IGRldmljZSBvZiB0aGUgY3VzdG9tZXJcIiwgYXN5bmMgKCkgPT4ge1xyXG4gIGNvbnN0IHN0b3JlID0gbWFrZVN0b3JlKHtcclxuICAgIHByZWZlcmVuY2VzOiB7XHJcbiAgICAgIHB1c2hFbmFibGVkOiB0cnVlLFxyXG4gICAgICBvcmRlclN0YXR1czogdHJ1ZSxcclxuICAgICAgcHJvbW86IGZhbHNlLFxyXG4gICAgICBsb3lhbHR5OiB0cnVlLFxyXG4gICAgICBzeXN0ZW06IHRydWUsXHJcbiAgICB9LFxyXG4gICAgdG9rZW5zOiBbXHJcbiAgICAgIHsgdG9rZW46IFwiYVwiLCBwbGF0Zm9ybTogXCJhbmRyb2lkXCIsIGxvY2FsZTogXCJhclwiIH0sXHJcbiAgICAgIHsgdG9rZW46IFwiYlwiLCBwbGF0Zm9ybTogXCJpb3NcIiwgbG9jYWxlOiBcImVuXCIgfSxcclxuICAgIF0sXHJcbiAgfSk7XHJcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVsaXZlcihtYWtlTm90aWZpY2F0aW9uKHsgdHlwZTogXCJwcm9tb1wiIH0pLCBtYWtlRGVwcyhzdG9yZSkpO1xyXG4gIGFzc2VydEVxdWFscyhyZXN1bHQucmVhc29uLCBcInR5cGVfZGlzYWJsZWRcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXMubWFwKChyb3cpID0+IHJvdy5wbGF0Zm9ybSksIFtcImFuZHJvaWRcIiwgXCJpb3NcIl0pO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcInByb21vIHdpdGhvdXQgZXhwbGljaXQgbWFya2V0aW5nIGNvbnNlbnQgaXMgc2tpcHBlZFwiLCBhc3luYyAoKSA9PiB7XHJcbiAgY29uc3Qgc3RvcmUgPSBtYWtlU3RvcmUoKTtcclxuICBzdG9yZS5yZWFkTWFya2V0aW5nQ29uc2VudCA9IGFzeW5jICgpID0+ICh7IHN0YXR1czogXCJtaXNzaW5nXCIgYXMgY29uc3QgfSk7XHJcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVsaXZlcihtYWtlTm90aWZpY2F0aW9uKHsgdHlwZTogXCJwcm9tb1wiIH0pLCBtYWtlRGVwcyhzdG9yZSkpO1xyXG4gIGFzc2VydEVxdWFscyhyZXN1bHQuc2tpcHBlZCwgdHJ1ZSk7XHJcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5yZWFzb24sIFwibWFya2V0aW5nX2NvbnNlbnRfcmVxdWlyZWRcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXNbMF0uc3RhdHVzLCBcInNraXBwZWRcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXNbMF0uZXJyb3IsIFwibWFya2V0aW5nX2NvbnNlbnRfcmVxdWlyZWRcIik7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwicHJvbW8gd2l0aCByZXZva2VkIGNvbnNlbnQgaXMgc2tpcHBlZFwiLCBhc3luYyAoKSA9PiB7XHJcbiAgY29uc3Qgc3RvcmUgPSBtYWtlU3RvcmUoKTtcclxuICBzdG9yZS5yZWFkTWFya2V0aW5nQ29uc2VudCA9IGFzeW5jICgpID0+ICh7IHN0YXR1czogXCJyZXZva2VkXCIgYXMgY29uc3QgfSk7XHJcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVsaXZlcihtYWtlTm90aWZpY2F0aW9uKHsgdHlwZTogXCJwcm9tb1wiIH0pLCBtYWtlRGVwcyhzdG9yZSkpO1xyXG4gIGFzc2VydEVxdWFscyhyZXN1bHQuc2tpcHBlZCwgdHJ1ZSk7XHJcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5yZWFzb24sIFwibWFya2V0aW5nX2NvbnNlbnRfcmV2b2tlZFwiKTtcclxufSk7XHJcblxyXG5EZW5vLnRlc3QoXCJub3RpZmljYXRpb24gdGFyZ2V0ZWQgdG8gYW5vdGhlciBjaGFubmVsIGlzIG5vdCBzZW50IGJ5IHB1c2hcIiwgYXN5bmMgKCkgPT4ge1xyXG4gIGNvbnN0IHN0b3JlID0gbWFrZVN0b3JlKCk7XHJcbiAgc3RvcmUucmVhZE1hcmtldGluZ1JlY2lwaWVudCA9IGFzeW5jICgpID0+ICh7IGNoYW5uZWw6IFwiZW1haWxcIiwgcHVycG9zZTogXCJwcm9tb3Rpb25zXCIgfSk7XHJcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVsaXZlcihtYWtlTm90aWZpY2F0aW9uKHsgdHlwZTogXCJwcm9tb1wiIH0pLCBtYWtlRGVwcyhzdG9yZSkpO1xyXG4gIGFzc2VydEVxdWFscyhyZXN1bHQucmVhc29uLCBcImNoYW5uZWxfbm90X3RhcmdldGVkXCIpO1xyXG4gIGFzc2VydEVxdWFscyhzdG9yZS5kZWxpdmVyaWVzWzBdLmVycm9yLCBcImNoYW5uZWxfbm90X3RhcmdldGVkXCIpO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcImEgY3VzdG9tZXIgd2l0aG91dCBhIGRldmljZSBnZXRzIGEgc2tpcHBlZCBsb2cgcm93XCIsIGFzeW5jICgpID0+IHtcclxuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSh7IHRva2VuczogW10gfSk7XHJcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVsaXZlcihtYWtlTm90aWZpY2F0aW9uKCksIG1ha2VEZXBzKHN0b3JlKSk7XHJcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5za2lwcGVkLCB0cnVlKTtcclxuICBhc3NlcnRFcXVhbHMocmVzdWx0LnJlYXNvbiwgXCJub19kZXZpY2VfdG9rZW5cIik7XHJcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXMubGVuZ3RoLCAxKTtcclxuICBhc3NlcnRFcXVhbHMoc3RvcmUuZGVsaXZlcmllc1swXS5zdGF0dXMsIFwic2tpcHBlZFwiKTtcclxufSk7XHJcblxyXG5EZW5vLnRlc3QoXCJubyBkZXZpY2UgYW5kIG5vIHJvdyBpcyB0aGUgbWlzc2luZyBkZXZpY2UsIG5vdCBhIGRlY2lzaW9uXCIsIGFzeW5jICgpID0+IHtcclxuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSh7IHByZWZlcmVuY2VzOiBudWxsLCB0b2tlbnM6IFtdIH0pO1xyXG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGRlbGl2ZXIobWFrZU5vdGlmaWNhdGlvbigpLCBtYWtlRGVwcyhzdG9yZSkpO1xyXG4gIGFzc2VydEVxdWFscyhyZXN1bHQucmVhc29uLCBcIm5vX2RldmljZV90b2tlblwiKTtcclxufSk7XHJcblxyXG5EZW5vLnRlc3QoXCJ0aGUgbWVzc2FnZSBpcyB3cml0dGVuIGluIHRoZSBsYW5ndWFnZSBvZiB0aGUgZGV2aWNlXCIsIGFzeW5jICgpID0+IHtcclxuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSgpO1xyXG4gIGxldCBzZW50VGl0bGUgPSBcIlwiO1xyXG4gIGxldCBzZW50Qm9keSA9IFwiXCI7XHJcbiAgY29uc3QgZGVwcyA9IG1ha2VEZXBzKHN0b3JlLCBhc3luYyAoX3Rva2VuLCBfcHJvamVjdCwgX2RldmljZSwgbWVzc2FnZSkgPT4ge1xyXG4gICAgc2VudFRpdGxlID0gbWVzc2FnZS50aXRsZTtcclxuICAgIHNlbnRCb2R5ID0gbWVzc2FnZS5ib2R5O1xyXG4gICAgcmV0dXJuIHsgb2s6IHRydWUsIG1lc3NhZ2VJZDogXCJtZXNzYWdlLTFcIiB9O1xyXG4gIH0pO1xyXG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGRlbGl2ZXIobWFrZU5vdGlmaWNhdGlvbigpLCBkZXBzKTtcclxuICBhc3NlcnRFcXVhbHMocmVzdWx0LnNlbnQsIDEpO1xyXG4gIGFzc2VydEVxdWFscyhzZW50VGl0bGUsIFwi2KrYrdiv2YrYqyDYrdin2YTYqSDYp9mE2LfZhNioXCIpO1xyXG4gIGFzc2VydEVxdWFscyhzZW50Qm9keSwgXCLYrdin2YTYqSDYt9mE2KjZgyDYp9mE2KLZhjog2KzYp9mH2LJcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXNbMF0uc3RhdHVzLCBcInNlbnRcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXNbMF0ucHJvdmlkZXJNZXNzYWdlSWQsIFwibWVzc2FnZS0xXCIpO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcImFuIGVuZ2xpc2ggZGV2aWNlIGdldHMgdGhlIGVuZ2xpc2ggdGV4dFwiLCBhc3luYyAoKSA9PiB7XHJcbiAgY29uc3Qgc3RvcmUgPSBtYWtlU3RvcmUoe1xyXG4gICAgdG9rZW5zOiBbeyB0b2tlbjogXCJkZXZpY2UtdG9rZW4tMVwiLCBwbGF0Zm9ybTogXCJhbmRyb2lkXCIsIGxvY2FsZTogXCJlblwiIH1dLFxyXG4gIH0pO1xyXG4gIGxldCBzZW50VGl0bGUgPSBcIlwiO1xyXG4gIGNvbnN0IGRlcHMgPSBtYWtlRGVwcyhzdG9yZSwgYXN5bmMgKF90b2tlbiwgX3Byb2plY3QsIF9kZXZpY2UsIG1lc3NhZ2UpID0+IHtcclxuICAgIHNlbnRUaXRsZSA9IG1lc3NhZ2UudGl0bGU7XHJcbiAgICByZXR1cm4geyBvazogdHJ1ZSB9O1xyXG4gIH0pO1xyXG4gIGF3YWl0IGRlbGl2ZXIobWFrZU5vdGlmaWNhdGlvbigpLCBkZXBzKTtcclxuICBhc3NlcnRFcXVhbHMoc2VudFRpdGxlLCBcIk9yZGVyIHVwZGF0ZWRcIik7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwiYSBkZWFkIHRva2VuIGlzIHJlbW92ZWQgaW5zdGVhZCBvZiByZXRyaWVkXCIsIGFzeW5jICgpID0+IHtcclxuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSgpO1xyXG4gIGNvbnN0IGRlcHMgPSBtYWtlRGVwcyhzdG9yZSwgYXN5bmMgKCkgPT4gKHtcclxuICAgIG9rOiBmYWxzZSxcclxuICAgIGludmFsaWRUb2tlbjogdHJ1ZSxcclxuICAgIGVycm9yOiBcIkZDTSA0MDQ6IFVOUkVHSVNURVJFRFwiLFxyXG4gIH0pKTtcclxuICBjb25zdCByZXN1bHQgPSBhd2FpdCBkZWxpdmVyKG1ha2VOb3RpZmljYXRpb24oKSwgZGVwcyk7XHJcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5mYWlsZWQsIDEpO1xyXG4gIGFzc2VydEVxdWFscyhzdG9yZS5kZWxldGVkVG9rZW5zLCBbXCJkZXZpY2UtdG9rZW4tMVwiXSk7XHJcbiAgYXNzZXJ0RXF1YWxzKHN0b3JlLmRlbGl2ZXJpZXNbMF0uc3RhdHVzLCBcImludmFsaWRfdG9rZW5cIik7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwib25lIGJyb2tlbiBkZXZpY2UgZG9lcyBub3Qgc3RvcCB0aGUgb3RoZXJzXCIsIGFzeW5jICgpID0+IHtcclxuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSh7XHJcbiAgICB0b2tlbnM6IFtcclxuICAgICAgeyB0b2tlbjogXCJicm9rZW5cIiwgcGxhdGZvcm06IFwiYW5kcm9pZFwiLCBsb2NhbGU6IFwiZW5cIiB9LFxyXG4gICAgICB7IHRva2VuOiBcIndvcmtpbmdcIiwgcGxhdGZvcm06IFwiYW5kcm9pZFwiLCBsb2NhbGU6IFwiZW5cIiB9LFxyXG4gICAgXSxcclxuICB9KTtcclxuICBjb25zdCBkZXBzID0gbWFrZURlcHMoc3RvcmUsIGFzeW5jIChfdG9rZW4sIF9wcm9qZWN0LCBkZXZpY2UpID0+XHJcbiAgICBkZXZpY2UgPT09IFwiYnJva2VuXCJcclxuICAgICAgPyB7IG9rOiBmYWxzZSwgZXJyb3I6IFwiRkNNIDUwMFwiIH1cclxuICAgICAgOiB7IG9rOiB0cnVlLCBtZXNzYWdlSWQ6IFwibWVzc2FnZS0yXCIgfVxyXG4gICk7XHJcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVsaXZlcihtYWtlTm90aWZpY2F0aW9uKCksIGRlcHMpO1xyXG4gIGFzc2VydEVxdWFscyhyZXN1bHQuc2VudCwgMSk7XHJcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5mYWlsZWQsIDEpO1xyXG4gIGFzc2VydEVxdWFscyhzdG9yZS5kZWxpdmVyaWVzLmxlbmd0aCwgMik7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwiYSBtaXNzaW5nIHNlcnZpY2UgYWNjb3VudCBpcyByZXBvcnRlZCwgbm90IGhpZGRlblwiLCBhc3luYyAoKSA9PiB7XHJcbiAgY29uc3Qgc3RvcmUgPSBtYWtlU3RvcmUoKTtcclxuICBjb25zdCBkZXBzID0gbWFrZURlcHMoc3RvcmUpO1xyXG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGRlbGl2ZXIobWFrZU5vdGlmaWNhdGlvbigpLCB7XHJcbiAgICAuLi5kZXBzLFxyXG4gICAgZW52OiAobmFtZTogc3RyaW5nKSA9PiAobmFtZSA9PT0gXCJQVVNIX1dFQkhPT0tfU0VDUkVUXCIgPyBcInNlY3JldFwiIDogdW5kZWZpbmVkKSxcclxuICB9KTtcclxuICBhc3NlcnRFcXVhbHMocmVzdWx0LmZhaWxlZCwgMSk7XHJcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5yZWFzb24sIFwic2VydmljZV9hY2NvdW50X25vdF9jb25maWd1cmVkXCIpO1xyXG4gIGFzc2VydEVxdWFscyhzdG9yZS5kZWxpdmVyaWVzWzBdLmVycm9yLCBcInNlcnZpY2VfYWNjb3VudF9ub3RfY29uZmlndXJlZFwiKTtcclxufSk7XHJcblxyXG5EZW5vLnRlc3QoXCJ0aGUgaG9zdCBvZiB0aGUgcHJvamVjdCBzdG9yYWdlIGlzIHJlYWQgZnJvbSBpdHMgdXJsXCIsICgpID0+IHtcclxuICBhc3NlcnRFcXVhbHMoc3RvcmFnZUhvc3RPZihgaHR0cHM6Ly8ke1NUT1JBR0VfSE9TVH1gKSwgU1RPUkFHRV9IT1NUKTtcclxuICBhc3NlcnRFcXVhbHMoc3RvcmFnZUhvc3RPZihgaHR0cHM6Ly8ke1NUT1JBR0VfSE9TVH0vYCksIFNUT1JBR0VfSE9TVCk7XHJcbiAgYXNzZXJ0RXF1YWxzKHN0b3JhZ2VIb3N0T2YoXCJub3QgYSB1cmxcIiksIG51bGwpO1xyXG4gIGFzc2VydEVxdWFscyhzdG9yYWdlSG9zdE9mKHVuZGVmaW5lZCksIG51bGwpO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcIm9ubHkgYW4gYW5vbnltb3VzbHkgcmVhZGFibGUgcGljdHVyZSBvZiB0aGlzIHByb2plY3QgaXMga2VwdFwiLCAoKSA9PiB7XHJcbiAgYXNzZXJ0RXF1YWxzKHB1c2hJbWFnZVVybE9mKFBVQkxJQ19JTUFHRSwgU1RPUkFHRV9IT1NUKSwgUFVCTElDX0lNQUdFKTtcclxuICAvLyBBbm90aGVyIGhvc3Q6IHRoZSBhZG1pbiB3b3VsZCBiZSBoYW5kaW5nIG91dCBhIGxpbmsgdG8gc29tZWJvZHkgZWxzZSdzXHJcbiAgLy8gZmlsZSwgYW5kIHRoZSBwaG9uZSB3b3VsZCBmZXRjaCBpdCBmcm9tIHRoZXJlLlxyXG4gIGFzc2VydEVxdWFscyhcclxuICAgIHB1c2hJbWFnZVVybE9mKFxyXG4gICAgICBgaHR0cHM6Ly9lbHNld2hlcmUuZXhhbXBsZS9zdG9yYWdlL3YxL29iamVjdC9wdWJsaWMvcHJvZHVjdC1pbWFnZXMvYS5qcGdgLFxyXG4gICAgICBTVE9SQUdFX0hPU1QsXHJcbiAgICApLFxyXG4gICAgbnVsbCxcclxuICApO1xyXG4gIC8vIEEgcHJpdmF0ZSBidWNrZXQ6IHRoZSBwaG9uZSBoYXMgbm8gY3JlZGVudGlhbCwgc28gdGhlIGJhbm5lciB3b3VsZCBmYWlsLlxyXG4gIGFzc2VydEVxdWFscyhcclxuICAgIHB1c2hJbWFnZVVybE9mKFxyXG4gICAgICBgaHR0cHM6Ly8ke1NUT1JBR0VfSE9TVH0vc3RvcmFnZS92MS9vYmplY3QvcHVibGljL2F2YXRhcnMvYS5qcGdgLFxyXG4gICAgICBTVE9SQUdFX0hPU1QsXHJcbiAgICApLFxyXG4gICAgbnVsbCxcclxuICApO1xyXG4gIC8vIEEgc2lnbmVkIHVybCBjYXJyaWVzIGl0cyBvd24gdG9rZW4gaW4gdGhlIHF1ZXJ5IGFuZCBkaWVzIGluIGFuIGhvdXIuXHJcbiAgYXNzZXJ0RXF1YWxzKFxyXG4gICAgcHVzaEltYWdlVXJsT2YoXHJcbiAgICAgIGBodHRwczovLyR7U1RPUkFHRV9IT1NUfS9zdG9yYWdlL3YxL29iamVjdC9zaWduL2F2YXRhcnMvYS5qcGc/dG9rZW49YWJjYCxcclxuICAgICAgU1RPUkFHRV9IT1NULFxyXG4gICAgKSxcclxuICAgIG51bGwsXHJcbiAgKTtcclxuICAvLyBDcmVkZW50aWFscyBpbiB0aGUgdXJsIGFyZSBhIHNlY3JldCBpbiB0aGUgcGF5bG9hZC5cclxuICBhc3NlcnRFcXVhbHMoXHJcbiAgICBwdXNoSW1hZ2VVcmxPZihcclxuICAgICAgYGh0dHBzOi8vdXNlcjpwYXNzQCR7U1RPUkFHRV9IT1NUfS9zdG9yYWdlL3YxL29iamVjdC9wdWJsaWMvcHJvZHVjdC1pbWFnZXMvYS5qcGdgLFxyXG4gICAgICBTVE9SQUdFX0hPU1QsXHJcbiAgICApLFxyXG4gICAgbnVsbCxcclxuICApO1xyXG4gIGFzc2VydEVxdWFscyhcclxuICAgIHB1c2hJbWFnZVVybE9mKFxyXG4gICAgICBgaHR0cDovLyR7U1RPUkFHRV9IT1NUfS9zdG9yYWdlL3YxL29iamVjdC9wdWJsaWMvcHJvZHVjdC1pbWFnZXMvYS5qcGdgLFxyXG4gICAgICBTVE9SQUdFX0hPU1QsXHJcbiAgICApLFxyXG4gICAgbnVsbCxcclxuICApO1xyXG4gIGFzc2VydEVxdWFscyhwdXNoSW1hZ2VVcmxPZihcIlwiLCBTVE9SQUdFX0hPU1QpLCBudWxsKTtcclxuICBhc3NlcnRFcXVhbHMocHVzaEltYWdlVXJsT2YodW5kZWZpbmVkLCBTVE9SQUdFX0hPU1QpLCBudWxsKTtcclxuICBhc3NlcnRFcXVhbHMocHVzaEltYWdlVXJsT2YoeyB1cmw6IFBVQkxJQ19JTUFHRSB9LCBTVE9SQUdFX0hPU1QpLCBudWxsKTtcclxuICAvLyBXaXRob3V0IGEga25vd24gaG9zdCBub3RoaW5nIGlzIHRydXN0ZWQuXHJcbiAgYXNzZXJ0RXF1YWxzKHB1c2hJbWFnZVVybE9mKFBVQkxJQ19JTUFHRSwgbnVsbCksIG51bGwpO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcImEgc2NyZWVuIGNvZGUgaXMga2VwdCBvbmx5IHdoZW4gaXQgY2Fubm90IGJlIGEgcGF0aFwiLCAoKSA9PiB7XHJcbiAgYXNzZXJ0RXF1YWxzKGRlc3RpbmF0aW9uT2YoXCJvZmZlcnNcIiksIFwib2ZmZXJzXCIpO1xyXG4gIGFzc2VydEVxdWFscyhkZXN0aW5hdGlvbk9mKFwiICBMb3lhbHR5ICBcIiksIFwibG95YWx0eVwiKTtcclxuICBhc3NlcnRFcXVhbHMoZGVzdGluYXRpb25PZihcIi9vcmRlcnNcIiksIG51bGwpO1xyXG4gIGFzc2VydEVxdWFscyhkZXN0aW5hdGlvbk9mKFwib3JkZXJzP2lkPTFcIiksIG51bGwpO1xyXG4gIGFzc2VydEVxdWFscyhkZXN0aW5hdGlvbk9mKFwiYVwiLnJlcGVhdCg2NSkpLCBudWxsKTtcclxuICBhc3NlcnRFcXVhbHMoZGVzdGluYXRpb25PZihudWxsKSwgbnVsbCk7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwidGhlIHBpY3R1cmUgYW5kIHRoZSBzY3JlZW4gdHJhdmVsIGluIHRoZSBtZXNzYWdlXCIsIGFzeW5jICgpID0+IHtcclxuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSgpO1xyXG4gIGNvbnN0IHNlbnRNZXNzYWdlczogRmNtTWVzc2FnZVtdID0gW107XHJcbiAgY29uc3QgZGVwcyA9IG1ha2VEZXBzKHN0b3JlLCBhc3luYyAoX3Rva2VuLCBfcHJvamVjdCwgX2RldmljZSwgbWVzc2FnZSkgPT4ge1xyXG4gICAgc2VudE1lc3NhZ2VzLnB1c2gobWVzc2FnZSk7XHJcbiAgICByZXR1cm4geyBvazogdHJ1ZSwgbWVzc2FnZUlkOiBcIm1lc3NhZ2UtMVwiIH07XHJcbiAgfSk7XHJcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVsaXZlcihcclxuICAgIG1ha2VOb3RpZmljYXRpb24oeyB0eXBlOiBcInByb21vXCIsIGltYWdlVXJsOiBQVUJMSUNfSU1BR0UsIGRlc3RpbmF0aW9uOiBcIm9mZmVyc1wiIH0pLFxyXG4gICAgZGVwcyxcclxuICApO1xyXG4gIGFzc2VydEVxdWFscyhyZXN1bHQuc2VudCwgMSk7XHJcbiAgYXNzZXJ0RXF1YWxzKHNlbnRNZXNzYWdlcy5sZW5ndGgsIDEpO1xyXG4gIGFzc2VydEVxdWFscyhzZW50TWVzc2FnZXNbMF0uaW1hZ2VVcmwsIFBVQkxJQ19JTUFHRSk7XHJcbiAgYXNzZXJ0RXF1YWxzKHNlbnRNZXNzYWdlc1swXS5kYXRhLmltYWdlX3VybCwgUFVCTElDX0lNQUdFKTtcclxuICBhc3NlcnRFcXVhbHMoc2VudE1lc3NhZ2VzWzBdLmRhdGEuZGVzdGluYXRpb24sIFwib2ZmZXJzXCIpO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcImEgcGxhaW4gbWVzc2FnZSBzZW5kcyBubyBwaWN0dXJlIGtleXMgYXQgYWxsXCIsIGFzeW5jICgpID0+IHtcclxuICBjb25zdCBzdG9yZSA9IG1ha2VTdG9yZSgpO1xyXG4gIGNvbnN0IHNlbnRNZXNzYWdlczogRmNtTWVzc2FnZVtdID0gW107XHJcbiAgY29uc3QgZGVwcyA9IG1ha2VEZXBzKHN0b3JlLCBhc3luYyAoX3Rva2VuLCBfcHJvamVjdCwgX2RldmljZSwgbWVzc2FnZSkgPT4ge1xyXG4gICAgc2VudE1lc3NhZ2VzLnB1c2gobWVzc2FnZSk7XHJcbiAgICByZXR1cm4geyBvazogdHJ1ZSB9O1xyXG4gIH0pO1xyXG4gIGF3YWl0IGRlbGl2ZXIobWFrZU5vdGlmaWNhdGlvbigpLCBkZXBzKTtcclxuICBhc3NlcnRFcXVhbHMoc2VudE1lc3NhZ2VzLmxlbmd0aCwgMSk7XHJcbiAgYXNzZXJ0RXF1YWxzKHNlbnRNZXNzYWdlc1swXS5pbWFnZVVybCwgbnVsbCk7XHJcbiAgYXNzZXJ0RXF1YWxzKFwiaW1hZ2VfdXJsXCIgaW4gc2VudE1lc3NhZ2VzWzBdLmRhdGEsIGZhbHNlKTtcclxuICBhc3NlcnRFcXVhbHMoXCJkZXN0aW5hdGlvblwiIGluIHNlbnRNZXNzYWdlc1swXS5kYXRhLCBmYWxzZSk7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwiYSByZXF1ZXN0IHdob3NlIHBheWxvYWQgY2FycmllcyBhIGZvcmVpZ24gcGljdHVyZSBpcyBkZWxpdmVyZWQgYXMgdGV4dFwiLCBhc3luYyAoKSA9PiB7XHJcbiAgY29uc3Qgc3RvcmUgPSBtYWtlU3RvcmUoKTtcclxuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXHJcbiAgICBuZXcgUmVxdWVzdChcImh0dHA6Ly9sb2NhbGhvc3Qvc2VuZC1wdXNoXCIsIHtcclxuICAgICAgbWV0aG9kOiBcIlBPU1RcIixcclxuICAgICAgaGVhZGVyczogeyBcIngtcHVzaC1zZWNyZXRcIjogXCJzZWNyZXRcIiwgXCJDb250ZW50LVR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIgfSxcclxuICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoe1xyXG4gICAgICAgIG5vdGlmaWNhdGlvbl9pZDogXCJhXCIsXHJcbiAgICAgICAgdXNlcl9pZDogXCJiXCIsXHJcbiAgICAgICAgdHlwZTogXCJwcm9tb1wiLFxyXG4gICAgICAgIHRpdGxlX2FyOiBcImFyXCIsXHJcbiAgICAgICAgYm9keV9hcjogXCJib2R5XCIsXHJcbiAgICAgICAgcGF5bG9hZDogeyBpbWFnZV91cmw6IFwiaHR0cHM6Ly9lbHNld2hlcmUuZXhhbXBsZS9hLmpwZ1wiIH0sXHJcbiAgICAgIH0pLFxyXG4gICAgfSksXHJcbiAgICB7IC4uLm1ha2VEZXBzKHN0b3JlKSwgc3RvcmUgfSxcclxuICApO1xyXG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDIwMCk7XHJcbiAgLy8gVGhlIG5vdGlmaWNhdGlvbiBpcyBzdGlsbCBkZWxpdmVyZWQ6IGEgYmFkIHBpY3R1cmUgaXMgYSBjb3NtZXRpYyBsb3NzLFxyXG4gIC8vIG5vdCBhIHJlYXNvbiB0byBsZWF2ZSB0aGUgY3VzdG9tZXIgd2l0aG91dCB0aGUgbWVzc2FnZS5cclxuICBhc3NlcnRFcXVhbHMoc3RvcmUuZGVsaXZlcmllc1swXS5zdGF0dXMsIFwic2VudFwiKTtcclxufSk7XHJcbiJdLCJuYW1lcyI6W10sIm1hcHBpbmdzIjoiQUFBQSw2Q0FBNkM7QUFDN0MsRUFBRTtBQUNGLHlFQUF5RTtBQUN6RSxtRUFBbUU7QUFDbkUsU0FBUyxZQUFZLFFBQVEsOENBQThDO0FBRTNFLFNBQ0UsT0FBTyxFQUNQLGFBQWEsRUFDYixhQUFhLEVBQ2IsaUJBQWlCLEVBQ2pCLGNBQWMsRUFDZCxhQUFhLFFBT1IsZUFBZTtBQUV0Qiw4RUFBOEU7QUFDOUUsU0FBUztBQUNULE1BQU0sZUFBZTtBQUVyQixNQUFNLGVBQ0osQ0FBQyxRQUFRLEVBQUUsYUFBYSx5RUFBeUUsQ0FBQztBQUVwRyxTQUFTLGlCQUNQLFlBQXVDLENBQUMsQ0FBQztFQUV6QyxPQUFPO0lBQ0wsZ0JBQWdCO0lBQ2hCLFFBQVE7SUFDUixNQUFNO0lBQ04sU0FBUztJQUNULFNBQVM7SUFDVCxRQUFRO0lBQ1IsUUFBUTtJQUNSLG1CQUFtQjtJQUNuQixpQkFBaUI7SUFDakIsVUFBVTtJQUNWLGFBQWE7SUFDYixHQUFHLFNBQVM7RUFDZDtBQUNGO0FBU0EsU0FBUyxVQUNQLFlBR0ssQ0FBQyxDQUFDO0VBRVAsTUFBTSxhQUErQixFQUFFO0VBQ3ZDLE1BQU0sZ0JBQTBCLEVBQUU7RUFDbEMsTUFBTSxRQUFtQjtJQUN2QjtJQUNBO0lBQ0EsYUFBYSxVQUFVLFdBQVcsS0FBSyxZQUNuQztNQUNBLGFBQWE7TUFDYixhQUFhO01BQ2IsT0FBTztNQUNQLFNBQVM7TUFDVCxRQUFRO0lBQ1YsSUFDRSxVQUFVLFdBQVc7SUFDekIsUUFBUSxVQUFVLE1BQU0sSUFBSTtNQUFDO1FBQzNCLE9BQU87UUFDUCxVQUFVO1FBQ1YsUUFBUTtNQUNWO0tBQUU7SUFDRixNQUFNO01BQ0osT0FBTyxNQUFNLFdBQVc7SUFDMUI7SUFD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
// denoCacheMetadata=17705389644579719301,1453249638717668767