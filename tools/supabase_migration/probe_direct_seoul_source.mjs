import fs from 'node:fs';
import { createRequire } from 'node:module';
const { Client } = createRequire(import.meta.url)('../../.tmp/pg-bench/node_modules/pg');
const c = new Client({ host: process.env.PGHOST, port: 5432, user: process.env.PGUSER, password: process.env.PGPASSWORD, database: 'postgres', ssl: { ca: fs.readFileSync(process.env.PGSSLROOTCERT, 'utf8'), rejectUnauthorized: true }, connectionTimeoutMillis: 7000, query_timeout: 8000, application_name: 'seoul_direct_read_only_diagnostic' });
try {
  await c.connect();
  const result = await c.query("select current_user as user_name,session_user as session_user,has_table_privilege(current_user,'cron.job','UPDATE') as can_update_cron,(select count(*)::int from cron.job where active) as active_jobs");
  console.log(JSON.stringify({ status: 'connected', ...result.rows[0], tls: 'verify-full' }));
} catch (error) {
  console.log(JSON.stringify({ status: 'unavailable', code: error.code ?? 'timeout', message: error.code ? 'database connection rejected' : 'database connection timed out' }));
} finally { await c.end().catch(() => {}); }
