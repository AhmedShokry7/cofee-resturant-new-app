// Authenticated read-only Zurich smoke check using existing local E2E users.
// Sign-in/logout touch only Zurich Auth session state. No business mutations;
// never prints emails, passwords, tokens, response bodies, or identifiers.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const REF = 'rvmrcmxktkfjaknohopv';
function parse(file) {
  const result = new Map();
  for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    if (!line || /^\s*#/.test(line)) continue;
    const index = line.indexOf('=');
    if (index < 1) continue;
    let value = line.slice(index + 1).trim();
    if (value.length > 1 &&
        ((value.startsWith('"') && value.endsWith('"')) ||
         (value.startsWith("'") && value.endsWith("'")))) value = value.slice(1, -1);
    result.set(line.slice(0, index).trim(), value);
  }
  return result;
}
const project = parse(path.join(os.homedir(), '.supabase-migration-config', 'zurich-destination.env'));
const users = parse('.env.phase2.local');
if (project.get('DEST_PROJECT_REF') !== REF ||
    project.get('DEST_SUPABASE_URL') !== `https://${REF}.supabase.co` ||
    !project.get('DEST_PUBLISHABLE_KEY') ||
    project.get('DEST_PUBLISHABLE_KEY').startsWith('eyJ')) {
  throw new Error('Private Zurich public connection config is invalid.');
}
const base = project.get('DEST_SUPABASE_URL');
const key = project.get('DEST_PUBLISHABLE_KEY');
const managementToken = project.get('DEST_SUPABASE_ACCESS_TOKEN');
const accounts = [
  { role: 'customer', email: users.get('E2E_CUSTOMER_EMAIL'), password: users.get('E2E_CUSTOMER_PASSWORD') },
  { role: 'admin', email: users.get('E2E_ADMIN_EMAIL'), password: users.get('E2E_ADMIN_PASSWORD') },
  { role: 'test_user_a', email: users.get('TEST_USER_EMAIL'), password: users.get('TEST_USER_PASSWORD') },
  { role: 'test_user_b', email: users.get('TEST_USER_B_EMAIL'), password: users.get('TEST_USER_B_PASSWORD') },
];
const out = [];
const get = async (url, token) => fetch(url, {
  headers: { apikey: key, Authorization: `Bearer ${token}`, Accept: 'application/json' },
  signal: AbortSignal.timeout(15000),
});
for (const account of accounts) {
  if (!account.email || !account.password || /^__.*__$/.test(account.password)) {
    out.push({ role: account.role, status: 'local_test_credentials_missing' });
    continue;
  }
  let token;
  try {
    const login = await fetch(`${base}/auth/v1/token?grant_type=password`, {
      method: 'POST',
      headers: { apikey: key, 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: account.email, password: account.password }),
      signal: AbortSignal.timeout(15000),
    });
    if (!login.ok) {
      let userExists = null;
      if (managementToken) {
        try {
          const escapedEmail = account.email.replaceAll("'", "''");
          const audit = await fetch(`https://api.supabase.com/v1/projects/${REF}/database/query`, {
            method: 'POST',
            headers: { Authorization: `Bearer ${managementToken}`, 'Content-Type': 'application/json' },
            body: JSON.stringify({
              query: `BEGIN READ ONLY; SELECT EXISTS (SELECT 1 FROM auth.users WHERE lower(email)=lower('${escapedEmail}')) AS present; ROLLBACK;`,
            }),
            signal: AbortSignal.timeout(15000),
          });
          if (audit.ok) {
            const rows = await audit.json();
            userExists = Array.isArray(rows) ? rows[0]?.present === true : null;
          }
        } catch { /* do not turn a read-only audit failure into a write */ }
      }
      out.push({ role: account.role, sign_in_http: login.status, user_exists: userExists, authenticated: false });
      continue;
    }
    const session = await login.json();
    token = session.access_token;
    if (!token || !session.user?.id) throw new Error('Incomplete Auth session.');
    const profile = await get(`${base}/auth/v1/user`, token);
    const probes = [];
    for (const endpoint of [
      '/rest/v1/products?select=id&limit=1',
      '/rest/v1/categories?select=id&limit=1',
      '/rest/v1/rpc/active_branches',
    ]) {
      const response = await get(`${base}${endpoint}`, token);
      probes.push({ name: endpoint.split('/').at(-1).split('?')[0], http: response.status });
      await response.body?.cancel();
    }
    out.push({ role: account.role, sign_in_http: login.status, user_http: profile.status, authenticated: profile.ok, read_probes: probes });
  } catch (error) {
    out.push({ role: account.role, status: String(error?.name || 'request_error'), authenticated: false });
  } finally {
    if (token) {
      try {
        await fetch(`${base}/auth/v1/logout`, {
          method: 'POST',
          headers: { apikey: key, Authorization: `Bearer ${token}` },
          signal: AbortSignal.timeout(10000),
        });
      } catch { /* token expires naturally if logout is unavailable */ }
    }
  }
}
console.log(JSON.stringify({ status: 'zurich_authenticated_readonly_smoke', project: REF, accounts: out, secrets_printed: false, business_writes: false }));
if (out.some((x) => x.authenticated !== true || (x.read_probes || []).some((p) => p.http !== 200))) process.exitCode = 1;
