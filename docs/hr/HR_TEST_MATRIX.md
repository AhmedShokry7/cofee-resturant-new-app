# HR Test Matrix

**Environment:** Admin Flutter package and isolated PostgreSQL 17.12 at
`127.0.0.1:55464`. No Production database was used.

## Twelve existing destinations

| # | Destination | UI/repository evidence | Database evidence | Open verification |
|---:|---|---|---|---|
| 1 | `staff` | Employee file, employment history, cases and document panels | Workforce, employment-history and document SQL suites | Live Storage transfer, signed URLs, retention and complete field review |
| 2 | `roles` | Permission editor, layout and exact sidebar contract | Restricted branch/employee-role paths in HR SQL | Full role × action × RPC matrix |
| 3 | `hrDashboard` | Metric details, permission-gated navigation and Arabic/English checks | Dashboard scope and headcount authorization SQL | Trends, alerts and complete source-filtered drill-through |
| 4 | `hrSelfService` | Employee attendance and leave flows | Self actor and cross-scope SQL assertions | Unified request history and wider request lifecycle |
| 5 | `hrAttendance` | Review controls and dashboard branch context | Manual entry, maker-checker, session link and concurrency SQL | Overnight, duplicate punch, overtime and broader role matrix |
| 6 | `hrSchedules` | Schedule, template, recurring and conflict diagnostics | Schedule/leave conflict and attendance contracts | Approved rest/coverage policy and full branch visual matrix |
| 7 | `hrLeave` | Request/review/cancel and versioned policy views | Leave scope, accrual, carryover and approval SQL | Approved working-day, holiday, expiry and partial-day rules |
| 8 | `hrPayroll` | Preview/run, statement and CSV flows | Eligibility, effective compensation, claims and concurrency SQL | Complete rounding/reversal/reconciliation and payment rail proof |
| 9 | `hrOffboarding` | Checklist, settlement approval and payment UI | Settlement, finalization and payment evidence SQL | Approved calculation source and idempotent external access suspension |
| 10 | `hrFinance` | Advance, adjustment and discrepancy flows | Finance exception, cancellation and settlement SQL | Full duplicate/reversal/reconciliation and role matrix |
| 11 | `hrCompensation` | Effective-date and history workflows | Boundary and two-session overlap checks | Full transfer interactions and approval matrix |
| 12 | `hrSettings` | Versioned proration, leave and manual settlement policies | Source/version/maker-checker SQL contracts | Approved policy sources and full settings review |

`admin_sidebar_test.dart` preserves the exact ordered 12 destination IDs. No
destination page or ID was added.

## Observed final runs

- Latest full Admin test run after the document contract bridge and SQL fixes:
  **1,840 passed, 46 failed, 5 skipped** out of **1,891**. Its 46 failing paths
  include **0 HR tests**. The log is
  `app/.tmp/admin-hrms-final-20261222-rerun.log`.
  This supersedes the older 2,159 count in previous acceptance notes. Overall
  suite remains failed by 46 non-HR tests.
- Full Admin `flutter analyze --no-pub`: **no issues found**, 41.6 seconds;
  log: `app/.tmp/admin-hrms-final-analyze-20261222.log`.
- After the dashboard branch-context change:
  `flutter test --no-pub test/hr_dashboard_page_test.dart
  test/hr_dashboard_cubit_test.dart test/hr_attendance_cubit_test.dart
  test/admin_sidebar_test.dart` — **15 passed**.
- Earlier broader HR-focused test run — **118 passed, 0 failed, 0 skipped**.
- All 16 HR SQL suites passed after migration version conflicts were resolved:
  `admin_hr_dashboard_headcount_permission_test.sql`,
  `hr_advance_cancel_scope_test.sql`,
  `hr_attendance_manual_entry_test.sql`,
  `hr_employee_case_records_test.sql`,
  `hr_employee_documents_deployed_contract_test.sql`, `hr_employee_documents_test.sql`,
  `hr_employment_history_test.sql`, `hr_finance_exceptions_test.sql`,
  `hr_leave_attendance_test.sql`, `hr_leave_cancel_scope_test.sql`,
  `hr_leave_policy_test.sql`, `hr_offboarding_test.sql`,
  `hr_payroll_preview_eligibility_test.sql`, `hr_payroll_workflow_test.sql`,
  `hr_settlement_workflow_test.sql`, and `hr_workforce_test.sql`.
- `hr_payroll_concurrency_test.ps1`: **4/4** real two-session cases passed:
  one same-period run, one advance claim across periods, no compensation date
  overlap, and one pending attendance correction.
- Local schema audit: RLS on **26/26 HR tables**, **0** anon-executable
  `admin_hr_*` RPCs, and **0** direct authenticated/anon HR table grants.
