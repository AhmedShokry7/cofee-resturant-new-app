# HR Database Audit

## Current connected reconciliation — 2026-12-22

The connected project `webzzasosevzymftgszn` is Production and was inspected
read-only. Its ledger has **532 rows**, including **2 unnamed records**; the
latest isolated replay applied **591 migrations**. The captured structural fixture retains
all **28 remote HR tables** and nine remote-only HR tables. Applying **32 of
33** absent local HR version IDs yields **36 HR tables, all with RLS**, and
keeps all eight local-only tables. Local ID `314` is not a deployment
candidate because its behavior is already present in the captured Production
payroll preview under a different remote version. The exact local repository
RPC contract passes **22/22** on this fixture, while the live catalog has **0
of those 22 names**. This fixture is not a Production-ledger upgrade and does
not include real Auth identities or Storage objects. No remote write occurred.

The unmatched history remains **33 absent local HR version IDs**, **27
remote-only names without local source**, and **four same-name version
mismatches**. Source was not found in reachable Git history after fetching
`origin`. Do not create a synthetic migration history to close this gap. The
latest clean replay applied **591/591 migrations**; **97/98 SQL test files
passed**, including all **19 HR SQL suites**. One unrelated Admin AI capacity
test failed in the full run and passed in a focused rerun. The shared
multi-session harness had **0 failures** and the dedicated HR concurrency
runner passed **5/5**. Production remains NO-GO until migration
sources, a tested recovery path and required authorization are available.

## Current schema footprint

The `hr` schema is intended to remain unexposed through PostgREST. Migration `212_hr_workforce.sql` revokes direct schema/table access and exposes security-definer RPCs in `public` with empty search paths. Principal tables include:

- `settings`, `employment_records`;
- `work_schedules`, `attendance_sessions`, `attendance_corrections`;
- `leave_types`, `leave_balances`, `leave_requests`;
- `compensations`;
- `payroll_runs`, `payroll_statements`, `payroll_line_items`;
- `salary_advances`, `adjustments`, `cashier_discrepancies`;
- `offboarding_cases`, `offboarding_steps` from migration 241.
- `employee_documents` and its private Storage contract. The local migration
  `20261221200000_hr_private_employee_documents.sql` defines a 10 MiB
  `hr-employee-documents` bucket plus explicit version metadata. The connected
  Production project instead has a 20 MiB `hr-private-documents` bucket and a
  two-phase upload API over a different table shape. New local bridge
  migration `20261222110000_hr_employee_documents_deployed_contract_bridge.sql`
  reconciles the deployed bucket/RPC shape against the existing isolated HR
  schema while keeping the prior migration unchanged. It was exercised through
  the Production-shaped fixture and clean replay only; it has not been applied
  remotely or proven with a real Storage HTTP transfer.

## Existing integrity controls observed in source

- Foreign keys to staff, branch and related HR records use restrictive deletion in key historical records.
- Checks constrain date windows, status values, non-negative numeric amounts and payroll statement arithmetic.
- Partial unique indexes limit open attendance and pending corrections; unique period and staff/run constraints prevent duplicate payroll records.
- Triggers check schedule, compensation and leave overlaps, protect payroll statement mutation and constrain run status transitions.
- RPCs use permission checks, staff/branch access helpers and identity audit events.
- Monetary fields use PostgreSQL numeric types; server functions calculate totals and store snapshots.

These source-level observations do not prove the effective hosted schema. The migration ledger, grants, RLS and actual deployed function definitions still require read-only reconciliation.

## Findings / unresolved checks

1. `employment_records` is one row per staff member, not a general effective-dated employment history; preserving promotion/transfer/contract history is unresolved.
2. `leave_balances` stores entitlement and used amount, but a complete accrual/carryover/expiry ledger was not found.
3. A compensation overlap trigger exists. A two-session local test proves a
   concurrent same-date insert leaves one effective version, rejects the
   competing insert, and closes the prior version without overlap.
