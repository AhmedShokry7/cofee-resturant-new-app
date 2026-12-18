import { handleRequest } from "./index.ts";
function assertEquals(actual, expected) {
  if (actual !== expected) {
    throw new Error(`expected ${String(expected)}, got ${String(actual)}`);
  }
}
const RUN = "b105bd82-18df-4e6a-9b10-306d5ed5e1bc";
const KEY = "SUPABASE_PUBLISHABLE_KEY";
const URL = "SUPABASE_URL";
Deno.test("checkout authentication and project pinning", async ()=>{
  Deno.env.set(URL, "https://webzzasosevzymftgszn.supabase.co");
  Deno.env.set(KEY, "test-public-key");
  let response = await handleRequest(new Request("https://function.test", {
    method: "POST",
    body: JSON.stringify({
      run_id: RUN,
      idempotency_key: "9a21d94b-d7dd-45b2-a48f-5cac588b1816"
    })
  }), ()=>{
    throw new Error("unexpected fetch");
  });
  assertEquals(response.status, 401);
  const calls = [];
  const fetcher = async (input, init)=>{
    const request = new Request(input, init);
    calls.push(request);
    if (request.url.endsWith("/auth/v1/user")) {
      return Response.json({
        id: "55ed60a0-792a-4b1a-9ab0-eaa215d74951"
      });
    }
    return Response.json({
      order_id: "d3211014-c572-4d69-93c4-2cb2bb4bf4f8",
      run_id: RUN,
      test_only: true
    });
  };
  response = await handleRequest(new Request("https://function.test", {
    method: "POST",
    headers: {
      authorization: "Bearer unit-test-placeholder"
    },
    body: JSON.stringify({
      run_id: RUN,
      idempotency_key: "9a21d94b-d7dd-45b2-a48f-5cac588b1816"
    })
  }), fetcher);
  assertEquals(response.status, 200);
  assertEquals(calls.length, 2);
  assertEquals(calls[0].headers.get("authorization"), "Bearer unit-test-placeholder");
  assertEquals(calls[1].headers.get("authorization"), "Bearer unit-test-placeholder");
  assertEquals(calls[1].headers.get("apikey"), "test-public-key");
  Deno.env.set(URL, "https://different-project.supabase.co");
  response = await handleRequest(new Request("https://function.test", {
    method: "POST",
    headers: {
      authorization: "Bearer unit-test-placeholder"
    },
    body: JSON.stringify({
      run_id: RUN,
      idempotency_key: "9a21d94b-d7dd-45b2-a48f-5cac588b1816"
    })
  }), ()=>{
    throw new Error("unexpected fetch");
  });
  assertEquals(response.status, 403);
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9waGFzZTEzLXRlc3QtY2hlY2tvdXQvaW5kZXgudGVzdC50cyJdLCJzb3VyY2VzQ29udGVudCI6WyJpbXBvcnQgeyBoYW5kbGVSZXF1ZXN0IH0gZnJvbSBcIi4vaW5kZXgudHNcIjtcblxuZnVuY3Rpb24gYXNzZXJ0RXF1YWxzKGFjdHVhbDogdW5rbm93biwgZXhwZWN0ZWQ6IHVua25vd24pOiB2b2lkIHtcbiAgaWYgKGFjdHVhbCAhPT0gZXhwZWN0ZWQpIHtcbiAgICB0aHJvdyBuZXcgRXJyb3IoYGV4cGVjdGVkICR7U3RyaW5nKGV4cGVjdGVkKX0sIGdvdCAke1N0cmluZyhhY3R1YWwpfWApO1xuICB9XG59XG5cbmNvbnN0IFJVTiA9IFwiYjEwNWJkODItMThkZi00ZTZhLTliMTAtMzA2ZDVlZDVlMWJjXCI7XG5jb25zdCBLRVkgPSBcIlNVUEFCQVNFX1BVQkxJU0hBQkxFX0tFWVwiO1xuY29uc3QgVVJMID0gXCJTVVBBQkFTRV9VUkxcIjtcblxuRGVuby50ZXN0KFwiY2hlY2tvdXQgYXV0aGVudGljYXRpb24gYW5kIHByb2plY3QgcGlubmluZ1wiLCBhc3luYyAoKSA9PiB7XG4gIERlbm8uZW52LnNldChVUkwsIFwiaHR0cHM6Ly93ZWJ6emFzb3Nldnp5bWZ0Z3N6bi5zdXBhYmFzZS5jb1wiKTtcbiAgRGVuby5lbnYuc2V0KEtFWSwgXCJ0ZXN0LXB1YmxpYy1rZXlcIik7XG4gIGxldCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgbmV3IFJlcXVlc3QoXCJodHRwczovL2Z1bmN0aW9uLnRlc3RcIiwge1xuICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHtcbiAgICAgICAgcnVuX2lkOiBSVU4sXG4gICAgICAgIGlkZW1wb3RlbmN5X2tleTogXCI5YTIxZDk0Yi1kN2RkLTQ1YjItYTQ4Zi01Y2FjNTg4YjE4MTZcIixcbiAgICAgIH0pLFxuICAgIH0pLFxuICAgICgpID0+IHtcbiAgICAgIHRocm93IG5ldyBFcnJvcihcInVuZXhwZWN0ZWQgZmV0Y2hcIik7XG4gICAgfSxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNDAxKTtcblxuICBjb25zdCBjYWxsczogUmVxdWVzdFtdID0gW107XG4gIGNvbnN0IGZldGNoZXI6IHR5cGVvZiBmZXRjaCA9IGFzeW5jIChpbnB1dCwgaW5pdCkgPT4ge1xuICAgIGNvbnN0IHJlcXVlc3QgPSBuZXcgUmVxdWVzdChpbnB1dCwgaW5pdCk7XG4gICAgY2FsbHMucHVzaChyZXF1ZXN0KTtcbiAgICBpZiAocmVxdWVzdC51cmwuZW5kc1dpdGgoXCIvYXV0aC92MS91c2VyXCIpKSB7XG4gICAgICByZXR1cm4gUmVzcG9uc2UuanNvbih7IGlkOiBcIjU1ZWQ2MGEwLTc5MmEtNGIxYS05YWIwLWVhYTIxNWQ3NDk1MVwiIH0pO1xuICAgIH1cbiAgICByZXR1cm4gUmVzcG9uc2UuanNvbih7XG4gICAgICBvcmRlcl9pZDogXCJkMzIxMTAxNC1jNTcyLTRkNjktOTNjNC0yY2IyYmI0YmY0ZjhcIixcbiAgICAgIHJ1bl9pZDogUlVOLFxuICAgICAgdGVzdF9vbmx5OiB0cnVlLFxuICAgIH0pO1xuICB9O1xuICByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgbmV3IFJlcXVlc3QoXCJodHRwczovL2Z1bmN0aW9uLnRlc3RcIiwge1xuICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgIGhlYWRlcnM6IHsgYXV0aG9yaXphdGlvbjogXCJCZWFyZXIgdW5pdC10ZXN0LXBsYWNlaG9sZGVyXCIgfSxcbiAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHtcbiAgICAgICAgcnVuX2lkOiBSVU4sXG4gICAgICAgIGlkZW1wb3RlbmN5X2tleTogXCI5YTIxZDk0Yi1kN2RkLTQ1YjItYTQ4Zi01Y2FjNTg4YjE4MTZcIixcbiAgICAgIH0pLFxuICAgIH0pLFxuICAgIGZldGNoZXIsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDIwMCk7XG4gIGFzc2VydEVxdWFscyhjYWxscy5sZW5ndGgsIDIpO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2FsbHNbMF0uaGVhZGVycy5nZXQoXCJhdXRob3JpemF0aW9uXCIpLFxuICAgIFwiQmVhcmVyIHVuaXQtdGVzdC1wbGFjZWhvbGRlclwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2FsbHNbMV0uaGVhZGVycy5nZXQoXCJhdXRob3JpemF0aW9uXCIpLFxuICAgIFwiQmVhcmVyIHVuaXQtdGVzdC1wbGFjZWhvbGRlclwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoY2FsbHNbMV0uaGVhZGVycy5nZXQoXCJhcGlrZXlcIiksIFwidGVzdC1wdWJsaWMta2V5XCIpO1xuICBEZW5vLmVudi5zZXQoVVJMLCBcImh0dHBzOi8vZGlmZmVyZW50LXByb2plY3Quc3VwYWJhc2UuY29cIik7XG4gIHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChcbiAgICBuZXcgUmVxdWVzdChcImh0dHBzOi8vZnVuY3Rpb24udGVzdFwiLCB7XG4gICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgaGVhZGVyczogeyBhdXRob3JpemF0aW9uOiBcIkJlYXJlciB1bml0LXRlc3QtcGxhY2Vob2xkZXJcIiB9LFxuICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICBydW5faWQ6IFJVTixcbiAgICAgICAgaWRlbXBvdGVuY3lfa2V5OiBcIjlhMjFkOTRiLWQ3ZGQtNDViMi1hNDhmLTVjYWM1ODhiMTgxNlwiLFxuICAgICAgfSksXG4gICAgfSksXG4gICAgKCkgPT4ge1xuICAgICAgdGhyb3cgbmV3IEVycm9yKFwidW5leHBlY3RlZCBmZXRjaFwiKTtcbiAgICB9LFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCA0MDMpO1xufSk7XG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEsU0FBUyxhQUFhLFFBQVEsYUFBYTtBQUUzQyxTQUFTLGFBQWEsTUFBZSxFQUFFLFFBQWlCO0VBQ3RELElBQUksV0FBVyxVQUFVO0lBQ3ZCLE1BQU0sSUFBSSxNQUFNLENBQUMsU0FBUyxFQUFFLE9BQU8sVUFBVSxNQUFNLEVBQUUsT0FBTyxTQUFTO0VBQ3ZFO0FBQ0Y7QUFFQSxNQUFNLE1BQU07QUFDWixNQUFNLE1BQU07QUFDWixNQUFNLE1BQU07QUFFWixLQUFLLElBQUksQ0FBQywrQ0FBK0M7RUFDdkQsS0FBSyxHQUFHLENBQUMsR0FBRyxDQUFDLEtBQUs7RUFDbEIsS0FBSyxHQUFHLENBQUMsR0FBRyxDQUFDLEtBQUs7RUFDbEIsSUFBSSxXQUFXLE1BQU0sY0FDbkIsSUFBSSxRQUFRLHlCQUF5QjtJQUNuQyxRQUFRO0lBQ1IsTUFBTSxLQUFLLFNBQVMsQ0FBQztNQUNuQixRQUFRO01BQ1IsaUJBQWlCO0lBQ25CO0VBQ0YsSUFDQTtJQUNFLE1BQU0sSUFBSSxNQUFNO0VBQ2xCO0VBRUYsYUFBYSxTQUFTLE1BQU0sRUFBRTtFQUU5QixNQUFNLFFBQW1CLEVBQUU7RUFDM0IsTUFBTSxVQUF3QixPQUFPLE9BQU87SUFDMUMsTUFBTSxVQUFVLElBQUksUUFBUSxPQUFPO0lBQ25DLE1BQU0sSUFBSSxDQUFDO0lBQ1gsSUFBSSxRQUFRLEdBQUcsQ0FBQyxRQUFRLENBQUMsa0JBQWtCO01BQ3pDLE9BQU8sU0FBUyxJQUFJLENBQUM7UUFBRSxJQUFJO01BQXVDO0lBQ3BFO0lBQ0EsT0FBTyxTQUFTLElBQUksQ0FBQztNQUNuQixVQUFVO01BQ1YsUUFBUTtNQUNSLFdBQVc7SUFDYjtFQUNGO0VBQ0EsV0FBVyxNQUFNLGNBQ2YsSUFBSSxRQUFRLHlCQUF5QjtJQUNuQyxRQUFRO0lBQ1IsU0FBUztNQUFFLGVBQWU7SUFBK0I7SUFDekQsTUFBTSxLQUFLLFNBQVMsQ0FBQztNQUNuQixRQUFRO01BQ1IsaUJBQWlCO0lBQ25CO0VBQ0YsSUFDQTtFQUVGLGFBQWEsU0FBUyxNQUFNLEVBQUU7RUFDOUIsYUFBYSxNQUFNLE1BQU0sRUFBRTtFQUMzQixhQUNFLEtBQUssQ0FBQyxFQUFFLENBQUMsT0FBTyxDQUFDLEdBQUcsQ0FBQyxrQkFDckI7RUFFRixhQUNFLEtBQUssQ0FBQyxFQUFFLENBQUMsT0FBTyxDQUFDLEdBQUcsQ0FBQyxrQkFDckI7RUFFRixhQUFhLEtBQUssQ0FBQyxFQUFFLENBQUMsT0FBTyxDQUFDLEdBQUcsQ0FBQyxXQUFXO0VBQzdDLEtBQUssR0FBRyxDQUFDLEdBQUcsQ0FBQyxLQUFLO0VBQ2xCLFdBQVcsTUFBTSxjQUNmLElBQUksUUFBUSx5QkFBeUI7SUFDbkMsUUFBUTtJQUNSLFNBQVM7TUFBRSxlQUFlO0lBQStCO0lBQ3pELE1BQU0sS0FBSyxTQUFTLENBQUM7TUFDbkIsUUFBUTtNQUNSLGlCQUFpQjtJQUNuQjtFQUNGLElBQ0E7SUFDRSxNQUFNLElBQUksTUFBTTtFQUNsQjtFQUVGLGFBQWEsU0FBUyxNQUFNLEVBQUU7QUFDaEMifQ==
// denoCacheMetadata=14573872267828712965,16953337833083033485