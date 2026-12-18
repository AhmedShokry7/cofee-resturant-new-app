[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
    [string] $SnapshotDirectory,

    [string] $OutputPath = 'docs\production-audit\MIGRATION_RECONCILIATION_EXECUTION_MAP_20261208.csv',

    [ValidatePattern('^\d{4}-\d{2}-\d{2}$')]
    [string] $LocalInspectionDate = '2026-12-08'
)

$ErrorActionPreference = 'Stop'
$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$migrationDirectory = Join-Path $repositoryRoot 'supabase\migrations'
$ledgerPath = Join-Path $SnapshotDirectory 'remote-migration-ledger.csv'
$detailPath = Join-Path $SnapshotDirectory 'migration-reconciliation-detailed-20261207.csv'
$schemaReviewPath = Join-Path $SnapshotDirectory 'schema-review.sql'
$conflictReviewPath = Join-Path $repositoryRoot 'docs\production-audit\MIGRATION_CONFLICT_EFFECT_REVIEW_20261207.csv'
$emptyLedgerReviewPath = Join-Path $repositoryRoot 'docs\production-audit\MIGRATION_EMPTY_LEDGER_EFFECT_REVIEW_20261207.csv'
$supersessionReviewPath = Join-Path $repositoryRoot 'docs\production-audit\MIGRATION_SUPERSESSION_EFFECT_REVIEW_20261208.csv'

foreach ($requiredPath in @($migrationDirectory, $ledgerPath, $detailPath)) {
    if (-not (Test-Path -LiteralPath $requiredPath)) {
        throw "Required local reconciliation input is missing: $requiredPath"
    }
}

