param(
  [Parameter(Mandatory=$true)][ValidateSet('address','avatar','staff-denial','admin-images','admin-options')][string]$Case
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$defines = @{}
foreach ($file in @((Join-Path $root '.env'), (Join-Path $root '.env.phase2.local'))) {
  foreach ($line in [System.IO.File]::ReadAllLines($file)) {
    if ($line -match '^([A-Z][A-Z0-9_]*)=(.*)$') {
      $value = $Matches[2].Trim()
      if ($value.Length -ge 2 -and (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'")))) { $value = $value.Substring(1, $value.Length-2) }
      $defines[$Matches[1]] = $value
    }
  }
}
$defines['SCHEMAS_EXPOSED'] = 'true'
if ($Case -eq 'address') { $defines['ADDRESS_MUTATION_TESTS'] = 'true' }
$target = switch ($Case) {
  'address' { 'test/integration/address_repository_test.dart' }
  'avatar' { 'test/integration/profile_photo_repository_test.dart' }
  'staff-denial' { 'test/integration/supabase_integration_test.dart' }
  'admin-images' { 'test/product_images_e2e_test.dart' }
  'admin-options' { 'test/product_option_pricing_e2e_test.dart' }
}
$workdir = if ($Case -like 'admin-*') { Join-Path $root 'app/admin_app' } else { $root }
$temp = Join-Path $root '.tmp/phase3-live-defines.json'
$log = Join-Path $root ('.tmp/phase3-' + $Case + '.log')
try {
  [System.IO.File]::WriteAllText($temp, ($defines | ConvertTo-Json -Depth 3), [System.Text.UTF8Encoding]::new($false))
  Push-Location $workdir
  try {
    & flutter test $target --dart-define-from-file=$temp --no-pub *> $log
    $code = $LASTEXITCODE
  } finally { Pop-Location }
  Write-Output "case=$Case exit=$code log=$log"
  exit $code
} finally {
  if (Test-Path $temp) { Remove-Item -LiteralPath $temp -Force }
}
