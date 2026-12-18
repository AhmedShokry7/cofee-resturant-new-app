// supabase/functions/_shared/assistant-guard.test.ts
//
// F1: the caller's address must come from a value the caller cannot choose.
//
// The tests below prove the property that matters: sending a header can
// never move a request into a different rate limit bucket.
import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { buildCallerIdentity, clientIpFromRequest, interpretQuotaRow, normalizeIp, retryAfterSeconds } from "./assistant-guard.ts";
function requestWith(headers) {
  return new Request("https://example.test/functions/v1/ai-assistant", {
    method: "POST",
    headers
  });
}
Deno.test("a forged x-forwarded-for cannot choose the bucket", async ()=>{
  // The platform appends its own entry to whatever the caller sent. The
  // caller controls the left of the chain, never the right.
  const forged = requestWith({
    "x-forwarded-for": "10.0.0.7, 203.0.113.9"
  });
  const trusted = requestWith({
    "x-forwarded-for": "203.0.113.9"
  });
  assertEquals(clientIpFromRequest(forged), clientIpFromRequest(trusted), "a forged prefix must not change the identity");
  assertEquals(clientIpFromRequest(forged), "203.0.113.9");
});
Deno.test("rotating the forged value keeps one identity", async ()=>{
  const keys = new Set();
  for (const spoofed of [
    "10.0.0.1",
    "10.0.0.2",
    "10.0.0.3",
    "10.0.0.4"
  ]){
    const identity = await buildCallerIdentity(null, requestWith({
      "x-forwarded-for": `${spoofed}, 203.0.113.9`
    }));
    assertEquals(identity.kind, "guest");
    keys.add(identity.key);
  }
  assertEquals(keys.size, 1, "every request landed in the same bucket");
});
Deno.test("a valid trusted source is used", async ()=>{
  assertEquals(clientIpFromRequest(requestWith({
    "x-forwarded-for": "198.51.100.7"
  })), "198.51.100.7");
  assertEquals(clientIpFromRequest(requestWith({
    "x-forwarded-for": "2001:db8::1"
  })), "2001:db8::1");
});
Deno.test("a missing header leaves the caller unidentified", async ()=>{
  assertEquals(clientIpFromRequest(requestWith({})), null);
  const identity = await buildCallerIdentity(null, requestWith({}));
  assertEquals(identity.kind, "unidentified");
  assertEquals(identity.key, null);
});
Deno.test("malformed metadata is refused rather than guessed", async ()=>{
  for (const bad of [
    "not-an-ip",
    "999.999.999.999",
    "203.0.113.9.7",
    "203.0.113.9:80:80",
    "",
    "   ",
    "localhost"
  ]){
    assertEquals(clientIpFromRequest(requestWith({
      "x-forwarded-for": bad
    })), null, `accepted a malformed address: ${bad}`);
  }
});
Deno.test("the last entry is the only one that counts", async ()=>{
  // A forged chain whose last entry is malformed must not fall back to the
  // forged entries to the left of it.
  const req = requestWith({
    "x-forwarded-for": "10.0.0.7, garbage"
  });
  assertEquals(clientIpFromRequest(req), null);
});
Deno.test("private and reserved addresses are not client identities", async ()=>{
  for (const privateIp of [
    "127.0.0.1",
    "10.1.2.3",
    "172.16.5.4",
    "192.168.1.1",
    "169.254.1.1",
    "100.64.0.1",
    "0.0.0.0",
    "224.0.0.1",
    "::1",
    "fc00::1",
    "fe80::1",
    "::"
  ]){
    assertEquals(normalizeIp(privateIp), null, `accepted a non-public address: ${privateIp}`);
  }
});
Deno.test("an address with a port or brackets is normalized", ()=>{
  assertEquals(normalizeIp("203.0.113.9:44321"), "203.0.113.9");
  assertEquals(normalizeIp("[2001:db8::1]:8080"), "2001:db8::1");
  assertEquals(normalizeIp("  203.0.113.9  "), "203.0.113.9");
});
Deno.test("a forged header cannot take a signed-in customer out of their bucket", async ()=>{
  const userId = "11111111-2222-3333-4444-555555555555";
  const withForged = await buildCallerIdentity(userId, requestWith({
    "x-forwarded-for": "10.0.0.7, 203.0.113.9"
  }));
  assertEquals(withForged.kind, "user");
  assertEquals(withForged.key, `user:${userId}`);
});
Deno.test("a guest identity never contains the raw address", async ()=>{
  const identity = await buildCallerIdentity(null, requestWith({
    "x-forwarded-for": "203.0.113.9"
  }));
  assertEquals(identity.kind, "guest");
  assertEquals(String(identity.key).includes("203.0.113.9"), false);
  assertEquals(String(identity.key).startsWith("guest:"), true);
});
Deno.test("a guest and a signed-in customer get different limits", async ()=>{
  const guest = await buildCallerIdentity(null, requestWith({
    "x-forwarded-for": "203.0.113.9"
  }));
  const user = await buildCallerIdentity("11111111-2222-3333-4444-555555555555", requestWith({
    "x-forwarded-for": "203.0.113.9"
  }));
  assertEquals(guest.kind, "guest");
  assertEquals(user.kind, "user");
  assertEquals(guest.key === user.key, false);
});
Deno.test("a malformed counter answer is a failure, not an allowance", ()=>{
  assertEquals(interpretQuotaRow(null, 15).kind, "unavailable");
  assertEquals(interpretQuotaRow({}, 15).kind, "unavailable");
  assertEquals(interpretQuotaRow({
    allowed: "yes"
  }, 15).kind, "unavailable");
  assertEquals(interpretQuotaRow({
    allowed: true,
    remaining: "many"
  }, 15).kind, "unavailable");
  assertEquals(interpretQuotaRow({
    allowed: true,
    remaining: 3
  }, 15).kind, "allow");
  assertEquals(interpretQuotaRow({
    allowed: false,
    remaining: 0
  }, 15).kind, "deny");
});
Deno.test("the retry hint comes from the window the counter reported", ()=>{
  const now = new Date("2026-10-20T12:00:00.000Z");
  assertEquals(retryAfterSeconds("2026-10-20T12:30:00.000Z", now), 1800);
  assertEquals(retryAfterSeconds("2026-10-20T11:00:00.000Z", now), 0);
  assertEquals(retryAfterSeconds(null, now), null);
  assertEquals(retryAfterSeconds("not-a-date", now), null);
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9fc2hhcmVkL2Fzc2lzdGFudC1ndWFyZC50ZXN0LnRzIl0sInNvdXJjZXNDb250ZW50IjpbIi8vIHN1cGFiYXNlL2Z1bmN0aW9ucy9fc2hhcmVkL2Fzc2lzdGFudC1ndWFyZC50ZXN0LnRzXHJcbi8vXHJcbi8vIEYxOiB0aGUgY2FsbGVyJ3MgYWRkcmVzcyBtdXN0IGNvbWUgZnJvbSBhIHZhbHVlIHRoZSBjYWxsZXIgY2Fubm90IGNob29zZS5cclxuLy9cclxuLy8gVGhlIHRlc3RzIGJlbG93IHByb3ZlIHRoZSBwcm9wZXJ0eSB0aGF0IG1hdHRlcnM6IHNlbmRpbmcgYSBoZWFkZXIgY2FuXHJcbi8vIG5ldmVyIG1vdmUgYSByZXF1ZXN0IGludG8gYSBkaWZmZXJlbnQgcmF0ZSBsaW1pdCBidWNrZXQuXHJcbmltcG9ydCB7XHJcbiAgYXNzZXJ0LFxyXG4gIGFzc2VydEVxdWFscyxcclxufSBmcm9tIFwiaHR0cHM6Ly9kZW5vLmxhbmQvc3RkQDAuMjI0LjAvYXNzZXJ0L21vZC50c1wiO1xyXG5pbXBvcnQge1xyXG4gIGJ1aWxkQ2FsbGVySWRlbnRpdHksXHJcbiAgY2xpZW50SXBGcm9tUmVxdWVzdCxcclxuICBpbnRlcnByZXRRdW90YVJvdyxcclxuICBub3JtYWxpemVJcCxcclxuICByZXRyeUFmdGVyU2Vjb25kcyxcclxufSBmcm9tIFwiLi9hc3Npc3RhbnQtZ3VhcmQudHNcIjtcclxuXHJcbmZ1bmN0aW9uIHJlcXVlc3RXaXRoKGhlYWRlcnM6IFJlY29yZDxzdHJpbmcsIHN0cmluZz4pOiBSZXF1ZXN0IHtcclxuICByZXR1cm4gbmV3IFJlcXVlc3QoXCJodHRwczovL2V4YW1wbGUudGVzdC9mdW5jdGlvbnMvdjEvYWktYXNzaXN0YW50XCIsIHtcclxuICAgIG1ldGhvZDogXCJQT1NUXCIsXHJcbiAgICBoZWFkZXJzLFxyXG4gIH0pO1xyXG59XHJcblxyXG5EZW5vLnRlc3QoXCJhIGZvcmdlZCB4LWZvcndhcmRlZC1mb3IgY2Fubm90IGNob29zZSB0aGUgYnVja2V0XCIsIGFzeW5jICgpID0+IHtcclxuICAvLyBUaGUgcGxhdGZvcm0gYXBwZW5kcyBpdHMgb3duIGVudHJ5IHRvIHdoYXRldmVyIHRoZSBjYWxsZXIgc2VudC4gVGhlXHJcbiAgLy8gY2FsbGVyIGNvbnRyb2xzIHRoZSBsZWZ0IG9mIHRoZSBjaGFpbiwgbmV2ZXIgdGhlIHJpZ2h0LlxyXG4gIGNvbnN0IGZvcmdlZCA9IHJlcXVlc3RXaXRoKHtcclxuICAgIFwieC1mb3J3YXJkZWQtZm9yXCI6IFwiMTAuMC4wLjcsIDIwMy4wLjExMy45XCIsXHJcbiAgfSk7XHJcbiAgY29uc3QgdHJ1c3RlZCA9IHJlcXVlc3RXaXRoKHtcclxuICAgIFwieC1mb3J3YXJkZWQtZm9yXCI6IFwiMjAzLjAuMTEzLjlcIixcclxuICB9KTtcclxuXHJcbiAgYXNzZXJ0RXF1YWxzKFxyXG4gICAgY2xpZW50SXBGcm9tUmVxdWVzdChmb3JnZWQpLFxyXG4gICAgY2xpZW50SXBGcm9tUmVxdWVzdCh0cnVzdGVkKSxcclxuICAgIFwiYSBmb3JnZWQgcHJlZml4IG11c3Qgbm90IGNoYW5nZSB0aGUgaWRlbnRpdHlcIixcclxuICApO1xyXG4gIGFzc2VydEVxdWFscyhjbGllbnRJcEZyb21SZXF1ZXN0KGZvcmdlZCksIFwiMjAzLjAuMTEzLjlcIik7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwicm90YXRpbmcgdGhlIGZvcmdlZCB2YWx1ZSBrZWVwcyBvbmUgaWRlbnRpdHlcIiwgYXN5bmMgKCkgPT4ge1xyXG4gIGNvbnN0IGtleXMgPSBuZXcgU2V0PHN0cmluZz4oKTtcclxuICBmb3IgKGNvbnN0IHNwb29mZWQgb2YgW1wiMTAuMC4wLjFcIiwgXCIxMC4wLjAuMlwiLCBcIjEwLjAuMC4zXCIsIFwiMTAuMC4wLjRcIl0pIHtcclxuICAgIGNvbnN0IGlkZW50aXR5ID0gYXdhaXQgYnVpbGRDYWxsZXJJZGVudGl0eShcclxuICAgICAgbnVsbCxcclxuICAgICAgcmVxdWVzdFdpdGgoeyBcIngtZm9yd2FyZGVkLWZvclwiOiBgJHtzcG9vZmVkfSwgMjAzLjAuMTEzLjlgIH0pLFxyXG4gICAgKTtcclxuICAgIGFzc2VydEVxdWFscyhpZGVudGl0eS5raW5kLCBcImd1ZXN0XCIpO1xyXG4gICAga2V5cy5hZGQoaWRlbnRpdHkua2V5IGFzIHN0cmluZyk7XHJcbiAgfVxyXG4gIGFzc2VydEVxdWFscyhrZXlzLnNpemUsIDEsIFwiZXZlcnkgcmVxdWVzdCBsYW5kZWQgaW4gdGhlIHNhbWUgYnVja2V0XCIpO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcImEgdmFsaWQgdHJ1c3RlZCBzb3VyY2UgaXMgdXNlZFwiLCBhc3luYyAoKSA9PiB7XHJcbiAgYXNzZXJ0RXF1YWxzKFxyXG4gICAgY2xpZW50SXBGcm9tUmVxdWVzdChyZXF1ZXN0V2l0aCh7IFwieC1mb3J3YXJkZWQtZm9yXCI6IFwiMTk4LjUxLjEwMC43XCIgfSkpLFxyXG4gICAgXCIxOTguNTEuMTAwLjdcIixcclxuICApO1xyXG4gIGFzc2VydEVxdWFscyhcclxuICAgIGNsaWVudElwRnJvbVJlcXVlc3QocmVxdWVzdFdpdGgoeyBcIngtZm9yd2FyZGVkLWZvclwiOiBcIjIwMDE6ZGI4OjoxXCIgfSkpLFxyXG4gICAgXCIyMDAxOmRiODo6MVwiLFxyXG4gICk7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwiYSBtaXNzaW5nIGhlYWRlciBsZWF2ZXMgdGhlIGNhbGxlciB1bmlkZW50aWZpZWRcIiwgYXN5bmMgKCkgPT4ge1xyXG4gIGFzc2VydEVxdWFscyhjbGllbnRJcEZyb21SZXF1ZXN0KHJlcXVlc3RXaXRoKHt9KSksIG51bGwpO1xyXG4gIGNvbnN0IGlkZW50aXR5ID0gYXdhaXQgYnVpbGRDYWxsZXJJZGVudGl0eShudWxsLCByZXF1ZXN0V2l0aCh7fSkpO1xyXG4gIGFzc2VydEVxdWFscyhpZGVudGl0eS5raW5kLCBcInVuaWRlbnRpZmllZFwiKTtcclxuICBhc3NlcnRFcXVhbHMoaWRlbnRpdHkua2V5LCBudWxsKTtcclxufSk7XHJcblxyXG5EZW5vLnRlc3QoXCJtYWxmb3JtZWQgbWV0YWRhdGEgaXMgcmVmdXNlZCByYXRoZXIgdGhhbiBndWVzc2VkXCIsIGFzeW5jICgpID0+IHtcclxuICBmb3IgKGNvbnN0IGJhZCBvZiBbXHJcbiAgICBcIm5vdC1hbi1pcFwiLFxyXG4gICAgXCI5OTkuOTk5Ljk5OS45OTlcIixcclxuICAgIFwiMjAzLjAuMTEzLjkuN1wiLFxyXG4gICAgXCIyMDMuMC4xMTMuOTo4MDo4MFwiLFxyXG4gICAgXCJcIixcclxuICAgIFwiICAgXCIsXHJcbiAgICBcImxvY2FsaG9zdFwiLFxyXG4gIF0pIHtcclxuICAgIGFzc2VydEVxdWFscyhcclxuICAgICAgY2xpZW50SXBGcm9tUmVxdWVzdChyZXF1ZXN0V2l0aCh7IFwieC1mb3J3YXJkZWQtZm9yXCI6IGJhZCB9KSksXHJcbiAgICAgIG51bGwsXHJcbiAgICAgIGBhY2NlcHRlZCBhIG1hbGZvcm1lZCBhZGRyZXNzOiAke2JhZH1gLFxyXG4gICAgKTtcclxuICB9XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwidGhlIGxhc3QgZW50cnkgaXMgdGhlIG9ubHkgb25lIHRoYXQgY291bnRzXCIsIGFzeW5jICgpID0+IHtcclxuICAvLyBBIGZvcmdlZCBjaGFpbiB3aG9zZSBsYXN0IGVudHJ5IGlzIG1hbGZvcm1lZCBtdXN0IG5vdCBmYWxsIGJhY2sgdG8gdGhlXHJcbiAgLy8gZm9yZ2VkIGVudHJpZXMgdG8gdGhlIGxlZnQgb2YgaXQuXHJcbiAgY29uc3QgcmVxID0gcmVxdWVzdFdpdGgoeyBcIngtZm9yd2FyZGVkLWZvclwiOiBcIjEwLjAuMC43LCBnYXJiYWdlXCIgfSk7XHJcbiAgYXNzZXJ0RXF1YWxzKGNsaWVudElwRnJvbVJlcXVlc3QocmVxKSwgbnVsbCk7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwicHJpdmF0ZSBhbmQgcmVzZXJ2ZWQgYWRkcmVzc2VzIGFyZSBub3QgY2xpZW50IGlkZW50aXRpZXNcIiwgYXN5bmMgKCkgPT4ge1xyXG4gIGZvciAoY29uc3QgcHJpdmF0ZUlwIG9mIFtcclxuICAgIFwiMTI3LjAuMC4xXCIsXHJcbiAgICBcIjEwLjEuMi4zXCIsXHJcbiAgICBcIjE3Mi4xNi41LjRcIixcclxuICAgIFwiMTkyLjE2OC4xLjFcIixcclxuICAgIFwiMTY5LjI1NC4xLjFcIixcclxuICAgIFwiMTAwLjY0LjAuMVwiLFxyXG4gICAgXCIwLjAuMC4wXCIsXHJcbiAgICBcIjIyNC4wLjAuMVwiLFxyXG4gICAgXCI6OjFcIixcclxuICAgIFwiZmMwMDo6MVwiLFxyXG4gICAgXCJmZTgwOjoxXCIsXHJcbiAgICBcIjo6XCIsXHJcbiAgXSkge1xyXG4gICAgYXNzZXJ0RXF1YWxzKFxyXG4gICAgICBub3JtYWxpemVJcChwcml2YXRlSXApLFxyXG4gICAgICBudWxsLFxyXG4gICAgICBgYWNjZXB0ZWQgYSBub24tcHVibGljIGFkZHJlc3M6ICR7cHJpdmF0ZUlwfWAsXHJcbiAgICApO1xyXG4gIH1cclxufSk7XHJcblxyXG5EZW5vLnRlc3QoXCJhbiBhZGRyZXNzIHdpdGggYSBwb3J0IG9yIGJyYWNrZXRzIGlzIG5vcm1hbGl6ZWRcIiwgKCkgPT4ge1xyXG4gIGFzc2VydEVxdWFscyhub3JtYWxpemVJcChcIjIwMy4wLjExMy45OjQ0MzIxXCIpLCBcIjIwMy4wLjExMy45XCIpO1xyXG4gIGFzc2VydEVxdWFscyhub3JtYWxpemVJcChcIlsyMDAxOmRiODo6MV06ODA4MFwiKSwgXCIyMDAxOmRiODo6MVwiKTtcclxuICBhc3NlcnRFcXVhbHMobm9ybWFsaXplSXAoXCIgIDIwMy4wLjExMy45ICBcIiksIFwiMjAzLjAuMTEzLjlcIik7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwiYSBmb3JnZWQgaGVhZGVyIGNhbm5vdCB0YWtlIGEgc2lnbmVkLWluIGN1c3RvbWVyIG91dCBvZiB0aGVpciBidWNrZXRcIiwgYXN5bmMgKCkgPT4ge1xyXG4gIGNvbnN0IHVzZXJJZCA9IFwiMTExMTExMTEtMjIyMi0zMzMzLTQ0NDQtNTU1NTU1NTU1NTU1XCI7XHJcbiAgY29uc3Qgd2l0aEZvcmdlZCA9IGF3YWl0IGJ1aWxkQ2FsbGVySWRlbnRpdHkoXHJcbiAgICB1c2VySWQsXHJcbiAgICByZXF1ZXN0V2l0aCh7IFwieC1mb3J3YXJkZWQtZm9yXCI6IFwiMTAuMC4wLjcsIDIwMy4wLjExMy45XCIgfSksXHJcbiAgKTtcclxuICBhc3NlcnRFcXVhbHMod2l0aEZvcmdlZC5raW5kLCBcInVzZXJcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKHdpdGhGb3JnZWQua2V5LCBgdXNlcjoke3VzZXJJZH1gKTtcclxufSk7XHJcblxyXG5EZW5vLnRlc3QoXCJhIGd1ZXN0IGlkZW50aXR5IG5ldmVyIGNvbnRhaW5zIHRoZSByYXcgYWRkcmVzc1wiLCBhc3luYyAoKSA9PiB7XHJcbiAgY29uc3QgaWRlbnRpdHkgPSBhd2FpdCBidWlsZENhbGxlcklkZW50aXR5KFxyXG4gICAgbnVsbCxcclxuICAgIHJlcXVlc3RXaXRoKHsgXCJ4LWZvcndhcmRlZC1mb3JcIjogXCIyMDMuMC4xMTMuOVwiIH0pLFxyXG4gICk7XHJcbiAgYXNzZXJ0RXF1YWxzKGlkZW50aXR5LmtpbmQsIFwiZ3Vlc3RcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKFN0cmluZyhpZGVudGl0eS5rZXkpLmluY2x1ZGVzKFwiMjAzLjAuMTEzLjlcIiksIGZhbHNlKTtcclxuICBhc3NlcnRFcXVhbHMoU3RyaW5nKGlkZW50aXR5LmtleSkuc3RhcnRzV2l0aChcImd1ZXN0OlwiKSwgdHJ1ZSk7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwiYSBndWVzdCBhbmQgYSBzaWduZWQtaW4gY3VzdG9tZXIgZ2V0IGRpZmZlcmVudCBsaW1pdHNcIiwgYXN5bmMgKCkgPT4ge1xyXG4gIGNvbnN0IGd1ZXN0ID0gYXdhaXQgYnVpbGRDYWxsZXJJZGVudGl0eShcclxuICAgIG51bGwsXHJcbiAgICByZXF1ZXN0V2l0aCh7IFwieC1mb3J3YXJkZWQtZm9yXCI6IFwiMjAzLjAuMTEzLjlcIiB9KSxcclxuICApO1xyXG4gIGNvbnN0IHVzZXIgPSBhd2FpdCBidWlsZENhbGxlcklkZW50aXR5KFxyXG4gICAgXCIxMTExMTExMS0yMjIyLTMzMzMtNDQ0NC01NTU1NTU1NTU1NTVcIixcclxuICAgIHJlcXVlc3RXaXRoKHsgXCJ4LWZvcndhcmRlZC1mb3JcIjogXCIyMDMuMC4xMTMuOVwiIH0pLFxyXG4gICk7XHJcbiAgYXNzZXJ0RXF1YWxzKGd1ZXN0LmtpbmQsIFwiZ3Vlc3RcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKHVzZXIua2luZCwgXCJ1c2VyXCIpO1xyXG4gIGFzc2VydEVxdWFscyhndWVzdC5rZXkgPT09IHVzZXIua2V5LCBmYWxzZSk7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwiYSBtYWxmb3JtZWQgY291bnRlciBhbnN3ZXIgaXMgYSBmYWlsdXJlLCBub3QgYW4gYWxsb3dhbmNlXCIsICgpID0+IHtcclxuICBhc3NlcnRFcXVhbHMoaW50ZXJwcmV0UXVvdGFSb3cobnVsbCwgMTUpLmtpbmQsIFwidW5hdmFpbGFibGVcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKGludGVycHJldFF1b3RhUm93KHt9LCAxNSkua2luZCwgXCJ1bmF2YWlsYWJsZVwiKTtcclxuICBhc3NlcnRFcXVhbHMoaW50ZXJwcmV0UXVvdGFSb3coeyBhbGxvd2VkOiBcInllc1wiIH0sIDE1KS5raW5kLCBcInVuYXZhaWxhYmxlXCIpO1xyXG4gIGFzc2VydEVxdWFscyhcclxuICAgIGludGVycHJldFF1b3RhUm93KHsgYWxsb3dlZDogdHJ1ZSwgcmVtYWluaW5nOiBcIm1hbnlcIiB9LCAxNSkua2luZCxcclxuICAgIFwidW5hdmFpbGFibGVcIixcclxuICApO1xyXG4gIGFzc2VydEVxdWFscyhpbnRlcnByZXRRdW90YVJvdyh7IGFsbG93ZWQ6IHRydWUsIHJlbWFpbmluZzogMyB9LCAxNSkua2luZCwgXCJhbGxvd1wiKTtcclxuICBhc3NlcnRFcXVhbHMoXHJcbiAgICBpbnRlcnByZXRRdW90YVJvdyh7IGFsbG93ZWQ6IGZhbHNlLCByZW1haW5pbmc6IDAgfSwgMTUpLmtpbmQsXHJcbiAgICBcImRlbnlcIixcclxuICApO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcInRoZSByZXRyeSBoaW50IGNvbWVzIGZyb20gdGhlIHdpbmRvdyB0aGUgY291bnRlciByZXBvcnRlZFwiLCAoKSA9PiB7XHJcbiAgY29uc3Qgbm93ID0gbmV3IERhdGUoXCIyMDI2LTEwLTIwVDEyOjAwOjAwLjAwMFpcIik7XHJcbiAgYXNzZXJ0RXF1YWxzKFxyXG4gICAgcmV0cnlBZnRlclNlY29uZHMoXCIyMDI2LTEwLTIwVDEyOjMwOjAwLjAwMFpcIiwgbm93KSxcclxuICAgIDE4MDAsXHJcbiAgKTtcclxuICBhc3NlcnRFcXVhbHMocmV0cnlBZnRlclNlY29uZHMoXCIyMDI2LTEwLTIwVDExOjAwOjAwLjAwMFpcIiwgbm93KSwgMCk7XHJcbiAgYXNzZXJ0RXF1YWxzKHJldHJ5QWZ0ZXJTZWNvbmRzKG51bGwsIG5vdyksIG51bGwpO1xyXG4gIGFzc2VydEVxdWFscyhyZXRyeUFmdGVyU2Vjb25kcyhcIm5vdC1hLWRhdGVcIiwgbm93KSwgbnVsbCk7XHJcbn0pO1xyXG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEscURBQXFEO0FBQ3JELEVBQUU7QUFDRiw0RUFBNEU7QUFDNUUsRUFBRTtBQUNGLHdFQUF3RTtBQUN4RSwyREFBMkQ7QUFDM0QsU0FFRSxZQUFZLFFBQ1AsOENBQThDO0FBQ3JELFNBQ0UsbUJBQW1CLEVBQ25CLG1CQUFtQixFQUNuQixpQkFBaUIsRUFDakIsV0FBVyxFQUNYLGlCQUFpQixRQUNaLHVCQUF1QjtBQUU5QixTQUFTLFlBQVksT0FBK0I7RUFDbEQsT0FBTyxJQUFJLFFBQVEsa0RBQWtEO0lBQ25FLFFBQVE7SUFDUjtFQUNGO0FBQ0Y7QUFFQSxLQUFLLElBQUksQ0FBQyxxREFBcUQ7RUFDN0Qsc0VBQXNFO0VBQ3RFLDBEQUEwRDtFQUMxRCxNQUFNLFNBQVMsWUFBWTtJQUN6QixtQkFBbUI7RUFDckI7RUFDQSxNQUFNLFVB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
// denoCacheMetadata=11491569809415572644,13310770856938253044