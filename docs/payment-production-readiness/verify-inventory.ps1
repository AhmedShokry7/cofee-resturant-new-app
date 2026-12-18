param()
$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot)
$manifest = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'INVENTORY.md')
$entries = [regex]::Matches($manifest, '(?m)^## (\d{14}_[a-z0-9_]+\.sql)\r?\n\r?\nSHA256 ([0-9A-F]{64})\r?$')
if ($entries.Count -ne 11) { throw 'Unexpected migration inventory' }
$previous = ''
foreach ($entry in $entries) {
  $name = $entry.Groups[1].Value
  $version = $name.Substring(0, 14)
  if ($version -le $previous) { throw "Duplicate or unordered migration $name" }
  $previous = $version
  $path = Join-Path $root "supabase/migrations/$name"
  if ((Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash -ne $entry.Groups[2].Value) {
    throw "Review changed bytes in $name before deployment"
  }
}
Write-Output 'Verified 11 ordered local migration fingerprints. No hosted action.'
