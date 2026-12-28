param(
  [Parameter(Mandatory)][string]$SourceProjectRef,
  [string]$TargetProjectRef,
  [string]$SourceUrl = $env:SOURCE_SUPABASE_URL,
  [string]$TargetUrl = $env:TARGET_SUPABASE_URL,
  [string]$SourceDbUrl = $env:SOURCE_DB_URL,
  [string]$TargetDbUrl = $env:TARGET_DB_URL,
  [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
if ($SourceProjectRef -cne 'webzzasosevzymftgszn') { throw 'Source project identity mismatch.' }
if ($TargetProjectRef -and $TargetProjectRef -ceq $SourceProjectRef) { throw 'Source and target project references are identical.' }
if ($SourceUrl -and $SourceUrl -cne "https://$SourceProjectRef.supabase.co") { throw 'Source API URL does not match the source reference.' }
if ($TargetUrl -and (!$TargetProjectRef -or $TargetUrl -cne "https://$TargetProjectRef.supabase.co")) { throw 'Target API URL does not match the target reference.' }
function Test-DbIdentity([string]$url, [string]$ref, [string]$label) {
  if (-not $url) { return $false }
  try { $uri = [uri]$url } catch { throw "$label database URL is invalid." }
  if ($uri.Scheme -notin @('postgresql','postgres')) { throw "$label database URL has an invalid scheme." }
  $hostName = $uri.Host.ToLowerInvariant()
  $direct = $hostName -eq "db.$ref.supabase.co"
  $pooler = $hostName -like '*.pooler.supabase.com' -and $uri.UserInfo.Split(':')[0] -eq "postgres.$ref"
  if (-not ($direct -or $pooler)) { throw "$label database URL does not identify the expected project." }
  if ($uri.Port -eq 6543) { throw "$label database URL uses transaction pooling; use direct or session port 5432 for migration." }
  return $true
}
$sourceDbValid = Test-DbIdentity $SourceDbUrl $SourceProjectRef 'Source'
$targetDbValid = if ($TargetProjectRef) { Test-DbIdentity $TargetDbUrl $TargetProjectRef 'Target' } else { $false }
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$pg = Join-Path $root '.tmp/postgresql-17.12-portable/pgsql/bin'
$cli = Join-Path $root '.tmp/supabase-cli/supabase.exe'
$result = [ordered]@{
  source_project_ref = $SourceProjectRef
  target_project_ref = if ($TargetProjectRef) { $TargetProjectRef } else { $null }
  dry_run = [bool]$DryRun
  source_db_url_present_and_valid = $sourceDbValid
  target_db_url_present_and_valid = $targetDbValid
  postgres_client_available = (Test-Path -LiteralPath (Join-Path $pg 'psql.exe')) -and (Test-Path -LiteralPath (Join-Path $pg 'pg_dump.exe')) -and (Test-Path -LiteralPath (Join-Path $pg 'pg_restore.exe'))
  supabase_cli_available = Test-Path -LiteralPath $cli
  production_write_permitted = $false
  destination_write_permitted = $false
}
$result | ConvertTo-Json -Compress
if (-not $result.postgres_client_available -or -not $result.supabase_cli_available) { exit 2 }
if (-not $sourceDbValid) { exit 3 }
if ($TargetProjectRef -and -not $targetDbValid) { exit 4 }
