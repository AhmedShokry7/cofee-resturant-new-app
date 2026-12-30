// Encrypted, project-pinned recovery backup for Zurich AI Agent changes.
// This tool is deliberately separate from Seoul/source backup utilities.
import { createCipheriv, createDecipheriv, createHash, randomBytes, scryptSync, timingSafeEqual } from 'node:crypto';
import { createReadStream, createWriteStream, existsSync } from 'node:fs';
import { mkdir, readFile, stat, writeFile } from 'node:fs/promises';
import { spawn } from 'node:child_process';
import { join, resolve } from 'node:path';
import { Transform } from 'node:stream';
import { pipeline } from 'node:stream/promises';

const REF = 'rvmrcmxktkfjaknohopv';
const REGION = 'eu-central-2';
const root = resolve(import.meta.dirname, '../..');
const pgBin = join(root, '.tmp/postgresql-17.12-portable/pgsql/bin');
const magic = Buffer.from('NZAI0001');
const requiredFunctions = [
  'ai-assistant',
  'admin-ai-agent',
  'admin-ai-learning-dispatcher',
  'admin-ai-learning-worker',
];

function assertEnvironment() {
  if (process.env.DEST_PROJECT_REF !== REF ||
      process.env.DEST_SUPABASE_URL !== `https://${REF}.supabase.co`) {
    throw new Error('Zurich project identity mismatch.');
  }
  const sessionPooler = process.env.PGUSER === `postgres.${REF}` &&
    /^[a-z0-9.-]+\.pooler\.supabase\.com$/i.test(process.env.PGHOST ?? '');
  const directEndpoint = process.env.PGUSER === 'postgres' &&
    process.env.PGHOST === `db.${REF}.supabase.co`;
  if ((!sessionPooler && !directEndpoint) ||
      process.env.PGPORT !== '5432' || process.env.PGDATABASE !== 'postgres' ||
      process.env.PGSSLMODE !== 'verify-full' ||
      !process.env.PGPASSWORD || !process.env.PGSSLROOTCERT ||
      !process.env.DEST_SUPABASE_ACCESS_TOKEN ||
      !process.env.MIGRATION_BACKUP_PASSPHRASE) {
    throw new Error('Verified Zurich TLS connection, management token, or recovery key unavailable.');
  }
  if (process.env.MIGRATION_BACKUP_PASSPHRASE.length < 40) {
    throw new Error('Recovery key has an invalid length.');
  }
  if (!existsSync(join(pgBin, 'pg_dump.exe')) ||
      !existsSync(join(pgBin, 'pg_restore.exe')) ||
      !existsSync(process.env.PGSSLROOTCERT)) {
    throw new Error('Pinned PostgreSQL 17.12 tools or TLS root certificate unavailable.');
  }
}

