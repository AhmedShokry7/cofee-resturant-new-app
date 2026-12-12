-- Read-only reset inventory. Run with psql -X -v ON_ERROR_STOP=1.
-- The output contains names and counts only; do not export row contents.
\set QUIET 1
BEGIN READ ONLY;
SELECT current_database() AS database_name, current_user AS role_name,
       current_setting('server_version') AS server_version;
SELECT count(*) AS auth_users,
       count(*) FILTER (WHERE lower(email) = 'admin@test.local') AS owner_users
FROM auth.users;
SELECT n.nspname AS schema_name, c.relname AS table_name,
       c.reltuples::bigint AS estimated_rows, c.relrowsecurity AS rls_enabled
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE c.relkind IN ('r','p') AND n.nspname NOT IN
  ('pg_catalog','information_schema','pg_toast','auth','storage','supabase_migrations','vault','extensions','realtime','graphql','graphql_public','net','cron','pgbouncer')
  AND n.nspname NOT LIKE 'pg_temp_%'
ORDER BY n.nspname,c.relname;
SELECT child_ns.nspname AS child_schema, child.relname AS child_table,
       con.conname AS constraint_name, parent_ns.nspname AS parent_schema,
       parent.relname AS parent_table, con.confdeltype AS delete_action
FROM pg_constraint con
JOIN pg_class child ON child.oid=con.conrelid
JOIN pg_namespace child_ns ON child_ns.oid=child.relnamespace
JOIN pg_class parent ON parent.oid=con.confrelid
JOIN pg_namespace parent_ns ON parent_ns.oid=parent.relnamespace
WHERE con.contype='f' AND (child_ns.nspname NOT LIKE 'pg_%')
ORDER BY child_ns.nspname,child.relname,con.conname;
SELECT n.nspname AS schema_name,c.relname AS table_name,t.tgname AS trigger_name
FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid
JOIN pg_namespace n ON n.oid=c.relnamespace WHERE NOT t.tgisinternal
ORDER BY n.nspname,c.relname,t.tgname;
SELECT schemaname,tablename,policyname,cmd FROM pg_policies ORDER BY 1,2,3;
SELECT n.nspname AS schema_name,c.relname AS name,c.relkind
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE c.relkind IN ('v','m','S') AND n.nspname NOT LIKE 'pg_%'
ORDER BY 1,2;
SELECT jobid,jobname,active,command FROM cron.job ORDER BY jobid;
SELECT id,name,public,versioning_status FROM storage.buckets ORDER BY id;
SELECT bucket_id,count(*) AS objects FROM storage.objects GROUP BY bucket_id ORDER BY bucket_id;
SELECT count(*) AS migration_rows FROM supabase_migrations.schema_migrations;
COMMIT;