4. Payroll workflows are spread across migrations 212, 240, 242 and follow-up migrations. Review the final definition in ledger order, including locking, retry idempotency, corrections, closed periods and history snapshots.
5. Offboarding final settlement is a note/sign-off workflow. No verified legal calculator is present.
6. The original isolated migration contract used a private 10 MiB bucket;
   the forward bridge keeps legacy paths, creates the deployed-style private
   20 MiB bucket for new uploads and adds scoped reserve/complete/cancel RPCs.
   Local SQL verifies upload reservations, stored type/size, version ordering,
   role scope and audit events. The Admin client follows the connected RPC
   response, accepts its direct JSON-array list, preserves `ready`, and does
   not infer version numbers the API omits. Actual Storage bytes and signed
   URL access remain unverified; malware scanning and an approved retention
   schedule are not configured.
7. Branch filtering and permission-gated JSON need tests against every nested object, not just top-level rows. The directory and employee-file branch/role aggregates were confirmed to reveal affiliations outside the caller's branch scope. Forward-only migration `20261221150000_hr_employee_branch_metadata_scope.sql` now limits non-self nested metadata to branches the caller manages while retaining complete self affiliations; the regression passed on an isolated clone.
8. Nineteen HR SQL contract files pass on the isolated PostgreSQL 17.12 clone
   and roll back their fixtures. Four two-session cases cover same-period
   generation, cross-period salary-advance claims, compensation-date and
   attendance-correction concurrency. Hosted schema verification remains open.

## Confirmed payroll defect and local correction

The final generator definition in migration 242 has two concrete statement integrity defects. First, it validates a candidate deduction after adding it to `v_other_deductions`, then adds `v_adj.amount` a second time in the limit expression. If suspended, `continue` leaves the amount in the total even though the adjustment remains unclaimed and receives no line item. Second, approved additions are included in the run-level gross total but excluded from employee statement gross/net, which can violate the statement arithmetic constraint and prevent payroll generation when an addition is present.

Forward-only migration `20261221101500_fix_hr_payroll_adjustment_claims.sql` totals eligible additions before evaluating deductions, includes additions in statement gross/net, evaluates deduction candidates before mutating totals, records accepted deductions once, and reduces the cashier-specific cap only after acceptance. It is a local preparation only; it has not been applied or tested against production. A rollback-contained payroll regression was added to `supabase/tests/hr_payroll_workflow_test.sql` for a bonus, an accepted deduction and an oversized suspended deduction.

An exact source comparison confirmed that the generator correction matches migration 242 outside the listed payroll composition and adjustment-claim edits. Further review found that `admin_hr_preview_payroll` reported approved additions but omitted them from `net_preview`; migration `20261221140000_hr_payroll_preview_additions_net.sql` adds approved additions to projected net while retaining migration 314's missing-employment behavior. The SQL test reproduced the old 1500 result against a 1700 expected net before the fix and passed after it.

Migrations `20261221133620_hr_payroll_claim_concurrency.sql` and
`20261221170000_hr_payroll_advance_claim_serialization.sql` serialize
same-period generation, then lock and recheck shared adjustment/advance rows.
The two-session runner confirms that same-period calls share one run and one
statement, concurrent periods claim a shared advance exactly once, and
same-date compensation writes retain one non-overlapping version. An
advance-approval race, external payment settlement and full reversal matrix
remain open.

## Safe next steps

- Reconcile the 28-table hosted contract against the isolated 27-table schema
  and migration ledger; the live project has no verified backup/restore drill.
- The current read-only catalog comparison is explicit: remote-only tables are
  `employee_assets`, `employee_contract_revisions`, `employee_contracts`,
  `document_retention_policies`, `notifications`, `notification_preferences`,
  `organization_assignments`, `organization_departments`, and
  `organization_positions`. Local-only tables are `employee_case_records`,
  `employee_document_events`, `employee_settlements`,
  `employment_change_history`, `leave_accrual_runs`, `leave_policy_versions`,
  `payroll_proration_policy_versions`, and `settlement_policy_versions`.
