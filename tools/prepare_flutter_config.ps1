param(
  [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot),
  [ValidateSet('development', 'production')]
  [string]$Environment = 'development',
  [switch]$AdminWeb,
  [string]$MigrationTargetRef
)

$ErrorActionPreference = 'Stop'
$isDevelopment = $Environment -eq 'development'
if ($MigrationTargetRef) {
  if ($isDevelopment -or $MigrationTargetRef -cnotmatch '^[a-z0-9]{20}$' -or $MigrationTargetRef -ceq 'webzzasosevzymftgszn') {
    throw 'MigrationTargetRef requires production mode and a distinct target project.'
  }
}
$envFileName = if ($isDevelopment) { '.env' } else { '.env.production' }
$configFileName = if ($isDevelopment) {
  '.env.flutter.json'
} else {
  '.env.production.flutter.json'
}
if ($AdminWeb -and $isDevelopment) {
  throw 'AdminWeb is reserved for the standalone production web build.'
}
$adminRoot = Join-Path $ProjectRoot 'app/admin_app'
$configRoot = if ($AdminWeb) { $adminRoot } else { $ProjectRoot }
$envPath = Join-Path $configRoot $envFileName
$configPaths = @(
  (Join-Path $configRoot $configFileName)
  if ($isDevelopment) { Join-Path $adminRoot $configFileName }
)

if (-not (Test-Path -LiteralPath $envPath -PathType Leaf) -and -not $isDevelopment) {
  throw "Missing $envPath. Production builds require their own .env.production file; development settings are never reused."
}

$publicKeys = @(
  'SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY', 'SUPABASE_READ_URL',
  'PASSWORD_RECOVERY_REDIRECT', 'GOOGLE_SERVER_CLIENT_ID', 'GOOGLE_ANDROID_SERVER_CLIENT_ID', 'GOOGLE_IOS_CLIENT_ID',
  'MOYASAR_PUBLISHABLE_KEY', 'MOYASAR_STC_PAY_ENABLED',
  'MOYASAR_ENABLED_PAYMENT_METHODS',
  'MOYASAR_APPLE_PAY_MERCHANT_ID', 'MOYASAR_SAMSUNG_PAY_SERVICE_ID',
  'MOYASAR_MERCHANT_NAME', 'MOYASAR_MODE', 'USE_MOYASAR'
)
if ($AdminWeb) {
  # Admin payment actions go through authenticated server RPCs. The browser
  # has no checkout SDK and must not receive Customer payment configuration.
  $publicKeys = @('SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY')
}
$values = @{}
if (Test-Path -LiteralPath $envPath -PathType Leaf) {
foreach ($line in Get-Content -LiteralPath $envPath) {
  if ($line -match '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$') {
    $name = $matches[1]
    if ($name -in $publicKeys) {
      if ($values.ContainsKey($name)) { throw "Duplicate public setting '$name' in $envFileName." }
      $values[$name] = $matches[2].Trim().Trim('"').Trim("'")
    }
  }
}
}