const sha = (bytes) => createHash('sha256').update(bytes).digest('hex');
async function fileSha(path) {
  const hash = createHash('sha256');
  for await (const chunk of createReadStream(path)) hash.update(chunk);
  return hash.digest('hex');
}
function seal(bytes) {
  const salt = randomBytes(16), nonce = randomBytes(12);
  const key = scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE, salt, 32);
  const cipher = createCipheriv('aes-256-gcm', key, nonce);
  try { return Buffer.concat([magic, salt, nonce, cipher.update(bytes), cipher.final(), cipher.getAuthTag()]); }
  finally { key.fill(0); }
}
function unseal(bytes) {
  if (bytes.length < 52 || !bytes.subarray(0, 8).equals(magic)) throw new Error('Encrypted backup format mismatch.');
  const key = scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE, bytes.subarray(8, 24), 32);
  const decipher = createDecipheriv('aes-256-gcm', key, bytes.subarray(24, 36));
  decipher.setAuthTag(bytes.subarray(-16));
  try { return Buffer.concat([decipher.update(bytes.subarray(36, -16)), decipher.final()]); }
  finally { key.fill(0); }
}
async function fetchProject() {
  const response = await fetch(`https://api.supabase.com/v1/projects/${REF}`, {
    headers: { Authorization: `Bearer ${process.env.DEST_SUPABASE_ACCESS_TOKEN}` },
    signal: AbortSignal.timeout(20000),
  });
  if (!response.ok) throw new Error(`Zurich Management API returned HTTP ${response.status}.`);
  const project = await response.json();
  if (project.ref !== REF || project.region !== REGION || project.status !== 'ACTIVE_HEALTHY') {
    throw new Error('Zurich Management API identity or health check failed.');
  }
  return project;
}
async function fetchFunctions() {
  const response = await fetch(`https://api.supabase.com/v1/projects/${REF}/functions`, {
    headers: { Authorization: `Bearer ${process.env.DEST_SUPABASE_ACCESS_TOKEN}` },
    signal: AbortSignal.timeout(20000),
  });
  if (!response.ok) throw new Error(`Zurich function inventory returned HTTP ${response.status}.`);
  const payload = await response.json();
  const functions = Array.isArray(payload) ? payload : payload.functions;
  if (!Array.isArray(functions)) throw new Error('Zurich function inventory response is malformed.');
  const selected = requiredFunctions.map((slug) => {
    const found = functions.find((entry) => entry.slug === slug);
    if (!found || found.status !== 'ACTIVE') throw new Error(`Required active function is missing: ${slug}.`);
    return found;
  });
  return selected;
}
async function checkDatabaseIdentity() {
  const pgEnv = {
    ...process.env,
    PGOPTIONS: '-c default_transaction_read_only=on',
    PGCONNECT_TIMEOUT: '15',
  };
  const child = spawn(join(pgBin, 'psql.exe'), [
    '-X', '-w', '-q', '-A', '-t', '-v', 'ON_ERROR_STOP=1',
    '-c', "BEGIN READ ONLY; SELECT current_setting('transaction_read_only') || '|' || current_database() || '|' || current_user || '|' || current_setting('server_version'); COMMIT;",
  ], { env: pgEnv, stdio: ['ignore', 'pipe', 'ignore'], windowsHide: true });
  let output = '';
  child.stdout.on('data', (bytes) => { output += bytes.toString('utf8').slice(0, 256); });
  const code = await new Promise((done, reject) => {
    child.once('error', reject);
    child.once('close', done);
  });
  if (code !== 0) throw new Error('Zurich read-only PostgreSQL identity probe failed.');
  const [readOnly, database, user, version] = output.trim().split('|');
  // Session-pooler logins use postgres.<project-ref>, while PostgreSQL reports
  // the mapped database role as `postgres` in current_user.
  if (readOnly !== 'on' || database !== 'postgres' || user !== 'postgres' || !version.startsWith('17.')) {
    throw new Error('Zurich PostgreSQL identity, version, or read-only check failed.');
  }
  return version;
}
async function beginReadOnlySnapshot() {
  const pgEnv = {
    ...process.env,
    PGOPTIONS: '-c default_transaction_read_only=on',
    PGCONNECT_TIMEOUT: '15',
  };
  const child = spawn(join(pgBin, 'psql.exe'), [
    '-X', '-w', '-q', '-A', '-t', '-v', 'ON_ERROR_STOP=1',
  ], { env: pgEnv, stdio: ['pipe', 'pipe', 'ignore'], windowsHide: true });
  let buffer = '';
  const snapshot = await new Promise((done, reject) => {
    const timeout = setTimeout(() => {
      child.kill();
      reject(new Error('Read-only snapshot acquisition timed out.'));
    }, 20000);
    child.stdout.on('data', (bytes) => {
      buffer += bytes.toString('utf8');
      const match = buffer.match(/(?:^|\r?\n)on\|([A-Za-z0-9:_-]+)(?:\r?\n)/);
      if (match) { clearTimeout(timeout); done(match[1]); }
    });
    child.once('error', (error) => { clearTimeout(timeout); reject(error); });
    child.once('close', (code) => {
      clearTimeout(timeout);
      reject(new Error(`Snapshot coordinator exited with code ${code}.`));
    });
    child.stdin.write('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;\n');
    child.stdin.write("SELECT current_setting('transaction_read_only') || '|' || pg_catalog.pg_export_snapshot();\n");
  });
  return {
    id: snapshot,
    async close() {
      if (child.exitCode !== null) return;
      child.stdin.end('ROLLBACK;\n');
      await new Promise((done) => child.once('close', done));
    },
  };
}
async function readActivitySample(pgEnv) {
  const sql = `select case when a.application_name = 'pg_dump' then 'pg_dump' when a.application_name = 'zurich_ai_public_diag' then 'diagnostic' else 'other' end || '|' || case when a.query ilike '%pg_subscription%' then 'subscriptions_catalog' when a.query ilike '%pg_publication%' then 'publications_catalog' when a.query ilike '%pg_depend%' then 'dependency_catalog' when a.query ilike '%pg_attribute%' then 'attribute_catalog' when a.query ilike '%pg_class%' then 'relation_catalog' when a.query ilike '%pg_proc%' then 'function_catalog' when a.query ilike '%pg_namespace%' then 'namespace_catalog' when a.query ilike '%pg_extension%' then 'extension_catalog' when a.query ilike 'begin%' then 'begin_transaction' else 'other' end || '|' || coalesce(a.state, 'unknown') || '|' || coalesce(a.wait_event_type, 'none') || '|' || case when a.wait_event_type = 'Lock' then coalesce(a.wait_event, 'unknown') else 'redacted' end || '|' || (cardinality(pg_catalog.pg_blocking_pids(a.pid)) > 0)::text || '|' || exists(select 1 from pg_catalog.pg_locks lock_row where lock_row.pid = a.pid and not lock_row.granted)::text || '|' || coalesce(greatest(0, extract(epoch from (clock_timestamp() - a.query_start))::integer), 0)::text from pg_catalog.pg_stat_activity a where a.usename = current_user and a.pid <> pg_catalog.pg_backend_pid() order by a.backend_start limit 8`;
  const child = spawn(join(pgBin, 'psql.exe'), [
    '-X', '-w', '-q', '-A', '-t', '-v', 'ON_ERROR_STOP=1', '-c', sql,
  ], { env: pgEnv, stdio: ['ignore', 'pipe', 'ignore'], windowsHide: true });
  let output = '';
  child.stdout.on('data', (bytes) => { output = (output + bytes.toString('utf8')).slice(-512); });
  const code = await new Promise((done, reject) => {
    child.once('error', reject);
    child.once('close', done);
  });
  if (code !== 0) return null;
  if (!output.trim()) return { backends: [] };
  const allowedApp = new Set(['pg_dump', 'diagnostic', 'other']);
  const allowedCategory = new Set(['subscriptions_catalog', 'publications_catalog', 'dependency_catalog', 'attribute_catalog', 'relation_catalog', 'function_catalog', 'namespace_catalog', 'extension_catalog', 'begin_transaction', 'other']);
  const allowedState = new Set(['active', 'idle', 'idle in transaction', 'fastpath function call', 'disabled', 'unknown']);
  const allowedWait = new Set(['none', 'Lock', 'LWLock', 'IO', 'Client', 'Extension', 'Activity', 'BufferPin', 'IPC', 'Timeout', 'unknown']);
  const backends = output.trim().split(/\r?\n/).map((line) => {
    const [application, category, state, waitType, waitEvent, blocked, ungranted, elapsed] = line.split('|');
    return {
      application: allowedApp.has(application) ? application : 'other',
      last_query_category: allowedCategory.has(category) ? category : 'other',
      state: allowedState.has(state) ? state : 'unknown',
      wait_type: allowedWait.has(waitType) ? waitType : 'unknown',
      lock_event: waitType === 'Lock' ? (waitEvent ?? 'unknown') : 'redacted',
      blocked_pid_count_positive: blocked === 'true',
      ungranted_lock_present: ungranted === 'true',
      query_age_seconds: /^\d+$/.test(elapsed ?? '') ? Number(elapsed) : null,
    };
  });
  return { backends };
}
async function probeSchemaDump(schema, { monitor = false } = {}) {
  if (!/^[a-z_][a-z0-9_]*$/i.test(schema)) throw new Error('Invalid schema name.');
  const coordinator = await beginReadOnlySnapshot();
  const pgEnv = {
    ...process.env,
    PGOPTIONS: '-c default_transaction_read_only=on',
    PGCONNECT_TIMEOUT: '15',
    ...(monitor ? { PGAPPNAME: 'zurich_ai_public_diag' } : {}),
  };
  const dump = spawn(join(pgBin, 'pg_dump.exe'), [
    '--verbose', '--no-subscriptions', '--format=custom', '--schema-only', `--schema=${schema}`,
    `--snapshot=${coordinator.id}`, '--no-password', '--dbname=postgres',
  ], { env: pgEnv, stdio: ['ignore', 'pipe', 'pipe'], windowsHide: true });
  const restore = spawn(join(pgBin, 'pg_restore.exe'), ['--list'], {
    stdio: ['pipe', 'ignore', 'ignore'], windowsHide: true,
  });
  let diagnostic = '';
  const activitySamples = [];
  dump.stderr.on('data', (bytes) => {
    diagnostic = (diagnostic + bytes.toString('utf8')).slice(-4096);
  });
  dump.stdout.pipe(restore.stdin);
  restore.stdin.on('error', () => {});
  let timedOut = false;
  const timer = setTimeout(() => {
    timedOut = true;
    dump.kill();
    restore.kill();
  }, 60000);
  const sampleTimer = monitor ? setInterval(async () => {
    if (activitySamples.length >= 6) return;
    try {
      activitySamples.push(await readActivitySample(pgEnv));
    } catch {
      activitySamples.push(null);
    }
  }, 9000) : null;
  try {
    const [dumpCode, restoreCode] = await Promise.all([
      new Promise((done, reject) => {
        dump.once('error', reject);
        dump.once('close', done);
      }),
      new Promise((done, reject) => {
        restore.once('error', reject);
        restore.once('close', done);
      }),
    ]);
    if (timedOut || dumpCode !== 0 || restoreCode !== 0) {
      const digest = diagnostic ? sha(Buffer.from(diagnostic)) : null;
      const phases = [...diagnostic.matchAll(/pg_dump: reading ([a-z -]+)(?:\r?\n|$)/gi)]
        .map((match) => match[1].trim().toLowerCase());
      const allowedPhases = new Set([
        'extensions', 'schemas', 'user-defined tables', 'user-defined functions',
        'user-defined types', 'procedural languages', 'user-defined operators',
        'user-defined aggregates', 'user-defined casts', 'user-defined access methods',
        'user-defined transforms', 'foreign servers', 'default privileges',
        'collations', 'conversions', 'text search parsers', 'text search templates',
        'text search dictionaries', 'text search configurations', 'event triggers',
        'publications', 'subscriptions', 'dependencies',
      ]);
      const phase = [...phases].reverse().find((value) => allowedPhases.has(value)) ?? 'unclassified';
      const observations = activitySamples.filter(Boolean);
      const backendSamples = observations.flatMap((sample) => sample.backends ?? []);
      const lockWaitObserved = backendSamples.some((sample) => sample.wait_type === 'Lock' || sample.blocked_pid_count_positive || sample.ungranted_lock_present);
      const dumpSamples = backendSamples.filter((sample) => sample.application === 'pg_dump');
      throw new Error(`Schema dump probe failed (timeout=${timedOut}, dump=${dumpCode}, archive_read=${restoreCode}, last_catalog_phase=${phase}, activity_samples=${observations.length}, pg_dump_session_samples=${dumpSamples.length}, lock_wait_observed=${lockWaitObserved}, last_activity=${backendSamples.length ? JSON.stringify(backendSamples.slice(-6)) : 'unavailable'}, stderr_sha256=${digest ?? 'none'}).`);
    }
    return { schema, snapshot_sha256: sha(Buffer.from(coordinator.id)), archive_readable: true, subscriptions_excluded_for_diagnostic: true };
  } finally {
    clearTimeout(timer);
    if (sampleTimer !== null) clearInterval(sampleTimer);
    dump.kill();
    restore.kill();
    await coordinator.close();
  }
}
async function captureDatabase(path) {
  const pgEnv = {
    ...process.env,
    PGOPTIONS: '-c default_transaction_read_only=on',
    PGCONNECT_TIMEOUT: '15',
  };
  const partial = `${path}.partial`;
  const salt = randomBytes(16), nonce = randomBytes(12);
  const key = scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE, salt, 32);
  const cipher = createCipheriv('aes-256-gcm', key, nonce);
  const hash = createHash('sha256');
  let plainBytes = 0;
  await writeFile(partial, Buffer.concat([magic, salt, nonce]), { flag: 'wx' });
  const child = spawn(join(pgBin, 'pg_dump.exe'), [
    '--format=custom', '--no-password', '--lock-wait-timeout=10s', '--dbname=postgres',
  ], { env: pgEnv, stdio: ['ignore', 'pipe', 'ignore'], windowsHide: true });
  let timedOut = false;
  const timeout = setTimeout(() => { timedOut = true; child.kill(); }, 120_000);
  try {
    const stream = new Transform({ transform(chunk, _encoding, next) {
      hash.update(chunk); plainBytes += chunk.length; next(null, chunk);
    } });
    const codePromise = new Promise((done, reject) => {
      child.once('error', reject);
      child.once('close', done);
    });
    await pipeline(child.stdout, stream, cipher, createWriteStream(partial, { flags: 'a' }));
    const code = await codePromise;
    if (code !== 0 || plainBytes === 0) throw new Error(timedOut
      ? 'Zurich PostgreSQL archive capture exceeded the 120-second limit.'
      : 'Zurich PostgreSQL archive capture failed.');
    await writeFile(partial, cipher.getAuthTag(), { flag: 'a' });
    const final = `${path}.enc`;
    const fs = await import('node:fs/promises');
    await fs.rename(partial, final);
    return { file: 'database.enc', plaintext_bytes: plainBytes, plaintext_sha256: hash.digest('hex'), encrypted_bytes: (await stat(final)).size, encrypted_sha256: await fileSha(final) };
  } catch (error) {
    child.kill();
    const fs = await import('node:fs/promises');
    await fs.rm(partial, { force: true });
    throw error;
  } finally { clearTimeout(timeout); key.fill(0); }
}
async function captureFunctions(dir, metadata) {
  const entries = [];
  for (const fn of metadata) {
    const response = await fetch(`https://api.supabase.com/v1/projects/${REF}/functions/${encodeURIComponent(fn.slug)}/body`, {
      headers: { Authorization: `Bearer ${process.env.DEST_SUPABASE_ACCESS_TOKEN}` },
      signal: AbortSignal.timeout(30000),
    });
    if (!response.ok) throw new Error(`Zurich Edge body capture failed for ${fn.slug} (HTTP ${response.status}).`);
    const body = Buffer.from(await response.arrayBuffer());
    if (body.length === 0 || body.length > 25_000_000) throw new Error(`Invalid Edge body size for ${fn.slug}.`);
    const encrypted = seal(body);
    const file = `${fn.slug}.enc`;
    await writeFile(join(dir, file), encrypted, { flag: 'wx' });
    entries.push({ slug: fn.slug, version: fn.version, verify_jwt: fn.verify_jwt, file, body_bytes: body.length, body_sha256: sha(body), encrypted_bytes: encrypted.length, encrypted_sha256: sha(encrypted) });
    body.fill(0);
  }
  return entries;
}
async function verifyBackup(dir) {
  const manifestPath = join(dir, 'manifest.json');
  const manifest = JSON.parse(await readFile(manifestPath, 'utf8'));
  if (manifest.project_ref !== REF || manifest.region !== REGION || manifest.complete !== true ||
      manifest.functions?.length !== requiredFunctions.length ||
      requiredFunctions.some((slug) => !manifest.functions.some((entry) => entry.slug === slug))) {
    throw new Error('Zurich backup manifest identity or coverage check failed.');
  }
  const dbPath = join(dir, manifest.database.file);
  const dbBytes = await readFile(dbPath);
  if (dbBytes.length !== manifest.database.encrypted_bytes || sha(dbBytes) !== manifest.database.encrypted_sha256) {
    throw new Error('Zurich encrypted database checksum mismatch.');
  }
  const dbPlain = unseal(dbBytes);
  if (dbPlain.length !== manifest.database.plaintext_bytes || sha(dbPlain) !== manifest.database.plaintext_sha256) {
    throw new Error('Zurich database authenticated decryption or checksum failed.');
  }
  const toc = spawn(join(pgBin, 'pg_restore.exe'), ['--list'], { stdio: ['pipe', 'ignore', 'ignore'], windowsHide: true });
  const tocCode = await new Promise((done, reject) => {
    toc.once('error', reject); toc.once('close', done); toc.stdin.end(dbPlain);
  });
  dbPlain.fill(0);
  if (tocCode !== 0) throw new Error('Zurich database archive is not readable by pg_restore.');
  for (const entry of manifest.functions) {
    const encrypted = await readFile(join(dir, entry.file));
    if (encrypted.length !== entry.encrypted_bytes || sha(encrypted) !== entry.encrypted_sha256) throw new Error(`Encrypted Edge checksum failed: ${entry.slug}.`);
    const body = unseal(encrypted);
    if (body.length !== entry.body_bytes || sha(body) !== entry.body_sha256) throw new Error(`Edge authenticated decryption failed: ${entry.slug}.`);
    body.fill(0);
  }
  return manifest;
}
async function verifyEdgeBackup(dir) {
  const manifest = JSON.parse(await readFile(join(dir, 'manifest.json'), 'utf8'));
  if (manifest.project_ref !== REF || manifest.region !== REGION ||
      manifest.component !== 'edge_functions' || manifest.complete !== true ||
      manifest.functions?.length !== requiredFunctions.length ||
      requiredFunctions.some((slug) => !manifest.functions.some((entry) => entry.slug === slug))) {
    throw new Error('Zurich Edge backup manifest identity or coverage check failed.');
  }
  for (const entry of manifest.functions) {
    const encrypted = await readFile(join(dir, entry.file));
    if (encrypted.length !== entry.encrypted_bytes || sha(encrypted) !== entry.encrypted_sha256) throw new Error(`Encrypted Edge checksum failed: ${entry.slug}.`);
    const body = unseal(encrypted);
    if (body.length !== entry.body_bytes || sha(body) !== entry.body_sha256) throw new Error(`Edge authenticated decryption failed: ${entry.slug}.`);
    body.fill(0);
  }
  return manifest;
}