$ledger = @(Import-Csv -LiteralPath $ledgerPath)
$details = @(Import-Csv -LiteralPath $detailPath)
if ($ledger.Count -eq 0 -or -not ($ledger[0].PSObject.Properties.Name -contains 'version') -or
    -not ($ledger[0].PSObject.Properties.Name -contains 'name')) {
    throw 'The migration ledger CSV must contain version and name columns.'
}
if ($details.Count -eq 0 -or -not ($details[0].PSObject.Properties.Name -contains 'Version') -or
    -not ($details[0].PSObject.Properties.Name -contains 'LocalFile') -or
    -not ($details[0].PSObject.Properties.Name -contains 'Classification')) {
    throw 'The detailed reconciliation CSV must contain Version, LocalFile, and Classification columns.'
}
$conflictReviews = @(Import-Csv -LiteralPath $conflictReviewPath)
$emptyLedgerReviews = @(Import-Csv -LiteralPath $emptyLedgerReviewPath)
$supersessionReviews = @(Import-Csv -LiteralPath $supersessionReviewPath)
if ($conflictReviews.Count -eq 0 -or -not ($conflictReviews[0].PSObject.Properties.Name -contains 'Version') -or
    -not ($conflictReviews[0].PSObject.Properties.Name -contains 'EffectStatus') -or
    -not ($conflictReviews[0].PSObject.Properties.Name -contains 'CatalogEffect') -or
    -not ($conflictReviews[0].PSObject.Properties.Name -contains 'RemoteLedgerName') -or
    -not ($conflictReviews[0].PSObject.Properties.Name -contains 'LocalFile') -or
    -not ($conflictReviews[0].PSObject.Properties.Name -contains 'SnapshotSchemaReviewSHA256') -or
    -not ($conflictReviews[0].PSObject.Properties.Name -contains 'LocalMigrationSHA256')) {
    throw 'The local conflict-effect review is missing required evidence or content-hash columns.'
}
if ($emptyLedgerReviews.Count -eq 0 -or -not ($emptyLedgerReviews[0].PSObject.Properties.Name -contains 'Version') -or
    -not ($emptyLedgerReviews[0].PSObject.Properties.Name -contains 'EffectStatus') -or
    -not ($emptyLedgerReviews[0].PSObject.Properties.Name -contains 'CatalogEffect') -or
    -not ($emptyLedgerReviews[0].PSObject.Properties.Name -contains 'RemoteLedgerName') -or
    -not ($emptyLedgerReviews[0].PSObject.Properties.Name -contains 'LocalFile') -or
    -not ($emptyLedgerReviews[0].PSObject.Properties.Name -contains 'SnapshotSchemaReviewSHA256') -or
    -not ($emptyLedgerReviews[0].PSObject.Properties.Name -contains 'LocalMigrationSHA256')) {
    throw 'The empty-ledger effect review is missing required evidence or content-hash columns.'
}
if ($supersessionReviews.Count -eq 0 -or -not ($supersessionReviews[0].PSObject.Properties.Name -contains 'Version') -or
    -not ($supersessionReviews[0].PSObject.Properties.Name -contains 'EffectStatus') -or
    -not ($supersessionReviews[0].PSObject.Properties.Name -contains 'RemoteLedgerName') -or
    -not ($supersessionReviews[0].PSObject.Properties.Name -contains 'LocalFile') -or
    -not ($supersessionReviews[0].PSObject.Properties.Name -contains 'SnapshotSchemaReviewSHA256') -or
    -not ($supersessionReviews[0].PSObject.Properties.Name -contains 'LocalMigrationSHA256') -or
    -not ($supersessionReviews[0].PSObject.Properties.Name -contains 'SupersedingVersion') -or
    -not ($supersessionReviews[0].PSObject.Properties.Name -contains 'SupersedingLedgerName') -or
    -not ($supersessionReviews[0].PSObject.Properties.Name -contains 'SupersedingMigrationFile') -or
    -not ($supersessionReviews[0].PSObject.Properties.Name -contains 'SupersedingMigrationSHA256')) {
    throw 'The supersession effect review is missing its evidence or source-hash columns.'
}
if (-not (Test-Path -LiteralPath $schemaReviewPath -PathType Leaf)) {
    throw "Captured schema review SQL is missing: $schemaReviewPath"
}
$snapshotSchemaHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $schemaReviewPath).Hash
$effectReviewByVersion = @{}
foreach ($review in (@($conflictReviews) + @($emptyLedgerReviews) + @($supersessionReviews))) {
    if ($effectReviewByVersion.ContainsKey([string] $review.Version)) {
        throw "The conflict-effect review contains duplicate version $($review.Version)."
    }
    if ($review.SnapshotSchemaReviewSHA256 -ne $snapshotSchemaHash) {
        throw "The schema review hash for conflict version $($review.Version) does not match this snapshot directory."
    }
    $reviewLocalPath = Join-Path $migrationDirectory ([string] $review.LocalFile)
    if (-not (Test-Path -LiteralPath $reviewLocalPath -PathType Leaf) -or
        (Get-FileHash -Algorithm SHA256 -LiteralPath $reviewLocalPath).Hash -ne $review.LocalMigrationSHA256) {
        throw "The current migration source hash for conflict version $($review.Version) differs from its reviewed source."
    }
    $effectReviewByVersion[[string] $review.Version] = $review
}

$remoteByVersion = @{}
foreach ($entry in $ledger) {
    if ($remoteByVersion.ContainsKey([string] $entry.version)) {
        throw "The captured remote ledger contains duplicate version $($entry.version)."
    }
    $remoteByVersion[[string] $entry.version] = $entry
}

$detailByFile = @{}
$detailByVersion = @{}
foreach ($entry in $details) {
    if ($entry.LocalFile) { $detailByFile[[string] $entry.LocalFile] = $entry }
    if (-not $detailByVersion.ContainsKey([string] $entry.Version)) {
        $detailByVersion[[string] $entry.Version] = [System.Collections.Generic.List[object]]::new()
    }
    $detailByVersion[[string] $entry.Version].Add($entry)
}

