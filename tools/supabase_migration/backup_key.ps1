param(
  [ValidateSet('Create','Use')][string]$Action = 'Use',
  [string]$KeyPath = (Join-Path $env:USERPROFILE '.supabase-migration-keys/source-backup-key.dpapi')
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$keyRoot = [IO.Path]::GetFullPath((Join-Path $env:USERPROFILE '.supabase-migration-keys'))
$path = [IO.Path]::GetFullPath($KeyPath)
if (-not $path.StartsWith($keyRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'Backup key must stay in the separate recovery-key directory.' }
if ($Action -eq 'Create') {
  if (Test-Path -LiteralPath $path) { throw 'Backup key already exists; refusing to replace it.' }
  New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force | Out-Null
  $bytes = [byte[]]::new(32)
  [Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
  $protected = [Security.Cryptography.ProtectedData]::Protect($bytes,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
  [IO.File]::WriteAllBytes($path,$protected)
  [Array]::Clear($bytes,0,$bytes.Length)
  @{ status='created'; key_path=$path; protection='Windows DPAPI CurrentUser'; portable=$false } | ConvertTo-Json -Compress
  return
}
if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw 'Backup key is missing.' }
$bytes = [Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($path),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
if ($bytes.Length -ne 32) { throw 'Backup key has invalid length.' }
$env:MIGRATION_BACKUP_PASSPHRASE = [Convert]::ToBase64String($bytes)
[Array]::Clear($bytes,0,$bytes.Length)
@{ status='loaded_in_process'; key_path=$path; value_printed=$false; portable=$false } | ConvertTo-Json -Compress
