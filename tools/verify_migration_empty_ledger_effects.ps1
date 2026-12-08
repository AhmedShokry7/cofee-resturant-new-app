[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
    [string] $SnapshotDirectory
)

$ErrorActionPreference = 'Stop'
$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$migrationDirectory = Join-Path $repositoryRoot 'supabase\migrations'
$reviewPath = Join-Path $repositoryRoot 'docs\production-audit\MIGRATION_EMPTY_LEDGER_EFFECT_REVIEW_20261207.csv'
$schemaPath = Join-Path $SnapshotDirectory 'schema-review.sql'
$reviewRows = @(Import-Csv -LiteralPath $reviewPath)
$schemaSql = Get-Content -Raw -LiteralPath $schemaPath
$schemaHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $schemaPath).Hash
$ledger = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'remote-migration-ledger.csv'))
$relations = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'schema-relations.csv'))
$constraints = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'constraints.csv'))
$indexes = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'indexes.csv'))
$policies = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'rls-policies.csv'))
$grants = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'table-grants.csv'))
$triggers = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'triggers.csv'))
$functions = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'functions.csv'))

function Assert-Review([string] $Name, [bool] $Condition) {
    if (-not $Condition) { throw "FAIL $Name" }
    Write-Output "PASS $Name"
}

function Get-FunctionBody([string] $Sql, [string] $FunctionName) {
    $escapedName = [regex]::Escape($FunctionName)
    $pattern = '(?is)CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+' + $escapedName +
        '\s*\([^;]*?\)\s*.*?\bAS\s+(\$[A-Za-z_0-9]*\$)(.*?)\1\s*;'
    return @([regex]::Matches($Sql, $pattern) | ForEach-Object { $_.Groups[2].Value.Trim() })
}

function Get-TableColumns([string] $Sql) {
    $pattern = '(?is)CREATE\s+TABLE(?:\s+IF\s+NOT\s+EXISTS)?\s+engagement\.customer_websites\s*\((.*?)\n\);'
    $table = [regex]::Match($Sql, $pattern)
    if (-not $table.Success) { return @() }
    $columns = foreach ($line in ($table.Groups[1].Value -split "`n")) {
        $column = [regex]::Match($line, '^\s*(?<name>[a-z_][a-z0-9_]*)\s+(?<type>uuid|text|jsonb|timestamptz|timestamp\s+with\s+time\s+zone)\b', 'IgnoreCase')
        if ($column.Success) {
            $type = ($column.Groups['type'].Value -replace '\s+', ' ').ToLowerInvariant()
            if ($type -eq 'timestamptz') { $type = 'timestamp with time zone' }
            '{0}:{1}' -f $column.Groups['name'].Value.ToLowerInvariant(), $type
        }
    }
    return @($columns | Sort-Object)
}

function Test-FunctionAcl([string] $Verb, [string] $Role) {
    $rolePattern = [regex]::Escape($Role)
    $pattern = '(?im)^\s*' + $Verb + '\s+ALL\s+ON\s+FUNCTION\s+identity\.set_default_address\([^;]*\)\s+(?:FROM|TO)\s+' + $rolePattern + '\s*;'
    return [regex]::IsMatch($schemaSql, $pattern)
}

foreach ($review in $reviewRows) {
    $localPath = Join-Path $migrationDirectory $review.LocalFile
    Assert-Review "source file exists: $($review.Version)" (Test-Path -LiteralPath $localPath -PathType Leaf)
    Assert-Review "snapshot hash matches: $($review.Version)" ($review.SnapshotSchemaReviewSHA256 -eq $schemaHash)
    if (Test-Path -LiteralPath $localPath -PathType Leaf) {
        Assert-Review "local source hash matches: $($review.Version)" ((Get-FileHash -Algorithm SHA256 -LiteralPath $localPath).Hash -eq $review.LocalMigrationSHA256)
    }
    $ledgerRow = @($ledger | Where-Object { $_.version -eq $review.Version })
    Assert-Review "remote row exists with empty name: $($review.Version)" ($ledgerRow.Count -eq 1 -and [string]::IsNullOrEmpty($ledgerRow[0].name))
}

