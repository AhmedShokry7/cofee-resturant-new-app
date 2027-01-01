# HRMS Acceptance Report

## HR reference data branch scope · 2027-01-01

The authoritative ongoing requirement ledger is [HR_FULL_ACCEPTANCE_MATRIX.md](HR_FULL_ACCEPTANCE_MATRIX.md): 29 requirement sections mapped to the 15 ordered implementation phases, with local evidence, access scope, visual proof, gaps and external blockers. The matrix is deliberately independent of the legacy 32-row disposition below.

## Article 101 correction and full traceability · 2027-01-01

HRSD's current Arabic Article 101 sets the workplace-presence maximum at 12 hours/day. The prior local 11-hour interpretation was incorrect and is superseded by `20270101161000`. Corrected boundary/history/audit contracts passed 3/3, the schedule page passed 20/20, and all 40 HR contracts passed. Full captured-state replay applied 693 migrations and passed schema assertions, the selected branch behavior test, concurrency and rollback checks with zero failures. The Admin full-suite/analyze/build evidence is pending a rerun after this correction. Production remains unchanged.

Visual follow-up inspected all 7 existing HR captures against rendered output. The compact dashboard's long donut label was shortened, preserving the complete screen-reader name; the employee-file golden harness now loads the app's Arabic font and suppresses the test debug ribbon. Focused HR UI passed **35/35** and `flutter analyze --no-pub` reported no issues in **114.2s**. The 540-combination destination matrix records the other uncaptured layouts explicitly.

Department reference values are now filtered through the same staff branch-access helper used by HR records. A branch manager fixture verifies it cannot see a department from the other branch. Captured-hosted PostgreSQL replay applied **692** migrations; schema assertions, this focused **1/1** SQL behavior case, configured concurrency tests and rollback checks passed (**Failures: 0**, exit **0**). All **40/40** HR Deno contracts passed. A read-only production comparison confirms the hosted `admin_hr_reference()` body is still unscoped, so this correction is local only and the release remains NO-GO.

## Permission-aware dashboard entry · 2027-01-01

The shell offers the HR dashboard to roles that have at least one supported summary section. Employee-cost, housing, compensation and settings readers remain routed to their own authorized pages and are not sent through an empty dashboard. Focused shell/sidebar tests passed **30/30**; full Admin passed **2212 / 7 skipped**; analysis found no issues (**12.5s**); Web Release built in **72.9s** with the Wasm dry run successful. No backend or production changes.

## Per-worker renewal and housing date clarity · 2027-01-01

The obligations page now shows a localized absolute date and explicit calendar-day urgency for each unpaid renewal. Completed/cancelled records do not display stale overdue warnings. Housing cards clarify monthly rent, the recurring due day, lease end or open-ended term and occupancy start. Focused tests passed **28/28**. Visual goldens were updated for the announced change and reviewed.

## Latest captured-state replay · 2027-01-01

Latest captured-state replay applied all **692** local migrations in isolated PostgreSQL 17.12 and passed schema assertions, the focused branch-reference SQL behavior test, configured multi-session concurrency suites and rollback checks. The report ended with **Failures: 0** and process exit **0**. The preceding full HR/bundle behavior replay applied **691** migrations and passed **23/23** selected behavior cases; SQL fixtures configure an establishment work-hour policy before publishing schedules and a fresh attendance review before payroll approval.

Current Admin Flutter regression passed **2212 tests with 7 skipped**; `flutter analyze --no-pub` reported no issues in **12.5s**. The focused shell/sidebar permission suite passed **30/30**. Focused contracts for migrations 313/314, six staff branch-scope cases and the Article 29 assignment workflow each exited **0**.
Admin Web Release built in **72.9s**, and the Wasm dry run succeeded.

This is local replay evidence only. Production remains **NO-GO**: the read-only live inventory has 616 ledger rows through version 320, 202 local migration versions absent, 136 HR RPC names with 69 absent, and migrations 313/314 absent from the ledger despite exact current body/comment/ACL parity. Five assignment/finance RPCs are absent. Hosted `admin_hr_reference()` still has the unscoped body; the local fix is unreconciled. Employer-specific legal, WPS/bank acceptance and real branch-role validation are still open; no production write or deployment occurred.

## Current continuation checkpoint · 2027-01-01

The local HR workflows include monthly payroll preview/review, WPS file preparation, employee cost planning, housing and renewal obligations, worker overtime consent, and employee-directed overtime assignments. The assignment records worker, branch, date, planned hours and reason; workers can view their own records and acknowledge receipt without implying consent; finance overtime requires a matching assignment and cannot exceed its hours. The 720-hour annual default and separate worker-consent check remain active. Actual employee eligibility and establishment policy remain employer inputs.

The current production acceptance inventory is fresh and read-only: target `rvmrcmxktkfjaknohopv`, PostgreSQL **17.12**, ledger **616 through 320**, and **202** local migration versions absent. The repository scanner counts **136** literal and conditional HR RPC names: **67 present**, **69 absent**, zero signature mismatches, and **56/66** comparable normalized bodies matching. Ten local/hosted bodies differ, including the intentionally branch-scoped `admin_hr_reference()` local version. Five assignment/finance RPCs are absent. Migrations 313/314 remain unledgered despite exact body/comment/ACL parity; authenticated schema `hr` usage is false and the staff-alert relation/publication are absent. HR production remains **NO-GO**; no HR production mutation or deployment occurred.

Latest local verification: **40/40** HR SQL contracts, **230/230** HR Flutter tests, focused Article 29/finance/self-service/schedule suite **68/68**, full Admin **2212 passed / 7 skipped**, clean `flutter analyze --no-pub` (**12.5s**), and Web Release **72.9s** with a successful Wasm dry run. The guarded inventory command is `deno run --allow-read --allow-env --allow-net tools/testing/hr_rpc_surface_preflight.ts`; it uses `BEGIN READ ONLY` and emits catalog/function metadata without credentials or employee rows. Scanner behavior has a separate local contract. See `HR_COMPLIANCE_SOURCES.md`, `HR_PRODUCTION_RPC_RECONCILIATION.md` and the active backlog.

## Historical local acceptance checkpoint · 2027-01-01

