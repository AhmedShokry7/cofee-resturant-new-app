# HR Business Rules: Observed State and Decisions Needed

This file distinguishes rules enforced in current migrations from requirements that still need a policy decision or verification.

## Rules enforced in the current schema

- Employment record is linked to an existing staff identity. Supported employment types are `full_time`, `part_time`, `contract`; statuses are `active`, `probation`, `on_leave`, `terminated`. Terminated records require a termination date not before hire date.
- A work schedule is an explicit timestamp interval up to 24 hours, with a break shorter than the shift. Statuses are draft, published and cancelled. Separate RPCs manage bulk recurring assignments and templates.
- Attendance uses server timestamps, enforces clock-out after clock-in, pairs break timestamps, and permits at most one open session per employee. Corrections use a reason, requested/reviewed actor fields and review status.
- Self-service attendance correction sends wall-clock values with the configured `hr.settings.business_time_zone` to a `timestamptz` RPC, so PostgreSQL applies its own IANA time-zone data. A pending correction does not change attendance until an independent reviewer approves it. In the current local forward migration, a missing-attendance request requires an explicit branch selected from the employee's assigned branches; the connected Production RPC remains the legacy contract until a separately gated deployment.
- The latest local self-service missing-attendance RPC also filters inactive branches and checks the selected branch against the authenticated employee's `identity.staff_roles` assignments. That assignment table has no effective-from/to fields. The connected `hr.organization_assignments` table does have `effective_from` / `effective_to`, but no verified contract says that organizational placement is the branch authorization source; the RPC does not infer that mapping.
- New private employee-document uploads now pass `cacheControl: '0'` to Storage while access URLs expire after 90 seconds. This is client-side behavior for new uploads only; it does not change existing object metadata or prove real HTTP/CDN expiry.
- Leave requests store inclusive start/end dates, require end >= start, have a maximum date span, and track reviewer metadata. Approved balance changes are handled by backend RPCs.
- Compensation uses `numeric(12,2)`, currency code and effective start/end dates; overlapping periods are guarded by a database trigger.
- Payroll uses a unique year/month run and snapshots numeric gross, deduction and net totals. Calculate, approve, pay and close use distinct permission codes and status transitions.
- POS cashier variance creates a discrepancy review record; a shortage is not automatically a salary deduction. A deduction requires a separate reviewed adjustment workflow and policy gates.
- Offboarding retains history, requires a checklist before finalization, and executes access suspension as a separate audited action after closure.

## Rules that are not established yet

- Employment contract classes, renewals and amendment history beyond the current fields.
- Leave accrual, carryover, expiry, partial days, working-day calculation, holiday and rest-day exclusions, and leave-to-payroll treatment.
- Schedule availability, required rest period, maximum weekly hours, holidays, branch coverage and leave conflict rules.
- Explicit company handling for repeated or nonexistent local times during time-zone transitions. Effective-date semantics for branch-role authorization are not represented in the local `identity.staff_roles` schema; the remote organization-assignment dates have not been proven to govern authorization. Production rollout of the local missing-attendance branch-selection RPC is also not complete.
- Overtime eligibility and calculation, GOSI applicability, statutory deductions, Ramadan schedule rules and wage-protection exports.
- Effective-dated company policy versions, branch/employee-group overrides and deterministic precedence.
- Legal end-of-service and final settlement formula and its input basis. Current offboarding stores a human checklist sign-off rather than a calculated legal amount.
- Document retention and expiry notifications; private bucket policy metadata is inspected, but byte-level authorization, actual signed-URL expiry, CDN cache headers, and existing-object cache metadata remain unverified.

## Decision policy

Do not infer a company policy or statutory entitlement from a sample value. For each future rule, record jurisdiction, employee applicability, source and effective date in [HR_COMPLIANCE_SOURCES.md](HR_COMPLIANCE_SOURCES.md), encode it once at the backend source of truth, and add independent test scenarios before enabling payroll impact.

## Dashboard metric definitions observed in the current RPC

`admin_hr_dashboard` in `20261207092731_gate_hr_dashboard_headcount.sql` uses the configured business time zone for the current date and checks branch scope. The UI currently opens a metric detail dialog; it does not route the user to filtered records.

| Payload metric | Current calculation | Permission gate / caveat |
|---|---|---|
| Headcount total | Count of rows returned by `hr.scoped_staff(p_branch_id)` | Null without `hr.employee.read`; confirm whether invited/non-employed identities are included by the helper |
| Active/probation/on leave/terminated | Count scoped staff joined to `hr.employment_records` by stored employment status | Null without employee read; rows without an employment record do not appear in these status counts |
| Scheduled today | Count of published schedule rows whose start date in the business time zone is today | Attendance read/manage; counts shifts, not distinct employees |
| Present today | Distinct scoped employees with a session clock-in today in the business time zone | Attendance read/manage; does not require a matching published schedule |
| Open attendance | Count of scoped sessions with no clock-out | No date restriction; may include stale open records needing cleanup |
| Late today | Distinct scoped employees clocked in today after a joined published shift's start plus configured grace | Attendance read/manage; verify duplicate/overlapping shift interpretation |
| On leave today | Distinct scoped employees with an approved leave request whose inclusive dates contain today | Attendance read/manage; does not calculate working days or subtract holidays |
| Pending requests | Counts of pending leave, attendance corrections, advances and adjustments; discrepancies in `pending_review` | Each block is null unless the corresponding leave/attendance/finance permission exists |
| Finance | Open discrepancy count/amount and outstanding disbursed advance balance | Finance permission; counts exclude closed/rejected discrepancies; advance amount is `amount - settled_amount` |
| Payroll | Current calendar year/month's run summary | Payroll read; this is not necessarily the latest completed or paid period |

Headcount uses a different gate from the other sections. Trend comparisons, contract/document alerts, absence/missing-punch counts and actionable record drill-through are not present in the inspected payload/UI.
