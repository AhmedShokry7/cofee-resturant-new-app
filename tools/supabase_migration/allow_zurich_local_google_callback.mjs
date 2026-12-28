// Add a single localhost redirect for the isolated Zurich OAuth browser test.
// The exact previous Auth allow-list is saved outside Git for restoration.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const ref = 'rvmrcmxktkfjaknohopv';
const redirect = 'http://127.0.0.1:8767';
const privateDir = path.join(os.homedir(), '.supabase-migration-config');
const env = new Map();
for (const line of fs.readFileSync(path.join(privateDir, 'zurich-destination.env'), 'utf8').split(/\r?\n/)) {
  if (!line || /^\s*#/.test(line)) continue;
  const i = line.indexOf('=');
  if (i > 0) env.set(line.slice(0, i).trim(), line.slice(i + 1));
}
if (env.get('DEST_PROJECT_REF') !== ref) throw new Error('Wrong Zurich project ref.');
const token = env.get('DEST_SUPABASE_ACCESS_TOKEN');
if (!token) throw new Error('Zurich management token missing.');
const backup = path.join(privateDir, 'zurich-auth-redirects-before-local-test.json');
if (fs.existsSync(backup)) throw new Error('Existing redirect restore point found; inspect before proceeding.');
const endpoint = `https://api.supabase.com/v1/projects/${ref}/config/auth`;
const headers = { Authorization: `Bearer ${token}` };
async function read() {
  const response = await fetch(endpoint, { headers, signal: AbortSignal.timeout(20000) });
  if (!response.ok) throw new Error(`Zurich Auth read HTTP ${response.status}.`);
  return response.json();
}
const before = await read();
if (before.external_google_enabled !== true) throw new Error('Zurich Google Auth is not enabled.');
if (typeof before.uri_allow_list !== 'string') throw new Error('Unexpected Auth URI allow-list type.');
fs.writeFileSync(backup, JSON.stringify({ project_ref: ref, uri_allow_list: before.uri_allow_list }, null, 2), { mode: 0o600, flag: 'wx' });
const current = before.uri_allow_list.split(',').map((value) => value.trim()).filter(Boolean);
const next = current.includes(redirect) ? current : [...current, redirect];
if (next.length !== current.length) {
  const response = await fetch(endpoint, {
    method: 'PATCH',
    headers: { ...headers, 'Content-Type': 'application/json' },
    body: JSON.stringify({ uri_allow_list: next.join(',') }),
    signal: AbortSignal.timeout(30000),
  });
  if (!response.ok) throw new Error(`Zurich redirect update HTTP ${response.status}.`);
}
const after = await read();
const afterList = typeof after.uri_allow_list === 'string' ? after.uri_allow_list.split(',').map((value) => value.trim()).filter(Boolean) : [];
if (!afterList.includes(redirect)) throw new Error('Local OAuth redirect read-back failed.');
console.log(JSON.stringify({ status: 'zurich_local_oauth_redirect_added', redirect_added: true, prior_allowlist_count: current.length, current_allowlist_count: afterList.length, source_contacted: false, values_printed: false }));
