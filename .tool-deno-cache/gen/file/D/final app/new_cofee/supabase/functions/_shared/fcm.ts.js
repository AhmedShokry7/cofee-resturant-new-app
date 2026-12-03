// supabase/functions/_shared/fcm.ts
//
// FCM HTTP v1 client.
//
// The legacy FCM API, the one that authenticated with the "server key" from
// the Firebase console, was switched off. Delivery therefore goes through the
// HTTP v1 API, which authenticates with a Google service account: the
// function signs a short lived JWT with the private key of the service
// account and exchanges it for an access token.
//
// The service account is a function secret, never a database row and never
// something the app can read:
//
//   supabase secrets set FIREBASE_SERVICE_ACCOUNT='{"type":"service_account",...}'
//
// The JSON is the key file downloaded from
// Firebase console -> Project settings -> Service accounts -> Generate new
// private key. It contains a private key, so it must never leave the server.
/// The fields of the service account key that are needed to send a message.
/// Reads the service account out of the secret, or null when it is missing or
/// malformed.
///
/// A missing service account is a configuration problem, not a crash: the
/// caller records the failure and the customer still sees the notification in
/// the app.
export function parseServiceAccount(raw) {
  if (!raw) return null;
  try {
    const parsed = JSON.parse(raw);
    if (parsed && typeof parsed.project_id === "string" && typeof parsed.client_email === "string" && typeof parsed.private_key === "string") {
      return {
        project_id: parsed.project_id,
        client_email: parsed.client_email,
        private_key: parsed.private_key
      };
    }
    return null;
  } catch  {
    return null;
  }
}
function base64UrlEncode(bytes) {
  let binary = "";
  for (const byte of bytes)binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
function base64UrlEncodeText(text) {
  return base64UrlEncode(new TextEncoder().encode(text));
}
/// Imports the PEM private key of the service account.
///
/// The key file of a Google service account is a PKCS#8 PEM, so the header and
/// the footer are stripped, the body is decoded and the result is imported as
/// a PKCS#8 key. The key is only used to sign, never to decrypt.
export async function importPrivateKey(pem) {
  const body = pem.replace("-----BEGIN PRIVATE KEY-----", "").replace("-----END PRIVATE KEY-----", "").replace(/\s+/g, "");
  const binary = Uint8Array.from(atob(body), (char)=>char.charCodeAt(0));
  return await crypto.subtle.importKey("pkcs8", binary, {
    name: "RSASSA-PKCS1-v1_5",
    hash: "SHA-256"
  }, false, [
    "sign"
  ]);
}
/// Exchanges the service account for a short lived access token.
///
/// The token is valid for an hour, so it is kept in the warm container and
/// reused. A campaign writes one notification row per customer and every row
/// arrives as its own request, so without the cache a thousand customers would
/// mean a thousand JWT exchanges against Google.
const accessTokens = new Map();
/// The seconds an access token is refreshed before it really expires.
const TOKEN_REFRESH_MARGIN_SECONDS = 120;
export async function createAccessToken(serviceAccount, now = Date.now) {
  const cached = accessTokens.get(serviceAccount.client_email);
  if (cached && cached.expiresAt > now()) return cached.token;
  const issuedAt = Math.floor(now() / 1000);
  const header = base64UrlEncodeText(JSON.stringify({
    alg: "RS256",
    typ: "JWT"
  }));
  const claims = base64UrlEncodeText(JSON.stringify({
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: issuedAt,
    exp: issuedAt + 3600
  }));
  const key = await importPrivateKey(serviceAccount.private_key);
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(`${header}.${claims}`));
  const assertion = `${header}.${claims}.${base64UrlEncode(new Uint8Array(signature))}`;
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: {
      "Content-Type": "application/x-www-form-urlencoded"
    },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion
    })
  });
  const text = await response.text();
  if (!response.ok) {
    throw new Error(`Google token endpoint ${response.status}: ${text}`);
  }
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch  {
    json = null;
  }
  if (!json?.access_token) {
    throw new Error("Google token endpoint returned no access token");
  }
  const lifetime = Number.isFinite(json.expires_in) && json.expires_in > 0 ? Math.floor(json.expires_in) : 3600;
  accessTokens.set(serviceAccount.client_email, {
    token: json.access_token,
    expiresAt: now() + (lifetime - TOKEN_REFRESH_MARGIN_SECONDS) * 1000
  });
  return json.access_token;
}
/// Forgets every cached access token. Used by the tests.
export function resetAccessTokenCache() {
  accessTokens.clear();
}
/// Sends one message to one device token.
///
/// A failure is returned instead of thrown: one broken token must not stop
/// the delivery to the other devices of the same customer.
export async function sendToToken(accessToken, projectId, token, message) {
  const imageUrl = message.imageUrl?.trim() || null;
  try {
    const response = await fetch(`https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json"
      },
      body: JSON.stringify({
        message: {
          token,
          notification: {
            title: message.title,
            body: message.body,
            // The generic image is what Android's own banner reads; the
            // platform blocks repeat it for platform-specific renderers.
            ...imageUrl ? {
              image: imageUrl
            } : {}
          },
          data: message.data,
          ...imageUrl ? {
            apns: {
              payload: {
                aps: {
                  "mutable-content": 1
                }
              },
              fcm_options: {
                image: imageUrl
              }
            }
          } : {},
          android: {
            priority: "high",
            notification: {
              channel_id: "default_notification_channel",
              // Android defaults lock-screen visibility to PRIVATE, which
              // conceals the campaign picture on a secure lock screen. The
              // admin explicitly attached this public campaign image, so
              // show that image notification in full while the phone is
              // locked. Text-only notifications retain Android's private
              // default.
              ...imageUrl ? {
                visibility: "PUBLIC",
                // Let Google Play services handle the image notification
                // when FCM delegates it. This avoids making image display
                // depend on the app process being started in time.
                proxy: "ALLOW"
              } : {},
              ...imageUrl ? {
                image: imageUrl
              } : {}
            }
          }
        }
      })
    });
    const text = await response.text();
    if (response.ok) {
      let json = null;
      try {
        json = text ? JSON.parse(text) : null;
      } catch  {
        json = null;
      }
      return {
        ok: true,
        messageId: json?.name
      };
    }
    const invalidToken = /UNREGISTERED|NOTREGISTERED|registration-token-not-registered/i.test(text) || /INVALID_ARGUMENT/i.test(text) && /token/i.test(text);
    return {
      ok: false,
      invalidToken,
      error: `FCM ${response.status}: ${text}`
    };
  } catch (error) {
    return {
      ok: false,
      error: error instanceof Error ? error.message : String(error)
    };
  }
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9fc2hhcmVkL2ZjbS50cyJdLCJzb3VyY2VzQ29udGVudCI6WyIvLyBzdXBhYmFzZS9mdW5jdGlvbnMvX3NoYXJlZC9mY20udHNcbi8vXG4vLyBGQ00gSFRUUCB2MSBjbGllbnQuXG4vL1xuLy8gVGhlIGxlZ2FjeSBGQ00gQVBJLCB0aGUgb25lIHRoYXQgYXV0aGVudGljYXRlZCB3aXRoIHRoZSBcInNlcnZlciBrZXlcIiBmcm9tXG4vLyB0aGUgRmlyZWJhc2UgY29uc29sZSwgd2FzIHN3aXRjaGVkIG9mZi4gRGVsaXZlcnkgdGhlcmVmb3JlIGdvZXMgdGhyb3VnaCB0aGVcbi8vIEhUVFAgdjEgQVBJLCB3aGljaCBhdXRoZW50aWNhdGVzIHdpdGggYSBHb29nbGUgc2VydmljZSBhY2NvdW50OiB0aGVcbi8vIGZ1bmN0aW9uIHNpZ25zIGEgc2hvcnQgbGl2ZWQgSldUIHdpdGggdGhlIHByaXZhdGUga2V5IG9mIHRoZSBzZXJ2aWNlXG4vLyBhY2NvdW50IGFuZCBleGNoYW5nZXMgaXQgZm9yIGFuIGFjY2VzcyB0b2tlbi5cbi8vXG4vLyBUaGUgc2VydmljZSBhY2NvdW50IGlzIGEgZnVuY3Rpb24gc2VjcmV0LCBuZXZlciBhIGRhdGFiYXNlIHJvdyBhbmQgbmV2ZXJcbi8vIHNvbWV0aGluZyB0aGUgYXBwIGNhbiByZWFkOlxuLy9cbi8vICAgc3VwYWJhc2Ugc2VjcmV0cyBzZXQgRklSRUJBU0VfU0VSVklDRV9BQ0NPVU5UPSd7XCJ0eXBlXCI6XCJzZXJ2aWNlX2FjY291bnRcIiwuLi59J1xuLy9cbi8vIFRoZSBKU09OIGlzIHRoZSBrZXkgZmlsZSBkb3dubG9hZGVkIGZyb21cbi8vIEZpcmViYXNlIGNvbnNvbGUgLT4gUHJvamVjdCBzZXR0aW5ncyAtPiBTZXJ2aWNlIGFjY291bnRzIC0+IEdlbmVyYXRlIG5ld1xuLy8gcHJpdmF0ZSBrZXkuIEl0IGNvbnRhaW5zIGEgcHJpdmF0ZSBrZXksIHNvIGl0IG11c3QgbmV2ZXIgbGVhdmUgdGhlIHNlcnZlci5cblxuLy8vIFRoZSBmaWVsZHMgb2YgdGhlIHNlcnZpY2UgYWNjb3VudCBrZXkgdGhhdCBhcmUgbmVlZGVkIHRvIHNlbmQgYSBtZXNzYWdlLlxuZXhwb3J0IHR5cGUgU2VydmljZUFjY291bnQgPSB7XG4gIHByb2plY3RfaWQ6IHN0cmluZztcbiAgY2xpZW50X2VtYWlsOiBzdHJpbmc7XG4gIHByaXZhdGVfa2V5OiBzdHJpbmc7XG59O1xuXG4vLy8gVGhlIG1lc3NhZ2UgdGhhdCBpcyBoYW5kZWQgdG8gRkNNLlxuZXhwb3J0IHR5cGUgRmNtTWVzc2FnZSA9IHtcbiAgdGl0bGU6IHN0cmluZztcbiAgYm9keTogc3RyaW5nO1xuICAvLy8gRkNNIG9ubHkgYWNjZXB0cyBzdHJpbmcgdmFsdWVzIGluIHRoZSBkYXRhIHBheWxvYWQuXG4gIGRhdGE6IFJlY29yZDxzdHJpbmcsIHN0cmluZz47XG4gIC8vLyBBIHB1YmxpYyBwaWN0dXJlIHNob3duIG5leHQgdG8gdGhlIG1lc3NhZ2UsIG9yIG51bGwgZm9yIGEgdGV4dCBtZXNzYWdlLlxuICBpbWFnZVVybD86IHN0cmluZyB8IG51bGw7XG59O1xuXG4vLy8gVGhlIG91dGNvbWUgb2Ygb25lIGRlbGl2ZXJ5IGF0dGVtcHQuXG5leHBvcnQgdHlwZSBGY21TZW5kUmVzdWx0ID0ge1xuICBvazogYm9vbGVhbjtcbiAgbWVzc2FnZUlkPzogc3RyaW5nO1xuICBlcnJvcj86IHN0cmluZztcbiAgLy8vIFRydWUgd2hlbiBGQ00gc2F5cyB0aGUgdG9rZW4gaXMgbm90IHZhbGlkIGFueSBtb3JlLiBUaGUgY2FsbGVyIHRoZW5cbiAgLy8vIGRlbGV0ZXMgdGhlIHRva2VuIGluc3RlYWQgb2YgdHJ5aW5nIGFnYWluIG9uIHRoZSBuZXh0IG5vdGlmaWNhdGlvbi5cbiAgaW52YWxpZFRva2VuPzogYm9vbGVhbjtcbn07XG5cbi8vLyBSZWFkcyB0aGUgc2VydmljZSBhY2NvdW50IG91dCBvZiB0aGUgc2VjcmV0LCBvciBudWxsIHdoZW4gaXQgaXMgbWlzc2luZyBvclxuLy8vIG1hbGZvcm1lZC5cbi8vL1xuLy8vIEEgbWlzc2luZyBzZXJ2aWNlIGFjY291bnQgaXMgYSBjb25maWd1cmF0aW9uIHByb2JsZW0sIG5vdCBhIGNyYXNoOiB0aGVcbi8vLyBjYWxsZXIgcmVjb3JkcyB0aGUgZmFpbHVyZSBhbmQgdGhlIGN1c3RvbWVyIHN0aWxsIHNlZXMgdGhlIG5vdGlmaWNhdGlvbiBpblxuLy8vIHRoZSBhcHAuXG5leHBvcnQgZnVuY3Rpb24gcGFyc2VTZXJ2aWNlQWNjb3VudChyYXc6IHN0cmluZyB8IHVuZGVmaW5lZCk6IFNlcnZpY2VBY2NvdW50IHwgbnVsbCB7XG4gIGlmICghcmF3KSByZXR1cm4gbnVsbDtcbiAgdHJ5IHtcbiAgICBjb25zdCBwYXJzZWQgPSBKU09OLnBhcnNlKHJhdyk7XG4gICAgaWYgKFxuICAgICAgcGFyc2VkICYmXG4gICAgICB0eXBlb2YgcGFyc2VkLnByb2plY3RfaWQgPT09IFwic3RyaW5nXCIgJiZcbiAgICAgIHR5cGVvZiBwYXJzZWQuY2xpZW50X2VtYWlsID09PSBcInN0cmluZ1wiICYmXG4gICAgICB0eXBlb2YgcGFyc2VkLnByaXZhdGVfa2V5ID09PSBcInN0cmluZ1wiXG4gICAgKSB7XG4gICAgICByZXR1cm4ge1xuICAgICAgICBwcm9qZWN0X2lkOiBwYXJzZWQucHJvamVjdF9pZCxcbiAgICAgICAgY2xpZW50X2VtYWlsOiBwYXJzZWQuY2xpZW50X2VtYWlsLFxuICAgICAgICBwcml2YXRlX2tleTogcGFyc2VkLnByaXZhdGVfa2V5LFxuICAgICAgfTtcbiAgICB9XG4gICAgcmV0dXJuIG51bGw7XG4gIH0gY2F0Y2gge1xuICAgIHJldHVybiBudWxsO1xuICB9XG59XG5cbmZ1bmN0aW9uIGJhc2U2NFVybEVuY29kZShieXRlczogVWludDhBcnJheSk6IHN0cmluZyB7XG4gIGxldCBiaW5hcnkgPSBcIlwiO1xuICBmb3IgKGNvbnN0IGJ5dGUgb2YgYnl0ZXMpIGJpbmFyeSArPSBTdHJpbmcuZnJvbUNoYXJDb2RlKGJ5dGUpO1xuICByZXR1cm4gYnRvYShiaW5hcnkpXG4gICAgLnJlcGxhY2UoL1xcKy9nLCBcIi1cIilcbiAgICAucmVwbGFjZSgvXFwvL2csIFwiX1wiKVxuICAgIC5yZXBsYWNlKC89KyQvLCBcIlwiKTtcbn1cblxuZnVuY3Rpb24gYmFzZTY0VXJsRW5jb2RlVGV4dCh0ZXh0OiBzdHJpbmcpOiBzdHJpbmcge1xuICByZXR1cm4gYmFzZTY0VXJsRW5jb2RlKG5ldyBUZXh0RW5jb2RlcigpLmVuY29kZSh0ZXh0KSk7XG59XG5cbi8vLyBJbXBvcnRzIHRoZSBQRU0gcHJpdmF0ZSBrZXkgb2YgdGhlIHNlcnZpY2UgYWNjb3VudC5cbi8vL1xuLy8vIFRoZSBrZXkgZmlsZSBvZiBhIEdvb2dsZSBzZXJ2aWNlIGFjY291bnQgaXMgYSBQS0NTIzggUEVNLCBzbyB0aGUgaGVhZGVyIGFuZFxuLy8vIHRoZSBmb290ZXIgYXJlIHN0cmlwcGVkLCB0aGUgYm9keSBpcyBkZWNvZGVkIGFuZCB0aGUgcmVzdWx0IGlzIGltcG9ydGVkIGFzXG4vLy8gYSBQS0NTIzgga2V5LiBUaGUga2V5IGlzIG9ubHkgdXNlZCB0byBzaWduLCBuZXZlciB0byBkZWNyeXB0LlxuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIGltcG9ydFByaXZhdGVLZXkocGVtOiBzdHJpbmcpOiBQcm9taXNlPENyeXB0b0tleT4ge1xuICBjb25zdCBib2R5ID0gcGVtXG4gICAgLnJlcGxhY2UoXCItLS0tLUJFR0lOIFBSSVZBVEUgS0VZLS0tLS1cIiwgXCJcIilcbiAgICAucmVwbGFjZShcIi0tLS0tRU5EIFBSSVZBVEUgS0VZLS0tLS1cIiwgXCJcIilcbiAgICAucmVwbGFjZSgvXFxzKy9nLCBcIlwiKTtcbiAgY29uc3QgYmluYXJ5ID0gVWludDhBcnJheS5mcm9tKGF0b2IoYm9keSksIChjaGFyKSA9PiBjaGFyLmNoYXJDb2RlQXQoMCkpO1xuICByZXR1cm4gYXdhaXQgY3J5cHRvLnN1YnRsZS5pbXBvcnRLZXkoXG4gICAgXCJwa2NzOFwiLFxuICAgIGJpbmFyeSxcbiAgICB7IG5hbWU6IFwiUlNBU1NBLVBLQ1MxLXYxXzVcIiwgaGFzaDogXCJTSEEtMjU2XCIgfSxcbiAgICBmYWxzZSxcbiAgICBbXCJzaWduXCJdLFxuICApO1xufVxuXG4vLy8gRXhjaGFuZ2VzIHRoZSBzZXJ2aWNlIGFjY291bnQgZm9yIGEgc2hvcnQgbGl2ZWQgYWNjZXNzIHRva2VuLlxuLy8vXG4vLy8gVGhlIHRva2VuIGlzIHZhbGlkIGZvciBhbiBob3VyLCBzbyBpdCBpcyBrZXB0IGluIHRoZSB3YXJtIGNvbnRhaW5lciBhbmRcbi8vLyByZXVzZWQuIEEgY2FtcGFpZ24gd3JpdGVzIG9uZSBub3RpZmljYXRpb24gcm93IHBlciBjdXN0b21lciBhbmQgZXZlcnkgcm93XG4vLy8gYXJyaXZlcyBhcyBpdHMgb3duIHJlcXVlc3QsIHNvIHdpdGhvdXQgdGhlIGNhY2hlIGEgdGhvdXNhbmQgY3VzdG9tZXJzIHdvdWxkXG4vLy8gbWVhbiBhIHRob3VzYW5kIEpXVCBleGNoYW5nZXMgYWdhaW5zdCBHb29nbGUuXG5jb25zdCBhY2Nlc3NUb2tlbnMgPSBuZXcgTWFwPHN0cmluZywgeyB0b2tlbjogc3RyaW5nOyBleHBpcmVzQXQ6IG51bWJlciB9PigpO1xuXG4vLy8gVGhlIHNlY29uZHMgYW4gYWNjZXNzIHRva2VuIGlzIHJlZnJlc2hlZCBiZWZvcmUgaXQgcmVhbGx5IGV4cGlyZXMuXG5jb25zdCBUT0tFTl9SRUZSRVNIX01BUkdJTl9TRUNPTkRTID0gMTIwO1xuXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gY3JlYXRlQWNjZXNzVG9rZW4oXG4gIHNlcnZpY2VBY2NvdW50OiBTZXJ2aWNlQWNjb3VudCxcbiAgbm93OiAoKSA9PiBudW1iZXIgPSBEYXRlLm5vdyxcbik6IFByb21pc2U8c3RyaW5nPiB7XG4gIGNvbnN0IGNhY2hlZCA9IGFjY2Vzc1Rva2Vucy5nZXQoc2VydmljZUFjY291bnQuY2xpZW50X2VtYWlsKTtcbiAgaWYgKGNhY2hlZCAmJiBjYWNoZWQuZXhwaXJlc0F0ID4gbm93KCkpIHJldHVybiBjYWNoZWQudG9rZW47XG5cbiAgY29uc3QgaXNzdWVkQXQgPSBNYXRoLmZsb29yKG5vdygpIC8gMTAwMCk7XG4gIGNvbnN0IGhlYWRlciA9IGJhc2U2NFVybEVuY29kZVRleHQoXG4gICAgSlNPTi5zdHJpbmdpZnkoeyBhbGc6IFwiUlMyNTZcIiwgdHlwOiBcIkpXVFwiIH0pLFxuICApO1xuICBjb25zdCBjbGFpbXMgPSBiYXNlNjRVcmxFbmNvZGVUZXh0KFxuICAgIEpTT04uc3RyaW5naWZ5KHtcbiAgICAgIGlzczogc2VydmljZUFjY291bnQuY2xpZW50X2VtYWlsLFxuICAgICAgc2NvcGU6IFwiaHR0cHM6Ly93d3cuZ29vZ2xlYXBpcy5jb20vYXV0aC9maXJlYmFzZS5tZXNzYWdpbmdcIixcbiAgICAgIGF1ZDogXCJodHRwczovL29hdXRoMi5nb29nbGVhcGlzLmNvbS90b2tlblwiLFxuICAgICAgaWF0OiBpc3N1ZWRBdCxcbiAgICAgIGV4cDogaXNzdWVkQXQgKyAzNjAwLFxuICAgIH0pLFxuICApO1xuXG4gIGNvbnN0IGtleSA9IGF3YWl0IGltcG9ydFByaXZhdGVLZXkoc2VydmljZUFjY291bnQucHJpdmF0ZV9rZXkpO1xuICBjb25zdCBzaWduYXR1cmUgPSBhd2FpdCBjcnlwdG8uc3VidGxlLnNpZ24oXG4gICAgXCJSU0FTU0EtUEtDUzEtdjFfNVwiLFxuICAgIGtleSxcbiAgICBuZXcgVGV4dEVuY29kZXIoKS5lbmNvZGUoYCR7aGVhZGVyfS4ke2NsYWltc31gKSxcbiAgKTtcbiAgY29uc3QgYXNzZXJ0aW9uID0gYCR7aGVhZGVyfS4ke2NsYWltc30uJHtiYXNlNjRVcmxFbmNvZGUobmV3IFVpbnQ4QXJyYXkoc2lnbmF0dXJlKSl9YDtcblxuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGZldGNoKFwiaHR0cHM6Ly9vYXV0aDIuZ29vZ2xlYXBpcy5jb20vdG9rZW5cIiwge1xuICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgaGVhZGVyczogeyBcIkNvbnRlbnQtVHlwZVwiOiBcImFwcGxpY2F0aW9uL3gtd3d3LWZvcm0tdXJsZW5jb2RlZFwiIH0sXG4gICAgYm9keTogbmV3IFVSTFNlYXJjaFBhcmFtcyh7XG4gICAgICBncmFudF90eXBlOiBcInVybjppZXRmOnBhcmFtczpvYXV0aDpncmFudC10eXBlOmp3dC1iZWFyZXJcIixcbiAgICAgIGFzc2VydGlvbixcbiAgICB9KSxcbiAgfSk7XG5cbiAgY29uc3QgdGV4dCA9IGF3YWl0IHJlc3BvbnNlLnRleHQoKTtcbiAgaWYgKCFyZXNwb25zZS5vaykge1xuICAgIHRocm93IG5ldyBFcnJvcihgR29vZ2xlIHRva2VuIGVuZHBvaW50ICR7cmVzcG9uc2Uuc3RhdHVzfTogJHt0ZXh0fWApO1xuICB9XG4gIGxldCBqc29uOiBhbnkgPSBudWxsO1xuICB0cnkge1xuICAgIGpzb24gPSB0ZXh0ID8gSlNPTi5wYXJzZSh0ZXh0KSA6IG51bGw7XG4gIH0gY2F0Y2gge1xuICAgIGpzb24gPSBudWxsO1xuICB9XG4gIGlmICghanNvbj8uYWNjZXNzX3Rva2VuKSB7XG4gICAgdGhyb3cgbmV3IEVycm9yKFwiR29vZ2xlIHRva2VuIGVuZHBvaW50IHJldHVybmVkIG5vIGFjY2VzcyB0b2tlblwiKTtcbiAgfVxuXG4gIGNvbnN0IGxpZmV0aW1lID0gTnVtYmVyLmlzRmluaXRlKGpzb24uZXhwaXJlc19pbikgJiYganNvbi5leHBpcmVzX2luID4gMFxuICAgID8gTWF0aC5mbG9vcihqc29uLmV4cGlyZXNfaW4pXG4gICAgOiAzNjAwO1xuICBhY2Nlc3NUb2tlbnMuc2V0KHNlcnZpY2VBY2NvdW50LmNsaWVudF9lbWFpbCwge1xuICAgIHRva2VuOiBqc29uLmFjY2Vzc190b2tlbiBhcyBzdHJpbmcsXG4gICAgZXhwaXJlc0F0OiBub3coKSArIChsaWZldGltZSAtIFRPS0VOX1JFRlJFU0hfTUFSR0lOX1NFQ09ORFMpICogMTAwMCxcbiAgfSk7XG4gIHJldHVybiBqc29uLmFjY2Vzc190b2tlbiBhcyBzdHJpbmc7XG59XG5cbi8vLyBGb3JnZXRzIGV2ZXJ5IGNhY2hlZCBhY2Nlc3MgdG9rZW4uIFVzZWQgYnkgdGhlIHRlc3RzLlxuZXhwb3J0IGZ1bmN0aW9uIHJlc2V0QWNjZXNzVG9rZW5DYWNoZSgpOiB2b2lkIHtcbiAgYWNjZXNzVG9rZW5zLmNsZWFyKCk7XG59XG5cbi8vLyBTZW5kcyBvbmUgbWVzc2FnZSB0byBvbmUgZGV2aWNlIHRva2VuLlxuLy8vXG4vLy8gQSBmYWlsdXJlIGlzIHJldHVybmVkIGluc3RlYWQgb2YgdGhyb3duOiBvbmUgYnJva2VuIHRva2VuIG11c3Qgbm90IHN0b3Bcbi8vLyB0aGUgZGVsaXZlcnkgdG8gdGhlIG90aGVyIGRldmljZXMgb2YgdGhlIHNhbWUgY3VzdG9tZXIuXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gc2VuZFRvVG9rZW4oXG4gIGFjY2Vzc1Rva2VuOiBzdHJpbmcsXG4gIHByb2plY3RJZDogc3RyaW5nLFxuICB0b2tlbjogc3RyaW5nLFxuICBtZXNzYWdlOiBGY21NZXNzYWdlLFxuKTogUHJvbWlzZTxGY21TZW5kUmVzdWx0PiB7XG4gIGNvbnN0IGltYWdlVXJsID0gbWVzc2FnZS5pbWFnZVVybD8udHJpbSgpIHx8IG51bGw7XG4gIHRyeSB7XG4gICAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBmZXRjaChcbiAgICAgIGBodHRwczovL2ZjbS5nb29nbGVhcGlzLmNvbS92MS9wcm9qZWN0cy8ke3Byb2plY3RJZH0vbWVzc2FnZXM6c2VuZGAsXG4gICAgICB7XG4gICAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICAgIGhlYWRlcnM6IHtcbiAgICAgICAgICBBdXRob3JpemF0aW9uOiBgQmVhcmVyICR7YWNjZXNzVG9rZW59YCxcbiAgICAgICAgICBcIkNvbnRlbnQtVHlwZVwiOiBcImFwcGxpY2F0aW9uL2pzb25cIixcbiAgICAgICAgfSxcbiAgICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICAgIG1lc3NhZ2U6IHtcbiAgICAgICAgICAgIHRva2VuLFxuICAgICAgICAgICAgbm90aWZpY2F0aW9uOiB7XG4gICAgICAgICAgICAgIHRpdGxlOiBtZXNzYWdlLnRpdGxlLFxuICAgICAgICAgICAgICBib2R5OiBtZXNzYWdlLmJvZHksXG4gICAgICAgICAgICAgIC8vIFRoZSBnZW5lcmljIGltYWdlIGlzIHdoYXQgQW5kcm9pZCdzIG93biBiYW5uZXIgcmVhZHM7IHRoZVxuICAgICAgICAgICAgICAvLyBwbGF0Zm9ybSBibG9ja3MgcmVwZWF0IGl0IGZvciBwbGF0Zm9ybS1zcGVjaWZpYyByZW5kZXJlcnMuXG4gICAgICAgICAgICAgIC4uLihpbWFnZVVybCA/IHsgaW1hZ2U6IGltYWdlVXJsIH0gOiB7fSksXG4gICAgICAgICAgICB9LFxuICAgICAgICAgICAgZGF0YTogbWVzc2FnZS5kYXRhLFxuICAgICAgICAgICAgLi4uKGltYWdlVXJsXG4gICAgICAgICAgICAgID8ge1xuICAgICAgICAgICAgICAgIGFwbnM6IHtcbiAgICAgICAgICAgICAgICAgIHBheWxvYWQ6IHtcbiAgICAgICAgICAgICAgICAgICAgYXBzOiB7IFwibXV0YWJsZS1jb250ZW50XCI6IDEgfSxcbiAgICAgICAgICAgICAgICAgIH0sXG4gICAgICAgICAgICAgICAgICBmY21fb3B0aW9uczogeyBpbWFnZTogaW1hZ2VVcmwgfSxcbiAgICAgICAgICAgICAgICB9LFxuICAgICAgICAgICAgICB9XG4gICAgICAgICAgICAgIDoge30pLFxuICAgICAgICAgICAgYW5kcm9pZDoge1xuICAgICAgICAgICAgICBwcmlvcml0eTogXCJoaWdoXCIsXG4gICAgICAgICAgICAgIG5vdGlmaWNhdGlvbjoge1xuICAgICAgICAgICAgICAgIGNoYW5uZWxfaWQ6IFwiZGVmYXVsdF9ub3RpZmljYXRpb25fY2hhbm5lbFwiLFxuICAgICAgICAgICAgICAgIC8vIEFuZHJvaWQgZGVmYXVsdHMgbG9jay1zY3JlZW4gdmlzaWJpbGl0eSB0byBQUklWQVRFLCB3aGljaFxuICAgICAgICAgICAgICAgIC8vIGNvbmNlYWxzIHRoZSBjYW1wYWlnbiBwaWN0dXJlIG9uIGEgc2VjdXJlIGxvY2sgc2NyZWVuLiBUaGVcbiAgICAgICAgICAgICAgICAvLyBhZG1pbiBleHBsaWNpdGx5IGF0dGFjaGVkIHRoaXMgcHVibGljIGNhbXBhaWduIGltYWdlLCBzb1xuICAgICAgICAgICAgICAgIC8vIHNob3cgdGhhdCBpbWFnZSBub3RpZmljYXRpb24gaW4gZnVsbCB3aGlsZSB0aGUgcGhvbmUgaXNcbiAgICAgICAgICAgICAgICAvLyBsb2NrZWQuIFRleHQtb25seSBub3RpZmljYXRpb25zIHJldGFpbiBBbmRyb2lkJ3MgcHJpdmF0ZVxuICAgICAgICAgICAgICAgIC8vIGRlZmF1bHQuXG4gICAgICAgICAgICAgICAgLi4uKGltYWdlVXJsXG4gICAgICAgICAgICAgICAgICA/IHtcbiAgICAgICAgICAgICAgICAgICAgdmlzaWJpbGl0eTogXCJQVUJMSUNcIixcbiAgICAgICAgICAgICAgICAgICAgLy8gTGV0IEdvb2dsZSBQbGF5IHNlcnZpY2VzIGhhbmRsZSB0aGUgaW1hZ2Ugbm90aWZpY2F0aW9uXG4gICAgICAgICAgICAgICAgICAgIC8vIHdoZW4gRkNNIGRlbGVnYXRlcyBpdC4gVGhpcyBhdm9pZHMgbWFraW5nIGltYWdlIGRpc3BsYXlcbiAgICAgICAgICAgICAgICAgICAgLy8gZGVwZW5kIG9uIHRoZSBhcHAgcHJvY2VzcyBiZWluZyBzdGFydGVkIGluIHRpbWUuXG4gICAgICAgICAgICAgICAgICAgIHByb3h5OiBcIkFMTE9XXCIsXG4gICAgICAgICAgICAgICAgICB9XG4gICAgICAgICAgICAgICAgICA6IHt9KSxcbiAgICAgICAgICAgICAgICAuLi4oaW1hZ2VVcmwgPyB7IGltYWdlOiBpbWFnZVVybCB9IDoge30pLFxuICAgICAgICAgICAgICB9LFxuICAgICAgICAgICAgfSxcbiAgICAgICAgICB9LFxuICAgICAgICB9KSxcbiAgICAgIH0sXG4gICAgKTtcblxuICAgIGNvbnN0IHRleHQgPSBhd2FpdCByZXNwb25zZS50ZXh0KCk7XG4gICAgaWYgKHJlc3BvbnNlLm9rKSB7XG4gICAgICBsZXQganNvbjogYW55ID0gbnVsbDtcbiAgICAgIHRyeSB7XG4gICAgICAgIGpzb24gPSB0ZXh0ID8gSlNPTi5wYXJzZSh0ZXh0KSA6IG51bGw7XG4gICAgICB9IGNhdGNoIHtcbiAgICAgICAganNvbiA9IG51bGw7XG4gICAgICB9XG4gICAgICByZXR1cm4geyBvazogdHJ1ZSwgbWVzc2FnZUlkOiBqc29uPy5uYW1lIH07XG4gICAgfVxuXG4gICAgY29uc3QgaW52YWxpZFRva2VuID1cbiAgICAgIC9VTlJFR0lTVEVSRUR8Tk9UUkVHSVNURVJFRHxyZWdpc3RyYXRpb24tdG9rZW4tbm90LXJlZ2lzdGVyZWQvaS50ZXN0KFxuICAgICAgICB0ZXh0LFxuICAgICAgKSB8fFxuICAgICAgKC9JTlZBTElEX0FSR1VNRU5UL2kudGVzdCh0ZXh0KSAmJiAvdG9rZW4vaS50ZXN0KHRleHQpKTtcbiAgICByZXR1cm4ge1xuICAgICAgb2s6IGZhbHNlLFxuICAgICAgaW52YWxpZFRva2VuLFxuICAgICAgZXJyb3I6IGBGQ00gJHtyZXNwb25zZS5zdGF0dXN9OiAke3RleHR9YCxcbiAgICB9O1xuICB9IGNhdGNoIChlcnJvcikge1xuICAgIHJldHVybiB7IG9rOiBmYWxzZSwgZXJyb3I6IGVycm9yIGluc3RhbmNlb2YgRXJyb3IgPyBlcnJvci5tZXNzYWdlIDogU3RyaW5nKGVycm9yKSB9O1xuICB9XG59XG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEsb0NBQW9DO0FBQ3BDLEVBQUU7QUFDRixzQkFBc0I7QUFDdEIsRUFBRTtBQUNGLDRFQUE0RTtBQUM1RSw4RUFBOEU7QUFDOUUsc0VBQXNFO0FBQ3RFLHVFQUF1RTtBQUN2RSxnREFBZ0Q7QUFDaEQsRUFBRTtBQUNGLDJFQUEyRTtBQUMzRSw4QkFBOEI7QUFDOUIsRUFBRTtBQUNGLG1GQUFtRjtBQUNuRixFQUFFO0FBQ0YsMkNBQTJDO0FBQzNDLDJFQUEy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
// denoCacheMetadata=3190441104847130429,6445666598314321604