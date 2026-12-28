param(
  [string]$InventoryPath = '.tmp/supabase-migration/source-inventory/inventory.json',
  [string]$OutputPath = 'docs/supabase-migration/SOURCE_PROJECT_INVENTORY.json'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$inventoryFile = (Resolve-Path -LiteralPath (Join-Path $root $InventoryPath)).Path
$privateRoot = [IO.Path]::GetFullPath((Join-Path $root '.tmp/supabase-migration'))
if (-not $inventoryFile.StartsWith($privateRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'Input inventory must be private evidence.' }
$inventory = Get-Content -LiteralPath $inventoryFile -Raw | ConvertFrom-Json
if ($inventory.source_project_ref -cne 'webzzasosevzymftgszn') { throw 'Source identity mismatch.' }
$counts = [ordered]@{}
foreach ($section in $inventory.sections.PSObject.Properties) { $counts[$section.Name] = @($section.Value).Count }
$repoFunctions = @(Get-ChildItem -LiteralPath (Join-Path $root 'supabase/functions') -Directory | Where-Object Name -NotMatch '^_' | Select-Object -ExpandProperty Name | Sort-Object -Unique)
$deployedFunctions = @($inventory.sections.edge_functions | ForEach-Object { $_.slug } | Where-Object { $_ } | Sort-Object -Unique)
$localMigrations = @(Get-ChildItem -LiteralPath (Join-Path $root 'supabase/migrations') -File -Filter '*.sql' | ForEach-Object { ($_.BaseName -split '_',2)[0] } | Sort-Object -Unique)
$remoteMigrations = @($inventory.sections.migration_ledger | ForEach-Object { $_.version } | Where-Object { $_ } | Sort-Object -Unique)
$tableCounts = @($inventory.sections.table_counts)
$result = [ordered]@{
  source_project_ref = $inventory.source_project_ref
  captured_at_utc = $inventory.captured_at_utc
  source_region = $inventory.source_region
  status = 'partial'
  private_evidence_sha256 = (Get-FileHash -LiteralPath $inventoryFile -Algorithm SHA256).Hash
  snapshot_consistent = $false
  section_entry_counts = $counts
  exact_table_counts_accessible = @($tableCounts | Where-Object { $null -ne $_.row_count }).Count
  exact_table_counts_inaccessible = @($tableCounts | Where-Object { $null -eq $_.row_count }).Count
  repository_function_count = $repoFunctions.Count
  deployed_function_count = $deployedFunctions.Count
  local_only_functions = @($repoFunctions | Where-Object { $_ -cnotin $deployedFunctions })
  remote_only_functions = @($deployedFunctions | Where-Object { $_ -cnotin $repoFunctions })
  local_migration_version_count = $localMigrations.Count
  remote_migration_version_count = $remoteMigrations.Count
  local_only_migration_versions = @($localMigrations | Where-Object { $_ -cnotin $remoteMigrations })
  remote_only_migration_versions = @($remoteMigrations | Where-Object { $_ -cnotin $localMigrations })
  gaps = @($inventory.gaps)
  storage_bytes_exported = $false
  database_backup_verified = $false
  full_restore_verified = $false
}
$target = [IO.Path]::GetFullPath((Join-Path $root $OutputPath))
New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
$result | ConvertTo-Json -Depth 15 | Set-Content -LiteralPath $target -Encoding utf8
Write-Output ([ordered]@{ status='partial'; summary_path=$target; private_evidence_sha256=$result.private_evidence_sha256; gap_count=$result.gaps.Count } | ConvertTo-Json -Compress)
