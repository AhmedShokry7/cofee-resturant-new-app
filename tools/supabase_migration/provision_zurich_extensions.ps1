param([Parameter(Mandatory)][string]$DestinationProjectRef)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
if ($env:APPROVE_ZURICH_REHEARSAL -cne 'rvmrcmxktkfjaknohopv' -or $DestinationProjectRef -cne 'rvmrcmxktkfjaknohopv') { throw 'Guarded Zurich restoration approval is missing.' }
if ($env:PGHOST -cne 'aws-1-eu-central-2.pooler.supabase.com' -or $env:PGUSER -cne "postgres.$DestinationProjectRef" -or $env:PGSSLMODE -cne 'verify-full') { throw 'Validated Zurich TLS pooler connection is required.' }
if (-not $env:PGSSLROOTCERT -or -not (Test-Path -LiteralPath $env:PGSSLROOTCERT)) { throw 'Verified Supabase CA is missing.' }
$psql=Join-Path $PSScriptRoot '../../.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe'
$pre=@'
BEGIN READ ONLY;
SELECT count(*) FROM pg_catalog.pg_extension WHERE extname IN ('pg_cron','pg_net','pg_trgm');
SELECT count(*) FROM pg_catalog.pg_namespace WHERE nspname IN ('_ops','ai','catalog','core','orders','payments');
COMMIT;
'@
$raw=& $psql -X -w -q -A -t -v ON_ERROR_STOP=1 -c $pre
if ($LASTEXITCODE -ne 0 -or $raw.Count -ne 2 -or $raw[0] -ne '0' -or $raw[1] -ne '0') { throw 'Zurich project is no longer an empty extension baseline.' }
$sql=@'
BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='90s';
CREATE EXTENSION pg_cron WITH SCHEMA pg_catalog VERSION '1.6.4';
CREATE EXTENSION pg_net WITH SCHEMA extensions VERSION '0.20.4';
CREATE EXTENSION pg_trgm WITH SCHEMA extensions VERSION '1.6';
COMMIT;
'@
& $psql -X -w -q -v ON_ERROR_STOP=1 -c $sql
if ($LASTEXITCODE -ne 0) { throw 'Official extension transaction failed and rolled back.' }
$check=@'
BEGIN READ ONLY;
SELECT extname||'|'||extversion||'|'||nspname FROM pg_catalog.pg_extension e JOIN pg_catalog.pg_namespace n ON n.oid=e.extnamespace WHERE extname IN ('pg_cron','pg_net','pg_trgm') ORDER BY extname;
SELECT count(*) FROM cron.job;
SELECT count(*) FROM net.http_request_queue;
COMMIT;
'@
$actual=@(& $psql -X -w -q -A -t -v ON_ERROR_STOP=1 -c $check)
if ($LASTEXITCODE -ne 0 -or $actual.Count -ne 5 -or $actual[0] -ne 'pg_cron|1.6.4|pg_catalog' -or $actual[1] -ne 'pg_net|0.20.4|extensions' -or $actual[2] -ne 'pg_trgm|1.6|extensions' -or $actual[3] -ne '0' -or $actual[4] -ne '0') { throw 'Extension postcondition failed; destination remains isolated.' }
@{status='official_extensions_installed';project_ref=$DestinationProjectRef;versions=@('pg_cron 1.6.4','pg_net 0.20.4','pg_trgm 1.6');cron_jobs=0;queued_net_requests=0;source_contacted=$false;external_requests_sent=$false}|ConvertTo-Json -Compress
