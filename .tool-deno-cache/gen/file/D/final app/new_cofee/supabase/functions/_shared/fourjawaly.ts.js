// 4Jawaly SMS REST client. Credentials stay in Supabase Edge Function secrets.
// The app and database never call this API directly.
const SEND_URL = "https://api-sms.4jawaly.com/api/v1/account/area/sms/send";
export async function sendSms(apiKey, apiSecret, message, fetchImpl = fetch) {
  if (!apiKey.trim() || !apiSecret.trim()) {
    return {
      ok: false,
      error: "4jawaly_credentials_missing"
    };
  }
  const credentials = new TextEncoder().encode(`${apiKey}:${apiSecret}`);
  const basic = btoa(String.fromCharCode(...credentials));
  const body = {
    messages: [
      {
        text: message.text,
        numbers: [
          message.to
        ],
        ...message.sender ? {
          sender: message.sender
        } : {}
      }
    ]
  };
  let response;
  try {
    response = await fetchImpl(SEND_URL, {
      method: "POST",
      headers: {
        Authorization: `Basic ${basic}`,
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
  const raw = await response.text();
  const parsed = parseJson(raw);
  if (!response.ok) {
    return {
      ok: false,
      error: `4jawaly ${response.status}: ${safeDescription(parsed, raw)}`
    };
  }
  const refusal = refusalOf(parsed);
  if (refusal) return {
    ok: false,
    error: `4jawaly refused: ${refusal}`
  };
  const messageId = firstString(parsed?.data?.job_ids?.[0], parsed?.job_ids?.[0], parsed?.data?.message_id, parsed?.message_id, parsed?.messageId, parsed?.id);
  return {
    ok: true,
    ...messageId ? {
      messageId
    } : {}
  };
}
function parseJson(raw) {
  try {
    return raw ? JSON.parse(raw) : null;
  } catch  {
    return null;
  }
}
function refusalOf(body) {
  if (!body || typeof body !== "object") return null;
  if (body.success === false || body.status === false || body.ok === false) {
    return safeDescription(body, "provider_rejected") || "provider_rejected";
  }
  if (body.error || Array.isArray(body.errors) && body.errors.length > 0) {
    return safeDescription(body, "provider_rejected") || "provider_rejected";
  }
  return null;
}
function firstString(...values) {
  for (const value of values){
    if (typeof value === "string" || typeof value === "number") {
      const text = String(value).trim();
      if (text) return text;
    }
  }
  return null;
}
function safeDescription(body, _raw) {
  // Provider messages can echo a recipient or message body. Only return a
  // short machine code; never relay a possible phone number or OTP to logs.
  return firstString(body?.errorCode, body?.code) ?? "provider_error";
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9fc2hhcmVkL2ZvdXJqYXdhbHkudHMiXSwic291cmNlc0NvbnRlbnQiOlsiLy8gNEphd2FseSBTTVMgUkVTVCBjbGllbnQuIENyZWRlbnRpYWxzIHN0YXkgaW4gU3VwYWJhc2UgRWRnZSBGdW5jdGlvbiBzZWNyZXRzLlxuLy8gVGhlIGFwcCBhbmQgZGF0YWJhc2UgbmV2ZXIgY2FsbCB0aGlzIEFQSSBkaXJlY3RseS5cblxuaW1wb3J0IHR5cGUgeyBTbXNNZXNzYWdlLCBTbXNSZXN1bHQgfSBmcm9tIFwiLi9pbmZvYmlwLnRzXCI7XG5cbmNvbnN0IFNFTkRfVVJMID0gXCJodHRwczovL2FwaS1zbXMuNGphd2FseS5jb20vYXBpL3YxL2FjY291bnQvYXJlYS9zbXMvc2VuZFwiO1xuXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gc2VuZFNtcyhcbiAgYXBpS2V5OiBzdHJpbmcsXG4gIGFwaVNlY3JldDogc3RyaW5nLFxuICBtZXNzYWdlOiBTbXNNZXNzYWdlLFxuICBmZXRjaEltcGw6IHR5cGVvZiBmZXRjaCA9IGZldGNoLFxuKTogUHJvbWlzZTxTbXNSZXN1bHQ+IHtcbiAgaWYgKCFhcGlLZXkudHJpbSgpIHx8ICFhcGlTZWNyZXQudHJpbSgpKSB7XG4gICAgcmV0dXJuIHsgb2s6IGZhbHNlLCBlcnJvcjogXCI0amF3YWx5X2NyZWRlbnRpYWxzX21pc3NpbmdcIiB9O1xuICB9XG5cbiAgY29uc3QgY3JlZGVudGlhbHMgPSBuZXcgVGV4dEVuY29kZXIoKS5lbmNvZGUoYCR7YXBpS2V5fToke2FwaVNlY3JldH1gKTtcbiAgY29uc3QgYmFzaWMgPSBidG9hKFN0cmluZy5mcm9tQ2hhckNvZGUoLi4uY3JlZGVudGlhbHMpKTtcbiAgY29uc3QgYm9keSA9IHtcbiAgICBtZXNzYWdlczogW1xuICAgICAge1xuICAgICAgICB0ZXh0OiBtZXNzYWdlLnRleHQsXG4gICAgICAgIG51bWJlcnM6IFttZXNzYWdlLnRvXSxcbiAgICAgICAgLi4uKG1lc3NhZ2Uuc2VuZGVyID8geyBzZW5kZXI6IG1lc3NhZ2Uuc2VuZGVyIH0gOiB7fSksXG4gICAgICB9LFxuICAgIF0sXG4gIH07XG5cbiAgbGV0IHJlc3BvbnNlOiBSZXNwb25zZTtcbiAgdHJ5IHtcbiAgICByZXNwb25zZSA9IGF3YWl0IGZldGNoSW1wbChTRU5EX1VSTCwge1xuICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgIGhlYWRlcnM6IHtcbiAgICAgICAgQXV0aG9yaXphdGlvbjogYEJhc2ljICR7YmFzaWN9YCxcbiAgICAgICAgXCJDb250ZW50LVR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIsXG4gICAgICAgIEFjY2VwdDogXCJhcHBsaWNhdGlvbi9qc29uXCIsXG4gICAgICB9LFxuICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoYm9keSksXG4gICAgfSk7XG4gIH0gY2F0Y2ggKGVycm9yKSB7XG4gICAgcmV0dXJuIHtcbiAgICAgIG9rOiBmYWxzZSxcbiAgICAgIGVycm9yOiBlcnJvciBpbnN0YW5jZW9mIEVycm9yID8gZXJyb3IubWVzc2FnZSA6IFN0cmluZyhlcnJvciksXG4gICAgfTtcbiAgfVxuXG4gIGNvbnN0IHJhdyA9IGF3YWl0IHJlc3BvbnNlLnRleHQoKTtcbiAgY29uc3QgcGFyc2VkID0gcGFyc2VKc29uKHJhdyk7XG4gIGlmICghcmVzcG9uc2Uub2spIHtcbiAgICByZXR1cm4ge1xuICAgICAgb2s6IGZhbHNlLFxuICAgICAgZXJyb3I6IGA0amF3YWx5ICR7cmVzcG9uc2Uuc3RhdHVzfTogJHtzYWZlRGVzY3JpcHRpb24ocGFyc2VkLCByYXcpfWAsXG4gICAgfTtcbiAgfVxuXG4gIGNvbnN0IHJlZnVzYWwgPSByZWZ1c2FsT2YocGFyc2VkKTtcbiAgaWYgKHJlZnVzYWwpIHJldHVybiB7IG9rOiBmYWxzZSwgZXJyb3I6IGA0amF3YWx5IHJlZnVzZWQ6ICR7cmVmdXNhbH1gIH07XG5cbiAgY29uc3QgbWVzc2FnZUlkID0gZmlyc3RTdHJpbmcoXG4gICAgcGFyc2VkPy5kYXRhPy5qb2JfaWRzPy5bMF0sXG4gICAgcGFyc2VkPy5qb2JfaWRzPy5bMF0sXG4gICAgcGFyc2VkPy5kYXRhPy5tZXNzYWdlX2lkLFxuICAgIHBhcnNlZD8ubWVzc2FnZV9pZCxcbiAgICBwYXJzZWQ/Lm1lc3NhZ2VJZCxcbiAgICBwYXJzZWQ/LmlkLFxuICApO1xuICByZXR1cm4geyBvazogdHJ1ZSwgLi4uKG1lc3NhZ2VJZCA/IHsgbWVzc2FnZUlkIH0gOiB7fSkgfTtcbn1cblxuZnVuY3Rpb24gcGFyc2VKc29uKHJhdzogc3RyaW5nKTogYW55IHtcbiAgdHJ5IHtcbiAgICByZXR1cm4gcmF3ID8gSlNPTi5wYXJzZShyYXcpIDogbnVsbDtcbiAgfSBjYXRjaCB7XG4gICAgcmV0dXJuIG51bGw7XG4gIH1cbn1cblxuZnVuY3Rpb24gcmVmdXNhbE9mKGJvZHk6IGFueSk6IHN0cmluZyB8IG51bGwge1xuICBpZiAoIWJvZHkgfHwgdHlwZW9mIGJvZHkgIT09IFwib2JqZWN0XCIpIHJldHVybiBudWxsO1xuICBpZiAoYm9keS5zdWNjZXNzID09PSBmYWxzZSB8fCBib2R5LnN0YXR1cyA9PT0gZmFsc2UgfHwgYm9keS5vayA9PT0gZmFsc2UpIHtcbiAgICByZXR1cm4gc2FmZURlc2NyaXB0aW9uKGJvZHksIFwicHJvdmlkZXJfcmVqZWN0ZWRcIikgfHwgXCJwcm92aWRlcl9yZWplY3RlZFwiO1xuICB9XG4gIGlmIChib2R5LmVycm9yIHx8IChBcnJheS5pc0FycmF5KGJvZHkuZXJyb3JzKSAmJiBib2R5LmVycm9ycy5sZW5ndGggPiAwKSkge1xuICAgIHJldHVybiBzYWZlRGVzY3JpcHRpb24oYm9keSwgXCJwcm92aWRlcl9yZWplY3RlZFwiKSB8fCBcInByb3ZpZGVyX3JlamVjdGVkXCI7XG4gIH1cbiAgcmV0dXJuIG51bGw7XG59XG5cbmZ1bmN0aW9uIGZpcnN0U3RyaW5nKC4uLnZhbHVlczogdW5rbm93bltdKTogc3RyaW5nIHwgbnVsbCB7XG4gIGZvciAoY29uc3QgdmFsdWUgb2YgdmFsdWVzKSB7XG4gICAgaWYgKHR5cGVvZiB2YWx1ZSA9PT0gXCJzdHJpbmdcIiB8fCB0eXBlb2YgdmFsdWUgPT09IFwibnVtYmVyXCIpIHtcbiAgICAgIGNvbnN0IHRleHQgPSBTdHJpbmcodmFsdWUpLnRyaW0oKTtcbiAgICAgIGlmICh0ZXh0KSByZXR1cm4gdGV4dDtcbiAgICB9XG4gIH1cbiAgcmV0dXJuIG51bGw7XG59XG5cbmZ1bmN0aW9uIHNhZmVEZXNjcmlwdGlvbihib2R5OiBhbnksIF9yYXc6IHN0cmluZyk6IHN0cmluZyB7XG4gIC8vIFByb3ZpZGVyIG1lc3NhZ2VzIGNhbiBlY2hvIGEgcmVjaXBpZW50IG9yIG1lc3NhZ2UgYm9keS4gT25seSByZXR1cm4gYVxuICAvLyBzaG9ydCBtYWNoaW5lIGNvZGU7IG5ldmVyIHJlbGF5IGEgcG9zc2libGUgcGhvbmUgbnVtYmVyIG9yIE9UUCB0byBsb2dzLlxuICByZXR1cm4gZmlyc3RTdHJpbmcoYm9keT8uZXJyb3JDb2RlLCBib2R5Py5jb2RlKSA/PyBcInByb3ZpZGVyX2Vycm9yXCI7XG59XG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEsK0VBQStFO0FBQy9FLHFEQUFxRDtBQUlyRCxNQUFNLFdBQVc7QUFFakIsT0FBTyxlQUFlLFFBQ3BCLE1BQWMsRUFDZCxTQUFpQixFQUNqQixPQUFtQixFQUNuQixZQUEwQixLQUFLO0VBRS9CLElBQUksQ0FBQyxPQUFPLElBQUksTUFBTSxDQUFDLFVBQVUsSUFBSSxJQUFJO0lBQ3ZDLE9BQU87TUFBRSxJQUFJO01BQU8sT0FBTztJQUE4QjtFQUMzRDtFQUVBLE1BQU0sY0FBYyxJQUFJLGNBQWMsTUFBTSxDQUFDLEdBQUcsT0FBTyxDQUFDLEVBQUUsV0FBVztFQUNyRSxNQUFNLFFBQVEsS0FBSyxPQUFPLFlBQVksSUFBSTtFQUMxQyxNQUFNLE9BQU87SUFDWCxVQUFVO01BQ1I7UUFDRSxNQUFNLFFBQVEsSUFBSTtRQUNsQixTQUFTO1VBQUMsUUFBUSxFQUFFO1NBQUM7UUFDckIsR0FBSSxRQUFRLE1BQU0sR0FBRztVQUFFLFFBQVEsUUFBUSxNQUFNO1FBQUMsSUFBSSxDQUFDLENBQUM7TUFDdEQ7S0FDRDtFQUNIO0VBRUEsSUFBSTtFQUNKLElBQUk7SUFDRixXQUFXLE1BQU0sVUFBVSxVQUFVO01BQ25DLFFBQVE7TUFDUixTQUFTO1FBQ1AsZUFBZSxDQUFDLE1BQU0sRUFBRSxPQUFPO1FBQy9CLGdCQUFnQjtRQUNoQixRQUFRO01BQ1Y7TUFDQSxNQUFNLEtBQUssU0FBUyxDQUFDO0lBQ3ZCO0VBQ0YsRUFBRSxPQUFPLE9BQU87SUFDZCxPQUFPO01BQ0wsSUFBSTtNQUNKLE9BQU8saUJBQWlCLFFBQVEsTUFBTSxPQUFPLEdBQUcsT0FBTztJQUN6RDtFQUNGO0VBRUEsTUFBTSxNQUFNLE1BQU0sU0FBUyxJQUFJO0VBQy9CLE1BQU0sU0FBUyxVQUFVO0VBQ3pCLElBQUksQ0FBQyxTQUFTLEVBQUUsRUFBRTtJQUNoQixPQUFPO01BQ0wsSUFBSTtNQUNKLE9BQU8sQ0FBQyxRQUFRLEVBQUUsU0FBUyxNQUFNLENBQUMsRUFBRSxFQUFFLGdCQUFnQixRQUFRLE1BQU07SUFDdEU7RUFDRjtFQUVBLE1BQU0sVUFBVSxVQUFVO0VBQzFCLElBQUksU0FBUyxPQUFPO0lBQUUsSUFBSTtJQUFPLE9BQU8sQ0FBQyxpQkFBaUIsRUFBRSxTQUFTO0VBQUM7RUFFdEUsTUFBTSxZQUFZLFlBQ2hCLFFBQVEsTUFBTSxTQUFTLENBQUMsRUFBRSxFQUMxQixRQUFRLFNBQVMsQ0FBQyxFQUFFLEVBQ3BCLFFBQVEsTUFBTSxZQUNkLFFBQVEsWUFDUixRQUFRLFdBQ1IsUUFBUTtFQUVWLE9BQU87SUFBRSxJQUFJO0lBQU0sR0FBSSxZQUFZO01BQUU7SUFBVSxJQUFJLENBQUMsQ0FBQztFQUFFO0FBQ3pEO0FBRUEsU0FBUyxVQUFVLEdBQVc7RUFDNUIsSUFBSTtJQUNGLE9BQU8sTUFBTSxLQUFLLEtBQUssQ0FBQyxPQUFPO0VBQ2pDLEVBQUUsT0FBTTtJQUNOLE9BQU87RUFDVDtBQUNGO0FBRUEsU0FBUyxVQUFVLElBQVM7RUFDMUIsSUFBSSxDQUFDLFFBQVEsT0FBTyxTQUFTLFVBQVUsT0FBTztFQUM5QyxJQUFJLEtBQUssT0FBTyxLQUFLLFNBQVMsS0FBSyxNQUFNLEtBQUssU0FBUyxLQUFLLEVBQUUsS0FBSyxPQUFPO0lBQ3hFLE9BQU8sZ0JBQWdCLE1BQU0sd0JBQXdCO0VBQ3ZEO0VBQ0EsSUFBSSxLQUFLLEtBQUssSUFBSyxNQUFNLE9BQU8sQ0FBQyxLQUFLLE1BQU0sS0FBSyxLQUFLLE1BQU0sQ0FBQyxNQUFNLEdBQUcsR0FBSTtJQUN4RSxPQUFPLGdCQUFnQixNQUFNLHdCQUF3QjtFQUN2RDtFQUNBLE9BQU87QUFDVDtBQUVBLFNBQVMsWUFBWSxHQUFHLE1BQWlCO0VBQ3ZDLEtBQUssTUFBTSxTQUFTLE9BQVE7SUFDMUIsSUFBSSxPQUFPLFVBQVUsWUFBWSxPQUFPLFVBQVUsVUFBVTtNQUMxRCxNQUFNLE9BQU8sT0FBTyxPQUFPLElBQUk7TUFDL0IsSUFBSSxNQUFNLE9BQU87SUFDbkI7RUFDRjtFQUNBLE9BQU87QUFDVDtBQUVBLFNBQVMsZ0JBQWdCLElBQVMsRUFBRSxJQUFZO0VBQzlDLHdFQUF3RTtFQUN4RSwwRUFBMEU7RUFDMUUsT0FBTyxZQUFZLE1BQU0sV0FBVyxNQUFNLFNBQVM7QUFDckQifQ==
// denoCacheMetadata=13481385516607372200,316511949234499831