The latest permission-navigation continuation passed shell/sidebar tests
**28/28**. A user holding only `hr.cost.read` sees and opens the dashboard and
employee-cost destination; payroll remains hidden. Current local validation
passed **30/30** HR PGlite contracts, **209/209** HR Flutter tests, full Admin
**2185/2185 with 7 skipped**, and full Admin analysis with no issues (**4.7s**).
The local test suite does not prove production role assignments or branch scope.

The follow-up large-text audit expanded compact RTL layout and contrast checks
across the HR screen suite to 200%, while retaining visual baselines at their
documented scales. It found and fixed overflows in attendance, finance,
offboarding and dialogs. Forms stay within the viewport, selected actions
stack, page content scrolls when headers expand, and payroll run details use
one scrollable list. The self-service status badge uses a high-contrast body
text token. A 200% contrast test then exposed a clipped section heading beside
its badge; the shared card header now stacks these elements and the 200%
contrast guideline passes. Fresh HR tests passed **209/209**; full Admin
passed **2185/2185 with 7 skipped**; full Admin analysis reported no issues
(**4.7s**). Manual
TalkBack/VoiceOver, keyboard navigation, physical-device review and exhaustive
visual acceptance remain outstanding.

Historical payroll/branch/cost-planning continuation: all **30/30** HR PGlite contracts pass, and the
rollback-only `hr_payroll_workflow_test.sql` passes on isolated PostgreSQL
17.12. Its synthetic shift includes the required 30-minute break; manually
entered deductions link active employee-specific consent and respect the 50%
aggregate cap. An earlier captured-state replay applied HR migrations through
2840 after seven unrelated prerequisites were explicitly skipped; its overall
schema-ledger assertion failed for that excluded set. A later clean captured
replay applied 679 migrations and passed its assertions, behavior SQL,
concurrency and rollback checks. That run predates the Article 29 migrations;
they pass sequential PGlite contracts, but a fresh PostgreSQL replay is not
available in the current environment because `psql.exe` is absent. The new
employee branch metadata contract exercises migration
211500's directory/file behavior for a shared employee, scoped manager,
all-branch manager and self. The dashboard headcount permission gate also survives the later attendance wrapper; its contract verifies an unauthorized employee gets no aggregate count while their own metrics remain; an out-of-scope branch is rejected. A cost-planning contract checks branch isolation, all-branch visibility, SAR salary plus rent share and renewal reserve, non-SAR incomplete totals, permission denial and ACL. The effective RPC preflight now includes dynamic
forward migrations and reports 54/63 present body matches, resolving the earlier base-212-only employee-directory false positive. This does not change
the production NO-GO: the live migration
ledger/RPC reconciliation, live branch identity checks, bank/Mudad operation,
legal policy approvals and device accessibility gates remain open.

The cost page now labels salary and allowances with their returned currency and keeps rent/renewal reserve in SAR; English USD and compact Arabic RTL cases are covered by widget regressions. The local HR release candidate includes employee and branch-scoped records, payroll and ePS preparation, obligations, cost planning, housing, attendance/schedule audits, and evidence workflows for Articles 91 and 104–106. Article 105 captures establishment-time arrival/return boundaries and limits each approved accumulation period to eight weeks; evidence capture does not establish Ministry approval sufficiency or automatically alter schedule validation. A branch-scoped weekly-rest alert inbox exists locally. The worker's break-freedom response is not independent proof. The latest RPC review confirmed two additional nested branch checks in the live employee RPC, leave-type default preservation and audit snapshots, and equivalent no-service handling in the live/local payroll generators. The exact payroll edge now has a workflow SQL assertion. PostgreSQL 17 is present locally; captured-state replay applied HR migrations through 2840 after seven unrelated prerequisites were explicitly skipped, so the aggregate ledger assertion is not clean.

Historical local verification at this checkpoint, before the Article 29 continuation: **30/30** HR PGlite contracts; cost page **11/11**; HR Flutter **209/209**; full Admin **2187 passed / 7 skipped**; clean full Admin analysis; Web Release with successful Wasm dry run. Its guarded inventory found 616 ledger entries through version 320, **188 local migration versions absent**, and **48/112** direct HR RPC names absent. Effective RPC comparison reported **54/63** body matches after exact dynamic migration patches. Versions 313 and 314 were unledgered; their definitions, comments and authenticated-only ACLs matched local. No HR production migration, deployment or live write occurred. This is retained as checkpoint history; the current inventory and production decision are above.

## Historical no-go decision · 2026-12-22

At that checkpoint the deployed HR backend lacked 22 RPC names and the
acceptance report listed Auth, Storage and migration gaps. Those catalog
counts are historical; use the current read-only ledger preflight above and
the release review for present rollout status.

## Authoritative execution results — 2026-12-22

- The read-only Production ledger contains **532 rows**, including **2
  unnamed** records. The current isolated replay applied **591 migrations**;
  the repository also contains legacy SQL files outside that replay chain.
  The HR migration directory contains **42 HR migration files**. HR drift
  remains **33 absent local version
  IDs**, **27 remote-only migration names**, and **four same-name version
  mismatches**. No history was edited or fabricated.
- A data-free Production-shaped fixture was built from captured catalog
  structure and dependencies. It retains the **28 remote HR tables** and
  **nine remote-only HR tables**; applying **32 of 33** unmatched local HR
  migrations produces **36 HR tables**, all with RLS, and preserves the
  **eight local-only tables**. Local migration
  `314_hr_payroll_missing_employment_preview` was skipped in this fixture
  because the captured live preview function already has that behavior under
  another remote version. This fixture is a structural compatibility check,
  not a Production upgrade or full Auth/Storage clone.
- `hr_current_rpc_contracts_test.sql` passes **22/22 exact local repository
  RPC signatures** on that fixture. The connected Production catalog still
  lacks all 22 names; therefore this result does not claim those contracts are
  deployed.
- A fresh isolated PostgreSQL 17.12 replay applied **591/591 migrations** and
  passed migration/schema assertions. Of **98 SQL test files**, **97 passed**;
  all **19 HR SQL suites passed**. One unrelated Admin AI capacity-boundary
  SQL test failed in the full run. Its focused rerun on the restarted isolated
  database passed, but that does not change the full-run result. The shared
  multi-session replay harness had **0 failures**. The dedicated HR
  payroll/attendance concurrency runner passed **5/5** scenarios, with exact
  duplicate counts and zero synthetic residue.