$url = $values['SUPABASE_URL']
$key = $values['SUPABASE_PUBLISHABLE_KEY']
$approvedProjectUrl = 'https://rvmrcmxktkfjaknohopv.supabase.co'
if ($url -and $url -cne $approvedProjectUrl) {
  throw 'SUPABASE_URL does not match the verified New Coffee project. Build configuration was not written.'
}
if ($values['SUPABASE_READ_URL'] -and $values['SUPABASE_READ_URL'] -cne $approvedProjectUrl) {
  throw 'SUPABASE_READ_URL does not match the verified New Coffee project. Build configuration was not written.'
}
if ($MigrationTargetRef -and $url -cne "https://$MigrationTargetRef.supabase.co") {
  throw 'Production migration URL does not match MigrationTargetRef.'
}
$includeSupabase = $false
if ($url -or $key -or -not $isDevelopment) {
  if ($url -notmatch '^https://[a-z0-9-]+\.supabase\.co$') {
    throw "SUPABASE_URL in $envFileName is missing or invalid."
  }
  if ($key -cnotmatch '^sb_publishable_[A-Za-z0-9_-]+$') {
    throw "SUPABASE_PUBLISHABLE_KEY in $envFileName is missing or is not a publishable key. Refusing to pass a secret key to Flutter."
  }
  $includeSupabase = $true
}
if ($AdminWeb) {
  $expectedAdminUrl = if ($MigrationTargetRef) { "https://$MigrationTargetRef.supabase.co" } else { 'https://rvmrcmxktkfjaknohopv.supabase.co' }
  if ($url -cne $expectedAdminUrl) {
    throw 'Admin production builds must use the approved Supabase project.'
  }
  $adminJson = [ordered]@{
    FLUTTER_BUILD_ENV = 'production'
    SUPABASE_URL = $url
    SUPABASE_PUBLISHABLE_KEY = $key
  } | ConvertTo-Json
  [IO.File]::WriteAllText($configPaths[0], $adminJson, [Text.UTF8Encoding]::new($false))
  Write-Output 'Generated Admin Web production config from app/admin_app/.env.production.'
  return
}
if ($values['SUPABASE_READ_URL'] -and $values['SUPABASE_READ_URL'] -notmatch '^https://[a-z0-9-]+\.supabase\.co$') {
  throw "SUPABASE_READ_URL in $envFileName is invalid."
}
if ($values['PASSWORD_RECOVERY_REDIRECT']) {
  try { $null = [uri]$values['PASSWORD_RECOVERY_REDIRECT'] } catch { throw "PASSWORD_RECOVERY_REDIRECT in $envFileName is invalid." }
}

$expectedMode = if ($isDevelopment) { 'sandbox' } else { 'production' }
$expectedPrefix = if ($isDevelopment) { 'pk_test_' } else { 'pk_live_' }
$moyasarPublicKey = $values['MOYASAR_PUBLISHABLE_KEY']
$enabledMethodValue = $values['MOYASAR_ENABLED_PAYMENT_METHODS']
if (-not $enabledMethodValue) { $enabledMethodValue = 'card,mada' }
$enabledMethods = @(
  $enabledMethodValue -split ',' |
    ForEach-Object { $_.Trim().ToLowerInvariant() }
)
if ($values['MOYASAR_STC_PAY_ENABLED'] -eq 'true' -and
    $enabledMethods -notcontains 'stc_pay') {
  $enabledMethods += 'stc_pay'
}
$hasCardAndMada = ($enabledMethods -contains 'card') -and ($enabledMethods -contains 'mada')
$validMoyasarKey =
  $moyasarPublicKey -match "^$([regex]::Escape($expectedPrefix))[A-Za-z0-9_-]+$" -and
  $moyasarPublicKey -notmatch '(?i)(replace|placeholder|your[_-])'
$moyasarReady =
  $values['USE_MOYASAR'] -eq 'true' -and
  $values['MOYASAR_MODE'] -eq $expectedMode -and
  $validMoyasarKey -and
  $hasCardAndMada
if (-not $isDevelopment -and -not $moyasarReady) {
  if ($values['USE_MOYASAR'] -eq 'true') {
    throw '.env.production cannot enable Moyasar without production mode, a valid pk_live_ key, and both card and mada.'
  }
  if ($values['USE_MOYASAR'] -cne 'false' -or $values['MOYASAR_MODE'] -cne 'production') {
    throw '.env.production must explicitly set MOYASAR_MODE=production and USE_MOYASAR=false until Live credentials are configured.'
  }
}

