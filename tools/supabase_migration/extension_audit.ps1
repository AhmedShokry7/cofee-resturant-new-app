param([string]$Output = '.tmp/supabase-migration/source-extensions.json')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$privateRoot = [IO.Path]::GetFullPath((Join-Path $root '.tmp/supabase-migration'))
$path = [IO.Path]::GetFullPath((Join-Path $root $Output))
if (-not $path.StartsWith($privateRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'Extension evidence must stay private.' }
if ($env:PGHOST -ne 'aws-0-ap-northeast-2.pooler.supabase.com' -or $env:PGUSER -ne 'postgres.webzzasosevzymftgszn' -or -not $env:PGPASSWORD) { throw 'Source identity or credential missing.' }
$psql = Join-Path $root '.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe'
$sql = @'
BEGIN READ ONLY;
SELECT pg_catalog.jsonb_build_object(
  'read_only', pg_catalog.current_setting('transaction_read_only'),
  'extensions', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
    'name', e.extname, 'version', e.extversion, 'schema', n.nspname,
    'relocatable', e.extrelocatable,
    'config_tables', COALESCE((SELECT pg_catalog.jsonb_agg(c.oid::regclass::text ORDER BY c.oid::regclass::text) FROM pg_catalog.pg_class c WHERE c.oid = ANY(e.extconfig)), '[]'::jsonb),
    'config_conditions', e.extcondition,
    'extension_dependencies', COALESCE((SELECT pg_catalog.jsonb_agg(dep.extname ORDER BY dep.extname) FROM pg_catalog.pg_depend d JOIN pg_catalog.pg_extension dep ON d.refclassid = 'pg_catalog.pg_extension'::regclass AND d.refobjid = dep.oid WHERE d.classid = 'pg_catalog.pg_extension'::regclass AND d.objid = e.oid), '[]'::jsonb),
    'available_version_requires', COALESCE((SELECT v.requires FROM pg_catalog.pg_available_extension_versions v WHERE v.name = e.extname AND v.version = e.extversion), ARRAY[]::text[])
  ) ORDER BY e.extname) FROM pg_catalog.pg_extension e JOIN pg_catalog.pg_namespace n ON n.oid = e.extnamespace),
  'runtime_settings', (SELECT COALESCE(pg_catalog.jsonb_object_agg(name, setting), '{}'::jsonb) FROM pg_catalog.pg_settings WHERE name IN ('shared_preload_libraries','cron.database_name','cron.use_background_workers','pg_net.batch_size','pg_net.ttl','pg_net.database_name'))
);
COMMIT;
'@
$raw = & $psql -X -w -q -A -t -v ON_ERROR_STOP=1 -c $sql
if ($LASTEXITCODE -ne 0) { throw 'Read-only extension audit failed.' }
$value = $raw | ConvertFrom-Json
if ($value.read_only -ne 'on' -or @($value.extensions).Count -lt 8) { throw 'Extension audit result is incomplete.' }
[IO.File]::WriteAllText($path, ($value | ConvertTo-Json -Depth 20))
@{ status='verified_read_only'; extension_count=@($value.extensions).Count; output=$path } | ConvertTo-Json -Compress
