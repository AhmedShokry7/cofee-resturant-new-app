// Restore the exact Zurich Auth redirect allow-list saved before the local
// OAuth rehearsal, while preserving any unrelated concurrent operator edits.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const ref = 'rvmrcmxktkfjaknohopv';
const temporaryRedirect = 'http://127.0.0.1:8767';
const privateDir = path.join(os.homedir(), '.supabase-migration-config');
function readEnv(file) {
  const values = new Map();
  for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    if (!line || /^\s*#/.test(line)) continue;
    const i = line.indexOf('=');
    if (i > 0) values.set(line.slice(0, i).trim(), line.slice(i + 1).trim());
  }
  return values;
}
function list(value) {
  if (typeof value !== 'string') throw new Error('Unexpected Auth allow-list type.');
  return value.split(',').map((entry) => entry.trim()).filter(Boolean);
}
const env = readEnv(path.join(privateDir, 'zurich-destination.env'));
if (env.get('DEST_PROJECT_REF') !== ref) throw new Error('Wrong Zurich project ref.');
const token = env.get('DEST_SUPABASE_ACCESS_TOKEN');
if (!token) throw new Error('Zurich management token missing.');
const backupPath = path.join(privateDir, 'zurich-auth-redirects-before-local-test.json');
const backup = JSON.parse(fs.readFileSync(backupPath, 'utf8'));
if (backup.project_ref !== ref || typeof backup.uri_allow_list !== 'string') throw new Error('Invalid saved Zurich redirect restore point.');
const expected = list(backup.uri_allow_list);
const endpoint = `https://api.supabase.com/v1/projects/${ref}/config/auth`;
const headers = { Authorization: `Bearer ${token}` };
async function read() {
  const response = await fetch(endpoint, { headers, signal: AbortSignal.timeout(20000) });
  if (!response.ok) throw new Error(`Zurich Auth read HTTP ${response.status}.`);
  return response.json();
}
const before = await read();
const current = list(before.uri_allow_list);
if (!current.includes(temporaryRedirect)) throw new Error('Expected temporary redirect is absent; no update made.');
const currentWithoutTemporary = current.filter((entry) => entry !== temporaryRedirect);
if (JSON.stringify([...currentWithoutTemporary].sort()) !== JSON.stringify([...expected].sort())) {
  throw new Error('Concurrent allow-list changes detected; no update made.');
}
const response = await fetch(endpoint, {
  method: 'PATCH',
  headers: { ...headers, 'Content-Type': 'application/json' },
  body: JSON.stringify({ uri_allow_list: backup.uri_allow_list }),
  signal: AbortSignal.timeout(30000),
});
if (!response.ok) throw new Error(`Zurich redirect restore HTTP ${response.status}.`);
const after = await read();
if (JSON.stringify(list(after.uri_allow_list)) !== JSON.stringify(expected)) throw new Error('Restored Zurich redirect allow-list read-back mismatch.');
console.log(JSON.stringify({ status: 'zurich_auth_redirects_restored', restored_allow_list_count: expected.length, temporary_redirect_removed: true, source_contacted: false, values_printed: false }));
