param(
  # The PostgreSQL binaries. Any 15+ installation works; the harness never
  # touches a production database.
  [string]$PgBin = "$env:LOCALAPPDATA\Temp\opencode\pg\pgsql\bin",
  [string]$WorkDir = "$env:LOCALAPPDATA\Temp\opencode\db_replay",
  [int]$Port = 55441,
  # The canonical replay validates the clean install and its schema assertions
  # require the demo catalogue to stay empty. Opt in only for explicit seed
  # behavior checks.
  [bool]$IncludeSeed = $false,
  [bool]$CapturedHostedStateFixture = $false,
  [switch]$AllContracts,
  [string]$BehaviorTestFilter = ''
)

$ErrorActionPreference = 'Stop'

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$migrations = Join-Path $repo 'supabase\migrations'
$seedDir = Join-Path $repo 'supabase\seed'

New-Item -ItemType Directory -Path $WorkDir -Force | Out-Null
$dataDir = Join-Path $WorkDir 'data'
$logFile = Join-Path $WorkDir 'postgres.log'
$report = Join-Path $WorkDir 'replay-report.txt'
$psql = Join-Path $PgBin 'psql.exe'
$pgCtl = Join-Path $PgBin 'pg_ctl.exe'

# Refuse a busy port before touching a replay directory. Without this, the
# readiness probe below could connect to an unrelated PostgreSQL instance and
# run the bootstrap/migrations against it if our postmaster failed to bind.
$portProbe = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $Port)
try {
  $portProbe.Start()
} catch {
  throw "Port $Port is already in use; refusing to start or connect to another PostgreSQL instance."
} finally {
  if ($portProbe.Server.IsBound) { $portProbe.Stop() }
}

$env:PGHOST = '127.0.0.1'
$env:PGPORT = "$Port"
$env:PGUSER = 'postgres'
$env:PGPASSWORD = ''

if (Test-Path -LiteralPath $dataDir) {
  Remove-Item -LiteralPath $dataDir -Recurse -Force
}

Write-Host "== initdb =="
& (Join-Path $PgBin 'initdb.exe') -D $dataDir -U postgres --auth=trust -E UTF8 | Out-Null
if ($LASTEXITCODE -ne 0) { throw "initdb failed" }

Write-Host "== start =="
# The postmaster is started directly and detached: `pg_ctl start` keeps the
# console attached on Windows and never returns, and `pg_ctl -w` can wait
# forever for the readiness message.  The readiness is polled with psql
# instead.  wal_level=logical is needed by the `supabase_realtime` publication.
$outLog = Join-Path $WorkDir 'postgres.out.log'
$errLog = Join-Path $WorkDir 'postgres.err.log'
Start-Process -FilePath (Join-Path $PgBin 'postgres.exe') `
  -ArgumentList @('-D', "`"$dataDir`"", '-p', "$Port", '-c', 'wal_level=logical', '-c', 'listen_addresses=127.0.0.1') `
  -RedirectStandardOutput $outLog -RedirectStandardError $errLog -WindowStyle Hidden | Out-Null
$ready = $false
for ($i = 0; $i -lt 90; $i++) {
  & $psql -d postgres -c 'select 1' 2>&1 | Out-Null
  if ($LASTEXITCODE -eq 0) { $ready = $true; break }
  Start-Sleep -Seconds 1
}
if (-not $ready) { throw "postgres did not become ready" }
Write-Host "   ready"
$expectedDataDir = [System.IO.Path]::GetFullPath($dataDir).TrimEnd([System.IO.Path]::DirectorySeparatorChar, [System.IO.Path]::AltDirectorySeparatorChar)
$connectedDataDir = (& $psql -At -d postgres -c 'show data_directory' 2>&1 | Select-Object -First 1).ToString().Trim()
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($connectedDataDir)) {
  throw "Could not verify the data directory of the PostgreSQL server on port $Port"
}
$connectedDataDir = [System.IO.Path]::GetFullPath($connectedDataDir).TrimEnd([System.IO.Path]::DirectorySeparatorChar, [System.IO.Path]::AltDirectorySeparatorChar)
if (-not [string]::Equals($expectedDataDir, $connectedDataDir, [System.StringComparison]::OrdinalIgnoreCase)) {
  throw "Connected PostgreSQL data directory '$connectedDataDir' does not match replay target '$expectedDataDir'"
}
Write-Host "   verified data directory"

$lines = @("Replayed at $(Get-Date -Format o)", "")
$failures = 0

function Add-Line([string]$Text) {
  $script:lines += $Text
  Write-Host $Text
}

