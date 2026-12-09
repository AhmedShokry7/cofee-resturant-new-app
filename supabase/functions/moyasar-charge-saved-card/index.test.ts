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
