# HRMS Acceptance Report

**Decision: NO-GO for production.** The local HR implementation has substantial
working workflows and passing isolated SQL, concurrency, and focused UI tests.
Release readiness is not established: clean and upgrade migration runs, live
private Storage operations, compact-layout/accessibility coverage, comprehensive
authorization coverage, and the full Admin test suite remain incomplete or
blocked.

## Verified evidence

- The existing 12 destination IDs and order are preserved. The dashboard now
  opens an existing destination only when the current session may select it.
- The isolated PostgreSQL 17.12 database at `127.0.0.1:55464` passed all 16 HR
  SQL suites. These cover workforce, employment history, employee documents,
  cases, leave, attendance, payroll preview and statements, finance, settlement,
  offboarding, and dashboard authorization.
- Four two-session PostgreSQL scenarios passed: same-period payroll generation,
  cross-period advance claims, overlapping compensation effective dates, and
  overlapping attendance correction requests.
- The full HR-focused Flutter batch, including all document, Cubit, page,
  settings, and permission tests, passed **83/83**. The latest full Admin run
  executed **1,891** tests: **1,840 passed, 46 failed, 5 skipped**. Its **46
  failing paths include zero HR tests**. This run supersedes
  the older 2,159 total in previous acceptance notes; the full-suite gate
  remains failed.
- The final Admin analyzer passed with no issues in **41.6 seconds**. The
  release Web build passed in **83.2 seconds** and its Wasm dry run succeeded.
- The running Admin application was visually inspected on all 12 existing HR
  destinations at the available 1266×713 desktop size in Arabic RTL/light mode.
  HR settings was also checked in English and dark mode. The inspection showed
  rendered loading/empty/form states without activating write controls.
  Compact widths, screen-reader behavior, and every page in all language/theme
  combinations were not verified. A final focused rerun of offboarding,
  document repository/panel, and settings tests passed **23/23**; this resolved
  the concern raised by earlier stale command output about test-load failures.
- The local schema audit found RLS enabled on **26/26 HR tables**, no anon
  executable `admin_hr_*` RPCs, and no direct authenticated/anon HR table
  grants. Restricted-role tests exercise selected branch, employee, document,
  attendance, leave, payroll, and settlement paths; this is not a complete
  role-by-action proof.
- Shared dashboard/directory/component golden tests passed **17/17**. Arabic
  dashboard and directory patterns at 900×500 and 1200×500 were visually
  inspected. The live HR destination review above is separate from those shared
  component goldens.
- Production was not written, migrated, deployed, or used for synthetic workflow
  tests. This continuation did perform read-only project/catalog inspection; it
  did not read employee rows or Auth user records.

## Connected Supabase read-only verification (2026-12-22)

- The connected project is `cofee-resturant-new-app`, ref
  `webzzasosevzymftgszn`, in `ap-northeast-2`, status `ACTIVE_HEALTHY`, on
  PostgreSQL 17.11. This is the Production project named in `AGENTS.md`.
- The remote migration ledger contains **520** rows and **40** HR-named entries.
  The current local migration directory contains **565** numbered files and
  **37** HR-named files. **28** local HR versions have no exact remote version;
  four same-named HR migrations use different local and remote versions; **27**
  remote HR migration names have no matching local file. This is a ledger/source
  mismatch, not evidence that migrations are pending or safe to apply.
- The connected `hr` schema has **28/28** tables with RLS enabled, no forced RLS,
  no HR policies, and **0** direct table grants to `anon`, `authenticated` or
  `PUBLIC`. Its access design is RPC-only. The public catalog contains 116 HR
  RPC overloads: all are `SECURITY DEFINER`, executable by `authenticated`, not
  executable by `anon`, and have a configured `search_path`. Catalog inspection
  is not a substitute for calling every operation with real restricted roles.
- Source inspection of the deployed helpers confirms an active `auth.uid()` to
  staff mapping, permission checks, and employee/branch scope checks. No
  synthetic Auth identities were created and no restricted-role end-to-end
  calls were made against Production.
- The private Storage bucket is `hr-private-documents`, `public=false`, with a
  20 MiB limit and PDF/JPEG/PNG allowlist. Its authenticated read, insert and
  incomplete-upload cleanup policies call HR access helpers. No object bytes
  were read or changed, and no real signed URL or Storage transfer was tested.
