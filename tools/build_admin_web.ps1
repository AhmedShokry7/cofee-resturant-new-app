param(
  [Parameter(ValueFromRemainingArguments = $true)]
  [string[]]$FlutterArgs
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
foreach ($argument in $FlutterArgs) {
  if ($argument -match '^--dart-define(?:-from-file)?(?:=|$)' -or $argument -clike '-D*') {
    throw 'Do not override Flutter compile-time environment values. Production web builds use app/admin_app/.env.production only.'
  }
}
& (Join-Path $PSScriptRoot 'prepare_flutter_config.ps1') -ProjectRoot $projectRoot -Environment production -AdminWeb
Push-Location (Join-Path $projectRoot 'app/admin_app')
try {
  & flutter build web --release --dart-define-from-file=.env.production.flutter.json @FlutterArgs
  exit $LASTEXITCODE
}
finally {
  Pop-Location
}
