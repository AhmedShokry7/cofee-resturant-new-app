// One Zurich-only email/password login + logout probe. Credentials stay in
// local files and memory; session tokens are never written or printed.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

function parseEnv(file) {
  const values = new Map();
  for (let line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    if (!line || /^\s*#/.test(line)) continue;
    const i = line.indexOf('=');
    if (i < 1) continue;
    let value = line.slice(i + 1).trim();
    if ((value.startsWith('"') && value.endsWith('"')) || (value.startsWith("'") && value.endsWith("'"))) value = value.slice(1, -1);
    values.set(line.slice(0, i).trim(), value);
  }
  return values;
}
const root = process.cwd();
const appEnv = parseEnv(path.join(root, '.env'));
const destination = parseEnv(path.join(os.homedir(), '.supabase-migration-config', 'zurich-destination.env'));
const ref = 'rvmrcmxktkfjaknohopv';
const base = destination.get('DEST_SUPABASE_URL');
const key = destination.get('DEST_PUBLISHABLE_KEY');
const password = appEnv.get('PASSWORD');
const email = 'ahmedshokry8001@gmail.com';
if (destination.get('DEST_PROJECT_REF') !== ref || base !== `https://${ref}.supabase.co` || !key || !password) {
  throw new Error('Private Zurich login inputs are incomplete.');
}

const response = await fetch(`${base}/auth/v1/token?grant_type=password`, {
  method: 'POST',
  headers: { apikey: key, 'Content-Type': 'application/json' },
  body: JSON.stringify({ email, password }),
  signal: AbortSignal.timeout(20000),
});
if (!response.ok) {
  await response.body?.cancel();
  console.log(JSON.stringify({ status: 'zurich_owner_password_login_failed', http_status: response.status, values_printed: false }));
  process.exit(2);
}
const session = await response.json();
if (typeof session.access_token !== 'string' || !session.user?.id) throw new Error('Zurich login response incomplete.');
let userMatches = false;
let logoutStatus = 0;
try {
  const userResponse = await fetch(`${base}/auth/v1/user`, {
    headers: { apikey: key, Authorization: `Bearer ${session.access_token}` },
    signal: AbortSignal.timeout(20000),
  });
  if (userResponse.ok) {
    const user = await userResponse.json();
    userMatches = String(user.email ?? '').toLowerCase() === email && user.id === session.user.id;
  } else {
    await userResponse.body?.cancel();
  }
} finally {
  const logout = await fetch(`${base}/auth/v1/logout`, {
    method: 'POST',
    headers: { apikey: key, Authorization: `Bearer ${session.access_token}` },
    signal: AbortSignal.timeout(20000),
  });
  logoutStatus = logout.status;
  await logout.body?.cancel();
}
console.log(JSON.stringify({
  status: userMatches && (logoutStatus === 204 || logoutStatus === 200)
    ? 'zurich_owner_password_login_logout_passed'
    : 'zurich_owner_password_login_logout_incomplete',
  login_succeeded: true,
  user_identity_matches: userMatches,
  session_logout_http_status: logoutStatus,
  session_token_saved: false,
  values_printed: false,
  source_contacted: false,
}));