- The Admin client’s previous employee-document bucket and RPC names did not
  match this deployed contract. The client now uses the live begin/upload/
  complete, path/signed-URL, expiry and archive contracts, and local unit tests
  cover those calls. Further definition inspection found that the deployed
  list RPC returns a JSON array directly and does not return version fields.
  The repository now accepts that direct array and its local wrapped response,
  preserves `ready`, and avoids inferring versions or supersession. Employee
  document UI read/write controls use the deployed `hr.operations.read/manage`
  permissions, and the Admin role editor now localizes the four remote
  operations/organization permission codes. The local migration
  `20261221200000_hr_private_employee_documents.sql` still describes a different
  10 MiB `hr-employee-documents` bucket and incompatible metadata schema. A new
  forward bridge, `20261222110000_hr_employee_documents_deployed_contract_bridge.sql`,
  adds the deployed 20 MiB RPC/Storage contract while retaining legacy paths
  and local version metadata. It is applied and replayed only on isolated local
  PostgreSQL; it has not been applied to Production or verified against a
  remote-shaped database fixture.
  Source-reference metadata is not supported by the deployed RPC/table, and
  version history is not exposed by the deployed API. The UI does not offer a
  reference field or display a fabricated version number.
- **19 RPC names used by current HR repositories are absent from the connected
  public catalog**, including employee-history/case, effective employment,
  versioned settings-policy, and settlement lifecycle operations. Their local
  migrations are not recorded remotely. This leaves those live workflows
  blocked until a reviewed migration plan is safely applied.
- The provider tool surface exposes project, schema, migration and issue
  inspection plus restore, but no backup export/snapshot or recovery drill.
  There is no verified backup or demonstrated restore. Supabase’s current Auth
  security issue list also reports leaked-password protection disabled; no Auth
  configuration was changed.

Production writes and migrations remain blocked: the connected target is
Production, the user’s explicit approval gate has not been cleared, and backup
and recovery are unverified. No application migration was applied remotely.

## Twelve existing destinations

| # | Destination ID | Verified functionality | Live visual check | Remaining acceptance work |
|---:|---|---|---|---|
| 1 | `staff` | Employee file, history/cases and local versioned-document SQL; Admin document client follows the deployed direct-array and two-phase upload RPC contract. | Arabic RTL/light desktop inspected. | Hosted version management is absent from the current RPC/table contract; real Storage upload/download and signed URL isolation; complete field and retention review. |
| 2 | `roles` | Existing permission editor and exact sidebar contract are retained; selected restricted-role paths are tested. | Arabic RTL/light desktop inspected. | Complete action-to-RPC-to-RLS matrix under each supported role and branch. |
| 3 | `hrDashboard` | Authorized headcount query, permission-gated navigation, selected branch context to attendance, and English/Arabic RTL checks. | Arabic RTL/light desktop inspected. | Other source filters, trend definitions, alert queue, compact widths and accessibility review. |
| 4 | `hrSelfService` | Existing self-service attendance and leave flows remain covered. | Arabic RTL/light desktop inspected. | Unified request history and broader cross-module request lifecycle. |
| 5 | `hrAttendance` | Manual attendance requests require independent review, link to created sessions, and reject concurrent overlaps. | Arabic RTL/light desktop inspected. | Full correction, overnight, duplicate-punch, schedule, overtime and authorization matrix. |
| 6 | `hrSchedules` | Schedule, recurring/template flows and localized schedule/leave conflict diagnostics. | Arabic RTL/light desktop inspected. | Complete coverage, rest-period and company policy; branch-by-role and compact visual review. |
| 7 | `hrLeave` | Request/review/cancel, versioned accrual/carryover paths, and schedule conflict visibility. | Arabic RTL/light desktop inspected. | Approved company rules for working days, holidays, expiry, partial days and full operational review. |
| 8 | `hrPayroll` | Employment-period preview eligibility, effective compensation, proration configuration, statement snapshots, adjustments/advances, and tested concurrent claims. | Arabic RTL/light desktop inspected. | Wider financial rounding/reversal/reconciliation evidence, approved policy sources, payment rail and full role matrix. |
| 9 | `hrOffboarding` | Checklist and offboarding flow; settlement approval and payment recording have separate actors. | Arabic RTL/light desktop inspected. | Approved settlement inputs/formula source, idempotent access suspension and broader integration tests. |
| 10 | `hrFinance` | Advances, adjustments, exceptions, and settlement evidence have local database coverage. | Arabic RTL/light desktop inspected. | Full duplicate-effect, cancellation, reversal, reconciliation, and UI/action permission matrix. |
| 11 | `hrCompensation` | Effective-date boundaries and concurrent overlap protection are covered. | Arabic RTL/light desktop inspected. | Full approval lifecycle and interactions with transfers, employment history, and historical payroll. |
| 12 | `hrSettings` | Versioned proration, leave, and manual settlement policy workflows include separate review and self-approval denial. | Arabic RTL/light desktop; English and dark also inspected. | Approved policy sources and broader version/effective-date/audit review for all company rules. |

