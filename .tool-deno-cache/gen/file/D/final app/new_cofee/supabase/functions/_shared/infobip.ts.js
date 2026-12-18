// supabase/functions/_shared/infobip.ts
//
// Infobip SMS v3 client.
//
// Infobip is the messenger for Saudi Arabia: it owns the interconnects, the
// sender ID registration the Saudi registry asks for, and the delivery reports.
// The database never talks to it and the app never sees its key: only an Edge
// Function reads INFOBIP_API_KEY from the function secrets, so the credential
// stays on the server.
//
//   supabase secrets set INFOBIP_API_KEY='xxxx'
//   supabase secrets set INFOBIP_BASE_URL='xxxxxx.infobip.com'
//   supabase secrets set INFOBIP_SENDER='GhaimSohob'
//
// The base URL is the one the Infobip console prints for the account, and it is
// checked below before the key is attached to it: a credential in a header is
// only ever sent to an Infobip host, never to a value someone else typed into
// the environment.
//
// Trial accounts only accept verified recipient numbers. A refusal for an
// unverified destination is that provider restriction, not a formatting bug in
// this function. A paid account can send to other eligible destinations.
/// The message that is handed to the provider.
/// The one endpoint this client knows.
const MESSAGES_PATH = "/sms/3/messages";
/// A host that may be given the API key.
///
/// The account URL Infobip issues always ends in `infobip.com`, so anything
/// else - a scheme, a path, a query, another domain - is refused rather than
/// trusted with a credential.
export function infobipHostOf(raw) {
  const value = (raw ?? "").trim().toLowerCase();
  if (!value) return null;
  const host = value.replace(/^https:\/\//, "").replace(/^http:\/\//, "").replace(/\/.*$/, "");
  return /^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*\.infobip\.com$/.test(host) ? host : null;
}
/// The destination in the shape the v3 API asks for.
///
/// A `+` is accepted by the API but the documented body carries bare digits, and
/// anything that is neither is not a phone number the network can route.
export function destinationOf(raw) {
  const digits = (raw ?? "").replace(/[\s+()-]/g, "");
  return /^[0-9]{8,15}$/.test(digits) ? digits : null;
}
/// Sends one SMS through Infobip.
///
/// A failure is returned instead of thrown, because the hook answers GoTrue
/// with a status code and a short reason rather than a stack trace. The key is
/// never part of the returned error text.
export async function sendSms(apiKey, baseUrl, message, fetchImpl = fetch) {
  const host = infobipHostOf(baseUrl);
  if (!host) return {
    ok: false,
    error: "infobip_base_url_invalid"
  };
  const body = {
    messages: [
      {
        ...message.sender ? {
          sender: message.sender
        } : {},
        destinations: [
          {
            to: message.to
          }
        ],
        content: {
          text: message.text
        }
      }
    ]
  };
  let response;
  try {
    response = await fetchImpl(`https://${host}${MESSAGES_PATH}`, {
      method: "POST",
      headers: {
        // Infobip authenticates with the `App` scheme, not `Bearer`.
        Authorization: `App ${apiKey}`,
        "Content-Type": "application/json",
        Accept: "application/json"
      },
      body: JSON.stringify(body)
    });
  } catch (error) {
    return {
      ok: false,
      error: error instanceof Error ? error.message : String(error)
    };
  }
  const text = await response.text();
  if (!response.ok) {
    return {
      ok: false,
      error: `infobip ${response.status}: ${describe(text)}`
    };
  }
  // A 200 from Infobip is not enough: the per-message status is inside the
  // response. Read the documented `messages[].status` shape so a rejected
  // destination is not reported to GoTrue as successfully sent.
  let parsed = null;
  try {
    parsed = text ? JSON.parse(text) : null;
  } catch  {
    parsed = null;
  }
  const refusal = refusalOf(parsed);
  if (refusal) {
    return {
      ok: false,
      error: `infobip refused: ${refusal}`.slice(0, 220)
    };
  }
  const messages = Array.isArray(parsed?.messages) ? parsed.messages : [];
  const firstMessage = messages[0];
  const firstStatus = firstMessage?.status ?? parsed?.messageStatus?.[0]?.status ?? parsed?.messageStatus?.[0];
  if (!firstStatus) {
    return {
      ok: false,
      error: "infobip_response_missing_message_status"
    };
  }
  const messageId = firstMessage?.messageId ?? parsed?.messageId ?? parsed?.groupId;
  return {
    ok: true,
    messageId: messageId === undefined ? undefined : String(messageId)
  };
}
/// The reason a 200 answer is really a refusal, or null when it is not.
function refusalOf(body) {
  const statuses = Array.isArray(body?.messages) ? body.messages.map((message)=>message?.status).filter(Boolean) : Array.isArray(body?.messageStatus) ? body.messageStatus.map((message)=>message?.status ?? message).filter(Boolean) : [];
  for (const entry of statuses){
    const statusName = String(entry?.name ?? entry?.groupName ?? "");
    const description = String(entry?.description ?? statusName);
    if (/error|reject|invalid|undeliver|unreach|blocked|not\s*allowed/i.test(`${statusName} ${description}`)) {
      return describe(description) || describe(statusName) || "destination rejected";
    }
  }
  return null;
}
/// The shortest part of a provider answer that is safe to log or return.
function describe(text) {
  const trimmed = (text ?? "").trim();
  if (!trimmed) return "";
  try {
    const parsed = JSON.parse(trimmed);
    const message = typeof parsed?.errorMessage === "string" ? parsed.errorMessage : typeof parsed?.detail === "string" ? parsed.detail : typeof parsed?.message === "string" ? parsed.message : "";
    const requestId = typeof parsed?.requestId === "string" ? parsed.requestId : "";
    const safe = [
      message,
      requestId && `requestId=${requestId}`
    ].filter(Boolean).join(" ");
    return (safe || trimmed).slice(0, 160);
  } catch  {
    return trimmed.slice(0, 160);
  }
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9fc2hhcmVkL2luZm9iaXAudHMiXSwic291cmNlc0NvbnRlbnQiOlsiLy8gc3VwYWJhc2UvZnVuY3Rpb25zL19zaGFyZWQvaW5mb2JpcC50c1xuLy9cbi8vIEluZm9iaXAgU01TIHYzIGNsaWVudC5cbi8vXG4vLyBJbmZvYmlwIGlzIHRoZSBtZXNzZW5nZXIgZm9yIFNhdWRpIEFyYWJpYTogaXQgb3ducyB0aGUgaW50ZXJjb25uZWN0cywgdGhlXG4vLyBzZW5kZXIgSUQgcmVnaXN0cmF0aW9uIHRoZSBTYXVkaSByZWdpc3RyeSBhc2tzIGZvciwgYW5kIHRoZSBkZWxpdmVyeSByZXBvcnRzLlxuLy8gVGhlIGRhdGFiYXNlIG5ldmVyIHRhbGtzIHRvIGl0IGFuZCB0aGUgYXBwIG5ldmVyIHNlZXMgaXRzIGtleTogb25seSBhbiBFZGdlXG4vLyBGdW5jdGlvbiByZWFkcyBJTkZPQklQX0FQSV9LRVkgZnJvbSB0aGUgZnVuY3Rpb24gc2VjcmV0cywgc28gdGhlIGNyZWRlbnRpYWxcbi8vIHN0YXlzIG9uIHRoZSBzZXJ2ZXIuXG4vL1xuLy8gICBzdXBhYmFzZSBzZWNyZXRzIHNldCBJTkZPQklQX0FQSV9LRVk9J3h4eHgnXG4vLyAgIHN1cGFiYXNlIHNlY3JldHMgc2V0IElORk9CSVBfQkFTRV9VUkw9J3h4eHh4eC5pbmZvYmlwLmNvbSdcbi8vICAgc3VwYWJhc2Ugc2VjcmV0cyBzZXQgSU5GT0JJUF9TRU5ERVI9J0doYWltU29ob2InXG4vL1xuLy8gVGhlIGJhc2UgVVJMIGlzIHRoZSBvbmUgdGhlIEluZm9iaXAgY29uc29sZSBwcmludHMgZm9yIHRoZSBhY2NvdW50LCBhbmQgaXQgaXNcbi8vIGNoZWNrZWQgYmVsb3cgYmVmb3JlIHRoZSBrZXkgaXMgYXR0YWNoZWQgdG8gaXQ6IGEgY3JlZGVudGlhbCBpbiBhIGhlYWRlciBpc1xuLy8gb25seSBldmVyIHNlbnQgdG8gYW4gSW5mb2JpcCBob3N0LCBuZXZlciB0byBhIHZhbHVlIHNvbWVvbmUgZWxzZSB0eXBlZCBpbnRvXG4vLyB0aGUgZW52aXJvbm1lbnQuXG4vL1xuLy8gVHJpYWwgYWNjb3VudHMgb25seSBhY2NlcHQgdmVyaWZpZWQgcmVjaXBpZW50IG51bWJlcnMuIEEgcmVmdXNhbCBmb3IgYW5cbi8vIHVudmVyaWZpZWQgZGVzdGluYXRpb24gaXMgdGhhdCBwcm92aWRlciByZXN0cmljdGlvbiwgbm90IGEgZm9ybWF0dGluZyBidWcgaW5cbi8vIHRoaXMgZnVuY3Rpb24uIEEgcGFpZCBhY2NvdW50IGNhbiBzZW5kIHRvIG90aGVyIGVsaWdpYmxlIGRlc3RpbmF0aW9ucy5cblxuLy8vIFRoZSBtZXNzYWdlIHRoYXQgaXMgaGFuZGVkIHRvIHRoZSBwcm92aWRlci5cbmV4cG9ydCB0eXBlIFNtc01lc3NhZ2UgPSB7XG4gIC8vLyBEZXN0aW5hdGlvbiBpbiBFLjE2NCB3aXRob3V0IHRoZSBsZWFkaW5nIGArYCwgd2hpY2ggaXMgd2hhdCB0aGUgdjMgQVBJXG4gIC8vLyBwdXRzIGluIGBkZXN0aW5hdGlvbnNbXS50b2AuXG4gIHRvOiBzdHJpbmc7XG4gIC8vLyBUaGUgcmVnaXN0ZXJlZCBzZW5kZXIgSUQsIG9yIG51bGwgdG8gbGV0IHRoZSBhY2NvdW50IGRlZmF1bHQgc3RhbmQuXG4gIHNlbmRlcjogc3RyaW5nIHwgbnVsbDtcbiAgdGV4dDogc3RyaW5nO1xufTtcblxuLy8vIFRoZSBvdXRjb21lIG9mIG9uZSBzZW5kIGF0dGVtcHQuXG5leHBvcnQgdHlwZSBTbXNSZXN1bHQgPSB7XG4gIG9rOiBib29sZWFuO1xuICAvLy8gVGhlIG1lc3NhZ2UgaWQgdGhlIHByb3ZpZGVyIGdpdmVzIGJhY2s7IHN1cHBvcnQgbWF0Y2hlcyBhIHJlcG9ydCB0byBpdC5cbiAgbWVzc2FnZUlkPzogc3RyaW5nO1xuICBlcnJvcj86IHN0cmluZztcbn07XG5cbi8vLyBUaGUgb25lIGVuZHBvaW50IHRoaXMgY2xpZW50IGtub3dzLlxuY29uc3QgTUVTU0FHRVNfUEFUSCA9IFwiL3Ntcy8zL21lc3NhZ2VzXCI7XG5cbi8vLyBBIGhvc3QgdGhhdCBtYXkgYmUgZ2l2ZW4gdGhlIEFQSSBrZXkuXG4vLy9cbi8vLyBUaGUgYWNjb3VudCBVUkwgSW5mb2JpcCBpc3N1ZXMgYWx3YXlzIGVuZHMgaW4gYGluZm9iaXAuY29tYCwgc28gYW55dGhpbmdcbi8vLyBlbHNlIC0gYSBzY2hlbWUsIGEgcGF0aCwgYSBxdWVyeSwgYW5vdGhlciBkb21haW4gLSBpcyByZWZ1c2VkIHJhdGhlciB0aGFuXG4vLy8gdHJ1c3RlZCB3aXRoIGEgY3JlZGVudGlhbC5cbmV4cG9ydCBmdW5jdGlvbiBpbmZvYmlwSG9zdE9mKHJhdzogc3RyaW5nIHwgdW5kZWZpbmVkKTogc3RyaW5nIHwgbnVsbCB7XG4gIGNvbnN0IHZhbHVlID0gKHJhdyA/PyBcIlwiKS50cmltKCkudG9Mb3dlckNhc2UoKTtcbiAgaWYgKCF2YWx1ZSkgcmV0dXJuIG51bGw7XG4gIGNvbnN0IGhvc3QgPSB2YWx1ZVxuICAgIC5yZXBsYWNlKC9eaHR0cHM6XFwvXFwvLywgXCJcIilcbiAgICAucmVwbGFjZSgvXmh0dHA6XFwvXFwvLywgXCJcIilcbiAgICAucmVwbGFjZSgvXFwvLiokLywgXCJcIik7XG4gIHJldHVybiAvXlthLXowLTldKFthLXowLTktXSpbYS16MC05XSk/KFxcLlthLXowLTldKFthLXowLTktXSpbYS16MC05XSk/KSpcXC5pbmZvYmlwXFwuY29tJC9cbiAgICAgIC50ZXN0KFxuICAgICAgICBob3N0LFxuICAgICAgKVxuICAgID8gaG9zdFxuICAgIDogbnVsbDtcbn1cblxuLy8vIFRoZSBkZXN0aW5hdGlvbiBpbiB0aGUgc2hhcGUgdGhlIHYzIEFQSSBhc2tzIGZvci5cbi8vL1xuLy8vIEEgYCtgIGlzIGFjY2VwdGVkIGJ5IHRoZSBBUEkgYnV0IHRoZSBkb2N1bWVudGVkIGJvZHkgY2FycmllcyBiYXJlIGRpZ2l0cywgYW5kXG4vLy8gYW55dGhpbmcgdGhhdCBpcyBuZWl0aGVyIGlzIG5vdCBhIHBob25lIG51bWJlciB0aGUgbmV0d29yayBjYW4gcm91dGUuXG5leHBvcnQgZnVuY3Rpb24gZGVzdGluYXRpb25PZihyYXc6IHN0cmluZyB8IHVuZGVmaW5lZCk6IHN0cmluZyB8IG51bGwge1xuICBjb25zdCBkaWdpdHMgPSAocmF3ID8/IFwiXCIpLnJlcGxhY2UoL1tcXHMrKCktXS9nLCBcIlwiKTtcbiAgcmV0dXJuIC9eWzAtOV17OCwxNX0kLy50ZXN0KGRpZ2l0cykgPyBkaWdpdHMgOiBudWxsO1xufVxuXG4vLy8gU2VuZHMgb25lIFNNUyB0aHJvdWdoIEluZm9iaXAuXG4vLy9cbi8vLyBBIGZhaWx1cmUgaXMgcmV0dXJuZWQgaW5zdGVhZCBvZiB0aHJvd24sIGJlY2F1c2UgdGhlIGhvb2sgYW5zd2VycyBHb1RydWVcbi8vLyB3aXRoIGEgc3RhdHVzIGNvZGUgYW5kIGEgc2hvcnQgcmVhc29uIHJhdGhlciB0aGFuIGEgc3RhY2sgdHJhY2UuIFRoZSBrZXkgaXNcbi8vLyBuZXZlciBwYXJ0IG9mIHRoZSByZXR1cm5lZCBlcnJvciB0ZXh0LlxuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIHNlbmRTbXMoXG4gIGFwaUtleTogc3RyaW5nLFxuICBiYXNlVXJsOiBzdHJpbmcsXG4gIG1lc3NhZ2U6IFNtc01lc3NhZ2UsXG4gIGZldGNoSW1wbDogdHlwZW9mIGZldGNoID0gZmV0Y2gsXG4pOiBQcm9taXNlPFNtc1Jlc3VsdD4ge1xuICBjb25zdCBob3N0ID0gaW5mb2JpcEhvc3RPZihiYXNlVXJsKTtcbiAgaWYgKCFob3N0KSByZXR1cm4geyBvazogZmFsc2UsIGVycm9yOiBcImluZm9iaXBfYmFzZV91cmxfaW52YWxpZFwiIH07XG5cbiAgY29uc3QgYm9keTogUmVjb3JkPHN0cmluZywgdW5rbm93bj4gPSB7XG4gICAgbWVzc2FnZXM6IFtcbiAgICAgIHtcbiAgICAgICAgLi4uKG1lc3NhZ2Uuc2VuZGVyID8geyBzZW5kZXI6IG1lc3NhZ2Uuc2VuZGVyIH0gOiB7fSksXG4gICAgICAgIGRlc3RpbmF0aW9uczogW3sgdG86IG1lc3NhZ2UudG8gfV0sXG4gICAgICAgIGNvbnRlbnQ6IHsgdGV4dDogbWVzc2FnZS50ZXh0IH0sXG4gICAgICB9LFxuICAgIF0sXG4gIH07XG5cbiAgbGV0IHJlc3BvbnNlOiBSZXNwb25zZTtcbiAgdHJ5IHtcbiAgICByZXNwb25zZSA9IGF3YWl0IGZldGNoSW1wbChgaHR0cHM6Ly8ke2hvc3R9JHtNRVNTQUdFU19QQVRIfWAsIHtcbiAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICBoZWFkZXJzOiB7XG4gICAgICAgIC8vIEluZm9iaXAgYXV0aGVudGljYXRlcyB3aXRoIHRoZSBgQXBwYCBzY2hlbWUsIG5vdCBgQmVhcmVyYC5cbiAgICAgICAgQXV0aG9yaXphdGlvbjogYEFwcCAke2FwaUtleX1gLFxuICAgICAgICBcIkNvbnRlbnQtVHlwZVwiOiBcImFwcGxpY2F0aW9uL2pzb25cIixcbiAgICAgICAgQWNjZXB0OiBcImFwcGxpY2F0aW9uL2pzb25cIixcbiAgICAgIH0sXG4gICAgICBib2R5OiBKU09OLnN0cmluZ2lmeShib2R5KSxcbiAgICB9KTtcbiAgfSBjYXRjaCAoZXJyb3IpIHtcbiAgICByZXR1cm4ge1xuICAgICAgb2s6IGZhbHNlLFxuICAgICAgZXJyb3I6IGVycm9yIGluc3RhbmNlb2YgRXJyb3IgPyBlcnJvci5tZXNzYWdlIDogU3RyaW5nKGVycm9yKSxcbiAgICB9O1xuICB9XG5cbiAgY29uc3QgdGV4dCA9IGF3YWl0IHJlc3BvbnNlLnRleHQoKTtcbiAgaWYgKCFyZXNwb25zZS5vaykge1xuICAgIHJldHVybiB7XG4gICAgICBvazogZmFsc2UsXG4gICAgICBlcnJvcjogYGluZm9iaXAgJHtyZXNwb25zZS5zdGF0dXN9OiAke2Rlc2NyaWJlKHRleHQpfWAsXG4gICAgfTtcbiAgfVxuXG4gIC8vIEEgMjAwIGZyb20gSW5mb2JpcCBpcyBub3QgZW5vdWdoOiB0aGUgcGVyLW1lc3NhZ2Ugc3RhdHVzIGlzIGluc2lkZSB0aGVcbiAgLy8gcmVzcG9uc2UuIFJlYWQgdGhlIGRvY3VtZW50ZWQgYG1lc3NhZ2VzW10uc3RhdHVzYCBzaGFwZSBzbyBhIHJlamVjdGVkXG4gIC8vIGRlc3RpbmF0aW9uIGlzIG5vdCByZXBvcnRlZCB0byBHb1RydWUgYXMgc3VjY2Vzc2Z1bGx5IHNlbnQuXG4gIGxldCBwYXJzZWQ6IGFueSA9IG51bGw7XG4gIHRyeSB7XG4gICAgcGFyc2VkID0gdGV4dCA/IEpTT04ucGFyc2UodGV4dCkgOiBudWxsO1xuICB9IGNhdGNoIHtcbiAgICBwYXJzZWQgPSBudWxsO1xuICB9XG4gIGNvbnN0IHJlZnVzYWwgPSByZWZ1c2FsT2YocGFyc2VkKTtcbiAgaWYgKHJlZnVzYWwpIHtcbiAgICByZXR1cm4geyBvazogZmFsc2UsIGVycm9yOiBgaW5mb2JpcCByZWZ1c2VkOiAke3JlZnVzYWx9YC5zbGljZSgwLCAyMjApIH07XG4gIH1cbiAgY29uc3QgbWVzc2FnZXMgPSBBcnJheS5pc0FycmF5KHBhcnNlZD8ubWVzc2FnZXMpID8gcGFyc2VkLm1lc3NhZ2VzIDogW107XG4gIGNvbnN0IGZpcnN0TWVzc2FnZSA9IG1lc3NhZ2VzWzBdO1xuICBjb25zdCBmaXJzdFN0YXR1cyA9IGZpcnN0TWVzc2FnZT8uc3RhdHVzID8/XG4gICAgcGFyc2VkPy5tZXNzYWdlU3RhdHVzPy5bMF0/LnN0YXR1cyA/PyBwYXJzZWQ/Lm1lc3NhZ2VTdGF0dXM/LlswXTtcbiAgaWYgKCFmaXJzdFN0YXR1cykge1xuICAgIHJldHVybiB7IG9rOiBmYWxzZSwgZXJyb3I6IFwiaW5mb2JpcF9yZXNwb25zZV9taXNzaW5nX21lc3NhZ2Vfc3RhdHVzXCIgfTtcbiAgfVxuICBjb25zdCBtZXNzYWdlSWQgPSBmaXJzdE1lc3NhZ2U/Lm1lc3NhZ2VJZCA/PyBwYXJzZWQ/Lm1lc3NhZ2VJZCA/P1xuICAgIHBhcnNlZD8uZ3JvdXBJZDtcbiAgcmV0dXJuIHtcbiAgICBvazogdHJ1ZSxcbiAgICBtZXNzYWdlSWQ6IG1lc3NhZ2VJZCA9PT0gdW5kZWZpbmVkID8gdW5kZWZpbmVkIDogU3RyaW5nKG1lc3NhZ2VJZCksXG4gIH07XG59XG5cbi8vLyBUaGUgcmVhc29uIGEgMjAwIGFuc3dlciBpcyByZWFsbHkgYSByZWZ1c2FsLCBvciBudWxsIHdoZW4gaXQgaXMgbm90LlxuZnVuY3Rpb24gcmVmdXNhbE9mKGJvZHk6IGFueSk6IHN0cmluZyB8IG51bGwge1xuICBjb25zdCBzdGF0dXNlcyA9IEFycmF5LmlzQXJyYXkoYm9keT8ubWVzc2FnZXMpXG4gICAgPyBib2R5Lm1lc3NhZ2VzLm1hcCgobWVzc2FnZTogYW55KSA9PiBtZXNzYWdlPy5zdGF0dXMpLmZpbHRlcihCb29sZWFuKVxuICAgIDogQXJyYXkuaXNBcnJheShib2R5Py5tZXNzYWdlU3RhdHVzKVxuICAgID8gYm9keS5tZXNzYWdlU3RhdHVzXG4gICAgICAubWFwKChtZXNzYWdlOiBhbnkpID0+IG1lc3NhZ2U/LnN0YXR1cyA/PyBtZXNzYWdlKVxuICAgICAgLmZpbHRlcihCb29sZWFuKVxuICAgIDogW107XG4gIGZvciAoY29uc3QgZW50cnkgb2Ygc3RhdHVzZXMpIHtcbiAgICBjb25zdCBzdGF0dXNOYW1lID0gU3RyaW5nKGVudHJ5Py5uYW1lID8/IGVudHJ5Py5ncm91cE5hbWUgPz8gXCJcIik7XG4gICAgY29uc3QgZGVzY3JpcHRpb24gPSBTdHJpbmcoZW50cnk/LmRlc2NyaXB0aW9uID8/IHN0YXR1c05hbWUpO1xuICAgIGlmIChcbiAgICAgIC9lcnJvcnxyZWplY3R8aW52YWxpZHx1bmRlbGl2ZXJ8dW5yZWFjaHxibG9ja2VkfG5vdFxccyphbGxvd2VkL2kudGVzdChcbiAgICAgICAgYCR7c3RhdHVzTmFtZX0gJHtkZXNjcmlwdGlvbn1gLFxuICAgICAgKVxuICAgICkge1xuICAgICAgcmV0dXJuIGRlc2NyaWJlKGRlc2NyaXB0aW9uKSB8fCBkZXNjcmliZShzdGF0dXNOYW1lKSB8fFxuICAgICAgICBcImRlc3RpbmF0aW9uIHJlamVjdGVkXCI7XG4gICAgfVxuICB9XG4gIHJldHVybiBudWxsO1xufVxuXG4vLy8gVGhlIHNob3J0ZXN0IHBhcnQgb2YgYSBwcm92aWRlciBhbnN3ZXIgdGhhdCBpcyBzYWZlIHRvIGxvZyBvciByZXR1cm4uXG5mdW5jdGlvbiBkZXNjcmliZSh0ZXh0OiBzdHJpbmcpOiBzdHJpbmcge1xuICBjb25zdCB0cmltbWVkID0gKHRleHQgPz8gXCJcIikudHJpbSgpO1xuICBpZiAoIXRyaW1tZWQpIHJldHVybiBcIlwiO1xuICB0cnkge1xuICAgIGNvbnN0IHBhcnNlZCA9IEpTT04ucGFyc2UodHJpbW1lZCk7XG4gICAgY29uc3QgbWVzc2FnZSA9IHR5cGVvZiBwYXJzZWQ/LmVycm9yTWVzc2FnZSA9PT0gXCJzdHJpbmdcIlxuICAgICAgPyBwYXJzZWQuZXJyb3JNZXNzYWdlXG4gICAgICA6IHR5cGVvZiBwYXJzZWQ/LmRldGFpbCA9PT0gXCJzdHJpbmdcIlxuICAgICAgPyBwYXJzZWQuZGV0YWlsXG4gICAgICA6IHR5cGVvZiBwYXJzZWQ/Lm1lc3NhZ2UgPT09IFwic3RyaW5nXCJcbiAgICAgID8gcGFyc2VkLm1lc3NhZ2VcbiAgICAgIDogXCJcIjtcbiAgICBjb25zdCByZXF1ZXN0SWQgPSB0eXBlb2YgcGFyc2VkPy5yZXF1ZXN0SWQgPT09IFwic3RyaW5nXCJcbiAgICAgID8gcGFyc2VkLnJlcXVlc3RJZFxuICAgICAgOiBcIlwiO1xuICAgIGNvbnN0IHNhZmUgPSBbbWVzc2FnZSwgcmVxdWVzdElkICYmIGByZXF1ZXN0SWQ9JHtyZXF1ZXN0SWR9YF1cbiAgICAgIC5maWx0ZXIoQm9vbGVhbilcbiAgICAgIC5qb2luKFwiIFwiKTtcbiAgICByZXR1cm4gKHNhZmUgfHwgdHJpbW1lZCkuc2xpY2UoMCwgMTYwKTtcbiAgfSBjYXRjaCB7XG4gICAgcmV0dXJuIHRyaW1tZWQuc2xpY2UoMCwgMTYwKTtcbiAgfVxufVxuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLHdDQUF3QztBQUN4QyxFQUFFO0FBQ0YseUJBQXlCO0FBQ3pCLEVBQUU7QUFDRiw0RUFBNEU7QUFDNUUsZ0ZBQWdGO0FBQ2hGLDhFQUE4RTtBQUM5RSw4RUFBOEU7QUFDOUUsdUJBQXVCO0FBQ3ZCLEVBQUU7QUFDRixnREFBZ0Q7QUFDaEQsK0RBQStEO0FBQy9ELHFEQUFxRDtBQUNyRCxFQUFFO0FBQ0YsZ0ZBQWdGO0FBQ2hGLDhFQUE4RTtBQUM5RSw4RUFBOEU7QUFDOUUsbUJBQW1CO0FBQ25CLEVBQUU7QUFDRiwwRUFBMEU7QUFDMUUsK0VBQStFO0FBQy9FLHlFQUF5RTtBQUV6RSwrQ0FBK0M7QUFrQi9DLHVDQUF1QztBQUN2QyxNQUFNLGdCQUFnQjtBQUV0Qix5Q0FBeUM7QUFDekMsR0FBRztBQUNILDRFQUE0RTtBQUM1RSw2RUFBNkU7QUFDN0UsOEJBQThCO0FBQzlCLE9BQU8sU0FBUyxjQUFjLEdBQXVCO0VBQ25ELE1BQU0sUUFBUSxDQUFDLE9BQU8sRUFBRSxFQUFFLElBQUksR0FBRyxXQUFXO0VBQzVDLElBQUksQ0FBQyxPQUFPLE9BQU87RUFDbkIsTUFBTSxPQUFPLE1BQ1YsT0FBTyxDQUFDLGVBQWUsSUFDdkIsT0FBTyxDQUFDLGNBQWMsSUFDdEIsT0FBTyxDQUFDLFNBQVM7RUFDcEIsT0FBTyxrRkFDRixJQUFJLENBQ0gsUUFFRixPQUNBO0FBQ047QUFFQSxxREFBcUQ7QUFDckQsR0FBRztBQUNILGlGQUFpRjtBQUNqRix5RUFBeUU7QUFDekUsT0FBTyxTQUFTLGNBQWMsR0FBdUI7RUFDbkQsTUFBTSxTQUFTLENBQUMsT0FBTyxFQUFFLEVBQUUsT0FBTyxDQUFDLGFBQWE7RUFDaEQsT0FBTyxnQkFBZ0IsSUFBSSxDQUFDLFVBQVUsU0FBUztBQUNqRDtBQUVBLGtDQUFrQztBQUNsQyxHQUFHO0FBQ0gsNEVBQTRFO0FBQzVFLCtFQUErRTtBQUMvRSwwQ0FBMEM7QUFDMUMsT0FBTyxlQUFlLFFBQ3BCLE1BQWMsRUFDZCxPQUFlLEVBQ2YsT0FBbUIsRUFDbkIsWUFBMEIsS0FBSztFQUUvQixNQUFNLE9BQU8sY0FBYztFQUMzQixJQUFJLENBQUMsTUFBTSxPQUFPO0lBQUUsSUFBSTtJQUFPLE9BQU87RUFBMkI7RUFFakUsTUFBTSxPQUFnQztJQUNwQyxVQUFVO01BQ1I7UUFDRSxHQUFJLFFBQVEsTUFBTSxHQUFHO1VBQUUsUUFBUSxRQUFRLE1BQU07UUFBQyxJQUFJLENBQUMsQ0FBQztRQUNwRCxjQUFjO1VBQUM7WUFBRSxJQUFJLFFBQVEsRUFBRTtVQUFDO1NBQUU7UUFDbEMsU0FBUztVQUFFLE1BQU0sUUFBUSxJQUFJO1FBQUM7TUFDaEM7S0FDRDtFQUNIO0VBRUEsSUFBSTtFQUNKLElBQUk7SUFDRixXQUFXLE1BQU0sVUFBVSxDQUFDLFFBQVEsRUFBRSxPQUFPLGVBQWUsRUFBRTtNQUM1RCxRQUFRO01BQ1IsU0FBUztRQUNQLDZEQUE2RDtRQUM3RCxlQUFlLENBQUMsSUFBSSxFQUFFLFFBQVE7UUFDOUIsZ0JBQWdCO1FBQ2hCLFFBQVE7TUFDVjtNQUNBLE1BQU0sS0FBSyxTQUFTLENBQUM7SUFDdkI7RUFDRixFQUFFLE9BQU8sT0FBTztJQUNkLE9BQU87TUFDTCxJQUFJO01BQ0osT0FBTyxpQkFBaUIsUUFBUSxNQUFNLE9BQU8sR0FBRyxPQUFPO0lBQ3pEO0VBQ0Y7RUFFQSxNQUFNLE9BQU8sTUFBTSxTQUFTLElBQUk7RUFDaEMsSUFBSSxDQUFDLFNBQVMsRUFBRSxFQUFFO0lBQ2hCLE9BQU87TUFDTCxJQUFJO01BQ0osT0FBTyxDQUFDLFFBQVEsRUFBRSxTQUFTLE1BQU0sQ0FBQyxFQUFFLEVBQUUsU0FBUyxPQUFPO0lBQ3hEO0VBQ0Y7RUFFQSx5RUFBeUU7RUFDekUsd0VBQXdFO0VBQ3hFLDhEQUE4RDtFQUM5RCxJQUFJLFNBQWM7RUFDbEIsSUFBSTtJQUNGLFNBQVMsT0FBTyxLQUFLLEtBQUssQ0FBQyxRQUFRO0VBQ3JDLEVBQUUsT0FBTTtJQUNOLFNBQVM7RUFDWDtFQUNBLE1BQU0sVUFBVSxVQUFVO0VBQzFCLElBQUksU0FBUztJQUNYLE9BQU87TUFBRSxJQUFJO01BQU8sT0FBTyxDQUFDLGlCQUFpQixFQUFFLFNBQVMsQ0FBQyxLQUFLLENBQUMsR0FBRztJQUFLO0VBQ3pFO0VBQ0EsTUFBTSxXQUFXLE1BQU0sT0FBTyxDQUFDLFFBQVEsWUFBWSxPQUFPLFFBQVEsR0FBRyxFQUFFO0VBQ3ZFLE1BQU0sZUFBZSxRQUFRLENBQUMsRUFBRTtFQUNoQyxNQUFNLGNBQWMsY0FBYyxVQUNoQyxRQUFRLGVBQWUsQ0FBQyxFQUFFLEVBQUUsVUFBVSxRQUFRLGVBQWUsQ0FBQyxFQUFFO0VBQ2xFLElBQUksQ0FBQyxhQUFhO0lBQ2hCLE9BQU87TUFBRSxJQUFJO01BQU8sT0FBTztJQUEwQztFQUN2RTtFQUNBLE1BQU0sWUFBWSxjQUFjLGFBQWEsUUFBUSxhQUNuRCxRQUFRO0VBQ1YsT0FBTztJQUNMLElBQUk7SUFDSixXQUFXLGNBQWMsWUFBWSxZQUFZLE9BQU87RUFDMUQ7QUFDRjtBQUVBLHdFQUF3RTtBQUN4RSxTQUFTLFVBQVUsSUFBUztFQUMxQixNQUFNLFdBQVcsTUFBTSxPQUFPLENBQUMsTUFBTSxZQUNqQyxLQUFLLFFBQVEsQ0FBQyxHQUFHLENBQUMsQ0FBQyxVQUFpQixTQUFTLFFBQVEsTUFBTSxDQUFDLFdBQzVELE1BQU0sT0FBTyxDQUFDLE1BQU0saUJBQ3BCLEtBQUssYUFBYSxDQUNqQixHQUFHLENBQUMsQ0FBQyxVQUFpQixTQUFTLFVBQVUsU0FDekMsTUFBTSxDQUFDLFdBQ1IsRUFBRTtFQUNOLEtBQUssTUFBTSxTQUFTLFNBQVU7SUFDNUIsTUFBTSxhQUFhLE9BQU8sT0FBTyxRQUFRLE9BQU8sYUFBYTtJQUM3RCxNQUFNLGNBQWMsT0FBTyxPQUFPLGVBQWU7SUFDakQsSUFDRSxnRUFBZ0UsSUFBSSxDQUNsRSxHQUFHLFdBQVcsQ0FBQyxFQUFFLGFBQWEsR0FFaEM7TUFDQSxPQUFPLFNBQVMsZ0JBQWdCLFNBQVMsZUFDdkM7SUFDSjtFQUNGO0VBQ0EsT0FBTztBQUNUO0FBRUEseUVBQXlFO0FBQ3pFLFNBQVMsU0FBUyxJQUFZO0VBQzVCLE1BQU0sVUFBVSxDQUFDLFFBQVEsRUFBRSxFQUFFLElBQUk7RUFDakMsSUFBSSxDQUFDLFNBQVMsT0FBTztFQUNyQixJQUFJO0lBQ0YsTUFBTSxTQUFTLEtBQUssS0FBSyxDQUFDO0lBQzFCLE1BQU0sVUFBVSxPQUFPLFFBQVEsaUJBQWlCLFdBQzVDLE9BQU8sWUFBWSxHQUNuQixPQUFPLFFBQVEsV0FBVyxXQUMxQixPQUFPLE1BQU0sR0FDYixPQUFPLFFBQVEsWUFBWSxXQUMzQixPQUFPLE9BQU8sR0FDZDtJQUNKLE1BQU0sWUFBWSxPQUFPLFFBQVEsY0FBYyxXQUMzQyxPQUFPLFNBQVMsR0FDaEI7SUFDSixNQUFNLE9BQU87TUFBQztNQUFTLGFBQWEsQ0FBQyxVQUFVLEVBQUUsV0FBVztLQUFDLENBQzFELE1BQU0sQ0FBQyxTQUNQLElBQUksQ0FBQztJQUNSLE9BQU8sQ0FBQyxRQUFRLE9BQU8sRUFBRSxLQUFLLENBQUMsR0FBRztFQUNwQyxFQUFFLE9BQU07SUFDTixPQUFPLFFBQVEsS0FBSyxDQUFDLEdBQUc7RUFDMUI7QUFDRiJ9
// denoCacheMetadata=13663459619241414985,15204608360455970630