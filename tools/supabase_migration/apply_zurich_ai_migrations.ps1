param([switch]$Commit)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$ref = 'rvmrcmxktkfjaknohopv'
$configLoader = Join-Path $PSScriptRoot 'load_destination_config.ps1'
& $configLoader -Action LoadReadOnly | Out-Null
if ($env:DEST_PROJECT_REF -cne $ref) { throw 'Zurich target identity check failed.' }

$psql = Join-Path $root '.tmp\postgresql-17.12-portable\pgsql\bin\psql.exe'
if (-not (Test-Path -LiteralPath $psql -PathType Leaf)) {
  throw 'Pinned PostgreSQL 17.12 client is unavailable.'
}
$migrations = @(
  '315_assistant_conversation_scoped_recent_messages.sql',
  '316_customer_ai_agent_task_checkpoints.sql',
  '317_customer_memory_expiry.sql',
  '318_admin_staff_conversation_recall.sql',
  '319_customer_memory_hybrid_recall.sql',
  '320_admin_conversation_token_recall.sql',
  '20261229144900_admin_ai_agent_task_result_checkpoint.sql',
  '20261229193029_admin_ai_agent_delegated_authorization.sql',
  '20261230150000_admin_ai_agent_worker_read_adapters.sql',
  '20261230170000_admin_ai_agent_task_delegate_current_scope.sql',
  '20261230190000_admin_ai_agent_task_timing.sql',
  '20261230200000_admin_ai_agent_inventory_metrics_worker_adapter.sql',
  '20261230205000_admin_ai_agent_result_terminal_state.sql'
)
$tempRoot = Join-Path $root '.tmp\supabase-migration\zurich-ai-migrations'
New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
$env:PGOPTIONS = '-c default_transaction_read_only=off -c lock_timeout=5000 -c statement_timeout=60000'

foreach ($file in $migrations) {
  if ($file -notmatch '^([0-9]+)_([a-z0-9_]+)\.sql$') {
    throw 'Migration allowlist entry is malformed.'
  }
  $version = $Matches[1]
  $name = $Matches[2]
  $path = Join-Path $root "supabase\migrations\$file"
  $raw = [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8)
  $beginCount = [regex]::Matches($raw, '(?im)^\s*begin;\s*$').Count
  $commitCount = [regex]::Matches($raw, '(?im)^\s*commit;\s*$').Count
  if (($beginCount -eq 0 -and $commitCount -eq 0)) {
    $body = $raw
  } elseif ($beginCount -eq 1 -and $commitCount -eq 1) {
    $body = [regex]::Replace($raw, '(?im)^\s*begin;\s*\r?\n', '', 1)
    $body = [regex]::Replace($body, '(?im)^\s*commit;\s*(?:\r?\n)?\s*$', '', 1)
  } else {
    throw "Unrecognized transaction wrapper in $file."
  }

  $existing = & $psql -X -v ON_ERROR_STOP=1 -At -F '|' -c "select version || '|' || name from supabase_migrations.schema_migrations where version='$version';"
  if ($LASTEXITCODE -ne 0) { throw "Could not check the Zurich ledger for $version." }
  if ($existing) {
    if ($existing -cne "$version|$name") { throw "Conflicting Zurich ledger row for $version." }
    Write-Output "ALREADY APPLIED $version $name"
    continue
  }

  $escapedBody = $raw.Replace("'", "''")
  $script = @"
begin;
set local lock_timeout = '5s';
set local statement_timeout = '60s';
do `$preflight`$
begin
  if exists (select 1 from supabase_migrations.schema_migrations where version = '$version') then
    raise exception 'migration version already exists';
  end if;
end;
`$preflight`$;
$body
insert into supabase_migrations.schema_migrations(version, name, statements)
values ('$version', '$name', array['$escapedBody']::text[]);
$(if ($Commit) { 'commit;' } else { 'rollback;' })
"@
  $tempFile = Join-Path $tempRoot "$version.sql"
  [IO.File]::WriteAllText($tempFile, $script, [Text.UTF8Encoding]::new($false))

  & $psql -X -v ON_ERROR_STOP=1 -q -f $tempFile
  if ($LASTEXITCODE -ne 0) { throw "Migration $version failed; its transaction was not committed." }

  if ($Commit) {
    $check = & $psql -X -v ON_ERROR_STOP=1 -At -F '|' -c "select version || '|' || name from supabase_migrations.schema_migrations where version='$version';"
    if ($LASTEXITCODE -ne 0 -or $check -cne "$version|$name") {
      throw "Migration $version ledger verification failed after commit."
    }
    Write-Output "APPLIED $version $name"
  } else {
    Write-Output "REHEARSED $version $name (rolled back)"
  }
}
