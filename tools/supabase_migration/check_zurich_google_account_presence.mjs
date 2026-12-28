// Read-only check to avoid accidentally creating a duplicate Google test user.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const target = 'ahmedshokry8001@gmail.com';
const file = path.join(os.homedir(), '.supabase-migration-config', 'zurich-destination.env');
const env = new Map();
for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
  if (!line || /^\s*#/.test(line)) continue;
  const i = line.indexOf('=');
  if (i > 0) env.set(line.slice(0, i).trim(), line.slice(i + 1));
}
const url = env.get('DEST_SUPABASE_URL');
const key = env.get('DEST_SERVICE_ROLE_KEY');
if (url !== 'https://rvmrcmxktkfjaknohopv.supabase.co' || !key) {
  throw new Error('Zurich admin read credentials missing.');
}
const response = await fetch(`${url}/auth/v1/admin/users?page=1&per_page=1000`, {
  headers: { apikey: key, Authorization: `Bearer ${key}` },
  signal: AbortSignal.timeout(20000),
});
if (!response.ok) throw new Error(`Zurich Auth user read HTTP ${response.status}.`);
const body = await response.json();
const users = Array.isArray(body) ? body : body.users ?? [];
const matches = users.filter((user) => String(user.email ?? '').toLowerCase() === target);
const googleIdentityLinked = matches.some((user) =>
  (Array.isArray(user.identities) && user.identities.some((identity) => identity.provider === 'google')) ||
  (Array.isArray(user.app_metadata?.providers) && user.app_metadata.providers.includes('google'))
);
console.log(JSON.stringify({
  status: matches.length > 1 ? 'duplicate_owner_accounts_detected' : 'zurich_google_account_presence_read_only',
  first_page_users: users.length,
  owner_account_match_count: matches.length,
  owner_account_present: matches.length === 1,
  google_identity_linked: googleIdentityLinked,
  account_value_printed: false,
  source_contacted: false,
  writes: false,
}));
if (matches.length !== 1 || !googleIdentityLinked) process.exitCode = 2;
