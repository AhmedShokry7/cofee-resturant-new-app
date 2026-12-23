# HR Test Matrix

**Environment:** Admin Flutter package and isolated PostgreSQL 17.12 at
`127.0.0.1:55464`. No Production database was used.

## Current authoritative verification — 2026-12-22

- Fresh local replay: **591/591 migrations** and schema assertions passed.
  Of **98 SQL test files**, **97 passed**; all **19 HR SQL suites** passed.
  One unrelated Admin AI capacity-boundary test failed in the full run and
  passed on a focused rerun. The shared multi-session harness had **0
  failures**. Dedicated HR concurrency: **5/5** scenarios passed.
- Production-shaped, data-free fixture: **32/33** absent local HR migration
  IDs applied; the local `314` ID is a semantic alias of missing-employment
  preview behavior already in Production under another version. Resulting
  fixture: **36 HR tables, 36 with RLS**. Local exact repository RPC contract:
  **22/22 signatures pass**. The actual Production catalog still has **0/22**
  of those repository RPC names.
- Connected Production ledger: **532** rows, **2** unnamed records. The
  current replay applies **591** migrations. Drift remains **33** absent local
  HR version IDs, **27** remote-only HR names and **4** same-name version
  mismatches. No Production write or ledger edit occurred.
- Full Admin Flutter suite: **1,946 passed, 5 skipped, 0 failed**. The five
  skips are one invitation probe, three credential-gated development E2E tests
  and one opt-in golden. `flutter analyze` passed with no issues in **136.7s**;
  Admin Web release build passed in **215.3s** with Wasm dry run success.
- This evidence does not prove a Production-ledger upgrade, deployed RPC
  coverage, real restricted Auth, Storage HTTP/signed URLs, complete
  authorization, or comprehensive responsive/accessibility acceptance.
- Full replay report: `.tmp/hrms-final-current-591-replay-20261222/replay-report.txt`.
  The one failing non-HR test was
  `tests/admin_ai_learning_index_capacity_forward_test.sql`; its focused
  rerun is `.tmp/hrms-final-current-591-replay-20261222/admin-ai-capacity-focused-rerun.log`.
  HR concurrency evidence is in
  `.tmp/hrms-final-current-591-replay-20261222/hr-concurrency-report.txt`.

## Twelve existing destinations