async function main() {
  assertEnvironment();
  const [mode, directoryArg] = process.argv.slice(2);
  if (!['capture', 'verify', 'capture-edge', 'verify-edge', 'probe-schema', 'diagnose-schema'].includes(mode) || !directoryArg) throw new Error('Usage: node zurich_ai_backup.mjs <capture|verify|capture-edge|verify-edge|probe-schema|diagnose-schema> <private-directory-or-schema>.');
  const diagnosticMode = mode === 'probe-schema' || mode === 'diagnose-schema';
  const dir = diagnosticMode ? null : resolve(directoryArg);
  if (!diagnosticMode) {
    const privateRoot = resolve(process.env.USERPROFILE, '.supabase-migration-backups');
    const approvedDriveRoot = resolve('D:/Zurich-Backups');
    const allowedRoots = [privateRoot, approvedDriveRoot];
    if (!allowedRoots.some((root) => dir.startsWith(`${root}\\`))) {
      throw new Error('Zurich backup must stay in the private backup directory or approved D:/Zurich-Backups subtree.');
    }
  }
  if (diagnosticMode) {
    const project = await fetchProject();
    const version = await checkDatabaseIdentity();
    const probe = await probeSchemaDump(directoryArg, { monitor: mode === 'diagnose-schema' });
    console.log(JSON.stringify({ status: mode === 'diagnose-schema' ? 'zurich_schema_dump_diagnosis_passed' : 'zurich_schema_dump_probe_passed', project_ref: REF, region: REGION, project_status: project.status, database_server_version: version, ...probe, database_backup_accepted: false, secrets_printed: false }));
  } else if (mode === 'capture-edge') {
    if (existsSync(dir)) throw new Error('Zurich Edge backup target already exists.');
    const project = await fetchProject();
    const functionMetadata = await fetchFunctions();
    await mkdir(dir, { recursive: true });
    const functions = await captureFunctions(dir, functionMetadata);
    await writeFile(join(dir, 'manifest.json'), JSON.stringify({
      project_ref: REF, region: REGION, project_status: project.status,
      component: 'edge_functions', captured_at_utc: new Date().toISOString(),
      functions, complete: true,
    }, null, 2), { flag: 'wx' });
    await verifyEdgeBackup(dir);
    console.log(JSON.stringify({ status: 'zurich_ai_edge_backup_captured_and_verified', project_ref: REF, functions: functions.map(({ slug, version }) => ({ slug, version })), encrypted: true, secrets_printed: false }));
  } else if (mode === 'verify-edge') {
    const manifest = await verifyEdgeBackup(dir);
    console.log(JSON.stringify({ status: 'zurich_ai_edge_backup_verified', project_ref: REF, functions: manifest.functions.map(({ slug, version }) => ({ slug, version })), encrypted: true, secrets_printed: false }));
  } else if (mode === 'capture') {
    if (existsSync(dir)) throw new Error('Zurich backup target already exists.');
    const project = await fetchProject();
    const version = await checkDatabaseIdentity();
    const functionMetadata = await fetchFunctions();
    await mkdir(dir, { recursive: true });
    const database = await captureDatabase(join(dir, 'database'));
    const functions = await captureFunctions(dir, functionMetadata);
    const manifest = {
      project_ref: REF,
      region: REGION,
      captured_at_utc: new Date().toISOString(),
      project_status: project.status,
      database_server_version: version,
      database,
      functions,
      complete: true,
      recovery_key: 'MIGRATION_BACKUP_PASSPHRASE (loaded from protected local key infrastructure)',
    };
    await writeFile(join(dir, 'manifest.json'), JSON.stringify(manifest, null, 2), { flag: 'wx' });
    await verifyBackup(dir);
    console.log(JSON.stringify({ status: 'zurich_ai_backup_captured_and_verified', project_ref: REF, database_archive_readable: true, functions: functions.map(({ slug, version }) => ({ slug, version })), encrypted: true, secrets_printed: false }));
  } else {
    const manifest = await verifyBackup(dir);
    console.log(JSON.stringify({ status: 'zurich_ai_backup_verified', project_ref: REF, database_archive_readable: true, functions: manifest.functions.map(({ slug, version }) => ({ slug, version })), encrypted: true, secrets_printed: false }));
  }
}

main().catch((error) => {
  console.error(`zurich_ai_backup_failed: ${error instanceof Error ? error.message : 'unknown_error'}`);
  process.exitCode = 1;
});