$localByKindAndVersion = @{
    cli = @{}
    helper = @{}
    legacy = @{}
}
foreach ($file in Get-ChildItem -LiteralPath $migrationDirectory -File -Filter '*.sql') {
    if ($file.Name -match '^(?<version>\d+)_(?<name>.+)\.sql$') {
        $kind = 'cli'
    } elseif ($file.Name -match '^(?<version>\d+[a-z])_(?<name>.+)\.sql$') {
        $kind = 'helper'
    } elseif ($file.Name -match '^legacy_(?<version>\d+)_(?<name>.+)\.sql$') {
        $kind = 'legacy'
    } else {
        continue
    }

    $version = [string] $Matches.version
    if (-not $localByKindAndVersion[$kind].ContainsKey($version)) {
        $localByKindAndVersion[$kind][$version] = [System.Collections.Generic.List[object]]::new()
    }
    $localByKindAndVersion[$kind][$version].Add($file)
}

$duplicateCliVersions = @(
    foreach ($version in $localByKindAndVersion.cli.Keys) {
        if ($localByKindAndVersion.cli[$version].Count -gt 1) { [string] $version }
    }
)
if ($duplicateCliVersions.Count -gt 0) {
    throw "Local CLI migration versions must be unique before map generation. Duplicates: $($duplicateCliVersions -join ', ')"
}

$allVersions = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
foreach ($kind in $localByKindAndVersion.Keys) {
    foreach ($version in $localByKindAndVersion[$kind].Keys) { [void] $allVersions.Add([string] $version) }
}
foreach ($version in $remoteByVersion.Keys) { [void] $allVersions.Add([string] $version) }

