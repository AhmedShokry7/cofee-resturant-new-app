// Supported Storage and GoTrue Admin API cleanup after the SQL operational purge.
// Plan by default. --execute requires explicit target and a verified empty DB.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

const project = 'webzzasosevzymftgszn';
const recovery = 'C:/Users/Ahmed/.codex/recovery/new-coffee-reset-20261209';
const execute = process.argv.includes('--execute');
const env = Object.fromEntries(readFileSync(resolve('.env'), 'utf8').split(/\r?\n/)
  .filter(line => /^[A-Za-z_][A-Za-z_0-9]*=/.test(line))
  .map(line => { const cut = line.indexOf('='); return [line.slice(0, cut), line.slice(cut + 1).trim().replace(/^['"]|['"]$/g, '')]; }));
env.SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;
if (env.SUPABASE_URL?.replace(/\/$/, '') !== `https://${project}.supabase.co` || !env.SUPABASE_SERVICE_ROLE_KEY || !env.PASSWORD) {
  throw Error('Expected project URL or required local credentials unavailable');
}
if (execute && (process.env.NEW_COFFEE_RESET_TARGET !== project || process.env.NEW_COFFEE_DB_PURGE_COMPLETE !== 'verified')) {
  throw Error('Explicit target and verified DB purge gate required');
}
const backup = JSON.parse(readFileSync(`${recovery}/fresh-backup-verification.json`, 'utf8'));
if (backup.project_ref !== project || backup.storage_objects !== 76 || backup.storage_hash_mismatches !== 0 ||
    !backup.auth_users_entry || !backup.migration_history_entry) throw Error('Fresh backup verification gate failed');
const digest = createHash('sha256').update(readFileSync(backup.db_archive)).digest('hex').toUpperCase();
if (digest !== backup.db_sha256) throw Error('Fresh database archive hash changed');
const manifest = JSON.parse(readFileSync(`${backup.storage_dir}/manifest.json`, 'utf8'));
if (manifest.length !== backup.storage_objects) throw Error('Storage backup manifest count changed');
for (const object of manifest) {
  const bytes = readFileSync(resolve(backup.storage_dir, object.local_file));
  if (bytes.length !== object.bytes || createHash('sha256').update(bytes).digest('hex').toUpperCase() !== object.sha256.toUpperCase()) {
    throw Error('Storage backup object hash changed');
  }
}
const ownerAvatar = readFileSync(`${recovery}/owner-avatar-path.txt`, 'utf8').trim();
if (manifest.filter(x => x.bucket === 'avatars' && x.path === ownerAvatar).length !== 1) throw Error('Owner avatar absent from backup');
const checkpointPath = `${recovery}/auth-storage-cleanup-checkpoint.json`;
let checkpoint = existsSync(checkpointPath) ? JSON.parse(readFileSync(checkpointPath, 'utf8')) : null;
const headers = { apikey: env.SUPABASE_SERVICE_ROLE_KEY, Authorization: `Bearer ${env.SUPABASE_SERVICE_ROLE_KEY}`, 'Content-Type': 'application/json' };
const base = `https://${project}.supabase.co`;
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));
async function api(path, options = {}) {
  for (let attempt = 0; attempt < 4; attempt++) {
    try {
      const response = await fetch(`${base}${path}`, { ...options, headers, signal: AbortSignal.timeout(45000) });
      if (response.ok) return response.status === 204 ? null : response.json();
      if ((response.status === 429 || response.status >= 500) && attempt < 3) { await sleep(1500 * 2 ** attempt); continue; }
      throw Error(`Supabase API HTTP ${response.status}`);
    } catch (error) {
      if (attempt === 3 || /Supabase API HTTP/.test(error.message)) throw error;
      await sleep(1500 * 2 ** attempt);
    }
  }
}
async function listBucket(bucket, prefix = '') {
  const all = [];
  for (let offset = 0;; offset += 1000) {
    const page = await api(`/storage/v1/object/list/${encodeURIComponent(bucket)}`, {
      method: 'POST', body: JSON.stringify({ prefix, limit: 1000, offset, sortBy: { column: 'name', order: 'asc' } }),
    });
    if (!Array.isArray(page)) throw Error('Storage list response changed');
    for (const entry of page) {
      if (!entry.name || entry.name.includes('/') || entry.name === '.' || entry.name === '..') throw Error('Unexpected Storage name');
      const path = prefix ? `${prefix}/${entry.name}` : entry.name;
      if (entry.id == null) all.push(...await listBucket(bucket, path)); else all.push(path);
    }
    if (page.length < 1000) break;
  }
  return all;
}
async function authUsers() {
  const all = [];
  for (let page = 1;; page++) {
    const result = await api(`/auth/v1/admin/users?page=${page}&per_page=1000`);
    const users = Array.isArray(result) ? result : result.users;
    if (!Array.isArray(users)) throw Error('Auth list response changed');
    all.push(...users.map(x => ({ id: x.id, email: x.email?.toLowerCase() })));
    if (users.length < 1000) break;
  }
  return all;
}
function sqlValue(query) {
  const cmd = resolve('.tmp/postgres-tools/bin/psql.exe');
  const r = spawnSync(cmd, ['-X', '-t', '-A', '-v', 'ON_ERROR_STOP=1', '-h', `db.${project}.supabase.co`, '-U', 'postgres', '-d', 'postgres', '-c', query],
    { encoding: 'utf8', env: { ...process.env, PGPASSWORD: env.PASSWORD, PGCONNECT_TIMEOUT: '15' }, timeout: 30000 });
  if (r.status !== 0) throw Error('Database preflight failed');
  return r.stdout.trim();
}
const ownerId = sqlValue("select id from auth.users where lower(email)='admin@test.local'");
if (!/^[0-9a-f-]{36}$/.test(ownerId)) throw Error('Owner UUID preflight failed');
const users = await authUsers();
if (users.filter(u => u.email === 'admin@test.local' && u.id === ownerId).length !== 1) throw Error('Owner Auth mismatch');
const expected = new Set(manifest.map(x => `${x.bucket}/${x.path}`));
const buckets = ['avatars', 'invoice-documents', 'product-images'];
const live = new Set();
for (const bucket of buckets) for (const path of await listBucket(bucket)) live.add(`${bucket}/${path}`);
for (const object of live) if (!expected.has(object)) throw Error('Unexpected Storage object; cleanup aborted');
if (live.size > 76) throw Error('Storage count exceeds backed-up inventory');
if (!live.has(`avatars/${ownerAvatar}`)) throw Error('Owner avatar missing from live Storage');
if (!checkpoint) {
  if (users.length !== 16 || live.size !== 76) throw Error('Initial Auth/Storage inventory changed');
  checkpoint = { project, owner_id: ownerId, initial_user_ids: users.filter(u => u.id !== ownerId).map(u => u.id).sort(),
    initial_storage: [...live].sort(), removed_storage: [], removed_users: [] };
  if (execute) writeFileSync(checkpointPath, JSON.stringify(checkpoint, null, 2));
} else if (checkpoint.project !== project || checkpoint.owner_id !== ownerId || checkpoint.initial_user_ids.length !== 15) {
  throw Error('Cleanup checkpoint identity mismatch');
}
const oldIds = new Set(checkpoint.initial_user_ids);
for (const u of users) if (u.id !== ownerId && !oldIds.has(u.id)) throw Error('Unexpected Auth user; cleanup aborted');
const removeByBucket = Object.fromEntries(buckets.map(bucket => [bucket, manifest.filter(x => x.bucket === bucket &&
  !(bucket === 'avatars' && x.path === ownerAvatar)).map(x => x.path)]));
console.log(JSON.stringify({ project, owner_preserved: true, auth_users_to_remove: users.length - 1,
  storage_objects_to_remove: [...live].filter(x => x !== `avatars/${ownerAvatar}`).length,
  buckets: Object.fromEntries(buckets.map(b => [b, removeByBucket[b].length])) }));
if (!execute) process.exit(0);
if (sqlValue("select count(*) from orders.orders") !== '0' || sqlValue("select count(*) from core.branches") !== '0' ||
    sqlValue("select count(*) from catalog.products") !== '0') throw Error('Operational DB purge not verified');
for (const bucket of buckets) {
  const paths = removeByBucket[bucket];
  for (let offset = 0; offset < paths.length; offset += 20) {
    const chunk = paths.slice(offset, offset + 20).filter(path => live.has(`${bucket}/${path}`));
    if (!chunk.length) continue;
    await api(`/storage/v1/object/${encodeURIComponent(bucket)}`, { method: 'DELETE', body: JSON.stringify({ prefixes: chunk }) });
    const after = new Set(await listBucket(bucket));
    if (chunk.some(path => after.has(path))) throw Error('Storage removal verification failed');
    checkpoint.removed_storage.push(...chunk.map(path => `${bucket}/${path}`));
    writeFileSync(checkpointPath, JSON.stringify(checkpoint, null, 2));
  }
}
const remainingStorage = [];
for (const bucket of buckets) for (const path of await listBucket(bucket)) remainingStorage.push(`${bucket}/${path}`);
if (remainingStorage.length !== 1 || remainingStorage[0] !== `avatars/${ownerAvatar}`) throw Error('Storage final verification failed');
for (const user of users.filter(u => u.id !== ownerId)) {
  await api(`/auth/v1/admin/users/${encodeURIComponent(user.id)}`, { method: 'DELETE' });
  const after = await authUsers();
  if (after.some(u => u.id === user.id)) throw Error('Auth removal verification failed');
  checkpoint.removed_users.push(user.id);
  writeFileSync(checkpointPath, JSON.stringify(checkpoint, null, 2));
}
const finalUsers = await authUsers();
if (finalUsers.length !== 1 || finalUsers[0].id !== ownerId) throw Error('Owner-only Auth verification failed');
console.log('Storage cleanup and Auth deletion verified; Owner preserved.');
