# HR production RPC reconciliation inventory

## Latest read-only checkpoint · 2027-01-01

After adding the local branch-scope correction for `admin_hr_reference()`, a fresh read-only preflight still identifies the hosted function with the expected signature, but its body differs from local. Local replay verified the corrected body and a branch-manager case. Current pending-local count is **202**; live ledger is still **616 through 320**; the RPC scan remains **67 present / 69 absent** with **0** signature mismatches and **56/66** comparable normalized local bodies matching (**10** differences). This new function difference is an intentional local security fix and has not been deployed.

The guarded inventory now scans literal and conditional function names in each HR PostgREST `.rpc()` first argument, including the new overtime finance branch. Re-run with `deno run --allow-read --allow-env --allow-net tools/testing/hr_rpc_surface_preflight.ts`; the script verifies the project destination guard, uses `BEGIN READ ONLY` and `ROLLBACK`, and reads only migration/function catalogs, not employee rows. Against the pinned target `rvmrcmxktkfjaknohopv`, PostgreSQL **17.12**, the live ledger has **616** rows through version **320**. The current repository surface contains **136** statically named HR RPCs: **67 present**, **69 absent**. There are **0** available-signature mismatches; **56/66** comparable local bodies match and **10** differ, including the intentionally updated local `admin_hr_reference()` branch-scope body. Every returned function name is `postgres`-owned, `SECURITY DEFINER`, executable by `authenticated`, and not executable by `anon`. These are catalog facts, not proof of live role/branch behavior.

The current pending-local preflight counted **202** migration files whose versions are absent from the ledger. That set includes unledgered `313` and `314`, new overtime-assignment migrations `20270101153000`/`20270101154000`, and the local-only reference scope correction `20270101160000`. Both 313 and 314 have exact current live body, comment/side-effect and ACL parity, but neither has a ledger row. `authenticated` still has no `USAGE` on schema `hr`; `public.hr_staff_alerts` and its Realtime publication entry are absent. No HR write or deployment occurred.

Five newly added overtime-assignment RPCs were individually confirmed absent from production:

- `admin_hr_issue_overtime_assignment`
- `admin_hr_overtime_assignments`
- `admin_hr_create_overtime_adjustment_from_assignment`
- `hr_my_overtime_assignments`
- `hr_acknowledge_overtime_assignment`

The complete migration chain is not authorized for production. The latest local assignment/finance stage has passed its PGlite contract; no new production object should be inferred from local success.

Follow-up verification on the same checkpoint: `hr_migration_313_contract.ts`, `hr_migration_314_contract.ts`, `hr_staff_branch_scope_contract.ts` (six cases), and `hr_overtime_assignment_orders_contract.ts` all exited **0** locally. This confirms the local transforms/contracts and synthetic branch-scope matrix; it does not resolve the missing live ledger rows, RPCs, or real user-to-branch assignments.

## HR-only pending migration inventory · latest preflight

The read-only ledger comparison found **55 HR-related migration files** among the **202** local versions absent remotely. This is an inventory, not a deploy order: each file's schema/function prerequisites and relation to captured hosted definitions still require reconciliation before release.

**Earlier HR workflow and compatibility migrations (8):**

- `20261207092731_gate_hr_dashboard_headcount.sql`
- `20261220092506_admin_hr_recurring_schedules.sql`
- `20261220102950_hr_shift_templates_local_baseline_reconciliation.sql`
- `20261220103000_admin_hr_schedule_patterns.sql`
- `20261221101500_fix_hr_payroll_adjustment_claims.sql`
- `20261221133620_hr_payroll_claim_concurrency.sql`
- `20261221200000_hr_private_employee_documents.sql`
- `20261222120000_hr_schedule_templates_rpc_grants.sql`

**Obligations, payroll and labor-control migrations from 2026-12-31 (31):**