function Invoke-Script([string]$File, [string]$Label, [bool]$SingleTransaction = $false) {
  # psql writes its notices to stderr. Redirected, they become error records,
  # and the script stops on the first notice, so the preference is relaxed
  # around the call and the exit code decides whether the file worked.
  $previous = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  $transactionArgs = @()
  if ($SingleTransaction) { $transactionArgs = @('-1') }

  # pg_cron cannot be installed on a vanilla PostgreSQL, and the platform
  # provides it on Supabase. The statement is neutralised for the replay; the
  # cron.schedule() stand-in of the bootstrap keeps the rest of the file
  # working.
  $text = [System.IO.File]::ReadAllText($File)
  if ($text -match 'create extension if not exists pg_cron;') {
    $text = $text -replace 'create extension if not exists pg_cron;', '-- create extension if not exists pg_cron;  -- not installable in the isolated harness'
    $staged = Join-Path $WorkDir ([System.IO.Path]::GetFileName($File))
    [System.IO.File]::WriteAllText($staged, $text)
    $out = & $psql @transactionArgs -v ON_ERROR_STOP=1 -d postgres -f $staged 2>&1
  } elseif ($CapturedHostedStateFixture -and
      ([System.IO.Path]::GetFileName($File) -eq '20261208135443_revoke_account_deletion_finish_authenticated_execute.sql' -or
       [System.IO.Path]::GetFileName($File) -eq '20261208141126_enforce_verified_auth_phone_for_checkout.sql' -or
       [System.IO.Path]::GetFileName($File) -eq '20261208142349_restrict_exposed_catalog_search_rpc_to_service_role.sql' -or
       [System.IO.Path]::GetFileName($File) -eq '20261208144700_enforce_verified_phone_on_legacy_checkout.sql')) {
    $name = [System.IO.Path]::GetFileName($File)
    if ($name -eq '20261208135443_revoke_account_deletion_finish_authenticated_execute.sql') {
      $signature = 'public.service_finish_account_deletion(uuid,uuid,text)'
      $captured = 'aa139f7c008d83696019d14ef38b5fca'
    } elseif ($name -eq '20261208141126_enforce_verified_auth_phone_for_checkout.sql') {
      $signature = 'orders.place_order_with_lines(uuid,jsonb,text,text,uuid,text,text,uuid)'
      $captured = '23ef308f1fb67595ab214a5a8eb6a0d0'
    } elseif ($name -eq '20261208142349_restrict_exposed_catalog_search_rpc_to_service_role.sql') {
      $signature = 'catalog.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer)'
      $captured = '7e48dcaf88899d417536fe8fee30b654'
    } else {
      $signature = 'orders.place_order(uuid,text,text,uuid,text,text,uuid)'
      $captured = '282c65bd0d12a0bf6128370aa4eec2a9'
    }
    $actual = (& $psql -At -d postgres -c "select md5(pg_get_functiondef('$signature'::regprocedure))" 2>&1 | Select-Object -First 1).ToString().Trim()
    if ($actual -notmatch '^[0-9a-f]{32}$') { throw "Could not fingerprint $signature" }
    Add-Line "fixture/captured_function_fingerprint $name hosted=$captured isolated=$actual"
    $text = $text.Replace($captured, $actual)
    $staged = Join-Path $WorkDir $name
    [System.IO.File]::WriteAllText($staged, $text)
    $out = & $psql @transactionArgs -v ON_ERROR_STOP=1 -d postgres -f $staged 2>&1
  } else {
    $out = & $psql @transactionArgs -v ON_ERROR_STOP=1 -d postgres -f $File 2>&1
  }
  $code = $LASTEXITCODE
  $ErrorActionPreference = $previous
  if ($code -ne 0) {
    $script:failures++
    Add-Line "FAIL $Label"
    $out | Select-Object -First 40 | ForEach-Object { Add-Line "     $_" }
    if ($out.Count -gt 40) { $out | Select-Object -Last 12 | ForEach-Object { Add-Line "     $_" } }
  } else {
    Add-Line "ok   $Label"
  }
  return ($code -eq 0)
}

