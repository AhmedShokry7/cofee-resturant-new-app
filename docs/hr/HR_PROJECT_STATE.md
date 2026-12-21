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
- Created the HR audit, design and acceptance record set. Documentation is a baseline, not a substitute for implementation.

## Current blockers and risks

- Production restore/recovery is not verified in existing project notes; migrations must not be applied there.
- Legal applicability and company policy decisions are required for statutory deductions, leave treatment, overtime, notices and settlement.
- End-of-service calculation, document lifecycle, policy versioning and leave accrual are not established in the inspected schema.
- Two-session concurrency behavior, remaining sensitive-field/storage scope, and actual deployed migration state remain to be independently verified.
- All eight SQL files in the HR database contract inventory passed against the
  isolated PostgreSQL 17.12 clone. This includes `hr_workforce_test.sql` and
  `hr_payroll_workflow_test.sql`; both payroll tests rolled back and the
  workflow result included `adjustment_claim_guard = true`. The branch metadata
  disclosure and preview net mismatch were both reproduced before their fixes.
  No production database was used.
- The full Admin suite passed 1,831 tests, skipped 5 and failed 0. `flutter analyze --no-pub` in `app/admin_app` passed with no issues in 18.0 seconds. Fresh Customer and Admin web builds passed in 141.5 and 160.5 seconds; mobile and desktop builds were not run.

## Next task

Continue auditing sensitive employee fields and document storage. Add true
two-session tests for payroll generation/advance approval and compensation
overlap. Continue leave balance and offboarding finalization while preserving
the exact page baseline. Update the HR and `docs/autonomous/` records after
each phase.
