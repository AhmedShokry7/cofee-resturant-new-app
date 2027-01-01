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
  const names = ['SUPABASE_URL','SUPABASE_SERVICE_ROLE_KEY','MOYASAR_MODE','MOYASAR_SECRET_KEY','MOYASAR_ENABLED_PAYMENT_METHODS','MOYASAR_MERCHANT_VERIFIED_METHODS'];
  const previous = new Map(names.map((name) => [name, Deno.env.get(name)]));
  const originalFetch = globalThis.fetch;
  let posts = 0;
  Deno.env.set('SUPABASE_URL','https://fixture.supabase.co');
  Deno.env.set('SUPABASE_SERVICE_ROLE_KEY','fixture-service');
  Deno.env.set('MOYASAR_MODE','sandbox');
  Deno.env.set('MOYASAR_SECRET_KEY','sk_test_fixture');
  Deno.env.delete('MOYASAR_ENABLED_PAYMENT_METHODS');
  Deno.env.delete('MOYASAR_MERCHANT_VERIFIED_METHODS');
  globalThis.fetch = async (input, init) => {
    const url = new URL(String(input));
    if (url.pathname === '/auth/v1/user') return Response.json({ id: userId });
    if (url.pathname === '/rest/v1/rpc/require_customer_verification') return Response.json({ ok: true, policy_version: 1 });
    if (url.pathname === '/rest/v1/rpc/moyasar_payment_entry_gate') return Response.json({ suspended: false });
    if (url.pathname === '/rest/v1/payment_methods') return Response.json([{ is_active: true, is_online: true }]);
    if (url.pathname === '/rest/v1/saved_card_provider') {
      return Response.json([{ id: 'card-fixture', user_id: userId,
        provider: 'moyasar', moyasar_token_id: 'token-fixture', is_active: true }]);
    }
    if (url.pathname === '/rest/v1/subscriptions') {
      return Response.json([{ id: subscriptionId, user_id: userId,
        status: 'pending_payment', plan: { price: 10, currency_code: 'SAR' } }]);
    }
    if (url.pathname === '/rest/v1/rpc/subscription_payment_quote') {
      return Response.json({ ready: true, amount: 10, currency_code: 'SAR', environment: 'production' });
    }
    if (url.pathname === '/rest/v1/rpc/reserve_moyasar_subscription_attempt') {
      const body = JSON.parse(String(init?.body ?? '{}'));
      if (body.p_zatca_environment !== 'production') {
        throw new Error('subscription reservation did not persist production environment');
      }
      return Response.json({ payment_id: paymentId, reused: true,
        same_price: true, status: 'pending', amount: 10, currency_code: 'SAR' });
    }
    if (url.hostname === 'api.moyasar.com' && init?.method !== 'POST') {
      return Response.json({ type: 'not_found' }, { status: 404 });
    }
    if (url.hostname === 'api.moyasar.com' && init?.method === 'POST') {
      posts++;
      const body = JSON.parse(String(init.body));
      if (body.given_id !== paymentId) throw new Error('Retry used a new provider ID');
      return Response.json({ id: paymentId, status: 'initiated', amount: 1000, currency: 'SAR',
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
    if (response.status !== 200 || body.chargeId !== paymentId || posts !== 1 ||
        !body.requiresRedirect || body.transactionUrl !== 'https://api.moyasar.com/v1/transaction-fixture') {
      throw new Error('Provider 404 did not retry idempotently');
    }
  } finally {
    globalThis.fetch = originalFetch;
    for (const [name, value] of previous) {
      if (value === undefined) Deno.env.delete(name); else Deno.env.set(name, value);
    }
  }
});

Deno.test('saved-card checkout rejects an unverified method before querying payment data', async () => {
  const names = ['SUPABASE_URL','SUPABASE_SERVICE_ROLE_KEY','MOYASAR_MODE','MOYASAR_SECRET_KEY','MOYASAR_ENABLED_PAYMENT_METHODS','MOYASAR_MERCHANT_VERIFIED_METHODS'];
  const oldEnv = new Map(names.map((name) => [name, Deno.env.get(name)]));
  const oldFetch = globalThis.fetch;
  let paymentDataCalls = 0;
  Deno.env.set('SUPABASE_URL','https://fixture.supabase.co');
  Deno.env.set('SUPABASE_SERVICE_ROLE_KEY','fixture-service');
  Deno.env.set('MOYASAR_MODE','sandbox');
  Deno.env.set('MOYASAR_SECRET_KEY','sk_test_fixture');
  Deno.env.set('MOYASAR_ENABLED_PAYMENT_METHODS','stc_pay');
  Deno.env.delete('MOYASAR_MERCHANT_VERIFIED_METHODS');
  globalThis.fetch = async (input) => {
    const url = new URL(String(input));
    if (url.pathname === '/auth/v1/user') return Response.json({ id: '77777777-7777-4777-8777-777777777777' });
    if (url.pathname === '/rest/v1/rpc/require_customer_verification') return Response.json({ ok: true, policy_version: 1 });
    if (url.pathname === '/rest/v1/rpc/moyasar_payment_entry_gate') return Response.json({ suspended: false });
    paymentDataCalls++;
    throw new Error(`unverified method reached payment data: ${url}`);
  };
  try {
    const response = await handleRequest(new Request('https://fixture.invalid', {
      method: 'POST', headers: { Authorization: 'Bearer fixture', 'Content-Type': 'application/json' },
      body: JSON.stringify({ mode:'sandbox', savedCardId:'card-fixture', checkout:{
        branch_id:'22222222-2222-4222-8222-222222222222', lines:[{ product_id:'p', quantity:1 }],
        fulfillment_type:'pickup', payment_method_code:'stc_pay', idempotency_key:'k', cart_revision:1,
      } }),
    }));
    if (response.status !== 409 || paymentDataCalls !== 0) throw new Error('unverified checkout method was not rejected at the server boundary');
  } finally {
    globalThis.fetch = oldFetch;
    for (const [name, value] of oldEnv) { if (value === undefined) Deno.env.delete(name); else Deno.env.set(name, value); }
  }
});
