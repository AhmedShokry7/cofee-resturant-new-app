// Supabase Edge Function: send-push — handler
//
// Delivers one in-app notification to the devices of the customer it belongs
// to, through Firebase Cloud Messaging.
//
// The caller is the database, not the app: the trigger
// engagement.dispatch_push_notification() queues the request through pg_net
// when a row is inserted into engagement.notifications. Because the caller
// is not a signed-in customer, the function is deployed with --no-verify-jwt
// and checks a shared secret instead.
//
// The in-app record is the source of truth. This function only delivers it:
// when it fails, the customer still finds the notification in the app, and
// engagement.push_deliveries keeps the reason.
//
// The campaign picture and the screen a tap opens ride inside the `payload`
// column the database already hands over, so neither needs a new column.
//
// Secrets (set them with `supabase secrets set`):
//   PUSH_WEBHOOK_SECRET     - shared with the database trigger (kept in Vault)
//   FIREBASE_SERVICE_ACCOUNT - the service account key file of the Firebase project
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { createAccessToken, parseServiceAccount, sendToToken } from "../_shared/fcm.ts";
import { publicImageUrlOf, storageHostOf } from "../_shared/storage_url.ts";
async function marketingChannelSkip(store, notificationId) {
  if (!store.readMarketingRecipient) return null;
  const recipient = await store.readMarketingRecipient(notificationId);
  if (!recipient) return null;
  return recipient.channel === "push" ? null : "channel_not_targeted";
}
function marketingPurposeFor(type) {
  if (type === "promo") return "promotions";
  if (type === "loyalty") return "loyalty_marketing";
  return null;
}
async function marketingSkipReason(store, userId, type) {
  const purpose = marketingPurposeFor(type);
  if (!purpose) return null;
  if (!store.readMarketingConsent) return "marketing_consent_required";
  const check = await store.readMarketingConsent(userId, "push", purpose);
  if (check.status === "granted") return null;
  return check.status === "revoked" ? "marketing_consent_revoked" : "marketing_consent_required";
}
const MAX_TOKENS = 100;
/// The type of the notification decides which switch applies.
function preferenceKeyFor(type) {
  switch(type){
    case "order_status":
      return "orderStatus";
    case "promo":
      return "promo";
    case "loyalty":
      return "loyalty";
    case "system":
      return "system";
    default:
      return null;
  }
}
/// Picks the text of the language the device reads.
function textFor(locale, arabic, english) {
  const wantsArabic = (locale ?? "").toLowerCase().startsWith("ar");
  const primary = wantsArabic ? arabic : english;
  const secondary = wantsArabic ? english : arabic;
  return primary.trim() || secondary.trim();
}
/// Which picture may travel to a device is a rule the mail channel needs in
/// exactly the same form, so it lives in one shared file. The name the push
/// has always used stays here, so its callers and its tests are untouched.
export const pushImageUrlOf = publicImageUrlOf;
export { storageHostOf };
/// The screen code of a campaign, or null when it is not a usable one.
///
/// The app owns the list of screens it can open; this only keeps a wild string
/// out of the payload so a campaign cannot smuggle a navigation path.
export function destinationOf(raw) {
  if (typeof raw !== "string") return null;
  const text = raw.trim().toLowerCase();
  return /^[a-z0-9_-]{1,64}$/.test(text) ? text : null;
}
/// Reads the notification out of the request body.
export function parseNotification(body, allowedImageHost = null) {
  if (!body || typeof body !== "object") return null;
  const notificationId = body.notification_id ?? body.notificationId;
  const userId = body.user_id ?? body.userId;
  if (typeof notificationId !== "string" || typeof userId !== "string") return null;
  const payload = body.payload && typeof body.payload === "object" ? body.payload : {};
  return {
    notificationId,
    userId,
    type: typeof body.type === "string" ? body.type : "system",
    titleAr: typeof body.title_ar === "string" ? body.title_ar : "",
    titleEn: typeof body.title_en === "string" ? body.title_en : "",
    bodyAr: typeof body.body_ar === "string" ? body.body_ar : "",
    bodyEn: typeof body.body_en === "string" ? body.body_en : "",
    relatedEntityType: typeof body.related_entity_type === "string" ? body.related_entity_type : null,
    relatedEntityId: typeof body.related_entity_id === "string" ? body.related_entity_id : null,
    imageUrl: pushImageUrlOf(payload.image_url, allowedImageHost),
    destination: destinationOf(payload.destination)
  };
}
/// The data payload that travels with the message.
///
/// FCM only accepts strings, so every value is stringified. The app reads the
/// notification id from here to open the right screen, and it re-reads the
/// row from the database, so the text in the payload is only a fallback.
function dataFor(notification) {
  return {
    notification_id: notification.notificationId,
    type: notification.type,
    title_ar: notification.titleAr,
    title_en: notification.titleEn,
    body_ar: notification.bodyAr,
    body_en: notification.bodyEn,
    related_entity_type: notification.relatedEntityType ?? "",
    related_entity_id: notification.relatedEntityId ?? "",
    // A tap is handled before the app has read the row, so the picture and the
    // screen travel with the message too. An empty value is left out rather
    // than sent as "", so the app cannot read a blank as a real choice.
    ...notification.imageUrl ? {
      image_url: notification.imageUrl
    } : {},
    ...notification.destination ? {
      destination: notification.destination
    } : {}
  };
}
/// The devices a skip is logged against.
///
/// `push_deliveries.platform` only accepts ios, android and web, so a customer
/// without a single registered device is logged on the platform the app
/// registers first. The row is what the admin needs: proof the message was not
/// delivered and why, not a guess about the device.
function skipTargets(tokens) {
  return tokens.length > 0 ? tokens : [
    {
      token: "",
      platform: "android",
      locale: null
    }
  ];
}
/// The whole delivery of one notification.
export async function deliver(notification, deps) {
  const channelSkip = await marketingChannelSkip(deps.store, notification.notificationId);
  const consentSkip = channelSkip ?? await marketingSkipReason(deps.store, notification.userId, notification.type);
  const tokens = await deps.store.readTokens(notification.userId);
  const preferences = await deps.store.readPreferences(notification.userId);
  if (consentSkip) {
    for (const device of skipTargets(tokens).slice(0, MAX_TOKENS)){
      await deps.store.recordDelivery({
        notificationId: notification.notificationId,
        userId: notification.userId,
        platform: device.platform,
        status: "skipped",
        providerMessageId: null,
        error: consentSkip
      });
    }
    return {
      sent: 0,
      failed: 0,
      skipped: true,
      reason: consentSkip
    };
  }
  // A customer who never touched the switches has no row at all, and the app
  // registers a device only after the operating system granted notifications,
  // so the token itself is the opt-in. Reading a missing row as "off" is what
  // kept every message from the admin from ever reaching a phone: the switch
  // screen had never been opened, so nothing had been switched on.
  const effective = preferences ?? {
    pushEnabled: tokens.length > 0,
    orderStatus: true,
    promo: true,
    loyalty: true,
    system: true
  };
  const preferenceKey = preferenceKeyFor(notification.type);
  // The missing device comes first because it is the fact a sender cannot work
  // around: with no token there is nothing to deliver to, whatever the switches
  // say, and "no_device_token" tells the admin more than "push_disabled" does.
  const skipReason = tokens.length === 0 ? "no_device_token" : !effective.pushEnabled ? "push_disabled" : preferenceKey !== null && effective[preferenceKey] === false ? "type_disabled" : null;
  if (skipReason) {
    // A skip is a delivery state of its own, so it is written like one. Without
    // the row the admin reads "no device answered" for a customer who simply
    // switched the messages off.
    for (const device of skipTargets(tokens).slice(0, MAX_TOKENS)){
      await deps.store.recordDelivery({
        notificationId: notification.notificationId,
        userId: notification.userId,
        platform: device.platform,
        status: "skipped",
        providerMessageId: null,
        error: skipReason
      });
    }
    return {
      sent: 0,
      failed: 0,
      skipped: true,
      reason: skipReason
    };
  }
  const serviceAccount = parseServiceAccount(deps.env("FIREBASE_SERVICE_ACCOUNT"));
  if (!serviceAccount) {
    // The delivery cannot be attempted. The reason is written to the log so
    // the missing configuration is visible instead of silent.
    for (const device of tokens.slice(0, MAX_TOKENS)){
      await deps.store.recordDelivery({
        notificationId: notification.notificationId,
        userId: notification.userId,
        platform: device.platform,
        status: "failed",
        providerMessageId: null,
        error: "service_account_not_configured"
      });
    }
    return {
      sent: 0,
      failed: tokens.length,
      skipped: false,
      reason: "service_account_not_configured"
    };
  }
  let accessToken;
  try {
    accessToken = await deps.accessToken(serviceAccount);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    for (const device of tokens.slice(0, MAX_TOKENS)){
      await deps.store.recordDelivery({
        notificationId: notification.notificationId,
        userId: notification.userId,
        platform: device.platform,
        status: "failed",
        providerMessageId: null,
        error: message
      });
    }
    return {
      sent: 0,
      failed: tokens.length,
      skipped: false,
      reason: message
    };
  }
  let sent = 0;
  let failed = 0;
  for (const device of tokens.slice(0, MAX_TOKENS)){
    const message = {
      title: textFor(device.locale, notification.titleAr, notification.titleEn),
      body: textFor(device.locale, notification.bodyAr, notification.bodyEn),
      data: dataFor(notification),
      imageUrl: notification.imageUrl
    };
    const result = await deps.send(accessToken, serviceAccount.project_id, device.token, message);
    if (result.ok) {
      sent += 1;
      await deps.store.recordDelivery({
        notificationId: notification.notificationId,
        userId: notification.userId,
        platform: device.platform,
        status: "sent",
        providerMessageId: result.messageId ?? null,
        error: null
      });
      continue;
    }
    failed += 1;
    if (result.invalidToken) {
      // The token is dead: the app was uninstalled or the data was cleared.
      // Keeping it would send to it again on every notification.
      await deps.store.deleteToken(device.token);
    }
    await deps.store.recordDelivery({
      notificationId: notification.notificationId,
      userId: notification.userId,
      platform: device.platform,
      status: result.invalidToken ? "invalid_token" : "failed",
      providerMessageId: null,
      error: result.error ?? "unknown_error"
    });
  }
  return {
    sent,
    failed,
    skipped: false
  };
}
/// The Supabase side of the handler.
///
/// The service role key bypasses row level security, so the function reads
/// the rows of every customer it has to deliver to, and writes the log.
export function createSupabaseStore(url, serviceRoleKey) {
  const client = createClient(url, serviceRoleKey, {
    auth: {
      persistSession: false
    }
  });
  return {
    async readPreferences (userId) {
      const { data, error } = await client.from("notification_preferences").select("push_enabled, order_status, promo, loyalty, system").eq("user_id", userId).maybeSingle();
      if (error) throw new Error(`read preferences: ${error.message}`);
      if (!data) return null;
      return {
        pushEnabled: data.push_enabled === true,
        orderStatus: data.order_status !== false,
        promo: data.promo !== false,
        loyalty: data.loyalty !== false,
        system: data.system !== false
      };
    },
    async readTokens (userId) {
      const { data, error } = await client.from("device_tokens").select("token, platform, locale").eq("user_id", userId).limit(MAX_TOKENS);
      if (error) throw new Error(`read tokens: ${error.message}`);
      return (data ?? []).map((row)=>({
          token: row.token,
          platform: row.platform ?? "android",
          locale: row.locale ?? null
        }));
    },
    async recordDelivery (delivery) {
      const { error } = await client.from("push_deliveries").insert({
        notification_id: delivery.notificationId,
        user_id: delivery.userId,
        platform: delivery.platform,
        status: delivery.status,
        provider_message_id: delivery.providerMessageId,
        error: delivery.error
      });
      if (error) {
        // The log is a diagnostic, never a reason to fail the delivery.
        console.error("push delivery log failed:", error.message);
      }
    },
    async deleteToken (token) {
      const { error } = await client.from("device_tokens").delete().eq("token", token);
      if (error) console.error("stale token delete failed:", error.message);
    },
    async readMarketingRecipient (notificationId) {
      const { data, error } = await client.schema("marketing").from("campaign_recipients").select("channel, purpose").eq("notification_id", notificationId).maybeSingle();
      if (error || !data) return null;
      return {
        channel: data.channel,
        purpose: data.purpose
      };
    },
    async readMarketingConsent (userId, channel, purpose) {
      const { data, error } = await client.schema("marketing").from("consent_states").select("status").eq("user_id", userId).eq("channel", channel).eq("purpose", purpose).maybeSingle();
      if (error) return {
        status: "missing"
      };
      if (!data) return {
        status: "missing"
      };
      return {
        status: data.status === "granted" ? "granted" : "revoked"
      };
    }
  };
}
function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json"
    }
  });
}
function fail(code, status, detail) {
  return jsonResponse({
    error: code,
    detail: detail ?? null
  }, status);
}
/// The entry point of the function.
export async function handleRequest(req, deps) {
  if (req.method !== "POST") {
    return fail("method_not_allowed", 405);
  }
  const env = deps?.env ?? ((name)=>Deno.env.get(name));
  const expected = env("PUSH_WEBHOOK_SECRET") ?? "";
  const provided = req.headers.get("x-push-secret") ?? "";
  if (!expected || provided !== expected) {
    return fail("unauthorized", 401);
  }
  let body = null;
  try {
    body = await req.json();
  } catch  {
    return fail("invalid_json", 400);
  }
  const notification = parseNotification(body, storageHostOf(env("SUPABASE_URL")));
  if (!notification) {
    return fail("invalid_payload", 400);
  }
  const url = env("SUPABASE_URL") ?? "";
  const serviceRoleKey = env("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const store = deps?.store ?? createSupabaseStore(url, serviceRoleKey);
  const resolved = {
    env,
    fetch: deps?.fetch ?? fetch,
    store,
    send: deps?.send ?? sendToToken,
    accessToken: deps?.accessToken ?? ((serviceAccount)=>createAccessToken(serviceAccount))
  };
  try {
    const result = await deliver(notification, resolved);
    console.log(`push ${notification.notificationId} -> sent=${result.sent} failed=${result.failed} skipped=${result.skipped}`);
    return jsonResponse(result);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error("push delivery failed:", message);
    // The notification itself is already stored, so a failure here is not an
    // error of the caller: the database must not retry it forever.
    return jsonResponse({
      sent: 0,
      failed: 0,
      skipped: true,
      reason: message
    });
  }
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9zZW5kLXB1c2gvaGFuZGxlci50cyJdLCJzb3VyY2VzQ29udGVudCI6WyIvLyBTdXBhYmFzZSBFZGdlIEZ1bmN0aW9uOiBzZW5kLXB1c2gg4oCUIGhhbmRsZXJcclxuLy9cclxuLy8gRGVsaXZlcnMgb25lIGluLWFwcCBub3RpZmljYXRpb24gdG8gdGhlIGRldmljZXMgb2YgdGhlIGN1c3RvbWVyIGl0IGJlbG9uZ3NcclxuLy8gdG8sIHRocm91Z2ggRmlyZWJhc2UgQ2xvdWQgTWVzc2FnaW5nLlxyXG4vL1xyXG4vLyBUaGUgY2FsbGVyIGlzIHRoZSBkYXRhYmFzZSwgbm90IHRoZSBhcHA6IHRoZSB0cmlnZ2VyXHJcbi8vIGVuZ2FnZW1lbnQuZGlzcGF0Y2hfcHVzaF9ub3RpZmljYXRpb24oKSBxdWV1ZXMgdGhlIHJlcXVlc3QgdGhyb3VnaCBwZ19uZXRcclxuLy8gd2hlbiBhIHJvdyBpcyBpbnNlcnRlZCBpbnRvIGVuZ2FnZW1lbnQubm90aWZpY2F0aW9ucy4gQmVjYXVzZSB0aGUgY2FsbGVyXHJcbi8vIGlzIG5vdCBhIHNpZ25lZC1pbiBjdXN0b21lciwgdGhlIGZ1bmN0aW9uIGlzIGRlcGxveWVkIHdpdGggLS1uby12ZXJpZnktand0XHJcbi8vIGFuZCBjaGVja3MgYSBzaGFyZWQgc2VjcmV0IGluc3RlYWQuXHJcbi8vXHJcbi8vIFRoZSBpbi1hcHAgcmVjb3JkIGlzIHRoZSBzb3VyY2Ugb2YgdHJ1dGguIFRoaXMgZnVuY3Rpb24gb25seSBkZWxpdmVycyBpdDpcclxuLy8gd2hlbiBpdCBmYWlscywgdGhlIGN1c3RvbWVyIHN0aWxsIGZpbmRzIHRoZSBub3RpZmljYXRpb24gaW4gdGhlIGFwcCwgYW5kXHJcbi8vIGVuZ2FnZW1lbnQucHVzaF9kZWxpdmVyaWVzIGtlZXBzIHRoZSByZWFzb24uXHJcbi8vXHJcbi8vIFRoZSBjYW1wYWlnbiBwaWN0dXJlIGFuZCB0aGUgc2NyZWVuIGEgdGFwIG9wZW5zIHJpZGUgaW5zaWRlIHRoZSBgcGF5bG9hZGBcclxuLy8gY29sdW1uIHRoZSBkYXRhYmFzZSBhbHJlYWR5IGhhbmRzIG92ZXIsIHNvIG5laXRoZXIgbmVlZHMgYSBuZXcgY29sdW1uLlxyXG4vL1xyXG4vLyBTZWNyZXRzIChzZXQgdGhlbSB3aXRoIGBzdXBhYmFzZSBzZWNyZXRzIHNldGApOlxyXG4vLyAgIFBVU0hfV0VCSE9PS19TRUNSRVQgICAgIC0gc2hhcmVkIHdpdGggdGhlIGRhdGFiYXNlIHRyaWdnZXIgKGtlcHQgaW4gVmF1bHQpXHJcbi8vICAgRklSRUJBU0VfU0VSVklDRV9BQ0NPVU5UIC0gdGhlIHNlcnZpY2UgYWNjb3VudCBrZXkgZmlsZSBvZiB0aGUgRmlyZWJhc2UgcHJvamVjdFxyXG5cclxuaW1wb3J0IHsgY3JlYXRlQ2xpZW50IH0gZnJvbSBcImh0dHBzOi8vZXNtLnNoL0BzdXBhYmFzZS9zdXBhYmFzZS1qc0AyXCI7XHJcbmltcG9ydCB7XHJcbiAgY3JlYXRlQWNjZXNzVG9rZW4sXHJcbiAgcGFyc2VTZXJ2aWNlQWNjb3VudCxcclxuICBzZW5kVG9Ub2tlbixcclxuICB0eXBlIEZjbU1lc3NhZ2UsXHJcbiAgdHlwZSBGY21TZW5kUmVzdWx0LFxyXG4gIHR5cGUgU2VydmljZUFjY291bnQsXHJcbn0gZnJvbSBcIi4uL19zaGFyZWQvZmNtLnRzXCI7XHJcbmltcG9ydCB7XHJcbiAgcHVibGljSW1hZ2VVcmxPZixcclxuICBzdG9yYWdlSG9zdE9mLFxyXG59IGZyb20gXCIuLi9fc2hhcmVkL3N0b3JhZ2VfdXJsLnRzXCI7XHJcblxyXG4vLy8gVGhlIG5vdGlmaWNhdGlvbiBhcyB0aGUgZGF0YWJhc2UgaGFuZHMgaXQgb3Zlci5cclxuZXhwb3J0IHR5cGUgUHVzaE5vdGlmaWNhdGlvbiA9IHtcclxuICBub3RpZmljYXRpb25JZDogc3RyaW5nO1xyXG4gIHVzZXJJZDogc3RyaW5nO1xyXG4gIHR5cGU6IHN0cmluZztcclxuICB0aXRsZUFyOiBzdHJpbmc7XHJcbiAgdGl0bGVFbjogc3RyaW5nO1xyXG4gIGJvZHlBcjogc3RyaW5nO1xyXG4gIGJvZHlFbjogc3RyaW5nO1xyXG4gIHJlbGF0ZWRFbnRpdHlUeXBlOiBzdHJpbmcgfCBudWxsO1xyXG4gIHJlbGF0ZWRFbnRpdHlJZDogc3RyaW5nIHwgbnVsbDtcclxuICAvLy8gVGhlIHB1YmxpYyBwaWN0dXJlIG9mIHRoZSBjYW1wYWlnbiwgYWxyZWFkeSBjaGVja2VkIGJ5IFtwdXNoSW1hZ2VVcmxPZl0uXHJcbiAgaW1hZ2VVcmw6IHN0cmluZyB8IG51bGw7XHJcbiAgLy8vIFRoZSBzY3JlZW4gdGhlIGFwcCBvcGVucyBvbiBhIHRhcCwgYXMgYSBjb2RlIHRoZSBhcHAga25vd3MuXHJcbiAgZGVzdGluYXRpb246IHN0cmluZyB8IG51bGw7XHJcbn07XHJcblxyXG4vLy8gVGhlIHB1c2ggc3dpdGNoZXMgb2Ygb25lIGN1c3RvbWVyLlxyXG5leHBvcnQgdHlwZSBQdXNoUHJlZmVyZW5jZXMgPSB7XHJcbiAgcHVzaEVuYWJsZWQ6IGJvb2xlYW47XHJcbiAgb3JkZXJTdGF0dXM6IGJvb2xlYW47XHJcbiAgcHJvbW86IGJvb2xlYW47XHJcbiAgbG95YWx0eTogYm9vbGVhbjtcclxuICBzeXN0ZW06IGJvb2xlYW47XHJcbn07XHJcblxyXG4vLy8gT25lIGRldmljZSB0aGF0IGNhbiByZWNlaXZlIGEgcHVzaC5cclxuZXhwb3J0IHR5cGUgRGV2aWNlVG9rZW4gPSB7XHJcbiAgdG9rZW46IHN0cmluZztcclxuICBwbGF0Zm9ybTogc3RyaW5nO1xyXG4gIGxvY2FsZTogc3RyaW5nIHwgbnVsbDtcclxufTtcclxuXHJcbi8vLyBPbmUgZGVsaXZlcnkgYXR0ZW1wdCwgd3JpdHRlbiB0byBlbmdhZ2VtZW50LnB1c2hfZGVsaXZlcmllcy5cclxuZXhwb3J0IHR5cGUgRGVsaXZlcnlSZWNvcmQgPSB7XHJcbiAgbm90aWZpY2F0aW9uSWQ6IHN0cmluZyB8IG51bGw7XHJcbiAgdXNlcklkOiBzdHJpbmc7XHJcbiAgcGxhdGZvcm06IHN0cmluZztcclxuICBzdGF0dXM6IFwic2VudFwiIHwgXCJmYWlsZWRcIiB8IFwic2tpcHBlZFwiIHwgXCJpbnZhbGlkX3Rva2VuXCI7XHJcbiAgcHJvdmlkZXJNZXNzYWdlSWQ6IHN0cmluZyB8IG51bGw7XHJcbiAgZXJyb3I6IHN0cmluZyB8IG51bGw7XHJcbn07XHJcblxyXG4vLy8gRXZlcnl0aGluZyB0aGUgaGFuZGxlciBuZWVkcyBmcm9tIHRoZSBvdXRzaWRlIHdvcmxkLlxyXG4vLy9cclxuLy8vIFRoZSBzdG9yZSBpcyBhbiBpbnRlcmZhY2Ugc28gdGhlIGJlaGF2aW91ciBjYW4gYmUgdGVzdGVkIHdpdGhvdXQgYVxyXG4vLy8gZGF0YWJhc2UsIGFuZCB0aGUgZmV0Y2hlciBpcyBpbmplY3RlZCBzbyBubyByZXF1ZXN0IGxlYXZlcyB0aGUgbWFjaGluZVxyXG4vLy8gZHVyaW5nIGEgdGVzdC5cclxuZXhwb3J0IHR5cGUgUHVzaERlcHMgPSB7XHJcbiAgZW52OiAobmFtZTogc3RyaW5nKSA9PiBzdHJpbmcgfCB1bmRlZmluZWQ7XHJcbiAgZmV0Y2g6IHR5cGVvZiBmZXRjaDtcclxuICBzdG9yZTogUHVzaFN0b3JlO1xyXG4gIC8vLyBTZW5kcyBvbmUgbWVzc2FnZSB0byBvbmUgdG9rZW4uXHJcbiAgc2VuZDogKFxyXG4gICAgYWNjZXNzVG9rZW46IHN0cmluZyxcclxuICAgIHByb2plY3RJZDogc3RyaW5nLFxyXG4gICAgdG9rZW46IHN0cmluZyxcclxuICAgIG1lc3NhZ2U6IEZjbU1lc3NhZ2UsXHJcbiAgKSA9PiBQcm9taXNlPEZjbVNlbmRSZXN1bHQ+O1xyXG4gIC8vLyBFeGNoYW5nZXMgdGhlIHNlcnZpY2UgYWNjb3VudCBmb3IgYW4gYWNjZXNzIHRva2VuLlxyXG4gIGFjY2Vzc1Rva2VuOiAoc2VydmljZUFjY291bnQ6IFNlcnZpY2VBY2NvdW50KSA9PiBQcm9taXNlPHN0cmluZz47XHJcbn07XHJcblxyXG5leHBvcnQgdHlwZSBNYXJrZXRpbmdDb25zZW50U3RhdHVzID0gXCJncmFudGVkXCIgfCBcInJldm9rZWRcIiB8IFwibWlzc2luZ1wiO1xyXG5cclxuZXhwb3J0IHR5cGUgTWFya2V0aW5nQ29uc2VudENoZWNrID0ge1xyXG4gIHN0YXR1czogTWFya2V0aW5nQ29uc2VudFN0YXR1cztcclxufTtcclxuXHJcbi8vLyBUaGUgZGF0YWJhc2Ugc2lkZSBvZiB0aGUgaGFuZGxlci5cclxuZXhwb3J0IHR5cGUgUHVzaFN0b3JlID0ge1xyXG4gIHJlYWRQcmVmZXJlbmNlczogKHVzZXJJZDogc3RyaW5nKSA9PiBQcm9taXNlPFB1c2hQcmVmZXJlbmNlcyB8IG51bGw+O1xyXG4gIHJlYWRUb2tlbnM6ICh1c2VySWQ6IHN0cmluZykgPT4gUHJvbWlzZTxEZXZpY2VUb2tlbltdPjtcclxuICByZWNvcmREZWxpdmVyeTogKGRlbGl2ZXJ5OiBEZWxpdmVyeVJlY29yZCkgPT4gUHJvbWlzZTx2b2lkPjtcclxuICBkZWxldGVUb2tlbjogKHRva2VuOiBzdHJpbmcpID0+IFByb21pc2U8dm9pZD47XHJcbiAgLy8vIEV4cGxpY2l0IG1hcmtldGluZyBjb25zZW50IGZvciBwdXNoLiBBYnNlbnQgc3RvcmUgc3VwcG9ydCBtZWFucyBtaXNzaW5nLlxyXG4gIHJlYWRNYXJrZXRpbmdDb25zZW50PzogKFxyXG4gICAgdXNlcklkOiBzdHJpbmcsXHJcbiAgICBjaGFubmVsOiBcInB1c2hcIixcclxuICAgIHB1cnBvc2U6IFwicHJvbW90aW9uc1wiIHwgXCJsb3lhbHR5X21hcmtldGluZ1wiLFxyXG4gICkgPT4gUHJvbWlzZTxNYXJrZXRpbmdDb25zZW50Q2hlY2s+O1xyXG4gIHJlYWRNYXJrZXRpbmdSZWNpcGllbnQ/OiAoXHJcbiAgICBub3RpZmljYXRpb25JZDogc3RyaW5nLFxyXG4gICkgPT4gUHJvbWlzZTx7IGNoYW5uZWw6IHN0cmluZzsgcHVycG9zZTogc3RyaW5nIH0gfCBudWxsPjtcclxufTtcclxuXHJcbmFzeW5jIGZ1bmN0aW9uIG1hcmtldGluZ0NoYW5uZWxTa2lwKFxyXG4gIHN0b3JlOiBQdXNoU3RvcmUsXHJcbiAgbm90aWZpY2F0aW9uSWQ6IHN0cmluZyxcclxuKTogUHJvbWlzZTxzdHJpbmcgfCBudWxsPiB7XHJcbiAgaWYgKCFzdG9yZS5yZWFkTWFya2V0aW5nUmVjaXBpZW50KSByZXR1cm4gbnVsbDtcclxuICBjb25zdCByZWNpcGllbnQgPSBhd2FpdCBzdG9yZS5yZWFkTWFya2V0aW5nUmVjaXBpZW50KG5vdGlmaWNhdGlvbklkKTtcclxuICBpZiAoIXJlY2lwaWVudCkgcmV0dXJuIG51bGw7XHJcbiAgcmV0dXJuIHJlY2lwaWVudC5jaGFubmVsID09PSBcInB1c2hcIiA/IG51bGwgOiBcImNoYW5uZWxfbm90X3RhcmdldGVkXCI7XHJcbn1cclxuXHJcbmZ1bmN0aW9uIG1hcmtldGluZ1B1cnBvc2VGb3IodHlwZTogc3RyaW5nKTogXCJwcm9tb3Rpb25zXCIgfCBcImxveWFsdHlfbWFya2V0aW5nXCIgfCBudWxsIHtcclxuICBpZiAodHlwZSA9PT0gXCJwcm9tb1wiKSByZXR1cm4gXCJwcm9tb3Rpb25zXCI7XHJcbiAgaWYgKHR5cGUgPT09IFwibG95YWx0eVwiKSByZXR1cm4gXCJsb3lhbHR5X21hcmtldGluZ1wiO1xyXG4gIHJldHVybiBudWxsO1xyXG59XHJcblxyXG5hc3luYyBmdW5jdGlvbiBtYXJrZXRpbmdTa2lwUmVhc29uKFxyXG4gIHN0b3JlOiBQdXNoU3RvcmUsXHJcbiAgdXNlcklkOiBzdHJpbmcsXHJcbiAgdHlwZTogc3RyaW5nLFxyXG4pOiBQcm9taXNlPHN0cmluZyB8IG51bGw+IHtcclxuICBjb25zdCBwdXJwb3NlID0gbWFya2V0aW5nUHVycG9zZUZvcih0eXBlKTtcclxuICBpZiAoIXB1cnBvc2UpIHJldHVybiBudWxsO1xyXG4gIGlmICghc3RvcmUucmVhZE1hcmtldGluZ0NvbnNlbnQpIHJldHVybiBcIm1hcmtldGluZ19jb25zZW50X3JlcXVpcmVkXCI7XHJcbiAgY29uc3QgY2hlY2sgPSBhd2FpdCBzdG9yZS5yZWFkTWFya2V0aW5nQ29uc2VudCh1c2VySWQsIFwicHVzaFwiLCBwdXJwb3NlKTtcclxuICBpZiAoY2hlY2suc3RhdHVzID09PSBcImdyYW50ZWRcIikgcmV0dXJuIG51bGw7XHJcbiAgcmV0dXJuIGNoZWNrLnN0YXR1cyA9PT0gXCJyZXZva2VkXCJcclxuICAgID8gXCJtYXJrZXRpbmdfY29uc2VudF9yZXZva2VkXCJcclxuICAgIDogXCJtYXJrZXRpbmdfY29uc2VudF9yZXF1aXJlZFwiO1xyXG59XHJcblxyXG5leHBvcnQgdHlwZSBIYW5kbGVSZXN1bHQgPSB7XHJcbiAgc2VudDogbnVtYmVyO1xyXG4gIGZhaWxlZDogbnVtYmVyO1xyXG4gIHNraXBwZWQ6IGJvb2xlYW47XHJcbiAgcmVhc29uPzogc3RyaW5nO1xyXG59O1xyXG5cclxuY29uc3QgTUFYX1RPS0VOUyA9IDEwMDtcclxuXHJcbi8vLyBUaGUgdHlwZSBvZiB0aGUgbm90aWZpY2F0aW9uIGRlY2lkZXMgd2hpY2ggc3dpdGNoIGFwcGxpZXMuXHJcbmZ1bmN0aW9uIHByZWZlcmVuY2VLZXlGb3IodHlwZTogc3RyaW5nKToga2V5b2YgUHVzaFByZWZlcmVuY2VzIHwgbnVsbCB7XHJcbiAgc3dpdGNoICh0eXBlKSB7XHJcbiAgICBjYXNlIFwib3JkZXJfc3RhdHVzXCI6XHJcbiAgICAgIHJldHVybiBcIm9yZGVyU3RhdHVzXCI7XHJcbiAgICBjYXNlIFwicHJvbW9cIjpcclxuICAgICAgcmV0dXJuIFwicHJvbW9cIjtcclxuICAgIGNhc2UgXCJsb3lhbHR5XCI6XHJcbiAgICAgIHJldHVybiBcImxveWFsdHlcIjtcclxuICAgIGNhc2UgXCJzeXN0ZW1cIjpcclxuICAgICAgcmV0dXJuIFwic3lzdGVtXCI7XHJcbiAgICBkZWZhdWx0OlxyXG4gICAgICByZXR1cm4gbnVsbDtcclxuICB9XHJcbn1cclxuXHJcbi8vLyBQaWNrcyB0aGUgdGV4dCBvZiB0aGUgbGFuZ3VhZ2UgdGhlIGRldmljZSByZWFkcy5cclxuZnVuY3Rpb24gdGV4dEZvcihcclxuICBsb2NhbGU6IHN0cmluZyB8IG51bGwsXHJcbiAgYXJhYmljOiBzdHJpbmcsXHJcbiAgZW5nbGlzaDogc3RyaW5nLFxyXG4pOiBzdHJpbmcge1xyXG4gIGNvbnN0IHdhbnRzQXJhYmljID0gKGxvY2FsZSA/PyBcIlwiKS50b0xvd2VyQ2FzZSgpLnN0YXJ0c1dpdGgoXCJhclwiKTtcclxuICBjb25zdCBwcmltYXJ5ID0gd2FudHNBcmFiaWMgPyBhcmFiaWMgOiBlbmdsaXNoO1xyXG4gIGNvbnN0IHNlY29uZGFyeSA9IHdhbnRzQXJhYmljID8gZW5nbGlzaCA6IGFyYWJpYztcclxuICByZXR1cm4gcHJpbWFyeS50cmltKCkgfHwgc2Vjb25kYXJ5LnRyaW0oKTtcclxufVxyXG5cclxuLy8vIFdoaWNoIHBpY3R1cmUgbWF5IHRyYXZlbCB0byBhIGRldmljZSBpcyBhIHJ1bGUgdGhlIG1haWwgY2hhbm5lbCBuZWVkcyBpblxyXG4vLy8gZXhhY3RseSB0aGUgc2FtZSBmb3JtLCBzbyBpdCBsaXZlcyBpbiBvbmUgc2hhcmVkIGZpbGUuIFRoZSBuYW1lIHRoZSBwdXNoXHJcbi8vLyBoYXMgYWx3YXlzIHVzZWQgc3RheXMgaGVyZSwgc28gaXRzIGNhbGxlcnMgYW5kIGl0cyB0ZXN0cyBhcmUgdW50b3VjaGVkLlxyXG5leHBvcnQgY29uc3QgcHVzaEltYWdlVXJsT2YgPSBwdWJsaWNJbWFnZVVybE9mO1xyXG5leHBvcnQgeyBzdG9yYWdlSG9zdE9mIH07XHJcblxyXG4vLy8gVGhlIHNjcmVlbiBjb2RlIG9mIGEgY2FtcGFpZ24sIG9yIG51bGwgd2hlbiBpdCBpcyBub3QgYSB1c2FibGUgb25lLlxyXG4vLy9cclxuLy8vIFRoZSBhcHAgb3ducyB0aGUgbGlzdCBvZiBzY3JlZW5zIGl0IGNhbiBvcGVuOyB0aGlzIG9ubHkga2VlcHMgYSB3aWxkIHN0cmluZ1xyXG4vLy8gb3V0IG9mIHRoZSBwYXlsb2FkIHNvIGEgY2FtcGFpZ24gY2Fubm90IHNtdWdnbGUgYSBuYXZpZ2F0aW9uIHBhdGguXHJcbmV4cG9ydCBmdW5jdGlvbiBkZXN0aW5hdGlvbk9mKHJhdzogdW5rbm93bik6IHN0cmluZyB8IG51bGwge1xyXG4gIGlmICh0eXBlb2YgcmF3ICE9PSBcInN0cmluZ1wiKSByZXR1cm4gbnVsbDtcclxuICBjb25zdCB0ZXh0ID0gcmF3LnRyaW0oKS50b0xvd2VyQ2FzZSgpO1xyXG4gIHJldHVybiAvXlthLXowLTlfLV17MSw2NH0kLy50ZXN0KHRleHQpID8gdGV4dCA6IG51bGw7XHJcbn1cclxuXHJcbi8vLyBSZWFkcyB0aGUgbm90aWZpY2F0aW9uIG91dCBvZiB0aGUgcmVxdWVzdCBib2R5LlxyXG5leHBvcnQgZnVuY3Rpb24gcGFyc2VOb3RpZmljYXRpb24oXHJcbiAgYm9keTogYW55LFxyXG4gIGFsbG93ZWRJbWFnZUhvc3Q6IHN0cmluZyB8IG51bGwgPSBudWxsLFxyXG4pOiBQdXNoTm90aWZpY2F0aW9uIHwgbnVsbCB7XHJcbiAgaWYgKCFib2R5IHx8IHR5cGVvZiBib2R5ICE9PSBcIm9iamVjdFwiKSByZXR1cm4gbnVsbDtcclxuICBjb25zdCBub3RpZmljYXRpb25JZCA9IGJvZHkubm90aWZpY2F0aW9uX2lkID8/IGJvZHkubm90aWZpY2F0aW9uSWQ7XHJcbiAgY29uc3QgdXNlcklkID0gYm9keS51c2VyX2lkID8/IGJvZHkudXNlcklkO1xyXG4gIGlmICh0eXBlb2Ygbm90aWZpY2F0aW9uSWQgIT09IFwic3RyaW5nXCIgfHwgdHlwZW9mIHVzZXJJZCAhPT0gXCJzdHJpbmdcIikgcmV0dXJuIG51bGw7XHJcbiAgY29uc3QgcGF5bG9hZCA9IGJvZHkucGF5bG9hZCAmJiB0eXBlb2YgYm9keS5wYXlsb2FkID09PSBcIm9iamVjdFwiXHJcbiAgICA/IGJvZHkucGF5bG9hZFxyXG4gICAgOiB7fTtcclxuICByZXR1cm4ge1xyXG4gICAgbm90aWZpY2F0aW9uSWQsXHJcbiAgICB1c2VySWQsXHJcbiAgICB0eXBlOiB0eXBlb2YgYm9keS50eXBlID09PSBcInN0cmluZ1wiID8gYm9keS50eXBlIDogXCJzeXN0ZW1cIixcclxuICAgIHRpdGxlQXI6IHR5cGVvZiBib2R5LnRpdGxlX2FyID09PSBcInN0cmluZ1wiID8gYm9keS50aXRsZV9hciA6IFwiXCIsXHJcbiAgICB0aXRsZUVuOiB0eXBlb2YgYm9keS50aXRsZV9lbiA9PT0gXCJzdHJpbmdcIiA/IGJvZHkudGl0bGVfZW4gOiBcIlwiLFxyXG4gICAgYm9keUFyOiB0eXBlb2YgYm9keS5ib2R5X2FyID09PSBcInN0cmluZ1wiID8gYm9keS5ib2R5X2FyIDogXCJcIixcclxuICAgIGJvZHlFbjogdHlwZW9mIGJvZHkuYm9keV9lbiA9PT0gXCJzdHJpbmdcIiA/IGJvZHkuYm9keV9lbiA6IFwiXCIsXHJcbiAgICByZWxhdGVkRW50aXR5VHlwZTpcclxuICAgICAgdHlwZW9mIGJvZHkucmVsYXRlZF9lbnRpdHlfdHlwZSA9PT0gXCJzdHJpbmdcIlxyXG4gICAgICAgID8gYm9keS5yZWxhdGVkX2VudGl0eV90eXBlXHJcbiAgICAgICAgOiBudWxsLFxyXG4gICAgcmVsYXRlZEVudGl0eUlkOlxyXG4gICAgICB0eXBlb2YgYm9keS5yZWxhdGVkX2VudGl0eV9pZCA9PT0gXCJzdHJpbmdcIiA/IGJvZHkucmVsYXRlZF9lbnRpdHlfaWQgOiBudWxsLFxyXG4gICAgaW1hZ2VVcmw6IHB1c2hJbWFnZVVybE9mKHBheWxvYWQuaW1hZ2VfdXJsLCBhbGxvd2VkSW1hZ2VIb3N0KSxcclxuICAgIGRlc3RpbmF0aW9uOiBkZXN0aW5hdGlvbk9mKHBheWxvYWQuZGVzdGluYXRpb24pLFxyXG4gIH07XHJcbn1cclxuXHJcbi8vLyBUaGUgZGF0YSBwYXlsb2FkIHRoYXQgdHJhdmVscyB3aXRoIHRoZSBtZXNzYWdlLlxyXG4vLy9cclxuLy8vIEZDTSBvbmx5IGFjY2VwdHMgc3RyaW5ncywgc28gZXZlcnkgdmFsdWUgaXMgc3RyaW5naWZpZWQuIFRoZSBhcHAgcmVhZHMgdGhlXHJcbi8vLyBub3RpZmljYXRpb24gaWQgZnJvbSBoZXJlIHRvIG9wZW4gdGhlIHJpZ2h0IHNjcmVlbiwgYW5kIGl0IHJlLXJlYWRzIHRoZVxyXG4vLy8gcm93IGZyb20gdGhlIGRhdGFiYXNlLCBzbyB0aGUgdGV4dCBpbiB0aGUgcGF5bG9hZCBpcyBvbmx5IGEgZmFsbGJhY2suXHJcbmZ1bmN0aW9uIGRhdGFGb3Iobm90aWZpY2F0aW9uOiBQdXNoTm90aWZpY2F0aW9uKTogUmVjb3JkPHN0cmluZywgc3RyaW5nPiB7XHJcbiAgcmV0dXJuIHtcclxuICAgIG5vdGlmaWNhdGlvbl9pZDogbm90aWZpY2F0aW9uLm5vdGlmaWNhdGlvbklkLFxyXG4gICAgdHlwZTogbm90aWZpY2F0aW9uLnR5cGUsXHJcbiAgICB0aXRsZV9hcjogbm90aWZpY2F0aW9uLnRpdGxlQXIsXHJcbiAgICB0aXRsZV9lbjogbm90aWZpY2F0aW9uLnRpdGxlRW4sXHJcbiAgICBib2R5X2FyOiBub3RpZmljYXRpb24uYm9keUFyLFxyXG4gICAgYm9keV9lbjogbm90aWZpY2F0aW9uLmJvZHlFbixcclxuICAgIHJlbGF0ZWRfZW50aXR5X3R5cGU6IG5vdGlmaWNhdGlvbi5yZWxhdGVkRW50aXR5VHlwZSA/PyBcIlwiLFxyXG4gICAgcmVsYXRlZF9lbnRpdHlfaWQ6IG5vdGlmaWNhdGlvbi5yZWxhdGVkRW50aXR5SWQgPz8gXCJcIixcclxuICAgIC8vIEEgdGFwIGlzIGhhbmRsZWQgYmVmb3JlIHRoZSBhcHAgaGFzIHJlYWQgdGhlIHJvdywgc28gdGhlIHBpY3R1cmUgYW5kIHRoZVxyXG4gICAgLy8gc2NyZWVuIHRyYXZlbCB3aXRoIHRoZSBtZXNzYWdlIHRvby4gQW4gZW1wdHkgdmFsdWUgaXMgbGVmdCBvdXQgcmF0aGVyXHJcbiAgICAvLyB0aGFuIHNlbnQgYXMgXCJcIiwgc28gdGhlIGFwcCBjYW5ub3QgcmVhZCBhIGJsYW5rIGFzIGEgcmVhbCBjaG9pY2UuXHJcbiAgICAuLi4obm90aWZpY2F0aW9uLmltYWdlVXJsID8geyBpbWFnZV91cmw6IG5vdGlmaWNhdGlvbi5pbWFnZVVybCB9IDoge30pLFxyXG4gICAgLi4uKG5vdGlmaWNhdGlvbi5kZXN0aW5hdGlvblxyXG4gICAgICA/IHsgZGVzdGluYXRpb246IG5vdGlmaWNhdGlvbi5kZXN0aW5hdGlvbiB9XHJcbiAgICAgIDoge30pLFxyXG4gIH07XHJcbn1cclxuXHJcbi8vLyBUaGUgZGV2aWNlcyBhIHNraXAgaXMgbG9nZ2VkIGFnYWluc3QuXHJcbi8vL1xyXG4vLy8gYHB1c2hfZGVsaXZlcmllcy5wbGF0Zm9ybWAgb25seSBhY2NlcHRzIGlvcywgYW5kcm9pZCBhbmQgd2ViLCBzbyBhIGN1c3RvbWVyXHJcbi8vLyB3aXRob3V0IGEgc2luZ2xlIHJlZ2lzdGVyZWQgZGV2aWNlIGlzIGxvZ2dlZCBvbiB0aGUgcGxhdGZvcm0gdGhlIGFwcFxyXG4vLy8gcmVnaXN0ZXJzIGZpcnN0LiBUaGUgcm93IGlzIHdoYXQgdGhlIGFkbWluIG5lZWRzOiBwcm9vZiB0aGUgbWVzc2FnZSB3YXMgbm90XHJcbi8vLyBkZWxpdmVyZWQgYW5kIHdoeSwgbm90IGEgZ3Vlc3MgYWJvdXQgdGhlIGRldmljZS5cclxuZnVuY3Rpb24gc2tpcFRhcmdldHModG9rZW5zOiBEZXZpY2VUb2tlbltdKTogRGV2aWNlVG9rZW5bXSB7XHJcbiAgcmV0dXJuIHRva2Vucy5sZW5ndGggPiAwXHJcbiAgICA/IHRva2Vuc1xyXG4gICAgOiBbeyB0b2tlbjogXCJcIiwgcGxhdGZvcm06IFwiYW5kcm9pZFwiLCBsb2NhbGU6IG51bGwgfV07XHJcbn1cclxuXHJcbi8vLyBUaGUgd2hvbGUgZGVsaXZlcnkgb2Ygb25lIG5vdGlmaWNhdGlvbi5cclxuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIGRlbGl2ZXIoXHJcbiAgbm90aWZpY2F0aW9uOiBQdXNoTm90aWZpY2F0aW9uLFxyXG4gIGRlcHM6IFB1c2hEZXBzLFxyXG4pOiBQcm9taXNlPEhhbmRsZVJlc3VsdD4ge1xyXG4gIGNvbnN0IGNoYW5uZWxTa2lwID0gYXdhaXQgbWFya2V0aW5nQ2hhbm5lbFNraXAoZGVwcy5zdG9yZSwgbm90aWZpY2F0aW9uLm5vdGlmaWNhdGlvbklkKTtcclxuICBjb25zdCBjb25zZW50U2tpcCA9IGNoYW5uZWxTa2lwID8/IGF3YWl0IG1hcmtldGluZ1NraXBSZWFzb24oZGVwcy5zdG9yZSwgbm90aWZpY2F0aW9uLnVzZXJJZCwgbm90aWZpY2F0aW9uLnR5cGUpO1xyXG4gIGNvbnN0IHRva2VucyA9IGF3YWl0IGRlcHMuc3RvcmUucmVhZFRva2Vucyhub3RpZmljYXRpb24udXNlcklkKTtcclxuICBjb25zdCBwcmVmZXJlbmNlcyA9IGF3YWl0IGRlcHMuc3RvcmUucmVhZFByZWZlcmVuY2VzKG5vdGlmaWNhdGlvbi51c2VySWQpO1xyXG4gIGlmIChjb25zZW50U2tpcCkge1xyXG4gICAgZm9yIChjb25zdCBkZXZpY2Ugb2Ygc2tpcFRhcmdldHModG9rZW5zKS5zbGljZSgwLCBNQVhfVE9LRU5TKSkge1xyXG4gICAgICBhd2FpdCBkZXBzLnN0b3JlLnJlY29yZERlbGl2ZXJ5KHtcclxuICAgICAgICBub3RpZmljYXRpb25JZDogbm90aWZpY2F0aW9uLm5vdGlmaWNhdGlvbklkLFxyXG4gICAgICAgIHVzZXJJZDogbm90aWZpY2F0aW9uLnVzZXJJZCxcclxuICAgICAgICBwbGF0Zm9ybTogZGV2aWNlLnBsYXRmb3JtLFxyXG4gICAgICAgIHN0YXR1czogXCJza2lwcGVkXCIsXHJcbiAgICAgICAgcHJvdmlkZXJNZXNzYWdlSWQ6IG51bGwsXHJcbiAgICAgICAgZXJyb3I6IGNvbnNlbnRTa2lwLFxyXG4gICAgICB9KTtcclxuICAgIH1cclxuICAgIHJldHVybiB7IHNlbnQ6IDAsIGZhaWxlZDogMCwgc2tpcHBlZDogdHJ1ZSwgcmVhc29uOiBjb25zZW50U2tpcCB9O1xyXG4gIH1cclxuICAvLyBBIGN1c3RvbWVyIHdobyBuZXZlciB0b3VjaGVkIHRoZSBzd2l0Y2hlcyBoYXMgbm8gcm93IGF0IGFsbCwgYW5kIHRoZSBhcHBcclxuICAvLyByZWdpc3RlcnMgYSBkZXZpY2Ugb25seSBhZnRlciB0aGUgb3BlcmF0aW5nIHN5c3RlbSBncmFudGVkIG5vdGlmaWNhdGlvbnMsXHJcbiAgLy8gc28gdGhlIHRva2VuIGl0c2VsZiBpcyB0aGUgb3B0LWluLiBSZWFkaW5nIGEgbWlzc2luZyByb3cgYXMgXCJvZmZcIiBpcyB3aGF0XHJcbiAgLy8ga2VwdCBldmVyeSBtZXNzYWdlIGZyb20gdGhlIGFkbWluIGZyb20gZXZlciByZWFjaGluZyBhIHBob25lOiB0aGUgc3dpdGNoXHJcbiAgLy8gc2NyZWVuIGhhZCBuZXZlciBiZWVuIG9wZW5lZCwgc28gbm90aGluZyBoYWQgYmVlbiBzd2l0Y2hlZCBvbi5cclxuICBjb25zdCBlZmZlY3RpdmU6IFB1c2hQcmVmZXJlbmNlcyA9IHByZWZlcmVuY2VzID8/IHtcclxuICAgIHB1c2hFbmFibGVkOiB0b2tlbnMubGVuZ3RoID4gMCxcclxuICAgIG9yZGVyU3RhdHVzOiB0cnVlLFxyXG4gICAgcHJvbW86IHRydWUsXHJcbiAgICBsb3lhbHR5OiB0cnVlLFxyXG4gICAgc3lzdGVtOiB0cnVlLFxyXG4gIH07XHJcblxyXG4gIGNvbnN0IHByZWZlcmVuY2VLZXkgPSBwcmVmZXJlbmNlS2V5Rm9yKG5vdGlmaWNhdGlvbi50eXBlKTtcclxuICAvLyBUaGUgbWlzc2luZyBkZXZpY2UgY29tZXMgZmlyc3QgYmVjYXVzZSBpdCBpcyB0aGUgZmFjdCBhIHNlbmRlciBjYW5ub3Qgd29ya1xyXG4gIC8vIGFyb3VuZDogd2l0aCBubyB0b2tlbiB0aGVyZSBpcyBub3RoaW5nIHRvIGRlbGl2ZXIgdG8sIHdoYXRldmVyIHRoZSBzd2l0Y2hlc1xyXG4gIC8vIHNheSwgYW5kIFwibm9fZGV2aWNlX3Rva2VuXCIgdGVsbHMgdGhlIGFkbWluIG1vcmUgdGhhbiBcInB1c2hfZGlzYWJsZWRcIiBkb2VzLlxyXG4gIGNvbnN0IHNraXBSZWFzb24gPSB0b2tlbnMubGVuZ3RoID09PSAwXHJcbiAgICA/IFwibm9fZGV2aWNlX3Rva2VuXCJcclxuICAgIDogIWVmZmVjdGl2ZS5wdXNoRW5hYmxlZFxyXG4gICAgPyBcInB1c2hfZGlzYWJsZWRcIlxyXG4gICAgOiBwcmVmZXJlbmNlS2V5ICE9PSBudWxsICYmIGVmZmVjdGl2ZVtwcmVmZXJlbmNlS2V5XSA9PT0gZmFsc2VcclxuICAgID8gXCJ0eXBlX2Rpc2FibGVkXCJcclxuICAgIDogbnVsbDtcclxuXHJcbiAgaWYgKHNraXBSZWFzb24pIHtcclxuICAgIC8vIEEgc2tpcCBpcyBhIGRlbGl2ZXJ5IHN0YXRlIG9mIGl0cyBvd24sIHNvIGl0IGlzIHdyaXR0ZW4gbGlrZSBvbmUuIFdpdGhvdXRcclxuICAgIC8vIHRoZSByb3cgdGhlIGFkbWluIHJlYWRzIFwibm8gZGV2aWNlIGFuc3dlcmVkXCIgZm9yIGEgY3VzdG9tZXIgd2hvIHNpbXBseVxyXG4gICAgLy8gc3dpdGNoZWQgdGhlIG1lc3NhZ2VzIG9mZi5cclxuICAgIGZvciAoY29uc3QgZGV2aWNlIG9mIHNraXBUYXJnZXRzKHRva2Vucykuc2xpY2UoMCwgTUFYX1RPS0VOUykpIHtcclxuICAgICAgYXdhaXQgZGVwcy5zdG9yZS5yZWNvcmREZWxpdmVyeSh7XHJcbiAgICAgICAgbm90aWZpY2F0aW9uSWQ6IG5vdGlmaWNhdGlvbi5ub3RpZmljYXRpb25JZCxcclxuICAgICAgICB1c2VySWQ6IG5vdGlmaWNhdGlvbi51c2VySWQsXHJcbiAgICAgICAgcGxhdGZvcm06IGRldmljZS5wbGF0Zm9ybSxcclxuICAgICAgICBzdGF0dXM6IFwic2tpcHBlZFwiLFxyXG4gICAgICAgIHByb3ZpZGVyTWVzc2FnZUlkOiBudWxsLFxyXG4gICAgICAgIGVycm9yOiBza2lwUmVhc29uLFxyXG4gICAgICB9KTtcclxuICAgIH1cclxuICAgIHJldHVybiB7IHNlbnQ6IDAsIGZhaWxlZDogMCwgc2tpcHBlZDogdHJ1ZSwgcmVhc29uOiBza2lwUmVhc29uIH07XHJcbiAgfVxyXG5cclxuICBjb25zdCBzZXJ2aWNlQWNjb3VudCA9IHBhcnNlU2VydmljZUFjY291bnQoXHJcbiAgICBkZXBzLmVudihcIkZJUkVCQVNFX1NFUlZJQ0VfQUNDT1VOVFwiKSxcclxuICApO1xyXG4gIGlmICghc2VydmljZUFjY291bnQpIHtcclxuICAgIC8vIFRoZSBkZWxpdmVyeSBjYW5ub3QgYmUgYXR0ZW1wdGVkLiBUaGUgcmVhc29uIGlzIHdyaXR0ZW4gdG8gdGhlIGxvZyBzb1xyXG4gICAgLy8gdGhlIG1pc3NpbmcgY29uZmlndXJhdGlvbiBpcyB2aXNpYmxlIGluc3RlYWQgb2Ygc2lsZW50LlxyXG4gICAgZm9yIChjb25zdCBkZXZpY2Ugb2YgdG9rZW5zLnNsaWNlKDAsIE1BWF9UT0tFTlMpKSB7XHJcbiAgICAgIGF3YWl0IGRlcHMuc3RvcmUucmVjb3JkRGVsaXZlcnkoe1xyXG4gICAgICAgIG5vdGlmaWNhdGlvbklkOiBub3RpZmljYXRpb24ubm90aWZpY2F0aW9uSWQsXHJcbiAgICAgICAgdXNlcklkOiBub3RpZmljYXRpb24udXNlcklkLFxyXG4gICAgICAgIHBsYXRmb3JtOiBkZXZpY2UucGxhdGZvcm0sXHJcbiAgICAgICAgc3RhdHVzOiBcImZhaWxlZFwiLFxyXG4gICAgICAgIHByb3ZpZGVyTWVzc2FnZUlkOiBudWxsLFxyXG4gICAgICAgIGVycm9yOiBcInNlcnZpY2VfYWNjb3VudF9ub3RfY29uZmlndXJlZFwiLFxyXG4gICAgICB9KTtcclxuICAgIH1cclxuICAgIHJldHVybiB7XHJcbiAgICAgIHNlbnQ6IDAsXHJcbiAgICAgIGZhaWxlZDogdG9rZW5zLmxlbmd0aCxcclxuICAgICAgc2tpcHBlZDogZmFsc2UsXHJcbiAgICAgIHJlYXNvbjogXCJzZXJ2aWNlX2FjY291bnRfbm90X2NvbmZpZ3VyZWRcIixcclxuICAgIH07XHJcbiAgfVxyXG5cclxuICBsZXQgYWNjZXNzVG9rZW46IHN0cmluZztcclxuICB0cnkge1xyXG4gICAgYWNjZXNzVG9rZW4gPSBhd2FpdCBkZXBzLmFjY2Vzc1Rva2VuKHNlcnZpY2VBY2NvdW50KTtcclxuICB9IGNhdGNoIChlcnJvcikge1xyXG4gICAgY29uc3QgbWVzc2FnZSA9IGVycm9yIGluc3RhbmNlb2YgRXJyb3IgPyBlcnJvci5tZXNzYWdlIDogU3RyaW5nKGVycm9yKTtcclxuICAgIGZvciAoY29uc3QgZGV2aWNlIG9mIHRva2Vucy5zbGljZSgwLCBNQVhfVE9LRU5TKSkge1xyXG4gICAgICBhd2FpdCBkZXBzLnN0b3JlLnJlY29yZERlbGl2ZXJ5KHtcclxuICAgICAgICBub3RpZmljYXRpb25JZDogbm90aWZpY2F0aW9uLm5vdGlmaWNhdGlvbklkLFxyXG4gICAgICAgIHVzZXJJZDogbm90aWZpY2F0aW9uLnVzZXJJZCxcclxuICAgICAgICBwbGF0Zm9ybTogZGV2aWNlLnBsYXRmb3JtLFxyXG4gICAgICAgIHN0YXR1czogXCJmYWlsZWRcIixcclxuICAgICAgICBwcm92aWRlck1lc3NhZ2VJZDogbnVsbCxcclxuICAgICAgICBlcnJvcjogbWVzc2FnZSxcclxuICAgICAgfSk7XHJcbiAgICB9XHJcbiAgICByZXR1cm4geyBzZW50OiAwLCBmYWlsZWQ6IHRva2Vucy5sZW5ndGgsIHNraXBwZWQ6IGZhbHNlLCByZWFzb246IG1lc3NhZ2UgfTtcclxuICB9XHJcblxyXG4gIGxldCBzZW50ID0gMDtcclxuICBsZXQgZmFpbGVkID0gMDtcclxuICBmb3IgKGNvbnN0IGRldmljZSBvZiB0b2tlbnMuc2xpY2UoMCwgTUFYX1RPS0VOUykpIHtcclxuICAgIGNvbnN0IG1lc3NhZ2UgPSB7XHJcbiAgICAgIHRpdGxlOiB0ZXh0Rm9yKGRldmljZS5sb2NhbGUsIG5vdGlmaWNhdGlvbi50aXRsZUFyLCBub3RpZmljYXRpb24udGl0bGVFbiksXHJcbiAgICAgIGJvZHk6IHRleHRGb3IoZGV2aWNlLmxvY2FsZSwgbm90aWZpY2F0aW9uLmJvZHlBciwgbm90aWZpY2F0aW9uLmJvZHlFbiksXHJcbiAgICAgIGRhdGE6IGRhdGFGb3Iobm90aWZpY2F0aW9uKSxcclxuICAgICAgaW1hZ2VVcmw6IG5vdGlmaWNhdGlvbi5pbWFnZVVybCxcclxuICAgIH07XHJcblxyXG4gICAgY29uc3QgcmVzdWx0ID0gYXdhaXQgZGVwcy5zZW5kKFxyXG4gICAgICBhY2Nlc3NUb2tlbixcclxuICAgICAgc2VydmljZUFjY291bnQucHJvamVjdF9pZCxcclxuICAgICAgZGV2aWNlLnRva2VuLFxyXG4gICAgICBtZXNzYWdlLFxyXG4gICAgKTtcclxuXHJcbiAgICBpZiAocmVzdWx0Lm9rKSB7XHJcbiAgICAgIHNlbnQgKz0gMTtcclxuICAgICAgYXdhaXQgZGVwcy5zdG9yZS5yZWNvcmREZWxpdmVyeSh7XHJcbiAgICAgICAgbm90aWZpY2F0aW9uSWQ6IG5vdGlmaWNhdGlvbi5ub3RpZmljYXRpb25JZCxcclxuICAgICAgICB1c2VySWQ6IG5vdGlmaWNhdGlvbi51c2VySWQsXHJcbiAgICAgICAgcGxhdGZvcm06IGRldmljZS5wbGF0Zm9ybSxcclxuICAgICAgICBzdGF0dXM6IFwic2VudFwiLFxyXG4gICAgICAgIHByb3ZpZGVyTWVzc2FnZUlkOiByZXN1bHQubWVzc2FnZUlkID8/IG51bGwsXHJcbiAgICAgICAgZXJyb3I6IG51bGwsXHJcbiAgICAgIH0pO1xyXG4gICAgICBjb250aW51ZTtcclxuICAgIH1cclxuXHJcbiAgICBmYWlsZWQgKz0gMTtcclxuICAgIGlmIChyZXN1bHQuaW52YWxpZFRva2VuKSB7XHJcbiAgICAgIC8vIFRoZSB0b2tlbiBpcyBkZWFkOiB0aGUgYXBwIHdhcyB1bmluc3RhbGxlZCBvciB0aGUgZGF0YSB3YXMgY2xlYXJlZC5cclxuICAgICAgLy8gS2VlcGluZyBpdCB3b3VsZCBzZW5kIHRvIGl0IGFnYWluIG9uIGV2ZXJ5IG5vdGlmaWNhdGlvbi5cclxuICAgICAgYXdhaXQgZGVwcy5zdG9yZS5kZWxldGVUb2tlbihkZXZpY2UudG9rZW4pO1xyXG4gICAgfVxyXG4gICAgYXdhaXQgZGVwcy5zdG9yZS5yZWNvcmREZWxpdmVyeSh7XHJcbiAgICAgIG5vdGlmaWNhdGlvbklkOiBub3RpZmljYXRpb24ubm90aWZpY2F0aW9uSWQsXHJcbiAgICAgIHVzZXJJZDogbm90aWZpY2F0aW9uLnVzZXJJZCxcclxuICAgICAgcGxhdGZvcm06IGRldmljZS5wbGF0Zm9ybSxcclxuICAgICAgc3RhdHVzOiByZXN1bHQuaW52YWxpZFRva2VuID8gXCJpbnZhbGlkX3Rva2VuXCIgOiBcImZhaWxlZFwiLFxyXG4gICAgICBwcm92aWRlck1lc3NhZ2VJZDogbnVsbCxcclxuICAgICAgZXJyb3I6IHJlc3VsdC5lcnJvciA/PyBcInVua25vd25fZXJyb3JcIixcclxuICAgIH0pO1xyXG4gIH1cclxuXHJcbiAgcmV0dXJuIHsgc2VudCwgZmFpbGVkLCBza2lwcGVkOiBmYWxzZSB9O1xyXG59XHJcblxyXG4vLy8gVGhlIFN1cGFiYXNlIHNpZGUgb2YgdGhlIGhhbmRsZXIuXHJcbi8vL1xyXG4vLy8gVGhlIHNlcnZpY2Ugcm9sZSBrZXkgYnlwYXNzZXMgcm93IGxldmVsIHNlY3VyaXR5LCBzbyB0aGUgZnVuY3Rpb24gcmVhZHNcclxuLy8vIHRoZSByb3dzIG9mIGV2ZXJ5IGN1c3RvbWVyIGl0IGhhcyB0byBkZWxpdmVyIHRvLCBhbmQgd3JpdGVzIHRoZSBsb2cuXHJcbmV4cG9ydCBmdW5jdGlvbiBjcmVhdGVTdXBhYmFzZVN0b3JlKFxyXG4gIHVybDogc3RyaW5nLFxyXG4gIHNlcnZpY2VSb2xlS2V5OiBzdHJpbmcsXHJcbik6IFB1c2hTdG9yZSB7XHJcbiAgY29uc3QgY2xpZW50ID0gY3JlYXRlQ2xpZW50KHVybCwgc2VydmljZVJvbGVLZXksIHtcclxuICAgIGF1dGg6IHsgcGVyc2lzdFNlc3Npb246IGZhbHNlIH0sXHJcbiAgfSk7XHJcblxyXG4gIHJldHVybiB7XHJcbiAgICBhc3luYyByZWFkUHJlZmVyZW5jZXModXNlcklkOiBzdHJpbmcpIHtcclxuICAgICAgY29uc3QgeyBkYXRhLCBlcnJvciB9ID0gYXdhaXQgY2xpZW50XHJcbiAgICAgICAgLmZyb20oXCJub3RpZmljYXRpb25fcHJlZmVyZW5jZXNcIilcclxuICAgICAgICAuc2VsZWN0KFwicHVzaF9lbmFibGVkLCBvcmRlcl9zdGF0dXMsIHByb21vLCBsb3lhbHR5LCBzeXN0ZW1cIilcclxuICAgICAgICAuZXEoXCJ1c2VyX2lkXCIsIHVzZXJJZClcclxuICAgICAgICAubWF5YmVTaW5nbGUoKTtcclxuICAgICAgaWYgKGVycm9yKSB0aHJvdyBuZXcgRXJyb3IoYHJlYWQgcHJlZmVyZW5jZXM6ICR7ZXJyb3IubWVzc2FnZX1gKTtcclxuICAgICAgaWYgKCFkYXRhKSByZXR1cm4gbnVsbDtcclxuICAgICAgcmV0dXJuIHtcclxuICAgICAgICBwdXNoRW5hYmxlZDogZGF0YS5wdXNoX2VuYWJsZWQgPT09IHRydWUsXHJcbiAgICAgICAgb3JkZXJTdGF0dXM6IGRhdGEub3JkZXJfc3RhdHVzICE9PSBmYWxzZSxcclxuICAgICAgICBwcm9tbzogZGF0YS5wcm9tbyAhPT0gZmFsc2UsXHJcbiAgICAgICAgbG95YWx0eTogZGF0YS5sb3lhbHR5ICE9PSBmYWxzZSxcclxuICAgICAgICBzeXN0ZW06IGRhdGEuc3lzdGVtICE9PSBmYWxzZSxcclxuICAgICAgfTtcclxuICAgIH0sXHJcblxyXG4gICAgYXN5bmMgcmVhZFRva2Vucyh1c2VySWQ6IHN0cmluZykge1xyXG4gICAgICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCBjbGllbnRcclxuICAgICAgICAuZnJvbShcImRldmljZV90b2tlbnNcIilcclxuICAgICAgICAuc2VsZWN0KFwidG9rZW4sIHBsYXRmb3JtLCBsb2NhbGVcIilcclxuICAgICAgICAuZXEoXCJ1c2VyX2lkXCIsIHVzZXJJZClcclxuICAgICAgICAubGltaXQoTUFYX1RPS0VOUyk7XHJcbiAgICAgIGlmIChlcnJvcikgdGhyb3cgbmV3IEVycm9yKGByZWFkIHRva2VuczogJHtlcnJvci5tZXNzYWdlfWApO1xyXG4gICAgICByZXR1cm4gKGRhdGEgPz8gW10pLm1hcCgocm93OiBhbnkpID0+ICh7XHJcbiAgICAgICAgdG9rZW46IHJvdy50b2tlbiBhcyBzdHJpbmcsXHJcbiAgICAgICAgcGxhdGZvcm06IChyb3cucGxhdGZvcm0gYXMgc3RyaW5nKSA/PyBcImFuZHJvaWRcIixcclxuICAgICAgICBsb2NhbGU6IChyb3cubG9jYWxlIGFzIHN0cmluZykgPz8gbnVsbCxcclxuICAgICAgfSkpO1xyXG4gICAgfSxcclxuXHJcbiAgICBhc3luYyByZWNvcmREZWxpdmVyeShkZWxpdmVyeTogRGVsaXZlcnlSZWNvcmQpIHtcclxuICAgICAgY29uc3QgeyBlcnJvciB9ID0gYXdhaXQgY2xpZW50LmZyb20oXCJwdXNoX2RlbGl2ZXJpZXNcIikuaW5zZXJ0KHtcclxuICAgICAgICBub3RpZmljYXRpb25faWQ6IGRlbGl2ZXJ5Lm5vdGlmaWNhdGlvbklkLFxyXG4gICAgICAgIHVzZXJfaWQ6IGRlbGl2ZXJ5LnVzZXJJZCxcclxuICAgICAgICBwbGF0Zm9ybTogZGVsaXZlcnkucGxhdGZvcm0sXHJcbiAgICAgICAgc3RhdHVzOiBkZWxpdmVyeS5zdGF0dXMsXHJcbiAgICAgICAgcHJvdmlkZXJfbWVzc2FnZV9pZDogZGVsaXZlcnkucHJvdmlkZXJNZXNzYWdlSWQsXHJcbiAgICAgICAgZXJyb3I6IGRlbGl2ZXJ5LmVycm9yLFxyXG4gICAgICB9KTtcclxuICAgICAgaWYgKGVycm9yKSB7XHJcbiAgICAgICAgLy8gVGhlIGxvZyBpcyBhIGRpYWdub3N0aWMsIG5ldmVyIGEgcmVhc29uIHRvIGZhaWwgdGhlIGRlbGl2ZXJ5LlxyXG4gICAgICAgIGNvbnNvbGUuZXJyb3IoXCJwdXNoIGRlbGl2ZXJ5IGxvZyBmYWlsZWQ6XCIsIGVycm9yLm1lc3NhZ2UpO1xyXG4gICAgICB9XHJcbiAgICB9LFxyXG5cclxuICAgIGFzeW5jIGRlbGV0ZVRva2VuKHRva2VuOiBzdHJpbmcpIHtcclxuICAgICAgY29uc3QgeyBlcnJvciB9ID0gYXdhaXQgY2xpZW50XHJcbiAgICAgICAgLmZyb20oXCJkZXZpY2VfdG9rZW5zXCIpXHJcbiAgICAgICAgLmRlbGV0ZSgpXHJcbiAgICAgICAgLmVxKFwidG9rZW5cIiwgdG9rZW4pO1xyXG4gICAgICBpZiAoZXJyb3IpIGNvbnNvbGUuZXJyb3IoXCJzdGFsZSB0b2tlbiBkZWxldGUgZmFpbGVkOlwiLCBlcnJvci5tZXNzYWdlKTtcclxuICAgIH0sXHJcblxyXG4gICAgYXN5bmMgcmVhZE1hcmtldGluZ1JlY2lwaWVudChub3RpZmljYXRpb25JZCkge1xyXG4gICAgICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCAoY2xpZW50IGFzIGFueSlcclxuICAgICAgICAuc2NoZW1hKFwibWFya2V0aW5nXCIpXHJcbiAgICAgICAgLmZyb20oXCJjYW1wYWlnbl9yZWNpcGllbnRzXCIpXHJcbiAgICAgICAgLnNlbGVjdChcImNoYW5uZWwsIHB1cnBvc2VcIilcclxuICAgICAgICAuZXEoXCJub3RpZmljYXRpb25faWRcIiwgbm90aWZpY2F0aW9uSWQpXHJcbiAgICAgICAgLm1heWJlU2luZ2xlKCk7XHJcbiAgICAgIGlmIChlcnJvciB8fCAhZGF0YSkgcmV0dXJuIG51bGw7XHJcbiAgICAgIHJldHVybiB7IGNoYW5uZWw6IGRhdGEuY2hhbm5lbCwgcHVycG9zZTogZGF0YS5wdXJwb3NlIH07XHJcbiAgICB9LFxyXG5cclxuICAgIGFzeW5jIHJlYWRNYXJrZXRpbmdDb25zZW50KHVzZXJJZCwgY2hhbm5lbCwgcHVycG9zZSkge1xyXG4gICAgICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCAoY2xpZW50IGFzIGFueSlcclxuICAgICAgICAuc2NoZW1hKFwibWFya2V0aW5nXCIpXHJcbiAgICAgICAgLmZyb20oXCJjb25zZW50X3N0YXRlc1wiKVxyXG4gICAgICAgIC5zZWxlY3QoXCJzdGF0dXNcIilcclxuICAgICAgICAuZXEoXCJ1c2VyX2lkXCIsIHVzZXJJZClcclxuICAgICAgICAuZXEoXCJjaGFubmVsXCIsIGNoYW5uZWwpXHJcbiAgICAgICAgLmVxKFwicHVycG9zZVwiLCBwdXJwb3NlKVxyXG4gICAgICAgIC5tYXliZVNpbmdsZSgpO1xyXG4gICAgICBpZiAoZXJyb3IpIHJldHVybiB7IHN0YXR1czogXCJtaXNzaW5nXCIgYXMgY29uc3QgfTtcclxuICAgICAgaWYgKCFkYXRhKSByZXR1cm4geyBzdGF0dXM6IFwibWlzc2luZ1wiIGFzIGNvbnN0IH07XHJcbiAgICAgIHJldHVybiB7IHN0YXR1czogZGF0YS5zdGF0dXMgPT09IFwiZ3JhbnRlZFwiID8gXCJncmFudGVkXCIgOiBcInJldm9rZWRcIiB9O1xyXG4gICAgfSxcclxuICB9O1xyXG59XHJcblxyXG5mdW5jdGlvbiBqc29uUmVzcG9uc2UoYm9keTogdW5rbm93biwgc3RhdHVzID0gMjAwKTogUmVzcG9uc2Uge1xyXG4gIHJldHVybiBuZXcgUmVzcG9uc2UoSlNPTi5zdHJpbmdpZnkoYm9keSksIHtcclxuICAgIHN0YXR1cyxcclxuICAgIGhlYWRlcnM6IHsgXCJDb250ZW50LVR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIgfSxcclxuICB9KTtcclxufVxyXG5cclxuZnVuY3Rpb24gZmFpbChjb2RlOiBzdHJpbmcsIHN0YXR1czogbnVtYmVyLCBkZXRhaWw/OiBzdHJpbmcpOiBSZXNwb25zZSB7XHJcbiAgcmV0dXJuIGpzb25SZXNwb25zZSh7IGVycm9yOiBjb2RlLCBkZXRhaWw6IGRldGFpbCA/PyBudWxsIH0sIHN0YXR1cyk7XHJcbn1cclxuXHJcbi8vLyBUaGUgZW50cnkgcG9pbnQgb2YgdGhlIGZ1bmN0aW9uLlxyXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gaGFuZGxlUmVxdWVzdChcclxuICByZXE6IFJlcXVlc3QsXHJcbiAgZGVwcz86IFB1c2hEZXBzLFxyXG4pOiBQcm9taXNlPFJlc3BvbnNlPiB7XHJcbiAgaWYgKHJlcS5tZXRob2QgIT09IFwiUE9TVFwiKSB7XHJcbiAgICByZXR1cm4gZmFpbChcIm1ldGhvZF9ub3RfYWxsb3dlZFwiLCA0MDUpO1xyXG4gIH1cclxuXHJcbiAgY29uc3QgZW52ID0gZGVwcz8uZW52ID8/ICgobmFtZTogc3RyaW5nKSA9PiBEZW5vLmVudi5nZXQobmFtZSkpO1xyXG4gIGNvbnN0IGV4cGVjdGVkID0gZW52KFwiUFVTSF9XRUJIT09LX1NFQ1JFVFwiKSA/PyBcIlwiO1xyXG4gIGNvbnN0IHByb3ZpZGVkID0gcmVxLmhlYWRlcnMuZ2V0KFwieC1wdXNoLXNlY3JldFwiKSA/PyBcIlwiO1xyXG4gIGlmICghZXhwZWN0ZWQgfHwgcHJvdmlkZWQgIT09IGV4cGVjdGVkKSB7XHJcbiAgICByZXR1cm4gZmFpbChcInVuYXV0aG9yaXplZFwiLCA0MDEpO1xyXG4gIH1cclxuXHJcbiAgbGV0IGJvZHk6IGFueSA9IG51bGw7XHJcbiAgdHJ5IHtcclxuICAgIGJvZHkgPSBhd2FpdCByZXEuanNvbigpO1xyXG4gIH0gY2F0Y2gge1xyXG4gICAgcmV0dXJuIGZhaWwoXCJpbnZhbGlkX2pzb25cIiwgNDAwKTtcclxuICB9XHJcblxyXG4gIGNvbnN0IG5vdGlmaWNhdGlvbiA9IHBhcnNlTm90aWZpY2F0aW9uKFxyXG4gICAgYm9keSxcclxuICAgIHN0b3JhZ2VIb3N0T2YoZW52KFwiU1VQQUJBU0VfVVJMXCIpKSxcclxuICApO1xyXG4gIGlmICghbm90aWZpY2F0aW9uKSB7XHJcbiAgICByZXR1cm4gZmFpbChcImludmFsaWRfcGF5bG9hZFwiLCA0MDApO1xyXG4gIH1cclxuXHJcbiAgY29uc3QgdXJsID0gZW52KFwiU1VQQUJBU0VfVVJMXCIpID8/IFwiXCI7XHJcbiAgY29uc3Qgc2VydmljZVJvbGVLZXkgPSBlbnYoXCJTVVBBQkFTRV9TRVJWSUNFX1JPTEVfS0VZXCIpID8/IFwiXCI7XHJcbiAgY29uc3Qgc3RvcmUgPVxyXG4gICAgZGVwcz8uc3RvcmUgPz9cclxuICAgIGNyZWF0ZVN1cGFiYXNlU3RvcmUodXJsLCBzZXJ2aWNlUm9sZUtleSk7XHJcblxyXG4gIGNvbnN0IHJlc29sdmVkOiBQdXNoRGVwcyA9IHtcclxuICAgIGVudixcclxuICAgIGZldGNoOiBkZXBzPy5mZXRjaCA/PyBmZXRjaCxcclxuICAgIHN0b3JlLFxyXG4gICAgc2VuZDogZGVwcz8uc2VuZCA/PyBzZW5kVG9Ub2tlbixcclxuICAgIGFjY2Vzc1Rva2VuOlxyXG4gICAgICBkZXBzPy5hY2Nlc3NUb2tlbiA/P1xyXG4gICAgICAoKHNlcnZpY2VBY2NvdW50KSA9PiBjcmVhdGVBY2Nlc3NUb2tlbihzZXJ2aWNlQWNjb3VudCkpLFxyXG4gIH07XHJcblxyXG4gIHRyeSB7XHJcbiAgICBjb25zdCByZXN1bHQgPSBhd2FpdCBkZWxpdmVyKG5vdGlmaWNhdGlvbiwgcmVzb2x2ZWQpO1xyXG4gICAgY29uc29sZS5sb2coXHJcbiAgICAgIGBwdXNoICR7bm90aWZpY2F0aW9uLm5vdGlmaWNhdGlvbklkfSAtPiBzZW50PSR7cmVzdWx0LnNlbnR9IGZhaWxlZD0ke3Jlc3VsdC5mYWlsZWR9IHNraXBwZWQ9JHtyZXN1bHQuc2tpcHBlZH1gLFxyXG4gICAgKTtcclxuICAgIHJldHVybiBqc29uUmVzcG9uc2UocmVzdWx0KTtcclxuICB9IGNhdGNoIChlcnJvcikge1xyXG4gICAgY29uc3QgbWVzc2FnZSA9IGVycm9yIGluc3RhbmNlb2YgRXJyb3IgPyBlcnJvci5tZXNzYWdlIDogU3RyaW5nKGVycm9yKTtcclxuICAgIGNvbnNvbGUuZXJyb3IoXCJwdXNoIGRlbGl2ZXJ5IGZhaWxlZDpcIiwgbWVzc2FnZSk7XHJcbiAgICAvLyBUaGUgbm90aWZpY2F0aW9uIGl0c2VsZiBpcyBhbHJlYWR5IHN0b3JlZCwgc28gYSBmYWlsdXJlIGhlcmUgaXMgbm90IGFuXHJcbiAgICAvLyBlcnJvciBvZiB0aGUgY2FsbGVyOiB0aGUgZGF0YWJhc2UgbXVzdCBub3QgcmV0cnkgaXQgZm9yZXZlci5cclxuICAgIHJldHVybiBqc29uUmVzcG9uc2UoeyBzZW50OiAwLCBmYWlsZWQ6IDAsIHNraXBwZWQ6IHRydWUsIHJlYXNvbjogbWVzc2FnZSB9KTtcclxuICB9XHJcbn1cclxuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLDhDQUE4QztBQUM5QyxFQUFFO0FBQ0YsNkVBQTZFO0FBQzdFLHdDQUF3QztBQUN4QyxFQUFFO0FBQ0YsdURBQXVEO0FBQ3ZELDRFQUE0RTtBQUM1RSwyRUFBMkU7QUFDM0UsNkVBQTZFO0FBQzdFLHNDQUFzQztBQUN0QyxFQUFFO0FBQ0YsNEVBQTRFO0FBQzVFLDJFQUEyRTtBQUMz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
// denoCacheMetadata=15136172532418631021,2930169575734859989