$websiteColumnsLocal = Get-TableColumns (Get-Content -Raw -LiteralPath (Join-Path $migrationDirectory '059_customer_websites.sql'))
$websiteColumnsRemote = Get-TableColumns $schemaSql
$expectedWebsiteColumns = @('contact_email:text','contact_phone:text','created_at:timestamp with time zone','description:text','id:uuid','theme:text','title:text','updated_at:timestamp with time zone','user_id:uuid') | Sort-Object
Assert-Review 'customer websites table has matching nine column names/types' (@(Compare-Object $expectedWebsiteColumns $websiteColumnsLocal).Count -eq 0 -and @(Compare-Object $expectedWebsiteColumns $websiteColumnsRemote).Count -eq 0)

$websiteRelation = @($relations | Where-Object { $_.schema_name -eq 'engagement' -and $_.object_name -eq 'customer_websites' })
Assert-Review 'customer websites relation exists with RLS enabled' ($websiteRelation.Count -eq 1 -and $websiteRelation[0].relrowsecurity -eq 't')
$websiteConstraints = @($constraints | Where-Object { $_.schema_name -eq 'engagement' -and $_.table_name -eq 'customer_websites' })
Assert-Review 'customer websites primary key and owner foreign key exist' ($websiteConstraints.Count -eq 2 -and @($websiteConstraints | Where-Object { $_.conname -eq 'customer_websites_pkey' -and $_.definition -eq 'PRIMARY KEY (id)' }).Count -eq 1 -and @($websiteConstraints | Where-Object { $_.conname -eq 'customer_websites_user_id_fkey' -and $_.definition -match 'FOREIGN KEY \(user_id\).*identity\.profiles\(id\).*CASCADE' }).Count -eq 1)
$websiteIndexes = @($indexes | Where-Object { $_.schemaname -eq 'engagement' -and $_.tablename -eq 'customer_websites' })
Assert-Review 'customer websites owner indexes exist' (@($websiteIndexes | Where-Object { $_.indexname -eq 'uq_customer_websites_user' -and $_.indexdef -match 'UNIQUE.*\(user_id\)' }).Count -eq 1 -and @($websiteIndexes | Where-Object { $_.indexname -eq 'ix_customer_websites_user' -and $_.indexdef -match '\(user_id\)' }).Count -eq 1)
$websiteTrigger = @($triggers | Where-Object { $_.schema_name -eq 'engagement' -and $_.table_name -eq 'customer_websites' -and $_.trigger_name -eq 'tr_customer_websites_updated_at' })
Assert-Review 'customer websites updated_at trigger exists' ($websiteTrigger.Count -eq 1 -and $websiteTrigger[0].action_timing -eq 'BEFORE' -and $websiteTrigger[0].event_manipulation -eq 'UPDATE' -and $websiteTrigger[0].action_statement -match 'core\.set_updated_at')
$websitePolicies = @($policies | Where-Object { $_.schemaname -eq 'engagement' -and $_.tablename -eq 'customer_websites' })
Assert-Review 'customer websites has exactly four authenticated policies' ($websitePolicies.Count -eq 4 -and @($websitePolicies | Where-Object { $_.roles -notmatch 'authenticated' -or $_.permissive -ne 'PERMISSIVE' }).Count -eq 0)
Assert-Review 'customer websites policies match own-row CRUD commands' (@($websitePolicies | Where-Object { $_.policyname -eq 'customer_websites_select_own' -and $_.cmd -eq 'SELECT' -and $_.qual -match 'user_id.*auth\.uid' }).Count -eq 1 -and @($websitePolicies | Where-Object { $_.policyname -eq 'customer_websites_insert_own' -and $_.cmd -eq 'INSERT' -and $_.with_check -match 'user_id.*auth\.uid' }).Count -eq 1 -and @($websitePolicies | Where-Object { $_.policyname -eq 'customer_websites_update_own' -and $_.cmd -eq 'UPDATE' -and $_.qual -match 'user_id.*auth\.uid' -and $_.with_check -match 'user_id.*auth\.uid' }).Count -eq 1 -and @($websitePolicies | Where-Object { $_.policyname -eq 'customer_websites_delete_own' -and $_.cmd -eq 'DELETE' -and $_.qual -match 'user_id.*auth\.uid' }).Count -eq 1)
$websiteGrants = @($grants | Where-Object { $_.table_schema -eq 'engagement' -and $_.table_name -eq 'customer_websites' })
Assert-Review 'customer websites anon and authenticated grants match migration' (@($websiteGrants | Where-Object { $_.grantee -eq 'anon' -and $_.privilege_type -eq 'SELECT' }).Count -eq 1 -and @($websiteGrants | Where-Object { $_.grantee -eq 'authenticated' -and $_.privilege_type -in @('SELECT','INSERT','UPDATE','DELETE') }).Count -eq 4 -and @($websiteGrants | Where-Object { $_.grantee -eq 'authenticated' -and $_.privilege_type -notin @('SELECT','INSERT','UPDATE','DELETE') }).Count -eq 0)
Assert-Review 'customer websites public bridge view absent in captured snapshot' (@($relations | Where-Object { $_.schema_name -eq 'public' -and $_.object_name -eq 'customer_websites' -and $_.relkind -in @('v','m') }).Count -eq 0)

