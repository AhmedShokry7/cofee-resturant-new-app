param(
    [Parameter(Mandatory = $true)]
    [string] $SnapshotDirectory,
    [string] $OutputPath = 'docs\production-audit\MIGRATION_HISTORY_SOURCE_AUDIT_20261207.csv'
)

$ErrorActionPreference = 'Stop'
$ledgerPath = Join-Path $SnapshotDirectory 'remote-migration-ledger.csv'
$mapPath = 'docs\production-audit\MIGRATION_RECONCILIATION_EXECUTION_MAP_20261207.csv'
if (-not (Test-Path -LiteralPath $ledgerPath)) { throw "Missing remote ledger: $ledgerPath" }
if (-not (Test-Path -LiteralPath $mapPath)) { throw "Missing execution map: $mapPath" }

$map = @(Import-Csv -LiteralPath $mapPath)
$remoteOnly = @($map | Where-Object {
    $_.RemoteLedgerEntryPresent -eq 'True' -and
    -not $_.CurrentCliFiles -and
    -not $_.CurrentHelperFiles -and
    -not $_.PreservedLegacySources
})
$historyPaths = @(git log --all --format= --name-only -- supabase/migrations | Where-Object { $_ } | Sort-Object -Unique)
if ($LASTEXITCODE -ne 0) { throw 'Unable to enumerate migration paths in Git history.' }

$rows = foreach ($entry in $remoteOnly) {
    $name = [string]$entry.RemoteLedgerName
    $normalizedName = [regex]::Replace($name.ToLowerInvariant(), '[^a-z0-9]', '')
    $matches = @($historyPaths | Where-Object {
        $base = [IO.Path]::GetFileNameWithoutExtension($_).ToLowerInvariant()
        $normalizedBase = [regex]::Replace($base, '[^a-z0-9]', '')
        $normalizedBase.Contains($normalizedName)
    })
    $sources = foreach ($path in $matches) {
        $commit = (git log --all -1 --format=%H -- $path).Trim()
        if ($LASTEXITCODE -ne 0 -or -not $commit) { throw "Unable to locate historical commit for $path" }
        $blob = (git rev-parse "$($commit):$path").Trim()
        if ($LASTEXITCODE -ne 0 -or -not $blob) { throw "Unable to resolve historical blob for $path" }
        [pscustomobject]@{
            Path = $path
            Commit = $commit
            Blob = $blob
            Current = Test-Path -LiteralPath $path
        }
    }
    [pscustomobject]@{
        Version = $entry.Version
        RemoteLedgerName = $name
        HistoricalSourceMatchCount = @($sources).Count
        HistoricalSourcePaths = (@($sources | ForEach-Object { $_.Path }) -join ';')
        LatestPathCommit = (@($sources | ForEach-Object { $_.Commit }) -join ';')
        GitBlobObjectIds = (@($sources | ForEach-Object { $_.Blob }) -join ';')
        CurrentWorkingCopyPaths = (@($sources | Where-Object Current | ForEach-Object { $_.Path }) -join ';')
        Classification = if (@($sources).Count -eq 0) {
            'No name-matched source in reachable Git history; remote body/effect provenance unresolved'
        } else {
            'Historical source recovered by ledger name; compare body/effects and dependencies before reconciliation'
        }
    }
}

$destination = [IO.Path]::GetFullPath($OutputPath)
$parent = Split-Path -Parent $destination
if ($parent -and -not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
$rows | Sort-Object { [UInt64]$_.Version } | Export-Csv -LiteralPath $destination -Encoding utf8
$written = @(Import-Csv -LiteralPath $destination)
if ($written.Count -ne $remoteOnly.Count) { throw 'Output row count did not match remote-only map rows.' }
Write-Output "Audited $($written.Count) remote-only versions across reachable migration history."
Write-Output "Name-matched historical sources: $( @($written | Where-Object { [int]$_.HistoricalSourceMatchCount -gt 0 }).Count )"
Write-Output "Still unmatched: $( @($written | Where-Object { [int]$_.HistoricalSourceMatchCount -eq 0 }).Count )"
Write-Output "Wrote $destination"