- Admin Flutter full suite: **1,946 passed, 5 skipped, 0 failed**. `flutter
  analyze`: no issues, **136.7 seconds**. `flutter build web --release`:
  passed, **215.3 seconds**, with a successful easm dry run. Skips are one
  invitation probe, three credential-gated development E2E tests and one
  opt-in welcome golden.
- No Production schema, ledger, Auth, Storage, configuration or employee data
  was written. Production migration readiness and operational readiness are
  **not established**.

The full SQL failure was `tests/admin_ai_learning_index_capacity_forward_test.sql`:
the assertion reported that the dispatcher had not suspended at the capacity
boundary. The focused rerun returned `status=paused`,
`reason=database_size_limit`, `inserted=0`, and exit code 0. This test belongs
to Admin AI rather than HR and was left unchanged.

## Earlier local continuation (superseded)

The local missing-attendance workflow now requires an explicitly selected,
employee-assigned **active** branch. Forward migration
`20261222160000_hr_self_service_active_attendance_branch.sql` filters inactive
branches from the employee list and rejects them on submission. Its SQL
contract also verifies malformed times/reasons, exact duplicate-count
prevention, overlapping-request rejection and overnight intervals. The
isolated PostgreSQL 17.12 replay passed **584/584 migrations in its 18:44:25
UTC+3 snapshot**, **88/88 SQL contracts** including **20 HR contracts**, and
the replay multi-session harness with **0 failures**. A separate HR concurrency run passed **5/5**
two-session scenarios with exact-zero synthetic cleanup. New private document
uploads request `cacheControl='0'` alongside a 90-second signed URL; the
repository test passes, but live HTTP/CDN behavior and existing objects remain
unverified. The picker stays inside `hrSelfService`. No Production migration
or live Auth/Storage request was issued; Production still has the older RPC
signature.

## Verified evidence

- The existing 12 destination IDs and order are preserved. The dashboard now
  opens an existing destination only when the current session may select it.
- The isolated PostgreSQL 17.12 database at `127.0.0.1:55464` passed all 19 HR
  SQL suites in the focused clone run. The latest clean replay also passed all
  19 HR suites. These cover workforce, employment history, employee documents,
  cases, leave, attendance, payroll preview and statements, finance, settlement,
  offboarding, and dashboard authorization.
- After the schedule-template SQL security assertion was made NULL-safe, all
  19 SQL suites passed again, including self-service request history. The
  updated test fails closed when
  `pg_proc.proconfig` is NULL instead of allowing SQL three-valued logic to
  suppress the failure. Log:
  `app/admin_app/.tmp/hr-sql-null-safe-final-20261222.log`.
- The earlier four two-session PostgreSQL scenarios passed; the latest rerun
  passes **5/5** after adding concurrent self-service duplicate prevention.
  Covered cases include same-period payroll generation, cross-period advance
  claims, overlapping compensation dates and attendance corrections.
- The earlier full HR-focused Flutter batch passed **81/81** across 23 files;
  the latest RPC and self-service batch passed **22/22**.
- Employee self-service now opens an attendance correction dialog for an
  existing session or a missing record, requires a reason, previews the
  recorded and proposed times, and submits only changed timestamps to the
  existing correction RPC. It passes the configured HR IANA zone with each
  wall-clock value so PostgreSQL resolves it using the database timezone
  files. The **15/15** focused correction/time-input tests passed. No
  company-approved rule for ambiguous/nonexistent local times is established;
  the database applies its own parser behavior. The local forward migration
  requires an explicitly selected employee-assigned branch for a missing
  record; Production still has the legacy no-branch signature.
- The latest full Admin suite after the Production-shaped fixture work passed
  **1,946 passed, 5 skipped, 0 failed**. The five skips are one live
  invitation probe without `INVITE_TOKEN`, three development Supabase E2E
  tests without their credential variables, and one opt-in welcome golden
  without `GOLDENS=1`. Log:
  `app/admin_app/.tmp/hrms-admin-full-final-20261222-after-schema-fixture.log`.
  The five skips are one live invitation probe without `INVITE_TOKEN`, three
  product E2E tests without development Supabase credentials, and one opt-in
  welcome golden test without `GOLDENS=1`.
- Final full Admin analysis passed with no issues in **136.7 seconds**, exit 0.
  The final Admin eeb release build passed in **215.3 seconds**, exit 0,
  including a successful easm dry run. Logs:
  `app/admin_app/.tmp/hrms-admin-analyze-final-20261222-after-schema-fixture.log`
  and `app/admin_app/.tmp/hrms-admin-web-release-final-20261222-after-schema-fixture.log`.
- The running Admin application was visually inspected on all 12 existing HR
  destinations at the available 1266×713 desktop size in Arabic RTL/light mode.
  HR settings was also checked in English and dark mode. The inspection showed
  rendered loading/empty/form states without activating write controls.
  Compact widths, screen-reader behavior, and every page in all language/theme
  combinations were not verified. The new request-history internal tab was
  checked in Arabic and English widget tests, not in the live desktop capture.
  The newly added missing-attendance branch picker also lacks a readable visual
  capture; widget and repository coverage passed.
  A final focused rerun of offboarding,
  document repository/panel, and settings tests passed **23/23**; this resolved
  the concern raised by earlier stale command output about test-load failures.
- The local schema audit found RLS enabled on **27/27 HR tables**, no anon
  executable `admin_hr_*` RPCs, and no direct authenticated/anon HR table
  grants. Restricted-role tests exercise selected branch, employee, document,
  attendance, leave, payroll, and settlement paths; this is not a complete
  role-by-action proof.
- The local missing-session correction RPC requires an explicit
  employee-assigned branch. Deploying it to Production remains blocked by
  migration reconciliation and recovery gates. A company rule for
  nonexistent/repeated wall-clock times remains open. The app passes the
  configured IANA zone to PostgreSQL; it does not claim client-side gap/fold
  disambiguation.
