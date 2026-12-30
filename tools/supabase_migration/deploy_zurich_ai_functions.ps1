param(
  [Parameter(Mandatory=$true)][ValidateSet('BundleOnly','Deploy')][string]$Action,
  [string[]]$Function=@('ai-assistant','admin-ai-agent','admin-ai-agent-worker')
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$configLoader = Join-Path $PSScriptRoot 'load_destination_config.ps1'
& $configLoader -Action LoadReadOnly | Out-Null
if ($env:DEST_PROJECT_REF -cne 'rvmrcmxktkfjaknohopv') {
  throw 'Zurich target identity check failed.'
}

$mode = if ($Action -eq 'Deploy') { '--deploy' } else { '--bundle-only' }
$node = Get-Command node -ErrorAction Stop
Push-Location $root
try {
  & $node.Source 'tools/supabase_migration/deploy_zurich_ai_functions.mjs' $mode @Function
  if ($LASTEXITCODE -ne 0) { throw 'Zurich AI function operation failed.' }
} finally {
  Pop-Location
}