| # | Destination / shell gate | UI action → repository/backend contract | Local evidence | Live/open verification |
|---:|---|---|---|---|
| 1 | `staff` · `admin.staff.read`; employee file `hr.employee.read/write`; documents `hr.operations.read/manage` | `SupabaseHrEmployeeRepository` loads/saves the employee file; embedded employment-history, case and private-document panels route to their HR repositories and Storage bucket `hr-private-documents`. | Workforce, employment-history, case, document and permission SQL; Flutter repository/panel tests. | Live 22-function gap affects employment history/cases/effective employment. No real Storage transfer or signed-URL isolation was exercised. |
| 2 | `roles` · `admin.role.read`; writes require `admin.role.write` or owner | `AdminRoleRepository` backs role/permission list, create, edit, assignment and delete actions; owner role is protected in the editor. | Exact ordered 12-ID navigation test and role-page tests; restricted employee/branch HR paths in SQL. | Full supported-role × action × RPC matrix against synthetic hosted Auth identities. |
| 3 | `hrDashboard` · any dashboard-eligible HR permission; drill-through checks destination permission | `HrDashboardRepository` calls `admin_hr_dashboard(p_branch_id)` plus `admin_hr_reference`; metric actions pass branch context to the existing destination. | Dashboard scope/headcount authorization SQL, permission-gated navigation and Arabic/English UI tests. | All trend/alert definitions and source-filtered drill-through; real screen-reader/keyboard review. |
| 4 | `hrSelfService` · session-bound staff ID; server derives actor | `HrSelfServiceRepository` reads own attendance/schedules/leave and request history; calls self-service clock/break, leave, correction and missing-attendance RPCs. | Self actor/cross-employee scope, duplicate-count, status/review metadata, overnight-time and anon-denial SQL; widget/repository tests. | `hr_my_requests`, `hr_my_attendance_branches`, and explicit-branch missing-attendance RPC are absent remotely; no hosted restricted identity test. |
| 5 | `hrAttendance` · `hr.attendance.read` or `hr.attendance.manage`; review action requires manage | `HrAttendanceRepository` reads `admin_hr_attendance_staff`, attendance and correction queues; manual request, correction review and session-link actions use RPCs. | Manual entry, maker-checker, session link, overlap/concurrency and branch-context SQL. | Complete overnight, duplicate-punch, overtime and supported-role matrix against the deployed contract. |
| 6 | `hrSchedules` · `hr.schedule.read` or `hr.schedule.manage`; employee choices require employee-read | `SupabaseHrScheduleRepository` routes schedule, template, recurring assignment, status, archive and conflict-diagnostic actions to HR RPCs. | Schedule/leave conflict, template grants and attendance contracts; schedule page/repository tests. | Approved rest/coverage policy and branch visual/accessibility matrix; deployed RPC name/source reconciliation. |
| 7 | `hrLeave` · `hr.leave.review` or `hr.employee.read`; type/policy management requires settings-manage | `SupabaseHrLeaveRepository` loads reference/types/requests and routes review, balance and type changes to RPCs; versioned policy controls are in Settings. | Leave scope, cancellation, accrual/carryover and approval SQL; request/review UI tests. | Approved workday, holiday, expiry and partial-day rules; leave-policy RPCs are missing remotely. |
| 8 | `hrPayroll` · read, prepare, approve and pay have separate permission flags | `SupabaseHrPayrollRepository` routes preview, run, generate, approve, pay, cancel, close-period and correction actions to payroll RPCs; UI gates each stage separately. | Employment-period eligibility, effective compensation, proration, statement consistency, adjustment/advance claims and five concurrency scenarios. | Live RPC contract, complete reversal/reconciliation, payment rail, approver separation under real restricted identities. |
| 9 | `hrOffboarding` · read uses employee-read; write uses employee-write; pay uses finance-adjust | `SupabaseHrOffboardingRepository` backs start/assign/status/cancel/finalize/access-suspension and settlement prepare/review/pay actions. | Settlement, finalization, maker-checker and idempotency SQL; offboarding page/repository tests. | Settlement policy approval/source, deployed settlement lifecycle RPCs, and safe external access-suspension integration. |
| 10 | `hrFinance` · `hr.finance.adjust`; employee selectors additionally require employee-read | `SupabaseHrFinanceRepository` backs advances, adjustments, discrepancy review, disbursement/cancel and adjustment reversal actions. | Finance exception, cancellation, duplicate claims and settlement SQL; finance widget/repository tests. | Live financial role/action proof and full reversal/reconciliation against an approved company policy. |
| 11 | `hrCompensation` · employee-read **and** compensation-manage | `SupabaseHrCompensationRepository` loads employees/current history and applies effective-dated compensation changes. | Boundary and two-session overlap tests; compensation page/repository tests. | Full approval and transfer/employment-history interactions under restricted roles. |
| 12 | `hrSettings` · `hr.settings.manage`; policy approval is separately actor-checked | `HrSettingsRepository` routes settings, versioned proration/leave/settlement policy history, draft, approval and accrual actions. | Source/version/maker-checker SQL includes self-approval denial; settings UI tests. | Approved policy sources, hosted missing RPCs and full effective-date/audit review. |

`admin_sidebar_test.dart` preserves the exact ordered 12 destination IDs. No
destination page or ID was added.

## Earlier observed runs (superseded by the authoritative section above)

### Latest stable continuation — 2026-12-22

- Clean isolated PostgreSQL 17.12 replay applied **584/584 migrations**,
  in the captured 18:44:25 +03 snapshot; a non-HR Admin AI migration was added
  later, bringing the current tree to 585 versioned migrations. It passed schema
  assertions and **88/88 SQL contracts**, including **20 HR
  contracts**, then completed its multi-session harness with **0 failures**.
  Report: `.tmp/hrms-final-584-replay-20261222/replay-report.txt`.
- `hr_payroll_concurrency_test.ps1` passed **5/5** two-session scenarios:
  effective-date compensation, overlapping attendance correction, concurrent
  self-service missing-attendance requests, same-period payroll generation,
  and cross-period advance claims. Duplicate self-service requests left
  exactly one pending row; teardown verified exact residue count zero. Log:
  `.tmp/hrms-current-replay-hr-concurrency-20261222.log`.
- After the document upload cache-control change, the complete Admin suite
  passed **1,941**, skipped **5**, failed **0**; log:
  `app/.tmp/hrms-admin-full-final-cache-control-20261222.log`.
- Final `flutter analyze --no-pub` reported no issues in **76.7s**, exit 0;
  final `flutter build web --release --no-pub` passed in **226.3s**, exit 0,
  with a successful Wasm dry run. Observed run record:
  `.tmp/hrms-admin-cache-control-verification-20261222.txt`.