- Numbered migration scan: **0 duplicate versions**. New HR migration names
  were moved to unique versions after conflicts at `20261222020000` and
  `20261222030000`.
- Local migration ledger query: **499 rows**, max version **306**, and no
  `20261222...` entries. The clone has newer HR SQL applied outside this ledger.
- Final Admin `flutter build web --release --no-pub` after the bridge and test
  fixes: **PASS**, 83.2 seconds; Wasm dry run succeeded. Log:
  `app/.tmp/admin-web-release-final-20261222.log`.
- Shared visual goldens: `page_patterns_golden_test.dart`,
  `shared_components_golden_test.dart` and
  `shared_components_golden_ext_test.dart` — **17 passed**. Arabic dashboard
  and directory patterns were rendered at 900×500 and 1200×500 and their
  existing goldens were visually inspected. These are shared-component
  examples; they do not establish visual acceptance for the 12 HR destinations.
- After aligning the document repository with the connected backend’s RPC
  contract, all HR-focused Admin tests and the role permission catalog passed
  **83/83**. Log: `app/.tmp/hr-flutter-focused-final-20261222.log`. It
  verifies the deployed direct-array list response, the local wrapped response,
  and that version numbers are shown only when returned by the database.
- A final focused rerun of `hr_offboarding_page_test.dart`,
  `hr_employee_document_repository_test.dart`,
  `hr_employee_documents_panel_test.dart`, and `hr_settings_page_test.dart`
  passed **23/23**. This rerun observed no test-load or `_int` compile errors.
- The 16 rollback-contained HR SQL suites were rerun on the isolated
  PostgreSQL 17.12 clone at `127.0.0.1:55464`: **16/16 passed**. The additional
  deployed-document contract checks branch/cashier denial, reservation-scoped
  Storage writes, object size/type matching, version completion ordering and
  restricted Storage reads. All four
  two-session compensation, attendance, payroll and advance-claim tests passed;
  post-run checks found zero test Auth users and zero test payroll rows. SQL
  run log: `app/.tmp/hr-sql-final-20261222.log`.
- Live UI visual review covered all 12 destinations in Arabic RTL/light at
  1266×713. HR settings was additionally inspected in English and dark mode.
  Compact widths, screen-reader behavior, and exhaustive page × language × theme
  coverage were not exercised; this is not a full accessibility matrix.

## Connected Supabase contract evidence

- Project ref `webzzasosevzymftgszn` is `cofee-resturant-new-app`,
  `ACTIVE_HEALTHY`, PostgreSQL 17.11. No Production writes, migrations,
  deployments, Auth identities or employee rows were used in this audit.
- Remote ledger: 520 total migrations and 40 HR-named rows. Current local
  directory: 565 numbered migration files and 37 HR files. There are 28 local
  HR versions absent from the remote ledger, four same-named HR migrations with
  different versions, and 27 remote HR names with no matching file. This does
  not establish a safe pending migration set.
- Remote HR: 28/28 tables have RLS, 0 have forced RLS, there are no HR-schema
  policies and no direct table grants to `anon`, `authenticated` or `PUBLIC`.
  The 116 HR RPC overloads are `SECURITY DEFINER`, authenticated-executable,
  anon-inexecutable, and configured with `search_path`; function definitions
  contain staff, permission or branch-scope gates. Real restricted-role calls
  were not made.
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
  object paths and adds local explicit version fields. It was applied and
  replayed against the existing isolated local schema only. That is not a
  remote-shaped fixture, and no Production migration was applied. Actual
  Storage HTTP transfer and signed URL access remain unverified.
- **19 RPC names currently used by HR repositories are absent from the remote
  catalog**, covering employee history/cases, effective employment, settings
  policy versions/accrual and settlement operations. The Auth advisor reports
  leaked-password protection disabled.
- A disposable clean migration replay was attempted using PostgreSQL 17.12
  without Docker. It stopped at migration 305, before later migrations, because
  `public.admin_delivery_set_status(uuid,text)` was missing. This is a
  non-HR historical migration; it was not skipped or edited. HR suites still
  pass on the separate incremental clone, but clean install and remote upgrade
  readiness remain unverified. That replay used an earlier 562-file snapshot;
  the current local directory has 565 numbered files and was not replayed clean.
- No verified backup export, restore drill or Production approval is available.

## Migration and integration blockers

- The disposable PostgreSQL 17.12 clean replay applied migrations through 304,
  then stopped at historical migration 305 because
  `public.admin_delivery_set_status(uuid,text)` was missing. The non-HR
  migration was not bypassed or changed. No clean end-to-end replay or upgrade
  from the connected remote ledger is established.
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