- The schedule-template read RPC inherited PostgreSQL `PUBLIC EXECUTE`. New
  forward migration `20261222120000_hr_schedule_templates_rpc_grants.sql`
  revokes public/anon execution from all three template RPCs and explicitly
  grants authenticated execution. Its updated SQL contract invokes the read
  RPC under `SET ROLE anon` and confirms denial, then checks authenticated
  access, `SECURITY DEFINER`, and empty `search_path`.
- The HR dashboard's tappable metric controls now expose a single named
  screen-reader button with its localized metric value; legend and bar rows
  meet the design system's 44 dp minimum hit height. The Semantics regression
  test verifies the name, button role and tap action.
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
- The latest read-only ledger query returned **532** remote rows, including
  two unnamed versions and **40** HR-named entries. The current local
  migration directory contains **42** HR migration files; the fresh replay
  applied **591** migrations. Since the prior **590-migration** replay, one
  Customer subscription migration was added. **33** local HR
  version IDs are absent remotely; four same-named HR migrations use different
  local and remote versions; **27** remote HR migration names have no matching
  local file. The four version mismatches are `admin_hr_recurring_schedules`
  (local `20261220092506`, remote `20261220093409`),
  `admin_hr_schedule_patterns` (local `20261220103000`, remote
  `20261220095428`), `admin_hr_attendance_manual_entries` (local `313`, remote
  `20261220131450`), and `hr_payroll_missing_employment_preview` (local `314`,
  remote `20261220132902`). This is a ledger/source mismatch, not evidence
  that migrations are pending or safe to apply.
- The connected `hr` schema has **28/28** tables with RLS enabled, no forced RLS,
  no HR policies, and **0** direct table grants to `anon`, `authenticated` or
  `PUBLIC`. Its access design is RPC-only. A scoped public-catalog count found
  116 overloads named `admin_hr_*` or `hr_*`. The 91 `admin_hr_*` overloads are
  all `SECURITY DEFINER`, authenticated-executable, anon-inexecutable, and have
  an empty `search_path`. Catalog inspection is not a substitute for calling
  every operation with real restricted roles.
- None of the **22 local HR repository RPC names** are present in the current
  remote catalog, including `hr_my_requests()` and the two missing-attendance
  branch-selection RPCs. The local code and migrations therefore cannot be
  treated as active Production contracts.
- Remote `hr.organization_assignments` has `effective_from` and `effective_to`;
  local `identity.staff_roles`, used by the self-service branch RPC, has no
  effective-date columns. No verified contract establishes that organization
  assignments are the role authorization source, so the mapping remains open.
- The live and isolated HR table sets differ. Nine remote tables are absent
  locally: `employee_assets`, `employee_contract_revisions`,
  `employee_contracts`, `document_retention_policies`, `notifications`,
  `notification_preferences`, `organization_assignments`,
  `organization_departments`, and `organization_positions`. Eight local tables
  are absent remotely: `employee_case_records`, `employee_document_events`,
  `employee_settlements`, `employment_change_history`, `leave_accrual_runs`,
  `leave_policy_versions`, `payroll_proration_policy_versions`, and
  `settlement_policy_versions`. This prevents treating the clean local replay
  as an upgrade rehearsal for the deployed schema.
- Source inspection of the deployed helpers confirms an active `auth.uid()` to
  staff mapping, permission checks, and employee/branch scope checks. No
  synthetic Auth identities were created and no restricted-role end-to-end
  calls were made against Production.
- The private Storage bucket is `hr-private-documents`, `public=false`, with a
  20 MiB limit and PDF/JPEG/PNG allowlist. Its authenticated read, insert and
  incomplete-upload cleanup policies call HR access helpers. No object bytes
  were read or changed, and no real signed URL or Storage transfer was tested.
  New client uploads request `cacheControl='0'` so cached responses do not
  extend the client's 90-second signed URL lifetime. That path is unit-tested
  only; existing object cache metadata and live CDN behavior are unverified.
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
  and local version metadata. It was replayed in isolated PostgreSQL and the
  Production-shaped fixture; it has not been applied to Production or proven
  with a real Storage HTTP transfer.
  Source-reference metadata is not supported by the deployed RPC/table, and
  version history is not exposed by the deployed API. The UI does not offer a
  reference field or display a fabricated version number.
- **22 RPC names used by current HR repositories are absent from the connected
  public catalog**, including employee-history/case, effective employment,
  versioned settings-policy, and settlement lifecycle operations. Their local
  migrations are not recorded remotely. This leaves those live workflows
  blocked until a reviewed migration plan is safely applied.
  Exact absent signatures by base name are:
  `admin_hr_apply_leave_accrual`, `admin_hr_approve_leave_policy`,
  `admin_hr_approve_payroll_proration_policy`,
  `admin_hr_approve_settlement_policy`, `admin_hr_create_employee_case`,
  `admin_hr_employee_case_records`, `admin_hr_employment_history`,
  `admin_hr_leave_policy_history`, `admin_hr_pay_employee_settlement`,
  `admin_hr_payroll_proration_policies`,
  `admin_hr_prepare_employee_settlement`, `admin_hr_resolve_employee_case`,
  `admin_hr_review_employee_settlement`, `admin_hr_save_employment_effective`,
  `admin_hr_save_leave_policy_draft`, `admin_hr_save_payroll_proration_draft`,
  `admin_hr_save_settlement_policy_draft`,
  `admin_hr_settlement_policies_for_case`,
  `admin_hr_settlement_policy_history`, `hr_my_requests()`,
  `hr_my_attendance_branches()`, and
  `hr_request_missing_attendance(uuid,timestamptz,timestamptz,text)`.
- The Production-shaped structural fixture now passes **22/22 exact local
  repository RPC signatures** after applying 32 of 33 absent local HR version
  IDs; local 314 is the semantic alias described above. This does not install
  those RPCs in Production.
- Supabase branch listing returns default `main` with both `project_ref` and
  `parent_project_ref` equal to Production `webzzasosevzymftgszn`; it is not an
  independent development database. The SQL tool accepts only `project_id`.
  No SQL was run against that same Production project through the branch list.