- The explicit missing-attendance branch picker stays inside the existing
  `hrSelfService` destination. SQL and repository/UI checks cover active,
  self-only assigned branch choices, cross-employee, inactive-branch and
  anonymous denial; malformed times/reasons; duplicate/overlap rejection; and
  an overnight interval. The latest RPC and self-service Flutter batch passed
  **22/22**. The new SQL evidence is in the 584-migration replay above.
  Log: `.tmp/hrms-focused-rpc-and-self-service-stable-20261222.log`.
- `hr_employee_document_repository_test.dart` passed **8/8** after new uploads
  began requesting `cacheControl: '0'`; access still requests a 90-second
  signed URL. This verifies the repository option contract, not Storage HTTP
  or CDN expiry.
- The document repository test above verifies the local upload option and URL
  TTL contract; it does not prove Storage HTTP/CDN enforcement.
- No Production write occurred. Branch listing returned default `main` with
  both project and parent refs equal to Production; it is not an independent
  development database. The SQL tool accepts only `project_id`. Backup/recovery,
  prior-ledger upgrade, real Auth and
  Storage HTTP proof remain blockers.

### Superseding local continuation run — 2026-12-22

- The preceding replay on `127.0.0.1:55475` applied **580/580 versioned
  migrations** and passed its selected HR behavior tests. It is superseded by
  the 584-file / 88-contract clean replay above.
- The self-service branch picker is now backed by
  `hr_my_attendance_branches()` and the explicit-branch
  `hr_request_missing_attendance(...)` contract. The SQL scenario verifies
  self-only branch choices, explicit request creation, cross-employee branch
  denial, anonymous denial and RPC ACLs. The deployed Production signature is
  still the older contract.
- The latest focused RPC contract + self-service page/repository batch passed
  **22/22**. The earlier broad self-service correction/time-input batch was
  **15/15**. Live visual capture of the newly added branch picker has not been
  performed.
- `flutter analyze --no-pub` after the inventory message imports reported
  **no issues found**. The complete Admin suite and Web release rebuild were
  rerun on the stable source state and are recorded in the latest section
  above.

- Earlier full Admin suite after self-service correction implementation:
  **1,913 passed, 5 skipped, 0 failed**; superseded by the earlier 1,930-pass
  checkpoint and the latest 1,941-pass run at the top. Its five opt-in skips
  were one live
  invitation probe requiring `INVITE_TOKEN`, three development Supabase E2E
  tests requiring `E2E_SUPABASE_URL`, `E2E_SUPABASE_KEY`, `E2E_ADMIN_EMAIL` and
  `E2E_ADMIN_PASSWORD`, and one welcome golden requiring `GOLDENS=1`. Log:
  `app/admin_app/.tmp/hrms-final-admin-tests-post-self-correction-20261222.log`.
- Earlier Admin `flutter analyze --no-pub`: no issues in 83.1 seconds, exit 0;
  superseded by the latest 76.7-second run above.
- Earlier Admin Web release build: 150.5 seconds, exit 0; superseded by the
  latest 226.3-second run above.
- Admin `integration_test/` files were not run: they include device-only image
  compression and live Supabase assistant workflows, including test product
  create/cancel. No live Production write test or real device session was used.
- After the dashboard branch-context change:
  `flutter test --no-pub test/hr_dashboard_page_test.dart
  test/hr_dashboard_cubit_test.dart test/hr_attendance_cubit_test.dart
  test/admin_sidebar_test.dart` — **15 passed**.
- Earlier broader HR-focused test run — **118 passed, 0 failed, 0 skipped**.
- All 19 HR SQL suites passed after migration version conflicts and the
  schedule-template RPC permission leak were resolved:
  `admin_hr_dashboard_headcount_permission_test.sql`,
  `hr_advance_cancel_scope_test.sql`,
  `hr_attendance_manual_entry_test.sql`,
  `hr_employee_case_records_test.sql`,
  `hr_employee_documents_deployed_contract_test.sql`, `hr_employee_documents_test.sql`,
  `hr_employment_history_test.sql`, `hr_finance_exceptions_test.sql`,
  `hr_leave_attendance_test.sql`, `hr_leave_cancel_scope_test.sql`,
  `hr_leave_policy_test.sql`, `hr_offboarding_test.sql`,
  `hr_payroll_preview_eligibility_test.sql`, `hr_payroll_workflow_test.sql`,
  `hr_schedule_templates_test.sql`, `hr_self_service_request_history_test.sql`,
  `hr_settlement_workflow_test.sql`, `hr_workforce_test.sql`, and
  `hr_current_rpc_contracts_test.sql` (20 exact RPC signatures including the
  newly added local self-service history function). Latest local log:
  `.tmp/hr-self-service-request-history-local-sql-20261222.log`.
