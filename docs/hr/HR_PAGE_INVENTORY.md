# HR Page Inventory

**Baseline:** 2026-12-21, before HRMS implementation changes  
**Count:** **12 existing navigation destinations** in `hrDestinations`  
**Route model:** internal `AdminShell` destination IDs; no separate named URL route was found for these pages. `AdminShell` switches on each ID.

| # | Destination ID | Page entry point | Navigation permission rule | Current responsibility |
|---:|---|---|---|---|
| 1 | `staff` | `features/staff/presentation/pages/staff_page.dart` | `admin.staff.read`; employee file read/write are additionally gated by `hr.employee.read` / `hr.employee.write` | Staff identity, branch roles and embedded HR employee file |
| 2 | `roles` | `features/roles/presentation/pages/role_page.dart` | `admin.role.read` | Roles and permission assignment |
| 3 | `hrDashboard` | `features/hr/dashboard/hr_dashboard_page.dart` | `hr.employee.read` or one of `hr.employee.write`, `hr.settings.manage`, `hr.attendance.read/manage`, `hr.schedule.read/manage`, `hr.leave.review`, `hr.compensation.manage`, `hr.payroll.read`, `hr.finance.adjust` | Permission-aware workforce, attendance, pending work and finance summary |
| 4 | `hrSelfService` | `features/hr/self_service/presentation/hr_self_service_page.dart` | No destination-level permission field; page is constructed for the authenticated session staff ID. Backend self-service RPCs remain the data boundary. | Own clock actions, attendance, schedules, leave requests, unified request history, and maker-checker correction or missing-attendance submissions; missing-attendance form offers only assigned branches in the local forward contract |
| 5 | `hrAttendance` | `features/hr/attendance/presentation/hr_attendance_page.dart` | `hr.attendance.read` or `hr.attendance.manage` | Attendance sessions, filters, manual record requests and correction review |
| 6 | `hrSchedules` | `features/hr/schedules/presentation/hr_schedules_page.dart` | `hr.schedule.read` or `hr.schedule.manage` | Shift schedules, recurring assignment and templates |
| 7 | `hrLeave` | `features/hr/leave/presentation/pages/hr_leave_page.dart` | `hr.leave.review` or `hr.employee.read` | Leave requests, review, balance adjustment and leave types |
| 8 | `hrPayroll` | `features/hr/payroll/presentation/hr_payroll_page.dart` | `hr.payroll.read` | Payroll periods, preview, run review and workflow actions gated separately in the page/shell |
| 9 | `hrOffboarding` | `features/hr/offboarding/presentation/hr_offboarding_page.dart` | `hr.employee.read` | Offboarding cases and checklist |
| 10 | `hrFinance` | `features/hr/finance/presentation/pages/hr_finance_page.dart` | `hr.finance.adjust` | Advances, adjustments and cashier discrepancy review |
| 11 | `hrCompensation` | `features/hr/compensation/presentation/hr_compensation_page.dart` | Both `hr.employee.read` and `hr.compensation.manage` | Employee compensation and history |
| 12 | `hrSettings` | `features/hr/settings/hr_settings_page.dart` | `hr.settings.manage` | Current HR settings and leave type policy controls |

The `staff` and `roles` destinations are included because `hrDestinations` places them in `S.sectionHr`; they remain shared identity administration responsibilities. Ten remaining entries are HR-prefixed or HR self-service destinations.

## Preservation checks

- `hrDestinations` contains 12 `AdminDestination` entries and is spread once in `adminDestinations`.
- Each ID above has one `AdminShell` case or an explicit staff/roles case.
- `admin_sidebar_test.dart` now asserts the complete ordered list of 12 IDs; the test passed in the observed 8-test sidebar run.
- Final acceptance must compare this exact table against the live destination list and verify no ID duplication or route compatibility loss.
