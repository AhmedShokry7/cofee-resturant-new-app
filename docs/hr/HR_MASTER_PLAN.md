# HRMS Master Plan

**Baseline date:** 2026-12-21  
**Status:** In progress. This is an implementation record, not an enterprise readiness claim.

## Scope and invariants

- Admin application: `app/admin_app`; HR backend: `supabase/`.
- Preserve all 12 existing destinations in the HR navigation section. The exact baseline is in [HR_PAGE_INVENTORY.md](HR_PAGE_INVENTORY.md).
- No route or navigation destination is added or removed. Internal tabs, dialogs and panels can be added within these pages.
- Keep the existing identity and permission system as the authority. Never expose privileged credentials in Flutter.
- Treat the configured Supabase project as production. Local migrations and isolated SQL tests only until the target, ledger and recovery evidence are checked.
- Do not encode statutory rules until their jurisdiction, effective date, applicability and official source are recorded.

## Execution phases

1. **Baseline and map (active):** preserve the worktree, inventory pages, map UI to state/repository/RPC/backend, identify current tests and migration contracts.
2. **Integrity and access:** audit RPC authorization, branch scope, sensitive employee fields, audit history, transactional money movement and maker-checker controls. Prepare forward-only migrations only after isolated verification.
3. **Lifecycle workflows:** close the highest priority gaps in employment history, attendance, schedules, leave, compensation, payroll, finance and offboarding inside existing pages.
4. **Operational UX:** connect backed metrics to filtered records, improve existing workflows, keep Arabic RTL and English LTR, themes, keyboard access and responsive behavior.
5. **Independent verification:** synthetic database scenarios, targeted HR tests, broader Admin regression, analyzer, build and visual checks. Document exact commands and results.
6. **Acceptance:** classify every requirement in the final report; keep blockers explicit and do not claim completion while a critical gate is unverified.

## Current evidence

- Baseline count: **12** HR navigation destinations, each represented once in `hrDestinations`.
- Main feature source exists for employee files, attendance, schedules, leave, compensation, payroll, finance, offboarding, dashboard, self-service and settings. Staff and role administration share the HR navigation section.
- Core HR tables and RPCs are in migrations `212_hr_workforce.sql`, `240_hr_leave_attendance.sql`, `241_hr_offboarding.sql`, and `242_hr_payroll_workflow.sql`; later migrations extend attendance, schedules, payroll and finance.
- A pre-existing uncommitted change is present in `hr_attendance_page.dart`. It is preserved and has not been edited as part of this baseline.
- The targeted HR/staff Flutter run passed 59 tests across 16 files, and the sidebar inventory test passed 8 tests. SQL regression execution remains blocked and is recorded in `HR_TEST_MATRIX.md`.
- No production migration or deployment was performed.

## Known gaps from source inspection

- Employment records currently hold one current row per staff member; the schema does not yet provide a general effective-dated employment history.
- Leave types and balances support configured values, but accrual, carryover, expiry and a workday/holiday calendar are not yet demonstrated.
- Compensation is effective-dated and overlap-checked, but approval/history behavior needs end-to-end verification.
- Payroll has separate calculate, approve, pay and close permissions and stored numeric snapshots. Two statement defects were found in the current generator (addition omission and deduction claim validation) and have a local forward-only correction with SQL coverage pending isolated execution. Statutory deductions, maker-checker separation, idempotent retry and reversal behavior still need independent verification.
- Offboarding has a checklist and separate access suspension. Final settlement is a documented human sign-off; a policy-backed settlement calculation is not present in the inspected schema.
- Secure employee document storage, version history and expiry reminders have not been demonstrated.
- Dashboard metrics are database-backed and their current definitions are recorded in `HR_BUSINESS_RULES.md`. Metric taps currently open detail dialogs; links to filtered source records, trend coverage and missing contract/document/absence alerts remain gaps.

## Completion rule

Use the acceptance matrix in [HR_FINAL_ACCEPTANCE_REPORT.md](HR_FINAL_ACCEPTANCE_REPORT.md). A feature is not marked PASS from UI presence or a mock test alone. Record the observed artifact or exact test for each PASS.
