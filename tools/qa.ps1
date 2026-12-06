param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $QaArguments
)

$ErrorActionPreference = 'Stop'
$statePath = Join-Path $PSScriptRoot '..\.codex\mo-qa-first-start.pending'
$apiKeyWasSet = Test-Path Env:MOMENTIC_API_KEY
$savedApiKey = $env:MOMENTIC_API_KEY

try {
    # Saved CLI sign-in is authoritative for this project launcher.
    Remove-Item Env:MOMENTIC_API_KEY -ErrorAction SilentlyContinue

    $arguments = @($QaArguments)
    if ($arguments.Count -gt 0 -and $arguments[0] -eq 'start' -and (Test-Path $statePath)) {
        if ($arguments -notcontains '--setup') { $arguments += '--setup' }
        if ($arguments -notcontains '--setup-for') {
            $arguments += @('--setup-for', 'd0c106ac-42fd-506b-811c-baf1951fdded')
        }
    }

    & deno run -A npm:qa @arguments
    $exitCode = $LASTEXITCODE

    if ($exitCode -eq 0 -and $arguments.Count -gt 0 -and $arguments[0] -eq 'start' -and (Test-Path $statePath)) {
        Remove-Item -LiteralPath $statePath -Force
    }
    exit $exitCode
}
finally {
    if ($apiKeyWasSet) {
        $env:MOMENTIC_API_KEY = $savedApiKey
    }
    else {
        Remove-Item Env:MOMENTIC_API_KEY -ErrorAction SilentlyContinue
    }
}
