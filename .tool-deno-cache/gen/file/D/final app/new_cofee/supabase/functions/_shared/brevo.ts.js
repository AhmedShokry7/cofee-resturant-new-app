// Brevo HTTP client for transactional email.
// The API key is read only by an Edge Function from Supabase Function Secrets.
const BREVO_URL = "https://api.brevo.com/v3/smtp/email";
function mailbox(value, defaultName = "") {
  const angleMatch = value.trim().match(/^(.*?)<\s*([^<>\s]+@[^<>\s]+)\s*>$/);
  if (angleMatch) {
    const name = angleMatch[1].trim().replace(/^"|"$/g, "");
    return {
      ...name ? {
        name
      } : {},
      email: angleMatch[2]
    };
  }
  const email = value.trim();
  if (!/^[^<>\s@]+@[^<>\s@]+\.[^<>\s@]+$/.test(email)) return null;
  return {
    ...defaultName ? {
      name: defaultName
    } : {},
    email
  };
}
function describe(text) {
  const trimmed = text.trim();
  if (!trimmed) return "no response body";
  try {
    const parsed = JSON.parse(trimmed);
    const code = typeof parsed?.code === "string" ? parsed.code : "";
    const message = typeof parsed?.message === "string" ? parsed.message : "";
    return ([
      code,
      message
    ].filter(Boolean).join(": ") || trimmed).slice(0, 200);
  } catch  {
    return trimmed.slice(0, 200);
  }
}
/// Sends one message. Errors never include the API key or request headers.
export async function sendEmail(apiKey, email, fetchImpl = fetch) {
  const sender = mailbox(email.from, "New Coffee");
  const recipient = mailbox(email.to);
  const replyTo = email.replyTo ? mailbox(email.replyTo) : null;
  if (!sender || !recipient || email.replyTo && !replyTo) {
    return {
      ok: false,
      error: "brevo: invalid sender or recipient address"
    };
  }
  const body = {
    sender,
    to: [
      recipient
    ],
    subject: email.subject,
    textContent: email.text,
    htmlContent: email.html
  };
  if (replyTo) body.replyTo = replyTo;
  if (email.headers && Object.keys(email.headers).length > 0) {
    body.headers = email.headers;
  }
  let response;
  try {
    response = await fetchImpl(BREVO_URL, {
      method: "POST",
      headers: {
        "api-key": apiKey,
        "Content-Type": "application/json",
        Accept: "application/json"
      },
      body: JSON.stringify(body)
    });
  } catch (error) {
    return {
      ok: false,
      error: error instanceof Error ? error.message.slice(0, 200) : "network_error"
    };
  }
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
      id: json?.messageId
    };
  }
  return {
    ok: false,
    error: `brevo ${response.status}: ${describe(text)}`
  };
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9fc2hhcmVkL2JyZXZvLnRzIl0sInNvdXJjZXNDb250ZW50IjpbIi8vIEJyZXZvIEhUVFAgY2xpZW50IGZvciB0cmFuc2FjdGlvbmFsIGVtYWlsLlxuLy8gVGhlIEFQSSBrZXkgaXMgcmVhZCBvbmx5IGJ5IGFuIEVkZ2UgRnVuY3Rpb24gZnJvbSBTdXBhYmFzZSBGdW5jdGlvbiBTZWNyZXRzLlxuXG5leHBvcnQgdHlwZSBCcmV2b0VtYWlsID0ge1xuICBmcm9tOiBzdHJpbmc7XG4gIHRvOiBzdHJpbmc7XG4gIHN1YmplY3Q6IHN0cmluZztcbiAgdGV4dDogc3RyaW5nO1xuICBodG1sOiBzdHJpbmc7XG4gIHJlcGx5VG8/OiBzdHJpbmcgfCBudWxsO1xuICBoZWFkZXJzPzogUmVjb3JkPHN0cmluZywgc3RyaW5nPjtcbn07XG5cbmV4cG9ydCB0eXBlIEJyZXZvUmVzdWx0ID0ge1xuICBvazogYm9vbGVhbjtcbiAgaWQ/OiBzdHJpbmc7XG4gIGVycm9yPzogc3RyaW5nO1xufTtcblxuY29uc3QgQlJFVk9fVVJMID0gXCJodHRwczovL2FwaS5icmV2by5jb20vdjMvc210cC9lbWFpbFwiO1xuXG5mdW5jdGlvbiBtYWlsYm94KHZhbHVlOiBzdHJpbmcsIGRlZmF1bHROYW1lID0gXCJcIik6IHsgbmFtZT86IHN0cmluZzsgZW1haWw6IHN0cmluZyB9IHwgbnVsbCB7XG4gIGNvbnN0IGFuZ2xlTWF0Y2ggPSB2YWx1ZS50cmltKCkubWF0Y2goL14oLio/KTxcXHMqKFtePD5cXHNdK0BbXjw+XFxzXSspXFxzKj4kLyk7XG4gIGlmIChhbmdsZU1hdGNoKSB7XG4gICAgY29uc3QgbmFtZSA9IGFuZ2xlTWF0Y2hbMV0udHJpbSgpLnJlcGxhY2UoL15cInxcIiQvZywgXCJcIik7XG4gICAgcmV0dXJuIHsgLi4uKG5hbWUgPyB7IG5hbWUgfSA6IHt9KSwgZW1haWw6IGFuZ2xlTWF0Y2hbMl0gfTtcbiAgfVxuICBjb25zdCBlbWFpbCA9IHZhbHVlLnRyaW0oKTtcbiAgaWYgKCEvXltePD5cXHNAXStAW148Plxcc0BdK1xcLltePD5cXHNAXSskLy50ZXN0KGVtYWlsKSkgcmV0dXJuIG51bGw7XG4gIHJldHVybiB7IC4uLihkZWZhdWx0TmFtZSA/IHsgbmFtZTogZGVmYXVsdE5hbWUgfSA6IHt9KSwgZW1haWwgfTtcbn1cblxuZnVuY3Rpb24gZGVzY3JpYmUodGV4dDogc3RyaW5nKTogc3RyaW5nIHtcbiAgY29uc3QgdHJpbW1lZCA9IHRleHQudHJpbSgpO1xuICBpZiAoIXRyaW1tZWQpIHJldHVybiBcIm5vIHJlc3BvbnNlIGJvZHlcIjtcbiAgdHJ5IHtcbiAgICBjb25zdCBwYXJzZWQgPSBKU09OLnBhcnNlKHRyaW1tZWQpO1xuICAgIGNvbnN0IGNvZGUgPSB0eXBlb2YgcGFyc2VkPy5jb2RlID09PSBcInN0cmluZ1wiID8gcGFyc2VkLmNvZGUgOiBcIlwiO1xuICAgIGNvbnN0IG1lc3NhZ2UgPSB0eXBlb2YgcGFyc2VkPy5tZXNzYWdlID09PSBcInN0cmluZ1wiID8gcGFyc2VkLm1lc3NhZ2UgOiBcIlwiO1xuICAgIHJldHVybiAoW2NvZGUsIG1lc3NhZ2VdLmZpbHRlcihCb29sZWFuKS5qb2luKFwiOiBcIikgfHwgdHJpbW1lZCkuc2xpY2UoMCwgMjAwKTtcbiAgfSBjYXRjaCB7XG4gICAgcmV0dXJuIHRyaW1tZWQuc2xpY2UoMCwgMjAwKTtcbiAgfVxufVxuXG4vLy8gU2VuZHMgb25lIG1lc3NhZ2UuIEVycm9ycyBuZXZlciBpbmNsdWRlIHRoZSBBUEkga2V5IG9yIHJlcXVlc3QgaGVhZGVycy5cbmV4cG9ydCBhc3luYyBmdW5jdGlvbiBzZW5kRW1haWwoXG4gIGFwaUtleTogc3RyaW5nLFxuICBlbWFpbDogQnJldm9FbWFpbCxcbiAgZmV0Y2hJbXBsOiB0eXBlb2YgZmV0Y2ggPSBmZXRjaCxcbik6IFByb21pc2U8QnJldm9SZXN1bHQ+IHtcbiAgY29uc3Qgc2VuZGVyID0gbWFpbGJveChlbWFpbC5mcm9tLCBcIk5ldyBDb2ZmZWVcIik7XG4gIGNvbnN0IHJlY2lwaWVudCA9IG1haWxib3goZW1haWwudG8pO1xuICBjb25zdCByZXBseVRvID0gZW1haWwucmVwbHlUbyA/IG1haWxib3goZW1haWwucmVwbHlUbykgOiBudWxsO1xuICBpZiAoIXNlbmRlciB8fCAhcmVjaXBpZW50IHx8IChlbWFpbC5yZXBseVRvICYmICFyZXBseVRvKSkge1xuICAgIHJldHVybiB7IG9rOiBmYWxzZSwgZXJyb3I6IFwiYnJldm86IGludmFsaWQgc2VuZGVyIG9yIHJlY2lwaWVudCBhZGRyZXNzXCIgfTtcbiAgfVxuXG4gIGNvbnN0IGJvZHk6IFJlY29yZDxzdHJpbmcsIHVua25vd24+ID0ge1xuICAgIHNlbmRlcixcbiAgICB0bzogW3JlY2lwaWVudF0sXG4gICAgc3ViamVjdDogZW1haWwuc3ViamVjdCxcbiAgICB0ZXh0Q29udGVudDogZW1haWwudGV4dCxcbiAgICBodG1sQ29udGVudDogZW1haWwuaHRtbCxcbiAgfTtcbiAgaWYgKHJlcGx5VG8pIGJvZHkucmVwbHlUbyA9IHJlcGx5VG87XG4gIGlmIChlbWFpbC5oZWFkZXJzICYmIE9iamVjdC5rZXlzKGVtYWlsLmhlYWRlcnMpLmxlbmd0aCA+IDApIHtcbiAgICBib2R5LmhlYWRlcnMgPSBlbWFpbC5oZWFkZXJzO1xuICB9XG5cbiAgbGV0IHJlc3BvbnNlOiBSZXNwb25zZTtcbiAgdHJ5IHtcbiAgICByZXNwb25zZSA9IGF3YWl0IGZldGNoSW1wbChCUkVWT19VUkwsIHtcbiAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICBoZWFkZXJzOiB7XG4gICAgICAgIFwiYXBpLWtleVwiOiBhcGlLZXksXG4gICAgICAgIFwiQ29udGVudC1UeXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiLFxuICAgICAgICBBY2NlcHQ6IFwiYXBwbGljYXRpb24vanNvblwiLFxuICAgICAgfSxcbiAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KGJvZHkpLFxuICAgIH0pO1xuICB9IGNhdGNoIChlcnJvcikge1xuICAgIHJldHVybiB7XG4gICAgICBvazogZmFsc2UsXG4gICAgICBlcnJvcjogZXJyb3IgaW5zdGFuY2VvZiBFcnJvciA/IGVycm9yLm1lc3NhZ2Uuc2xpY2UoMCwgMjAwKSA6IFwibmV0d29ya19lcnJvclwiLFxuICAgIH07XG4gIH1cblxuICBjb25zdCB0ZXh0ID0gYXdhaXQgcmVzcG9uc2UudGV4dCgpO1xuICBpZiAocmVzcG9uc2Uub2spIHtcbiAgICBsZXQganNvbjogYW55ID0gbnVsbDtcbiAgICB0cnkge1xuICAgICAganNvbiA9IHRleHQgPyBKU09OLnBhcnNlKHRleHQpIDogbnVsbDtcbiAgICB9IGNhdGNoIHtcbiAgICAgIGpzb24gPSBudWxsO1xuICAgIH1cbiAgICByZXR1cm4geyBvazogdHJ1ZSwgaWQ6IGpzb24/Lm1lc3NhZ2VJZCB9O1xuICB9XG4gIHJldHVybiB7IG9rOiBmYWxzZSwgZXJyb3I6IGBicmV2byAke3Jlc3BvbnNlLnN0YXR1c306ICR7ZGVzY3JpYmUodGV4dCl9YCB9O1xufVxuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLDZDQUE2QztBQUM3QywrRUFBK0U7QUFrQi9FLE1BQU0sWUFBWTtBQUVsQixTQUFTLFFBQVEsS0FBYSxFQUFFLGNBQWMsRUFBRTtFQUM5QyxNQUFNLGFBQWEsTUFBTSxJQUFJLEdBQUcsS0FBSyxDQUFDO0VBQ3RDLElBQUksWUFBWTtJQUNkLE1BQU0sT0FBTyxVQUFVLENBQUMsRUFBRSxDQUFDLElBQUksR0FBRyxPQUFPLENBQUMsVUFBVTtJQUNwRCxPQUFPO01BQUUsR0FBSSxPQUFPO1FBQUU7TUFBSyxJQUFJLENBQUMsQ0FBQztNQUFHLE9BQU8sVUFBVSxDQUFDLEVBQUU7SUFBQztFQUMzRDtFQUNBLE1BQU0sUUFBUSxNQUFNLElBQUk7RUFDeEIsSUFBSSxDQUFDLG1DQUFtQyxJQUFJLENBQUMsUUFBUSxPQUFPO0VBQzVELE9BQU87SUFBRSxHQUFJLGNBQWM7TUFBRSxNQUFNO0lBQVksSUFBSSxDQUFDLENBQUM7SUFBRztFQUFNO0FBQ2hFO0FBRUEsU0FBUyxTQUFTLElBQVk7RUFDNUIsTUFBTSxVQUFVLEtBQUssSUFBSTtFQUN6QixJQUFJLENBQUMsU0FBUyxPQUFPO0VBQ3JCLElBQUk7SUFDRixNQUFNLFNBQVMsS0FBSyxLQUFLLENBQUM7SUFDMUIsTUFBTSxPQUFPLE9BQU8sUUFBUSxTQUFTLFdBQVcsT0FBTyxJQUFJLEdBQUc7SUFDOUQsTUFBTSxVQUFVLE9BQU8sUUFBUSxZQUFZLFdBQVcsT0FBTyxPQUFPLEdBQUc7SUFDdkUsT0FBTyxDQUFDO01BQUM7TUFBTTtLQUFRLENBQUMsTUFBTSxDQUFDLFNBQVMsSUFBSSxDQUFDLFNBQVMsT0FBTyxFQUFFLEtBQUssQ0FBQyxHQUFHO0VBQzFFLEVBQUUsT0FBTTtJQUNOLE9BQU8sUUFBUSxLQUFLLENBQUMsR0FBRztFQUMxQjtBQUNGO0FBRUEsMkVBQTJFO0FBQzNFLE9BQU8sZUFBZSxVQUNwQixNQUFjLEVBQ2QsS0FBaUIsRUFDakIsWUFBMEIsS0FBSztFQUUvQixNQUFNLFNBQVMsUUFBUSxNQUFNLElBQUksRUFBRTtFQUNuQyxNQUFNLFlBQVksUUFBUSxNQUFNLEVBQUU7RUFDbEMsTUFBTSxVQUFVLE1BQU0sT0FBTyxHQUFHLFFBQVEsTUFBTSxPQUFPLElBQUk7RUFDekQsSUFBSSxDQUFDLFVBQVUsQ0FBQyxhQUFjLE1BQU0sT0FBTyxJQUFJLENBQUMsU0FBVTtJQUN4RCxPQUFPO01BQUUsSUFBSTtNQUFPLE9BQU87SUFBNkM7RUFDMUU7RUFFQSxNQUFNLE9BQWdDO0lBQ3BDO0lBQ0EsSUFBSTtNQUFDO0tBQVU7SUFDZixTQUFTLE1BQU0sT0FBTztJQUN0QixhQUFhLE1BQU0sSUFBSTtJQUN2QixhQUFhLE1BQU0sSUFBSTtFQUN6QjtFQUNBLElBQUksU0FBUyxLQUFLLE9BQU8sR0FBRztFQUM1QixJQUFJLE1BQU0sT0FBTyxJQUFJLE9BQU8sSUFBSSxDQUFDLE1BQU0sT0FBTyxFQUFFLE1BQU0sR0FBRyxHQUFHO0lBQzFELEtBQUssT0FBTyxHQUFHLE1BQU0sT0FBTztFQUM5QjtFQUVBLElBQUk7RUFDSixJQUFJO0lBQ0YsV0FBVyxNQUFNLFVBQVUsV0FBVztNQUNwQyxRQUFRO01BQ1IsU0FBUztRQUNQLFdBQVc7UUFDWCxnQkFBZ0I7UUFDaEIsUUFBUTtNQUNWO01BQ0EsTUFBTSxLQUFLLFNBQVMsQ0FBQztJQUN2QjtFQUNGLEVBQUUsT0FBTyxPQUFPO0lBQ2QsT0FBTztNQUNMLElBQUk7TUFDSixPQUFPLGlCQUFpQixRQUFRLE1BQU0sT0FBTyxDQUFDLEtBQUssQ0FBQyxHQUFHLE9BQU87SUFDaEU7RUFDRjtFQUVBLE1BQU0sT0FBTyxNQUFNLFNBQVMsSUFBSTtFQUNoQyxJQUFJLFNBQVMsRUFBRSxFQUFFO0lBQ2YsSUFBSSxPQUFZO0lBQ2hCLElBQUk7TUFDRixPQUFPLE9BQU8sS0FBSyxLQUFLLENBQUMsUUFBUTtJQUNuQyxFQUFFLE9BQU07TUFDTixPQUFPO0lBQ1Q7SUFDQSxPQUFPO01BQUUsSUFBSTtNQUFNLElBQUksTUFBTTtJQUFVO0VBQ3pDO0VBQ0EsT0FBTztJQUFFLElBQUk7SUFBTyxPQUFPLENBQUMsTUFBTSxFQUFFLFNBQVMsTUFBTSxDQUFDLEVBQUUsRUFBRSxTQUFTLE9BQU87RUFBQztBQUMzRSJ9
// denoCacheMetadata=13356618571786337303,17530087368385802716