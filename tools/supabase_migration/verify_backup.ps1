param(
  [Parameter(Mandatory)][string]$ManifestPath,
  [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$manifestFile = (Resolve-Path -LiteralPath $ManifestPath).Path
$manifest = Get-Content -LiteralPath $manifestFile -Raw | ConvertFrom-Json
if ($manifest.source_project_ref -cne 'webzzasosevzymftgszn') { throw 'Backup manifest source identity mismatch.' }
if (-not $manifest.files -or @($manifest.files).Count -eq 0) { throw 'Backup manifest has no files.' }
$base = Split-Path -Parent $manifestFile
$checked = 0
foreach ($entry in $manifest.files) {
  if (-not $entry.path -or $entry.path -match '(^[\\/]|^[A-Za-z]:|\.\.)') { throw 'Backup manifest contains an unsafe path.' }
  $path = [IO.Path]::GetFullPath((Join-Path $base $entry.path))
  if (-not $path.StartsWith($base + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'Backup manifest path escapes its directory.' }
  if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Backup member is missing: $($entry.path)" }
  $actualSize = (Get-Item -LiteralPath $path).Length
  if ($actualSize -ne [long]$entry.size_bytes) { throw "Backup member has a size mismatch: $($entry.path)" }
  if (-not $DryRun) {
    $actualHash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
    if ($actualHash -cne ([string]$entry.sha256).ToUpperInvariant()) { throw "Backup member has a checksum mismatch: $($entry.path)" }
  }
  $checked++
}
@{ status = if ($DryRun) { 'paths_and_sizes_checked' } else { 'checksum_verified' }; files_checked = $checked; restore_verified = $false } | ConvertTo-Json -Compress