- Earlier `hr_payroll_concurrency_test.ps1` run: **4/4** real two-session cases
  passed; the latest **5/5** run is at the top of this matrix. Earlier cases:
  one same-period run, one advance claim across periods, no compensation date
  overlap, and one pending attendance correction.
- Local schema audit: RLS on **27/27 HR tables**, **0** anon-executable
  `admin_hr_*` RPCs, and **0** direct authenticated/anon HR table grants.
- Numbered migration scan: **0 duplicate versions**. New HR migration names
  were moved to unique versions after conflicts at `20261222020000` and
  `20261222030000`.
- Earlier local working-clone evidence recorded a **502-row** ledger and
  579-file replay. It is superseded by the **584-file / 88-contract** run at
  the top of this matrix; the replay without the captured hosted ACL fixture
  still stops at the notification grant preflight.
- The earlier Admin Web build after the shared toast change passed in 150.5s;
  superseded by the latest **226.3s** release build recorded above.
- Shared visual goldens: `page_patterns_golden_test.dart`,
  `shared_components_golden_test.dart` and
  `shared_components_golden_ext_test.dart` — **17 passed**. Arabic dashboard
  and directory patterns were rendered at 900×500 and 1200×500 and their
  existing goldens were visually inspected. These are shared-component
  examples; they do not establish visual acceptance for the 12 HR destinations.
- After aligning the document repository with the connected backend’s RPC
  contract, the earlier HR-focused Admin batch passed **83/83**. Log:
  `app/.tmp/hr-flutter-focused-final-20261222.log`. It
  verifies the deployed direct-array list response, the local wrapped response,
  and that version numbers are shown only when returned by the database.
- A final focused rerun of `hr_offboarding_page_test.dart`,
  `hr_employee_document_repository_test.dart`,
  `hr_employee_documents_panel_test.dart`, and `hr_settings_page_test.dart`
  passed **23/23**. This rerun observed no test-load or `_int` compile errors.
- The latest 19 rollback-contained HR SQL suites were rerun on the isolated
  PostgreSQL 17.12 clone at `127.0.0.1:55464`: **19/19 passed**. The additional
  deployed-document contract checks branch/cashier denial, reservation-scoped
  Storage writes, object size/type matching, version completion ordering and
  restricted Storage reads. All four
  two-session compensation, attendance, payroll and advance-claim tests passed.
  The schedule-template test now calls the read RPC under `SET ROLE anon`,
  expects denial, verifies manager branch scope and checks authenticated RPC
  grants. The live isolated schema has RLS on all 27 HR tables and zero
  anon-executable `admin_hr_*` RPCs.
  Exact earlier rerun result log: `app/.tmp/hr-sql-final-rerun-20261222.log`.
- After making the schedule-template function security assertion NULL-safe,
  the complete 19-file SQL suite passed against the isolated clone.
  Log: `app/admin_app/.tmp/hr-sql-null-safe-final-20261222.log`.
- The final HR-focused Admin batch passed **81/81** across 23 files and covers
  the new Arabic/English request-history, review note, empty state, retryable
  failure and repository RPC tests. Log:
  `app/admin_app/.tmp/hr-self-service-final-focused-hr-tests-20261222.log`.
- The new self-service correction, missing-attendance, time-input and
  repository coverage passed **15/15** focused tests. An isolated PostgreSQL
  17.12 parser check confirmed that wall-clock input with an IANA zone is
  interpreted by the database as a `timestamptz`. The app does not claim a
  separately approved ambiguity policy for nonexistent/repeated local times.
- Live UI visual review covered all 12 destinations in Arabic RTL/light at
  1266×713. HR settings was additionally inspected in English and dark mode.
  Compact widths, screen-reader behavior, and exhaustive page × language × theme
  coverage were not exercised; this is not a full accessibility matrix.

## Connected Supabase contract evidence

- Project ref `webzzasosevzymftgszn` is `cofee-resturant-new-app`,
  `ACTIVE_HEALTHY`, PostgreSQL 17.11. No Production writes, migrations,
  deployments, Auth identities or employee rows were used in this audit.
