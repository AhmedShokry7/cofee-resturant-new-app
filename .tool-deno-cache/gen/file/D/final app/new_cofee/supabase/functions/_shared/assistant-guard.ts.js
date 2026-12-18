// supabase/functions/_shared/assistant-guard.ts
//
// Guard helpers for the `ai-assistant` Edge Function.
//
// Everything here is pure: no Deno globals, no network, no database. The
// decisions that decide *who* a request is and *whether* a request may reach
// a paid provider therefore can be tested without touching anything.
//
// ---------------------------------------------------------------------------
// On the client IP (F1)
// ---------------------------------------------------------------------------
//
// The address of a caller is read from `X-Forwarded-For`, and only from the
// **rightmost** entry of the chain.
//
// Why the rightmost one:
//   * `X-Forwarded-For` is a chain. Every proxy appends the address it
//     received the request from, so the entries to the LEFT are whatever the
//     caller sent, and the entry to the RIGHT is the one the proxy nearest
//     the function added. MDN, http.dev and adam-p.ca all say the same: the
//     leftmost value is attacker controlled and must never be used for
//     rate limiting; only the value added by a trusted proxy is usable.
//   * The rightmost entry is safe under either platform behaviour: when the
//     gateway OVERWRITES the header (as the Supabase nginx template does
//     with `proxy_set_header X-Forwarded-For $remote_addr`) the chain holds
//     one entry and it is the caller's address; when the gateway APPENDS, the
//     rightmost entry is still the one it added.
//   * A forged prefix cannot reach the rightmost position, so a caller
//     cannot choose the bucket it is counted in by sending a header.
//
// Assumptions that are NOT verified by this project, and that the code
// therefore refuses to lean on:
//   * that the platform overwrites or appends to `X-Forwarded-For` at all.
//     If a deployment passed the header through untouched, the rightmost
//     entry would be the caller's. Supabase does not document the behaviour
//     for Edge Functions, so the risk is reported rather than hidden.
//   * that no proxy sits between the platform and the function and appends
//     its own entry. Such an entry is still not caller controlled, it only
//     makes the bucket coarser.
//
// What is deliberately NOT used:
//   * the leftmost entry (caller controlled),
//   * `cf-connecting-ip` and `x-real-ip` (caller controlled unless the
//     platform overwrites them, which is not documented for this platform),
//   * any "unknown" placeholder as a bucket key: every unidentified caller
//     would collapse into one shared bucket.
//
// A caller whose address cannot be established is reported as
// `unidentified`, and the caller is refused rather than counted.
/** IPv4 dotted quad, 4 octets, each 0-255. */ const IPV4_PATTERN = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/;
/** Lowercase hex groups separated by colons, at least one group. */ const IPV6_PATTERN = /^[0-9a-f:]+$/;
function isIpv4(value) {
  const match = IPV4_PATTERN.exec(value);
  if (!match) return false;
  for(let i = 1; i <= 4; i++){
    const octet = Number(match[i]);
    if (!Number.isInteger(octet) || octet < 0 || octet > 255) return false;
    // A leading zero is ambiguous (octal in some parsers).
    if (match[i].length > 1 && match[i].startsWith("0")) return false;
  }
  return true;
}
function isIpv6(value) {
  if (!value.includes(":")) return false;
  if (!IPV6_PATTERN.test(value)) return false;
  if ((value.match(/::/g) ?? []).length > 1) return false;
  // At most one "::" and at least one group.
  const groups = value.split(":").filter((part)=>part.length > 0);
  if (groups.length === 0) return false;
  for (const group of groups){
    if (!/^[0-9a-f]{1,4}$/.test(group)) {
      // The last group may be an embedded IPv4 address.
      if (group.includes(".") && isIpv4(group)) continue;
      return false;
    }
  }
  return true;
}
function isPrivateIpv4(value) {
  const octets = value.split(".").map(Number);
  const [a, b] = octets;
  if (a === 0) return true; // 0.0.0.0/8 "this network"
  if (a === 10) return true; // 10/8 private
  if (a === 127) return true; // 127/8 loopback
  if (a === 100 && b >= 64 && b <= 127) return true; // 100.64/10 carrier NAT
  if (a === 169 && b === 254) return true; // 169.254/16 link local
  if (a === 172 && b >= 16 && b <= 31) return true; // 172.16/12 private
  if (a === 192 && b === 168) return true; // 192.168/16 private
  if (a >= 224) return true; // multicast and reserved
  return false;
}
function isPrivateIpv6(value) {
  if (value === "::" || value === "::1") return true; // unspecified, loopback
  if (value.startsWith("fc") || value.startsWith("fd")) return true; // fc00::/7 unique local
  if (value.startsWith("fe8") || value.startsWith("fe9") || value.startsWith("fea") || value.startsWith("feb")) return true; // fe80::/10 link local
  if (value.startsWith("ff")) return true; // ff00::/8 multicast
  // IPv4 mapped (::ffff:a.b.c.d) inherits the IPv4 rules.
  const mapped = /^::ffff:(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})$/.exec(value);
  if (mapped && isIpv4(mapped[1])) return isPrivateIpv4(mapped[1]);
  return false;
}
/**
 * Normalizes an address to its canonical text form, or returns null when the
 * value is not an address this function is willing to use.
 *
 * Rejected: anything that is not an address, and every address in a range
 * that cannot belong to a public caller (loopback, private, link local,
 * carrier NAT, multicast, unspecified).
 */ export function normalizeIp(raw) {
  if (typeof raw !== "string") return null;
  let candidate = raw.trim().toLowerCase();
  if (!candidate) return null;
  // "[2001:db8::1]:8080" -> "2001:db8::1"
  if (candidate.startsWith("[")) {
    const end = candidate.indexOf("]");
    if (end < 0) return null;
    candidate = candidate.slice(1, end);
  } else if (candidate.includes(".") && candidate.split(":").length === 2) {
    // "1.2.3.4:5678" -> "1.2.3.4"
    candidate = candidate.slice(0, candidate.lastIndexOf(":"));
  }
  if (isIpv4(candidate)) {
    return isPrivateIpv4(candidate) ? null : candidate;
  }
  if (isIpv6(candidate)) {
    return isPrivateIpv6(candidate) ? null : candidate;
  }
  return null;
}
/**
 * The caller's address, taken from the rightmost `X-Forwarded-For` entry.
 *
 * Only the last entry is considered. If it is not a usable address the
 * caller is reported as unidentified rather than falling back to an entry
 * further left, because those entries are the ones the caller sent.
 */ export function clientIpFromRequest(req) {
  const header = req.headers.get("x-forwarded-for");
  if (!header) return null;
  // The Fetch specification joins repeated headers with ", ", so a forged
  // prefix and the platform entry arrive as one chain.
  const entries = header.split(",").map((entry)=>entry.trim()).filter(Boolean);
  if (entries.length === 0) return null;
  return normalizeIp(entries[entries.length - 1]);
}
export async function sha256Hex(value) {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest)).map((b)=>b.toString(16).padStart(2, "0")).join("");
}
/**
 * The bucket a request is counted in.
 *
 * A signed-in customer is counted under their verified user id, which needs
 * no address at all. A guest is counted under a hash of their address, so the
 * address itself is never stored or logged.
 */ export async function buildCallerIdentity(userId, req) {
  if (userId) return {
    kind: "user",
    key: `user:${userId}`
  };
  const ip = clientIpFromRequest(req);
  if (!ip) return {
    kind: "unidentified",
    key: null
  };
  return {
    kind: "guest",
    key: `guest:${await sha256Hex(ip)}`
  };
}
/** The limits the assistant enforces. */ export const RATE_LIMIT_USER = 60;
export const RATE_LIMIT_GUEST = 15;
export const RATE_LIMIT_WINDOW_SECONDS = 3600;
export function limitFor(identity) {
  return identity.kind === "user" ? RATE_LIMIT_USER : RATE_LIMIT_GUEST;
}
/**
 * Turns the answer of the counter RPC into a decision.
 *
 * Anything that is not an explicit "not allowed" is NOT treated as an
 * allowance: a malformed answer is a failure, not a permission.
 */ export function interpretQuotaRow(row, limit) {
  if (!row || typeof row !== "object") {
    return {
      kind: "unavailable",
      reason: "malformed_response"
    };
  }
  const record = row;
  if (typeof record.allowed !== "boolean") {
    return {
      kind: "unavailable",
      reason: "malformed_response"
    };
  }
  const remaining = Number(record.remaining);
  const resetAt = typeof record.reset_at === "string" ? record.reset_at : null;
  if (record.allowed === false) {
    return {
      kind: "deny",
      remaining: 0,
      resetAt
    };
  }
  if (!Number.isFinite(remaining) || remaining < 0) {
    return {
      kind: "unavailable",
      reason: "malformed_response"
    };
  }
  return {
    kind: "allow",
    remaining,
    resetAt
  };
}
/** Seconds the caller has to wait, when the counter says so. */ export function retryAfterSeconds(resetAt, now) {
  if (!resetAt) return null;
  const reset = Date.parse(resetAt);
  if (Number.isNaN(reset)) return null;
  const seconds = Math.ceil((reset - now.getTime()) / 1000);
  return seconds > 0 ? seconds : 0;
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9fc2hhcmVkL2Fzc2lzdGFudC1ndWFyZC50cyJdLCJzb3VyY2VzQ29udGVudCI6WyIvLyBzdXBhYmFzZS9mdW5jdGlvbnMvX3NoYXJlZC9hc3Npc3RhbnQtZ3VhcmQudHNcclxuLy9cclxuLy8gR3VhcmQgaGVscGVycyBmb3IgdGhlIGBhaS1hc3Npc3RhbnRgIEVkZ2UgRnVuY3Rpb24uXHJcbi8vXHJcbi8vIEV2ZXJ5dGhpbmcgaGVyZSBpcyBwdXJlOiBubyBEZW5vIGdsb2JhbHMsIG5vIG5ldHdvcmssIG5vIGRhdGFiYXNlLiBUaGVcclxuLy8gZGVjaXNpb25zIHRoYXQgZGVjaWRlICp3aG8qIGEgcmVxdWVzdCBpcyBhbmQgKndoZXRoZXIqIGEgcmVxdWVzdCBtYXkgcmVhY2hcclxuLy8gYSBwYWlkIHByb3ZpZGVyIHRoZXJlZm9yZSBjYW4gYmUgdGVzdGVkIHdpdGhvdXQgdG91Y2hpbmcgYW55dGhpbmcuXHJcbi8vXHJcbi8vIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLVxyXG4vLyBPbiB0aGUgY2xpZW50IElQIChGMSlcclxuLy8gLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tXHJcbi8vXHJcbi8vIFRoZSBhZGRyZXNzIG9mIGEgY2FsbGVyIGlzIHJlYWQgZnJvbSBgWC1Gb3J3YXJkZWQtRm9yYCwgYW5kIG9ubHkgZnJvbSB0aGVcclxuLy8gKipyaWdodG1vc3QqKiBlbnRyeSBvZiB0aGUgY2hhaW4uXHJcbi8vXHJcbi8vIFdoeSB0aGUgcmlnaHRtb3N0IG9uZTpcclxuLy8gICAqIGBYLUZvcndhcmRlZC1Gb3JgIGlzIGEgY2hhaW4uIEV2ZXJ5IHByb3h5IGFwcGVuZHMgdGhlIGFkZHJlc3MgaXRcclxuLy8gICAgIHJlY2VpdmVkIHRoZSByZXF1ZXN0IGZyb20sIHNvIHRoZSBlbnRyaWVzIHRvIHRoZSBMRUZUIGFyZSB3aGF0ZXZlciB0aGVcclxuLy8gICAgIGNhbGxlciBzZW50LCBhbmQgdGhlIGVudHJ5IHRvIHRoZSBSSUdIVCBpcyB0aGUgb25lIHRoZSBwcm94eSBuZWFyZXN0XHJcbi8vICAgICB0aGUgZnVuY3Rpb24gYWRkZWQuIE1ETiwgaHR0cC5kZXYgYW5kIGFkYW0tcC5jYSBhbGwgc2F5IHRoZSBzYW1lOiB0aGVcclxuLy8gICAgIGxlZnRtb3N0IHZhbHVlIGlzIGF0dGFja2VyIGNvbnRyb2xsZWQgYW5kIG11c3QgbmV2ZXIgYmUgdXNlZCBmb3JcclxuLy8gICAgIHJhdGUgbGltaXRpbmc7IG9ubHkgdGhlIHZhbHVlIGFkZGVkIGJ5IGEgdHJ1c3RlZCBwcm94eSBpcyB1c2FibGUuXHJcbi8vICAgKiBUaGUgcmlnaHRtb3N0IGVudHJ5IGlzIHNhZmUgdW5kZXIgZWl0aGVyIHBsYXRmb3JtIGJlaGF2aW91cjogd2hlbiB0aGVcclxuLy8gICAgIGdhdGV3YXkgT1ZFUldSSVRFUyB0aGUgaGVhZGVyIChhcyB0aGUgU3VwYWJhc2UgbmdpbnggdGVtcGxhdGUgZG9lc1xyXG4vLyAgICAgd2l0aCBgcHJveHlfc2V0X2hlYWRlciBYLUZvcndhcmRlZC1Gb3IgJHJlbW90ZV9hZGRyYCkgdGhlIGNoYWluIGhvbGRzXHJcbi8vICAgICBvbmUgZW50cnkgYW5kIGl0IGlzIHRoZSBjYWxsZXIncyBhZGRyZXNzOyB3aGVuIHRoZSBnYXRld2F5IEFQUEVORFMsIHRoZVxyXG4vLyAgICAgcmlnaHRtb3N0IGVudHJ5IGlzIHN0aWxsIHRoZSBvbmUgaXQgYWRkZWQuXHJcbi8vICAgKiBBIGZvcmdlZCBwcmVmaXggY2Fubm90IHJlYWNoIHRoZSByaWdodG1vc3QgcG9zaXRpb24sIHNvIGEgY2FsbGVyXHJcbi8vICAgICBjYW5ub3QgY2hvb3NlIHRoZSBidWNrZXQgaXQgaXMgY291bnRlZCBpbiBieSBzZW5kaW5nIGEgaGVhZGVyLlxyXG4vL1xyXG4vLyBBc3N1bXB0aW9ucyB0aGF0IGFyZSBOT1QgdmVyaWZpZWQgYnkgdGhpcyBwcm9qZWN0LCBhbmQgdGhhdCB0aGUgY29kZVxyXG4vLyB0aGVyZWZvcmUgcmVmdXNlcyB0byBsZWFuIG9uOlxyXG4vLyAgICogdGhhdCB0aGUgcGxhdGZvcm0gb3ZlcndyaXRlcyBvciBhcHBlbmRzIHRvIGBYLUZvcndhcmRlZC1Gb3JgIGF0IGFsbC5cclxuLy8gICAgIElmIGEgZGVwbG95bWVudCBwYXNzZWQgdGhlIGhlYWRlciB0aHJvdWdoIHVudG91Y2hlZCwgdGhlIHJpZ2h0bW9zdFxyXG4vLyAgICAgZW50cnkgd291bGQgYmUgdGhlIGNhbGxlcidzLiBTdXBhYmFzZSBkb2VzIG5vdCBkb2N1bWVudCB0aGUgYmVoYXZpb3VyXHJcbi8vICAgICBmb3IgRWRnZSBGdW5jdGlvbnMsIHNvIHRoZSByaXNrIGlzIHJlcG9ydGVkIHJhdGhlciB0aGFuIGhpZGRlbi5cclxuLy8gICAqIHRoYXQgbm8gcHJveHkgc2l0cyBiZXR3ZWVuIHRoZSBwbGF0Zm9ybSBhbmQgdGhlIGZ1bmN0aW9uIGFuZCBhcHBlbmRzXHJcbi8vICAgICBpdHMgb3duIGVudHJ5LiBTdWNoIGFuIGVudHJ5IGlzIHN0aWxsIG5vdCBjYWxsZXIgY29udHJvbGxlZCwgaXQgb25seVxyXG4vLyAgICAgbWFrZXMgdGhlIGJ1Y2tldCBjb2Fyc2VyLlxyXG4vL1xyXG4vLyBXaGF0IGlzIGRlbGliZXJhdGVseSBOT1QgdXNlZDpcclxuLy8gICAqIHRoZSBsZWZ0bW9zdCBlbnRyeSAoY2FsbGVyIGNvbnRyb2xsZWQpLFxyXG4vLyAgICogYGNmLWNvbm5lY3RpbmctaXBgIGFuZCBgeC1yZWFsLWlwYCAoY2FsbGVyIGNvbnRyb2xsZWQgdW5sZXNzIHRoZVxyXG4vLyAgICAgcGxhdGZvcm0gb3ZlcndyaXRlcyB0aGVtLCB3aGljaCBpcyBub3QgZG9jdW1lbnRlZCBmb3IgdGhpcyBwbGF0Zm9ybSksXHJcbi8vICAgKiBhbnkgXCJ1bmtub3duXCIgcGxhY2Vob2xkZXIgYXMgYSBidWNrZXQga2V5OiBldmVyeSB1bmlkZW50aWZpZWQgY2FsbGVyXHJcbi8vICAgICB3b3VsZCBjb2xsYXBzZSBpbnRvIG9uZSBzaGFyZWQgYnVja2V0LlxyXG4vL1xyXG4vLyBBIGNhbGxlciB3aG9zZSBhZGRyZXNzIGNhbm5vdCBiZSBlc3RhYmxpc2hlZCBpcyByZXBvcnRlZCBhc1xyXG4vLyBgdW5pZGVudGlmaWVkYCwgYW5kIHRoZSBjYWxsZXIgaXMgcmVmdXNlZCByYXRoZXIgdGhhbiBjb3VudGVkLlxyXG5cclxuZXhwb3J0IHR5cGUgQ2FsbGVySWRlbnRpdHkgPVxyXG4gIHwgeyBraW5kOiBcInVzZXJcIjsga2V5OiBzdHJpbmcgfVxyXG4gIHwgeyBraW5kOiBcImd1ZXN0XCI7IGtleTogc3RyaW5nIH1cclxuICB8IHsga2luZDogXCJ1bmlkZW50aWZpZWRcIjsga2V5OiBudWxsIH07XHJcblxyXG4vKiogSVB2NCBkb3R0ZWQgcXVhZCwgNCBvY3RldHMsIGVhY2ggMC0yNTUuICovXHJcbmNvbnN0IElQVjRfUEFUVEVSTiA9IC9eKFxcZHsxLDN9KVxcLihcXGR7MSwzfSlcXC4oXFxkezEsM30pXFwuKFxcZHsxLDN9KSQvO1xyXG5cclxuLyoqIExvd2VyY2FzZSBoZXggZ3JvdXBzIHNlcGFyYXRlZCBieSBjb2xvbnMsIGF0IGxlYXN0IG9uZSBncm91cC4gKi9cclxuY29uc3QgSVBWNl9QQVRURVJOID0gL15bMC05YS1mOl0rJC87XHJcblxyXG5mdW5jdGlvbiBpc0lwdjQodmFsdWU6IHN0cmluZyk6IGJvb2xlYW4ge1xyXG4gIGNvbnN0IG1hdGNoID0gSVBWNF9QQVRURVJOLmV4ZWModmFsdWUpO1xyXG4gIGlmICghbWF0Y2gpIHJldHVybiBmYWxzZTtcclxuICBmb3IgKGxldCBpID0gMTsgaSA8PSA0OyBpKyspIHtcclxuICAgIGNvbnN0IG9jdGV0ID0gTnVtYmVyKG1hdGNoW2ldKTtcclxuICAgIGlmICghTnVtYmVyLmlzSW50ZWdlcihvY3RldCkgfHwgb2N0ZXQgPCAwIHx8IG9jdGV0ID4gMjU1KSByZXR1cm4gZmFsc2U7XHJcbiAgICAvLyBBIGxlYWRpbmcgemVybyBpcyBhbWJpZ3VvdXMgKG9jdGFsIGluIHNvbWUgcGFyc2VycykuXHJcbiAgICBpZiAobWF0Y2hbaV0ubGVuZ3RoID4gMSAmJiBtYXRjaFtpXS5zdGFydHNXaXRoKFwiMFwiKSkgcmV0dXJuIGZhbHNlO1xyXG4gIH1cclxuICByZXR1cm4gdHJ1ZTtcclxufVxyXG5cclxuZnVuY3Rpb24gaXNJcHY2KHZhbHVlOiBzdHJpbmcpOiBib29sZWFuIHtcclxuICBpZiAoIXZhbHVlLmluY2x1ZGVzKFwiOlwiKSkgcmV0dXJuIGZhbHNlO1xyXG4gIGlmICghSVBWNl9QQVRURVJOLnRlc3QodmFsdWUpKSByZXR1cm4gZmFsc2U7XHJcbiAgaWYgKCh2YWx1ZS5tYXRjaCgvOjovZykgPz8gW10pLmxlbmd0aCA+IDEpIHJldHVybiBmYWxzZTtcclxuICAvLyBBdCBtb3N0IG9uZSBcIjo6XCIgYW5kIGF0IGxlYXN0IG9uZSBncm91cC5cclxuICBjb25zdCBncm91cHMgPSB2YWx1ZS5zcGxpdChcIjpcIikuZmlsdGVyKChwYXJ0KSA9PiBwYXJ0Lmxlbmd0aCA+IDApO1xyXG4gIGlmIChncm91cHMubGVuZ3RoID09PSAwKSByZXR1cm4gZmFsc2U7XHJcbiAgZm9yIChjb25zdCBncm91cCBvZiBncm91cHMpIHtcclxuICAgIGlmICghL15bMC05YS1mXXsxLDR9JC8udGVzdChncm91cCkpIHtcclxuICAgICAgLy8gVGhlIGxhc3QgZ3JvdXAgbWF5IGJlIGFuIGVtYmVkZGVkIElQdjQgYWRkcmVzcy5cclxuICAgICAgaWYgKGdyb3VwLmluY2x1ZGVzKFwiLlwiKSAmJiBpc0lwdjQoZ3JvdXApKSBjb250aW51ZTtcclxuICAgICAgcmV0dXJuIGZhbHNlO1xyXG4gICAgfVxyXG4gIH1cclxuICByZXR1cm4gdHJ1ZTtcclxufVxyXG5cclxuZnVuY3Rpb24gaXNQcml2YXRlSXB2NCh2YWx1ZTogc3RyaW5nKTogYm9vbGVhbiB7XHJcbiAgY29uc3Qgb2N0ZXRzID0gdmFsdWUuc3BsaXQoXCIuXCIpLm1hcChOdW1iZXIpO1xyXG4gIGNvbnN0IFthLCBiXSA9IG9jdGV0cztcclxuICBpZiAoYSA9PT0gMCkgcmV0dXJuIHRydWU7IC8vIDAuMC4wLjAvOCBcInRoaXMgbmV0d29ya1wiXHJcbiAgaWYgKGEgPT09IDEwKSByZXR1cm4gdHJ1ZTsgLy8gMTAvOCBwcml2YXRlXHJcbiAgaWYgKGEgPT09IDEyNykgcmV0dXJuIHRydWU7IC8vIDEyNy84IGxvb3BiYWNrXHJcbiAgaWYgKGEgPT09IDEwMCAmJiBiID49IDY0ICYmIGIgPD0gMTI3KSByZXR1cm4gdHJ1ZTsgLy8gMTAwLjY0LzEwIGNhcnJpZXIgTkFUXHJcbiAgaWYgKGEgPT09IDE2OSAmJiBiID09PSAyNTQpIHJldHVybiB0cnVlOyAvLyAxNjkuMjU0LzE2IGxpbmsgbG9jYWxcclxuICBpZiAoYSA9PT0gMTcyICYmIGIgPj0gMTYgJiYgYiA8PSAzMSkgcmV0dXJuIHRydWU7IC8vIDE3Mi4xNi8xMiBwcml2YXRlXHJcbiAgaWYgKGEgPT09IDE5MiAmJiBiID09PSAxNjgpIHJldHVybiB0cnVlOyAvLyAxOTIuMTY4LzE2IHByaXZhdGVcclxuICBpZiAoYSA+PSAyMjQpIHJldHVybiB0cnVlOyAvLyBtdWx0aWNhc3QgYW5kIHJlc2VydmVkXHJcbiAgcmV0dXJuIGZhbHNlO1xyXG59XHJcblxyXG5mdW5jdGlvbiBpc1ByaXZhdGVJcHY2KHZhbHVlOiBzdHJpbmcpOiBib29sZWFuIHtcclxuICBpZiAodmFsdWUgPT09IFwiOjpcIiB8fCB2YWx1ZSA9PT0gXCI6OjFcIikgcmV0dXJuIHRydWU7IC8vIHVuc3BlY2lmaWVkLCBsb29wYmFja1xyXG4gIGlmICh2YWx1ZS5zdGFydHNXaXRoKFwiZmNcIikgfHwgdmFsdWUuc3RhcnRzV2l0aChcImZkXCIpKSByZXR1cm4gdHJ1ZTsgLy8gZmMwMDo6LzcgdW5pcXVlIGxvY2FsXHJcbiAgaWYgKHZhbHVlLnN0YXJ0c1dpdGgoXCJmZThcIikgfHwgdmFsdWUuc3RhcnRzV2l0aChcImZlOVwiKSB8fFxyXG4gICAgICB2YWx1ZS5zdGFydHNXaXRoKFwiZmVhXCIpIHx8IHZhbHVlLnN0YXJ0c1dpdGgoXCJmZWJcIikpIHJldHVybiB0cnVlOyAvLyBmZTgwOjovMTAgbGluayBsb2NhbFxyXG4gIGlmICh2YWx1ZS5zdGFydHNXaXRoKFwiZmZcIikpIHJldHVybiB0cnVlOyAvLyBmZjAwOjovOCBtdWx0aWNhc3RcclxuICAvLyBJUHY0IG1hcHBlZCAoOjpmZmZmOmEuYi5jLmQpIGluaGVyaXRzIHRoZSBJUHY0IHJ1bGVzLlxyXG4gIGNvbnN0IG1hcHBlZCA9IC9eOjpmZmZmOihcXGR7MSwzfVxcLlxcZHsxLDN9XFwuXFxkezEsM31cXC5cXGR7MSwzfSkkLy5leGVjKHZhbHVlKTtcclxuICBpZiAobWFwcGVkICYmIGlzSXB2NChtYXBwZWRbMV0pKSByZXR1cm4gaXNQcml2YXRlSXB2NChtYXBwZWRbMV0pO1xyXG4gIHJldHVybiBmYWxzZTtcclxufVxyXG5cclxuLyoqXHJcbiAqIE5vcm1hbGl6ZXMgYW4gYWRkcmVzcyB0byBpdHMgY2Fub25pY2FsIHRleHQgZm9ybSwgb3IgcmV0dXJucyBudWxsIHdoZW4gdGhlXHJcbiAqIHZhbHVlIGlzIG5vdCBhbiBhZGRyZXNzIHRoaXMgZnVuY3Rpb24gaXMgd2lsbGluZyB0byB1c2UuXHJcbiAqXHJcbiAqIFJlamVjdGVkOiBhbnl0aGluZyB0aGF0IGlzIG5vdCBhbiBhZGRyZXNzLCBhbmQgZXZlcnkgYWRkcmVzcyBpbiBhIHJhbmdlXHJcbiAqIHRoYXQgY2Fubm90IGJlbG9uZyB0byBhIHB1YmxpYyBjYWxsZXIgKGxvb3BiYWNrLCBwcml2YXRlLCBsaW5rIGxvY2FsLFxyXG4gKiBjYXJyaWVyIE5BVCwgbXVsdGljYXN0LCB1bnNwZWNpZmllZCkuXHJcbiAqL1xyXG5leHBvcnQgZnVuY3Rpb24gbm9ybWFsaXplSXAocmF3OiBzdHJpbmcgfCBudWxsIHwgdW5kZWZpbmVkKTogc3RyaW5nIHwgbnVsbCB7XHJcbiAgaWYgKHR5cGVvZiByYXcgIT09IFwic3RyaW5nXCIpIHJldHVybiBudWxsO1xyXG4gIGxldCBjYW5kaWRhdGUgPSByYXcudHJpbSgpLnRvTG93ZXJDYXNlKCk7XHJcbiAgaWYgKCFjYW5kaWRhdGUpIHJldHVybiBudWxsO1xyXG5cclxuICAvLyBcIlsyMDAxOmRiODo6MV06ODA4MFwiIC0+IFwiMjAwMTpkYjg6OjFcIlxyXG4gIGlmIChjYW5kaWRhdGUuc3RhcnRzV2l0aChcIltcIikpIHtcclxuICAgIGNvbnN0IGVuZCA9IGNhbmRpZGF0ZS5pbmRleE9mKFwiXVwiKTtcclxuICAgIGlmIChlbmQgPCAwKSByZXR1cm4gbnVsbDtcclxuICAgIGNhbmRpZGF0ZSA9IGNhbmRpZGF0ZS5zbGljZSgxLCBlbmQpO1xyXG4gIH0gZWxzZSBpZiAoY2FuZGlkYXRlLmluY2x1ZGVzKFwiLlwiKSAmJiBjYW5kaWRhdGUuc3BsaXQoXCI6XCIpLmxlbmd0aCA9PT0gMikge1xyXG4gICAgLy8gXCIxLjIuMy40OjU2NzhcIiAtPiBcIjEuMi4zLjRcIlxyXG4gICAgY2FuZGlkYXRlID0gY2FuZGlkYXRlLnNsaWNlKDAsIGNhbmRpZGF0ZS5sYXN0SW5kZXhPZihcIjpcIikpO1xyXG4gIH1cclxuXHJcbiAgaWYgKGlzSXB2NChjYW5kaWRhdGUpKSB7XHJcbiAgICByZXR1cm4gaXNQcml2YXRlSXB2NChjYW5kaWRhdGUpID8gbnVsbCA6IGNhbmRpZGF0ZTtcclxuICB9XHJcbiAgaWYgKGlzSXB2NihjYW5kaWRhdGUpKSB7XHJcbiAgICByZXR1cm4gaXNQcml2YXRlSXB2NihjYW5kaWRhdGUpID8gbnVsbCA6IGNhbmRpZGF0ZTtcclxuICB9XHJcbiAgcmV0dXJuIG51bGw7XHJcbn1cclxuXHJcbi8qKlxyXG4gKiBUaGUgY2FsbGVyJ3MgYWRkcmVzcywgdGFrZW4gZnJvbSB0aGUgcmlnaHRtb3N0IGBYLUZvcndhcmRlZC1Gb3JgIGVudHJ5LlxyXG4gKlxyXG4gKiBPbmx5IHRoZSBsYXN0IGVudHJ5IGlzIGNvbnNpZGVyZWQuIElmIGl0IGlzIG5vdCBhIHVzYWJsZSBhZGRyZXNzIHRoZVxyXG4gKiBjYWxsZXIgaXMgcmVwb3J0ZWQgYXMgdW5pZGVudGlmaWVkIHJhdGhlciB0aGFuIGZhbGxpbmcgYmFjayB0byBhbiBlbnRyeVxyXG4gKiBmdXJ0aGVyIGxlZnQsIGJlY2F1c2UgdGhvc2UgZW50cmllcyBhcmUgdGhlIG9uZXMgdGhlIGNhbGxlciBzZW50LlxyXG4gKi9cclxuZXhwb3J0IGZ1bmN0aW9uIGNsaWVudElwRnJvbVJlcXVlc3QocmVxOiBSZXF1ZXN0KTogc3RyaW5nIHwgbnVsbCB7XHJcbiAgY29uc3QgaGVhZGVyID0gcmVxLmhlYWRlcnMuZ2V0KFwieC1mb3J3YXJkZWQtZm9yXCIpO1xyXG4gIGlmICghaGVhZGVyKSByZXR1cm4gbnVsbDtcclxuICAvLyBUaGUgRmV0Y2ggc3BlY2lmaWNhdGlvbiBqb2lucyByZXBlYXRlZCBoZWFkZXJzIHdpdGggXCIsIFwiLCBzbyBhIGZvcmdlZFxyXG4gIC8vIHByZWZpeCBhbmQgdGhlIHBsYXRmb3JtIGVudHJ5IGFycml2ZSBhcyBvbmUgY2hhaW4uXHJcbiAgY29uc3QgZW50cmllcyA9IGhlYWRlci5zcGxpdChcIixcIikubWFwKChlbnRyeSkgPT4gZW50cnkudHJpbSgpKS5maWx0ZXIoQm9vbGVhbik7XHJcbiAgaWYgKGVudHJpZXMubGVuZ3RoID09PSAwKSByZXR1cm4gbnVsbDtcclxuICByZXR1cm4gbm9ybWFsaXplSXAoZW50cmllc1tlbnRyaWVzLmxlbmd0aCAtIDFdKTtcclxufVxyXG5cclxuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIHNoYTI1NkhleCh2YWx1ZTogc3RyaW5nKTogUHJvbWlzZTxzdHJpbmc+IHtcclxuICBjb25zdCBieXRlcyA9IG5ldyBUZXh0RW5jb2RlcigpLmVuY29kZSh2YWx1ZSk7XHJcbiAgY29uc3QgZGlnZXN0ID0gYXdhaXQgY3J5cHRvLnN1YnRsZS5kaWdlc3QoXCJTSEEtMjU2XCIsIGJ5dGVzKTtcclxuICByZXR1cm4gQXJyYXkuZnJvbShuZXcgVWludDhBcnJheShkaWdlc3QpKVxyXG4gICAgLm1hcCgoYikgPT4gYi50b1N0cmluZygxNikucGFkU3RhcnQoMiwgXCIwXCIpKVxyXG4gICAgLmpvaW4oXCJcIik7XHJcbn1cclxuXHJcbi8qKlxyXG4gKiBUaGUgYnVja2V0IGEgcmVxdWVzdCBpcyBjb3VudGVkIGluLlxyXG4gKlxyXG4gKiBBIHNpZ25lZC1pbiBjdXN0b21lciBpcyBjb3VudGVkIHVuZGVyIHRoZWlyIHZlcmlmaWVkIHVzZXIgaWQsIHdoaWNoIG5lZWRzXHJcbiAqIG5vIGFkZHJlc3MgYXQgYWxsLiBBIGd1ZXN0IGlzIGNvdW50ZWQgdW5kZXIgYSBoYXNoIG9mIHRoZWlyIGFkZHJlc3MsIHNvIHRoZVxyXG4gKiBhZGRyZXNzIGl0c2VsZiBpcyBuZXZlciBzdG9yZWQgb3IgbG9nZ2VkLlxyXG4gKi9cclxuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIGJ1aWxkQ2FsbGVySWRlbnRpdHkoXHJcbiAgdXNlcklkOiBzdHJpbmcgfCBudWxsLFxyXG4gIHJlcTogUmVxdWVzdCxcclxuKTogUHJvbWlzZTxDYWxsZXJJZGVudGl0eT4ge1xyXG4gIGlmICh1c2VySWQpIHJldHVybiB7IGtpbmQ6IFwidXNlclwiLCBrZXk6IGB1c2VyOiR7dXNlcklkfWAgfTtcclxuICBjb25zdCBpcCA9IGNsaWVudElwRnJvbVJlcXVlc3QocmVxKTtcclxuICBpZiAoIWlwKSByZXR1cm4geyBraW5kOiBcInVuaWRlbnRpZmllZFwiLCBrZXk6IG51bGwgfTtcclxuICByZXR1cm4geyBraW5kOiBcImd1ZXN0XCIsIGtleTogYGd1ZXN0OiR7YXdhaXQgc2hhMjU2SGV4KGlwKX1gIH07XHJcbn1cclxuXHJcbi8vIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLVxyXG4vLyBPbiB0aGUgbGltaXRlciBkZWNpc2lvbiAoRjIsIEYzKVxyXG4vLyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS1cclxuXHJcbmV4cG9ydCB0eXBlIFF1b3RhRmFpbHVyZVJlYXNvbiA9XHJcbiAgfCBcIm1pc3NpbmdfZW52XCJcclxuICB8IFwicnBjX2Vycm9yXCJcclxuICB8IFwicnBjX3RpbWVvdXRcIlxyXG4gIHwgXCJtYWxmb3JtZWRfcmVzcG9uc2VcIlxyXG4gIHwgXCJwZXJtaXNzaW9uX2RlbmllZFwiXHJcbiAgfCBcInVuaWRlbnRpZmllZF9jYWxsZXJcIjtcclxuXHJcbmV4cG9ydCB0eXBlIFF1b3RhUmVzdWx0ID1cclxuICB8IHsga2luZDogXCJhbGxvd1wiOyByZW1haW5pbmc6IG51bWJlcjsgcmVzZXRBdDogc3RyaW5nIHwgbnVsbCB9XHJcbiAgfCB7IGtpbmQ6IFwiZGVueVwiOyByZW1haW5pbmc6IG51bWJlcjsgcmVzZXRBdDogc3RyaW5nIHwgbnVsbCB9XHJcbiAgfCB7IGtpbmQ6IFwidW5hdmFpbGFibGVcIjsgcmVhc29uOiBRdW90YUZhaWx1cmVSZWFzb24gfTtcclxuXHJcbi8qKiBUaGUgbGltaXRzIHRoZSBhc3Npc3RhbnQgZW5mb3JjZXMuICovXHJcbmV4cG9ydCBjb25zdCBSQVRFX0xJTUlUX1VTRVIgPSA2MDtcclxuZXhwb3J0IGNvbnN0IFJBVEVfTElNSVRfR1VFU1QgPSAxNTtcclxuZXhwb3J0IGNvbnN0IFJBVEVfTElNSVRfV0lORE9XX1NFQ09ORFMgPSAzNjAwO1xyXG5cclxuZXhwb3J0IGZ1bmN0aW9uIGxpbWl0Rm9yKGlkZW50aXR5OiBDYWxsZXJJZGVudGl0eSk6IG51bWJlciB7XHJcbiAgcmV0dXJuIGlkZW50aXR5LmtpbmQgPT09IFwidXNlclwiID8gUkFURV9MSU1JVF9VU0VSIDogUkFURV9MSU1JVF9HVUVTVDtcclxufVxyXG5cclxuLyoqXHJcbiAqIFR1cm5zIHRoZSBhbnN3ZXIgb2YgdGhlIGNvdW50ZXIgUlBDIGludG8gYSBkZWNpc2lvbi5cclxuICpcclxuICogQW55dGhpbmcgdGhhdCBpcyBub3QgYW4gZXhwbGljaXQgXCJub3QgYWxsb3dlZFwiIGlzIE5PVCB0cmVhdGVkIGFzIGFuXHJcbiAqIGFsbG93YW5jZTogYSBtYWxmb3JtZWQgYW5zd2VyIGlzIGEgZmFpbHVyZSwgbm90IGEgcGVybWlzc2lvbi5cclxuICovXHJcbmV4cG9ydCBmdW5jdGlvbiBpbnRlcnByZXRRdW90YVJvdyhcclxuICByb3c6IHVua25vd24sXHJcbiAgbGltaXQ6IG51bWJlcixcclxuKTogUXVvdGFSZXN1bHQge1xyXG4gIGlmICghcm93IHx8IHR5cGVvZiByb3cgIT09IFwib2JqZWN0XCIpIHtcclxuICAgIHJldHVybiB7IGtpbmQ6IFwidW5hdmFpbGFibGVcIiwgcmVhc29uOiBcIm1hbGZvcm1lZF9yZXNwb25zZVwiIH07XHJcbiAgfVxyXG4gIGNvbnN0IHJlY29yZCA9IHJvdyBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPjtcclxuICBpZiAodHlwZW9mIHJlY29yZC5hbGxvd2VkICE9PSBcImJvb2xlYW5cIikge1xyXG4gICAgcmV0dXJuIHsga2luZDogXCJ1bmF2YWlsYWJsZVwiLCByZWFzb246IFwibWFsZm9ybWVkX3Jlc3BvbnNlXCIgfTtcclxuICB9XHJcbiAgY29uc3QgcmVtYWluaW5nID0gTnVtYmVyKHJlY29yZC5yZW1haW5pbmcpO1xyXG4gIGNvbnN0IHJlc2V0QXQgPSB0eXBlb2YgcmVjb3JkLnJlc2V0X2F0ID09PSBcInN0cmluZ1wiID8gcmVjb3JkLnJlc2V0X2F0IDogbnVsbDtcclxuICBpZiAocmVjb3JkLmFsbG93ZWQgPT09IGZhbHNlKSB7XHJcbiAgICByZXR1cm4geyBraW5kOiBcImRlbnlcIiwgcmVtYWluaW5nOiAwLCByZXNldEF0IH07XHJcbiAgfVxyXG4gIGlmICghTnVtYmVyLmlzRmluaXRlKHJlbWFpbmluZykgfHwgcmVtYWluaW5nIDwgMCkge1xyXG4gICAgcmV0dXJuIHsga2luZDogXCJ1bmF2YWlsYWJsZVwiLCByZWFzb246IFwibWFsZm9ybWVkX3Jlc3BvbnNlXCIgfTtcclxuICB9XHJcbiAgcmV0dXJuIHsga2luZDogXCJhbGxvd1wiLCByZW1haW5pbmcsIHJlc2V0QXQgfTtcclxufVxyXG5cclxuLyoqIFNlY29uZHMgdGhlIGNhbGxlciBoYXMgdG8gd2FpdCwgd2hlbiB0aGUgY291bnRlciBzYXlzIHNvLiAqL1xyXG5leHBvcnQgZnVuY3Rpb24gcmV0cnlBZnRlclNlY29uZHMocmVzZXRBdDogc3RyaW5nIHwgbnVsbCwgbm93OiBEYXRlKTogbnVtYmVyIHwgbnVsbCB7XHJcbiAgaWYgKCFyZXNldEF0KSByZXR1cm4gbnVsbDtcclxuICBjb25zdCByZXNldCA9IERhdGUucGFyc2UocmVzZXRBdCk7XHJcbiAgaWYgKE51bWJlci5pc05hTihyZXNldCkpIHJldHVybiBudWxsO1xyXG4gIGNvbnN0IHNlY29uZHMgPSBNYXRoLmNlaWwoKHJlc2V0IC0gbm93LmdldFRpbWUoKSkgLyAxMDAwKTtcclxuICByZXR1cm4gc2Vjb25kcyA+IDAgPyBzZWNvbmRzIDogMDtcclxufVxyXG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEsZ0RBQWdEO0FBQ2hELEVBQUU7QUFDRixzREFBc0Q7QUFDdEQsRUFBRTtBQUNGLHlFQUF5RTtBQUN6RSw2RUFBNkU7QUFDN0UscUVBQXFFO0FBQ3JFLEVBQUU7QUFDRiw4RUFBOEU7QUFDOUUsd0JBQXdCO0FBQ3hCLDhFQUE4RTtBQUM5RSxFQUFFO0FBQ0YsNEVBQTRFO0FBQzVFLG9DQUFvQztBQUNwQyxFQUFFO0FBQ0YseUJBQXlCO0FBQ3pCLHVFQUF1RTtBQUN2RSw2RUFBNkU7QUFDN0UsMkVBQTJFO0FBQzNFLDRFQUE0RTtBQUM1RSx1RUFBdUU7QUFDdkUsd0VBQXdFO0FBQ3hFLDRFQUE0RTtBQUM1RSx5RUFBeUU7QUFDekUsNEVBQTRFO0FBQzVFLDhFQUE4RTtBQUM5RSxpREFBaUQ7QUFDakQsdUVBQXVFO0FBQ3ZFLHFFQUFxRTtBQUNyRSxFQUFFO0FBQ0YsdUVBQXVFO0FBQ3ZFLGdDQUFnQztBQUNoQywyRUFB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
// denoCacheMetadata=10305531613804196522,2800862990522020573