$jsonValues = [ordered]@{
  FLUTTER_BUILD_ENV = $Environment
  MOYASAR_ENABLED_PAYMENT_METHODS = ($enabledMethods -join ',')
  USE_MOYASAR = if ($moyasarReady) { 'true' } else { 'false' }
}
if ($includeSupabase) {
  $jsonValues['SUPABASE_URL'] = $url
  $jsonValues['SUPABASE_PUBLISHABLE_KEY'] = $key
}
if ($moyasarReady) {
  $jsonValues['MOYASAR_PUBLISHABLE_KEY'] = $moyasarPublicKey
  $jsonValues['MOYASAR_MODE'] = $expectedMode
} elseif (-not $isDevelopment) {
  $jsonValues['MOYASAR_MODE'] = $expectedMode
}
foreach ($setting in @('SUPABASE_READ_URL', 'PASSWORD_RECOVERY_REDIRECT')) {
  if ($values[$setting]) { $jsonValues[$setting] = $values[$setting] }
}
$googleClientId = $values['GOOGLE_SERVER_CLIENT_ID']
if ($googleClientId) {
  if ($googleClientId -notmatch '^\d+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$') {
    throw 'GOOGLE_SERVER_CLIENT_ID in the environment file is invalid.'
  }
  $jsonValues['GOOGLE_SERVER_CLIENT_ID'] = $googleClientId
}
$googleAndroidClientId = $values['GOOGLE_ANDROID_SERVER_CLIENT_ID']
if ($googleAndroidClientId) {
  if ($googleAndroidClientId -notmatch '^\d+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$') {
    throw 'GOOGLE_ANDROID_SERVER_CLIENT_ID in the environment file is invalid.'
  }
  $jsonValues['GOOGLE_ANDROID_SERVER_CLIENT_ID'] = $googleAndroidClientId
}
$googleIosClientId = $values['GOOGLE_IOS_CLIENT_ID']
if ($googleIosClientId) {
  if ($googleIosClientId -notmatch '^\d+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$') {
    throw 'GOOGLE_IOS_CLIENT_ID in the environment file is invalid.'
  }
  $jsonValues['GOOGLE_IOS_CLIENT_ID'] = $googleIosClientId
}
foreach ($publicSetting in @('MOYASAR_STC_PAY_ENABLED','MOYASAR_APPLE_PAY_MERCHANT_ID','MOYASAR_SAMSUNG_PAY_SERVICE_ID','MOYASAR_MERCHANT_NAME')) {
  if ($values[$publicSetting]) { $jsonValues[$publicSetting] = $values[$publicSetting] }
}
$appleMerchantId = $values['MOYASAR_APPLE_PAY_MERCHANT_ID']
if ($appleMerchantId -and $appleMerchantId -notmatch '^merchant\.[A-Za-z0-9.-]+$') {
  if (-not $isDevelopment) {
    throw 'MOYASAR_APPLE_PAY_MERCHANT_ID must be a registered Apple Merchant ID.'
  }
  Write-Warning 'Invalid optional Apple Pay settings are omitted from this development build.'
  $jsonValues.Remove('MOYASAR_APPLE_PAY_MERCHANT_ID')
  $appleMerchantId = ''
}
$paymentXcconfigPath = Join-Path $ProjectRoot 'ios/Flutter/Payment.xcconfig'
$entitlementsFile = if ($appleMerchantId) { 'Runner/Runner.entitlements' } else { '' }
$paymentXcconfig = @(
  "MOYASAR_APPLE_PAY_MERCHANT_ID = $appleMerchantId",
  "MOYASAR_CODE_SIGN_ENTITLEMENTS = $entitlementsFile"
) -join "`n"
[System.IO.File]::WriteAllText(
  $paymentXcconfigPath,
  $paymentXcconfig,
  [System.Text.UTF8Encoding]::new($false)
)
$json = $jsonValues | ConvertTo-Json
foreach ($configPath in $configPaths) {
  $parentPath = Split-Path -Parent $configPath
  if (-not (Test-Path -LiteralPath $parentPath -PathType Container)) {
    throw "Flutter config output directory is missing: $parentPath"
  }
  [System.IO.File]::WriteAllText(
    $configPath,
    $json,
    [System.Text.UTF8Encoding]::new($false)
  )
}
$safeModeLabel = if ($isDevelopment) { 'development config for Customer and Admin' } else { 'Customer production config from separate .env.production' }
Write-Output "Generated client-safe $safeModeLabel."
if ($moyasarReady) {
  Write-Output "Card and Mada configuration is ready for $expectedMode."
} else {
  Write-Output 'Online payment configuration is unavailable; the app can launch and Cash on Delivery remains available.'
}