- Current remote ledger: **531** rows (two unnamed) and 40 HR-named rows.
  Current local directory: **588** versioned migration files and 42 HR files.
  There are 33 local
  HR version IDs absent from the remote ledger and 27 remote HR migration names
  have no local file. Four same-name version mismatches are:
  `admin_hr_recurring_schedules` (local `20261220092506`, remote
  `20261220093409`), `admin_hr_schedule_patterns` (local `20261220103000`,
  remote `20261220095428`), `admin_hr_attendance_manual_entries` (local `313`,
  remote `20261220131450`), and `hr_payroll_missing_employment_preview` (local
  `314`, remote `20261220132902`). This does not establish a safe pending
  migration set.
- Remote HR: 28/28 tables have RLS, 0 have forced RLS, there are no HR-schema
  policies and no direct table grants to `anon`, `authenticated` or `PUBLIC`.
  The 116 public overloads named `admin_hr_*` or `hr_*` include 91 `admin_hr_*`
  overloads. All 91 are `SECURITY DEFINER`, have empty `search_path`, are
  authenticated-executable, and anon-inexecutable. Function bodies include
  staff, permission or branch-scope gates. Real hosted restricted-role calls
  were not made.
- The connected catalog has nine HR tables absent locally:
  `employee_assets`, `employee_contract_revisions`, `employee_contracts`,
  `document_retention_policies`, `notifications`, `notification_preferences`,
  `organization_assignments`, `organization_departments`, and
  `organization_positions`. The isolated local schema has eight tables absent
  remotely: `employee_case_records`, `employee_document_events`,
  `employee_settlements`, `employment_change_history`, `leave_accrual_runs`,
  `leave_policy_versions`, `payroll_proration_policy_versions`, and
  `settlement_policy_versions`. A compatibility upgrade from those hosted
  contracts remains unverified.
- The live private document bucket is `hr-private-documents`, 20 MiB, PDF/JPEG/
  PNG. Read-only RPC inspection verified that the list RPC returns a JSON array
  directly and has no explicit version fields. The Admin repository accepts
  that shape and the local wrapped shape, preserves `ready`, and no longer
  infers versions or superseded state. Upload, completion, cancellation,
  signed-path and expiry calls use the deployed parameters. UI visibility now
  uses `hr.operations.read/manage`; the four organization/operations HR
  permission labels are localized in the role editor. The forward bridge
  `20261222110000_hr_employee_documents_deployed_contract_bridge.sql` maps the
  local legacy schema to the deployed 20 MiB bucket/RPC contract, preserves old
  object paths and adds local explicit version fields. It passed isolated
  replay and Production-shaped fixture replay. No Production migration was
  applied. Actual
  Storage HTTP transfer and signed URL access remain unverified.
- **22 HR repository RPC names are absent from the remote catalog**, confirmed
  by read-only PostgreSQL 17.11 query. This includes `hr_my_requests()` and
  both local missing-attendance branch RPCs; none was applied remotely.
  The Auth advisor reports leaked-password protection disabled.
- The latest disposable clean migration replay on PostgreSQL 17.12, with the
  captured hosted ACL fixture, applied **588/588 versioned files**, passed
  schema assertions and **96/96 SQL contracts** (including all **19 HR SQL
  suites**), and passed its multi-session harness with **0 failures**. Without the captured
  ACL fixture, replay stops before that migration's grant preflight. Isolated
  migration `304b_delivery_legacy_service_rpc_compatibility.sql` supplies the
  observed service-role-only overload needed by historical 305; no historical
  migration was changed or skipped. Upgrade from the connected **531-row**
  Production ledger remains unverified. Output:
  `.tmp/hrms-final-586-replay-20261222/replay-report.txt`.
- No verified backup export, restore drill or Production approval is available.

## Migration and integration blockers

- The clean local migration chain and schema assertions pass. The remote
  Production migration ledger still differs from local migration filenames and
  versions, so remote upgrade readiness is not established.
- The connected Supabase catalog verified a private Storage bucket and policies,
  but no real signed URL, object bytes or byte-level isolation was exercised.
- Full visual review across Arabic/English, themes, responsive layouts and
  accessibility remains incomplete. Widget tests and generic component goldens
  are not a screenshot matrix for HR pages.
- Complete role/action/RPC coverage, broader reporting/alerts, payment and
  government integrations, approved legal/company policy sources, and verified
  Production recovery safeguards remain open.

Do not treat local SQL, UI mocks or partial test success as proof of Production
readiness.
