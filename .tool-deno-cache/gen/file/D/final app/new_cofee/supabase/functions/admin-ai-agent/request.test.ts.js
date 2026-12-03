import { assertEquals, assertMatch } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { handleAdminAgentRequest } from "./request.ts";
Deno.test("admin request boundary correlates malformed JSON without logging its body", async ()=>{
  const response = await handleAdminAgentRequest(new Request("https://example.test/admin-ai-agent", {
    method: "POST",
    headers: {
      "content-type": "application/json"
    },
    body: "not-json-private-marker"
  }), async ()=>{
    throw new Error("malformed request must not reach the agent");
  });
  assertEquals(response.status, 400);
  const body = await response.json();
  assertEquals(body.errorCode, "invalid_json");
  assertMatch(body.correlationId, /^[0-9a-f-]{36}$/i);
  assertEquals(response.headers.get("X-Correlation-ID"), body.correlationId);
});
Deno.test("admin request boundary correlates valid requests into the agent pipeline", async ()=>{
  let passedCorrelationId;
  const response = await handleAdminAgentRequest(new Request("https://example.test/admin-ai-agent", {
    method: "POST",
    headers: {
      "content-type": "application/json"
    },
    body: JSON.stringify({
      messages: [
        {
          role: "user",
          content: "read-only"
        }
      ]
    })
  }), async (request, _deps, correlationId)=>{
    passedCorrelationId = correlationId;
    const requestBody = await request.json();
    assertEquals(requestBody.assistantMode, "admin_agent");
    return new Response(JSON.stringify({
      ok: true
    }), {
      status: 200
    });
  });
  assertEquals(response.status, 200);
  assertMatch(passedCorrelationId ?? "", /^[0-9a-f-]{36}$/i);
  assertEquals(response.headers.get("X-Correlation-ID"), passedCorrelationId);
});
Deno.test("admin request boundary gives unsupported methods a safe correlated code", async ()=>{
  const response = await handleAdminAgentRequest(new Request("https://example.test/admin-ai-agent", {
    method: "PUT"
  }), async ()=>{
    throw new Error("unsupported method must not reach the agent");
  });
  assertEquals(response.status, 405);
  const body = await response.json();
  assertEquals(body.errorCode, "method_not_allowed");
  assertEquals(response.headers.get("X-Correlation-ID"), body.correlationId);
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9hZG1pbi1haS1hZ2VudC9yZXF1ZXN0LnRlc3QudHMiXSwic291cmNlc0NvbnRlbnQiOlsiaW1wb3J0IHtcbiAgYXNzZXJ0RXF1YWxzLFxuICBhc3NlcnRNYXRjaCxcbn0gZnJvbSBcImh0dHBzOi8vZGVuby5sYW5kL3N0ZEAwLjIyNC4wL2Fzc2VydC9tb2QudHNcIjtcbmltcG9ydCB7IGhhbmRsZUFkbWluQWdlbnRSZXF1ZXN0IH0gZnJvbSBcIi4vcmVxdWVzdC50c1wiO1xuXG5EZW5vLnRlc3QoXCJhZG1pbiByZXF1ZXN0IGJvdW5kYXJ5IGNvcnJlbGF0ZXMgbWFsZm9ybWVkIEpTT04gd2l0aG91dCBsb2dnaW5nIGl0cyBib2R5XCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVBZG1pbkFnZW50UmVxdWVzdChcbiAgICBuZXcgUmVxdWVzdChcImh0dHBzOi8vZXhhbXBsZS50ZXN0L2FkbWluLWFpLWFnZW50XCIsIHtcbiAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICBoZWFkZXJzOiB7IFwiY29udGVudC10eXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiIH0sXG4gICAgICBib2R5OiBcIm5vdC1qc29uLXByaXZhdGUtbWFya2VyXCIsXG4gICAgfSksXG4gICAgYXN5bmMgKCkgPT4ge1xuICAgICAgdGhyb3cgbmV3IEVycm9yKFwibWFsZm9ybWVkIHJlcXVlc3QgbXVzdCBub3QgcmVhY2ggdGhlIGFnZW50XCIpO1xuICAgIH0sXG4gICk7XG5cbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNDAwKTtcbiAgY29uc3QgYm9keSA9IGF3YWl0IHJlc3BvbnNlLmpzb24oKTtcbiAgYXNzZXJ0RXF1YWxzKGJvZHkuZXJyb3JDb2RlLCBcImludmFsaWRfanNvblwiKTtcbiAgYXNzZXJ0TWF0Y2goYm9keS5jb3JyZWxhdGlvbklkLCAvXlswLTlhLWYtXXszNn0kL2kpO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2UuaGVhZGVycy5nZXQoXCJYLUNvcnJlbGF0aW9uLUlEXCIpLCBib2R5LmNvcnJlbGF0aW9uSWQpO1xufSk7XG5cbkRlbm8udGVzdChcImFkbWluIHJlcXVlc3QgYm91bmRhcnkgY29ycmVsYXRlcyB2YWxpZCByZXF1ZXN0cyBpbnRvIHRoZSBhZ2VudCBwaXBlbGluZVwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBwYXNzZWRDb3JyZWxhdGlvbklkOiBzdHJpbmcgfCB1bmRlZmluZWQ7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlQWRtaW5BZ2VudFJlcXVlc3QoXG4gICAgbmV3IFJlcXVlc3QoXCJodHRwczovL2V4YW1wbGUudGVzdC9hZG1pbi1haS1hZ2VudFwiLCB7XG4gICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgaGVhZGVyczogeyBcImNvbnRlbnQtdHlwZVwiOiBcImFwcGxpY2F0aW9uL2pzb25cIiB9LFxuICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICBtZXNzYWdlczogW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwicmVhZC1vbmx5XCIgfV0sXG4gICAgICB9KSxcbiAgICB9KSxcbiAgICBhc3luYyAocmVxdWVzdCwgX2RlcHMsIGNvcnJlbGF0aW9uSWQpID0+IHtcbiAgICAgIHBhc3NlZENvcnJlbGF0aW9uSWQgPSBjb3JyZWxhdGlvbklkO1xuICAgICAgY29uc3QgcmVxdWVzdEJvZHkgPSBhd2FpdCByZXF1ZXN0Lmpzb24oKTtcbiAgICAgIGFzc2VydEVxdWFscyhyZXF1ZXN0Qm9keS5hc3Npc3RhbnRNb2RlLCBcImFkbWluX2FnZW50XCIpO1xuICAgICAgcmV0dXJuIG5ldyBSZXNwb25zZShKU09OLnN0cmluZ2lmeSh7IG9rOiB0cnVlIH0pLCB7IHN0YXR1czogMjAwIH0pO1xuICAgIH0sXG4gICk7XG5cbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgMjAwKTtcbiAgYXNzZXJ0TWF0Y2gocGFzc2VkQ29ycmVsYXRpb25JZCA/PyBcIlwiLCAvXlswLTlhLWYtXXszNn0kL2kpO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2UuaGVhZGVycy5nZXQoXCJYLUNvcnJlbGF0aW9uLUlEXCIpLCBwYXNzZWRDb3JyZWxhdGlvbklkKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhZG1pbiByZXF1ZXN0IGJvdW5kYXJ5IGdpdmVzIHVuc3VwcG9ydGVkIG1ldGhvZHMgYSBzYWZlIGNvcnJlbGF0ZWQgY29kZVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlQWRtaW5BZ2VudFJlcXVlc3QoXG4gICAgbmV3IFJlcXVlc3QoXCJodHRwczovL2V4YW1wbGUudGVzdC9hZG1pbi1haS1hZ2VudFwiLCB7IG1ldGhvZDogXCJQVVRcIiB9KSxcbiAgICBhc3luYyAoKSA9PiB7XG4gICAgICB0aHJvdyBuZXcgRXJyb3IoXCJ1bnN1cHBvcnRlZCBtZXRob2QgbXVzdCBub3QgcmVhY2ggdGhlIGFnZW50XCIpO1xuICAgIH0sXG4gICk7XG5cbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNDA1KTtcbiAgY29uc3QgYm9keSA9IGF3YWl0IHJlc3BvbnNlLmpzb24oKTtcbiAgYXNzZXJ0RXF1YWxzKGJvZHkuZXJyb3JDb2RlLCBcIm1ldGhvZF9ub3RfYWxsb3dlZFwiKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLmhlYWRlcnMuZ2V0KFwiWC1Db3JyZWxhdGlvbi1JRFwiKSwgYm9keS5jb3JyZWxhdGlvbklkKTtcbn0pO1xuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLFNBQ0UsWUFBWSxFQUNaLFdBQVcsUUFDTiw4Q0FBOEM7QUFDckQsU0FBUyx1QkFBdUIsUUFBUSxlQUFlO0FBRXZELEtBQUssSUFBSSxDQUFDLDZFQUE2RTtFQUNyRixNQUFNLFdBQVcsTUFBTSx3QkFDckIsSUFBSSxRQUFRLHVDQUF1QztJQUNqRCxRQUFRO0lBQ1IsU0FBUztNQUFFLGdCQUFnQjtJQUFtQjtJQUM5QyxNQUFNO0VBQ1IsSUFDQTtJQUNFLE1BQU0sSUFBSSxNQUFNO0VBQ2xCO0VBR0YsYUFBYSxTQUFTLE1BQU0sRUFBRTtFQUM5QixNQUFNLE9BQU8sTUFBTSxTQUFTLElBQUk7RUFDaEMsYUFBYSxLQUFLLFNBQVMsRUFBRTtFQUM3QixZQUFZLEtBQUssYUFBYSxFQUFFO0VBQ2hDLGFBQWEsU0FBUyxPQUFPLENBQUMsR0FBRyxDQUFDLHFCQUFxQixLQUFLLGFBQWE7QUFDM0U7QUFFQSxLQUFLLElBQUksQ0FBQyw0RUFBNEU7RUFDcEYsSUFBSTtFQUNKLE1BQU0sV0FBVyxNQUFNLHdCQUNyQixJQUFJLFFBQVEsdUNBQXVDO0lBQ2pELFFBQVE7SUFDUixTQUFTO01BQUUsZ0JBQWdCO0lBQW1CO0lBQzlDLE1BQU0sS0FBSyxTQUFTLENBQUM7TUFDbkIsVUFBVTtRQUFDO1VBQUUsTUFBTTtVQUFRLFNBQVM7UUFBWTtPQUFFO0lBQ3BEO0VBQ0YsSUFDQSxPQUFPLFNBQVMsT0FBTztJQUNyQixzQkFBc0I7SUFDdEIsTUFBTSxjQUFjLE1BQU0sUUFBUSxJQUFJO0lBQ3RDLGFBQWEsWUFBWSxhQUFhLEVBQUU7SUFDeEMsT0FBTyxJQUFJLFNBQVMsS0FBSyxTQUFTLENBQUM7TUFBRSxJQUFJO0lBQUssSUFBSTtNQUFFLFFBQVE7SUFBSTtFQUNsRTtFQUdGLGFBQWEsU0FBUyxNQUFNLEVBQUU7RUFDOUIsWUFBWSx1QkFBdUIsSUFBSTtFQUN2QyxhQUFhLFNBQVMsT0FBTyxDQUFDLEdBQUcsQ0FBQyxxQkFBcUI7QUFDekQ7QUFFQSxLQUFLLElBQUksQ0FBQywyRUFBMkU7RUFDbkYsTUFBTSxXQUFXLE1BQU0sd0JBQ3JCLElBQUksUUFBUSx1Q0FBdUM7SUFBRSxRQUFRO0VBQU0sSUFDbkU7SUFDRSxNQUFNLElBQUksTUFBTTtFQUNsQjtFQUdGLGFBQWEsU0FBUyxNQUFNLEVBQUU7RUFDOUIsTUFBTSxPQUFPLE1BQU0sU0FBUyxJQUFJO0VBQ2hDLGFBQWEsS0FBSyxTQUFTLEVBQUU7RUFDN0IsYUFBYSxTQUFTLE9BQU8sQ0FBQyxHQUFHLENBQUMscUJBQXFCLEtBQUssYUFBYTtBQUMzRSJ9
// denoCacheMetadata=9355848257429141061,9299513632955435278