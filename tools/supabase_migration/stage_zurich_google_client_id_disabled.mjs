// Stage the Zurich-only Google Web client ID while keeping Auth disabled.
// The Google client secret is deliberately untouched; no value is logged.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createHash } from 'node:crypto';

const REF = 'rvmrcmxktkfjaknohopv';
const CLIENT_ID =
  '307455761880-o56lvpspamphhjjij7juia7sid0utu3h.apps.googleusercontent.com';
const config = path.join(
  os.homedir(),
  '.supabase-migration-config',
  'zurich-destination.env',
);
const values = new Map();
for (const line of fs.readFileSync(config, 'utf8').split(/\r?\n/)) {
  if (!line || /^\s*#/.test(line)) continue;
  const split = line.indexOf('=');
  if (split > 0) values.set(line.slice(0, split).trim(), line.slice(split + 1));
}
if (values.get('DEST_PROJECT_REF') !== REF) throw new Error('Wrong Zurich project.');
const token = values.get('DEST_SUPABASE_ACCESS_TOKEN');
if (!token || /^__.*__$/.test(token)) throw new Error('Zurich Management token missing.');

const endpoint = `https://api.supabase.com/v1/projects/${REF}/config/auth`;
const headers = { Authorization: `Bearer ${token}` };
async function read() {
  const response = await fetch(endpoint, {
    headers,
    signal: AbortSignal.timeout(20000),
  });
  if (!response.ok) throw new Error(`Zurich Auth read HTTP ${response.status}.`);
  return response.json();
}
const before = await read();
if (before.external_google_enabled !== false) {
  throw new Error('Refusing to stage unless Google Auth is disabled.');
}
const secretDigest = (value) =>
  createHash('sha256').update(String(value ?? '')).digest('hex');
const beforeSecret = secretDigest(before.external_google_secret);
const beforeNonce = before.external_google_skip_nonce_check;

if (before.external_google_client_id !== CLIENT_ID) {
  if (process.env.APPROVE_ZURICH_GOOGLE_CLIENT_ID_WRITE !== REF) {
    throw new Error('Explicit Zurich client-ID staging guard missing.');
  }
  const response = await fetch(endpoint, {
    method: 'PATCH',
    headers: { ...headers, 'Content-Type': 'application/json' },
    body: JSON.stringify({ external_google_client_id: CLIENT_ID }),
    signal: AbortSignal.timeout(30000),
  });
  if (!response.ok) throw new Error(`Zurich Auth update HTTP ${response.status}.`);
}

const after = await read();
if (
  after.external_google_enabled !== false ||
  after.external_google_client_id !== CLIENT_ID ||
  secretDigest(after.external_google_secret) !== beforeSecret ||
  after.external_google_skip_nonce_check !== beforeNonce
) {
  throw new Error('Zurich Auth post-write invariant failed.');
}
console.log(JSON.stringify({
  status: 'zurich_google_client_id_staged_disabled',
  target: REF,
  client_id_matches: true,
  google_auth_enabled: false,
  secret_unchanged: true,
  nonce_setting_unchanged: true,
  source_contacted: false,
  secret_printed: false,
}));
