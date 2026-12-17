param([string]$PgBin,[string]$Repo,[int]$Port)
$ErrorActionPreference='Stop'
$psql=Join-Path $PgBin 'psql.exe'
$env:PGHOST='127.0.0.1'; $env:PGPORT="$Port"; $env:PGUSER='postgres'; $env:PGPASSWORD=''
$rollback=Join-Path $Repo 'supabase\rollback\20261216100000_sms_operational_controls.sql'
$output=& $psql -v ON_ERROR_STOP=1 -d postgres -f $rollback 2>&1
$exitCode=$LASTEXITCODE
$message=$output -join "`n"
if($exitCode -eq 0 -or $message -notmatch 'SMS operational controls rollback refused'){
  throw "SMS rollback did not fail closed as documented: $message"
}
$proof=& $psql -At -d postgres -c "select (to_regprocedure('public.reserve_auth_sms_delivery(text,text,text,text,text,boolean)') is not null)::text || ':' || (to_regprocedure('public.admin_set_sms_suspension(boolean,text)') is not null)::text || ':' || (to_regclass('identity.auth_sms_request_limits') is not null)::text || ':' || (to_regclass('identity.auth_sms_delivery_attempts') is not null)::text || ':' || (to_regclass('identity.auth_sms_admin_audit') is not null)::text"
if($LASTEXITCODE -ne 0 -or $proof.Trim() -ne 'true:true:true:true:true'){
  throw "SMS rollback rejection changed required controls: $proof"
}
Write-Output 'ok   SMS rollback refused and reservation, suspension, budgets, attempts, and audit controls remain present'
