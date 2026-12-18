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
    'USE_MOYASAR=true',
    'MOYASAR_MODE=sandbox',
    'MOYASAR_PUBLISHABLE_KEY=pk_test_sandbox_fixture_key',
    'MOYASAR_ENABLED_PAYMENT_METHODS=card,mada',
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
    Assert-ConfigTest ($config.FLUTTER_BUILD_ENV -eq 'development' -and $config.MOYASAR_MODE -eq 'sandbox' -and $config.USE_MOYASAR -eq 'true') "$relative explicitly selects Sandbox development"
    Assert-ConfigTest ($config.MOYASAR_PUBLISHABLE_KEY -like 'pk_test_*' -and $config.MOYASAR_ENABLED_PAYMENT_METHODS -eq 'card,mada') "$relative enables only configured Card and Mada methods"
    Assert-ConfigTest (@($names | Where-Object { $_ -match 'SERVICE|SECRET|TOKEN|PASSWORD|DATABASE_URL|CREDENTIAL|REFRESH' }).Count -eq 0) "$relative excludes server secrets"
    Assert-ConfigTest ((Get-Content -LiteralPath $configPath -Raw) -notmatch 'server_only_sentinel') "$relative does not contain secret sentinel values"
  }

  $stcBaseline = @(
    $baseline | Where-Object { $_ -notmatch '^MOYASAR_ENABLED_PAYMENT_METHODS=' }
  ) + @('MOYASAR_ENABLED_PAYMENT_METHODS=card,mada', 'MOYASAR_STC_PAY_ENABLED=true')
  [IO.File]::WriteAllLines($envPath, $stcBaseline)
  & $scriptPath -ProjectRoot $tempRoot | Out-Null
  $stcConfig = Get-Content -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($stcConfig.MOYASAR_STC_PAY_ENABLED -eq 'true' -and $stcConfig.MOYASAR_ENABLED_PAYMENT_METHODS -eq 'card,mada,stc_pay') 'STC Pay opt-in is included in the development allowlist'

  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://sample-project.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_sample_value','USE_MOYASAR=true','MOYASAR_MODE=sandbox','MOYASAR_PUBLISHABLE_KEY=pk_test_sandbox_fixture_key','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada','SUPABASE_READ_URL=https://sample-project-read.supabase.co','PASSWORD_RECOVERY_REDIRECT=coffee://reset'))
  & $scriptPath -ProjectRoot $tempRoot | Out-Null
  $config = Get-Content -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($config.SUPABASE_READ_URL -eq 'https://sample-project-read.supabase.co' -and $config.PASSWORD_RECOVERY_REDIRECT -eq 'coffee://reset') 'optional public settings are passed through'

  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://sample-project.supabase.co','USE_MOYASAR=true','MOYASAR_MODE=sandbox','MOYASAR_PUBLISHABLE_KEY=pk_test_sandbox_fixture_key','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada'))
  Remove-Item -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -ErrorAction SilentlyContinue
  $failed = $false
  try { & $scriptPath -ProjectRoot $tempRoot 2>$null | Out-Null } catch { $failed = $true }
  Assert-ConfigTest $failed 'missing development Supabase key fails clearly'

  Remove-Item -LiteralPath $envPath
  & $scriptPath -ProjectRoot $tempRoot | Out-Null
  $config = Get-Content -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($config.FLUTTER_BUILD_ENV -eq 'development' -and $config.USE_MOYASAR -eq 'false' -and -not $config.SUPABASE_URL) 'missing optional development environment still prepares a bootable app config'

  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://sample-project.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_sample_value','USE_MOYASAR=true','MOYASAR_MODE=production','MOYASAR_PUBLISHABLE_KEY=pk_live_production_fixture_key','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada'))
  & $scriptPath -ProjectRoot $tempRoot | Out-Null
  $config = Get-Content -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($config.USE_MOYASAR -eq 'false' -and -not $config.MOYASAR_PUBLISHABLE_KEY -and $config.SUPABASE_URL -eq 'https://sample-project.supabase.co') 'production payment credentials are never passed to development builds'

  [IO.File]::WriteAllLines($envPath, $baseline)
  & $scriptPath -ProjectRoot $tempRoot | Out-Null

  [IO.File]::WriteAllLines((Join-Path $tempRoot '.env.production'), @('SUPABASE_URL=https://production-project.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_production_value','USE_MOYASAR=true','MOYASAR_MODE=production','MOYASAR_PUBLISHABLE_KEY=pk_live_production_fixture_key','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada'))
  & $scriptPath -ProjectRoot $tempRoot -Environment production | Out-Null
  $productionConfig = Get-Content -LiteralPath (Join-Path $tempRoot '.env.production.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($productionConfig.FLUTTER_BUILD_ENV -eq 'production' -and $productionConfig.MOYASAR_MODE -eq 'production' -and $productionConfig.MOYASAR_PUBLISHABLE_KEY -like 'pk_live_*') 'production values stay in a separate config file'
  Assert-ConfigTest ((Get-Content -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -Raw | ConvertFrom-Json).MOYASAR_MODE -eq 'sandbox') 'production preparation does not overwrite the development config'

  [IO.File]::WriteAllLines((Join-Path $tempRoot '.env.production'), @('SUPABASE_URL=https://production-project.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_production_value','USE_MOYASAR=true','MOYASAR_MODE=sandbox','MOYASAR_PUBLISHABLE_KEY=pk_test_sandbox_fixture_key','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada'))
  $failed = $false
  try { & $scriptPath -ProjectRoot $tempRoot -Environment production 2>$null | Out-Null } catch { $failed = $true }
  Assert-ConfigTest $failed 'production build rejects Sandbox payment credentials'

  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://sample-project.supabase.co','SUPABASE_PUBLISHABLE_KEY=service_role_not_allowed','USE_MOYASAR=true','MOYASAR_MODE=sandbox','MOYASAR_PUBLISHABLE_KEY=pk_test_sandbox_fixture_key','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada'))
  $failed = $false
  try { & $scriptPath -ProjectRoot $tempRoot 2>$null | Out-Null } catch { $failed = $true }
  Assert-ConfigTest $failed 'non-publishable key fails closed'

  "CONFIG_REGRESSION_PASS=$pass"
}
finally {
  if (Test-Path -LiteralPath $tempRoot) { Remove-Item -LiteralPath $tempRoot -Recurse -Force }
}