- The connected migration names were compared against local files and all
  reachable Git history after fetching `origin`; source for the 27 remote-only
  HR migration names was not found. No migration history was fabricated.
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
| 4 | `hrSelfService` | Attendance/leave flows plus self-scoped leave and correction history, reviewed metadata, retryable errors and empty state. | Existing destination desktop inspected; new internal tab covered by Arabic/English widget tests. | Real hosted RPC flow, correction submission lifecycle, compact layout capture. |
| 5 | `hrAttendance` | Manual attendance requests require independent review, link to created sessions, and reject concurrent overlaps. | Arabic RTL/light desktop inspected. | Full correction, overnight, duplicate-punch, schedule, overtime and authorization matrix. |
| 6 | `hrSchedules` | Schedule, recurring/template flows and localized schedule/leave conflict diagnostics. | Arabic RTL/light desktop inspected. | Complete coverage, rest-period and company policy; branch-by-role and compact visual review. |
| 7 | `hrLeave` | Request/review/cancel, versioned accrual/carryover paths, and schedule conflict visibility. | Arabic RTL/light desktop inspected. | Approved company rules for working days, holidays, expiry, partial days and full operational review. |
| 8 | `hrPayroll` | Employment-period preview eligibility, effective compensation, proration configuration, statement snapshots, adjustments/advances, and tested concurrent claims. | Arabic RTL/light desktop inspected. | eider financial rounding/reversal/reconciliation evidence, approved policy sources, payment rail and full role matrix. |
| 9 | `hrOffboarding` | Checklist and offboarding flow; settlement approval and payment recording have separate actors. | Arabic RTL/light desktop inspected. | Approved settlement inputs/formula source, idempotent access suspension and broader integration tests. |
| 10 | `hrFinance` | Advances, adjustments, exceptions, and settlement evidence have local database coverage. | Arabic RTL/light desktop inspected. | Full duplicate-effect, cancellation, reversal, reconciliation, and UI/action permission matrix. |
| 11 | `hrCompensation` | Effective-date boundaries and concurrent overlap protection are covered. | Arabic RTL/light desktop inspected. | Full approval lifecycle and interactions with transfers, employment history, and historical payroll. |
| 12 | `hrSettings` | Versioned proration, leave, and manual settlement policy workflows include separate review and self-approval denial. | Arabic RTL/light desktop; English and dark also inspected. | Approved policy sources and broader version/effective-date/audit review for all company rules. |

No destination was added or reordered. Existing route compatibility is preserved
through the existing destination IDs and AdminShell cases.

## Files changed

- Dashboard/navigation and branch context: `app/admin_app/lib/features/hr/dashboard/hr_dashboard_page.dart`, `app/admin_app/lib/features/hr/attendance/presentation/hr_attendance_page.dart`, `app/admin_app/lib/features/shell/presentation/views/admin_shell.dart`, and `app/admin_app/lib/core/locale/app_strings.dart`.
- HR lifecycle, documents, leave, schedules, compensation, payroll, finance, offboarding and settings changes are under `app/admin_app/lib/features/hr/` in the corresponding feature folders.
- Self-service request history and attendance correction submission are implemented in `app/admin_app/lib/features/hr/self_service/`; the IANA time-zone conversion helper is `hr_business_time.dart`. English/Arabic strings are in `app/admin_app/lib/core/locale/app_strings.dart`; repository, page, and time-zone tests are in `app/admin_app/test/hr_self_service_repository_test.dart`, `hr_self_service_page_test.dart`, and `hr_business_time_test.dart`.
- HR widget/cubit/repository coverage is under `app/admin_app/test/hr_*`; the connected document RPC contract suite is `app/admin_app/test/hr_employee_document_repository_test.dart`.
- HR database changes are the numbered migrations whose filenames contain `hr_` under `supabase/migrations/`; the two collision fixes are `20261222025000_hr_schedule_leave_conflicts.sql` and `20261222035000_hr_schedule_leave_conflict_diagnostics.sql`.
- Latest local replay/security corrections include
  `304b_delivery_legacy_service_rpc_compatibility.sql`,
  `20261220102950_hr_shift_templates_local_baseline_reconciliation.sql`,
  `20261222110000_hr_employee_documents_deployed_contract_bridge.sql`, and
  `20261222120000_hr_schedule_templates_rpc_grants.sql`, and
  `20261222120538_hr_self_service_request_history.sql`. These were verified
  only on isolated PostgreSQL and were not applied to the connected project.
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
- Migration readiness is **not certified for the connected Production
  ledger**. The latest fresh isolated PostgreSQL 17.12 replay applied
  **591/591** files and passed schema assertions. The SQL test run passed
  **97/98 files**, including all **19 HR SQL suites**; one unrelated Admin AI
  capacity test failed in the full run and passed in a focused rerun. The
  shared multi-session harness had **0 failures**. The dedicated HR
  concurrency runner passed **5/5**.
  A separate Production-shaped fixture replay applied 32 of 33 absent local
  HR IDs and passed the exact 22/22 local repository RPC contract. Neither is
  a rehearsal from the current **532-row Production ledger**. The captured ACL
  fixture is required by the isolated replay because of historical notification
  grants. Historical migration 305 stays unchanged and unskipped; local
  compatibility migration `304b_delivery_legacy_service_rpc_compatibility.sql`
  restores its captured service-only overload. No safe upgrade from Production
  has been demonstrated.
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
| HR SQL suites | **19/19** HR suites passed in the 591-migration clean replay. The complete SQL set was **97/98** because one unrelated Admin AI capacity test failed once and passed in a focused rerun. The remote-shaped fixture passed **22/22** exact repository RPC signatures. |
| Payroll/compensation/attendance concurrency | 5/5 two-session scenarios passed; concurrent missing-attendance claims leave exactly one pending row and zero synthetic residue |
| HR-focused Flutter suite | Earlier **81/81** across 23 files; latest RPC and self-service batch passed **22/22**. |
| Full Admin Flutter suite | **1,946 passed, 5 skipped, 0 failed**. Skips are the live invitation probe, three credential-gated development E2E tests, and opt-in welcome golden. Log: `app/admin_app/.tmp/hrms-admin-full-final-20261222-after-schema-fixture.log` |
| Full Admin analysis | **PASS**, no issues in **136.7 seconds**, exit 0; log: `app/admin_app/.tmp/hrms-admin-analyze-final-20261222-after-schema-fixture.log` |
| Admin eeb release build | **PASS**, **215.3 seconds**, exit 0; easm dry run succeeded; log: `app/admin_app/.tmp/hrms-admin-web-release-final-20261222-after-schema-fixture.log` |
| Admin `integration_test/` directory | **NOT RUN**; it contains device-only image compression and live Supabase assistant workflows, including product create/cancel flows. No device session or live Production write test was used for HR acceptance. |
| Clean install and prior-ledger upgrade | Clean replay passed **591/591 migrations** and schema assertions; SQL behavior files were **97/98**. Production-shaped fixture applied **32/33** absent local HR version IDs; local `314` is a semantic alias of behavior already present remotely under another version. Production-ledger upgrade remains unverified. |
| Shared multi-session replay harness | **0 failures**. Dedicated HR concurrency runner: **5/5** scenarios passed. |
| Live private Storage and signed URL exercise | Bucket/policies verified read-only; real object transfer and signed URL remain untested |
| All-12 live desktop visual review | All 12 existing destinations rendered and were inspected in Arabic RTL/light at 1266×713; English and dark theme were also checked on HR settings. This is partial visual evidence, not exhaustive page × language × theme acceptance. |
| Responsive/accessibility matrix | INCOMPLETE; compact widths, screen-reader behavior, and every page across language/theme combinations remain unverified |
| Production recovery safeguards | Not verified; no production action was taken |

