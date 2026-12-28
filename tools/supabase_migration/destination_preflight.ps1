param([Parameter(Mandatory)][string]$DestinationProjectRef)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if ($DestinationProjectRef -cnotmatch '^[a-z0-9]{20}$' -or $DestinationProjectRef -ceq 'webzzasosevzymftgszn') { throw 'Destination identity is missing or is the production source.' }
if (-not $env:DEST_SUPABASE_ACCESS_TOKEN -or -not $env:PGPASSWORD) { throw 'Destination read token and database password must be loaded privately.' }
if ($env:PGDATABASE -ne 'postgres' -or $env:PGPORT -ne '5432') { throw 'Destination database connection settings mismatch.' }
if ($env:PGSSLMODE -ne 'verify-full' -or -not $env:PGSSLROOTCERT -or -not (Test-Path -LiteralPath $env:PGSSLROOTCERT -PathType Leaf)) { throw 'Destination CA certificate and verify-full TLS are required.' }
$pooler = $env:PGHOST -match '^[a-z0-9.-]+\.pooler\.supabase\.com$' -and $env:PGUSER -eq "postgres.$DestinationProjectRef"
$direct = $env:PGHOST -eq "db.$DestinationProjectRef.supabase.co" -and $env:PGUSER -eq 'postgres'
if (-not ($pooler -or $direct)) { throw 'Destination host or user does not identify the requested Zurich project.' }
$project = Invoke-RestMethod -Method Get -Uri "https://api.supabase.com/v1/projects/$DestinationProjectRef" -Headers @{ Authorization="Bearer $env:DEST_SUPABASE_ACCESS_TOKEN" } -TimeoutSec 30
if ($project.ref -cne $DestinationProjectRef -or $project.region -cne 'eu-central-2') { throw 'Management API identity or Zurich region mismatch.' }
$root=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$psql=Join-Path $root '.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe'
$sql=@'
BEGIN READ ONLY;
SELECT pg_catalog.jsonb_build_object(
  'read_only', pg_catalog.current_setting('transaction_read_only'),
  'server_version', pg_catalog.current_setting('server_version'),
  'extensions', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('name',e.extname,'version',e.extversion,'schema',n.nspname) ORDER BY e.extname) FROM pg_catalog.pg_extension e JOIN pg_catalog.pg_namespace n ON n.oid=e.extnamespace),
  'application_schema_count', (SELECT count(*) FROM pg_catalog.pg_namespace WHERE nspname IN ('_ops','ai','ai_eval','catalog','core','engagement','floor','hr','identity','inventory','kitchen','loyalty','marketing','orders','payments','subscriptions')),
  'cron_launch_active_jobs', (SELECT setting FROM pg_catalog.pg_settings WHERE name='cron.launch_active_jobs')
);
COMMIT;
'@
$raw=& $psql -X -w -q -A -t -v ON_ERROR_STOP=1 -c $sql
if ($LASTEXITCODE -ne 0) { throw 'Destination read-only database preflight failed.' }
$result=$raw|ConvertFrom-Json
if ($result.read_only -ne 'on') { throw 'Destination query was not read-only.' }
@{ status='destination_read_only_preflight'; project_ref=$DestinationProjectRef; region=$project.region; server_version=$result.server_version; extensions=@($result.extensions); application_schema_count=$result.application_schema_count; cron_launch_active_jobs=$result.cron_launch_active_jobs; writes_performed=$false }|ConvertTo-Json -Depth 6 -Compress
