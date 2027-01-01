# HR Policy Matrix

No legal or company-specific financial rule is seeded as approved by these
changes. Policy values require a source reference, effective date, independent
approval, and explicit application before they affect employee outcomes.

| Policy area | Current storage or behavior | Authorization and versioning | Status / remaining decision |
|---|---|---|---|
| Business time zone | `hr.settings.business_time_zone`, current setting used by attendance and schedule date interpretation | `hr.settings.manage`; not effective-dated | Configurable, but historical time-zone policy is not versioned |
| Attendance grace and deductions | Current `hr.settings` fields for grace and deduction rates/caps feed payroll attendance calculations | Current settings RPC; not a complete effective-dated policy version | Existing behavior remains; legal/company rate review and independent effective-date snapshots are open |
| Cashier discrepancy | Evidence-backed discrepancy review can create a payroll adjustment only after separate review | Finance permission, audit events and linked source; payroll claim is unique | SQL regressions pass; legal deductions/applicability remain unapproved and disabled by default |
| Leave types | Existing leave types retain paid, document and balance tracking configuration | `hr.settings.manage`; type settings are current-state values | Configurable, but type-level effective history is incomplete |
| Leave entitlement and accrual | `hr.leave_policy_versions` records source, effective dates, method, annual days, carryover cap and day-count basis; `hr.leave_accrual_runs` is unique by employee/type/year | Policy drafter cannot approve own draft; only approved covering versions can accrue | Versioning and local accrual workflow pass. No policy is seeded; approved company/legal source and holiday calendar are required |
| Leave day count | Policy can select calendar days or published workdays; request charge is saved and used for charge/refund | Approved policy chosen per day with deterministic effective-date precedence | Cross-year and refund tests pass. Public holidays, partial days, statutory groups and workweek rules are not inferred |
| Schedules and conflicts | Draft/published/cancelled schedules; approved leave/schedule conflicts are returned as localized diagnostic flags | Schedule/leave permissions and branch scope; no silent payroll treatment | Conflict visibility passes; overtime, rest and holiday rules await approved company/legal policy |
| Article 99 employee daily hours | `hr.article99_employee_work_hour_policies` records a reviewed 7/8/9-hour employee limit, job/activity snapshots, source, effective dates, reviewer and confirmations; scheduled and actual-hours checks apply it only to matching employee/day records | `hr.settings.manage` plus `hr.employee.read`, staff scope, authenticated RPCs and audit event | Local controls and 8:00/9:00/9:01, changed-job, future-shift and scope contracts pass. Company license, source evidence, actual job history and legal conclusion remain employer inputs; this record is not independent proof |
| Compensation | Compensation rows are effective-dated; same-date competing writes serialize and prevent overlaps | `hr.compensation.manage`; local two-session overlap check passes | Effective-date calculation and concurrent overlap are covered; full employment transfer and approval matrix remains |
| Employee cost planning | The read-only estimate combines effective salary/allowances, current housing rent share and monthly reserve for unpaid obligations due in the next 12 months | `hr.cost.read`; backend filters through `hr.can_access_staff`; authenticated-only RPC | Salary/allowance display keeps stored currency; combined monthly total is only returned for SAR compensation. No FX conversion or accounting accrual is performed |
| Payroll proration | `hr.payroll_proration_policy_versions` stores method, source, effective period and maker/checker; preview chooses approved covering policy | Separate `.payroll.manage`, `.payroll.approve`, `.payroll.pay` gates; preparer cannot approve own rule | No policy is seeded or activated. Date segments, preview/statement and concurrency contracts pass locally |
| Payroll deductions and payment | Payroll snapshots numeric statement rows; adjustments and advances are claimed transactionally and duplicate claims prevented | Maker/checker separation and permission-scoped RPCs | Local SQL and concurrency coverage passes; payment rail reconciliation and complete reversal evidence remain |
| Final settlement | `hr.settlement_policy_versions` stores source, effective dates, currency and a manual review description; statements store explicit itemized credits/deductions and numeric totals | Policy maker/checker, statement maker/checker and independent payment recorder; duplicate payment reference rejected | Operational manual settlement workflow passes. No statutory end-of-service formula is activated without legal/company approval |
| Employee documents | Original local schema used private `hr-employee-documents` (10 MiB) with explicit version fields; forward bridge maps the existing isolated schema to deployed-style private `hr-private-documents` (20 MiB), two-phase upload and expiry RPCs. Connected Production list API still omits explicit versions. | Document RPCs use `hr.operations.read/manage` and employee branch scope. Local Storage policies require a reserved upload row; direct HTTP bytes remain unverified. | The bridge and restricted-role SQL contract pass on the existing isolated schema. Admin preserves server `ready` states and only shows versions returned by the database. Remote migration, signed URL isolation and retention approval remain open |
| Performance and discipline | `hr.employee_case_records` stores factual `performance` and `disciplinary` records with source/evidence and closure audit | Employee scope, HR write/read RPCs, no direct client table access | Local CRUD/authorization tests pass; company rubric and legal retention rules need approval |
| Notifications and alerts | Dashboard includes permission-scoped pending work counts and links to related existing pages | Source RPCs apply module permission and branch scope | Full alert routing, recipient preferences, delivery retry and deduplication are not established |

## Precedence and activation

The approved payroll-proration and leave policy RPCs select the latest
effective version that covers the requested date. Drafts do not affect
calculations. A future-dated employment change is rejected until an activation
workflow exists. Settlement is manual and itemized; policy text is informational
and the database does not calculate a statutory formula.

Before any statutory or company rule is activated, record jurisdiction,
employee applicability, official or company source, source version, effective
date, approval actor, and worked examples. The current settings rows for
attendance rates and timezone are not yet a complete versioned policy engine.
