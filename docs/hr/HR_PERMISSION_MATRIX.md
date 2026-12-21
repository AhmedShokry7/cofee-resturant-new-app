# HR Permission Matrix

## Destination and action gates

| Capability | UI/destination gate | Backend gate observed | Sensitive scope |
|---|---|---|---|
| Employee directory/file | `admin.staff.read`; file capabilities separately use `hr.employee.read/write` | `admin_hr_employees`, `admin_hr_employee`, `admin_hr_save_employment` require HR permission and staff scope | Compensation/payroll/finance sections remain permission-gated. New local regression confirms non-self nested branches/roles are limited to caller-managed branches; self file retains all own affiliations. Other sensitive fields and storage need review. |
| Dashboard | HR read/manage alternatives on `hrDashboard` | Dashboard RPC builds section visibility from individual permissions | Verify each metric null/hidden behavior and branch filter |
| Self-service | No destination permission field; bound to `session.staffId` | Self RPCs derive current staff from authenticated identity | Verify every self RPC cannot accept another staff ID |
| Attendance | `hr.attendance.read` or `.manage`; review UI gets `.manage` | Read/manage checks; corrections and manual entries require manage | Verify branch scope, originals, actor and status transitions |
| Schedules | `.schedule.read` or `.schedule.manage` | Read/manage checks; writes require manage | Verify branch scope on list and write RPCs |
| Leave | `.leave.review` or employee read for listing; settings manage for types | Read/review checks; review and balance writes require review | Verify employee file and supporting document access |
| Compensation | Requires both `hr.employee.read` and `hr.compensation.manage` in navigation | Save RPC requires `.compensation.manage` | Salary is confidential; verify no broader reads through reference/dashboard/export |
| Payroll | `.payroll.read` destination; UI independently receives manage/approve/pay booleans | Distinct `.payroll.manage`, `.payroll.approve`, `.payroll.pay`, `.payroll.read` checks | Verify branch-limited statement reads and maker-checker policy |
| Finance | `.finance.adjust` | Advance, adjustment and discrepancy RPCs use finance permission and staff scope; payroll reader can read some adjustments | Verify bank/identity exposure, cashier review and no self-approval loophole |
| Offboarding | `.employee.read`; write actions only for `.employee.write` | `hr.employee.read/write`; staff scope; self-finalization restriction except owner | Access suspension is a separate deliberate RPC |
| Settings | `.settings.manage` | Update RPC requires same permission | Verify setting scope and audit before expanding policy engine |

## Permission codes present in the core migration

`hr.employee.read`, `hr.employee.write`, `hr.attendance.read`, `hr.attendance.manage`, `hr.attendance.correction`, `hr.schedule.read`, `hr.schedule.manage`, `hr.leave.review`, `hr.compensation.manage`, `hr.payroll.read`, `hr.payroll.manage`, `hr.payroll.approve`, `hr.payroll.pay`, `hr.finance.adjust`, `hr.settings.manage`.

## Required verification

- Backend denial tests for every read and write RPC, not only hidden UI controls.
- Cross-branch and out-of-scope staff tests for employee, payroll, attendance, schedule, leave, finance and offboarding data.
- Sensitive-field tests for salary, bank, identity, medical and document data.
- Maker-checker test cases for payroll calculate → approve → pay and finance adjustments.
- Check real role assignments; do not infer them from permission names or grant broad access automatically.
