# HRMS Database Deployment Manifest — Blocked

**Status:** NOT EXECUTABLE — Production remains read-only.  
**Target inspected:** Supabase project `webzzasosevzymftgszn` (`cofee-resturant-new-app`, `ap-northeast-2`, PostgreSQL 17.11).  
**Prepared:** 2026-12-22.  
**Purpose:** Record the exact reconciliation scope and the gates required before an HR database deployment can be reviewed or run.

## Current evidence

- The connected project is Production. The provider's only listed branch is
  `main` and has the same project reference as its parent; it is not an
  independent development target.
- The read-only migration ledger contains **532 rows**, of which **2** have no
  migration name. It contains **40 HR-named migrations**.
- The isolated current-tree replay applied **591 migrations**. Migration and
  schema assertions passed; **97/98** SQL test files passed, including all
  **19 HR suites**. One unrelated Admin AI capacity test failed in the full
  run and passed in its focused rerun. The shared replay harness reported zero
  failures; dedicated HR concurrency passed **5/5**.
- A data-free fixture built from the captured Production schema contains the
  28 remote HR tables and their captured definitions. Applying **32/33**
  absent local HR migration IDs results in **36 HR tables**, all with RLS.
  The exact **22/22** local repository RPC signatures are present in the
  fixture. This fixture is not an upgrade rehearsal from the Production
  ledger and has no real Auth identities or Storage objects.
- The live schema has **9 HR tables absent locally** and **8 local HR tables
  absent remotely**. Its 28 HR tables have RLS enabled. The connected public
  catalog does not contain any of the **22 RPC names** currently required by
  local HR repositories.
- Fetching `origin` and checking reachable Git history did not recover SQL
  source for the **27 remote-only HR migration names** below. No migration
  ledger history was edited or fabricated.

## Local HR migration versions absent from the current remote ledger (33)

```text
20261207092731 gate_hr_dashboard_headcount
20261220092506 admin_hr_recurring_schedules
20261220102950 hr_shift_templates_local_baseline_reconciliation
20261220103000 admin_hr_schedule_patterns
20261221101500 fix_hr_payroll_adjustment_claims
20261221133620 hr_payroll_claim_concurrency
20261221134441 hr_payroll_period_proration
20261221140000 hr_payroll_preview_additions_net
20261221150000 hr_employee_branch_metadata_scope
20261221160000 hr_payroll_period_eligibility_boundary
20261221170000 hr_payroll_advance_claim_serialization
20261221180000 hr_proration_policy_rls
20261221190000 hr_proration_policy_actor_names
20261221200000 hr_private_employee_documents
20261221210000 hr_employment_change_history
20261221220000 revoke_hr_employment_history_trigger_execute
20261221230000 hr_leave_policy_accrual_workflow
20261221240000 hr_leave_cross_year_snapshot
20261221250000 hr_employee_case_records
20261221260000 hr_versioned_manual_settlement_workflow
20261221270000 hr_offboarding_settlement_gate
20261222010000 hr_settlement_subject_separation
20261222025000 hr_schedule_leave_conflicts
20261222035000 hr_schedule_leave_conflict_diagnostics
20261222040000 hr_attendance_and_payroll_preview_guards
20261222050000 hr_attendance_correction_session_link
20261222110000 hr_employee_documents_deployed_contract_bridge
20261222120000 hr_schedule_templates_rpc_grants
20261222120538 hr_self_service_request_history
20261222140000 hr_self_service_missing_attendance_branch
20261222160000 hr_self_service_active_attendance_branch
313 admin_hr_attendance_manual_entries
314 hr_payroll_missing_employment_preview
```

The four same-name version mismatches are:

| Migration | Local version | Remote version | Current disposition |
|---|---:|---:|---|
| `admin_hr_recurring_schedules` | `20261220092506` | `20261220093409` | Reconcile source and deployed definition before selecting a forward version. |
| `admin_hr_schedule_patterns` | `20261220103000` | `20261220095428` | Reconcile source and deployed definition before selecting a forward version. |
| `admin_hr_attendance_manual_entries` | `313` | `20261220131450` | Local version ID is absent; compare the actual deployed signature and history before any forward change. |
| `hr_payroll_missing_employment_preview` | `314` | `20261220132902` | Local preview behavior is already present remotely under the remote version; the local ID was skipped in fixture replay as a semantic alias. Do not deploy it as a duplicate. |

