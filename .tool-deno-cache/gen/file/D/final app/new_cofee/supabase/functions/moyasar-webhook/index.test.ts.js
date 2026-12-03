import { handleRequest } from './index.ts';
Deno.test('webhook rejects forged tokens and production events in sandbox; accepts setup without live flag', async ()=>{
  const previousToken = Deno.env.get('MOYASAR_WEBHOOK_SECRET_TOKEN');
  const previousMode = Deno.env.get('MOYASAR_MODE');
  Deno.env.set('MOYASAR_WEBHOOK_SECRET_TOKEN', 'unit-test-token');
  Deno.env.set('MOYASAR_MODE', 'sandbox');
  try {
    for (const [body, status] of [
      [
        {
          type: 'payment_paid',
          secret_token: 'forged',
          live: false
        },
        401
      ],
      [
        {
          type: 'payment_paid',
          secret_token: 'unit-test-token',
          live: true
        },
        403
      ],
      [
        {
          type: 'webhook_verification',
          secret_token: 'unit-test-token'
        },
        200
      ]
    ]){
      const result = await handleRequest(new Request('https://local.invalid', {
        method: 'POST',
        body: JSON.stringify(body)
      }));
      if (result.status !== status) throw new Error(`Unexpected status ${result.status}`);
      await result.body?.cancel();
    }
  } finally{
    if (previousToken === undefined) Deno.env.delete('MOYASAR_WEBHOOK_SECRET_TOKEN');
    else Deno.env.set('MOYASAR_WEBHOOK_SECRET_TOKEN', previousToken);
    if (previousMode === undefined) Deno.env.delete('MOYASAR_MODE');
    else Deno.env.set('MOYASAR_MODE', previousMode);
  }
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9tb3lhc2FyLXdlYmhvb2svaW5kZXgudGVzdC50cyJdLCJzb3VyY2VzQ29udGVudCI6WyJpbXBvcnQgeyBoYW5kbGVSZXF1ZXN0IH0gZnJvbSAnLi9pbmRleC50cyc7XG5cbkRlbm8udGVzdCgnd2ViaG9vayByZWplY3RzIGZvcmdlZCB0b2tlbnMgYW5kIHByb2R1Y3Rpb24gZXZlbnRzIGluIHNhbmRib3g7IGFjY2VwdHMgc2V0dXAgd2l0aG91dCBsaXZlIGZsYWcnLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHByZXZpb3VzVG9rZW4gPSBEZW5vLmVudi5nZXQoJ01PWUFTQVJfV0VCSE9PS19TRUNSRVRfVE9LRU4nKTtcbiAgY29uc3QgcHJldmlvdXNNb2RlID0gRGVuby5lbnYuZ2V0KCdNT1lBU0FSX01PREUnKTtcbiAgRGVuby5lbnYuc2V0KCdNT1lBU0FSX1dFQkhPT0tfU0VDUkVUX1RPS0VOJywgJ3VuaXQtdGVzdC10b2tlbicpO1xuICBEZW5vLmVudi5zZXQoJ01PWUFTQVJfTU9ERScsICdzYW5kYm94Jyk7XG4gIHRyeSB7XG4gICAgZm9yIChjb25zdCBbYm9keSwgc3RhdHVzXSBvZiBbXG4gICAgICBbe3R5cGU6J3BheW1lbnRfcGFpZCcsIHNlY3JldF90b2tlbjonZm9yZ2VkJywgbGl2ZTpmYWxzZX0sIDQwMV0sXG4gICAgICBbe3R5cGU6J3BheW1lbnRfcGFpZCcsIHNlY3JldF90b2tlbjondW5pdC10ZXN0LXRva2VuJywgbGl2ZTp0cnVlfSwgNDAzXSxcbiAgICAgIFt7dHlwZTond2ViaG9va192ZXJpZmljYXRpb24nLCBzZWNyZXRfdG9rZW46J3VuaXQtdGVzdC10b2tlbid9LCAyMDBdLFxuICAgIF0gYXMgY29uc3QpIHtcbiAgICAgIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGhhbmRsZVJlcXVlc3QobmV3IFJlcXVlc3QoJ2h0dHBzOi8vbG9jYWwuaW52YWxpZCcsIHtcbiAgICAgICAgbWV0aG9kOidQT1NUJywgYm9keTpKU09OLnN0cmluZ2lmeShib2R5KSxcbiAgICAgIH0pKTtcbiAgICAgIGlmIChyZXN1bHQuc3RhdHVzICE9PSBzdGF0dXMpIHRocm93IG5ldyBFcnJvcihgVW5leHBlY3RlZCBzdGF0dXMgJHtyZXN1bHQuc3RhdHVzfWApO1xuICAgICAgYXdhaXQgcmVzdWx0LmJvZHk/LmNhbmNlbCgpO1xuICAgIH1cbiAgfSBmaW5hbGx5IHtcbiAgICBpZiAocHJldmlvdXNUb2tlbiA9PT0gdW5kZWZpbmVkKSBEZW5vLmVudi5kZWxldGUoJ01PWUFTQVJfV0VCSE9PS19TRUNSRVRfVE9LRU4nKTtcbiAgICBlbHNlIERlbm8uZW52LnNldCgnTU9ZQVNBUl9XRUJIT09LX1NFQ1JFVF9UT0tFTicsIHByZXZpb3VzVG9rZW4pO1xuICAgIGlmIChwcmV2aW91c01vZGUgPT09IHVuZGVmaW5lZCkgRGVuby5lbnYuZGVsZXRlKCdNT1lBU0FSX01PREUnKTtcbiAgICBlbHNlIERlbm8uZW52LnNldCgnTU9ZQVNBUl9NT0RFJywgcHJldmlvdXNNb2RlKTtcbiAgfVxufSk7XG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEsU0FBUyxhQUFhLFFBQVEsYUFBYTtBQUUzQyxLQUFLLElBQUksQ0FBQyxtR0FBbUc7RUFDM0csTUFBTSxnQkFBZ0IsS0FBSyxHQUFHLENBQUMsR0FBRyxDQUFDO0VBQ25DLE1BQU0sZUFBZSxLQUFLLEdBQUcsQ0FBQyxHQUFHLENBQUM7RUFDbEMsS0FBSyxHQUFHLENBQUMsR0FBRyxDQUFDLGdDQUFnQztFQUM3QyxLQUFLLEdBQUcsQ0FBQyxHQUFHLENBQUMsZ0JBQWdCO0VBQzdCLElBQUk7SUFDRixLQUFLLE1BQU0sQ0FBQyxNQUFNLE9BQU8sSUFBSTtNQUMzQjtRQUFDO1VBQUMsTUFBSztVQUFnQixjQUFhO1VBQVUsTUFBSztRQUFLO1FBQUc7T0FBSTtNQUMvRDtRQUFDO1VBQUMsTUFBSztVQUFnQixjQUFhO1VBQW1CLE1BQUs7UUFBSTtRQUFHO09BQUk7TUFDdkU7UUFBQztVQUFDLE1BQUs7VUFBd0IsY0FBYTtRQUFpQjtRQUFHO09BQUk7S0FDckUsQ0FBVztNQUNWLE1BQU0sU0FBUyxNQUFNLGNBQWMsSUFBSSxRQUFRLHlCQUF5QjtRQUN0RSxRQUFPO1FBQVEsTUFBSyxLQUFLLFNBQVMsQ0FBQztNQUNyQztNQUNBLElBQUksT0FBTyxNQUFNLEtBQUssUUFBUSxNQUFNLElBQUksTUFBTSxDQUFDLGtCQUFrQixFQUFFLE9BQU8sTUFBTSxFQUFFO01BQ2xGLE1BQU0sT0FBTyxJQUFJLEVBQUU7SUFDckI7RUFDRixTQUFVO0lBQ1IsSUFBSSxrQkFBa0IsV0FBVyxLQUFLLEdBQUcsQ0FBQyxNQUFNLENBQUM7U0FDNUMsS0FBSyxHQUFHLENBQUMsR0FBRyxDQUFDLGdDQUFnQztJQUNsRCxJQUFJLGlCQUFpQixXQUFXLEtBQUssR0FBRyxDQUFDLE1BQU0sQ0FBQztTQUMzQyxLQUFLLEdBQUcsQ0FBQyxHQUFHLENBQUMsZ0JBQWdCO0VBQ3BDO0FBQ0YifQ==
// denoCacheMetadata=1433328101641475590,7290650462671266847