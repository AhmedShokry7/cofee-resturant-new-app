import { handleRequest, savedCardAttemptId } from './index.ts';

Deno.test('concurrent saved-card submissions share one UUID, terminal failure permits a new attempt', async () => {
  const [first, duplicate, retry, other] = await Promise.all([
    savedCardAttemptId('user:order'), savedCardAttemptId('user:order'),
    savedCardAttemptId('user:order', 'failed-payment'), savedCardAttemptId('user:other-order'),
  ]);
  if (first !== duplicate || first === retry || first === other) throw new Error('Unsafe attempt identity');
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(first)) throw new Error('Invalid UUID');
});

Deno.test('saved-card endpoint answers browser preflight without authentication', async () => {
  const response = await handleRequest(new Request('https://local.test', {
    method: 'OPTIONS',
    headers: {
      Origin: 'http://127.0.0.1:8093',
      'Access-Control-Request-Method': 'POST',
      'Access-Control-Request-Headers': 'apikey, authorization, content-type, x-client-info',
    },
  }));
  if (response.status !== 204) throw new Error('Preflight must succeed without authentication');
  if (response.headers.get('Access-Control-Allow-Origin') !== '*') {
    throw new Error('Preflight must allow the browser origin');
  }
  if (response.headers.get('Access-Control-Allow-Methods') !== 'POST, OPTIONS') {
    throw new Error('Preflight must allow POST');
  }
});

Deno.test('provider 404 retries a saved-card POST with the original given_id', async () => {
  const paymentId = '55555555-5555-4555-8555-555555555555';
  const subscriptionId = '66666666-6666-4666-8666-666666666666';
  const userId = '77777777-7777-4777-8777-777777777777';
  const names = ['SUPABASE_URL','SUPABASE_SERVICE_ROLE_KEY','MOYASAR_MODE','MOYASAR_SECRET_KEY'];
  const previous = new Map(names.map((name) => [name, Deno.env.get(name)]));
  const originalFetch = globalThis.fetch;
  let posts = 0;
  Deno.env.set('SUPABASE_URL','https://fixture.supabase.co');
  Deno.env.set('SUPABASE_SERVICE_ROLE_KEY','fixture-service');
  Deno.env.set('MOYASAR_MODE','sandbox');
  Deno.env.set('MOYASAR_SECRET_KEY','sk_test_fixture');
  globalThis.fetch = async (input, init) => {
    const url = new URL(String(input));
    if (url.pathname === '/auth/v1/user') return Response.json({ id: userId });
    if (url.pathname === '/rest/v1/saved_card_provider') {
      return Response.json([{ id: 'card-fixture', user_id: userId,
        provider: 'moyasar', moyasar_token_id: 'token-fixture', is_active: true }]);
    }
    if (url.pathname === '/rest/v1/subscriptions') {
      return Response.json([{ id: subscriptionId, user_id: userId,
        status: 'pending_payment', plan: { price: 10, currency_code: 'SAR' } }]);
    }
    if (url.pathname === '/rest/v1/rpc/reserve_moyasar_target_attempt') {
      return Response.json({ payment_id: paymentId, reused: true,
        same_price: true, status: 'pending' });
    }
    if (url.hostname === 'api.moyasar.com' && init?.method !== 'POST') {
      return Response.json({ type: 'not_found' }, { status: 404 });
    }
    if (url.hostname === 'api.moyasar.com' && init?.method === 'POST') {
      posts++;
      const body = JSON.parse(String(init.body));
      if (body.given_id !== paymentId) throw new Error('Retry used a new provider ID');
      return Response.json({ id: paymentId, status: 'initiated',
        source: { transaction_url: 'https://api.moyasar.com/v1/transaction-fixture' } });
    }
    throw new Error(`Unexpected fixture request: ${url}`);
  };
  try {
    const response = await handleRequest(new Request('https://fixture.invalid', {
      method: 'POST',
      headers: { Authorization: 'Bearer fixture', 'Content-Type': 'application/json' },
      body: JSON.stringify({ mode: 'sandbox', savedCardId: 'card-fixture', subscriptionId }),
    }));
    const body = await response.json();
    if (response.status !== 200 || body.chargeId !== paymentId || posts !== 1) {
      throw new Error('Provider 404 did not retry idempotently');
    }
  } finally {
    globalThis.fetch = originalFetch;
    for (const [name, value] of previous) {
      if (value === undefined) Deno.env.delete(name); else Deno.env.set(name, value);
    }
  }
});
