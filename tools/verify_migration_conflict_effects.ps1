[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
    [string] $SnapshotDirectory
)

$ErrorActionPreference = 'Stop'
$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$migrationDirectory = Join-Path $repositoryRoot 'supabase\migrations'
$reviewPath = Join-Path $repositoryRoot 'docs\production-audit\MIGRATION_CONFLICT_EFFECT_REVIEW_20261207.csv'
$schemaPath = Join-Path $SnapshotDirectory 'schema-review.sql'

foreach ($path in @($schemaPath, $reviewPath)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Required verification evidence is missing: $path" }
}

$schemaSql = Get-Content -Raw -LiteralPath $schemaPath
$schemaHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $schemaPath).Hash
$reviews = @(Import-Csv -LiteralPath $reviewPath)
$functions = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'functions.csv'))
$relations = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'schema-relations.csv'))
$constraints = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'constraints.csv'))
$indexes = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'indexes.csv'))
$grants = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'table-grants.csv'))
$policies = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'rls-policies.csv'))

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

function Test-ExactFunctionBody([string] $LocalFile, [string] $FunctionName) {
    $localSql = Get-Content -Raw -LiteralPath (Join-Path $migrationDirectory $LocalFile)
    $localBodies = @(Get-FunctionBody $localSql $FunctionName)
    $remoteBodies = @(Get-FunctionBody $schemaSql $FunctionName)
    if ($localBodies.Count -ne 1 -or $remoteBodies.Count -ne 1) { return $false }
    $localNormalized = ($localBodies[0] -replace '\s+', ' ').Trim()
    $remoteNormalized = ($remoteBodies[0] -replace '\s+', ' ').Trim()
    return $localNormalized -ceq $remoteNormalized
}

function Test-AclLine([string] $FunctionSignature, [string] $Verb, [string] $Role) {
    $functionName = [regex]::Escape(($FunctionSignature -replace '\([^)]*\)$', ''))
    $rolePattern = [regex]::Escape($Role)
    $pattern = '(?im)^\s*' + $Verb + '\s+ALL\s+ON\s+FUNCTION\s+' + $functionName + '\([^;]*\)' +
        '\s+(?:FROM|TO)\s+' + $rolePattern + '\s*;'
    return [regex]::IsMatch($schemaSql, $pattern)
}

foreach ($review in $reviews) {
    $localPath = Join-Path $migrationDirectory $review.LocalFile
    Assert-Review "review local source exists: $($review.Version)" (Test-Path -LiteralPath $localPath -PathType Leaf)
    Assert-Review "review snapshot hash matches: $($review.Version)" ($review.SnapshotSchemaReviewSHA256 -eq $schemaHash)
    $localHash = if (Test-Path -LiteralPath $localPath -PathType Leaf) { (Get-FileHash -Algorithm SHA256 -LiteralPath $localPath).Hash } else { '' }
    Assert-Review "reviewed source hash matches: $($review.Version)" ($review.LocalMigrationSHA256 -eq $localHash)
}

$financialFile = '20261124093858_restrict_financial_trigger_rpc_execution.sql'
$financialSql = Get-Content -Raw -LiteralPath (Join-Path $migrationDirectory $financialFile)
$revokeMatches = [regex]::Matches($financialSql, '(?is)REVOKE\s+ALL\s+ON\s+FUNCTION\s+(.+?)\s+FROM\s+PUBLIC\s*,\s*anon\s*,\s*authenticated\s*;')
Assert-Review 'financial migration contains six API-role revocations' ($revokeMatches.Count -eq 6)
$financialFunctionsExist = $true
$financialRevokesPresent = $true
$financialNoDirectApiGrants = $true
foreach ($match in $revokeMatches) {
    $signature = ($match.Groups[1].Value -replace '\s+', ' ').Trim()
    $functionName = ($signature -replace '\([^)]*\)$', '').Split('.')[-1]
    if (@($functions | Where-Object { $_.proname -eq $functionName }).Count -ne 1) { $financialFunctionsExist = $false }
    if (-not (Test-AclLine $signature 'REVOKE' 'PUBLIC')) { $financialRevokesPresent = $false }
    $grantPattern = '(?im)^\s*GRANT\s+(?:ALL|EXECUTE)\s+ON\s+FUNCTION\s+' + [regex]::Escape(($signature -replace '\([^)]*\)$', '')) + '\([^;]*\)' +
        '\s+TO\s+(?:anon|authenticated)\s*;'
    if ([regex]::IsMatch($schemaSql, $grantPattern)) { $financialNoDirectApiGrants = $false }
}
Assert-Review 'all six financial helper signatures exist in snapshot' $financialFunctionsExist
Assert-Review 'all six financial helpers revoke PUBLIC execute in snapshot' $financialRevokesPresent
Assert-Review 'no direct anon/authenticated ALL grants on financial helpers' $financialNoDirectApiGrants

Assert-Review 'assistant access routine body matches local migration' (Test-ExactFunctionBody '20261202090443_admin_assistant_staff_access.sql' 'public.admin_ai_assistant_can_use_agent')
Assert-Review 'assistant access routine revokes PUBLIC' (Test-AclLine 'public.admin_ai_assistant_can_use_agent()' 'REVOKE' 'PUBLIC')
Assert-Review 'assistant access routine grants authenticated execution' (Test-AclLine 'public.admin_ai_assistant_can_use_agent()' 'GRANT' 'authenticated')

