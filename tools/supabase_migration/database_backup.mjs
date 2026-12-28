// Encrypted, read-only source database capture and archive validation.
import { createCipheriv, createDecipheriv, createHash, randomBytes, scryptSync } from 'node:crypto';
import { spawn } from 'node:child_process';
import { createReadStream, createWriteStream, existsSync } from 'node:fs';
import { appendFile, mkdir, open, readFile, rename, rm, stat, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { Transform, Writable } from 'node:stream';
import { pipeline } from 'node:stream/promises';

const SOURCE = 'webzzasosevzymftgszn';
const MAGIC = Buffer.from('NCDB0001');
const root = resolve(import.meta.dirname, '../..');
const privateRoot = resolve(root, '.tmp/supabase-migration');
const bin = resolve(root, '.tmp/postgresql-17.12-portable/pgsql/bin');
const rolesSql = snapshot => `BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET TRANSACTION SNAPSHOT '${snapshot}';
SELECT pg_catalog.jsonb_build_object(
  'transaction_read_only', pg_catalog.current_setting('transaction_read_only'),
  'roles', (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(a) ORDER BY a.rolname) FROM pg_catalog.pg_authid a),
  'memberships', (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(m) ORDER BY m.roleid,m.member) FROM pg_catalog.pg_auth_members m),
  'settings', (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(s) ORDER BY s.setrole,s.setdatabase) FROM pg_catalog.pg_db_role_setting s)
);
COMMIT;`;
const pgNetSql = snapshot => `BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET TRANSACTION SNAPSHOT '${snapshot}';
SELECT pg_catalog.jsonb_build_object(
  'transaction_read_only', pg_catalog.current_setting('transaction_read_only'),
  'responses', COALESCE((SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(r)) FROM net._http_response r), '[]'::jsonb),
  'request_queue', COALESCE((SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(q)) FROM net.http_request_queue q), '[]'::jsonb),
  'request_queue_sequence', (SELECT pg_catalog.jsonb_build_object('last_value', s.last_value, 'is_called', s.is_called) FROM net.http_request_queue_id_seq s)
);
COMMIT;`;
const countsSql = snapshot => `BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET TRANSACTION SNAPSHOT '${snapshot}';
SELECT 'read_only|' || pg_catalog.current_setting('transaction_read_only');
SELECT pg_catalog.format('SELECT %L || ''|'' || count(*)::text FROM %I.%I;', n.nspname || '.' || c.relname, n.nspname, c.relname)
FROM pg_catalog.pg_class c JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
WHERE c.relkind IN ('r','p') AND NOT c.relispartition
  AND n.nspname NOT IN ('pg_catalog','information_schema') AND n.nspname !~ '^pg_toast'
ORDER BY n.nspname, c.relname \\gexec
SELECT pg_catalog.format('SELECT ''partition|'' || %L || ''|'' || %L || ''|'' || count(*)::text FROM %I.%I;', pn.nspname || '.' || p.relname, n.nspname || '.' || c.relname, n.nspname, c.relname)
FROM pg_catalog.pg_class c JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
JOIN pg_catalog.pg_inherits i ON i.inhrelid = c.oid
JOIN pg_catalog.pg_class p ON p.oid = i.inhparent
JOIN pg_catalog.pg_namespace pn ON pn.oid = p.relnamespace
WHERE c.relispartition AND c.relkind = 'r'
ORDER BY n.nspname, c.relname \\gexec
COMMIT;`;
const fixtureNetSql = snapshot => `BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET TRANSACTION SNAPSHOT '${snapshot}';
SELECT pg_catalog.jsonb_build_object('transaction_read_only', pg_catalog.current_setting('transaction_read_only'), 'responses', '[]'::jsonb, 'request_queue', '[]'::jsonb, 'request_queue_sequence', pg_catalog.jsonb_build_object('last_value', 0, 'is_called', false));
COMMIT;`;
const fixtureCountsSql = snapshot => `BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET TRANSACTION SNAPSHOT '${snapshot}';
SELECT 'read_only|' || pg_catalog.current_setting('transaction_read_only');
SELECT 'fixture.table_' || n::text || '|0' FROM pg_catalog.generate_series(1,324) n;
SELECT 'partition|fixture.table_1|fixture.child_' || n::text || '|0' FROM pg_catalog.generate_series(1,7) n;
COMMIT;`;
const fixtureSlowCountsSql = snapshot => `BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET TRANSACTION SNAPSHOT '${snapshot}';
SELECT pg_catalog.pg_sleep(5);
COMMIT;`;
const modes = {
  database: ['pg_dump.exe', ['--format=custom', '--lock-wait-timeout=10s', '--no-password', '--dbname=postgres']],
  roles: ['psql.exe', ['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1']],
  history: ['pg_dump.exe', ['--format=custom', '--schema=supabase_migrations', '--no-password', '--dbname=postgres']],
  pg_net_runtime: ['psql.exe', ['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1']],
  snapshot_counts: ['psql.exe', ['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1']],
};
function args(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i++) {
    if (!['--source-ref','--mode','--output'].includes(argv[i]) || !argv[i + 1]) throw new Error('Invalid arguments.');
    out[argv[i]] = argv[++i];
  }
  if (out['--source-ref'] !== SOURCE) throw new Error('Source identity mismatch.');
  if (!['capture','verify','test-counts','preflight','fixture-capture','fixture-verify','fixture-timeout'].includes(out['--mode'])) throw new Error('Invalid backup mode.');
  out['--output'] ??= '.tmp/supabase-migration/database-backup';
  const path = resolve(root, out['--output']);
  if (path === privateRoot || !path.startsWith(privateRoot + '\\')) throw new Error('Backup must stay under the private migration directory.');
  return { ...out, path };
}
function pgEnv(fixture = false) {
  if (fixture) {
    if (process.env.PGHOST !== '127.0.0.1' || process.env.PGPORT !== '55433' || process.env.PGUSER !== 'supabase_admin' || process.env.PGDATABASE !== 'postgres') throw new Error('Fixture connection identity mismatch.');
    return { ...process.env, PGSSLMODE:'disable', PGCONNECT_TIMEOUT:'5' };
  }
  const required = ['PGPASSWORD','MIGRATION_BACKUP_PASSPHRASE','PGSSLROOTCERT'];
  if (required.some(name => !process.env[name])) throw new Error('Database password or backup encryption key is unavailable.');
  if (process.env.PGHOST !== 'aws-0-ap-northeast-2.pooler.supabase.com' || process.env.PGPORT !== '5432' || process.env.PGUSER !== `postgres.${SOURCE}` || process.env.PGDATABASE !== 'postgres') throw new Error('Source database connection identity mismatch.');
  if (!existsSync(process.env.PGSSLROOTCERT)) throw new Error('Verified Seoul TLS root certificate is unavailable.');
  return { ...process.env, PGSSLMODE: 'verify-full', PGOPTIONS: '-c default_transaction_read_only=on', PGCONNECT_TIMEOUT: '10' };
}
function waitExit(child) {
  return new Promise((done, reject) => {
    child.once('error', reject);
    child.once('exit', (code, signal) => done({ code, signal }));
  });
}
async function assertReadOnly(env) {
  const child = spawn(join(bin, 'psql.exe'), ['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1','-c',"BEGIN; SELECT current_setting('transaction_read_only') || '|' || current_setting('default_transaction_read_only'); COMMIT;"], { env, stdio: ['ignore','pipe','pipe'], windowsHide: true });
  let result = '';
  child.stdout.on('data', bytes => { result += bytes.toString('utf8').slice(0, 100); });
  child.stderr.resume();
  const exit = await waitExit(child);
  if (exit.code !== 0 || result.trim() !== 'on|on') throw new Error('The source session did not verify its read-only transaction default.');
}
async function headerAndTag(path) {
  const size = (await stat(path)).size;
  if (size < 52) throw new Error('Encrypted archive is too short.');
  const handle = await open(path, 'r');
  const header = Buffer.alloc(36), tag = Buffer.alloc(16);
  try { await handle.read(header, 0, 36, 0); await handle.read(tag, 0, 16, size - 16); }
  finally { await handle.close(); }
  if (!header.subarray(0, 8).equals(MAGIC)) throw new Error('Encrypted archive magic mismatch.');
  return { size, salt: header.subarray(8, 24), nonce: header.subarray(24, 36), tag };
}
async function fileSha(path) {
  const hash = createHash('sha256');
  for await (const chunk of createReadStream(path)) hash.update(chunk);
  return hash.digest('hex');
}
async function capture(kind, directory, env, passphrase, snapshot, preflight = false, fixture = false, timeoutTest = false) {
  const [exe, baseArgs] = modes[kind];
  const argv = kind === 'roles' ? [...baseArgs, '-c', rolesSql(snapshot)]
    : kind === 'pg_net_runtime' ? [...baseArgs, '-c', fixture ? fixtureNetSql(snapshot) : pgNetSql(snapshot)]
    : kind === 'snapshot_counts' ? baseArgs
    : [...(fixture && kind === 'history' ? ['--format=custom','--schema=public','--no-password','--dbname=postgres'] : baseArgs), `--snapshot=${snapshot}`, ...(preflight && kind === 'database' ? ['--schema-only','--table=auth.users'] : [])];
  const path = join(directory, `${kind}.enc`);
  if (existsSync(path)) throw new Error(`${kind} archive already exists; verify it before recapturing.`);
  const partial = path + '.partial';
  if (existsSync(partial)) await rm(partial, { force: true }); // Interrupted encrypted stream only.
  const salt = randomBytes(16), nonce = randomBytes(12);
  const cipher = createCipheriv('aes-256-gcm', scryptSync(passphrase, salt, 32), nonce);
  const plainHash = createHash('sha256');
  let plainSize = 0;
  await writeFile(partial, Buffer.concat([MAGIC, salt, nonce]));
  const child = spawn(join(bin, exe), argv, { env, stdio: [kind === 'snapshot_counts' ? 'pipe' : 'ignore', 'pipe', 'pipe'], windowsHide: true });
  let diagnostic = '';
  child.stderr.on('data', bytes => { diagnostic += bytes.toString('utf8').slice(0, 8192 - diagnostic.length); }); // Private failure evidence only.
  if (kind === 'snapshot_counts') child.stdin.end(timeoutTest ? fixtureSlowCountsSql(snapshot) : fixture ? fixtureCountsSql(snapshot) : countsSql(snapshot));
  let timedOut = false;
  const timeout = setTimeout(() => { timedOut = true; child.kill(); }, timeoutTest ? 100 : 30 * 60 * 1000);
  try {
    const streaming = pipeline(child.stdout, new Transform({ transform(chunk, _, next) { plainHash.update(chunk); plainSize += chunk.length; next(null, chunk); } }), cipher, createWriteStream(partial, { flags: 'a' }));
    const [exit] = await Promise.all([waitExit(child), streaming]);
    if (exit.code !== 0) { await writeFile(join(directory,`${kind}.failure.log`),diagnostic); throw new Error(`${kind} export ${timedOut ? 'timed out' : `failed with code ${exit.code ?? 'signal'}`}; details retained privately.`); }
    await appendFile(partial, cipher.getAuthTag());
    await rename(partial, path);
    return { kind, file: `${kind}.enc`, snapshot_sha256: createHash('sha256').update(snapshot).digest('hex'), plaintext_size_bytes: plainSize, plaintext_sha256: plainHash.digest('hex'), encrypted_size_bytes: (await stat(path)).size, encrypted_sha256: await fileSha(path) };
  } catch (error) { await rm(partial, { force: true }); throw error; }
  finally { clearTimeout(timeout); }
}
async function beginSnapshot(env) {
  const child = spawn(join(bin, 'psql.exe'), ['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1'], { env, stdio: ['pipe','pipe','pipe'], windowsHide: true });
  child.stderr.resume();
  let buffer = '';
  const snapshot = await new Promise((resolveSnapshot, reject) => {
    const timer = setTimeout(() => reject(new Error('Read-only snapshot acquisition timed out.')), 30000);
    child.stdout.on('data', bytes => {
      buffer += bytes.toString('utf8');
      const match = buffer.match(/(?:^|\r?\n)on\|([A-Za-z0-9:_-]+)(?:\r?\n)/);
      if (match) { clearTimeout(timer); resolveSnapshot(match[1]); }
    });
    child.once('error', error => { clearTimeout(timer); reject(error); });
    child.once('exit', code => { clearTimeout(timer); reject(new Error(`Read-only snapshot session exited with code ${code}.`)); });
    child.stdin.write("BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;\nSELECT current_setting('transaction_read_only') || '|' || pg_catalog.pg_export_snapshot();\n");
  });
  const keepalive = setInterval(() => { if (!child.killed && child.exitCode === null) child.stdin.write('SELECT 1;\n'); }, 60000);
  return { id: snapshot, async close() { clearInterval(keepalive); const exitPromise = waitExit(child); child.stdin.end('ROLLBACK;\n'); await exitPromise; } };
}
async function verify(entry, directory, passphrase) {
  if (!modes[entry.kind] || entry.file !== `${entry.kind}.enc`) throw new Error('Manifest contains an unexpected archive.');
  const path = join(directory, entry.file);
  if ((await stat(path)).size !== entry.encrypted_size_bytes || await fileSha(path) !== entry.encrypted_sha256) throw new Error(`${entry.kind} ciphertext mismatch.`);
  const { size, salt, nonce, tag } = await headerAndTag(path);
  const decipher = createDecipheriv('aes-256-gcm', scryptSync(passphrase, salt, 32), nonce);
  decipher.setAuthTag(tag);
  const hash = createHash('sha256');
  let length = 0;
  const archive = ['database','history'].includes(entry.kind);
  const jsonChunks = [];
  await pipeline(createReadStream(path, { start: 36, end: size - 17 }), decipher, new Transform({ transform(chunk, _, next) { hash.update(chunk); length += chunk.length; if (!archive) jsonChunks.push(chunk); next(null, chunk); } }), new Writable({ write(_chunk, _encoding, next) { next(); } }));
  if (length !== entry.plaintext_size_bytes || hash.digest('hex') !== entry.plaintext_sha256) throw new Error(`${entry.kind} plaintext mismatch.`);
  if (!archive) {
    const content = Buffer.concat(jsonChunks).toString('utf8').trim();
    if (entry.kind === 'snapshot_counts') {
      const lines = content.split(/\r?\n/);
      if (lines.shift() !== 'read_only|on') throw new Error('Snapshot count session was not read-only.');
      const roots = lines.filter(line => !line.startsWith('partition|'));
      const children = lines.filter(line => line.startsWith('partition|'));
      const rootCounts = new Map(roots.map(line => { const split=line.lastIndexOf('|'); return [line.slice(0,split),Number(line.slice(split+1))]; }));
      const childSums = new Map();
      for (const line of children) {
        const match = line.match(/^partition\|([^|]+)\|([^|]+)\|(\d+)$/);
        if (!match) throw new Error('Partition count record is malformed.');
        childSums.set(match[1],(childSums.get(match[1])??0)+Number(match[3]));
      }
      if (roots.length !== 324 || rootCounts.size !== 324 || children.length !== 7 || [...childSums].some(([root,count]) => rootCounts.get(root)!==count)) throw new Error('Snapshot table or partition counts are incomplete or double counted.');
    } else {
      const parsed = JSON.parse(content);
      if (parsed.transaction_read_only !== 'on') throw new Error(`${entry.kind} export was not read-only.`);
      if (entry.kind === 'roles' && (!Array.isArray(parsed.roles) || !Array.isArray(parsed.memberships))) throw new Error('Role export is incomplete.');
      if (entry.kind === 'pg_net_runtime' && (!Array.isArray(parsed.responses) || !Array.isArray(parsed.request_queue) || !parsed.request_queue_sequence)) throw new Error('pg_net runtime export is incomplete.');
    }
  } else {
    const listDecipher = createDecipheriv('aes-256-gcm', scryptSync(passphrase, salt, 32), nonce);
    listDecipher.setAuthTag(tag);
    const child = spawn(join(bin, 'pg_restore.exe'), ['--list'], { stdio: ['pipe','ignore','pipe'], windowsHide: true });
    const exitPromise = waitExit(child);
    child.stderr.resume();
    try { await pipeline(createReadStream(path, { start: 36, end: size - 17 }), listDecipher, child.stdin); }
    catch (error) { if (!['EPIPE','EOF'].includes(error.code)) throw error; }
    const exit = await exitPromise;
    if (exit.code !== 0) throw new Error(`${entry.kind} pg_restore list failed.`);
  }
}
async function main() {
  const opt = args(process.argv.slice(2));
  const passphrase = process.env.MIGRATION_BACKUP_PASSPHRASE;
  if (!passphrase || passphrase.length < 20) throw new Error('Backup encryption key is unavailable.');
  const manifestPath = join(opt.path, 'manifest.json');
  if (opt['--mode'] === 'fixture-timeout') {
    const env = pgEnv(true);
    await assertReadOnly(env);
    if (existsSync(opt.path)) throw new Error('Timeout test requires a fresh directory.');
    await mkdir(opt.path,{recursive:true});
    const coordinator = await beginSnapshot(env);
    let rejected=false;
    try { await capture('snapshot_counts',opt.path,env,passphrase,coordinator.id,false,true,true); }
    catch (error) { if (!/timed out/.test(error.message)) throw error; rejected=true; }
    finally { await coordinator.close(); }
    if (!rejected || existsSync(join(opt.path,'snapshot_counts.enc')) || existsSync(join(opt.path,'snapshot_counts.enc.partial'))) throw new Error('Timed-out export was retained or accepted.');
    process.stdout.write(JSON.stringify({status:'fixture_timeout_verified',partial_removed:true,accepted_backup:false})+'\n');
    return;
  }
  if (opt['--mode'] === 'fixture-capture') {
    const env = pgEnv(true);
    await assertReadOnly(env);
    if (existsSync(opt.path)) throw new Error('Fixture capture requires a fresh directory.');
    await mkdir(opt.path,{recursive:true});
    const manifest = {source_project_ref:'isolated_fixture',fixture_only:true,complete:false,files:[],started_at_utc:new Date().toISOString()};
    await writeFile(manifestPath,JSON.stringify(manifest,null,2));
    const coordinator = await beginSnapshot(env);
    try {
      manifest.snapshot_sha256 = createHash('sha256').update(coordinator.id).digest('hex');
      for (const kind of ['database','roles','history','pg_net_runtime','snapshot_counts']) {
        const entry = await capture(kind,opt.path,env,passphrase,coordinator.id,false,true);
        manifest.files.push(entry);
        await writeFile(manifestPath,JSON.stringify(manifest,null,2));
      }
      manifest.complete=true;
      manifest.finished_at_utc=new Date().toISOString();
      await writeFile(manifestPath,JSON.stringify(manifest,null,2));
    } finally { await coordinator.close(); }
  }
  if (['fixture-capture','fixture-verify'].includes(opt['--mode'])) {
    const fixtureManifest=JSON.parse(await readFile(manifestPath,'utf8'));
    if (fixtureManifest.source_project_ref!=='isolated_fixture' || !fixtureManifest.fixture_only || !fixtureManifest.complete || fixtureManifest.files.length!==5 || !fixtureManifest.snapshot_sha256 || fixtureManifest.files.some(entry=>entry.snapshot_sha256!==fixtureManifest.snapshot_sha256)) throw new Error('Fixture manifest is incomplete or mixes snapshots.');
    for (const entry of fixtureManifest.files) await verify(entry,opt.path,passphrase);
    process.stdout.write(JSON.stringify({status:'fixture_orchestration_verified',files:5,complete_manifest:true,production_recovery_verified:false})+'\n');
    return;
  }
  if (opt['--mode'] === 'preflight') {
    const env = pgEnv();
    await assertReadOnly(env);
    if (existsSync(opt.path)) throw new Error('Preflight requires a fresh private directory.');
    await mkdir(opt.path, {recursive:true});
    const manifest = { source_project_ref: SOURCE, preflight_only: true, complete: false, started_at_utc: new Date().toISOString(), files: [] };
    await writeFile(manifestPath,JSON.stringify(manifest,null,2));
    const coordinator = await beginSnapshot(env);
    try {
      manifest.snapshot_sha256 = createHash('sha256').update(coordinator.id).digest('hex');
      for (const kind of ['database','roles','history','pg_net_runtime','snapshot_counts']) {
        const entry = await capture(kind,opt.path,env,passphrase,coordinator.id,true);
        await verify(entry,opt.path,passphrase);
        manifest.files.push(entry);
        await writeFile(manifestPath,JSON.stringify(manifest,null,2));
      }
      manifest.preflight_passed = true;
      manifest.finished_at_utc = new Date().toISOString();
      await writeFile(manifestPath,JSON.stringify(manifest,null,2));
      process.stdout.write(JSON.stringify({status:'all_capture_queries_preflight_verified',files:manifest.files.length,preflight_only:true,complete_backup:false})+'\n');
    } finally { await coordinator.close(); }
    return;
  }
  if (opt['--mode'] === 'test-counts') {
    const env = pgEnv();
    await assertReadOnly(env);
    if (existsSync(opt.path)) throw new Error('Count test requires a fresh private directory.');
    await mkdir(opt.path, {recursive:true});
    const coordinator = await beginSnapshot(env);
    try {
      const entry = await capture('snapshot_counts',opt.path,env,passphrase,coordinator.id);
      await verify(entry,opt.path,passphrase);
      process.stdout.write(JSON.stringify({status:'snapshot_count_query_verified',count_file_encrypted:true,plaintext_size_bytes:entry.plaintext_size_bytes})+'\n');
    } finally { await coordinator.close(); }
    return;
  }
  if (opt['--mode'] === 'capture') {
    const env = pgEnv();
    await assertReadOnly(env);
    await mkdir(opt.path, { recursive: true });
    const manifest = existsSync(manifestPath) ? JSON.parse(await readFile(manifestPath, 'utf8')) : { source_project_ref: SOURCE, source_pg_version: '17.11', client_pg_version: '17.12', capture_started_at_utc: new Date().toISOString(), encryption: 'AES-256-GCM / scrypt; passphrase protected locally by DPAPI', complete: false, files: [] };
    if (manifest.source_project_ref !== SOURCE) throw new Error('Existing manifest identifies a different source.');
    if (existsSync(manifestPath) && (manifest.files.length > 0 || manifest.complete)) throw new Error('A new snapshot cannot resume or recapture an existing export. Use a fresh empty output directory, then verify the prior backup separately.');
    if (!existsSync(manifestPath)) await writeFile(manifestPath, JSON.stringify(manifest, null, 2));
    const coordinator = await beginSnapshot(env);
    try {
      manifest.snapshot_strategy = 'one exported REPEATABLE READ READ ONLY snapshot imported by all five exports';
      manifest.snapshot_sha256 = createHash('sha256').update(coordinator.id).digest('hex');
      manifest.snapshot_acquired_at_utc = new Date().toISOString();
      await writeFile(manifestPath, JSON.stringify(manifest, null, 2));
      for (const kind of ['database','roles','history','pg_net_runtime','snapshot_counts']) {
        manifest.files.push(await capture(kind, opt.path, env, passphrase, coordinator.id));
        await writeFile(manifestPath, JSON.stringify(manifest, null, 2));
      }
      manifest.capture_completed_at_utc = new Date().toISOString();
      manifest.complete = true;
      await writeFile(manifestPath, JSON.stringify(manifest, null, 2));
    } finally { await coordinator.close(); }
  }
  if (!existsSync(manifestPath)) throw new Error('Backup manifest is missing.');
  const manifest = JSON.parse(await readFile(manifestPath, 'utf8'));
  if (manifest.source_project_ref !== SOURCE || !manifest.complete || manifest.files.length !== 5) throw new Error('Backup manifest is incomplete or identifies another source.');
  if (!manifest.snapshot_sha256 || manifest.files.some(entry => entry.snapshot_sha256 !== manifest.snapshot_sha256)) throw new Error('Backup files do not share one recorded snapshot.');
  for (const entry of manifest.files) await verify(entry, opt.path, passphrase);
  process.stdout.write(JSON.stringify({ status: 'archive_readable_and_hash_verified', source_project_ref: SOURCE, files_verified: manifest.files.length, full_restore_verified: false, manifest_path: manifestPath }) + '\n');
}
main().catch(error => { process.stderr.write(`database_backup: ${error.message}\n`); process.exitCode = 1; });
