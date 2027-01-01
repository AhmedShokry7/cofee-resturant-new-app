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
  foreach ($wrapperName in @('build_apk.ps1', 'build_admin_web.ps1')) {
    $wrapper = Join-Path $tempRoot $wrapperName
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $wrapperName) -Destination $wrapper
    foreach ($override in @('-DUSE_MOYASAR=false', '--dart-define=USE_MOYASAR=false', '--dart-define-from-file=.env')) {
      $rejected = $false
      try { & $wrapper $override 2>$null | Out-Null } catch {
        $rejected = $_.Exception.Message -like 'Do not override Flutter compile-time*'
      }
      Assert-ConfigTest $rejected "$wrapperName rejects a compile-time override"
    }
  }
  $baseline = @(
    'SUPABASE_URL=https://rvmrcmxktkfjaknohopv.supabase.co',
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

  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://ldnjeyytwenxrteggjry.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_fixture'))
  $failed = $false
  try { & $scriptPath -ProjectRoot $tempRoot 2>$null | Out-Null } catch { $failed = $true }
  Assert-ConfigTest $failed 'development build rejects the inherited unrelated Supabase project'
  [IO.File]::WriteAllLines($envPath, $baseline)

  $stcBaseline = @(
    $baseline | Where-Object { $_ -notmatch '^MOYASAR_ENABLED_PAYMENT_METHODS=' }
  ) + @('MOYASAR_ENABLED_PAYMENT_METHODS=card,mada', 'MOYASAR_STC_PAY_ENABLED=true')
  [IO.File]::WriteAllLines($envPath, $stcBaseline)
  & $scriptPath -ProjectRoot $tempRoot | Out-Null
  $stcConfig = Get-Content -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($stcConfig.MOYASAR_STC_PAY_ENABLED -eq 'true' -and $stcConfig.MOYASAR_ENABLED_PAYMENT_METHODS -eq 'card,mada,stc_pay') 'STC Pay opt-in is included in the development allowlist'

  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://rvmrcmxktkfjaknohopv.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_sample_value','USE_MOYASAR=true','MOYASAR_MODE=sandbox','MOYASAR_PUBLISHABLE_KEY=pk_test_sandbox_fixture_key','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada','SUPABASE_READ_URL=https://rvmrcmxktkfjaknohopv.supabase.co','PASSWORD_RECOVERY_REDIRECT=coffee://reset'))
  & $scriptPath -ProjectRoot $tempRoot | Out-Null
  $config = Get-Content -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($config.SUPABASE_READ_URL -eq 'https://rvmrcmxktkfjaknohopv.supabase.co' -and $config.PASSWORD_RECOVERY_REDIRECT -eq 'coffee://reset') 'optional public settings are passed through only for the approved project'

  $webGoogleId = '307455761880-samplewebclient.apps.googleusercontent.com'
  $androidGoogleId = '496541472556-sampleandroidwebclient.apps.googleusercontent.com'
  $iosGoogleId = '307455761880-sampleiosclient.apps.googleusercontent.com'
  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://rvmrcmxktkfjaknohopv.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_sample_value',"GOOGLE_SERVER_CLIENT_ID=$webGoogleId","GOOGLE_ANDROID_SERVER_CLIENT_ID=$androidGoogleId","GOOGLE_IOS_CLIENT_ID=$iosGoogleId"))
  & $scriptPath -ProjectRoot $tempRoot | Out-Null
  $config = Get-Content -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($config.GOOGLE_SERVER_CLIENT_ID -eq $webGoogleId) 'Google Web client passes through to isolated builds'
  Assert-ConfigTest ($config.GOOGLE_ANDROID_SERVER_CLIENT_ID -eq $androidGoogleId) 'Google Android server client passes through to isolated builds'
  Assert-ConfigTest ($config.GOOGLE_IOS_CLIENT_ID -eq $iosGoogleId) 'Google iOS client passes through to isolated builds'
  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://rvmrcmxktkfjaknohopv.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_sample_value','GOOGLE_ANDROID_SERVER_CLIENT_ID=not-a-google-client'))
  $failed = $false
  try { & $scriptPath -ProjectRoot $tempRoot 2>$null | Out-Null } catch { $failed = $true }
  Assert-ConfigTest $failed 'invalid Google Android server client ID fails closed'
  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://rvmrcmxktkfjaknohopv.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_sample_value','GOOGLE_IOS_CLIENT_ID=not-a-google-client'))
  $failed = $false
  try { & $scriptPath -ProjectRoot $tempRoot 2>$null | Out-Null } catch { $failed = $true }
  Assert-ConfigTest $failed 'invalid Google iOS client ID fails closed'

  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://rvmrcmxktkfjaknohopv.supabase.co','USE_MOYASAR=true','MOYASAR_MODE=sandbox','MOYASAR_PUBLISHABLE_KEY=pk_test_sandbox_fixture_key','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada'))
  Remove-Item -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -ErrorAction SilentlyContinue
  $failed = $false
  try { & $scriptPath -ProjectRoot $tempRoot 2>$null | Out-Null } catch { $failed = $true }
  Assert-ConfigTest $failed 'missing development Supabase key fails clearly'

  Remove-Item -LiteralPath $envPath
  & $scriptPath -ProjectRoot $tempRoot | Out-Null
  $config = Get-Content -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($config.FLUTTER_BUILD_ENV -eq 'development' -and $config.USE_MOYASAR -eq 'false' -and -not $config.SUPABASE_URL) 'missing optional development environment still prepares a bootable app config'

  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://rvmrcmxktkfjaknohopv.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_sample_value','USE_MOYASAR=true','MOYASAR_MODE=production','MOYASAR_PUBLISHABLE_KEY=pk_live_production_fixture_key','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada'))
  & $scriptPath -ProjectRoot $tempRoot | Out-Null
  $config = Get-Content -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($config.USE_MOYASAR -eq 'false' -and -not $config.MOYASAR_PUBLISHABLE_KEY -and $config.SUPABASE_URL -eq 'https://rvmrcmxktkfjaknohopv.supabase.co') 'production payment credentials are never passed to development builds'

  [IO.File]::WriteAllLines($envPath, $baseline)
  & $scriptPath -ProjectRoot $tempRoot | Out-Null

  [IO.File]::WriteAllLines((Join-Path $tempRoot '.env.production'), @('SUPABASE_URL=https://rvmrcmxktkfjaknohopv.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_production_value','USE_MOYASAR=true','MOYASAR_MODE=production','MOYASAR_PUBLISHABLE_KEY=pk_live_production_fixture_key','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada'))
  & $scriptPath -ProjectRoot $tempRoot -Environment production | Out-Null
  $productionConfig = Get-Content -LiteralPath (Join-Path $tempRoot '.env.production.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($productionConfig.FLUTTER_BUILD_ENV -eq 'production' -and $productionConfig.MOYASAR_MODE -eq 'production' -and $productionConfig.MOYASAR_PUBLISHABLE_KEY -like 'pk_live_*') 'production values stay in a separate config file'
  Assert-ConfigTest ((Get-Content -LiteralPath (Join-Path $tempRoot '.env.flutter.json') -Raw | ConvertFrom-Json).MOYASAR_MODE -eq 'sandbox') 'production preparation does not overwrite the development config'

  [IO.File]::WriteAllLines((Join-Path $tempRoot '.env.production'), @('SUPABASE_URL=https://rvmrcmxktkfjaknohopv.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_production_value','USE_MOYASAR=false','MOYASAR_MODE=production','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada'))
  & $scriptPath -ProjectRoot $tempRoot -Environment production | Out-Null
  $productionConfig = Get-Content -LiteralPath (Join-Path $tempRoot '.env.production.flutter.json') -Raw | ConvertFrom-Json
  Assert-ConfigTest ($productionConfig.FLUTTER_BUILD_ENV -eq 'production' -and $productionConfig.USE_MOYASAR -eq 'false' -and -not $productionConfig.MOYASAR_PUBLISHABLE_KEY) 'production release can build safely with online payments explicitly disabled'

  [IO.File]::WriteAllLines((Join-Path $tempRoot '.env.production'), @('SUPABASE_URL=https://rvmrcmxktkfjaknohopv.supabase.co','SUPABASE_PUBLISHABLE_KEY=sb_publishable_production_value','USE_MOYASAR=true','MOYASAR_MODE=sandbox','MOYASAR_PUBLISHABLE_KEY=pk_test_sandbox_fixture_key','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada'))
  $failed = $false
  try { & $scriptPath -ProjectRoot $tempRoot -Environment production 2>$null | Out-Null } catch { $failed = $true }
  Assert-ConfigTest $failed 'production build rejects Sandbox payment credentials'

  $adminInput = Join-Path $tempRoot 'app/admin_app/.env.production'
  $adminOutput = Join-Path $tempRoot 'app/admin_app/.env.production.flutter.json'
  Assert-ConfigTest (-not (Test-Path -LiteralPath $adminOutput)) 'Customer production preparation never writes Admin production settings'
  $failed = $false
  try { & $scriptPath -ProjectRoot $tempRoot -Environment production -AdminWeb 2>$null | Out-Null } catch { $failed = $true }
  Assert-ConfigTest $failed 'Admin production cannot reuse the root or development environment'
  $approvedUrl = 'SUPABASE_URL=https://rvmrcmxktkfjaknohopv.supabase.co'
  $adminKey = 'SUPABASE_PUBLISHABLE_KEY=sb_publishable_admin_fixture'
  [IO.File]::WriteAllLines($adminInput, @($approvedUrl, $adminKey, 'MOYASAR_PUBLISHABLE_KEY=pk_test_disallowed', 'SUPABASE_SERVICE_ROLE_KEY=server_only_sentinel'))
  & $scriptPath -ProjectRoot $tempRoot -Environment production -AdminWeb | Out-Null
  $adminConfig = Get-Content -LiteralPath $adminOutput -Raw | ConvertFrom-Json
  Assert-ConfigTest (($adminConfig.PSObject.Properties.Name -join ',') -eq 'FLUTTER_BUILD_ENV,SUPABASE_URL,SUPABASE_PUBLISHABLE_KEY') 'Admin Web only receives the approved public allowlist'
  Assert-ConfigTest ($adminConfig.FLUTTER_BUILD_ENV -eq 'production' -and $adminConfig.SUPABASE_PUBLISHABLE_KEY -eq 'sb_publishable_admin_fixture' -and $adminConfig.SUPABASE_URL -eq $approvedUrl.Split('=')[1]) 'Admin Web reads its own production target'
  Assert-ConfigTest ((Get-Content -LiteralPath (Join-Path $tempRoot '.env.production.flutter.json') -Raw | ConvertFrom-Json).MOYASAR_MODE -eq 'production') 'Admin preparation preserves Customer production settings'
  foreach ($invalid in @(
    @('SUPABASE_URL=https://ldnjeyytwenxrteggjry.supabase.co', $adminKey),
    @($approvedUrl, 'SUPABASE_PUBLISHABLE_KEY=sb_secret_not_allowed'),
    @($approvedUrl, $adminKey, $adminKey)
  )) {
    [IO.File]::WriteAllLines($adminInput, $invalid)
    $failed = $false
    try { & $scriptPath -ProjectRoot $tempRoot -Environment production -AdminWeb 2>$null | Out-Null } catch { $failed = $true }
    Assert-ConfigTest $failed 'Admin production rejects an unrelated project, privileged key or duplicate declaration'
  }

  [IO.File]::WriteAllLines($envPath, @('SUPABASE_URL=https://rvmrcmxktkfjaknohopv.supabase.co','SUPABASE_PUBLISHABLE_KEY=service_role_not_allowed','USE_MOYASAR=true','MOYASAR_MODE=sandbox','MOYASAR_PUBLISHABLE_KEY=pk_test_sandbox_fixture_key','MOYASAR_ENABLED_PAYMENT_METHODS=card,mada'))
  $failed = $false
  try { & $scriptPath -ProjectRoot $tempRoot 2>$null | Out-Null } catch { $failed = $true }
  Assert-ConfigTest $failed 'non-publishable key fails closed'

  "CONFIG_REGRESSION_PASS=$pass"
}
finally {
  if (Test-Path -LiteralPath $tempRoot) { Remove-Item -LiteralPath $tempRoot -Recurse -Force }
}