$addressFunction = @($functions | Where-Object { $_.schema_name -eq 'identity' -and $_.proname -eq 'set_default_address' -and $_.identity_arguments -match '\(uuid\)$' })
Assert-Review 'default-address security-definer function exists with empty search path' ($addressFunction.Count -eq 1 -and $addressFunction[0].security_definer -eq 't' -and $addressFunction[0].proconfig -match 'search_path')
$local060Body = @(Get-FunctionBody (Get-Content -Raw -LiteralPath (Join-Path $migrationDirectory '060_customer_address_default.sql')) 'identity.set_default_address')
$local065Body = @(Get-FunctionBody (Get-Content -Raw -LiteralPath (Join-Path $migrationDirectory '065_set_default_address_concurrency.sql')) 'identity.set_default_address')
$remoteAddressBody = @(Get-FunctionBody $schemaSql 'identity.set_default_address')
$normalize = { param([string] $Value) (($Value -replace '\s+', ' ').Trim()) }
Assert-Review 'captured address function body matches migration 065' ($local065Body.Count -eq 1 -and $remoteAddressBody.Count -eq 1 -and (& $normalize $local065Body[0]) -ceq (& $normalize $remoteAddressBody[0]))
Assert-Review 'captured address function body supersedes migration 060' ($local060Body.Count -eq 1 -and $remoteAddressBody.Count -eq 1 -and (& $normalize $local060Body[0]) -cne (& $normalize $remoteAddressBody[0]))
Assert-Review 'captured address body validates null ID and serializes per customer' ($remoteAddressBody.Count -eq 1 -and $remoteAddressBody[0] -match 'p_address_id\s+is\s+null' -and $remoteAddressBody[0] -match 'pg_advisory_xact_lock')
Assert-Review 'captured address routine revokes PUBLIC and grants authenticated' ((Test-FunctionAcl 'REVOKE' 'PUBLIC') -and (Test-FunctionAcl 'GRANT' 'authenticated'))
$addressLedger065 = @($ledger | Where-Object { $_.version -eq '065' -and $_.name -eq 'set_default_address_concurrency' })
Assert-Review 'superseding migration 065 has exact saved ledger name' ($addressLedger065.Count -eq 1)

Write-Output 'Empty-name ledger effect review complete. Ledger labels remain unresolved; no migration writes were made.'