No destination was added or reordered. Existing route compatibility is preserved
through the existing destination IDs and AdminShell cases.

## Files changed

- Dashboard/navigation and branch context: `app/admin_app/lib/features/hr/dashboard/hr_dashboard_page.dart`, `app/admin_app/lib/features/hr/attendance/presentation/hr_attendance_page.dart`, `app/admin_app/lib/features/shell/presentation/views/admin_shell.dart`, and `app/admin_app/lib/core/locale/app_strings.dart`.
- HR lifecycle, documents, leave, schedules, compensation, payroll, finance, offboarding and settings changes are under `app/admin_app/lib/features/hr/` in the corresponding feature folders.
- HR widget/cubit/repository coverage is under `app/admin_app/test/hr_*`; the connected document RPC contract suite is `app/admin_app/test/hr_employee_document_repository_test.dart`.
- HR database changes are the numbered migrations whose filenames contain `hr_` under `supabase/migrations/`; the two collision fixes are `20261222025000_hr_schedule_leave_conflicts.sql` and `20261222035000_hr_schedule_leave_conflict_diagnostics.sql`.
- SQL and concurrency coverage is under `supabase/tests/hr_*` plus
  `supabase/tests/admin_hr_dashboard_headcount_permission_test.sql`. The new
  deployed-document contract test is
  `supabase/tests/hr_employee_documents_deployed_contract_test.sql`.
- Acceptance and persistent state records are in `docs/hr/` and the HR continuation sections of `docs/autonomous/RESUME.md`, `docs/autonomous/PROJECT_STATE.md` and `docs/autonomous/TASK_BACKLOG.md`.

## Database, payroll and security

- The duplicate migration versions at `20261222020000` and `20261222030000`
  were resolved by giving the HR migrations unique versions between their
  dependencies. A scan of numbered SQL migration filenames reports no duplicate
  versions.
- Migration readiness is **not certified**. The new document bridge was run
  transactionally and replayed against the existing local HR schema; its
  deployed-contract test and the prior document suite passed. The local
  incremental clone has a 499-row ledger with max version `306`; it contains
  none of the newest `20261222...` entries. An earlier disposable PostgreSQL
  17.12 clean replay used a 562-file snapshot with unique versions and applied
  through migration 304, then stopped at
  historical `305_delivery_status_security_completion.sql` because
  `public.admin_delivery_set_status(uuid,text)` was missing. That non-HR
  migration was not skipped or edited. The current local directory has 565
  numbered files, and the clean replay has not been rerun against that current
  set. Clean end-to-end install and upgrade from the connected 520-row ledger
  remain unverified.
- Payroll SQL and concurrent tests verify selected hire/termination boundaries,
  compensation dates, preview/statement consistency, adjustment/advance claims,
  and duplicate generation behavior. These results do not establish every
  financial policy, reversal, payment rail, or external reconciliation path.
- Policy values remain configurable and versioned. No unapproved statutory or
  company-specific financial rule was activated.
- Document metadata, private-bucket definitions, reservation-scoped Storage
  policy checks, size/type matching, out-of-order version completion, and audit
  behavior pass local SQL coverage. The Storage HTTP service is not
  running, so actual object upload/download, expiring signed URLs and byte-level
  access isolation remain unverified.

## Release checks and blockers

| Check | Result |
|---|---|
| HR SQL suites | 16/16 passed on the isolated local database; log: `app/.tmp/hr-sql-final-20261222.log` |
| Payroll/compensation/attendance concurrency | 4/4 two-session scenarios passed |
| HR-focused Flutter suite | **83 passed, 0 failed**; log: `app/.tmp/hr-flutter-focused-final-20261222.log` |
| Full Admin Flutter suite | **1,840 passed, 46 failed, 5 skipped** (1,891 total); 0 failing HR paths; log: `app/.tmp/admin-hrms-final-20261222-rerun.log` |
| Full Admin analysis | PASS; no issues in 41.6 seconds; log: `app/.tmp/admin-hrms-final-analyze-20261222.log` |
| Admin Web release build | **PASS**; completed in 83.2 seconds; Wasm dry run succeeded; log: `app/.tmp/admin-web-release-final-20261222.log` |
| Clean install and prior-ledger upgrade | Clean replay stopped at migration 305 before later migrations; remote upgrade is blocked by ledger/source mismatch |
| Live private Storage and signed URL exercise | Bucket/policies verified read-only; real object transfer and signed URL remain untested |
| All-12 live desktop visual review | PASS for Arabic RTL/light at 1266×713; English and dark theme also checked on HR settings. No write controls were activated. |
| Responsive/accessibility matrix | INCOMPLETE; compact widths, screen-reader behavior, and every page across language/theme combinations remain unverified |
| Production recovery safeguards | Not verified; no production action was taken |

