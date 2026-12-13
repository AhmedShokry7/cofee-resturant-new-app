param(
  [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$envPath = Join-Path $ProjectRoot '.env'
$configPaths = @(
  (Join-Path $ProjectRoot '.env.flutter.json'),
  (Join-Path $ProjectRoot 'app/admin_app/.env.flutter.json')
)

if (-not (Test-Path -LiteralPath $envPath -PathType Leaf)) {
  throw "Missing $envPath. Create it from .env.example and fill in the Supabase URL and publishable key."
}

$publicKeys = @(
  'SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY', 'SUPABASE_READ_URL',
  'PASSWORD_RECOVERY_REDIRECT', 'GOOGLE_SERVER_CLIENT_ID',
  'MOYASAR_PUBLISHABLE_KEY', 'MOYASAR_STC_PAY_ENABLED',
  'MOYASAR_ENABLED_PAYMENT_METHODS',
  'MOYASAR_APPLE_PAY_MERCHANT_ID', 'MOYASAR_SAMSUNG_PAY_SERVICE_ID',
  'MOYASAR_MERCHANT_NAME', 'MOYASAR_MODE', 'USE_MOYASAR'
)
$values = @{}
foreach ($line in Get-Content -LiteralPath $envPath) {
  if ($line -match '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$') {
    $name = $matches[1]
    if ($name -in $publicKeys) {
      if ($values.ContainsKey($name)) { throw "Duplicate public setting '$name' in .env." }
      $values[$name] = $matches[2].Trim().Trim('"').Trim("'")
    }
  }
}

$url = $values['SUPABASE_URL']
$key = $values['SUPABASE_PUBLISHABLE_KEY']
if ($url -notmatch '^https://[a-z0-9-]+\.supabase\.co$') {
  throw 'SUPABASE_URL in .env is missing or invalid.'
}
if ($key -notmatch '^sb_publishable_[A-Za-z0-9_-]+$') {
  throw 'SUPABASE_PUBLISHABLE_KEY in .env is missing or is not a publishable key. Refusing to pass a secret key to Flutter.'
}
if ($values['SUPABASE_READ_URL'] -and $values['SUPABASE_READ_URL'] -notmatch '^https://[a-z0-9-]+\.supabase\.co$') {
  throw 'SUPABASE_READ_URL in .env is invalid.'
}
if ($values['PASSWORD_RECOVERY_REDIRECT']) {
  try { $null = [uri]$values['PASSWORD_RECOVERY_REDIRECT'] } catch { throw 'PASSWORD_RECOVERY_REDIRECT in .env is invalid.' }
}

$jsonValues = [ordered]@{
  SUPABASE_URL = $url
  SUPABASE_PUBLISHABLE_KEY = $key
}
foreach ($setting in @('SUPABASE_READ_URL', 'PASSWORD_RECOVERY_REDIRECT')) {
  if ($values[$setting]) { $jsonValues[$setting] = $values[$setting] }
}
$googleClientId = $values['GOOGLE_SERVER_CLIENT_ID']
if ($googleClientId) {
  $jsonValues['GOOGLE_SERVER_CLIENT_ID'] = $googleClientId
}
$moyasarPublicKey = $values['MOYASAR_PUBLISHABLE_KEY']
$useMoyasar = $values['USE_MOYASAR']
if ($useMoyasar -eq 'true') {
  $moyasarMode = $values['MOYASAR_MODE']
  if ($moyasarMode -notin @('sandbox', 'production')) {
    throw 'USE_MOYASAR=true requires MOYASAR_MODE=sandbox or production.'
  }
  $expectedPrefix = if ($moyasarMode -eq 'production') { 'pk_live_' } else { 'pk_test_' }
  if ($moyasarPublicKey -notmatch "^$([regex]::Escape($expectedPrefix))[A-Za-z0-9_-]+$") {
    throw "MOYASAR_MODE=$moyasarMode requires a matching Moyasar publishable key."
  }
  $jsonValues['MOYASAR_PUBLISHABLE_KEY'] = $moyasarPublicKey
  $jsonValues['MOYASAR_MODE'] = $moyasarMode
  $jsonValues['USE_MOYASAR'] = 'true'
} elseif ($useMoyasar -and $useMoyasar -ne 'false') {
  throw 'USE_MOYASAR must be true or false.'
}
foreach ($publicSetting in @('MOYASAR_STC_PAY_ENABLED','MOYASAR_ENABLED_PAYMENT_METHODS','MOYASAR_APPLE_PAY_MERCHANT_ID','MOYASAR_SAMSUNG_PAY_SERVICE_ID','MOYASAR_MERCHANT_NAME')) {
  if ($values[$publicSetting]) { $jsonValues[$publicSetting] = $values[$publicSetting] }
}
$appleMerchantId = $values['MOYASAR_APPLE_PAY_MERCHANT_ID']
if ($appleMerchantId -and $appleMerchantId -notmatch '^merchant\.[A-Za-z0-9.-]+$') {
  throw 'MOYASAR_APPLE_PAY_MERCHANT_ID must be a registered Apple Merchant ID.'
}
$paymentConfigPath = Join-Path $ProjectRoot 'ios/Flutter/Payment.xcconfig'
$entitlementsFile = if ($appleMerchantId) { 'Runner/Runner.entitlements' } else { '' }
$paymentXcconfig = @(
  "MOYASAR_APPLE_PAY_MERCHANT_ID = $appleMerchantId",
  "MOYASAR_CODE_SIGN_ENTITLEMENTS = $entitlementsFile"
) -join "`n"
[System.IO.File]::WriteAllText(
  $paymentConfigPath,
  $paymentXcconfig,
  [System.Text.UTF8Encoding]::new($false)
)
$json = $jsonValues | ConvertTo-Json
foreach ($configPath in $configPaths) {
  [System.IO.File]::WriteAllText(
    $configPath,
    $json,
    [System.Text.UTF8Encoding]::new($false)
  )
}
Write-Output 'Generated client-safe config for customer and admin Flutter apps (public allowlist only).'
if ($googleClientId) {
  Write-Output 'Flutter config is ready (Supabase + Google server client ID).'
} else {
  Write-Output 'Flutter Supabase config is ready (URL and publishable key only).'
}