$rows = foreach ($version in ($allVersions | Sort-Object)) {
    $cliFiles = @()
    $helperFiles = @()
    $legacyFiles = @()
    if ($localByKindAndVersion.cli.ContainsKey($version)) { $cliFiles = @($localByKindAndVersion.cli[$version].ToArray()) }
    if ($localByKindAndVersion.helper.ContainsKey($version)) { $helperFiles = @($localByKindAndVersion.helper[$version].ToArray()) }
    if ($localByKindAndVersion.legacy.ContainsKey($version)) { $legacyFiles = @($localByKindAndVersion.legacy[$version].ToArray()) }
    $remoteEntry = $remoteByVersion[$version]
    $effectReview = $effectReviewByVersion[$version]
    if ($effectReview) {
        if ($effectReview.RemoteLedgerName -eq '__ABSENT__') {
            if ($remoteEntry) {
                throw "Captured remote ledger unexpectedly contains reviewed-absent version $version."
            }
        } elseif (-not $remoteEntry -or $remoteEntry.name -ne $effectReview.RemoteLedgerName) {
            throw "Captured remote ledger name for reviewed version $version differs from its effect review."
        }
    }
    if ($effectReview -and $effectReview.SupersedingVersion) {
        $supersedingEntry = $remoteByVersion[[string] $effectReview.SupersedingVersion]
        $supersedingFiles = @()
        if ($localByKindAndVersion.cli.ContainsKey([string] $effectReview.SupersedingVersion)) {
            $supersedingFiles = @($localByKindAndVersion.cli[[string] $effectReview.SupersedingVersion].ToArray())
        }
        if (-not $supersedingEntry -or $supersedingEntry.name -ne $effectReview.SupersedingLedgerName -or $supersedingFiles.Count -eq 0) {
            throw "Superseding migration evidence for version $version is not present in the captured ledger and current chain."
        }
        if ($effectReview.SupersedingMigrationFile) {
            $supersedingPath = Join-Path $migrationDirectory ([string] $effectReview.SupersedingMigrationFile)
            if (-not (Test-Path -LiteralPath $supersedingPath -PathType Leaf) -or
                (Get-FileHash -Algorithm SHA256 -LiteralPath $supersedingPath).Hash -ne $effectReview.SupersedingMigrationSHA256) {
                throw "Superseding migration source hash for version $version does not match the reviewed evidence."
            }
        }
    }

    $snapshotRows = @()
    foreach ($localFile in @($cliFiles) + @($helperFiles) + @($legacyFiles)) {
        if ($null -eq $localFile) { continue }
        $snapshotFileName = $localFile.Name -replace '^legacy_', ''
        if ($detailByFile.ContainsKey($snapshotFileName)) { $snapshotRows += $detailByFile[$snapshotFileName] }
    }
    if ($snapshotRows.Count -eq 0 -and $detailByVersion.ContainsKey($version)) {
        $snapshotRows += @($detailByVersion[$version] | Where-Object { -not $_.LocalFile })
    }
    $snapshotRow = $snapshotRows | Select-Object -First 1
    $snapshotFinding = if ($snapshotRow) { [string] $snapshotRow.Classification } else { '' }
    $catalogCoverage = if ($snapshotRow) { [string] $snapshotRow.CatalogObjectCoverage } else { '' }

    $candidateNames = @()
    foreach ($localFile in $cliFiles) {
        $candidateNames += ($localFile.BaseName -replace '^\d+_', '')
        $candidateNames += $localFile.BaseName
    }
    foreach ($localFile in $helperFiles) {
        $candidateNames += ($localFile.BaseName -replace '^\d+[a-z]_', '')
        $candidateNames += $localFile.BaseName
    }
    foreach ($localFile in $legacyFiles) {
        $candidateNames += ($localFile.BaseName -replace '^legacy_\d+_', '')
    }
    $exactLedgerName = $false
    if ($remoteEntry -and -not [string]::IsNullOrWhiteSpace([string] $remoteEntry.name)) {
        foreach ($candidateName in $candidateNames) {
            if ($remoteEntry.name -eq $candidateName) { $exactLedgerName = $true; break }
        }
    }

    if ($remoteEntry) {
        if ([string]::IsNullOrWhiteSpace([string] $remoteEntry.name)) {
            $classification = if ($effectReview) { [string] $effectReview.EffectStatus } else { 'Conflicting: remote ledger name is empty; source/provenance unresolved' }
        } elseif ($effectReview -and $effectReview.SupersedingVersion) {
            $classification = [string] $effectReview.EffectStatus
        } elseif ($version -eq '151' -and $cliFiles.Count -eq 1 -and $cliFiles[0].Name -eq '151_admin_delivery_zones.sql' -and $cliFiles[0].Length -eq 2 -and $exactLedgerName) {
            $classification = 'Already applied by version/name ledger row; current local source is a no-op placeholder; Nov 29 ledger export had zero statements, Dec 7 export omits bodies, so deployed effect is unverified'
        } elseif ($exactLedgerName -and $snapshotFinding -like 'Partially represented:*') {
            $classification = 'Partially represented: exact version/name ledger match but expected catalog objects are absent'
        } elseif ($exactLedgerName -and $helperFiles.Count -gt 0 -and $cliFiles.Count -eq 0) {
            $classification = 'Already applied by ledger; matching noncanonical helper source retained, provenance unresolved'
        } elseif ($exactLedgerName -and $cliFiles.Count -eq 0 -and $legacyFiles.Count -gt 0) {
            $classification = 'Already applied by ledger; matching historical source preserved as non-executable'
        } elseif ($exactLedgerName) {
            $classification = 'Already applied by exact version/name ledger row; schema/body/data completeness separately limited'
        } elseif ($effectReview) {
            $classification = [string] $effectReview.EffectStatus
        } elseif ($cliFiles.Count -gt 0) {
            $classification = 'Conflicting: remote ledger version/name differs from current CLI source; body/effect equivalence unresolved'
        } elseif ($helperFiles.Count -gt 0 -or $legacyFiles.Count -gt 0) {
            $classification = 'Conflicting: remote ledger differs from preserved noncanonical/legacy source; replacement lineage unresolved'
        } else {
            $classification = 'Conflicting/source unavailable: remote-only ledger version; recover source or attribute effects before remediation'
        }
    } elseif ($effectReview) {
        $classification = [string] $effectReview.EffectStatus
    } elseif ($snapshotFinding -like 'Partially represented:*') {
        $classification = 'Partially represented: local version absent from ledger; schema names overlap, definitions/grants/data effects unresolved'
    } elseif ($snapshotFinding -like 'Pending/forward remediation:*' -or $snapshotFinding -like 'Pending:*') {
        $classification = 'Pending forward remediation: saved catalog records the gap; apply only after safe reconciliation'
    } elseif ($snapshotFinding -like 'Schema effect*') {
        $classification = 'Superseded/partially represented: schema effect recorded, exact migration provenance unresolved; forward-only remediation if needed'
    } elseif ($cliFiles.Count -gt 0) {
        $classification = 'Pending candidate: no remote ledger row and no exact per-file snapshot evidence; current effects require inspection'
    } elseif ($helperFiles.Count -gt 0) {
        $classification = 'Noncanonical helper source; version/name provenance mapping unresolved'
    } elseif ($legacyFiles.Count -gt 0) {
        $classification = 'Superseded source: historical SQL preserved as non-executable; forward replacement lineage requires verification'
    } else {
        $classification = 'Remote-only/unclassified'
    }

    $cliHashes = foreach ($localFile in $cliFiles) {
        '{0}={1}' -f $localFile.Name, (Get-FileHash -Algorithm SHA256 -LiteralPath $localFile.FullName).Hash
    }
    $helperHashes = foreach ($localFile in $helperFiles) {
        '{0}={1}' -f $localFile.Name, (Get-FileHash -Algorithm SHA256 -LiteralPath $localFile.FullName).Hash
    }
    $legacyHashes = foreach ($localFile in $legacyFiles) {
        '{0}={1}' -f $localFile.Name, (Get-FileHash -Algorithm SHA256 -LiteralPath $localFile.FullName).Hash
    }

    [pscustomobject]@{
        Version = $version
        CurrentCliFiles = (($cliFiles | ForEach-Object Name) -join ';')
        CurrentCliSHA256 = (@($cliHashes) -join ';')
        CurrentHelperFiles = (($helperFiles | ForEach-Object Name) -join ';')
        CurrentHelperSHA256 = (@($helperHashes) -join ';')
        PreservedLegacySources = (($legacyFiles | ForEach-Object Name) -join ';')
        PreservedLegacySHA256 = (@($legacyHashes) -join ';')
        RemoteLedgerEntryPresent = [string] [bool] $remoteEntry
        RemoteLedgerName = if ($remoteEntry) { [string] $remoteEntry.name } else { '' }
        Classification = $classification
        SavedSnapshotFinding = $snapshotFinding
        CatalogCoverage = if ($effectReview) { [string] $effectReview.CatalogEffect } else { $catalogCoverage }
        EffectReview = if ($effectReview) { [string] $effectReview.BodyComparison } else { '' }
        ReviewLimit = if ($effectReview) { [string] $effectReview.Limit } else { '' }
        EvidenceDate = "Remote snapshot 2026-12-07; current local chain inspected $LocalInspectionDate"
        Limit = 'Ledger match is version/name only. Catalog/body checks are partial. No current remote query or migration apply implied.'
    }
}

if ([System.IO.Path]::IsPathRooted($OutputPath)) {
    $resolvedOutputPath = [System.IO.Path]::GetFullPath($OutputPath)
} else {
    $resolvedOutputPath = [System.IO.Path]::GetFullPath((Join-Path $repositoryRoot $OutputPath))
}
$outputDirectory = Split-Path -Parent $resolvedOutputPath
if (-not (Test-Path -LiteralPath $outputDirectory -PathType Container)) {
    throw "Output directory does not exist: $outputDirectory"
}
$rows | Sort-Object Version | Export-Csv -LiteralPath $resolvedOutputPath -Encoding utf8
Write-Output "Wrote $($rows.Count) version groups to $resolvedOutputPath"