- `20261231173000_hr_payroll_export.sql`
- `20261231180000_hr_employee_obligations.sql`
- `20261231183000_hr_housing.sql`
- `20261231184500_hr_employee_cost_planning.sql`
- `20261231190000_hr_annual_leave_floor.sql`
- `20261231191000_hr_tenure_annual_leave_accrual.sql`
- `20261231192000_hr_saudi_overtime_basis.sql`
- `20261231193000_hr_wps_private_payment_profiles.sql`
- `20261231194000_hr_ramadan_schedule_limits.sql`
- `20261231195000_hr_sar_deduction_limits.sql`
- `20261231200000_hr_schedule_break_span_limits.sql`
- `20261231201000_hr_written_deduction_consent.sql`
- `20261231202000_hr_cashier_damage_five_day_cap.sql`
- `20261231203000_hr_article91_damage_liability_evidence.sql`
- `20261231204000_hr_worker_damage_appeals.sql`
- `20261231205000_hr_article91_court_refunds.sql`
- `20261231210100_hr_article91_worker_notice_acknowledgement.sql`
- `20261231210200_hr_wps_standard_file_export.sql`
- `20261231210300_hr_weekly_rest_day_guard.sql`
- `20261231210400_hr_weekly_rest_interval_guard.sql`
- `20261231210500_hr_weekly_rest_actual_audit.sql`
- `20261231210600_hr_schedule_break_interval_plan.sql`
- `20261231210700_hr_actual_break_compliance_audit.sql`
- `20261231210800_hr_actual_break_segments.sql`
- `20261231210900_hr_weekly_rest_review_acknowledgement.sql`
- `20261231270000_hr_obligation_dashboard_due_summary.sql`
- `20261231280000_hr_article91_notice_delivery_evidence.sql`
- `20261231281000_hr_weekly_rest_alert_inbox.sql`
- `20261231282000_hr_weekly_rest_substitution_notice.sql`
- `20261231283000_hr_article105_rest_accumulation_approval.sql`
- `20261231284000_hr_article106_exception_evidence.sql`

**Current law, payroll and branch-scope migrations from 2027-01-01 (14):**

- `20270101091000_hr_leave_type_default_preservation.sql`
- `20270101110000_hr_standard_schedule_hours.sql`
- `20270101120000_hr_actual_work_hours_audit.sql`
- `20270101130000_hr_payroll_attendance_hours.sql`
- `20270101140000_hr_payroll_attendance_review.sql`
- `20270101141000_hr_overtime_annual_ceiling.sql`
- `20270101142000_hr_overtime_worker_consent.sql`
- `20270101143000_hr_overtime_self_service_consent.sql`
- `20270101150000_hr_article101_eleven_hour_presence_cap.sql`
- `20270101151000_hr_article99_employee_work_hour_categories.sql`
- `20270101152000_hr_article99_actual_work_audit.sql`
- `20270101153000_hr_overtime_assignment_orders.sql`
- `20270101154000_hr_overtime_adjustment_assignment_link.sql`
- `20270101160000_hr_reference_department_branch_scope.sql`

**Ledger-only reconciliation (2):** `313_admin_hr_attendance_manual_entries.sql` and `314_hr_payroll_missing_employment_preview.sql` match current live side effects/body/comment/ACL but have no ledger row. Do not insert those rows manually.

## Missing functions