## Master Directive: 32 requirement disposition

| # | Requirement | Status | Evidence or open work |
|---:|---|---|---|
| 1 | Enterprise HRMS delivery | PARTIAL | Operational local workflows exist; production readiness is not established. |
| 2 | Preserve original IDs and navigation | PASS locally | All original 12 IDs remain in order; current inventory has 15 entries after adding three separately permission-gated HR operating workflows. |
| 3 | Map the existing implementation and contracts | PARTIAL | HR paths were reviewed; full deployed schema and integration contract matrix remains. |
| 4 | Continue autonomous implementation | IN PROGRESS | Work continued through SQL, payroll, migration and UI changes; open work remains. |
| 5 | Employee lifecycle model | PARTIAL | Effective-dated history and offboarding exist; lifecycle and integration coverage is incomplete. |
| 6 | Operational dashboard and drill-through | PARTIAL | Permission-aware dashboard shortcuts are limited to roles with a supported summary; obligation and attendance links preserve selected branch context. Other source filters and alerts remain. |
| 7 | Complete employee file | PARTIAL | Employment, case and document panels exist; field, retention and live storage proof remain. |
| 8 | Employment and contract lifecycle | PARTIAL | History and date-based payroll eligibility exist; full contract lifecycle remains. |
| 9 | Attendance and time management | PARTIAL | Maker-checker and concurrent overlap are covered; broad time rules remain. |
| 10 | Workforce scheduling | PARTIAL | Schedule/template and conflict diagnostics exist; approved business policy remains. |
| 11 | Configurable leave | PARTIAL | Versioned workflow exists; legal/company policy approval and edge cases remain. |
| 12 | Effective-dated compensation | PARTIAL | Boundaries and concurrent writes pass; approvals and lifecycle interactions remain. |
| 13 | Enterprise payroll | PARTIAL | Core eligibility, statement, concurrency and claim tests pass; complete reconciliation remains. |
| 14 | HR finance | PARTIAL | Local advance, adjustment and exception paths pass; full reversal/reconciliation remains. |
| 15 | Employee requests and HR operations | PARTIAL | Self-scoped history now shows leave/correction status, periods/times, reasons and review notes; request submission and broader lifecycle remain. |
| 16 | Performance and disciplinary records | PARTIAL | Case record workflows and SQL suite exist; full professional lifecycle review remains. |
| 17 | Secure employee documents | PARTIAL | SQL isolation and version metadata pass; live Storage and signed URLs remain unverified. |
| 18 | Offboarding and final settlement | PARTIAL | Separate review/payment gates exist; approved calculation source and integrations remain. |
| 19 | Saudi localization and legal readiness | NOT VERIFIED | No applicability or statutory policy is assumed; approved source review is required. |
| 20 | Versioned HR policy engine | PARTIAL | Proration, leave and manual settlement versions exist; complete policy coverage is open. |
| 21 | Approval workflows and permissions | PARTIAL | Selected self-approval and restricted-role checks pass; full action matrix is open. |
| 22 | Database integrity and security | PARTIAL | The latest captured-hosted replay applied 692 migrations, passed schema assertions, the focused branch-reference SQL case, and configured concurrency/rollback suites (Failures: 0); all 40/40 HR Deno contracts pass. The preceding broad replay passed 23/23 selected HR/bundle behavior tests. The 202-version production ledger gap and real hosted permission proof remain. |
| 23 | Cross-module integrations | PARTIAL | Existing identity/branch links are covered selectively; full integration proof remains. |
| 24 | Professional accessible responsive UX | PARTIAL | Obligation/housing focused checks passed 28/28; dashboard/route permission checks passed 30/30; the full Admin suite passed 2212 with 7 skipped. Earlier compact Arabic RTL/dark 200% tests cover obligations, employee costs and housing. Manual screen-reader/keyboard/switch and broad LTR desktop/physical-device review remain open across HR. |
| 25 | HR reporting and analytics | PARTIAL | Payroll statement output exists; broader reports and sourced dashboard analytics remain. |
| 26 | Notifications and operational alerts | PARTIAL | A local, private, branch-scoped weekly-rest inbox now routes/deduplicates for schedule readers, supports Realtime refresh and mark-read, and has passed the dedicated PGlite contract. Hosting deployment and any push/email channel remain unverified. |
| 27 | Independent verification | PARTIAL | Full Admin passed 2212 tests with 7 skipped; analysis found no issues in 12.5s; Web Release built in 72.9s with Wasm dry run success. The 692-migration replay passed its focused behavior test and concurrency/rollback suites. Credential-gated integrations and Admin device tests were not run. |
| 28 | Mandatory destination inventory verification | PASS locally | Exact 15 current IDs and order are asserted, including preservation of the original 12. |
| 29 | Persistent technical documentation | PASS locally | HR state, resume, policy and test records are maintained. |
| 30 | Final acceptance | FAIL | Multiple critical, external and local verification items remain. |
| 31 | Execution safety | PASS locally | Isolated database only; no production migration, data access or deployment. |
| 32 | Continue delivery to completion | IN PROGRESS | Continue with local HR gaps; no production completion claim is made. |

