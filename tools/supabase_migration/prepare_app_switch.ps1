param(
  [Parameter(Mandatory)][string]$TargetProjectRef,
  [Parameter(Mandatory)][string]$TargetPublishableKey,
  [string]$OutputDirectory = '.tmp/supabase-migration/app-switch',
  [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
if ($TargetProjectRef -eq 'webzzasosevzymftgszn' -or $TargetProjectRef -notmatch '^[a-z0-9]{20}$') { throw 'Target reference is invalid or is the source project.' }
if ($TargetPublishableKey -cnotmatch '^sb_publishable_[A-Za-z0-9_-]+$') { throw 'Only a publishable client key is accepted.' }
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$output = [IO.Path]::GetFullPath((Join-Path $root $OutputDirectory))
$privateRoot = [IO.Path]::GetFullPath((Join-Path $root '.tmp/supabase-migration'))
if (-not $output.StartsWith($privateRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'Output must be private staging under .tmp/supabase-migration.' }
$url = "https://$TargetProjectRef.supabase.co"
if ($DryRun) {
  @{ status='dry_run'; target_project_ref=$TargetProjectRef; customer_config='pending'; admin_config='pending'; key_printed=$false } | ConvertTo-Json -Compress
  return
}
New-Item -ItemType Directory -Path $output -Force | Out-Null
$config = [ordered]@{
  FLUTTER_BUILD_ENV = 'migration_rehearsal'
  SUPABASE_URL = $url
  SUPABASE_PUBLISHABLE_KEY = $TargetPublishableKey
}
foreach ($name in @('customer','admin')) {
  $path = Join-Path $output "$name.json"
  if (Test-Path -LiteralPath $path) { throw 'Staged config already exists; review it before replacement.' }
  $config | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding utf8
}
@{ status='staged'; target_project_ref=$TargetProjectRef; output_directory=$output; key_printed=$false; production_configuration_changed=$false } | ConvertTo-Json -Compress