## Remote HR migration names with no matching local migration source (27)

```text
20261210065747 hr_employee_directory_page
20261210071958 hr_employee_profile_context
20261210075631 hr_shift_templates
20261210081359 hr_schedule_approved_leave_conflict
20261210104500 hr_leave_balance_directory
20261210111452 hr_overtime_audit_quantity
20261210111500 hr_my_leave_requests
20261210123000 hr_employee_operations
20261210140500 hr_leave_requests_page
20261210143000 hr_approval_inbox_page
20261210145000 hr_notifications
20261210150000 hr_my_schedules
20261210153000 hr_my_employee_operations
20261210154500 hr_self_leave_documents
20261210161000 hr_employee_document_expiry
20261210162000 hr_notification_lifecycle_events
20261210164500 hr_operations_reports
20261210172000 hr_leave_calendar_range
20261210173000 hr_onboarding_milestone_report
20261210174000 hr_employee_contract_renewals
20261210174500 hr_payroll_detail_report
20261210180000 hr_self_profile_contacts
20261210181000 hr_document_retention_policies
20261210183000 hr_attendance_corrections_page
20261210190100 hr_approval_inbox_branch_filter
20261210190500 hr_leave_type_policy_audit
20261220095502 admin_hr_schedule_patterns_fix_weekday_alias
```

## Deployment gates

All gates below are required before a Production change can be scheduled:

1. **Independent target:** provision or identify a Supabase development
   project/branch whose project reference is not the Production reference.
   Confirm its scope, network/credential access and cost owner.
2. **Source and ledger reconciliation:** obtain the original SQL for the 27
   remote-only names, explain the four version mismatches, and produce a
   reviewed name/version/dependency map. Do not mark a migration applied or
   fabricate ledger entries to make the trees appear equal.
3. **Backup/recovery:** take a supported backup, restore it to an isolated
   target, and verify schema, representative records and application access.
   Record the restore evidence and recovery owner.
4. **Upgrade rehearsals:** apply the reviewed forward-only candidate set to
   both a clean database and a verified copy matching the reconciled remote
   schema/ledger. Run all HR SQL tests, migration assertions, concurrency
   tests and post-upgrade RPC signature checks. Resolve the existing full SQL
   suite failure before claiming a consolidated green run.
5. **Authorized test identities:** supply synthetic restricted-role identities
   and synthetic branch/employee records in the isolated target. Verify every
   required HR RPC, maker-checker separation, cross-branch denial and private
   Storage upload/download/signed-URL isolation there.
6. **Policy approval:** provide documented, versioned company/legal sources
   and an authorized approver for any payroll, leave, proration or settlement
   rule that would affect money or statutory rights. Keep unsupported policies
   inactive.
7. **Production authorization:** after the preceding evidence is reviewable,
   explicitly authorize the exact Production target, exact migration set,
   execution window, backup reference and recovery plan. Authorization to
   inspect the project does not satisfy this deployment gate.

## Controlled execution sequence after gates pass

1. Re-read project identity and migration ledger; compare them with this
   reviewed manifest and the verified backup record.
2. Apply only the approved forward migrations in their proven dependency
   order. Do not reset, delete employee records, rewrite historical migration
   files, or push the full repository migration directory blindly.
3. Verify migration ledger rows, schema objects, constraints, indexes, RLS,
   grants, RPC definitions and signatures after each reviewed batch.
4. Run restricted-role RPC and Storage checks with synthetic identities,
   verify financial idempotency/concurrency and audit records, then run the
   complete Admin verification suite and release build.
5. Compare the post-deployment schema and migration ledger with the approved
   manifest. If any invariant fails, stop and execute the tested recovery
   procedure.

**Current decision:** NO-GO. No Production migration, application schema
write, Auth mutation, Storage object transfer, or employee-data test was run.
