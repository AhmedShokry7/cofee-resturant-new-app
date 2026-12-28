// Configure the already-created Zurich Google Web client without displaying
// credential material. This script never contacts the Seoul project.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const projectRef = 'rvmrcmxktkfjaknohopv';
const privateDir = path.join(os.homedir(), '.supabase-migration-config');
const envPath = path.join(privateDir, 'zurich-destination.env');
const credentialPath = path.join(privateDir, 'zurich-google-oauth-web.json');
const values = new Map();
for (const line of fs.readFileSync(envPath, 'utf8').split(/\r?\n/)) {
  if (!line || /^\s*#/.test(line)) continue;
  const split = line.indexOf('=');
  if (split > 0) values.set(line.slice(0, split).trim(), line.slice(split + 1));
}
if (values.get('DEST_PROJECT_REF') !== projectRef) throw new Error('Wrong Zurich project ref.');
const token = values.get('DEST_SUPABASE_ACCESS_TOKEN');
if (!token || /^__.*__$/.test(token)) throw new Error('Zurich access token missing.');

const document = JSON.parse(fs.readFileSync(credentialPath, 'utf8'));
const client = document.web ?? document.installed;
const expectedId = '307455761880-o56lvpspamphhjjij7juia7sid0utu3h.apps.googleusercontent.com';
const callback = `https://${projectRef}.supabase.co/auth/v1/callback`;
if (!client || client.client_id !== expectedId ||
    !Array.isArray(client.redirect_uris) || !client.redirect_uris.includes(callback) ||
    typeof client.client_secret !== 'string' || client.client_secret.length < 20) {
  throw new Error('Private Google OAuth JSON failed client or callback validation.');
}

const endpoint = `https://api.supabase.com/v1/projects/${projectRef}/config/auth`;
const headers = { Authorization: `Bearer ${token}` };
async function read() {
  const response = await fetch(endpoint, { headers, signal: AbortSignal.timeout(20000) });
  if (!response.ok) throw new Error(`Zurich Auth read HTTP ${response.status}.`);
  return response.json();
}
const before = await read();
if (before.external_google_client_id !== client.client_id) {
  throw new Error('Zurich client ID does not match the private Google credential.');
}
if (before.external_google_enabled !== false) {
  throw new Error('Refusing to change Google Auth unless it is currently disabled.');
}

const response = await fetch(endpoint, {
  method: 'PATCH',
  headers: { ...headers, 'Content-Type': 'application/json' },
  body: JSON.stringify({
    external_google_client_id: client.client_id,
    external_google_secret: client.client_secret,
    external_google_enabled: true,
  }),
  signal: AbortSignal.timeout(30000),
});
if (!response.ok) throw new Error(`Zurich Google Auth update HTTP ${response.status}.`);

const after = await read();
const secret = after.external_google_secret;
const secretPresent = typeof secret === 'string' && secret.length > 0;
const secretMasked = typeof secret === 'string' && /^\*+$/.test(secret);
if (after.external_google_enabled !== true || after.external_google_client_id !== client.client_id || !secretPresent) {
  throw new Error('Zurich Google Auth read-back did not satisfy enabled/client/secret checks.');
}
console.log(JSON.stringify({
  status: 'zurich_google_oauth_configured',
  google_auth_enabled: true,
  client_id_matches: true,
  callback_validated: true,
  secret_present: true,
  secret_readback_masked: secretMasked,
  source_contacted: false,
  values_printed: false,
}));
