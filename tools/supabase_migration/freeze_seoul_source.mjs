// Reversible migration-window freeze for Seoul. This disables pg_cron jobs and
// makes new PostgreSQL connections read-only; Supabase documents that this is
// a soft freeze, so the no-customer/application pause is also required.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
const REF = 'webzzasosevzymftgszn';
const HOST = 'aws-0-ap-northeast-2.pooler.supabase.com';
const mode = process.argv[2];
if (!['--preflight', '--freeze', '--verify'].includes(mode)) throw new Error('Use --preflight, --freeze, or --verify.');
if (process.env.SOURCE_PROJECT_REF !== REF || process.env.PGHOST !== HOST || process.env.PGPORT !== '5432' || process.env.PGUSER !== `postgres.${REF}` || process.env.PGDATABASE !== 'postgres') throw new Error('Seoul connection identity mismatch.');
if (!process.env.SOURCE_SUPABASE_ACCESS_TOKEN) throw new Error('Authorized Seoul Management API token unavailable.');
const privateDir = path.join(os.homedir(), '.supabase-migration-config');
const statePath = path.join(privateDir, 'seoul-source-freeze-state.json');
async function readState() {
  const base = `https://api.supabase.com/v1/projects/${REF}`;
  const project = await fetch(base, { headers: { Authorization: `Bearer ${process.env.SOURCE_SUPABASE_ACCESS_TOKEN}` }, signal: AbortSignal.timeout(15000) });
  if (!project.ok || (await project.json()).ref !== REF) throw new Error('Seoul Management API project identity check failed.');
  const query = async sql => {
    const response = await fetch(`${base}/database/query/read-only`, { method: 'POST', headers: { Authorization: `Bearer ${process.env.SOURCE_SUPABASE_ACCESS_TOKEN}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ query: sql }), signal: AbortSignal.timeout(20000) });
    if (!response.ok) { await response.text(); throw new Error(`Read-only Seoul state query failed (HTTP ${response.status}).`); }
    return response.json();
  };
  const rows = await query(`
      SELECT 'on' AS transaction_read_only,
             CASE WHEN EXISTS (SELECT 1 FROM pg_db_role_setting s, unnest(s.setconfig) x WHERE s.setdatabase=(SELECT oid FROM pg_database WHERE datname=current_database()) AND s.setrole=0 AND x='default_transaction_read_only=on') THEN 'on' ELSE 'off' END AS database_default_transaction_read_only,
             (SELECT count(*)::int FROM cron.job) AS job_count,
             (SELECT count(*)::int FROM cron.job WHERE active) AS active_jobs,
             (SELECT count(*)::int FROM net.http_request_queue) AS queued_requests,
             (SELECT count(*)::int FROM pg_stat_activity a WHERE a.datname=current_database() AND a.pid<>pg_backend_pid() AND a.state='active' AND a.xact_start IS NOT NULL) AS active_transactions,
             (SELECT s.setconfig FROM pg_db_role_setting s WHERE s.setdatabase=(SELECT oid FROM pg_database WHERE datname=current_database()) AND s.setrole=0) AS database_role_settings`);
  const jobs = await query('SELECT jobid,active FROM cron.job ORDER BY jobid');
  if (!Array.isArray(rows) || rows.length !== 1 || rows[0].transaction_read_only !== 'on' || !Array.isArray(jobs)) throw new Error('Read-only source preflight did not verify.');
  return { status: rows[0], jobs };
}
const before = await readState();
if (mode === '--preflight') {
  console.log(JSON.stringify({ status: 'seoul_freeze_preflight_read_only', source_project_ref: REF, transaction_read_only: before.status.transaction_read_only, default_transaction_read_only: before.status.database_default_transaction_read_only, cron_jobs: before.status.job_count, active_cron_jobs: before.status.active_jobs, queued_pg_net_requests: before.status.queued_requests, active_transactions: before.status.active_transactions, tls: 'Management API read-only SQL endpoint', source_writes: false }));
  process.exit(0);
}
if (mode === '--freeze') {
  if (before.status.database_default_transaction_read_only !== 'off') throw new Error('Source already has read-only defaults; no change made.');
  if (Number(before.status.queued_requests) !== 0) throw new Error('pg_net has pending requests; refusing to freeze or risk outbound replay.');
  if (Number(before.status.active_transactions) !== 0) throw new Error('A database transaction is active; wait for the source to become idle.');
  const saved = { format: 'seoul-freeze-state-v1', source_project_ref: REF, created_at_utc: new Date().toISOString(), database_default_transaction_read_only: before.status.database_default_transaction_read_only, database_role_settings: before.status.database_role_settings ?? null, jobs: before.jobs.map(row => ({ jobid: row.jobid, active: row.active })) };
  fs.mkdirSync(privateDir, { recursive: true });
  if (fs.existsSync(statePath)) {
    const prior = JSON.parse(fs.readFileSync(statePath, 'utf8'));
    const canonJobs = rows => rows.map(row => `${Number(row.jobid)}:${row.active === true || ['t', 'true', '1'].includes(String(row.active).toLowerCase())}`).sort();
    if (prior.format !== saved.format || prior.source_project_ref !== REF || prior.database_default_transaction_read_only !== saved.database_default_transaction_read_only || JSON.stringify(canonJobs(prior.jobs)) !== JSON.stringify(canonJobs(saved.jobs)) || JSON.stringify([...(prior.database_role_settings ?? [])].sort()) !== JSON.stringify([...(saved.database_role_settings ?? [])].sort())) throw new Error('Existing private restore point does not match current Seoul state; refusing to overwrite.');
  } else fs.writeFileSync(statePath, JSON.stringify(saved, null, 2), { mode: 0o600, flag: 'wx' });
  // The session-pooler role can read cron.job but cannot mutate it. The
  // project-scoped Management API runs this one explicit reversible
  // transaction with the project's database admin role.
  const sql = 'BEGIN; LOCK TABLE cron.job IN SHARE ROW EXCLUSIVE MODE; UPDATE cron.job SET active=false WHERE active=true; ALTER DATABASE postgres SET default_transaction_read_only=on; COMMIT;';
  const response = await fetch(`https://api.supabase.com/v1/projects/${REF}/database/query`, { method: 'POST', headers: { Authorization: `Bearer ${process.env.SOURCE_SUPABASE_ACCESS_TOKEN}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ query: sql }), signal: AbortSignal.timeout(30000) });
  if (!response.ok) { const detail = (await response.text()).replace(/[A-Za-z0-9_\-]{24,}/g, '[redacted]').slice(0, 500); throw new Error(`Authorized Seoul freeze transaction failed (HTTP ${response.status}): ${detail}`); }
  await response.text();
}
const after = await readState();
if (after.status.database_default_transaction_read_only !== 'on' || Number(after.status.active_jobs) !== 0 || Number(after.status.queued_requests) !== 0) throw new Error('Source freeze read-back failed; keep writes paused and inspect.');
console.log(JSON.stringify({ status: mode === '--freeze' ? 'seoul_soft_freeze_applied' : 'seoul_soft_freeze_verified', source_project_ref: REF, cron_jobs: after.status.job_count, active_cron_jobs: after.status.active_jobs, queued_pg_net_requests: after.status.queued_requests, new_session_read_only_default: after.status.database_default_transaction_read_only, state_file_saved: fs.existsSync(statePath), state_file_values_printed: false, source_data_deleted: false, limitation: 'Supabase Data API can explicitly request read-write transactions; no live customer/application writes and disabled cron are required for a complete migration window freeze.' }));
