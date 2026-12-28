param(
  [ValidateSet('Create','Verify','UsePortable','ExportPassphrase')][string]$Action = 'Verify',
  [string]$SealedPath,
  [string]$PassphraseFile,
  [string]$ExportPath,
  [switch]$IConfirmEncryptedExternalStorage
)
$ErrorActionPreference='Stop'
$keyDir=Join-Path $env:USERPROFILE '.supabase-migration-keys'
$original=Join-Path $keyDir 'source-backup-key.dpapi'
$protectedPassphrase=Join-Path $keyDir 'portable-passphrase.dpapi'
if (-not $SealedPath) { $SealedPath=Join-Path $keyDir 'portable-key.enc' }
$magic=[Text.Encoding]::ASCII.GetBytes('NCPK0001')
function Get-PassphraseBytes {
  if ($PassphraseFile) {
    $value=[IO.File]::ReadAllText([IO.Path]::GetFullPath($PassphraseFile)).Trim()
    $bytes=[Convert]::FromBase64String($value)
  } else {
    if (-not (Test-Path -LiteralPath $protectedPassphrase)) { throw 'Local DPAPI passphrase copy is missing.' }
    $bytes=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($protectedPassphrase),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
  }
  if ($bytes.Length -ne 32) { throw 'Recovery passphrase has invalid length.' }
  return ,$bytes
}
function Unseal-Key([byte[]]$passphrase) {
  $bytes=[IO.File]::ReadAllBytes([IO.Path]::GetFullPath($SealedPath))
  if ($bytes.Length -ne 84 -or -not [Linq.Enumerable]::SequenceEqual([byte[]]$bytes[0..7],[byte[]]$magic)) { throw 'Portable key envelope format mismatch.' }
  $salt=[byte[]]$bytes[8..23];$nonce=[byte[]]$bytes[24..35];$ciphertext=[byte[]]$bytes[36..67];$tag=[byte[]]$bytes[68..83]
  $wrapKey=[Security.Cryptography.Rfc2898DeriveBytes]::Pbkdf2($passphrase,$salt,600000,[Security.Cryptography.HashAlgorithmName]::SHA256,32)
  $plain=[byte[]]::new(32)
  $aes=[Security.Cryptography.AesGcm]::new($wrapKey,16)
  try { $aes.Decrypt($nonce,$ciphertext,$tag,$plain) }
  finally { $aes.Dispose();[Array]::Clear($wrapKey,0,$wrapKey.Length) }
  return ,$plain
}
if ($Action -eq 'Create') {
  if ((Test-Path -LiteralPath $SealedPath) -or (Test-Path -LiteralPath $protectedPassphrase)) { throw 'Portable recovery materials already exist; refusing replacement.' }
  if (-not (Test-Path -LiteralPath $original)) { throw 'Original DPAPI backup key missing.' }
  $backupKey=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($original),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
  if ($backupKey.Length -ne 32) { throw 'Original backup key length mismatch.' }
  $passphrase=[byte[]]::new(32);[Security.Cryptography.RandomNumberGenerator]::Fill($passphrase)
  $salt=[byte[]]::new(16);[Security.Cryptography.RandomNumberGenerator]::Fill($salt)
  $nonce=[byte[]]::new(12);[Security.Cryptography.RandomNumberGenerator]::Fill($nonce)
  $wrapKey=[Security.Cryptography.Rfc2898DeriveBytes]::Pbkdf2($passphrase,$salt,600000,[Security.Cryptography.HashAlgorithmName]::SHA256,32)
  $ciphertext=[byte[]]::new(32);$tag=[byte[]]::new(16)
  $aes=[Security.Cryptography.AesGcm]::new($wrapKey,16)
  try { $aes.Encrypt($nonce,$backupKey,$ciphertext,$tag) }
  finally { $aes.Dispose();[Array]::Clear($wrapKey,0,$wrapKey.Length) }
  [IO.File]::WriteAllBytes($SealedPath,[byte[]]($magic+$salt+$nonce+$ciphertext+$tag))
  [IO.File]::WriteAllBytes($protectedPassphrase,[Security.Cryptography.ProtectedData]::Protect($passphrase,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser))
  [Array]::Clear($backupKey,0,$backupKey.Length);[Array]::Clear($passphrase,0,$passphrase.Length)
}
if ($Action -eq 'ExportPassphrase') {
  if (-not $IConfirmEncryptedExternalStorage -or -not $ExportPath) { throw 'An explicit encrypted external storage path and confirmation are required.' }
  $path=[IO.Path]::GetFullPath($ExportPath)
  if ($path.StartsWith($keyDir,[StringComparison]::OrdinalIgnoreCase) -or $path.StartsWith((Resolve-Path (Join-Path $PSScriptRoot '../..')).Path,[StringComparison]::OrdinalIgnoreCase)) { throw 'Export path must be outside the repository and local key directory.' }
  if (Test-Path -LiteralPath $path) { throw 'Passphrase export target already exists.' }
  $passphrase=Get-PassphraseBytes
  [IO.File]::WriteAllText($path,[Convert]::ToBase64String($passphrase),[Text.UTF8Encoding]::new($false))
  [Array]::Clear($passphrase,0,$passphrase.Length)
  @{ status='exported_to_operator_confirmed_encrypted_storage'; path=$path; passphrase_printed=$false }|ConvertTo-Json -Compress
  return
}
$passphrase=Get-PassphraseBytes
$recovered=Unseal-Key $passphrase
if ($Action -eq 'Verify' -or $Action -eq 'Create') {
  $originalKey=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($original),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
  if (-not [Security.Cryptography.CryptographicOperations]::FixedTimeEquals($recovered,$originalKey)) { throw 'Portable recovery key does not match backup key.' }
  [Array]::Clear($originalKey,0,$originalKey.Length)
}
if ($Action -eq 'UsePortable') { $env:MIGRATION_BACKUP_PASSPHRASE=[Convert]::ToBase64String($recovered) }
[Array]::Clear($passphrase,0,$passphrase.Length);[Array]::Clear($recovered,0,$recovered.Length)
@{ status=if($Action -eq 'UsePortable'){'loaded_from_portable_envelope'}else{'portable_envelope_verified'}; encrypted_envelope=$SealedPath; independent_passphrase_dpapi_copy=$protectedPassphrase; key_printed=$false; passphrase_printed=$false; external_escrow_verified=$false }|ConvertTo-Json -Compress