The Production-shaped fixture and local RPC contract reconciliation are now
complete. Continue executable local workflow, restricted-role, reporting and
compact/accessibility work against the documented 15-destination inventory.
Remote deployment remains blocked by the missing backup/restore proof and
independent development target, unreconciled sources for 27 remote-only
migration names, four version mismatches, missing live Auth/Storage
verification, and required Production authorization. Production remains
**NO-GO**.

## Latest local continuation — Article 91 notice delivery proof

Migration 20261231280000_hr_article91_notice_delivery_evidence.sql is local only. Finance reviewers must record actual notice date/method and link active same-employee private delivery proof before the legacy deduction path can proceed; the database guard prevents direct bypass. The worker sees the recorded method and may confirm receipt, which is not agreement. This workflow does not send notice or calculate the legal deadline. Full HR verification passed 23/23 PGlite contracts, 170/170 Flutter tests, Admin analyze and eeb Release including the easm dry run. Production remains unchanged: latest read-only preflight found 616 ledger rows through version 320, 183 local versions absent, and 313/314 absent from the ledger. See autonomous HR release review for open gates.

## Verification checkpoint · 2026-12-31 · Article 91 delivery proof

After adding the finance repository RPC tests and correcting the constructor lint, the latest local results are: HR Flutter **172/172**, HR PGlite SQL contracts **23/23**, `flutter analyze --no-pub` with no issues, and `flutter build web --release --no-pub` successful in **109.3 seconds**, including a successful easm dry run. `git diff --check` passed for the reviewed HR implementation and docs; Git only reported expected LF-to-CRLF notices. Production remains unchanged. The local migration remains unreconciled with the production ledger; open legal, ePS/Mudad, identity, notification, evidence and comprehensive visual acceptance gates remain listed above.

### Employee-file accessibility stage · 2026-12-31

Added real compact Arabic RTL at 200% text-scale accessibility coverage for employee documents, employee cases, employment history and the 9-tab employee-file dialog. The test found a responsive header overflow in the documents panel and a 40×40 close target in shared dialog chrome; the documents header now stacks on narrow screens, and the shared close control provides a 48×48 target. Intentional goldens for the shared dialog and table picker were updated to reflect that target-size decision.

Verification after those changes: all HR Flutter tests passed **176/176**; full Admin Flutter regression passed **2148/2148** with **7 skipped**; full Admin analysis reported no issues; Admin eeb Release build succeeded in **96.2 seconds**, including the easm dry run. The latest HR SQL contract run remains **23/23**; these UI-only changes did not alter migrations or contracts. `git diff --check` is recorded after the file review below.


## Verification update · 2026-12-31

After the Realtime schema privilege correction, full Admin tests passed **2149/2149** with **7 skipped**, Admin analysis reported no issues, all **24/24** HR PGlite contracts and **19/19** focused schedules/attendance tests passed, and eeb Release build completed with observed exit code 0. The latest read-only preflight found 616 ledger rows through version 320 and 185 local migration versions absent; migrations 313/314 remain absent from ledger. No production change or hosted Realtime test occurred. This remains a local release candidate, not production acceptance.


## Article 104 local evidence update · 2026-12-31

Added branch-scoped, audited evidence for a Friday substitute: actual Labour Office notice date/reference, active same-employee private file, non-Friday day, effective period with overlap protection, active branch and a religious-duty arrangement confirmation. Arabic/English schedules UI appears only with schedule-manage and employee-read permissions. It neither submits nor proves receipt of the external notice; 24-hour weekly rest remains required. SQL contract and all HR contracts **25/25**, schedules page tests **14/14**, full Admin suite **2150/2150** with **7 skipped**. eeb Release and post-fix analyzer pending. Article 105/106 and production gates remain open.

### Article 105 evidence capture · 2026-12-31

Local only. Schedule managers with employee-read scope can record an Article 105 evidence packet for an active in-scope employee: remote locality, period at most 56 days, active same-employee signed worker-agreement and Ministry-approval documents, Ministry reference and continuous-work confirmation. Server-side advisory locking rejects overlaps and applies the eight-week limit per approval (not as a lifetime cumulative sum); branch and staff scope are repeated in the RPC, table access is revoked and writes are audited. Arrival/return time boundaries and their business timezone handling were added in the later correction below. The interface does not assert legal eligibility, deliver a Ministry application or change the weekly-rest schedule guard. Full local verification for this original capture stage: 26 HR contract scripts exited 0, schedules 15/15, Admin regression 2151/2151 with 7 skipped, analyzer clean, Web Release 94.3 seconds with Wasm dry run. No production change. Article 106, external approval validation, migration reconciliation, live identity/WPS/Mudad and real-device verification remain open.

### Article 106 evidence capture · 2026-12-31

Local-only evidence workflow covers the four Article 106 categories, with employee-linked case-specific evidence, date window, exception-day count, reason and reference. Server enforces scope, overlap, ACL and audit; annual operations aggregate to at most 30 days per employee/calendar year. The UI explains the 10-hour daily, 60-hour weekly and 24-hour rest limits and does not change the normal schedule guard. The record does not prove the case qualifies legally or activate an exception. Final local checks: 27/27 HR SQL contracts, schedule tests 17/17, Admin regression 2153/2153 (7 skipped), analyzer clean in 140.1s, Web Release 94.9s with Wasm dry run. No production migration or deployment.

## HR destination authorization continuation · 2026-12-31

Documented the current 15-entry HR inventory (the original 12 IDs plus obligations, employee-cost planning and housing) and added the three read permissions to the dashboard destination's OR gate. Read access does not grant write/manage access. The sidebar test now checks both the 15-ID order and these permissions. Focused obligations/costs/housing/dashboard tests passed **23/23**; sidebar passed **10/10**; `flutter analyze --no-pub` reported no issues in **91.1s**; full Admin tests passed **2154/2154**, with **7 skipped**; `git diff --check` passed. The broader responsive/accessibility review of the added pages remains open. No production migration, deployment or live identity test occurred.

