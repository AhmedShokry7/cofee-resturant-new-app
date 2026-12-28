// Read-only OAuth provider handshake probe; does not complete sign-in or create users.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const dir = path.join(os.homedir(), '.supabase-migration-config');
const env = new Map();
for (const line of fs.readFileSync(path.join(dir, 'zurich-destination.env'), 'utf8').split(/\r?\n/)) {
  if (!line || /^\s*#/.test(line)) continue;
  const i = line.indexOf('=');
  if (i > 0) env.set(line.slice(0, i).trim(), line.slice(i + 1));
}
const base = env.get('DEST_SUPABASE_URL');
const key = env.get('DEST_PUBLISHABLE_KEY');
if (base !== 'https://rvmrcmxktkfjaknohopv.supabase.co' || !key) {
  throw new Error('Zurich URL or publishable key missing.');
}
const response = await fetch(`${base}/auth/v1/authorize?provider=google`, {
  headers: { apikey: key },
  redirect: 'manual',
  signal: AbortSignal.timeout(20000),
});
const location = response.headers.get('location');
let providerHost = 'none';
if (location) {
  try { providerHost = new URL(location).hostname; } catch { providerHost = 'invalid'; }
}
console.log(JSON.stringify({
  status: 'zurich_google_provider_handshake',
  http_status: response.status,
  redirects_to_google: providerHost === 'accounts.google.com',
  redirect_host: providerHost,
  sign_in_completed: false,
  user_created: false,
  values_printed: false,
}));
