# HR Page Inventory

**Baseline:** 2026-12-21, before HRMS implementation changes  
**Original baseline:** **12 navigation destinations** in `hrDestinations`
**Current count:** **16** (the original 12 plus obligations, employee cost planning, housing and talent/onboarding, each with separate read permissions)
**Route model:** internal `AdminShell` destination IDs; no separate named URL route was found for these pages. `AdminShell` switches on each ID.

| # | Destination ID | Page entry point | Navigation permission rule | Current responsibility |
|---:|---|---|---|---|
| 1 | `staff` | `features/staff/presentation/pages/staff_page.dart` | `admin.staff.read`; employee file read/write are additionally gated by `hr.employee.read` / `hr.employee.write` | Staff identity, branch roles and embedded HR employee file |
| 2 | `roles` | `features/roles/presentation/pages/role_page.dart` | `admin.role.read` | Roles and permission assignment |
| 3 | `hrDashboard` | `features/hr/dashboard/hr_dashboard_page.dart` | `hr.employee.read` or one of `hr.attendance.read/manage`, `hr.schedule.read/manage`, `hr.leave.review`, `hr.payroll.read`, `hr.finance.adjust`, `hr.obligation.read` | Permission-aware workforce, attendance, pending work and finance/obligation summary; each shortcut is backed by a section returned to that permission |
| 4 | `hrSelfService` | `features/hr/self_service/presentation/hr_self_service_page.dart` | No destination-level permission field; page is constructed for the authenticated session staff ID. Backend self-service RPCs remain the data boundary. | Own clock actions, attendance, schedules, leave and request history; correction/missing-attendance submissions; self-scoped overtime usage and explicit consent/revocation above the annual default; only assigned branches in the local missing-attendance form |
| 5 | `hrAttendance` | `features/hr/attendance/presentation/hr_attendance_page.dart` | `hr.attendance.read` or `hr.attendance.manage` | Attendance sessions, filters, manual record requests and correction review |
| 6 | `hrSchedules` | `features/hr/schedules/presentation/hr_schedules_page.dart` | `hr.schedule.read` or `hr.schedule.manage` | Shift schedules, recurring assignment and templates |
| 7 | `hrLeave` | `features/hr/leave/presentation/pages/hr_leave_page.dart` | `hr.leave.review` or `hr.employee.read` | Leave requests, review, balance adjustment and leave types |
| 8 | `hrPayroll` | `features/hr/payroll/presentation/hr_payroll_page.dart` | `hr.payroll.read` | Payroll periods, preview, run review and workflow actions gated separately in the page/shell |
| 9 | `hrOffboarding` | `features/hr/offboarding/presentation/hr_offboarding_page.dart` | `hr.employee.read` | Offboarding cases and checklist |
| 10 | `hrFinance` | `features/hr/finance/presentation/pages/hr_finance_page.dart` | `hr.finance.adjust` | Advances, adjustments and cashier discrepancy review |
| 11 | `hrCompensation` | `features/hr/compensation/presentation/hr_compensation_page.dart` | Both `hr.employee.read` and `hr.compensation.manage` | Employee compensation and history |
| 12 | `hrObligations` | `features/hr/obligations/hr_obligations_page.dart` | `hr.obligation.read`; writes separately require `hr.obligation.manage` | Iqama, work permit, insurance and other renewal dates/costs |
| 13 | `hrEmployeeCosts` | `features/hr/costs/hr_cost_page.dart` | `hr.cost.read` | Monthly planning estimate for salary, housing and upcoming renewals |
| 14 | `hrHousing` | `features/hr/housing/hr_housing_page.dart` | `hr.housing.read`; writes separately require `hr.housing.manage` | Housing sites, occupancy and employee assignment |
| 15 | `hrSettings` | `features/hr/settings/hr_settings_page.dart` | `hr.settings.manage`; the employee-specific Article 99 panel also requires `hr.employee.read` | Current HR settings, leave type policy controls and evidence-backed per-employee daily-hour review |
| 16 | `hrTalent` | `features/hr/talent/hr_talent_page.dart` | Any recruitment read/manage/approve, onboarding read/manage, or organization read/manage permission; action controls are separately gated | Requisitions, candidate stages and onboarding tasks; organization view is a placeholder pending source reconciliation |

The `staff` and `roles` destinations are included because `hrDestinations` places them in `S.sectionHr`; they remain shared identity administration responsibilities. Fourteen remaining entries are HR-prefixed or HR self-service destinations.

## Preservation checks

- `hrDestinations` contains 16 `AdminDestination` entries and is spread once in `adminDestinations`. The original 12 IDs remain present; the four additional workflows have independent permission gates.
- Each ID above has one `AdminShell` case or an explicit staff/roles case.
- `admin_sidebar_test.dart` asserts the complete ordered list of 15 current IDs, original ID preservation and dashboard summary permissions. `admin_shell_test.dart` verifies that obligation readers receive the obligation dashboard shortcut, while cost and housing readers open their allowed destination without an empty dashboard shortcut.
- Final acceptance must compare this exact table against the live destination list and verify no ID duplication or permission bypass.

