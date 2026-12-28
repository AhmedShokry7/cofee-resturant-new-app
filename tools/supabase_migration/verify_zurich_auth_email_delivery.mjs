// Sends one password-recovery email only for the operator-supplied address,
// after a read-only check confirms it is an existing Zurich Auth user.
// The link is not consumed and no password/account settings are changed.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const REF = 'rvmrcmxktkfjaknohopv';
const email = process.env.ZURICH_AUTH_TEST_EMAIL;
if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new Error('Operator email not supplied.');
const file = path.join(os.homedir(), '.supabase-migration-config', 'zurich-destination.env');
const env = new Map();
for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
  const i = line.indexOf('=');
  if (i > 0 && !line.startsWith('#')) env.set(line.slice(0, i).trim(), line.slice(i + 1));
}
if (env.get('DEST_PROJECT_REF') !== REF || env.get('DEST_SUPABASE_URL') !== `https://${REF}.supabase.co`) {
  throw new Error('Private Zurich project identity mismatch.');
}
const admin = env.get('DEST_SUPABASE_ACCESS_TOKEN');
const anon = env.get('DEST_PUBLISHABLE_KEY');
if (!admin || !anon) throw new Error('Private Zurich credentials missing.');
const escaped = email.replaceAll("'", "''");
const lookup = await fetch(`https://api.supabase.com/v1/projects/${REF}/database/query`, {
  method: 'POST',
  headers: { Authorization: `Bearer ${admin}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ query: `BEGIN READ ONLY; SELECT EXISTS (SELECT 1 FROM auth.users WHERE lower(email)=lower('${escaped}')) AS present; ROLLBACK;` }),
  signal: AbortSignal.timeout(15000),
});
if (!lookup.ok) throw new Error(`Zurich Auth user preflight HTTP ${lookup.status}.`);
const rows = await lookup.json();
if (!Array.isArray(rows) || rows[0]?.present !== true) {
  console.log(JSON.stringify({ status: 'auth_email_not_sent', reason: 'operator_user_not_present_in_zurich', email_printed: false }));
  process.exit(2);
}
const response = await fetch(`${env.get('DEST_SUPABASE_URL')}/auth/v1/recover`, {
  method: 'POST',
  headers: { apikey: anon, 'Content-Type': 'application/json' },
  body: JSON.stringify({ email }),
  signal: AbortSignal.timeout(20000),
});
if (!response.ok) {
  console.log(JSON.stringify({ status: 'auth_email_request_failed', http: response.status, email_printed: false }));
  process.exit(1);
}
console.log(JSON.stringify({ status: 'auth_recovery_email_accepted', project: REF, email_printed: false, account_changed: false }));