- Use synthetic fixtures in a local/isolated database to test constraints and RPC denials.
- Add a two-session advance-approval race and extend reconciliation/reversal
  checks; the generation, cross-period claim and compensation overlap races
  now have local evidence.
- Use new forward-only migrations only; never rewrite an applied migration.
- Preserve backups, original correction values and audit actors in all future amendment flows.
- Do not use production as a test database when recovery is not verified.

## Latest isolated authorization counts

The isolated clone reports RLS enabled on 27/27 HR tables, no anon-executable
`admin_hr_*` wrapper, no direct authenticated/anon table grants, and only the
explicitly approved Storage helper executable by authenticated. A focused
privilege audit found and corrected inherited `PUBLIC EXECUTE` on the
schedule-template read RPC; `20261222120000_hr_schedule_templates_rpc_grants.sql`
now revokes public/anon execution from all three schedule-template RPCs and
grants `authenticated`. Its SQL contract proves an actual call as `anon` is
denied. The document bridge
keeps the old 10 MiB bucket/path contract for legacy rows and uses the deployed
20 MiB bucket for new uploads. The connected project reports RLS on 28/28 HR
tables, 116 `public` functions whose names begin `admin_hr_` or `hr_`, and that
20 MiB bucket. Of those, 91 `admin_hr_*` overloads are `SECURITY DEFINER`, have
an empty `search_path`, are executable by `authenticated`, and are not
executable by `anon`. These catalog checks and local simulated claims do not
prove real role-token or Storage HTTP behavior.

A read-only connected-catalog query found all **22** HR repository RPC names
absent remotely, including `public.hr_my_requests()` and both missing-
attendance branch RPCs. No migration was applied to Production. The local
self-service RPC was tested only against isolated PostgreSQL and then removed
from the existing clone without changing its migration ledger.

The prior captured-hosted-ACL replay applied 584/584 files in its earlier
snapshot. It is superseded by the latest fresh PostgreSQL 17.12 replay, which
applied 588/588 migrations, passed schema assertions and 96/96 SQL contracts
(including all 19 HR SQL suites), and passed the multi-session harness with 0
failures. Without the captured ACL fixture, replay stops at
`20261208115335_notification_error_redaction_forward.sql` because its
notification RPC grants differ from the captured definitions. The working
isolated clone has a 502-row migration ledger. A direct local self-service
migration was applied for behavior testing, then its function and indexes were
removed without changing the ledger. This does not establish an upgrade path
from the connected 531-row Production ledger. The latest isolated replay log is
`.tmp/hrms-final-586-replay-20261222/replay-report.txt`.

## Latest self-service branch contract (local only)

Forward migration `20261222140000_hr_self_service_missing_attendance_branch.sql`
adds a self-scoped `hr_my_attendance_branches()` read RPC and a
`hr_request_missing_attendance(p_branch_id, p_clock_in, p_clock_out,
p_reason)` request RPC. The request RPC derives the employee from the
authenticated session, requires the selected branch to be assigned to that
employee, validates the requested times and reason, and records a pending
correction with an audit event. The test verifies exact branch-list scope,
successful explicit branch selection, denial for another employee's branch,
anonymous denial, and the function ACL. Migration
`20261222160000_hr_self_service_active_attendance_branch.sql` also filters
inactive branches and denies them on submission. Local `identity.staff_roles`
has no effective-date columns. Production's separate
`hr.organization_assignments` table has `effective_from` / `effective_to`, but
their use as an authorization source is not established. Production still has
the older no-branch signature; the client change is not deployable there until
the remote migration gate is satisfied.

The current two-session HR harness passed **5/5** cases, including concurrent
identical missing-attendance requests. It verified exactly one pending request
and zero synthetic residue after teardown. New document uploads now pass
`cacheControl: '0'`; the repository test verifies that request, while live
Storage/CDN expiry and existing object metadata remain unverified.