| RPC | Latest local migration source |
| --- | --- |
| `admin_hr_actual_break_violations` | `20261231210800_hr_actual_break_segments.sql` |
| `admin_hr_actual_work_hours_audit` | `20270101120000_hr_actual_work_hours_audit.sql` |
| `admin_hr_article106_evidence` | `20261231284000_hr_article106_exception_evidence.sql` |
| `admin_hr_article91_notice_documents` | `20261231280000_hr_article91_notice_delivery_evidence.sql` |
| `admin_hr_article99_employee_work_hour_policies` | `20270101151000_hr_article99_employee_work_hour_categories.sql` |
| `admin_hr_assign_housing` | `20261231183000_hr_housing.sql` |
| `admin_hr_assign_shift_template_with_ramadan_limit` | `20261231194000_hr_ramadan_schedule_limits.sql` |
| `admin_hr_court_judgment_documents` | `20261231205000_hr_article91_court_refunds.sql` |
| `admin_hr_create_adjustment_with_consent` | `20261231201000_hr_written_deduction_consent.sql` |
| `admin_hr_create_overtime_adjustment_from_assignment` | `20270101154000_hr_overtime_adjustment_assignment_link.sql` |
| `admin_hr_damage_evidence_documents` | `20261231203000_hr_article91_damage_liability_evidence.sql` |
| `admin_hr_deduction_consent_documents` | `20261231201000_hr_written_deduction_consent.sql` |
| `admin_hr_employee_cost_planning` | `20261231184500_hr_employee_cost_planning.sql` |
| `admin_hr_employee_obligations` | `20261231180000_hr_employee_obligations.sql` |
| `admin_hr_end_housing_occupancy` | `20261231183000_hr_housing.sql` |
| `admin_hr_end_weekly_rest_substitution` | `20261231282000_hr_weekly_rest_substitution_notice.sql` |
| `admin_hr_housing_branches` | `20261231183000_hr_housing.sql` |
| `admin_hr_housing_overview` | `20261231183000_hr_housing.sql` |
| `admin_hr_housing_staff` | `20261231183000_hr_housing.sql` |
| `admin_hr_issue_overtime_assignment` | `20270101153000_hr_overtime_assignment_orders.sql` |
| `admin_hr_mark_staff_alert_read` | `20261231281000_hr_weekly_rest_alert_inbox.sql` |
| `admin_hr_obligation_dashboard` | `20261231270000_hr_obligation_dashboard_due_summary.sql` |
| `admin_hr_obligation_staff` | `20261231180000_hr_employee_obligations.sql` |
| `admin_hr_overtime_annual_usage` | `20270101143000_hr_overtime_self_service_consent.sql` |
| `admin_hr_overtime_assignments` | `20270101154000_hr_overtime_adjustment_assignment_link.sql` |
| `admin_hr_overtime_basis` | `20261231192000_hr_saudi_overtime_basis.sql` |
| `admin_hr_overtime_consent_documents` | `20270101142000_hr_overtime_worker_consent.sql` |
| `admin_hr_payroll_attendance_hours` | `20270101140000_hr_payroll_attendance_review.sql` |
| `admin_hr_payroll_attendance_review_status` | `20270101140000_hr_payroll_attendance_review.sql` |
| `admin_hr_payroll_export` | `20261231173000_hr_payroll_export.sql` |
| `admin_hr_record_article106_evidence` | `20261231284000_hr_article106_exception_evidence.sql` |
| `admin_hr_record_article91_notice` | `20261231280000_hr_article91_notice_delivery_evidence.sql` |
| `admin_hr_record_damage_court_judgment` | `20261231205000_hr_article91_court_refunds.sql` |
| `admin_hr_record_damage_refund_payment` | `20261231205000_hr_article91_court_refunds.sql` |
| `admin_hr_record_payroll_attendance_review` | `20270101140000_hr_payroll_attendance_review.sql` |
| `admin_hr_record_weekly_rest_accumulation_approval` | `20261231283000_hr_article105_rest_accumulation_approval.sql` |
| `admin_hr_record_weekly_rest_substitution` | `20261231282000_hr_weekly_rest_substitution_notice.sql` |
| `admin_hr_refund_payment_documents` | `20261231205000_hr_article91_court_refunds.sql` |
| `admin_hr_review_damage_deduction_appeal` | `20261231204000_hr_worker_damage_appeals.sql` |
| `admin_hr_review_discrepancy_article91` | `20261231203000_hr_article91_damage_liability_evidence.sql` |
| `admin_hr_review_weekly_rest` | `20261231210900_hr_weekly_rest_review_acknowledgement.sql` |
| `admin_hr_save_article99_employee_work_hour_policy` | `20270101151000_hr_article99_employee_work_hour_categories.sql` |
| `admin_hr_save_employee_obligation` | `20261231180000_hr_employee_obligations.sql` |
| `admin_hr_save_housing_site` | `20261231183000_hr_housing.sql` |
| `admin_hr_save_schedule_with_ramadan_limit` | `20261231194000_hr_ramadan_schedule_limits.sql` |
| `admin_hr_save_schedule_work_hour_policy` | `20270101110000_hr_standard_schedule_hours.sql` |
| `admin_hr_schedule_work_hour_policy` | `20270101110000_hr_standard_schedule_hours.sql` |
| `admin_hr_staff_alerts` | `20261231281000_hr_weekly_rest_alert_inbox.sql` |
| `admin_hr_weekly_rest_accumulation_approvals` | `20261231283000_hr_article105_rest_accumulation_approval.sql` |
| `admin_hr_weekly_rest_dashboard` | `20261231210900_hr_weekly_rest_review_acknowledgement.sql` |
| `admin_hr_weekly_rest_substitutions` | `20261231282000_hr_weekly_rest_substitution_notice.sql` |
| `admin_hr_weekly_rest_violations` | `20261231210900_hr_weekly_rest_review_acknowledgement.sql` |
| `admin_hr_wps_employee_profile` | `20261231193000_hr_wps_private_payment_profiles.sql` |
| `admin_hr_wps_establishment_profile` | `20261231193000_hr_wps_private_payment_profiles.sql` |
| `admin_hr_wps_generate_file` | `20261231210200_hr_wps_standard_file_export.sql` |
| `admin_hr_wps_readiness` | `20261231210200_hr_wps_standard_file_export.sql` |
| `admin_hr_wps_save_employee_profile` | `20261231193000_hr_wps_private_payment_profiles.sql` |
| `admin_hr_wps_save_establishment` | `20261231193000_hr_wps_private_payment_profiles.sql` |
| `hr_accept_overtime_above_720` | `20270101143000_hr_overtime_self_service_consent.sql` |
| `hr_acknowledge_my_article91_notice` | `20261231210100_hr_article91_worker_notice_acknowledgement.sql` |
| `hr_acknowledge_overtime_assignment` | `20270101153000_hr_overtime_assignment_orders.sql` |
| `hr_appeal_my_damage_deduction` | `20261231204000_hr_worker_damage_appeals.sql` |
| `hr_my_article91_notices` | `20261231280000_hr_article91_notice_delivery_evidence.sql` |
| `hr_my_damage_court_refunds` | `20261231205000_hr_article91_court_refunds.sql` |
| `hr_my_damage_deductions` | `20261231204000_hr_worker_damage_appeals.sql` |
| `hr_my_overtime_assignments` | `20270101153000_hr_overtime_assignment_orders.sql` |
| `hr_my_overtime_consent` | `20270101143000_hr_overtime_self_service_consent.sql` |
| `hr_revoke_overtime_above_720_consent` | `20270101143000_hr_overtime_self_service_consent.sql` |
| `hr_withdraw_my_damage_appeal` | `20261231204000_hr_worker_damage_appeals.sql` |

