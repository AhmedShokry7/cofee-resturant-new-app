// supabase/functions/rate-limit/index.test.ts
import { assertEquals } from "jsr:@std/assert";
import { handleRequest, getLimit } from "./index.ts";
function createDeps(overrides) {
  const calls = overrides.calls ?? [];
  const store = {
    from: ()=>{
      throw new Error('rate limit must not run a per-request cleanup query');
    },
    rpc: async (name, args)=>{
      calls.push({
        userId: args.p_user_id,
        endpoint: args.p_endpoint
      });
      if (overrides.rpcError) return {
        data: null,
        error: overrides.rpcError
      };
      return {
        data: overrides.rpcResult ?? [
          {
            allowed: true,
            remaining: 9,
            reset_at: "2026-01-01T00:00:00Z"
          }
        ],
        error: null
      };
    }
  };
  return {
    deps: {
      store,
      caller: async ()=>overrides.caller === undefined ? "user-1" : overrides.caller,
      now: ()=>"2026-01-01T00:00:00Z"
    },
    calls
  };
}
function createRequest(body) {
  return new Request("https://example.com/rate-limit", {
    method: "POST",
    headers: {
      "Content-Type": "application/json"
    },
    body: JSON.stringify(body)
  });
}
Deno.test("1. a non POST request is rejected", async ()=>{
  const req = new Request("https://example.com/rate-limit", {
    method: "GET"
  });
  const { deps } = createDeps({});
  const res = await handleRequest(req, deps);
  assertEquals(res.status, 405);
});
Deno.test("2. an invalid body is rejected", async ()=>{
  const req = new Request("https://example.com/rate-limit", {
    method: "POST",
    headers: {
      "Content-Type": "application/json"
    },
    body: "not json"
  });
  const { deps } = createDeps({});
  const res = await handleRequest(req, deps);
  assertEquals(res.status, 400);
});
Deno.test("3. the bucket is the caller, never the user id in the body", async ()=>{
  const { deps, calls } = createDeps({
    caller: "verified-user"
  });
  const res = await handleRequest(createRequest({
    user_id: "someone-else",
    endpoint: "place_order"
  }), deps);
  assertEquals(res.status, 200);
  assertEquals(calls.length, 1);
  assertEquals(calls[0].userId, "verified-user");
});
Deno.test("4. a request without a resolvable caller is refused", async ()=>{
  const { deps, calls } = createDeps({
    caller: null
  });
  const res = await handleRequest(createRequest({
    user_id: "someone-else",
    endpoint: "place_order"
  }), deps);
  assertEquals(res.status, 401);
  assertEquals(calls.length, 0, "no counter may be touched for an unknown caller");
});
Deno.test("5. an exhausted quota answers 429", async ()=>{
  const { deps } = createDeps({
    rpcResult: [
      {
        allowed: false,
        remaining: 0,
        reset_at: "2026-01-01T00:00:00Z"
      }
    ]
  });
  const res = await handleRequest(createRequest({
    endpoint: "place_order"
  }), deps);
  assertEquals(res.status, 429);
  const body = await res.json();
  assertEquals(body.allowed, undefined);
  assertEquals(body.error, "Too many requests");
});
Deno.test("6. a broken counter fails open so the app stays usable", async ()=>{
  const { deps } = createDeps({
    rpcError: {
      message: "down"
    }
  });
  const res = await handleRequest(createRequest({
    endpoint: "search"
  }), deps);
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(body.allowed, true);
});
Deno.test("7. the limit per endpoint is the documented one", ()=>{
  assertEquals(getLimit("place_order"), 10);
  assertEquals(getLimit("replace_cart"), 60);
  assertEquals(getLimit("search"), 120);
  assertEquals(getLimit("something-else"), 60);
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9yYXRlLWxpbWl0L2luZGV4LnRlc3QudHMiXSwic291cmNlc0NvbnRlbnQiOlsiLy8gc3VwYWJhc2UvZnVuY3Rpb25zL3JhdGUtbGltaXQvaW5kZXgudGVzdC50c1xyXG5pbXBvcnQgeyBhc3NlcnRFcXVhbHMsIGFzc2VydCB9IGZyb20gXCJqc3I6QHN0ZC9hc3NlcnRcIjtcclxuaW1wb3J0IHsgaGFuZGxlUmVxdWVzdCwgZ2V0TGltaXQgfSBmcm9tIFwiLi9pbmRleC50c1wiO1xyXG5cclxuZnVuY3Rpb24gY3JlYXRlRGVwcyhvdmVycmlkZXM6IHtcclxuICBjYWxsZXI/OiBzdHJpbmcgfCBudWxsO1xyXG4gIHJwY1Jlc3VsdD86IGFueTtcclxuICBycGNFcnJvcj86IGFueTtcclxuICBjYWxscz86IHsgdXNlcklkOiBzdHJpbmc7IGVuZHBvaW50OiBzdHJpbmcgfVtdO1xyXG59KSB7XHJcbiAgY29uc3QgY2FsbHMgPSBvdmVycmlkZXMuY2FsbHMgPz8gW107XHJcblxyXG4gIGNvbnN0IHN0b3JlID0ge1xyXG4gICAgZnJvbTogKCkgPT4geyB0aHJvdyBuZXcgRXJyb3IoJ3JhdGUgbGltaXQgbXVzdCBub3QgcnVuIGEgcGVyLXJlcXVlc3QgY2xlYW51cCBxdWVyeScpOyB9LFxyXG4gICAgcnBjOiBhc3luYyAobmFtZTogc3RyaW5nLCBhcmdzOiBhbnkpID0+IHtcclxuICAgICAgY2FsbHMucHVzaCh7IHVzZXJJZDogYXJncy5wX3VzZXJfaWQsIGVuZHBvaW50OiBhcmdzLnBfZW5kcG9pbnQgfSk7XHJcbiAgICAgIGlmIChvdmVycmlkZXMucnBjRXJyb3IpIHJldHVybiB7IGRhdGE6IG51bGwsIGVycm9yOiBvdmVycmlkZXMucnBjRXJyb3IgfTtcclxuICAgICAgcmV0dXJuIHtcclxuICAgICAgICBkYXRhOiBvdmVycmlkZXMucnBjUmVzdWx0ID8/IFtcclxuICAgICAgICAgIHsgYWxsb3dlZDogdHJ1ZSwgcmVtYWluaW5nOiA5LCByZXNldF9hdDogXCIyMDI2LTAxLTAxVDAwOjAwOjAwWlwiIH0sXHJcbiAgICAgICAgXSxcclxuICAgICAgICBlcnJvcjogbnVsbCxcclxuICAgICAgfTtcclxuICAgIH0sXHJcbiAgfTtcclxuXHJcbiAgcmV0dXJuIHtcclxuICAgIGRlcHM6IHtcclxuICAgICAgc3RvcmUsXHJcbiAgICAgIGNhbGxlcjogYXN5bmMgKCkgPT4gKG92ZXJyaWRlcy5jYWxsZXIgPT09IHVuZGVmaW5lZCA/IFwidXNlci0xXCIgOiBvdmVycmlkZXMuY2FsbGVyKSxcclxuICAgICAgbm93OiAoKSA9PiBcIjIwMjYtMDEtMDFUMDA6MDA6MDBaXCIsXHJcbiAgICB9LFxyXG4gICAgY2FsbHMsXHJcbiAgfTtcclxufVxyXG5cclxuZnVuY3Rpb24gY3JlYXRlUmVxdWVzdChib2R5OiBhbnkpOiBSZXF1ZXN0IHtcclxuICByZXR1cm4gbmV3IFJlcXVlc3QoXCJodHRwczovL2V4YW1wbGUuY29tL3JhdGUtbGltaXRcIiwge1xyXG4gICAgbWV0aG9kOiBcIlBPU1RcIixcclxuICAgIGhlYWRlcnM6IHsgXCJDb250ZW50LVR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIgfSxcclxuICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KGJvZHkpLFxyXG4gIH0pO1xyXG59XHJcblxyXG5EZW5vLnRlc3QoXCIxLiBhIG5vbiBQT1NUIHJlcXVlc3QgaXMgcmVqZWN0ZWRcIiwgYXN5bmMgKCkgPT4ge1xyXG4gIGNvbnN0IHJlcSA9IG5ldyBSZXF1ZXN0KFwiaHR0cHM6Ly9leGFtcGxlLmNvbS9yYXRlLWxpbWl0XCIsIHsgbWV0aG9kOiBcIkdFVFwiIH0pO1xyXG4gIGNvbnN0IHsgZGVwcyB9ID0gY3JlYXRlRGVwcyh7fSk7XHJcbiAgY29uc3QgcmVzID0gYXdhaXQgaGFuZGxlUmVxdWVzdChyZXEsIGRlcHMgYXMgYW55KTtcclxuICBhc3NlcnRFcXVhbHMocmVzLnN0YXR1cywgNDA1KTtcclxufSk7XHJcblxyXG5EZW5vLnRlc3QoXCIyLiBhbiBpbnZhbGlkIGJvZHkgaXMgcmVqZWN0ZWRcIiwgYXN5bmMgKCkgPT4ge1xyXG4gIGNvbnN0IHJlcSA9IG5ldyBSZXF1ZXN0KFwiaHR0cHM6Ly9leGFtcGxlLmNvbS9yYXRlLWxpbWl0XCIsIHtcclxuICAgIG1ldGhvZDogXCJQT1NUXCIsXHJcbiAgICBoZWFkZXJzOiB7IFwiQ29udGVudC1UeXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiIH0sXHJcbiAgICBib2R5OiBcIm5vdCBqc29uXCIsXHJcbiAgfSk7XHJcbiAgY29uc3QgeyBkZXBzIH0gPSBjcmVhdGVEZXBzKHt9KTtcclxuICBjb25zdCByZXMgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KHJlcSwgZGVwcyBhcyBhbnkpO1xyXG4gIGFzc2VydEVxdWFscyhyZXMuc3RhdHVzLCA0MDApO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcIjMuIHRoZSBidWNrZXQgaXMgdGhlIGNhbGxlciwgbmV2ZXIgdGhlIHVzZXIgaWQgaW4gdGhlIGJvZHlcIiwgYXN5bmMgKCkgPT4ge1xyXG4gIGNvbnN0IHsgZGVwcywgY2FsbHMgfSA9IGNyZWF0ZURlcHMoeyBjYWxsZXI6IFwidmVyaWZpZWQtdXNlclwiIH0pO1xyXG4gIGNvbnN0IHJlcyA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXHJcbiAgICBjcmVhdGVSZXF1ZXN0KHsgdXNlcl9pZDogXCJzb21lb25lLWVsc2VcIiwgZW5kcG9pbnQ6IFwicGxhY2Vfb3JkZXJcIiB9KSxcclxuICAgIGRlcHMgYXMgYW55LFxyXG4gICk7XHJcbiAgYXNzZXJ0RXF1YWxzKHJlcy5zdGF0dXMsIDIwMCk7XHJcbiAgYXNzZXJ0RXF1YWxzKGNhbGxzLmxlbmd0aCwgMSk7XHJcbiAgYXNzZXJ0RXF1YWxzKGNhbGxzWzBdLnVzZXJJZCwgXCJ2ZXJpZmllZC11c2VyXCIpO1xyXG59KTtcclxuXHJcbkRlbm8udGVzdChcIjQuIGEgcmVxdWVzdCB3aXRob3V0IGEgcmVzb2x2YWJsZSBjYWxsZXIgaXMgcmVmdXNlZFwiLCBhc3luYyAoKSA9PiB7XHJcbiAgY29uc3QgeyBkZXBzLCBjYWxscyB9ID0gY3JlYXRlRGVwcyh7IGNhbGxlcjogbnVsbCB9KTtcclxuICBjb25zdCByZXMgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxyXG4gICAgY3JlYXRlUmVxdWVzdCh7IHVzZXJfaWQ6IFwic29tZW9uZS1lbHNlXCIsIGVuZHBvaW50OiBcInBsYWNlX29yZGVyXCIgfSksXHJcbiAgICBkZXBzIGFzIGFueSxcclxuICApO1xyXG4gIGFzc2VydEVxdWFscyhyZXMuc3RhdHVzLCA0MDEpO1xyXG4gIGFzc2VydEVxdWFscyhjYWxscy5sZW5ndGgsIDAsIFwibm8gY291bnRlciBtYXkgYmUgdG91Y2hlZCBmb3IgYW4gdW5rbm93biBjYWxsZXJcIik7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwiNS4gYW4gZXhoYXVzdGVkIHF1b3RhIGFuc3dlcnMgNDI5XCIsIGFzeW5jICgpID0+IHtcclxuICBjb25zdCB7IGRlcHMgfSA9IGNyZWF0ZURlcHMoe1xyXG4gICAgcnBjUmVzdWx0OiBbeyBhbGxvd2VkOiBmYWxzZSwgcmVtYWluaW5nOiAwLCByZXNldF9hdDogXCIyMDI2LTAxLTAxVDAwOjAwOjAwWlwiIH1dLFxyXG4gIH0pO1xyXG4gIGNvbnN0IHJlcyA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXHJcbiAgICBjcmVhdGVSZXF1ZXN0KHsgZW5kcG9pbnQ6IFwicGxhY2Vfb3JkZXJcIiB9KSxcclxuICAgIGRlcHMgYXMgYW55LFxyXG4gICk7XHJcbiAgYXNzZXJ0RXF1YWxzKHJlcy5zdGF0dXMsIDQyOSk7XHJcbiAgY29uc3QgYm9keSA9IGF3YWl0IHJlcy5qc29uKCk7XHJcbiAgYXNzZXJ0RXF1YWxzKGJvZHkuYWxsb3dlZCwgdW5kZWZpbmVkKTtcclxuICBhc3NlcnRFcXVhbHMoYm9keS5lcnJvciwgXCJUb28gbWFueSByZXF1ZXN0c1wiKTtcclxufSk7XHJcblxyXG5EZW5vLnRlc3QoXCI2LiBhIGJyb2tlbiBjb3VudGVyIGZhaWxzIG9wZW4gc28gdGhlIGFwcCBzdGF5cyB1c2FibGVcIiwgYXN5bmMgKCkgPT4ge1xyXG4gIGNvbnN0IHsgZGVwcyB9ID0gY3JlYXRlRGVwcyh7IHJwY0Vycm9yOiB7IG1lc3NhZ2U6IFwiZG93blwiIH0gfSk7XHJcbiAgY29uc3QgcmVzID0gYXdhaXQgaGFuZGxlUmVxdWVzdChcclxuICAgIGNyZWF0ZVJlcXVlc3QoeyBlbmRwb2ludDogXCJzZWFyY2hcIiB9KSxcclxuICAgIGRlcHMgYXMgYW55LFxyXG4gICk7XHJcbiAgYXNzZXJ0RXF1YWxzKHJlcy5zdGF0dXMsIDIwMCk7XHJcbiAgY29uc3QgYm9keSA9IGF3YWl0IHJlcy5qc29uKCk7XHJcbiAgYXNzZXJ0RXF1YWxzKGJvZHkuYWxsb3dlZCwgdHJ1ZSk7XHJcbn0pO1xyXG5cclxuRGVuby50ZXN0KFwiNy4gdGhlIGxpbWl0IHBlciBlbmRwb2ludCBpcyB0aGUgZG9jdW1lbnRlZCBvbmVcIiwgKCkgPT4ge1xyXG4gIGFzc2VydEVxdWFscyhnZXRMaW1pdChcInBsYWNlX29yZGVyXCIpLCAxMCk7XHJcbiAgYXNzZXJ0RXF1YWxzKGdldExpbWl0KFwicmVwbGFjZV9jYXJ0XCIpLCA2MCk7XHJcbiAgYXNzZXJ0RXF1YWxzKGdldExpbWl0KFwic2VhcmNoXCIpLCAxMjApO1xyXG4gIGFzc2VydEVxdWFscyhnZXRMaW1pdChcInNvbWV0aGluZy1lbHNlXCIpLCA2MCk7XHJcbn0pO1xyXG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEsOENBQThDO0FBQzlDLFNBQVMsWUFBWSxRQUFnQixrQkFBa0I7QUFDdkQsU0FBUyxhQUFhLEVBQUUsUUFBUSxRQUFRLGFBQWE7QUFFckQsU0FBUyxXQUFXLFNBS25CO0VBQ0MsTUFBTSxRQUFRLFVBQVUsS0FBSyxJQUFJLEVBQUU7RUFFbkMsTUFBTSxRQUFRO0lBQ1osTUFBTTtNQUFRLE1BQU0sSUFBSSxNQUFNO0lBQXdEO0lBQ3RGLEtBQUssT0FBTyxNQUFjO01BQ3hCLE1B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
// denoCacheMetadata=1927314230195945274,3434102069537714527