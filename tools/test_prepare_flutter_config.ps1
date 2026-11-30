$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$scriptPath = Join-Path $PSScriptRoot 'prepare_flutter_config.ps1'
$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ('coffee-env-test-' + [guid]::NewGuid().ToString('N'))
$pass = 0

function Assert-ConfigTest([bool]$Condition, [string]$Name) {
  if (-not $Condition) { throw "Configuration regression failed: $Name" }
  $script:pass++
}

try {
  New-Item -ItemType Directory -Force -Path (Join-Path $tempRoot 'ios/Flutter'), (Join-Path $tempRoot 'app/admin_app') | Out-Null
  $envPath = Join-Path $tempRoot '.env'
  $baseline = @(
    'SUPABASE_URL=https://sample-project.supabase.co',
    'SUPABASE_PUBLISHABLE_KEY=sb_publishable_sample_value',
    'SUPABASE_SERVICE_ROLE_KEY=server_only_sentinel',
    'SUPABASE_ACCESS_TOKEN=server_only_sentinel',
    'SUPABASE_DB_PASSWORD=server_only_sentinel'
  )

  [IO.File]::WriteAllLines($envPath, $baseline)
  $null = & $scriptPath -ProjectRoot $tempRoot
  Assert-ConfigTest $true 'minimum required settings are accepted'
  foreach ($relative in @('.env.flutter.json', 'app/admin_app/.env.flutter.json')) {
    $configPath = Join-Path $tempRoot $relative
    $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
    $names = @($config.PSObject.Properties.Name)
    Assert-ConfigTest ($names -contains 'SUPABASE_URL' -and $names -contains 'SUPABASE_PUBLISHABLE_KEY') "$relative has required client settings"
    Assert-ConfigTest (@($names | Where-Object { $_ -match 'SERVICE|SECRET|TOKEN|PASSWORD|DATABASE_URL|CREDENTIAL|REFRESH' }).Count -eq 0) "$relative excludes server secrets"
    Assert-ConfigTest ((Get-Content -LiteralPath $configPath -Raw) -notmatch 'server_only_sentinel') "$relative does not contain secret sentinel values"
  }

  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://sample-project.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_sample_value','SUPABASE_READ_URL=https://sample-project-read.supabase.co','PASSWORD_RECOVERY_REDIRECT=coffee://reset'))
  & $scriptPath -ProjectRoot $tempRoot | Out-Null
  $config = Get-Content -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($config.SUPABASE_READ_URL -eq 'https://sample-project-read.supabase.co' -and $config.PASSWORD_RECOVERY_REDIRECT -eq 'coffee://reset') 'optional public settings are passed through'

  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://sample-project.supabase.co'))
  $failed = $false
  try { & $scriptPath -ProjectRoot $tempRoot 2>$null | Out-Null } catch { $failed = $true }
  Assert-ConfigTest $failed 'missing publishable key fails clearly'

  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://sample-project.supabase.co','SUPABASE_PUBLISHABLE_KEY=service_role_not_allowed'))
  $failed = $false
  try { & $scriptPath -ProjectRoot $tempRoot 2>$null | Out-Null } catch { $failed = $true }
  Assert-ConfigTest $failed 'non-publishable key fails closed'

  "CONFIG_REGRESSION_PASS=$pass"
}
finally {
  if (Test-Path -LiteralPath $tempRoot) { Remove-Item -LiteralPath $tempRoot -Recurse -Force }
}