## Master Directive: 32 requirement disposition

| # | Requirement | Status | Evidence or open work |
|---:|---|---|---|
| 1 | Enterprise HRMS delivery | PARTIAL | Operational local workflows exist; production readiness is not established. |
| 2 | Preserve page count, IDs and navigation | PASS locally | Exact ordered 12-ID test and existing destination wiring. |
| 3 | Map the existing implementation and contracts | PARTIAL | HR paths were reviewed; full deployed schema and integration contract matrix remains. |
| 4 | Continue autonomous implementation | IN PROGRESS | Work continued through SQL, payroll, migration and UI changes; open work remains. |
| 5 | Employee lifecycle model | PARTIAL | Effective-dated history and offboarding exist; lifecycle and integration coverage is incomplete. |
| 6 | Operational dashboard and drill-through | PARTIAL | Permission-gated navigation and selected branch context to attendance work; other filters and alerts remain. |
| 7 | Complete employee file | PARTIAL | Employment, case and document panels exist; field, retention and live storage proof remain. |
| 8 | Employment and contract lifecycle | PARTIAL | History and date-based payroll eligibility exist; full contract lifecycle remains. |
| 9 | Attendance and time management | PARTIAL | Maker-checker and concurrent overlap are covered; broad time rules remain. |
| 10 | Workforce scheduling | PARTIAL | Schedule/template and conflict diagnostics exist; approved business policy remains. |
| 11 | Configurable leave | PARTIAL | Versioned workflow exists; legal/company policy approval and edge cases remain. |
| 12 | Effective-dated compensation | PARTIAL | Boundaries and concurrent writes pass; approvals and lifecycle interactions remain. |
| 13 | Enterprise payroll | PARTIAL | Core eligibility, statement, concurrency and claim tests pass; complete reconciliation remains. |
| 14 | HR finance | PARTIAL | Local advance, adjustment and exception paths pass; full reversal/reconciliation remains. |
| 15 | Employee requests and HR operations | PARTIAL | Leave and attendance workflows exist; unified full request lifecycle remains. |
| 16 | Performance and disciplinary records | PARTIAL | Case record workflows and SQL suite exist; full professional lifecycle review remains. |
| 17 | Secure employee documents | PARTIAL | SQL isolation and version metadata pass; live Storage and signed URLs remain unverified. |
| 18 | Offboarding and final settlement | PARTIAL | Separate review/payment gates exist; approved calculation source and integrations remain. |
| 19 | Saudi localization and legal readiness | NOT VERIFIED | No applicability or statutory policy is assumed; approved source review is required. |
| 20 | Versioned HR policy engine | PARTIAL | Proration, leave and manual settlement versions exist; complete policy coverage is open. |
| 21 | Approval workflows and permissions | PARTIAL | Selected self-approval and restricted-role checks pass; full action matrix is open. |
| 22 | Database integrity and security | PARTIAL | 16 SQL suites, concurrency checks and local RLS audit pass; clean/upgrade and hosted audit remain. |
| 23 | Cross-module integrations | PARTIAL | Existing identity/branch links are covered selectively; full integration proof remains. |
| 24 | Professional accessible responsive UX | PARTIAL | All 12 pages were visually reviewed in Arabic RTL/light at 1266×713; settings was additionally checked in English and dark mode. Compact widths, screen-reader behavior and exhaustive combinations remain open. |
| 25 | HR reporting and analytics | PARTIAL | Payroll statement output exists; broader reports and sourced dashboard analytics remain. |
| 26 | Notifications and operational alerts | PARTIAL | Localized diagnostics exist; full alert routing/deduplication remains. |
| 27 | Independent verification | PARTIAL | HR SQL/concurrency/UI checks, full analysis and web build pass; 46 unrelated Admin tests fail. |
| 28 | Mandatory destination count verification | PASS locally | Exact 12 existing IDs and order are asserted. |
| 29 | Persistent technical documentation | PASS locally | HR state, resume, policy and test records are maintained. |
| 30 | Final acceptance | FAIL | Multiple critical, external and local verification items remain. |
| 31 | Execution safety | PASS locally | Isolated database only; no production migration, data access or deployment. |
| 32 | Continue delivery to completion | IN PROGRESS | Continue with local HR gaps; no production completion claim is made. |

The next task is to reconcile the 19 absent remote RPC names and migration drift
with a remote-shaped isolated fixture, then continue restricted-role and
compact/accessibility verification. Clean/upgrade replay, live Storage and
Production recovery remain blockers. Production remains **NO-GO**.
