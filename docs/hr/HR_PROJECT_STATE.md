# HR Project State

**As of:** 2026-12-21  
**Status:** Active audit and implementation; not enterprise-ready.

## Baseline

- Exactly 12 destinations are in the current HR navigation section. Baseline IDs and gates: [HR_PAGE_INVENTORY.md](HR_PAGE_INVENTORY.md).
- UI/state/repository/RPC/database map: [HR_ARCHITECTURE.md](HR_ARCHITECTURE.md).
- Core HR schema is in migrations 212, 240, 241 and 242 with later extensions.
- Existing worktree contains many unrelated edits and generated artifacts. The HR attendance page also has a pre-existing uncommitted diff. No unrelated changes have been reset or modified.
- No production database operation or deployment occurred for this task.

## Work completed in this session

- Read project resume, project state and backlog before beginning.
- Read root/Admin engineering instructions and HR-related source inventory.
- Captured the 12-destination page baseline before HR implementation edits.
- Began mapping UI → Cubit → repository → RPC → authorization → database.
- Focused HR/Admin staff tests passed 59/59 across 16 files; the Admin sidebar test passed 8/8 after adding an exact, ordered 12-ID inventory guard. Results are recorded in [HR_TEST_MATRIX.md](HR_TEST_MATRIX.md).
- Found two payroll statement defects: suspended deductions affect totals without being claimed, and approved additions are omitted from statement gross/net. Prepared a forward-only correction and a rollback-contained regression covering both. An exact source comparison confirms the function differs from migration 242 only in addition totals, statement gross/net and the adjustment claim loop.
- Found a payroll preview defect: approved additions appeared in `additions_total` but were missing from `net_preview`. A forward-only preview migration was added and the test reproduced the 200-unit mismatch before the fix and passed after it.
- Found an employee branch metadata scope gap: a branch 2 HR reader who shared an employee could see that employee's branch 1 name and role. A forward-only migration now scopes non-self nested metadata to branches the caller manages; self-service retains all own affiliations.
- Added serial coverage for an advance already claimed by a different approved payroll run. The recalculated next-period run does not claim the same unsettled installment twice.
- Added a forward-only private employee document lifecycle inside the existing
  `staff` dialog: PDF/JPEG/PNG uploads, private Storage, scoped access, retained
  versions, archive state, metadata/source/expiry, and upload/view/archive
  events. The local Storage SQL contract verifies branch isolation and blocks
  deletion of registered versions.
- Added a formula-safe bilingual payroll statement CSV export inside payroll
  run detail; export rows come only from the already permission-scoped detail
  RPC result.
- Added true two-session evidence for same-period payroll generation, shared
  salary-advance claims across periods, and compensation effective-date
  overlap. The worker/preview regression compares mid-period hire, termination,
  and compensation-change statement amounts.
- Added a policy-table RLS and restricted branch-manager contract. Payroll
  proration is sourced/versioned/maker-checker and stays inactive until an
  authorized independent checker approves it.
- Created the HR audit, design and acceptance record set. Documentation is a baseline, not a substitute for implementation.

## Current blockers and risks

- Production restore/recovery is not verified in existing project notes; migrations must not be applied there.
- Legal applicability and company policy decisions are required for statutory deductions, leave treatment, overtime, notices and settlement.
- End-of-service calculation, effective-dated employment/contract history,
  leave accrual/carryover, performance/disciplinary records, overtime policy,
  alert routing and complete HR reporting remain incomplete. Actual Storage
  byte transfer through a running Supabase service and an approved retention
  schedule also remain unverified.
- Clean-stack migration replay is blocked because Docker is not installed;
  local forward migrations and rollback-contained SQL contracts ran against
  the isolated PostgreSQL 17.12 clone. Hosted migration state remains
  unverified.
- All nine SQL files in the HR database contract inventory passed against the
  isolated PostgreSQL 17.12 clone. This includes `hr_workforce_test.sql` and
  `hr_payroll_workflow_test.sql` and `hr_employee_documents_test.sql`; fixtures
  rolled back and the workflow result included `adjustment_claim_guard = true`.
  Local checks show 20/20 HR tables with RLS enabled, 0 anon-executable
  `admin_hr_*` RPCs, and 3 scoped HR Storage policies. The branch metadata
  disclosure and preview net mismatch were reproduced before their fixes.
  No production database was used.
- The final full Admin suite passed 2,118 tests, skipped 0 and failed 0 in
  199.6 seconds. `flutter analyze --no-pub` passed with no issues in 9.0
  seconds. The Admin web build after the latest HR changes is running; prior
  Admin web build evidence predates the document and export UI. Mobile and
  desktop builds are not part of this pass.

## Next task

After the current Admin web build, continue the next independent implementation
gaps inside existing destinations: effective-dated employment/contract history,
versioned leave accrual/carryover/holiday rules, performance and disciplinary
records, and an approved-source final settlement workflow. Review all 12 page
states and UX, complete remaining cross-module/report/alert gaps, and rerun the
full affected suites. Keep this work NO-GO until clean-install migration
replay, actual Storage integration, legal/company approval, and production
recovery evidence are available. Preserve the exact 12 IDs/order.
