# HR Test Matrix

## Existing test files

| Area | Existing coverage files | Status |
|---|---|---|
| Employee file and employment | `hr_employee_cubit_test.dart`, `hr_employee_repository_test.dart`, `staff_page_layout_test.dart`, `staff_profile_edit_test.dart`, `hr_employee_documents_cubit_test.dart`, `hr_employee_documents_panel_test.dart`, `hr_employee_document_file_validator_test.dart` | PASS targeted tests; document SQL scope/version/audit contract passes |
| Dashboard | `hr_dashboard_cubit_test.dart` | PASS in targeted run |
| Attendance | `hr_attendance_cubit_test.dart` | PASS in targeted run |
| Leave | `hr_leave_page_test.dart` | PASS in targeted run |
| Schedules | `hr_schedules_page_test.dart` | PASS in targeted run |
| Compensation | `hr_compensation_cubit_concurrency_test.dart`, `hr_compensation_page_test.dart` | PASS in targeted run |
| Payroll | `hr_payroll_page_test.dart`, `hr_payroll_csv_test.dart` | PASS targeted tests; SQL workflow and two-session contracts pass |
| Finance | `hr_finance_page_test.dart` | PASS in targeted run |
| Offboarding | `hr_offboarding_page_test.dart` | PASS in targeted run |
| Self-service | `hr_self_service_page_test.dart` | PASS in targeted run |
| Settings | `hr_settings_cubit_test.dart`, `hr_settings_page_test.dart` | PASS in targeted run |
| HR navigation preservation | `admin_sidebar_test.dart` | PASS: exact 12-ID list assertion |
| Database security and integrity | Nine HR SQL contracts including `hr_employee_documents_test.sql` | PASS 9/9 on isolated PostgreSQL 17.12 clone; payroll/compensation two-session tests pass; hosted state remains unverified |

## Observed runs

- `flutter test test/hr_attendance_cubit_test.dart test/hr_compensation_cubit_concurrency_test.dart test/hr_compensation_page_test.dart test/hr_dashboard_cubit_test.dart test/hr_employee_cubit_test.dart test/hr_employee_repository_test.dart test/hr_finance_page_test.dart test/hr_leave_page_test.dart test/hr_offboarding_page_test.dart test/hr_payroll_page_test.dart test/hr_schedules_page_test.dart test/hr_self_service_page_test.dart test/hr_settings_cubit_test.dart test/hr_settings_page_test.dart test/staff_page_layout_test.dart test/staff_profile_edit_test.dart`: **PASS, 59 tests across 16 files**.
- `flutter test test/admin_sidebar_test.dart`: **PASS, 8 tests**, including the exact ordered 12-ID inventory assertion.
- Targeted employee document/settings group: **PASS, 13 tests**. Targeted payroll CSV/page group: **PASS, 6 tests**.
- `flutter analyze --no-pub` in `app/admin_app`: **PASS, no issues**, 9.0 seconds after the latest HR UI changes.
- Full `app/admin_app` `flutter test --no-pub --reporter json`: **PASS, 2,118 passed, 0 skipped, 0 failed**, exit code 0, 199.6 seconds. A prior compact run performed while source edits were still in flight showed 3 failures; the frozen-source JSON rerun had zero failure events.
- Latest Admin web build: pending.
- All nine SQL files: **PASS 9/9**, run with psql against the separate isolated PostgreSQL 17.12 clone. Every test uses rollback-contained fixtures; no remote database was used.
- `hr_workforce_test.sql` now asserts a branch 2 reader sees no branch 1 branch/role metadata in a shared employee's directory or file, while the employee's own file retains both affiliations. This assertion failed before `20261221150000_hr_employee_branch_metadata_scope.sql` and passed after it.
- `hr_payroll_workflow_test.sql` verifies statement gross/additions/deductions/net of `6700/200/5000/1700`, exactly one line for each accepted 5000 deduction and 200 bonus, and no claim or statement line for the oversized 7000 deduction. It also reproduces the preview net mismatch before `20261221140000_hr_payroll_preview_additions_net.sql`, then passes after the fix.
- `hr_workforce_test.sql` verifies an advance installment held by an approved September run is not included again in October. `hr_payroll_concurrency_test.ps1` separately passes actual two-session same-period generation (one run/statement, calc sequence 2), cross-period shared advance claims (exact count 1), and same-date compensation effective versions (one record, no overlap).

## Required independent scenarios

- Synthetic branch-scoped employees; unauthorized and cross-branch reads/writes.
- Employee file field minimization for compensation, payroll, bank, identity and medical data.
- Attendance duplicate punches, overnight spans, missing punches, correction history and concurrent update.
- Schedule overlap, leave conflict, rest-period and branch coverage.
- Leave working days, balance, accrual, carryover, holiday and partial-day behavior.
- Compensation boundary dates, overlap race, approval and historical payroll snapshot.
- Payroll decimal scenarios, serial duplicate prevention, concurrent generation/advance approval, approval/pay separation, close lock and correction/reversal.
- Finance duplicate installment/deduction prevention and cashier discrepancy review.
- Offboarding checklist, final settlement evidence, termination history and access suspension idempotency.
- English LTR, Arabic RTL, light/dark, compact and wide viewport, keyboard focus, enlarged text and accessibility.

## Result recording

Record exact command, environment, elapsed time, pass/fail/skip totals and test names in this file. A UI mock test does not verify live RPC authorization or database transaction behavior. Never weaken a test or overwrite an unexplained golden to get a pass.
