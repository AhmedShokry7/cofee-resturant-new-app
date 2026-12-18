import { handleRequest } from "./index.ts";
function assertEquals(actual, expected) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(`Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
  }
}
async function withEnv(fn) {
  const previous = new Map();
  for (const [key, value] of Object.entries({
    SUPABASE_URL: "https://webzzasosevzymftgszn.supabase.co",
    SUPABASE_PUBLISHABLE_KEY: "public-test-key",
    SUPABASE_SECRET_KEYS: JSON.stringify({
      default: "server-test-key"
    })
  })){
    previous.set(key, Deno.env.get(key));
    Deno.env.set(key, value);
  }
  try {
    return await fn();
  } finally{
    for (const [key, value] of previous){
      if (value === undefined) Deno.env.delete(key);
      else Deno.env.set(key, value);
    }
  }
}
const orderId = "123e4567-e89b-42d3-a456-426614174000";
const userId = "123e4567-e89b-42d3-a456-426614174001";
Deno.test("fails closed outside the explicitly authorized TEST project", async ()=>{
  await withEnv(async ()=>{
    Deno.env.set("SUPABASE_URL", "https://example.supabase.co");
    let requests = 0;
    const response = await handleRequest(new Request("https://function.test", {
      method: "POST",
      body: JSON.stringify({
        order_id: orderId
      })
    }), ()=>{
      requests++;
      return Promise.resolve(new Response());
    });
    assertEquals(response.status, 403);
    assertEquals(requests, 0);
  });
});
Deno.test("requires an authenticated session and rejects client payment fields", async ()=>{
  await withEnv(async ()=>{
    const fetcher = ()=>Promise.resolve(new Response());
    const missing = await handleRequest(new Request("https://function.test", {
      method: "POST",
      body: JSON.stringify({
        order_id: orderId
      })
    }), fetcher);
    assertEquals(missing.status, 401);
    const forged = await handleRequest(new Request("https://function.test", {
      method: "POST",
      headers: {
        authorization: "Bearer real-session-token"
      },
      body: JSON.stringify({
        order_id: orderId,
        payment_status: "paid"
      })
    }), fetcher);
    assertEquals(forged.status, 400);
  });
});
Deno.test("validates the GoTrue user and invokes only the server-side test RPC", async ()=>{
  await withEnv(async ()=>{
    const calls = [];
    const fetcher = async (input, init)=>{
      const url = String(input);
      calls.push({
        url,
        init
      });
      if (url.endsWith("/auth/v1/user")) return Response.json({
        id: userId
      });
      return Response.json({
        order_id: orderId,
        payment_transaction_id: userId,
        provider: "codex_phase13_test",
        provider_reference: `phase13-test:${orderId}`,
        status: "captured",
        verified_by_server: true,
        simulated_test_payment: true,
        idempotent_replay: false
      });
    };
    const response = await handleRequest(new Request("https://function.test", {
      method: "POST",
      headers: {
        authorization: "Bearer actual-go-true-session"
      },
      body: JSON.stringify({
        order_id: orderId
      })
    }), fetcher);
    assertEquals(response.status, 200);
    const body = await response.json();
    assertEquals(body.real_payment, false);
    assertEquals(body.environment, "test");
    assertEquals(calls.length, 2);
    assertEquals(calls[0].url.endsWith("/auth/v1/user"), true);
    assertEquals(calls[1].url.endsWith("/rpc/complete_phase13_test_payment"), true);
    assertEquals(JSON.parse(String(calls[1].init?.body)), {
      p_order_id: orderId,
      p_actor_user_id: userId
    });
    assertEquals(new Headers(calls[1].init?.headers).get("authorization"), "Bearer server-test-key");
    assertEquals(new Headers(calls[1].init?.headers).get("content-profile"), "public");
  });
});
Deno.test("unauthenticated and non-allowlisted identities cannot reach success", async ()=>{
  await withEnv(async ()=>{
    const fetcher = async (input)=>{
      if (String(input).endsWith("/auth/v1/user")) {
        return Response.json({
          id: userId
        });
      }
      return new Response("denied", {
        status: 403
      });
    };
    const response = await handleRequest(new Request("https://function.test", {
      method: "POST",
      headers: {
        authorization: "Bearer actual-go-true-session"
      },
      body: JSON.stringify({
        order_id: orderId
      })
    }), fetcher);
    assertEquals(response.status, 403);
    assertEquals(await response.json(), {
      error: "test_customer_not_authorized"
    });
  });
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9waGFzZTEzLXRlc3QtcGF5bWVudC9pbmRleC50ZXN0LnRzIl0sInNvdXJjZXNDb250ZW50IjpbImltcG9ydCB7IGhhbmRsZVJlcXVlc3QgfSBmcm9tIFwiLi9pbmRleC50c1wiO1xuXG5mdW5jdGlvbiBhc3NlcnRFcXVhbHMoYWN0dWFsOiB1bmtub3duLCBleHBlY3RlZDogdW5rbm93bik6IHZvaWQge1xuICBpZiAoSlNPTi5zdHJpbmdpZnkoYWN0dWFsKSAhPT0gSlNPTi5zdHJpbmdpZnkoZXhwZWN0ZWQpKSB7XG4gICAgdGhyb3cgbmV3IEVycm9yKFxuICAgICAgYEV4cGVjdGVkICR7SlNPTi5zdHJpbmdpZnkoZXhwZWN0ZWQpfSwgZ290ICR7SlNPTi5zdHJpbmdpZnkoYWN0dWFsKX1gLFxuICAgICk7XG4gIH1cbn1cblxuYXN5bmMgZnVuY3Rpb24gd2l0aEVudjxUPihmbjogKCkgPT4gUHJvbWlzZTxUPik6IFByb21pc2U8VD4ge1xuICBjb25zdCBwcmV2aW91cyA9IG5ldyBNYXA8c3RyaW5nLCBzdHJpbmcgfCB1bmRlZmluZWQ+KCk7XG4gIGZvciAoXG4gICAgY29uc3QgW2tleSwgdmFsdWVdIG9mIE9iamVjdC5lbnRyaWVzKHtcbiAgICAgIFNVUEFCQVNFX1VSTDogXCJodHRwczovL3dlYnp6YXNvc2V2enltZnRnc3puLnN1cGFiYXNlLmNvXCIsXG4gICAgICBTVVBBQkFTRV9QVUJMSVNIQUJMRV9LRVk6IFwicHVibGljLXRlc3Qta2V5XCIsXG4gICAgICBTVVBBQkFTRV9TRUNSRVRfS0VZUzogSlNPTi5zdHJpbmdpZnkoeyBkZWZhdWx0OiBcInNlcnZlci10ZXN0LWtleVwiIH0pLFxuICAgIH0pXG4gICkge1xuICAgIHByZXZpb3VzLnNldChrZXksIERlbm8uZW52LmdldChrZXkpKTtcbiAgICBEZW5vLmVudi5zZXQoa2V5LCB2YWx1ZSk7XG4gIH1cbiAgdHJ5IHtcbiAgICByZXR1cm4gYXdhaXQgZm4oKTtcbiAgfSBmaW5hbGx5IHtcbiAgICBmb3IgKGNvbnN0IFtrZXksIHZhbHVlXSBvZiBwcmV2aW91cykge1xuICAgICAgaWYgKHZhbHVlID09PSB1bmRlZmluZWQpIERlbm8uZW52LmRlbGV0ZShrZXkpO1xuICAgICAgZWxzZSBEZW5vLmVudi5zZXQoa2V5LCB2YWx1ZSk7XG4gICAgfVxuICB9XG59XG5cbmNvbnN0IG9yZGVySWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiO1xuY29uc3QgdXNlcklkID0gXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIjtcblxuRGVuby50ZXN0KFwiZmFpbHMgY2xvc2VkIG91dHNpZGUgdGhlIGV4cGxpY2l0bHkgYXV0aG9yaXplZCBURVNUIHByb2plY3RcIiwgYXN5bmMgKCkgPT4ge1xuICBhd2FpdCB3aXRoRW52KGFzeW5jICgpID0+IHtcbiAgICBEZW5vLmVudi5zZXQoXCJTVVBBQkFTRV9VUkxcIiwgXCJodHRwczovL2V4YW1wbGUuc3VwYWJhc2UuY29cIik7XG4gICAgbGV0IHJlcXVlc3RzID0gMDtcbiAgICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgICBuZXcgUmVxdWVzdChcImh0dHBzOi8vZnVuY3Rpb24udGVzdFwiLCB7XG4gICAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsgb3JkZXJfaWQ6IG9yZGVySWQgfSksXG4gICAgICB9KSxcbiAgICAgICgoKSA9PiB7XG4gICAgICAgIHJlcXVlc3RzKys7XG4gICAgICAgIHJldHVybiBQcm9taXNlLnJlc29sdmUobmV3IFJlc3BvbnNlKCkpO1xuICAgICAgfSkgYXMgdHlwZW9mIGZldGNoLFxuICAgICk7XG4gICAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNDAzKTtcbiAgICBhc3NlcnRFcXVhbHMocmVxdWVzdHMsIDApO1xuICB9KTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJyZXF1aXJlcyBhbiBhdXRoZW50aWNhdGVkIHNlc3Npb24gYW5kIHJlamVjdHMgY2xpZW50IHBheW1lbnQgZmllbGRzXCIsIGFzeW5jICgpID0+IHtcbiAgYXdhaXQgd2l0aEVudihhc3luYyAoKSA9PiB7XG4gICAgY29uc3QgZmV0Y2hlciA9ICgoKSA9PiBQcm9taXNlLnJlc29sdmUobmV3IFJlc3BvbnNlKCkpKSBhcyB0eXBlb2YgZmV0Y2g7XG4gICAgY29uc3QgbWlzc2luZyA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgICBuZXcgUmVxdWVzdChcImh0dHBzOi8vZnVuY3Rpb24udGVzdFwiLCB7XG4gICAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsgb3JkZXJfaWQ6IG9yZGVySWQgfSksXG4gICAgICB9KSxcbiAgICAgIGZldGNoZXIsXG4gICAgKTtcbiAgICBhc3NlcnRFcXVhbHMobWlzc2luZy5zdGF0dXMsIDQwMSk7XG4gICAgY29uc3QgZm9yZ2VkID0gYXdhaXQgaGFuZGxlUmVxdWVzdChcbiAgICAgIG5ldyBSZXF1ZXN0KFwiaHR0cHM6Ly9mdW5jdGlvbi50ZXN0XCIsIHtcbiAgICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgICAgaGVhZGVyczogeyBhdXRob3JpemF0aW9uOiBcIkJlYXJlciByZWFsLXNlc3Npb24tdG9rZW5cIiB9LFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7IG9yZGVyX2lkOiBvcmRlcklkLCBwYXltZW50X3N0YXR1czogXCJwYWlkXCIgfSksXG4gICAgICB9KSxcbiAgICAgIGZldGNoZXIsXG4gICAgKTtcbiAgICBhc3NlcnRFcXVhbHMoZm9yZ2VkLnN0YXR1cywgNDAwKTtcbiAgfSk7XG59KTtcblxuRGVuby50ZXN0KFwidmFsaWRhdGVzIHRoZSBHb1RydWUgdXNlciBhbmQgaW52b2tlcyBvbmx5IHRoZSBzZXJ2ZXItc2lkZSB0ZXN0IFJQQ1wiLCBhc3luYyAoKSA9PiB7XG4gIGF3YWl0IHdpdGhFbnYoYXN5bmMgKCkgPT4ge1xuICAgIGNvbnN0IGNhbGxzOiB7IHVybDogc3RyaW5nOyBpbml0PzogUmVxdWVzdEluaXQgfVtdID0gW107XG4gICAgY29uc3QgZmV0Y2hlciA9IChhc3luYyAoaW5wdXQ6IFJlcXVlc3RJbmZvIHwgVVJMLCBpbml0PzogUmVxdWVzdEluaXQpID0+IHtcbiAgICAgIGNvbnN0IHVybCA9IFN0cmluZyhpbnB1dCk7XG4gICAgICBjYWxscy5wdXNoKHsgdXJsLCBpbml0IH0pO1xuICAgICAgaWYgKHVybC5lbmRzV2l0aChcIi9hdXRoL3YxL3VzZXJcIikpIHJldHVybiBSZXNwb25zZS5qc29uKHsgaWQ6IHVzZXJJZCB9KTtcbiAgICAgIHJldHVybiBSZXNwb25zZS5qc29uKHtcbiAgICAgICAgb3JkZXJfaWQ6IG9yZGVySWQsXG4gICAgICAgIHBheW1lbnRfdHJhbnNhY3Rpb25faWQ6IHVzZXJJZCxcbiAgICAgICAgcHJvdmlkZXI6IFwiY29kZXhfcGhhc2UxM190ZXN0XCIsXG4gICAgICAgIHByb3ZpZGVyX3JlZmVyZW5jZTogYHBoYXNlMTMtdGVzdDoke29yZGVySWR9YCxcbiAgICAgICAgc3RhdHVzOiBcImNhcHR1cmVkXCIsXG4gICAgICAgIHZlcmlmaWVkX2J5X3NlcnZlcjogdHJ1ZSxcbiAgICAgICAgc2ltdWxhdGVkX3Rlc3RfcGF5bWVudDogdHJ1ZSxcbiAgICAgICAgaWRlbXBvdGVudF9yZXBsYXk6IGZhbHNlLFxuICAgICAgfSk7XG4gICAgfSkgYXMgdHlwZW9mIGZldGNoO1xuXG4gICAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgICAgbmV3IFJlcXVlc3QoXCJodHRwczovL2Z1bmN0aW9uLnRlc3RcIiwge1xuICAgICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgICBoZWFkZXJzOiB7IGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGFjdHVhbC1nby10cnVlLXNlc3Npb25cIiB9LFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7IG9yZGVyX2lkOiBvcmRlcklkIH0pLFxuICAgICAgfSksXG4gICAgICBmZXRjaGVyLFxuICAgICk7XG4gICAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgMjAwKTtcbiAgICBjb25zdCBib2R5ID0gYXdhaXQgcmVzcG9uc2UuanNvbigpO1xuICAgIGFzc2VydEVxdWFscyhib2R5LnJlYWxfcGF5bWVudCwgZmFsc2UpO1xuICAgIGFzc2VydEVxdWFscyhib2R5LmVudmlyb25tZW50LCBcInRlc3RcIik7XG4gICAgYXNzZXJ0RXF1YWxzKGNhbGxzLmxlbmd0aCwgMik7XG4gICAgYXNzZXJ0RXF1YWxzKGNhbGxzWzBdLnVybC5lbmRzV2l0aChcIi9hdXRoL3YxL3VzZXJcIiksIHRydWUpO1xuICAgIGFzc2VydEVxdWFscyhcbiAgICAgIGNhbGxzWzFdLnVybC5lbmRzV2l0aChcIi9ycGMvY29tcGxldGVfcGhhc2UxM190ZXN0X3BheW1lbnRcIiksXG4gICAgICB0cnVlLFxuICAgICk7XG4gICAgYXNzZXJ0RXF1YWxzKEpTT04ucGFyc2UoU3RyaW5nKGNhbGxzWzFdLmluaXQ/LmJvZHkpKSwge1xuICAgICAgcF9vcmRlcl9pZDogb3JkZXJJZCxcbiAgICAgIHBfYWN0b3JfdXNlcl9pZDogdXNlcklkLFxuICAgIH0pO1xuICAgIGFzc2VydEVxdWFscyhcbiAgICAgIG5ldyBIZWFkZXJzKGNhbGxzWzFdLmluaXQ/LmhlYWRlcnMpLmdldChcImF1dGhvcml6YXRpb25cIiksXG4gICAgICBcIkJlYXJlciBzZXJ2ZXItdGVzdC1rZXlcIixcbiAgICApO1xuICAgIGFzc2VydEVxdWFscyhcbiAgICAgIG5ldyBIZWFkZXJzKGNhbGxzWzFdLmluaXQ/LmhlYWRlcnMpLmdldChcImNvbnRlbnQtcHJvZmlsZVwiKSxcbiAgICAgIFwicHVibGljXCIsXG4gICAgKTtcbiAgfSk7XG59KTtcblxuRGVuby50ZXN0KFwidW5hdXRoZW50aWNhdGVkIGFuZCBub24tYWxsb3dsaXN0ZWQgaWRlbnRpdGllcyBjYW5ub3QgcmVhY2ggc3VjY2Vzc1wiLCBhc3luYyAoKSA9PiB7XG4gIGF3YWl0IHdpdGhFbnYoYXN5bmMgKCkgPT4ge1xuICAgIGNvbnN0IGZldGNoZXIgPSAoYXN5bmMgKGlucHV0OiBSZXF1ZXN0SW5mbyB8IFVSTCkgPT4ge1xuICAgICAgaWYgKFN0cmluZyhpbnB1dCkuZW5kc1dpdGgoXCIvYXV0aC92MS91c2VyXCIpKSB7XG4gICAgICAgIHJldHVybiBSZXNwb25zZS5qc29uKHsgaWQ6IHVzZXJJZCB9KTtcbiAgICAgIH1cbiAgICAgIHJldHVybiBuZXcgUmVzcG9uc2UoXCJkZW5pZWRcIiwgeyBzdGF0dXM6IDQwMyB9KTtcbiAgICB9KSBhcyB0eXBlb2YgZmV0Y2g7XG4gICAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgICAgbmV3IFJlcXVlc3QoXCJodHRwczovL2Z1bmN0aW9uLnRlc3RcIiwge1xuICAgICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgICBoZWFkZXJzOiB7IGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGFjdHVhbC1nby10cnVlLXNlc3Npb25cIiB9LFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7IG9yZGVyX2lkOiBvcmRlcklkIH0pLFxuICAgICAgfSksXG4gICAgICBmZXRjaGVyLFxuICAgICk7XG4gICAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNDAzKTtcbiAgICBhc3NlcnRFcXVhbHMoYXdhaXQgcmVzcG9uc2UuanNvbigpLCB7XG4gICAgICBlcnJvcjogXCJ0ZXN0X2N1c3RvbWVyX25vdF9hdXRob3JpemVkXCIsXG4gICAgfSk7XG4gIH0pO1xufSk7XG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEsU0FBUyxhQUFhLFFBQVEsYUFBYTtBQUUzQyxTQUFTLGFBQWEsTUFBZSxFQUFFLFFBQWlCO0VBQ3RELElBQUksS0FBSyxTQUFTLENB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
// denoCacheMetadata=3042107371601791091,10684266321447574505