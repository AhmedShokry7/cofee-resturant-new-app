# HR Database Audit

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
  schema while keeping the prior migration unchanged. It has not been applied
  remotely or validated against a remote-shaped fixture.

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
8. Sixteen HR SQL contract files pass on the isolated PostgreSQL 17.12 clone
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

- Reconcile the 28-table hosted contract against the isolated 26-table schema
  and migration ledger; the live project has no verified backup/restore drill.
- Use synthetic fixtures in a local/isolated database to test constraints and RPC denials.
- Add a two-session advance-approval race and extend reconciliation/reversal
  checks; the generation, cross-period claim and compensation overlap races
  now have local evidence.
- Use new forward-only migrations only; never rewrite an applied migration.
- Preserve backups, original correction values and audit actors in all future amendment flows.
- Do not use production as a test database when recovery is not verified.

## Latest isolated authorization counts

The isolated clone reports RLS enabled on 26/26 HR tables, no anon-executable
`admin_hr_*` wrapper, no direct authenticated/anon table grants, and only the
explicitly approved Storage helper executable by authenticated. Its bridge
keeps the old 10 MiB bucket/path contract for legacy rows and uses the deployed
20 MiB bucket for new uploads. The connected project reports RLS on 28/28 HR
tables, 116 authenticated-only HR RPC overloads and that 20 MiB bucket. Those
catalog checks and local simulated claims do not prove real role-token or
Storage HTTP behavior.