try {
  Write-Host "== bootstrap =="
  if (-not (Invoke-Script (Join-Path $PSScriptRoot 'bootstrap.sql') 'bootstrap')) {
    Add-Line "STOP replay because the isolated database bootstrap failed."
    Add-Line "Failures: $failures"
    $lines | Out-File -FilePath $report -Encoding utf8
    exit 1
  }
  # ---------------------------------------------------------------------------
  # The chain is ordered by the migration version prefix. A trailing letter
  # is supported for the repository's existing 304b compatibility version.
  # ---------------------------------------------------------------------------
  $files = Get-ChildItem -LiteralPath $migrations -Filter '*.sql' | Where-Object {
    $_.Name -match '^([0-9]+[a-z]?)_(.*)\.sql$'
  } | Sort-Object { [long]($_.Name -replace '^([0-9]+)[a-z]?_.*$', '$1') }, `
      { $_.Name -replace '^[0-9]+([a-z]?)_.*$', '$1' }, { $_.Name }

  $skipped = Get-ChildItem -LiteralPath $migrations -Filter '*.sql' | Where-Object {
    $_.Name -notmatch '^([0-9]+[a-z]?)_(.*)\.sql$'
  } | Select-Object -ExpandProperty Name

  Add-Line "Files applied: $($files.Count)"
  Add-Line ""

  # Two files with the same version: the CLI would write the same row twice
  # and abort the whole push.
  $duplicates = $files | Group-Object { $_.Name -replace '^([0-9]+[a-z]?)_.*$', '$1' } |
    Where-Object { $_.Count -gt 1 }
  if ($duplicates) {
    foreach ($group in $duplicates) {
      $failures++
      Add-Line "FAIL duplicate migration version $($group.Name): $($group.Group.Name -join ', ')"
    }
    Add-Line "Replay stopped before applying migrations because duplicate versions make the chain ambiguous."
    Add-Line "Failures: $failures"
    $lines | Out-File -FilePath $report -Encoding utf8
    exit 1
  } else {
    Add-Line "ok   every migration version is used once"
  }
  Add-Line ""

  $chainFailed = $false
  foreach ($file in $files) {
    if ($file.Name -eq '20261215120000_customer_contact_phone_signup.sql') {
      # Signup profile behavior is validated only against this disposable DB.
      # Run the post-migration contract after the trigger definition is applied.
      if (-not (Invoke-Script $file.FullName $file.Name -SingleTransaction $true)) {
        $chainFailed = $true
        break
      }
      $version = $file.Name -replace '^([0-9]+[a-z]?)_.*$', '$1'
      & $psql -d postgres -c "insert into supabase_migrations.schema_migrations (version, name, statements) values ('$version', '$($file.Name)', '{}') on conflict (version) do nothing" 2>&1 | Out-Null
      if (-not (Invoke-Script (Join-Path $repo 'supabase\tests\customer_signup_contact_phone_test.sql') 'tests/customer_signup_contact_phone_test.sql')) {
        $chainFailed = $true
        break
      }
      continue
    }
    if ($file.Name -eq '20261215130000_customer_verification_policy.sql') {
      if (-not (Invoke-Script $file.FullName $file.Name -SingleTransaction $true)) {
        $chainFailed = $true
        break
      }
      $version = $file.Name -replace '^([0-9]+[a-z]?)_.*$', '$1'
      & $psql -d postgres -c "insert into supabase_migrations.schema_migrations (version, name, statements) values ('$version', '$($file.Name)', '{}') on conflict (version) do nothing" 2>&1 | Out-Null
      continue
    }
    if ($file.Name -eq '20261215140000_sms_hook_delivery_deduplication.sql') {
      if (-not (Invoke-Script $file.FullName $file.Name -SingleTransaction $true)) {
        $chainFailed = $true
        break
      }
      $version = $file.Name -replace '^([0-9]+[a-z]?)_.*$', '$1'
      & $psql -d postgres -c "insert into supabase_migrations.schema_migrations (version, name, statements) values ('$version', '$($file.Name)', '{}') on conflict (version) do nothing" 2>&1 | Out-Null
      if (-not (Invoke-Script (Join-Path $repo 'supabase\tests\sms_hook_delivery_claims_test.sql') 'tests/sms_hook_delivery_claims_test.sql')) {
        $chainFailed = $true
        break
      }
      continue
    }
    if ($file.Name -eq '20261216100000_sms_operational_controls.sql') {
      if (-not (Invoke-Script $file.FullName $file.Name -SingleTransaction $true)) {
        $chainFailed = $true
        break
      }
      $version = $file.Name -replace '^([0-9]+[a-z]?)_.*$', '$1'
      & $psql -d postgres -c "insert into supabase_migrations.schema_migrations (version, name, statements) values ('$version', '$($file.Name)', '{}') on conflict (version) do nothing" 2>&1 | Out-Null
      if (-not (Invoke-Script (Join-Path $repo 'supabase\tests\sms_operational_controls_test.sql') 'tests/sms_operational_controls_test.sql')) {
        $chainFailed = $true
        break
      }
      continue
    }
    if ($file.Name -eq '20261216181504_route_legacy_orders_through_customer_verification_policy.sql') {
      if (-not (Invoke-Script $file.FullName $file.Name -SingleTransaction $true)) {
        $chainFailed = $true
        break
      }
      $version = $file.Name -replace '^([0-9]+[a-z]?)_.*$', '$1'
      & $psql -d postgres -c "insert into supabase_migrations.schema_migrations (version, name, statements) values ('$version', '$($file.Name)', '{}') on conflict (version) do nothing" 2>&1 | Out-Null
      continue
    }
    if ($CapturedHostedStateFixture -and $file.Name -eq '20261208115335_notification_error_redaction_forward.sql') {
      if (-not (Invoke-Script (Join-Path $PSScriptRoot 'notification_acl_captured_fixture.sql') 'fixture/captured_notification_acl')) {
        $chainFailed = $true
        break
      }
    }
    if ($CapturedHostedStateFixture -and $file.Name -eq '20261208135443_revoke_account_deletion_finish_authenticated_execute.sql') {
      if (-not (Invoke-Script (Join-Path $PSScriptRoot 'account_deletion_acl_captured_fixture.sql') 'fixture/captured_account_deletion_acl')) {
        $chainFailed = $true
        break
      }
    }
    if ($CapturedHostedStateFixture -and $file.Name -eq '20261229103000_zurich_pre_cutover_service_routing.sql') {
      if (-not (Invoke-Script (Join-Path $PSScriptRoot 'zurich_pre_cutover_captured_fixture.sql') 'fixture/captured_zurich_inert_cron_jobs')) {
        $chainFailed = $true
        Add-Line "STOP before $($file.Name); captured Zurich cron fixture failed."
        break
      }
    }
    if ($file.Name -eq '20261220165037_ai_eval_isolated_fixture.sql') {
      if (-not (Invoke-Script (Join-Path $PSScriptRoot 'ai_eval_synthetic_branch_fixture.sql') 'fixture/ai_eval_synthetic_branches')) {
        $chainFailed = $true
        break
      }
    }
    if ($file.Name -eq '20261124104637_phase13_isolated_test_tax_snapshots.sql') {
      # This migration deliberately adds a synthetic seller profile for the
      # isolated Phase 1.3 payment tests and references its dedicated test
      # branch. Recreate that fixture only in this disposable database.
      if (-not (Invoke-Script (Join-Path $PSScriptRoot 'phase13_test_branch_fixture.sql') 'fixture/phase13_test_branch')) {
        $chainFailed = $true
        Add-Line "STOP before $($file.Name); isolated Phase 1.3 branch fixture failed."
        break
      }
    }
    if (-not (Invoke-Script $file.FullName $file.Name -SingleTransaction $true)) {
      $chainFailed = $true
      Add-Line "STOP migration chain after $($file.Name); later migrations and assertions were not run."
      break
    }
    $version = $file.Name -replace '^([0-9]+[a-z]?)_.*$', '$1'
    & $psql -d postgres -c "insert into supabase_migrations.schema_migrations (version, name, statements) values ('$version', '$($file.Name)', '{}') on conflict (version) do nothing" 2>&1 | Out-Null
    if ($CapturedHostedStateFixture -and $file.Name -eq '20261229105000_zurich_remove_unavailable_source_design_asset.sql') {
      if (-not (Invoke-Script (Join-Path $PSScriptRoot 'zurich_post_cutover_captured_fixture_cleanup.sql') 'fixture/cleanup_captured_zurich_design_settings')) {
        $chainFailed = $true
        Add-Line "STOP after $($file.Name); captured Zurich design fixture cleanup failed."
        break
      }
    }
    if ($file.Name -eq '305_delivery_status_security_completion.sql') {
      if (-not (Invoke-Script (Join-Path $repo 'supabase\tests\delivery_status_authorization_contract_test.sql') 'tests/delivery_status_authorization_contract_test.sql')) {
        $chainFailed = $true
        break
      }
    }
  }

  if ($chainFailed) {
    Add-Line "Failures: $failures"
    $lines | Out-File -FilePath $report -Encoding utf8
    exit 1
  }
  Add-Line ""
  Add-Line "Skipped by the CLI (the name does not match ^([0-9]+[a-z]?)_(.*).sql$):"
  foreach ($name in $skipped) { Add-Line "     $name" }

  if ($IncludeSeed -and (Test-Path -LiteralPath $seedDir)) {
    Add-Line ""
    Add-Line "== seed =="
    foreach ($seed in (Get-ChildItem -LiteralPath $seedDir -Filter '*.sql' | Sort-Object Name)) {
      Invoke-Script $seed.FullName "seed/$($seed.Name)"
    }
  } elseif ($IncludeSeed) {
    Add-Line ""
    Add-Line "== seed == (no seed folder: the reference data is migration 137)"
  }

  Add-Line ""
  Add-Line "== assertions =="
  $previous = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  $out = & $psql -v ON_ERROR_STOP=1 -v "applied=$($files.Count)" -d postgres -f (Join-Path $PSScriptRoot 'assertions.sql') 2>&1
  $ErrorActionPreference = $previous
  $out | ForEach-Object { Add-Line "     $_" }
  $assertionFailures = @($out | ForEach-Object { "$($_)" } | Where-Object {
    $_.Trim() -eq 'FAIL'
  })
  if ($LASTEXITCODE -ne 0 -or $assertionFailures.Count -gt 0) {
    $failures++
    Add-Line "FAIL schema assertions: $($assertionFailures.Count) reported FAIL rows; psql exit $LASTEXITCODE"
  }

  Add-Line ""
  $inventory = & $psql -XAt -v ON_ERROR_STOP=1 -d postgres -f (Join-Path $PSScriptRoot 'public_rpc_inventory.sql')
  if ($LASTEXITCODE -ne 0 -or -not $inventory) { throw 'Public RPC inventory failed' }
  $inventory | Set-Content -LiteralPath (Join-Path $WorkDir 'public-rpcs.json') -Encoding utf8
  Add-Line "== the behaviour tests =="
  if ($CapturedHostedStateFixture) {
    if (-not (Invoke-Script (Join-Path $PSScriptRoot 'legacy_phone_test_fixture.sql') 'fixture/legacy_sql_test_profile_column')) {
      $failures++
    }
  }
  $testFiles = @(
    'admin_moyasar_control_status_test.sql',
    'admin_moyasar_operational_controls_test.sql',
    'bank_reconciliation_test.sql',
    'account_deletion_legacy_claim_backfill_test.sql',
    'account_deletion_claim_lease_test.sql',
    'customer_sensitive_reauthentication_test.sql',
    'customer_account_deletion_claim_scope_test.sql',
    'customer_rpc_execute_privileges_test.sql',
    'public_bundle_view_security_test.sql',
    'pickup_schedule_availability_test.sql',
    'checkout_coupon_quote_test.sql',
    'automatic_bundle_cart_pricing_test.sql',
    'app_settings_rpc_only_access_test.sql',
    'app_design_test.sql',
    'app_design_version_history_pagination_test.sql',
    'dynamic_theme_engine_v3_contract_test.sql',
    'dynamic_theme_min_app_version_test.sql',
    'design_theme_screen_override_test.sql',
    'app_design_theme_presets_contract_test.sql',
    'app_design_theme_presets_behavior_test.sql',
    'modern_theme_owner_approval_runtime_test.sql',
    'theme_version_restore_runtime_test.sql',
    'avatars_staff_signed_read_test.sql',
    'invoice_documents_security_test.sql',
    'admin_content_view_authenticated_dml_test.sql',
    'admin_notification_error_redaction_test.sql',
    'marketing_event_capture_recovery_test.sql',
    'delivery_status_authorization_contract_test.sql',
    'customer_websites_admin_read_test.sql',
    'assistant_memory_privacy_runtime_test.sql',
    'trigger_function_grants_test.sql',
    'moyasar_card_method_eligibility_test.sql',
    'moyasar_checkout_finalization_test.sql',
    'moyasar_refund_allocation_test.sql',
    'moyasar_dispatch_contract_test.sql',
    'moyasar_refund_review_test.sql',
    'moyasar_checkout_refund_claim_test.sql',
    'moyasar_target_finalization_recovery_test.sql',
    'moyasar_partial_refund_authorization_test.sql',
    'moyasar_worker_tickets_test.sql',
    'moyasar_settlement_reconciliation_test.sql',
    'customer_staff_separation_test.sql',
    'sms_hook_delivery_claims_test.sql',
    'sms_operational_controls_test.sql',
    'customer_verification_policy_test.sql',
    'admin_ai_execution_receipt_test.sql',
    'admin_ai_learning_continuous_dispatch_test.sql',
    'admin_ai_learning_index_capacity_forward_test.sql',
    'admin_assistant_scoped_reads_test.sql',
    'update_order_status_authorization_test.sql',
    'set_default_address_test.sql',
    'replay_catchup_test.sql',
    'admin_customer_details_guard_test.sql',
    'admin_customer_details_order_context_test.sql',
    'admin_directory_pagination_test.sql',
    'admin_provisioning_test.sql',
    'admin_scope_and_write_guards_test.sql',
    'revenue_target_direct_write_policy_test.sql',
    'admin_hr_dashboard_headcount_permission_test.sql',
    'hr_advance_cancel_scope_test.sql',
    'hr_attendance_manual_entry_test.sql',
    'hr_employee_case_records_test.sql',
    'hr_employee_documents_deployed_contract_test.sql',
    'hr_employee_documents_test.sql',
    'hr_employment_history_test.sql',
    'hr_finance_exceptions_test.sql',
    'hr_leave_attendance_test.sql',
    'hr_leave_cancel_scope_test.sql',
    'hr_leave_policy_test.sql',
    'hr_offboarding_test.sql',
    'hr_payroll_preview_eligibility_test.sql',
    'hr_payroll_workflow_test.sql',
    'hr_settlement_workflow_test.sql',
    'hr_workforce_test.sql',
    'hr_current_rpc_contracts_test.sql',
    'hr_talent_workflows_test.sql',
    'hr_self_service_request_history_test.sql',
    'hr_self_service_missing_attendance_branch_test.sql',
    'hr_schedule_templates_test.sql',
    'admin_dashboard_metrics_test.sql',
    'admin_branch_scope_contract_test.sql',
    'delivery_feed_revision_scope_contract_test.sql',
    'inventory_feed_revision_scope_contract_test.sql',
    'catalog_feed_revision_scope_contract_test.sql',
    'customer_shell_feed_scope_contract_test.sql',
    'customer_subscription_feed_scope_contract_test.sql',
    'trusted_rate_limit_enforcement_test.sql',
    'trusted_rate_limit_enforcement_runtime_test.sql',
    'catalog_search_rate_limit_boundary_test.sql',
    'catalog_search_rate_limit_behavior_test.sql',
    'coupon_redemption_serialization_test.sql',
    'coupon_redemptions_branch_scope_test.sql',
    'admin_orders_branch_scope_test.sql',
    'customer_product_subscription_authorization_runtime_test.sql',
    'customer_bundle_atomic_mutations_test.sql',
    'cancel_order_test.sql',
    'notification_paid_event_test.sql'
  )
  if ($AllContracts) {
    if ($BehaviorTestFilter) { throw 'AllContracts is incompatible with BehaviorTestFilter' }
    # This historical proposal explicitly prohibits execution and assumes a
    # zero-value order without an approved funding, VAT or accounting policy.
    $proposal = 'subscription_preorder_acceptance_test.sql'
    $proposalPath = Join-Path $repo "supabase/tests/$proposal"
    if ((Get-Content -LiteralPath $proposalPath -First 1) -notmatch 'NOT RUNNABLE') {
      throw 'Reconcile the subscription preorder test with the approved model'
    }
    Add-Line "BLOCKED historical proposal: $proposal (no deployed RPC or approved financial model)"
    $alreadyRun = @($testFiles) + @('delivery_status_authorization_contract_test.sql', $proposal)
    $testFiles += @(Get-ChildItem -LiteralPath (Join-Path $repo 'supabase/tests') -Filter '*.sql' -File |
      Where-Object { $_.Name -notin $alreadyRun } | Sort-Object Name | ForEach-Object { $_.Name })
  }
  if ($BehaviorTestFilter) {
    $testFiles = @($testFiles | Where-Object { $_ -match $BehaviorTestFilter })
    Add-Line "Focused behavior filter: $BehaviorTestFilter ($($testFiles.Count) test(s))"
  }
  foreach ($testFile in $testFiles) {
    $testPath = Join-Path $repo "supabase\tests\$testFile"
    if (-not (Test-Path -LiteralPath $testPath -PathType Leaf)) {
      $failures++
      Add-Line "FAIL missing behavior test: supabase/tests/$testFile"
      continue
    }
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $out = & $psql -v ON_ERROR_STOP=1 -d postgres -f $testPath 2>&1
    $testFailures = @($out | ForEach-Object { "$_" } | Where-Object {
      $_.Trim() -match '^(FAIL|BLOCKED)(:|\s|$)'
    })
    $ErrorActionPreference = $previous
    if ($LASTEXITCODE -ne 0 -or $testFailures.Count -gt 0) {
      $failures++
      Add-Line "FAIL tests/$testFile"
      if ($testFailures.Count -gt 0) {
        $testFailures | ForEach-Object { Add-Line "     $_" }
      } else {
        $out | Select-Object -Last 30 | ForEach-Object { Add-Line "     $_" }
      }
    } else {
      Add-Line "ok   tests/$testFile"
    }
  }

  Add-Line ""
  Add-Line "== multi-session transaction tests =="
  $previous = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  $learningDispatchConcurrencyFailed = $false
  try {
    $out = & (Join-Path $PSScriptRoot 'admin_ai_learning_dispatch_concurrency_test.ps1') -PgBin $PgBin -WorkDir $WorkDir -Port $Port 2>&1
    if (-not $?) { $learningDispatchConcurrencyFailed = $true }
  } catch {
    $learningDispatchConcurrencyFailed = $true
    $out = @($_.Exception.Message)
  }
  if ($learningDispatchConcurrencyFailed) {
    $failures++
    Add-Line 'FAIL Admin AI learning dispatch concurrency behavior'
    $out | Select-Object -Last 20 | ForEach-Object { Add-Line "     $_" }
  } else {
    Add-Line 'ok   Admin AI learning dispatch concurrency behavior'
    $out | ForEach-Object { Add-Line "     $_" }
  }

  $concurrencyFailed = $false
  try {
    $out = & (Join-Path $PSScriptRoot 'coupon_concurrency_test.ps1') -PgBin $PgBin -WorkDir $WorkDir -Port $Port 2>&1
    if (-not $?) { $concurrencyFailed = $true }
  } catch {
    $concurrencyFailed = $true
    $out = @($_.Exception.Message)
  }
  $ErrorActionPreference = $previous
  if ($concurrencyFailed) {
    $failures++
    Add-Line "FAIL coupon concurrency behavior"
    $out | Select-Object -Last 20 | ForEach-Object { Add-Line "     $_" }
  } else {
    Add-Line "ok   coupon concurrency behavior"
    $out | ForEach-Object { Add-Line "     $_" }
  }

  $paymentConcurrencyFailed = $false
  try {
    $out = & (Join-Path $PSScriptRoot 'payment_finalization_concurrency_test.ps1') -PgBin $PgBin -WorkDir $WorkDir -Port $Port 2>&1
    if (-not $?) { $paymentConcurrencyFailed = $true }
  } catch {
    $paymentConcurrencyFailed = $true
    $out = @($_.Exception.Message)
  }
  if ($paymentConcurrencyFailed) {
    $failures++
    Add-Line "FAIL payment finalization concurrency behavior"
    $out | Select-Object -Last 20 | ForEach-Object { Add-Line "     $_" }
  } else {
    Add-Line "ok   payment finalization concurrency behavior"
    $out | ForEach-Object { Add-Line "     $_" }
  }

  $loyaltyConcurrencyFailed = $false
  try {
    $out = & (Join-Path $PSScriptRoot 'loyalty_redemption_concurrency_test.ps1') -PgBin $PgBin -WorkDir $WorkDir -Port $Port 2>&1
    if (-not $?) { $loyaltyConcurrencyFailed = $true }
  } catch {
    $loyaltyConcurrencyFailed = $true
    $out = @($_.Exception.Message)
  }
  if ($loyaltyConcurrencyFailed) {
    $failures++
    Add-Line "FAIL loyalty redemption concurrency behavior"
    $out | Select-Object -Last 20 | ForEach-Object { Add-Line "     $_" }
  } else {
    Add-Line "ok   loyalty redemption concurrency behavior"
    $out | ForEach-Object { Add-Line "     $_" }
  }

  $designConcurrencyFailed = $false
  try {
    $out = & (Join-Path $PSScriptRoot 'design_publish_concurrency_test.ps1') -PgBin $PgBin -WorkDir $WorkDir -Port $Port 2>&1
    if (-not $?) { $designConcurrencyFailed = $true }
  } catch {
    $designConcurrencyFailed = $true
    $out = @($_.Exception.Message)
  }
  if ($designConcurrencyFailed) {
    $failures++
    Add-Line "FAIL Theme Studio publish and approval concurrency behavior"
    $out | Select-Object -Last 20 | ForEach-Object { Add-Line "     $_" }
  } else {
    Add-Line "ok   Theme Studio publish and approval concurrency behavior"
    $out | ForEach-Object { Add-Line "     $_" }
  }

  $checkoutRefundConcurrencyFailed = $false
  try {
    $out = & (Join-Path $PSScriptRoot 'checkout_refund_claim_concurrency_test.ps1') -PgBin $PgBin -WorkDir $WorkDir -Port $Port 2>&1
    if (-not $?) { $checkoutRefundConcurrencyFailed = $true }
  } catch {
    $checkoutRefundConcurrencyFailed = $true
    $out = @($_.Exception.Message)
  }
  if ($checkoutRefundConcurrencyFailed) {
    $failures++
    Add-Line "FAIL checkout refund and finalization concurrency behavior"
    $out | Select-Object -Last 20 | ForEach-Object { Add-Line "     $_" }
  } else {
    Add-Line "ok   checkout refund and finalization concurrency behavior"
    $out | ForEach-Object { Add-Line "     $_" }
  }

  $attemptConcurrencyFailed = $false
  try {
    $out = & (Join-Path $PSScriptRoot 'moyasar_attempt_reservation_concurrency_test.ps1') -PgBin $PgBin -WorkDir $WorkDir -Port $Port 2>&1
    if (-not $?) { $attemptConcurrencyFailed = $true }
  } catch {
    $attemptConcurrencyFailed = $true
    $out = @($_.Exception.Message)
  }
  if ($attemptConcurrencyFailed) {
    $failures++
    Add-Line "FAIL Moyasar attempt reservation concurrency behavior"
    $out | Select-Object -Last 20 | ForEach-Object { Add-Line "     $_" }
  } else {
    Add-Line "ok   Moyasar attempt reservation concurrency behavior"
    $out | ForEach-Object { Add-Line "     $_" }
  }

  $suspensionConcurrencyFailed = $false
  try {
    $out = & (Join-Path $PSScriptRoot 'moyasar_suspension_concurrency_test.ps1') -PgBin $PgBin -WorkDir $WorkDir -Port $Port 2>&1
    if (-not $?) { $suspensionConcurrencyFailed = $true }
  } catch {
    $suspensionConcurrencyFailed = $true
    $out = @($_.Exception.Message)
  }
  if ($suspensionConcurrencyFailed) {
    $failures++
    Add-Line "FAIL Moyasar suspension and reservation concurrency behavior"
    $out | Select-Object -Last 20 | ForEach-Object { Add-Line "     $_" }
  } else {
    Add-Line "ok   Moyasar suspension and reservation concurrency behavior"
    $out | ForEach-Object { Add-Line "     $_" }
  }

  $accountDeletionConcurrencyFailed = $false
  try {
    $out = & (Join-Path $PSScriptRoot 'account_deletion_claim_concurrency_test.ps1') -PgBin $PgBin -WorkDir $WorkDir -Port $Port 2>&1
    if (-not $?) { $accountDeletionConcurrencyFailed = $true }
  } catch {
    $accountDeletionConcurrencyFailed = $true
    $out = @($_.Exception.Message)
  }
  if ($accountDeletionConcurrencyFailed) {
    $failures++
    Add-Line "FAIL account deletion claim concurrency behavior"
    $out | Select-Object -Last 20 | ForEach-Object { Add-Line "     $_" }
  } else {
    Add-Line "ok   account deletion claim concurrency behavior"
    $out | ForEach-Object { Add-Line "     $_" }
  }

  $smsReservationConcurrencyFailed = $false
  try {
    $out = & (Join-Path $PSScriptRoot 'sms_reservation_concurrency_test.ps1') -PgBin $PgBin -WorkDir $WorkDir -Port $Port 2>&1
    if (-not $?) { $smsReservationConcurrencyFailed = $true }
  } catch {
    $smsReservationConcurrencyFailed = $true
    $out = @($_.Exception.Message)
  }
  if ($smsReservationConcurrencyFailed) {
    $failures++
    Add-Line 'FAIL SMS reservation concurrency behavior'
    $out | Select-Object -Last 20 | ForEach-Object { Add-Line "     $_" }
  } else {
    Add-Line 'ok   SMS reservation concurrency behavior'
    $out | ForEach-Object { Add-Line "     $_" }
  }

  $smsRollbackFailed = $false
  try {
    $out = & (Join-Path $PSScriptRoot 'sms_rollback_containment_test.ps1') -PgBin $PgBin -Repo $repo -Port $Port 2>&1
    if (-not $?) { $smsRollbackFailed = $true }
  } catch {
    $smsRollbackFailed = $true
    $out = @($_.Exception.Message)
  }
  if ($smsRollbackFailed) {
    $failures++
    Add-Line 'FAIL SMS rollback containment behavior'
    $out | Select-Object -Last 20 | ForEach-Object { Add-Line "     $_" }
  } else {
    Add-Line 'ok   SMS rollback containment behavior'
    $out | ForEach-Object { Add-Line "     $_" }
  }

  $refundAllocationConcurrencyFailed = $false
  try {
    $out = & (Join-Path $PSScriptRoot 'refund_allocation_concurrency_test.ps1') -PgBin $PgBin -WorkDir $WorkDir -Port $Port 2>&1
    if (-not $?) { $refundAllocationConcurrencyFailed = $true }
  } catch {
    $refundAllocationConcurrencyFailed = $true
    $out = @($_.Exception.Message)
  }
  if ($refundAllocationConcurrencyFailed) {
    $failures++
    Add-Line 'FAIL Moyasar refund allocation concurrency behavior'
    $out | Select-Object -Last 24 | ForEach-Object { Add-Line "     $_" }
  } else {
    Add-Line 'ok   Moyasar refund allocation concurrency behavior'
    $out | ForEach-Object { Add-Line "     $_" }
  }

  $controlState = (& $psql -At -v ON_ERROR_STOP=1 -d postgres -c "select (select suspended::text from payments.moyasar_payment_control where singleton)||':'||(select count(*)::text from payments.moyasar_payment_control_audit)||':'||(select count(*)::text from payments.moyasar_webhook_receipts)||':'||(select count(*)::text from payments.moyasar_worker_runs)")
  Add-Line "rollback-preflight/control-state $($controlState.Trim())"

  $refundAllocationRollbackFailed = $false
  try {
    $rollback = Join-Path $repo 'supabase\rollback\20261215013000_moyasar_refund_allocation.sql'
    if (-not (Invoke-Script $rollback 'rollback/moyasar_refund_allocation' -SingleTransaction $true)) {
      $refundAllocationRollbackFailed = $true
    } else {
      $proof = (& $psql -At -v ON_ERROR_STOP=1 -d postgres -c "select (to_regprocedure('public.admin_moyasar_refund_preview(uuid)') is null and to_regprocedure('public.admin_apply_moyasar_refund_effects(uuid)') is null)::text||':'||(not exists(select from information_schema.tables where table_schema='payments' and table_name in ('moyasar_order_refund_snapshots','refund_allocation_policies','refund_allocation_plans','refund_allocation_units','refund_allocation_audit','refund_financial_adjustments','refund_allocation_inventory_effects','refund_allocation_loyalty_effects','refund_allocation_effects')))::text||':'||(not exists(select from pg_trigger where tgname in ('tr_aa_moyasar_refund_snapshot','tr_capture_moyasar_refund_snapshot','tr_sync_refund_allocation_review','tr_sync_refund_allocation_result')))::text")
      if ($LASTEXITCODE -ne 0 -or $proof.Trim() -ne 'true:true:true') { throw "refund allocation rollback containment proof failed: $proof" }
      Add-Line 'ok   Refund allocation rollback removed only local allocation schema and triggers'
    }
  } catch {
    $refundAllocationRollbackFailed = $true
    Add-Line "FAIL refund allocation rollback: $($_.Exception.Message)"
  }
  if ($refundAllocationRollbackFailed) { $failures++ }

  $bankRollbackFailed = $false
  try {
    $rollback = Join-Path $repo 'supabase\rollback\20261215001500_payment_bank_reconciliation.sql'
    if (-not (Invoke-Script $rollback 'rollback/payment_bank_reconciliation' -SingleTransaction $true)) {
      $bankRollbackFailed = $true
    } else {
      $proof = (& $psql -At -v ON_ERROR_STOP=1 -d postgres -c "select (to_regprocedure('public.admin_import_bank_statement(text,text,text,jsonb)') is null)::text||':'||(not exists(select from information_schema.tables where table_schema='payments' and table_name like 'bank_reconciliation_%'))::text||':'||(not exists(select from information_schema.tables where table_schema='payments' and table_name like 'bank_statement_%'))::text")
      if ($LASTEXITCODE -ne 0 -or $proof.Trim() -ne 'true:true:true') { throw "bank rollback containment proof failed: $proof" }
      Add-Line 'ok   Bank reconciliation rollback removed only the local feature schema; existing settlement records remain'
    }
  } catch {
    $bankRollbackFailed = $true
    Add-Line "FAIL bank reconciliation rollback: $($_.Exception.Message)"
  }
  if ($bankRollbackFailed) { $failures++ }

  $controlRollbackFailed = $false
  try {
    $rollback = Join-Path $repo 'supabase\rollback\20261214201934_admin_moyasar_operational_controls.sql'
    if (-not (Invoke-Script $rollback 'rollback/admin_moyasar_operational_controls' -SingleTransaction $true)) {
      $controlRollbackFailed = $true
    } else {
      $proof = (& $psql -At -v ON_ERROR_STOP=1 -d postgres -c "select (to_regprocedure('public.admin_moyasar_control_status_v2()') is null)::text||':'||(to_regprocedure('public.admin_moyasar_worker_health()') is null)::text||':'||(to_regprocedure('payments.guard_moyasar_payment_entry()') is null)::text||':'||(not exists(select from information_schema.tables where table_schema='payments' and table_name='moyasar_payment_control'))::text||':'||(not exists(select from cron.job where jobname in ('moyasar-webhook-receipt-retention','moyasar-worker-telemetry-retention')))::text||':'||(to_regprocedure('public.admin_moyasar_control_status()') is not null)::text")
      if ($LASTEXITCODE -ne 0 -or $proof.Trim() -ne 'true:true:true:true:true:true') { throw "rollback containment proof failed: $proof" }
      Add-Line 'ok   Control Center rollback removed only its new functions, tables, triggers and cron jobs; baseline payment status remains'
    }
  } catch {
    $controlRollbackFailed = $true
    Add-Line "FAIL Control Center migration rollback: $($_.Exception.Message)"
  }
  if ($controlRollbackFailed) { $failures++ }

  Add-Line ""
  Add-Line "Failures: $failures"
  $lines | Out-File -FilePath $report -Encoding utf8
  if ($failures -gt 0) { exit 1 }
} catch {
  Add-Line ""
  Add-Line "ERROR: $($_.Exception.Message)"
  Add-Line $_.ScriptStackTrace
  $lines | Out-File -FilePath $report -Encoding utf8
  exit 2
} finally {
  try { & $pgCtl -D $dataDir -m fast stop | Out-Null } catch { }
}