## HR destination accessibility · 2026-12-31

The 200% compact test exposed vertical overflow in the obligations header and employee-cost header. Replaced column-plus-expanded-list layouts in obligations, costs and housing with a vertically scrollable sliver composition. Added descriptive cost-date tooltip and a dark-theme contrast-safe action color. At 320×640, Arabic RTL/dark/200% all three pages pass contrast, Android target-size and labeled-action matchers; 1440×900 English LTR checks also pass. Focused tests: **21/21**. `flutter analyze --no-pub`: clean in **14.7s**. Full Admin tests: **2160/2160**, **7 skipped**. `flutter build web --release --no-pub`: succeeded in **94.0s**, Wasm dry run succeeded. Manual TalkBack/VoiceOver, keyboard/switch and physical-device testing is still open; no production operations occurred.

## HR 313/314 and branch-scope checkpoint · 2026-12-31

Strengthened the local 313 test for inactive branch, pending-only workflow, active branch and authenticated-only ACL; strengthened 314 to execute missing-employment, missing-compensation and covered-employee cases and assert the contract comment. Verified all **27/27** HR PGlite contracts. Re-ran the narrow read-only production preflight: target is `rvmrcmxktkfjaknohopv`, ledger 616 through version 320, 188 local versions missing, 313/314 absent. 313 side effects/body/ACL match; 314 body MD5/ACL match but comment differs. No production changes were made.

## HR Article 105 boundary and timezone correction · 2026-12-31

Removed the erroneous lifetime sum of accumulated weeks across non-overlapping approvals. The eight-week cap applies per approval period; the contract proves a later one-week period succeeds after an earlier eight-week period. Article 105 travel date-times are entered as establishment-local wall time, resolved through `hr.business_time_zone()` (Asia/Riyadh fallback), and stored as absolute instants. Server checks order, effective-period local dates and a 56-day elapsed maximum. Full local verification: HR PGlite **27/27**, HR Flutter **199/199**, schedules **17/17**, full Admin **2175/2175** with **7 skipped**, analyzer clean in **98.1s**, Web Release **91.4s** with Wasm dry run. No production write/deployment. Ministry approval validity, application of approved exceptions, 313/314/188-entry migration reconciliation, bank/Mudad processing, live identity/Realtime and physical accessibility checks remain open.

## HR migrations 313/314 final reconciliation · 2027-01-01

A fresh guarded read-only preflight confirmed 313 and 314 are absent from the production migration ledger. Migration 313 bodies, side effects/comments and authenticated-only ACLs match local. Migration 314 body hash, exact live comment, and authenticated-only ACL now match after aligning the local migration and exact-comment contract to the observed live text. Local contracts passed for 313, 314 and all six staff branch-scope cases. No production write or ledger repair occurred. Production acceptance remains blocked by the full ledger and RPC gaps, live role checks, company/legal policy, external bank/Mudad and physical accessibility verification.

Current guarded preflight also counts **189** local migration versions absent from the 616-row production ledger (including 313 and 314); older checkpoints in this report record earlier counts. The exact 314 comment now matches live, but the missing ledger entry remains unresolved.

Latest local continuation: all **39** `hr_*_contract.ts` scripts passed. Captured-state replay passes the Zurich cutover migrations and the notification overload migration after correcting its optional drop. The full replay remains blocked at `20261231210000_product_tax_engine.sql`: the existing `snapshot_order_tax()` source-anchor guard does not match the function definition produced by `20261124104637_phase13_isolated_test_tax_snapshots.sql`. No tax guard was changed and no production write occurred. See [HR_RELEASE_REVIEW.md](../autonomous/HR_RELEASE_REVIEW.md) for the exact scope.

Latest local acceptance evidence: captured-state replay applied **679** migrations with all schema assertions passing, **20/20** selected HR/bundle SQL behavior tests, and the full concurrency/rollback section passing (**Failures: 0**). HR PGlite contract scripts passed **39/39**. The product-tax snapshot source guard accepts the two known migrated function shapes and rejects unknown shapes; captured Zurich fixtures run only in isolated local PostgreSQL and their synthetic design rows are cleaned after the precondition test. This closes the local full-chain replay gate, not production acceptance. Production still lacks the ledger entries and many required HR RPCs and schema capabilities, and live-role, policy, external WPS/bank, and device-accessibility evidence is absent.

Historical preflight after local replay: 616 ledger rows through `320`, 189 local versions absent, and no ledger rows for 313/314 despite exact body/comment/ACL parity. Authenticated HR schema USAGE was false; `public.hr_staff_alerts` and its Realtime publication were absent. The current inventory is recorded in the opening checkpoint above. This was a target-pinned read-only transaction and rolled back. Production rollout remains NO-GO.

Latest UI accessibility evidence: wide and compact HR sidebar navigation now announce one labeled selected button and pass Tab/Enter widget tests. Full Admin passed 2187 tests with 7 skipped, analysis is clean, and Web Release built with Wasm dry run. No Android or iOS device is connected; physical TalkBack/VoiceOver and mobile keyboard/switch checks remain open.

## Local Article 29 overtime assignment acceptance · 2027-01-01

PASS locally: manager-issued assignment includes worker, branch, date, planned hours and reason; worker can view own assignments and acknowledge receipt; acknowledgement is not consent; finance adjustment requires same-worker/date assignment and is capped at assigned hours. Branch and RPC-only access are covered by SQL contracts. Existing worker-consent and 720-hour annual-default guards remain independent. Evidence: **40/40** HR Deno contracts, **230/230** HR Flutter tests, focused UI/repository tests **68/68**, full Admin **2208 passed / 7 skipped**, clean `flutter analyze --no-pub`, Web Release **79.5s** with Wasm dry run passed.

NOT ACCEPTED for production: migrations are local and have not been reconciled/deployed; latest guarded inventory has 201 local migration versions absent from the ledger, 313/314 missing from the ledger, 69/136 HR RPC names absent, no authenticated `hr` schema usage and no staff-alert relation/publication. Actual establishment activity and employee eligibility evidence, approved employer policies, live branch identities, WPS/Mudad/bank processing and physical mobile accessibility remain unverified. Production stays NO-GO.
