# Local release scan. Prints booleans and variable names only, never values.
$rootPath = Split-Path -Parent $PSScriptRoot
$values = @{}
foreach ($line in [System.IO.File]::ReadAllLines((Join-Path $rootPath '.env'))) {
  if ($line -match '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)$') {
    $values[$matches[1]] = $matches[2].Trim().Trim('"', "'")
  }
}
$config = [System.IO.File]::ReadAllText((Join-Path $rootPath 'lib/core/config/supabase_public_config.dart'))
$urlMatch = [regex]::Match($config, "static const String url\s*=\s*'([^']+)'")
$keyMatch = [regex]::Match($config, "static const String publishableKey\s*=\s*'([^']+)'")
"CUSTOMER_DEFAULT_TEST_URL_MATCH=$($urlMatch.Success -and $urlMatch.Groups[1].Value -eq $values['SUPABASE_URL'])"
"CUSTOMER_DEFAULT_PUBLIC_KEY_MATCH=$($keyMatch.Success -and $keyMatch.Groups[1].Value -eq $values['SUPABASE_PUBLISHABLE_KEY'])"

if ($env:SUPABASE_SERVICE_ROLE_KEY) { $values['SUPABASE_SERVICE_ROLE_KEY'] = $env:SUPABASE_SERVICE_ROLE_KEY }
$private = @('SUPABASE_SERVICE_ROLE_KEY', 'SUPABASE_ACCESS_TOKEN', 'RESEND_API_KEY') |
  Where-Object { $values.ContainsKey($_) -and $values[$_].Length -ge 16 }
"PRIVATE_VALUES_CHECKED=$($private.Count)"

function Find-PrivateValues([byte[]] $bytes) {
  $body = [System.Text.Encoding]::Latin1.GetString($bytes)
  foreach ($name in $private) {
    if ($body.Contains($values[$name])) { $name }
  }
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$apkHits = [System.Collections.Generic.HashSet[string]]::new()
$archive = [System.IO.Compression.ZipFile]::OpenRead((Join-Path $rootPath 'build/app/outputs/flutter-apk/app-release.apk'))
try {
  foreach ($entry in $archive.Entries) {
    if (-not $entry.Name) { continue }
    $stream = $entry.Open()
    try {
      $memory = [System.IO.MemoryStream]::new()
      try {
        $stream.CopyTo($memory)
        foreach ($name in (Find-PrivateValues $memory.ToArray())) { [void]$apkHits.Add($name) }
      } finally { $memory.Dispose() }
    } finally { $stream.Dispose() }
  }
} finally { $archive.Dispose() }

$webHits = [System.Collections.Generic.HashSet[string]]::new()
Get-ChildItem (Join-Path $rootPath 'app/admin_app/build/web') -File -Recurse | ForEach-Object {
  foreach ($name in (Find-PrivateValues ([System.IO.File]::ReadAllBytes($_.FullName)))) {
    [void]$webHits.Add($name)
  }
}
"PRIVATE_VALUES_IN_APK=$(if($apkHits.Count){$apkHits -join ','}else{'none'})"
"PRIVATE_VALUES_IN_ADMIN_WEB=$(if($webHits.Count){$webHits -join ','}else{'none'})"
if ($apkHits.Count -or $webHits.Count) { exit 1 }
