// supabase/functions/_shared/fcm.test.ts
//
// The FCM client is the part that talks to Google, so it is checked against
// Google itself: a signature that is built wrong is answered with a clear
// error, and a request that never arrives is an error of the network.
import { assertEquals, assertNotEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { createAccessToken, importPrivateKey, parseServiceAccount, resetAccessTokenCache, sendToToken } from "./fcm.ts";
/// A PEM private key, the way Google writes it.
function toPem(pkcs8) {
  const base64 = btoa(String.fromCharCode(...new Uint8Array(pkcs8)));
  const lines = base64.match(/.{1,64}/g) ?? [];
  return `-----BEGIN PRIVATE KEY-----\n${lines.join("\n")}\n-----END PRIVATE KEY-----`;
}
/// A signing key of the shape Google hands out.
async function serviceAccountPem() {
  const pair = await crypto.subtle.generateKey({
    name: "RSASSA-PKCS1-v1_5",
    modulusLength: 2048,
    publicExponent: new Uint8Array([
      1,
      0,
      1
    ]),
    hash: "SHA-256"
  }, true, [
    "sign",
    "verify"
  ]);
  return toPem(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
}
/// Runs a body with globalThis.fetch replaced, then puts the real one back.
async function withFetchStub(handler, body) {
  const original = globalThis.fetch;
  globalThis.fetch = (input, init)=>Promise.resolve(handler(input, init));
  try {
    return await body();
  } finally{
    globalThis.fetch = original;
  }
}
/// The message the FCM request is built for.
function messageWith(overrides = {}) {
  return {
    title: "ترويج",
    body: "خصم اليوم",
    data: {
      type: "promo"
    },
    imageUrl: null,
    ...overrides
  };
}
/// Reads the JSON body out of a stubbed request.
function bodyOf(init) {
  const options = init;
  return JSON.parse(options.body ?? "{}");
}
Deno.test("a service account is read out of the secret", ()=>{
  const parsed = parseServiceAccount(JSON.stringify({
    type: "service_account",
    project_id: "project",
    client_email: "sa@project.iam.gserviceaccount.com",
    private_key: "-----BEGIN PRIVATE KEY-----\nabc\n-----END PRIVATE KEY-----"
  }));
  assertEquals(parsed?.project_id, "project");
  assertEquals(parsed?.client_email, "sa@project.iam.gserviceaccount.com");
});
Deno.test("a missing or broken secret is not a crash", ()=>{
  assertEquals(parseServiceAccount(undefined), null);
  assertEquals(parseServiceAccount("not json"), null);
  assertEquals(parseServiceAccount(JSON.stringify({
    project_id: "p"
  })), null);
});
Deno.test("a private key in PEM is imported for signing", async ()=>{
  const pair = await crypto.subtle.generateKey({
    name: "RSASSA-PKCS1-v1_5",
    modulusLength: 2048,
    publicExponent: new Uint8Array([
      1,
      0,
      1
    ]),
    hash: "SHA-256"
  }, true, [
    "sign",
    "verify"
  ]);
  const pem = toPem(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
  const key = await importPrivateKey(pem);
  assertEquals(key.type, "private");
  assertEquals(key.usages.includes("sign"), true);
});
Deno.test("the request for an access token reaches Google", async ()=>{
  const pair = await crypto.subtle.generateKey({
    name: "RSASSA-PKCS1-v1_5",
    modulusLength: 2048,
    publicExponent: new Uint8Array([
      1,
      0,
      1
    ]),
    hash: "SHA-256"
  }, true, [
    "sign",
    "verify"
  ]);
  const pem = toPem(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
  let error = null;
  try {
    await createAccessToken({
      project_id: "new-coffee-4d196",
      client_email: "not-a-real-account@new-coffee-4d196.iam.gserviceaccount.com",
      private_key: pem
    });
  } catch (thrown) {
    error = thrown instanceof Error ? thrown.message : String(thrown);
  }
  // The key is a real signature, so Google answers about the account and not
  // about the format of the request. Any other answer would mean that the
  // signature or the body of the request is wrong.
  assertNotEquals(error, null);
  assertEquals(/token endpoint/i.test(error ?? ""), true, `unexpected answer from Google: ${error}`);
});
Deno.test("a dead token is recognised as such", async ()=>{
  const result = await sendToToken("not-a-real-access-token", "new-coffee-4d196", "not-a-real-token", {
    title: "t",
    body: "b",
    data: {}
  });
  assertEquals(result.ok, false);
  assertEquals(result.error !== undefined, true);
});
Deno.test("the FCM request carries the picture in both places", async ()=>{
  const image = "https://project.supabase.co/storage/v1/object/public/product-images/products/notifications/a.jpg";
  let sentBody = null;
  await withFetchStub((_input, init)=>{
    sentBody = bodyOf(init);
    return new Response(JSON.stringify({
      name: "projects/p/messages/1"
    }), {
      status: 200
    });
  }, ()=>sendToToken("token", "project", "device-token", messageWith({
      imageUrl: image
    })));
  assertEquals(sentBody.message.notification.image, image);
  assertEquals(sentBody.message.android.notification.image, image);
  assertEquals(sentBody.message.apns.fcm_options.image, image);
  assertEquals(sentBody.message.apns.payload.aps["mutable-content"], 1);
  assertEquals(sentBody.message.notification.title, "ترويج");
  assertEquals(sentBody.message.android.notification.channel_id, "default_notification_channel");
});
Deno.test("a text message asks FCM for no picture at all", async ()=>{
  let sentBody = null;
  await withFetchStub((_input, init)=>{
    sentBody = bodyOf(init);
    return new Response(JSON.stringify({
      name: "projects/p/messages/2"
    }), {
      status: 200
    });
  }, ()=>sendToToken("token", "project", "device-token", messageWith()));
  assertEquals("image" in sentBody.message.notification, false);
  assertEquals("image" in sentBody.message.android.notification, false);
  assertEquals("apns" in sentBody.message, false);
});
Deno.test("a blank picture is dropped before it reaches FCM", async ()=>{
  let sentBody = null;
  await withFetchStub((_input, init)=>{
    sentBody = bodyOf(init);
    return new Response(JSON.stringify({
      name: "projects/p/messages/3"
    }), {
      status: 200
    });
  }, ()=>sendToToken("token", "project", "device-token", messageWith({
      imageUrl: "   "
    })));
  assertEquals("image" in sentBody.message.notification, false);
});
Deno.test("an access token is reused while Google says it is valid", async ()=>{
  resetAccessTokenCache();
  const pem = await serviceAccountPem();
  let tokenRequests = 0;
  const account = {
    project_id: "project",
    client_email: "cached@project.iam.gserviceaccount.com",
    private_key: pem
  };
  const first = await withFetchStub(()=>{
    tokenRequests += 1;
    return new Response(JSON.stringify({
      access_token: "access-1",
      expires_in: 3600
    }), {
      status: 200
    });
  }, async ()=>{
    const a = await createAccessToken(account);
    const b = await createAccessToken(account);
    return {
      a,
      b
    };
  });
  assertEquals(first.a, "access-1");
  assertEquals(first.b, "access-1");
  assertEquals(tokenRequests, 1);
  resetAccessTokenCache();
});
Deno.test("a token close to its expiry is fetched again", async ()=>{
  resetAccessTokenCache();
  const pem = await serviceAccountPem();
  let tokenRequests = 0;
  const account = {
    project_id: "project",
    client_email: "expiring@project.iam.gserviceaccount.com",
    private_key: pem
  };
  // Google hands an hour; the client keeps sixty seconds less than that.
  const clock = {
    current: 1_700_000_000_000
  };
  await withFetchStub(()=>{
    tokenRequests += 1;
    return new Response(JSON.stringify({
      access_token: `access-${tokenRequests}`,
      expires_in: 3600
    }), {
      status: 200
    });
  }, async ()=>{
    await createAccessToken(account, ()=>clock.current);
    clock.current += 59 * 60 * 1000;
    await createAccessToken(account, ()=>clock.current);
  });
  assertEquals(tokenRequests, 2);
  resetAccessTokenCache();
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9fc2hhcmVkL2ZjbS50ZXN0LnRzIl0sInNvdXJjZXNDb250ZW50IjpbIi8vIHN1cGFiYXNlL2Z1bmN0aW9ucy9fc2hhcmVkL2ZjbS50ZXN0LnRzXG4vL1xuLy8gVGhlIEZDTSBjbGllbnQgaXMgdGhlIHBhcnQgdGhhdCB0YWxrcyB0byBHb29nbGUsIHNvIGl0IGlzIGNoZWNrZWQgYWdhaW5zdFxuLy8gR29vZ2xlIGl0c2VsZjogYSBzaWduYXR1cmUgdGhhdCBpcyBidWlsdCB3cm9uZyBpcyBhbnN3ZXJlZCB3aXRoIGEgY2xlYXJcbi8vIGVycm9yLCBhbmQgYSByZXF1ZXN0IHRoYXQgbmV2ZXIgYXJyaXZlcyBpcyBhbiBlcnJvciBvZiB0aGUgbmV0d29yay5cbmltcG9ydCB7IGFzc2VydEVxdWFscywgYXNzZXJ0Tm90RXF1YWxzIH0gZnJvbSBcImh0dHBzOi8vZGVuby5sYW5kL3N0ZEAwLjIyNC4wL2Fzc2VydC9tb2QudHNcIjtcbmltcG9ydCB7XG4gIGNyZWF0ZUFjY2Vzc1Rva2VuLFxuICBpbXBvcnRQcml2YXRlS2V5LFxuICBwYXJzZVNlcnZpY2VBY2NvdW50LFxuICByZXNldEFjY2Vzc1Rva2VuQ2FjaGUsXG4gIHNlbmRUb1Rva2VuLFxuICB0eXBlIEZjbU1lc3NhZ2UsXG59IGZyb20gXCIuL2ZjbS50c1wiO1xuXG4vLy8gQSBQRU0gcHJpdmF0ZSBrZXksIHRoZSB3YXkgR29vZ2xlIHdyaXRlcyBpdC5cbmZ1bmN0aW9uIHRvUGVtKHBrY3M4OiBBcnJheUJ1ZmZlcik6IHN0cmluZyB7XG4gIGNvbnN0IGJhc2U2NCA9IGJ0b2EoU3RyaW5nLmZyb21DaGFyQ29kZSguLi5uZXcgVWludDhBcnJheShwa2NzOCkpKTtcbiAgY29uc3QgbGluZXMgPSBiYXNlNjQubWF0Y2goLy57MSw2NH0vZykgPz8gW107XG4gIHJldHVybiBgLS0tLS1CRUdJTiBQUklWQVRFIEtFWS0tLS0tXFxuJHtsaW5lcy5qb2luKFwiXFxuXCIpfVxcbi0tLS0tRU5EIFBSSVZBVEUgS0VZLS0tLS1gO1xufVxuXG4vLy8gQSBzaWduaW5nIGtleSBvZiB0aGUgc2hhcGUgR29vZ2xlIGhhbmRzIG91dC5cbmFzeW5jIGZ1bmN0aW9uIHNlcnZpY2VBY2NvdW50UGVtKCk6IFByb21pc2U8c3RyaW5nPiB7XG4gIGNvbnN0IHBhaXIgPSBhd2FpdCBjcnlwdG8uc3VidGxlLmdlbmVyYXRlS2V5KFxuICAgIHtcbiAgICAgIG5hbWU6IFwiUlNBU1NBLVBLQ1MxLXYxXzVcIixcbiAgICAgIG1vZHVsdXNMZW5ndGg6IDIwNDgsXG4gICAgICBwdWJsaWNFeHBvbmVudDogbmV3IFVpbnQ4QXJyYXkoWzEsIDAsIDFdKSxcbiAgICAgIGhhc2g6IFwiU0hBLTI1NlwiLFxuICAgIH0sXG4gICAgdHJ1ZSxcbiAgICBbXCJzaWduXCIsIFwidmVyaWZ5XCJdLFxuICApO1xuICByZXR1cm4gdG9QZW0oYXdhaXQgY3J5cHRvLnN1YnRsZS5leHBvcnRLZXkoXCJwa2NzOFwiLCBwYWlyLnByaXZhdGVLZXkpKTtcbn1cblxuLy8vIFJ1bnMgYSBib2R5IHdpdGggZ2xvYmFsVGhpcy5mZXRjaCByZXBsYWNlZCwgdGhlbiBwdXRzIHRoZSByZWFsIG9uZSBiYWNrLlxuYXN5bmMgZnVuY3Rpb24gd2l0aEZldGNoU3R1YjxUPihcbiAgaGFuZGxlcjogKGlucHV0OiB1bmtub3duLCBpbml0OiB1bmtub3duKSA9PiBSZXNwb25zZSB8IFByb21pc2U8UmVzcG9uc2U+LFxuICBib2R5OiAoKSA9PiBQcm9taXNlPFQ+LFxuKTogUHJvbWlzZTxUPiB7XG4gIGNvbnN0IG9yaWdpbmFsID0gZ2xvYmFsVGhpcy5mZXRjaDtcbiAgZ2xvYmFsVGhpcy5mZXRjaCA9ICgoaW5wdXQ6IHVua25vd24sIGluaXQ/OiB1bmtub3duKSA9PlxuICAgIFByb21pc2UucmVzb2x2ZShoYW5kbGVyKGlucHV0LCBpbml0KSkpIGFzIHR5cGVvZiBmZXRjaDtcbiAgdHJ5IHtcbiAgICByZXR1cm4gYXdhaXQgYm9keSgpO1xuICB9IGZpbmFsbHkge1xuICAgIGdsb2JhbFRoaXMuZmV0Y2ggPSBvcmlnaW5hbDtcbiAgfVxufVxuXG4vLy8gVGhlIG1lc3NhZ2UgdGhlIEZDTSByZXF1ZXN0IGlzIGJ1aWx0IGZvci5cbmZ1bmN0aW9uIG1lc3NhZ2VXaXRoKG92ZXJyaWRlczogUGFydGlhbDxGY21NZXNzYWdlPiA9IHt9KTogRmNtTWVzc2FnZSB7XG4gIHJldHVybiB7XG4gICAgdGl0bGU6IFwi2KrYsdmI2YrYrFwiLFxuICAgIGJvZHk6IFwi2K7YtdmFINin2YTZitmI2YVcIixcbiAgICBkYXRhOiB7IHR5cGU6IFwicHJvbW9cIiB9LFxuICAgIGltYWdlVXJsOiBudWxsLFxuICAgIC4uLm92ZXJyaWRlcyxcbiAgfTtcbn1cblxuLy8vIFJlYWRzIHRoZSBKU09OIGJvZHkgb3V0IG9mIGEgc3R1YmJlZCByZXF1ZXN0LlxuZnVuY3Rpb24gYm9keU9mKGluaXQ6IHVua25vd24pOiBhbnkge1xuICBjb25zdCBvcHRpb25zID0gaW5pdCBhcyB7IGJvZHk/OiBzdHJpbmcgfTtcbiAgcmV0dXJuIEpTT04ucGFyc2Uob3B0aW9ucy5ib2R5ID8/IFwie31cIik7XG59XG5cbkRlbm8udGVzdChcImEgc2VydmljZSBhY2NvdW50IGlzIHJlYWQgb3V0IG9mIHRoZSBzZWNyZXRcIiwgKCkgPT4ge1xuICBjb25zdCBwYXJzZWQgPSBwYXJzZVNlcnZpY2VBY2NvdW50KFxuICAgIEpTT04uc3RyaW5naWZ5KHtcbiAgICAgIHR5cGU6IFwic2VydmljZV9hY2NvdW50XCIsXG4gICAgICBwcm9qZWN0X2lkOiBcInByb2plY3RcIixcbiAgICAgIGNsaWVudF9lbWFpbDogXCJzYUBwcm9qZWN0LmlhbS5nc2VydmljZWFjY291bnQuY29tXCIsXG4gICAgICBwcml2YXRlX2tleTogXCItLS0tLUJFR0lOIFBSSVZBVEUgS0VZLS0tLS1cXG5hYmNcXG4tLS0tLUVORCBQUklWQVRFIEtFWS0tLS0tXCIsXG4gICAgfSksXG4gICk7XG4gIGFzc2VydEVxdWFscyhwYXJzZWQ/LnByb2plY3RfaWQsIFwicHJvamVjdFwiKTtcbiAgYXNzZXJ0RXF1YWxzKHBhcnNlZD8uY2xpZW50X2VtYWlsLCBcInNhQHByb2plY3QuaWFtLmdzZXJ2aWNlYWNjb3VudC5jb21cIik7XG59KTtcblxuRGVuby50ZXN0KFwiYSBtaXNzaW5nIG9yIGJyb2tlbiBzZWNyZXQgaXMgbm90IGEgY3Jhc2hcIiwgKCkgPT4ge1xuICBhc3NlcnRFcXVhbHMocGFyc2VTZXJ2aWNlQWNjb3VudCh1bmRlZmluZWQpLCBudWxsKTtcbiAgYXNzZXJ0RXF1YWxzKHBhcnNlU2VydmljZUFjY291bnQoXCJub3QganNvblwiKSwgbnVsbCk7XG4gIGFzc2VydEVxdWFscyhwYXJzZVNlcnZpY2VBY2NvdW50KEpTT04uc3RyaW5naWZ5KHsgcHJvamVjdF9pZDogXCJwXCIgfSkpLCBudWxsKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHByaXZhdGUga2V5IGluIFBFTSBpcyBpbXBvcnRlZCBmb3Igc2lnbmluZ1wiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHBhaXIgPSBhd2FpdCBjcnlwdG8uc3VidGxlLmdlbmVyYXRlS2V5KFxuICAgIHtcbiAgICAgIG5hbWU6IFwiUlNBU1NBLVBLQ1MxLXYxXzVcIixcbiAgICAgIG1vZHVsdXNMZW5ndGg6IDIwNDgsXG4gICAgICBwdWJsaWNFeHBvbmVudDogbmV3IFVpbnQ4QXJyYXkoWzEsIDAsIDFdKSxcbiAgICAgIGhhc2g6IFwiU0hBLTI1NlwiLFxuICAgIH0sXG4gICAgdHJ1ZSxcbiAgICBbXCJzaWduXCIsIFwidmVyaWZ5XCJdLFxuICApO1xuICBjb25zdCBwZW0gPSB0b1BlbShhd2FpdCBjcnlwdG8uc3VidGxlLmV4cG9ydEtleShcInBrY3M4XCIsIHBhaXIucHJpdmF0ZUtleSkpO1xuICBjb25zdCBrZXkgPSBhd2FpdCBpbXBvcnRQcml2YXRlS2V5KHBlbSk7XG4gIGFzc2VydEVxdWFscyhrZXkudHlwZSwgXCJwcml2YXRlXCIpO1xuICBhc3NlcnRFcXVhbHMoa2V5LnVzYWdlcy5pbmNsdWRlcyhcInNpZ25cIiksIHRydWUpO1xufSk7XG5cbkRlbm8udGVzdChcInRoZSByZXF1ZXN0IGZvciBhbiBhY2Nlc3MgdG9rZW4gcmVhY2hlcyBHb29nbGVcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBwYWlyID0gYXdhaXQgY3J5cHRvLnN1YnRsZS5nZW5lcmF0ZUtleShcbiAgICB7XG4gICAgICBuYW1lOiBcIlJTQVNTQS1QS0NTMS12MV81XCIsXG4gICAgICBtb2R1bHVzTGVuZ3RoOiAyMDQ4LFxuICAgICAgcHVibGljRXhwb25lbnQ6IG5ldyBVaW50OEFycmF5KFsxLCAwLCAxXSksXG4gICAgICBoYXNoOiBcIlNIQS0yNTZcIixcbiAgICB9LFxuICAgIHRydWUsXG4gICAgW1wic2lnblwiLCBcInZlcmlmeVwiXSxcbiAgKTtcbiAgY29uc3QgcGVtID0gdG9QZW0oYXdhaXQgY3J5cHRvLnN1YnRsZS5leHBvcnRLZXkoXCJwa2NzOFwiLCBwYWlyLnByaXZhdGVLZXkpKTtcblxuICBsZXQgZXJyb3I6IHN0cmluZyB8IG51bGwgPSBudWxsO1xuICB0cnkge1xuICAgIGF3YWl0IGNyZWF0ZUFjY2Vzc1Rva2VuKHtcbiAgICAgIHByb2plY3RfaWQ6IFwibmV3LWNvZmZlZS00ZDE5NlwiLFxuICAgICAgY2xpZW50X2VtYWlsOiBcIm5vdC1hLXJlYWwtYWNjb3VudEBuZXctY29mZmVlLTRkMTk2LmlhbS5nc2VydmljZWFjY291bnQuY29tXCIsXG4gICAgICBwcml2YXRlX2tleTogcGVtLFxuICAgIH0pO1xuICB9IGNhdGNoICh0aHJvd24pIHtcbiAgICBlcnJvciA9IHRocm93biBpbnN0YW5jZW9mIEVycm9yID8gdGhyb3duLm1lc3NhZ2UgOiBTdHJpbmcodGhyb3duKTtcbiAgfVxuXG4gIC8vIFRoZSBrZXkgaXMgYSByZWFsIHNpZ25hdHVyZSwgc28gR29vZ2xlIGFuc3dlcnMgYWJvdXQgdGhlIGFjY291bnQgYW5kIG5vdFxuICAvLyBhYm91dCB0aGUgZm9ybWF0IG9mIHRoZSByZXF1ZXN0LiBBbnkgb3RoZXIgYW5zd2VyIHdvdWxkIG1lYW4gdGhhdCB0aGVcbiAgLy8gc2lnbmF0dXJlIG9yIHRoZSBib2R5IG9mIHRoZSByZXF1ZXN0IGlzIHdyb25nLlxuICBhc3NlcnROb3RFcXVhbHMoZXJyb3IsIG51bGwpO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgL3Rva2VuIGVuZHBvaW50L2kudGVzdChlcnJvciA/PyBcIlwiKSxcbiAgICB0cnVlLFxuICAgIGB1bmV4cGVjdGVkIGFuc3dlciBmcm9tIEdvb2dsZTogJHtlcnJvcn1gLFxuICApO1xufSk7XG5cbkRlbm8udGVzdChcImEgZGVhZCB0b2tlbiBpcyByZWNvZ25pc2VkIGFzIHN1Y2hcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBzZW5kVG9Ub2tlbihcbiAgICBcIm5vdC1hLXJlYWwtYWNjZXNzLXRva2VuXCIsXG4gICAgXCJuZXctY29mZmVlLTRkMTk2XCIsXG4gICAgXCJub3QtYS1yZWFsLXRva2VuXCIsXG4gICAgeyB0aXRsZTogXCJ0XCIsIGJvZHk6IFwiYlwiLCBkYXRhOiB7fSB9LFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0Lm9rLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuZXJyb3IgIT09IHVuZGVmaW5lZCwgdHJ1ZSk7XG59KTtcblxuRGVuby50ZXN0KFwidGhlIEZDTSByZXF1ZXN0IGNhcnJpZXMgdGhlIHBpY3R1cmUgaW4gYm90aCBwbGFjZXNcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBpbWFnZSA9XG4gICAgXCJodHRwczovL3Byb2plY3Quc3VwYWJhc2UuY28vc3RvcmFnZS92MS9vYmplY3QvcHVibGljL3Byb2R1Y3QtaW1hZ2VzL3Byb2R1Y3RzL25vdGlmaWNhdGlvbnMvYS5qcGdcIjtcbiAgbGV0IHNlbnRCb2R5OiBhbnkgPSBudWxsO1xuICBhd2FpdCB3aXRoRmV0Y2hTdHViKChfaW5wdXQsIGluaXQpID0+IHtcbiAgICBzZW50Qm9keSA9IGJvZHlPZihpbml0KTtcbiAgICByZXR1cm4gbmV3IFJlc3BvbnNlKEpTT04uc3RyaW5naWZ5KHsgbmFtZTogXCJwcm9qZWN0cy9wL21lc3NhZ2VzLzFcIiB9KSwge1xuICAgICAgc3RhdHVzOiAyMDAsXG4gICAgfSk7XG4gIH0sICgpID0+IHNlbmRUb1Rva2VuKFwidG9rZW5cIiwgXCJwcm9qZWN0XCIsIFwiZGV2aWNlLXRva2VuXCIsIG1lc3NhZ2VXaXRoKHsgaW1hZ2VVcmw6IGltYWdlIH0pKSk7XG5cbiAgYXNzZXJ0RXF1YWxzKHNlbnRCb2R5Lm1lc3NhZ2Uubm90aWZpY2F0aW9uLmltYWdlLCBpbWFnZSk7XG4gIGFzc2VydEVxdWFscyhzZW50Qm9keS5tZXNzYWdlLmFuZHJvaWQubm90aWZpY2F0aW9uLmltYWdlLCBpbWFnZSk7XG4gIGFzc2VydEVxdWFscyhzZW50Qm9keS5tZXNzYWdlLmFwbnMuZmNtX29wdGlvbnMuaW1hZ2UsIGltYWdlKTtcbiAgYXNzZXJ0RXF1YWxzKHNlbnRCb2R5Lm1lc3NhZ2UuYXBucy5wYXlsb2FkLmFwc1tcIm11dGFibGUtY29udGVudFwiXSwgMSk7XG4gIGFzc2VydEVxdWFscyhzZW50Qm9keS5tZXNzYWdlLm5vdGlmaWNhdGlvbi50aXRsZSwgXCLYqtix2YjZitisXCIpO1xuICBhc3NlcnRFcXVhbHMoc2VudEJvZHkubWVzc2FnZS5hbmRyb2lkLm5vdGlmaWNhdGlvbi5jaGFubmVsX2lkLCBcImRlZmF1bHRfbm90aWZpY2F0aW9uX2NoYW5uZWxcIik7XG59KTtcblxuRGVuby50ZXN0KFwiYSB0ZXh0IG1lc3NhZ2UgYXNrcyBGQ00gZm9yIG5vIHBpY3R1cmUgYXQgYWxsXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IHNlbnRCb2R5OiBhbnkgPSBudWxsO1xuICBhd2FpdCB3aXRoRmV0Y2hTdHViKChfaW5wdXQsIGluaXQpID0+IHtcbiAgICBzZW50Qm9keSA9IGJvZHlPZihpbml0KTtcbiAgICByZXR1cm4gbmV3IFJlc3BvbnNlKEpTT04uc3RyaW5naWZ5KHsgbmFtZTogXCJwcm9qZWN0cy9wL21lc3NhZ2VzLzJcIiB9KSwge1xuICAgICAgc3RhdHVzOiAyMDAsXG4gICAgfSk7XG4gIH0sICgpID0+IHNlbmRUb1Rva2VuKFwidG9rZW5cIiwgXCJwcm9qZWN0XCIsIFwiZGV2aWNlLXRva2VuXCIsIG1lc3NhZ2VXaXRoKCkpKTtcblxuICBhc3NlcnRFcXVhbHMoXCJpbWFnZVwiIGluIHNlbnRCb2R5Lm1lc3NhZ2Uubm90aWZpY2F0aW9uLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhcImltYWdlXCIgaW4gc2VudEJvZHkubWVzc2FnZS5hbmRyb2lkLm5vdGlmaWNhdGlvbiwgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMoXCJhcG5zXCIgaW4gc2VudEJvZHkubWVzc2FnZSwgZmFsc2UpO1xufSk7XG5cbkRlbm8udGVzdChcImEgYmxhbmsgcGljdHVyZSBpcyBkcm9wcGVkIGJlZm9yZSBpdCByZWFjaGVzIEZDTVwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBzZW50Qm9keTogYW55ID0gbnVsbDtcbiAgYXdhaXQgd2l0aEZldGNoU3R1YigoX2lucHV0LCBpbml0KSA9PiB7XG4gICAgc2VudEJvZHkgPSBib2R5T2YoaW5pdCk7XG4gICAgcmV0dXJuIG5ldyBSZXNwb25zZShKU09OLnN0cmluZ2lmeSh7IG5hbWU6IFwicHJvamVjdHMvcC9tZXNzYWdlcy8zXCIgfSksIHtcbiAgICAgIHN0YXR1czogMjAwLFxuICAgIH0pO1xuICB9LCAoKSA9PiBzZW5kVG9Ub2tlbihcInRva2VuXCIsIFwicHJvamVjdFwiLCBcImRldmljZS10b2tlblwiLCBtZXNzYWdlV2l0aCh7IGltYWdlVXJsOiBcIiAgIFwiIH0pKSk7XG5cbiAgYXNzZXJ0RXF1YWxzKFwiaW1hZ2VcIiBpbiBzZW50Qm9keS5tZXNzYWdlLm5vdGlmaWNhdGlvbiwgZmFsc2UpO1xufSk7XG5cbkRlbm8udGVzdChcImFuIGFjY2VzcyB0b2tlbiBpcyByZXVzZWQgd2hpbGUgR29vZ2xlIHNheXMgaXQgaXMgdmFsaWRcIiwgYXN5bmMgKCkgPT4ge1xuICByZXNldEFjY2Vzc1Rva2VuQ2FjaGUoKTtcbiAgY29uc3QgcGVtID0gYXdhaXQgc2VydmljZUFjY291bnRQZW0oKTtcbiAgbGV0IHRva2VuUmVxdWVzdHMgPSAwO1xuICBjb25zdCBhY2NvdW50ID0ge1xuICAgIHByb2plY3RfaWQ6IFwicHJvamVjdFwiLFxuICAgIGNsaWVudF9lbWFpbDogXCJjYWNoZWRAcHJvamVjdC5pYW0uZ3NlcnZpY2VhY2NvdW50LmNvbVwiLFxuICAgIHByaXZhdGVfa2V5OiBwZW0sXG4gIH07XG5cbiAgY29uc3QgZmlyc3QgPSBhd2FpdCB3aXRoRmV0Y2hTdHViKCgpID0+IHtcbiAgICB0b2tlblJlcXVlc3RzICs9IDE7XG4gICAgcmV0dXJuIG5ldyBSZXNwb25zZShcbiAgICAgIEpTT04uc3RyaW5naWZ5KHsgYWNjZXNzX3Rva2VuOiBcImFjY2Vzcy0xXCIsIGV4cGlyZXNfaW46IDM2MDAgfSksXG4gICAgICB7IHN0YXR1czogMjAwIH0sXG4gICAgKTtcbiAgfSwgYXN5bmMgKCkgPT4ge1xuICAgIGNvbnN0IGEgPSBhd2FpdCBjcmVhdGVBY2Nlc3NUb2tlbihhY2NvdW50KTtcbiAgICBjb25zdCBiID0gYXdhaXQgY3JlYXRlQWNjZXNzVG9rZW4oYWNjb3VudCk7XG4gICAgcmV0dXJuIHsgYSwgYiB9O1xuICB9KTtcblxuICBhc3NlcnRFcXVhbHMoZmlyc3QuYSwgXCJhY2Nlc3MtMVwiKTtcbiAgYXNzZXJ0RXF1YWxzKGZpcnN0LmIsIFwiYWNjZXNzLTFcIik7XG4gIGFzc2VydEVxdWFscyh0b2tlblJlcXVlc3RzLCAxKTtcblxuICByZXNldEFjY2Vzc1Rva2VuQ2FjaGUoKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHRva2VuIGNsb3NlIHRvIGl0cyBleHBpcnkgaXMgZmV0Y2hlZCBhZ2FpblwiLCBhc3luYyAoKSA9PiB7XG4gIHJlc2V0QWNjZXNzVG9rZW5DYWNoZSgpO1xuICBjb25zdCBwZW0gPSBhd2FpdCBzZXJ2aWNlQWNjb3VudFBlbSgpO1xuICBsZXQgdG9rZW5SZXF1ZXN0cyA9IDA7XG4gIGNvbnN0IGFjY291bnQgPSB7XG4gICAgcHJvamVjdF9pZDogXCJwcm9qZWN0XCIsXG4gICAgY2xpZW50X2VtYWlsOiBcImV4cGlyaW5nQHByb2plY3QuaWFtLmdzZXJ2aWNlYWNjb3VudC5jb21cIixcbiAgICBwcml2YXRlX2tleTogcGVtLFxuICB9O1xuICAvLyBHb29nbGUgaGFuZHMgYW4gaG91cjsgdGhlIGNsaWVudCBrZWVwcyBzaXh0eSBzZWNvbmRzIGxlc3MgdGhhbiB0aGF0LlxuICBjb25zdCBjbG9jayA9IHsgY3VycmVudDogMV83MDBfMDAwXzAwMF8wMDAgfTtcblxuICBhd2FpdCB3aXRoRmV0Y2hTdHViKCgpID0+IHtcbiAgICB0b2tlblJlcXVlc3RzICs9IDE7XG4gICAgcmV0dXJuIG5ldyBSZXNwb25zZShcbiAgICAgIEpTT04uc3RyaW5naWZ5KHsgYWNjZXNzX3Rva2VuOiBgYWNjZXNzLSR7dG9rZW5SZXF1ZXN0c31gLCBleHBpcmVzX2luOiAzNjAwIH0pLFxuICAgICAgeyBzdGF0dXM6IDIwMCB9LFxuICAgICk7XG4gIH0sIGFzeW5jICgpID0+IHtcbiAgICBhd2FpdCBjcmVhdGVBY2Nlc3NUb2tlbihhY2NvdW50LCAoKSA9PiBjbG9jay5jdXJyZW50KTtcbiAgICBjbG9jay5jdXJyZW50ICs9IDU5ICogNjAgKiAxMDAwO1xuICAgIGF3YWl0IGNyZWF0ZUFjY2Vzc1Rva2VuKGFjY291bnQsICgpID0+IGNsb2NrLmN1cnJlbnQpO1xuICB9KTtcblxuICBhc3NlcnRFcXVhbHModG9rZW5SZXF1ZXN0cywgMik7XG5cbiAgcmVzZXRBY2Nlc3NUb2tlbkNhY2hlKCk7XG59KTtcbiJdLCJuYW1lcyI6W10sIm1hcHBpbmdzIjoiQUFBQSx5Q0FBeUM7QUFDekMsRUFBRTtBQUNGLDRFQUE0RTtBQUM1RSwwRUFBMEU7QUFDMUUsc0VBQXNFO0FBQ3RFLFNBQVMsWUFBWSxFQUFFLGVBQWUsUUFBUSw4Q0FBOEM7QUFDNUYsU0FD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
// denoCacheMetadata=6071300314761262220,1631430956009010823