## Body differences

The ten current normalized-body differences are `admin_hr_apply_leave_accrual`, `admin_hr_attendance`, `admin_hr_dashboard`, `admin_hr_generate_payroll`, `admin_hr_reference`, `admin_hr_schedules`, `hr_break_end`, `hr_break_start`, `hr_clock_out`, and `hr_my_attendance`. Nine map to unledgered local migrations; the new `admin_hr_reference` difference intentionally scopes department names to caller-visible staff. The `admin_hr_generate_payroll` source migration is ledgered and has a covered semantic difference in candidate selection; its existing workflow SQL asserts that the extra candidate produces no statement. Review effective SQL semantics before classifying a normalized text difference as a behavior defect.

The employee nested-metadata scope is resolved locally in `20261221150000_hr_employee_branch_metadata_scope.sql`: directory metadata is filtered through `identity.can_manage_branch`, while an employee retains all of their own metadata and sees non-self metadata only in managed branches. The dedicated contract covers a shared employee, an out-of-scope employee, all-branch management and self-service. This does not replace live identity/branch tests.

Migration 313 currently matches its live attendance function bodies, comments/side effects and authenticated-only ACLs. Migration 314 matches its live payroll-preview body, exact contract comment and authenticated-only ACL. Both migrations are still unledgered, so do not hand-insert either ledger version.

## Interpretation and release boundary

Missing functions include employee obligations, cost planning, housing, WPS, weekly-rest/alert, overtime and several Article 91/99/105/106 paths. Those local pages cannot obtain their required data on this target. The latest assignment stage has passing isolated PGlite and Flutter tests; the five assignment/finance RPCs remain absent remotely by explicit catalog check.

This inventory checks function names, signatures, ownership, security-definer status, ACL metadata and normalized bodies. It does not prove authenticated users' actual branch assignments, application result-shape compatibility beyond SQL types, external Labor Office notice delivery, processed WPS/Mudad/bank settlement, or employee eligibility/legal application. No production migration, grant change or ledger repair was made. Reconcile the dependency chain and obtain the required scoped authorization before any deployment.