$conversationRelation = @($relations | Where-Object { $_.schema_name -eq 'public' -and $_.object_name -eq 'admin_ai_conversations' })
$conversationConstraints = @($constraints | Where-Object { $_.schema_name -eq 'public' -and $_.table_name -eq 'admin_ai_conversations' })
$conversationIndexes = @($indexes | Where-Object { $_.schemaname -eq 'public' -and $_.tablename -eq 'admin_ai_conversations' })
$conversationPolicies = @($policies | Where-Object { $_.schemaname -eq 'public' -and $_.tablename -eq 'admin_ai_conversations' })
$conversationGrants = @($grants | Where-Object { $_.table_schema -eq 'public' -and $_.table_name -eq 'admin_ai_conversations' })
Assert-Review 'conversation table exists with RLS enabled' ($conversationRelation.Count -eq 1 -and $conversationRelation[0].relrowsecurity -eq 't')
Assert-Review 'conversation table has four expected constraints' ($conversationConstraints.Count -eq 4)
Assert-Review 'conversation table has primary and owner-update indexes' ($conversationIndexes.Count -eq 2 -and @($conversationIndexes | Where-Object { $_.indexname -eq 'ix_admin_ai_conversations_owner_updated' }).Count -eq 1)
Assert-Review 'conversation table has no direct row policies' ($conversationPolicies.Count -eq 0)
Assert-Review 'conversation base table has no anon/authenticated grants' (@($conversationGrants | Where-Object { $_.grantee -in @('anon', 'authenticated') }).Count -eq 0)
Assert-Review 'conversation list function body matches local migration' (Test-ExactFunctionBody '20261202090552_admin_ai_conversations.sql' 'public.admin_ai_conversations_list')
Assert-Review 'conversation save final body matches task-trace migration' (Test-ExactFunctionBody '20261202090637_admin_ai_task_trace.sql' 'public.admin_ai_conversation_save')
Assert-Review 'conversation save function body was superseded after initial migration' (-not (Test-ExactFunctionBody '20261202090552_admin_ai_conversations.sql' 'public.admin_ai_conversation_save'))
Assert-Review 'conversation list function grants authenticated execution' (Test-AclLine 'public.admin_ai_conversations_list()' 'GRANT' 'authenticated')
Assert-Review 'conversation save function grants authenticated execution' (Test-AclLine 'public.admin_ai_conversation_save(p_id text, p_title text, p_messages jsonb)' 'GRANT' 'authenticated')

$deliveryFile = '301_delivery_management_center.sql'
$deliverySql = Get-Content -Raw -LiteralPath (Join-Path $migrationDirectory $deliveryFile)
$deliveryStatusConstraint = @($constraints | Where-Object {
    $_.schema_name -eq 'orders' -and $_.table_name -eq 'delivery_assignments' -and
    $_.conname -eq 'delivery_assignments_status_check'
})
$deliveryStatusRoutine = @($functions | Where-Object {
    $_.schema_name -eq 'public' -and $_.proname -eq 'admin_delivery_set_status' -and
    $_.identity_arguments -eq 'admin_delivery_set_status(uuid,text)'
})
Assert-Review 'delivery catalog retains legacy six-state status constraint' (
    $deliveryStatusConstraint.Count -eq 1 -and
    $deliveryStatusConstraint[0].definition -match "'cancelled'" -and
    $deliveryStatusConstraint[0].definition -notmatch 'customer_unavailable|returning_to_branch'
)
Assert-Review 'delivery catalog retains old two-argument SECURITY DEFINER RPC' (
    $deliveryStatusRoutine.Count -eq 1 -and $deliveryStatusRoutine[0].security_definer -eq 't'
)
Assert-Review 'legacy delivery RPC remains executable by authenticated and service_role' (
    (Test-AclLine 'public.admin_delivery_set_status(p_order_id uuid, p_status text)' 'GRANT' 'authenticated') -and
    (Test-AclLine 'public.admin_delivery_set_status(p_order_id uuid, p_status text)' 'GRANT' 'service_role')
)
Assert-Review 'local delivery migration adds reason-aware overload and revokes legacy overload' (
    $deliverySql -match 'admin_delivery_set_status\(uuid,text,text\)' -and
    $deliverySql -match 'REVOKE ALL ON FUNCTION public\.admin_delivery_set_status\(uuid,text\) FROM PUBLIC, anon, authenticated'
)

$marketingFunctions = @($functions | Where-Object {
    $_.schema_name -eq 'marketing' -and $_.proname -in @('capture_profile_registration','capture_coupon_redemption')
})
$marketingTriggers = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'triggers.csv') | Where-Object {
    $_.trigger_name -in @('tr_marketing_profile_registration','tr_marketing_coupon_redemption')
})
$marketingControlFunction = @($functions | Where-Object {
    $_.schema_name -eq 'marketing' -and $_.proname -eq 'capture_completed_order_purchase'
})
$marketingControlTrigger = @(Import-Csv -LiteralPath (Join-Path $SnapshotDirectory 'triggers.csv') | Where-Object {
    $_.trigger_name -eq 'tr_marketing_capture_completed_order'
})
Assert-Review 'marketing profile-registration and coupon-redemption capture functions absent' ($marketingFunctions.Count -eq 0)
Assert-Review 'marketing profile-registration and coupon-redemption triggers absent' ($marketingTriggers.Count -eq 0)
Assert-Review 'marketing completed-order purchase capture is present as a control' (
    $marketingControlFunction.Count -eq 1 -and $marketingControlTrigger.Count -eq 2
)

Write-Output 'Catalog conflict review complete. Results are snapshot-based and do not reconcile ledger names or authorize migration writes.'
