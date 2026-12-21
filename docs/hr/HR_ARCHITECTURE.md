# HR Architecture Map

## Request path

`AdminShell` filters `adminDestinations` using the session's permission codes, builds the page for the selected destination, and passes action capabilities into relevant pages. HR screens use Cubits and feature repositories. Supabase access is made through RPCs; HR tables are in the non-exposed `hr` schema and are not queried directly by widgets.

## UI → state → repository → RPC → authorization → database

| Capability | UI and state | Repository/RPC | Backend boundary and data |
|---|---|---|---|
| Staff and employee file | `StaffPage`; employee file dialog uses `HrEmployeeCubit` | `SupabaseHrEmployeeRepository`: `admin_hr_employee`, `admin_hr_save_employment` | `hr.require_permission`, `hr.assert_staff_access`; `identity.staff_members`, `hr.employment_records` plus permission-gated file sections |
| Dashboard | `HrDashboardPage` → `HrDashboardCubit` | `SupabaseHrDashboardRepository`: `admin_hr_dashboard`, `admin_hr_reference` | Permission-aware metric JSON; employment, attendance, leave, payroll and finance records |
| Self-service | `HrSelfServicePage` → `HrSelfServiceCubit` | `HrSelfServiceRepository`: `hr_my_attendance`, clock/break RPCs, leave request/cancel and schedule reads | Caller-bound staff identity; attendance and leave tables |
| Attendance | `HrAttendancePage` → `HrAttendanceCubit` | `SupabaseHrAttendanceRepository`: `admin_hr_attendance`, `admin_hr_attendance_corrections`, `admin_hr_review_attendance_correction`, `admin_hr_attendance_staff`, `admin_hr_request_attendance_record` | `hr.attendance.read/manage`; branch scope and immutable correction trail; `hr.attendance_sessions`, `hr.attendance_corrections` |
| Schedules | `HrSchedulesPage` → `HrSchedulesCubit` | `SupabaseHrScheduleRepository`: `admin_hr_schedules`, save/status, bulk create and shift-template RPCs | `hr.schedule.read/manage`; `hr.work_schedules` and schedule pattern/template records |
| Leave | `HrLeavePage` → `HrLeaveCubit` | `SupabaseHrLeaveRepository`: `admin_hr_leave_requests`, review, set balance, save leave type | `hr.leave.review` / employee read for list; `hr.leave_requests`, `hr.leave_types`, `hr.leave_balances` |
| Compensation | `HrCompensationPage` → `HrCompensationCubit` | `SupabaseHrCompensationRepository`: employee reference, compensation history and set compensation | `hr.compensation.manage`; `hr.compensations` and employment records |
| Payroll | `HrPayrollPage` → `HrPayrollCubit` | `SupabaseHrPayrollRepository`: preview, generate, runs, statements, approve, pay, correction, close | Separate `hr.payroll.manage`, `.approve`, `.pay`, `.read`; payroll run/statements/line items and adjustment ledger |
| Finance | `HrFinancePage` → `HrFinanceCubit` | `SupabaseHrFinanceRepository`: advances, adjustments, discrepancies and their review/reversal RPCs | `hr.finance.adjust` and staff scope; salary advances, adjustments, cashier discrepancies |
| Offboarding | `HrOffboardingPage` → `HrOffboardingCubit` | `SupabaseHrOffboardingRepository`: cases, start, assign/set steps, cancel, finalize, suspend access | `hr.employee.read/write`; offboarding cases/steps, employment status and identity suspension |
| Settings | `HrSettingsPage` → `HrSettingsCubit` | `SupabaseHrSettingsRepository`: `admin_hr_reference`, `admin_hr_update_settings` | `hr.settings.manage`; singleton `hr.settings` and leave type rows |
| Roles | `RolePage` and role state/repository | Existing identity role RPCs | `admin.role.read/write`; identity role and permission tables |

## Database ownership

- Core schema and RPC contracts: `supabase/migrations/212_hr_workforce.sql`.
- Attendance/leave and later payroll/settings/reference updates: `240_hr_leave_attendance.sql`.
- Offboarding: `241_hr_offboarding.sql`.
- Payroll workflow and preview: `242_hr_payroll_workflow.sql`.
- Later changes include `213`, `215`–`217`, attendance manual entries `313`, missing-employment payroll preview `314`, and recurring/template schedule migrations dated 2026-12-20.
- Local-only payroll correction prepared for the addition and adjustment claim defects: `20261221101500_fix_hr_payroll_adjustment_claims.sql`. It has not been applied; the isolation regression is blocked by unavailable local SQL tools.
- Core HR financial columns use PostgreSQL `numeric`, with payroll statement/run values stored as snapshots. Exact current function definitions must be considered across migrations in ledger order, not from the initial migration alone.

## Architecture findings and follow-up

- The repository and RPC separation is established and should be retained.
- `HrEmployeeFile` represents compensation, payroll, advances, adjustments and attendance as generic JSON maps. Type-safe, permission-scoped submodels and minimized data payloads should be considered after checking actual RPC response shapes.
- The current employment record is a single current row per staff member, so historical role, contract and employment changes are not generally effective-dated.
- Verify every security-definer RPC's execute grants, `search_path`, branch scope, field-level payload and transaction behavior against the final migration definition.
- Check all admin screens and dashboard drill-through against accessible destinations and actual server-side filters.
