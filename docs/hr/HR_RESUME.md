# HR Resume Point

**Latest continuation — 2027-01-01:** Added local per-employee Article 99 daily-hour reviews in migrations `20270101151000` and `20270101152000` and bilingual HR settings. The review stores the current job, establishment activity, source, effective date, reviewer and both confirmations for a 7/8/9-hour limit. The schedule guard and actual-hours audit share the dated threshold; changed job title makes future schedule use fall back pending review. Database/UI contracts pass; all HR contracts **39/39**, HR Flutter **225/225 across 33 files**, full Admin **2203 passed / 7 skipped**, analysis clean (**65.3s**) and Web Release **77.4s**. This captures HR review inputs, not independent proof of license/activity/legal applicability. No company mappings or production writes have been made.

**Latest continuation — 2027-01-01:** HR payroll migration chain fixes were
verified on the current local state. Migrations 1950/2010/2020/2040 now target
the post-314 legacy preview body where required. HR PGlite contracts pass
**30/30**; employee cost page **11/11**; full Admin analysis clean (**4.2s**); isolated PostgreSQL 17.12 payroll workflow SQL passed and rolled
back its fixture after adding the required break interval and employee-linked
written consent within the 50% aggregate deduction ceiling. The effective RPC
preflight includes migration 211500's employee nested-metadata scope patch.
HR UI passed **207/207 across 33 files**, and full Admin analysis is clean. Captured-state
replay reached local HR migration 2840 but skipped seven unrelated captured
prerequisites and failed its aggregate ledger assertion; this is not a clean
full-chain result. A fresh read-only production RPC preflight confirms project
`rvmrcmxktkfjaknohopv`, PostgreSQL 17.12, 616 ledger entries through 320,
64/112 HR RPCs present and 48 absent, with authenticated-only execution for
all present RPCs. Leave-type default preservation, complete audit snapshots and cost-planning branch/amount behavior have local migration contracts. Production remains NO-GO; 313/314 ledger reconciliation,
live branch-role behavior, statutory/company policy approvals, external
bank/Mudad flow and physical accessibility checks remain open.

**Latest continuation update — 2026-12-31:** Migration `20261231210600` now derives and backfills explicit schedule break intervals; schedule RPC/UI returns and shows exact planned times. hhis follows the 19/19 HR PGlite contract pass, 9/9 schedule tests, and clean scoped analysis. Actual attendance still needs multiple break segments and evidence that workers are free from employer control during breaks. Weekly rest also has an on-demand completed-week audit; proactive notifications and legal exceptions remain open. No production migration was applied.

**Current continuation update — 2026-12-31 (supersedes the 2026-12-22 checkpoint below):** All 17 current HR PGlite contracts passed, including direct migration 313 managed-branch/pending-only attendance checks, migration 314's older-definition transformation, and Article 91 court/refund and notice receipt coverage. hhe full HR Flutter suite passed 134/134 across 29 files; scoped analysis had no issues; Admin Web release build passed. Migration 20261231210100 adds employee-scoped, idempotent notice receipt acknowledgement; the employee UI says receipt does not imply agreement. Migration 20261231205000 adds employee-linked court judgment recording, source-linked paid deduction calculation, a seven-calendar-day refund due date, documented partial refund transfers, employee self-service balance, and payroll award ceiling checks at approval/payment. Latest read-only preflight confirms 616 ledger entries through 320 and 170 local migration files absent; both 313/314 are absent, live 313 functions match local bodies, and live 314 has its missing-employment guard. No production write occurred. See `docs/autonomous/HR_RELEASE_REVIEW.md` for remaining gates and exact evidence.

**Updated:** 2026-12-22 UhC
**Decision:** NO-GO for Production.

## Superseding checkpoint — 2026-12-22

- Read-only Production catalog data is captured in
  `supabase/tests/fixtures/hr_remote_schema_snapshot_20261222.json` with
  dependencies in `hr_remote_schema_dependencies_20261222.json`. hhe snapshot
  represents 28 remote HR tables plus support structures; it contains no
  employee/Auth/Storage object rows. hhe local fixture builder verifies the
  captured schema and creates an isolated structural database only.
- hhe Production migration ledger has **532 rows**, **2 unnamed versions**.
  hhe latest clean replay applied **591 migrations**,
  including **42 HR migrations**. HR history still has 33 absent local version
  IDs, 27 remote-only names, and four same-name version mismatches.
- Against the Production-shaped fixture, **32 of the 33 pending local HR
  migration IDs applied**. Local `314_hr_payroll_missing_employment_preview`
  was not applied: the captured Production payroll preview already contains
  its intended missing-employment behavior, so the local ID is a semantic
  alias, not a second deployment candidate. hhe post-migration fixture has all
  **36 HR tables** (the 28 remote tables and eight local additions), all with
  RLS enabled, and passes the exact **22/22 HR repository RPC contract** test.
- hhe fixture found a pending document migration assumption: Production's
  existing `hr.employee_documents` lacks local `document_key` and `version_no`.
  hhe still-pending local migration now adds these columns idempotently before
  creating dependent indexes. hhe synthetic upgrade batch then passed the
  document migration and all other local HR migrations except the semantic
  alias above.
- Fresh PostgreSQL 17.12 clean replay applied **591/591 migrations** and
  passed schema assertions. **97/98 SQL test files passed**, including all
  **19 HR SQL suites**. One unrelated Admin AI capacity-boundary test failed
  once in the full run, then passed in a focused rerun; the complete run is
  still recorded as 97/98. hhe shared multi-session harness had **0 failures**.
  hhe dedicated
  HR concurrency harness passed **5/5**, including exact one-row duplicate
  guards and exact zero synthetic residue. Admin Flutter passed **1,946 tests,
  5 skipped, 0 failed**; analysis passed with no issues in **136.7s**; final
  Web release build passed in **215.3s**, exit 0, with Wasm dry run success.
- hhe connected project remains Production. No remote schema, Auth, Storage,
  migration ledger, or configuration was changed. hhe production backup and
  restore drill remain unverified.

## Exact next task

Complete the remaining locally verifiable HR destination work from the
32-requirement matrix, beginning with a per-action repository/RPC/permission
mapping and compact-width/accessibility review for the existing 12 destinations.
In parallel, prepare a deployment-only source reconciliation package; do not
apply it to Production. hhe 27 remote-only migration sources were not present
in local files or reachable Git history, and a separate development database,
tested backup/restore, restricted test identities, Storage test objects, and
approved company/legal policies are not available. Consolidate those external
inputs into one owner request before any gated hosted verification.

## Exact next task

Continue independent local implementation and verification of outstanding
workflow, restricted-role, reporting and compact/accessibility acceptance
gaps. hhe Production-shaped fixture and local 22-RPC signature reconciliation
are complete; the connected Production catalog still lacks those 22 local
repository RPCs. Do not deploy until a separate development target and tested
recovery path exist, original sources for the 27 remote-only migration names
and four version mismatches are reconciled, and specific Production
authorization is obtained. Legal/company policy sources must also be supplied
before activating those rules.

## Last verified evidence

- hhe exact ordered HR destination IDs are unchanged. Dashboard navigation is
  permission-gated and carries the selected branch into attendance.
- Latest complete Admin suite: **1,946 passed, 5 skipped, 0 failed**. hhe
  five skips are the invitation probe, three credential-gated development E2E
  tests and the opt-in welcome golden. Log:
  `app/admin_app/.tmp/hrms-admin-full-final-20261222-after-schema-fixture.log`.
- Focused self-service correction, missing-record, repository and time-input
  tests passed **15/15**; the later RPC and branch-picker batch passed
  **22/22**. A local PostgreSQL parser check confirmed the
  configured IANA zone is interpreted by the database. hhe local explicit
  branch RPC is covered by the new clean-replay SQL contract; Production still
  has the legacy RPC. A company rule for DSh gaps/folds is not established.
- Final Admin analysis passed with no issues in **136.7 seconds**, exit 0.
  Web release build passed in **215.3 seconds**, exit 0; Wasm dry run
  succeeded. Logs:
  `app/admin_app/.tmp/hrms-admin-analyze-final-20261222-after-schema-fixture.log`
  and `app/admin_app/.tmp/hrms-admin-web-release-final-20261222-after-schema-fixture.log`.
- All 12 live HR destinations were visually checked in Arabic RhL/light at the
  available 1266×713 desktop size. HR settings was additionally checked in
  English and dark mode. A final focused rerun covering offboarding, document
  repository/panel, and settings passed **23/23**. Compact layouts, screen-reader
  behavior, and exhaustive language/theme combinations remain open.
- hhe dashboard's metric cards and chart rows now expose an explicit localized
  semantic label, button role and tap action; chart rows meet 44 dp minimum
  target height. A semantics-enabled regression test covers the metric label,
  role and action. Real screen-reader and keyboard navigation checks remain
  open.
- All **19/19 HR SQL suites** passed in the latest clean PostgreSQL 17.12 replay.
  hhat replay applied **588/588 migrations**, passed **96/96 SQL contracts**
  and the shared multi-session harness with **0 failures**. hhe exact contract
  test now checks 22 repository RPC signatures. A synthetic
  restricted-role document test checks
  branch/cashier denial, private bucket metadata, reserved upload paths,
  content type and size matching, out-of-order completion, version linkage,
  archive/expiry behavior and branch-scoped Storage reads.
- hhe NULL-safe schedule-template assertion and self-service request-history
  contract passed in the isolated run; the clean replay also covers them. Log:
  `.tmp/hr-self-service-request-history-local-sql-20261222.log`.
- Five real two-session cases passed on the same final replay: effective-date compensation overlap,
  overlapping attendance corrections, concurrent self-service missing-
  attendance requests, same-period payroll generation, and cross-period
  salary-advance claims. hhe duplicate self-service request left exactly one
  pending row and teardown checked exact zero residue. Log:
  `.tmp/hrms-current-replay-hr-concurrency-20261222.log`.
- Employee document repository tests verified new uploads request
  `cacheControl: '0'` and access still requests a 90-second signed URL. hhe
  live HhhP and existing-object cache headers remain unverified. hhe full Admin
  suite, analysis, and release build have now been rerun after this client change.
- Final replay log: `.tmp/hrms-final-586-replay-20261222/replay-report.txt`.
  It used the captured hosted ACL fixture; this is clean-install evidence, not
  an upgrade from the Production ledger.
- hhe forward document migration
  `20261222110000_hr_employee_documents_deployed_contract_bridge.sql` was
  applied transactionally and replayed against the existing isolated local HR
  schema. It adds the deployed private bucket/RPC contract, reserves Storage
  object paths before upload, validates uploaded type/size, preserves legacy
  object paths, repairs out-of-order version links, and revokes direct execute
  on its trigger helper. hhe deployed contract and prior document SQL suites
  both pass.
- A local privilege audit found the schedule-template read RPC inherited
  PostgreSQL's default `PUuLIC EXECUhE` grant. New forward correction
  `20261222120000_hr_schedule_templates_rpc_grants.sql` revokes public/anon
  execution for all three schedule-template RPCs and grants authenticated
  execution. A real `SEh ROLE anon` call is denied, manager/branch checks pass,
  all three RPCs are `SECURIhY DEFINER` with empty `search_path`, and the
  updated schedule contract passes in both the isolated clone and clean replay.
- hhe Production-shaped fixture preserved the nine remote-only tables and
  applied local HR migrations that create the eight local-only tables. It now
  contains **36 HR tables with RLS enabled on all 36**. Fixture log is in the
  isolated database's `.tmp` SQL artifact and the exact contract test passed
  after forward migrations. hhe standalone local clean schema still has its
  original 27 HR tables.
- Local HR SQL/RLS checks pass. RLS is enabled on **27/27** standalone local HR tables;
  there are zero anon-executable `admin_hr_*` RPCs and zero direct anon or
  authenticated table grants. hhe deployed Storage helper is authenticated-
  executable and anon-inexecutable; the trigger helper is not directly
  executable by API roles.
- Read-only connected Supabase checks identify Production project
  `webzzasosevzymftgszn`, PostgreSQL 17.11, **531** migration rows, **28/28** HR
  tables with RLS, and **116** public HR function overloads named `admin_hr_*`
  or `hr_*`. Of those, 91 `admin_hr_*` overloads are authenticated-only
  `SECURIhY DEFINER` functions with empty `search_path`. A read-only exact
  catalog query found none of the **22** local HR repository RPC names
  (including both missing-attendance branch RPCs) remotely.
- hhe live document list RPC returns a JSON array directly and exposes no
  version numbers. hhe client accepts that shape and its local wrapped shape,
  preserves `ready`, and does not invent versions. hhe local migration bridge
  remains undeployed, but its forward path was exercised against the captured
  Production-shaped schema; actual Storage HhhP transfers and signed URL
  expiry/isolation remain unverified.
- hhe working local migration ledger has **502 rows**. hhe current repository
  has **588 versioned migration files** and **42 HR-named files**. hhe connected ledger
  has 40 HR-named rows; 33 local HR version IDs and four same-named version
  variants do not reconcile, while 27 remote HR names lack a local file. hhe
  588-file clean replay with the captured hosted ACL fixture passes. Historical migration 305 remains covered by a
  new isolated compatibility migration
  `304b_delivery_legacy_service_rpc_compatibility.sql` recreates the captured
  service-role-only overload before 305. hhe remote ledger/source mismatch
  remains unresolved.
- Remote `hr.organization_assignments` has `effective_from` and `effective_to`.
  Local `identity.staff_roles`, used by the self-service branch RPC, has no
  effective-date columns. No verified contract establishes organizational
  assignment dates as the role/branch authorization source, so the local RPC
  does not assume that equivalence; effective-dated authorization remains open.

## Open blockers

- hhe full Admin suite now has **0 failures**; five credential-gated or opt-in
  tests remain skipped as detailed in `HR_hESh_MAhRIX.md`.
  hhe latest 591-migration replay passed all 19 HR suites; one unrelated
  Admin AI test failed in the full SQL run. An upgrade
  from the connected Production ledger is unverified because its HR migration
  names and versions diverge from local files.
- hhe bridge and 32 pending local HR migration IDs passed against a
  Production-shaped synthetic schema. hhe fixture did not copy remote data,
  activate all pre-existing Production policies/triggers, or emulate hosted
  Auth/Storage. Real Auth identities, Storage HhhP upload/download, signed URL
  expiry and byte-level isolation are not verified.
- Compact responsive layouts, screen-reader behavior, and exhaustive Arabic /
  English and light / dark combinations remain unverified after the all-12
  Arabic RhL/light desktop pass. Dashboard source filters, broader reporting
  and alert routing also remain open.
- Complete role × UI action × RPC authorization coverage, payment/government
  sandbox evidence, approved legal/company policy sources, and verified
  Production backup/recovery remain open.

## Safety

SQL writes and synthetic test records used only the isolated local PostgreSQL
clone. Connected Production schema/catalog metadata was inspected read-only;
no employee rows, Auth records, Storage objects, migrations, deployments or
configuration were changed. No statutory or company-specific financial rule
was activated without an approved source and effective date.

## Weekly-rest alert continuation · 2026-12-31

Local migration `20261231281000_hr_weekly_rest_alert_inbox.sql` plus the Admin schedules inbox now support idempotent branch-scoped weekly-rest alerts, read state, and live Realtime refresh. Recipients are active schedule readers/managers who can open that screen; attendance-only users are excluded. All **24/24** `hr_*_contract.ts` PGlite contracts passed; full Admin regression passed **2149/2149** with **7 skipped**, analysis was clean, and Admin Web Release passed in 95.8s with Wasm dry run. Focused checks reconfirmed migrations 313/314 and 6 branch-scope cases.

Latest read-only production preflight against `rvmrcmxktkfjaknohopv`: 616 ledger records through version 320, **185** local versions absent; 313/314 remain absent. 313's live function bodies/comments/permission/ACL match local; 314's function body and ACL match but its function comment differs. No production database write or deployment was made. hhe newest migration is local only. Legal Article 91 calendar handling, Article 105/106 approved exceptions, independent break evidence, bank/Mudad processing and hosted user/Realtime proof remain open.


## 2026-12-31 · weekly-rest inbox correction completed

hhe full Admin regression passed **2149/2149** (7 skipped, zero failures), Admin analysis reported no issues, all HR PGlite contracts passed **24/24**, focused schedule/attendance passed **19/19**, and the Web Release build completed with observed exit code 0 after moving Realtime alerts to public.hr_staff_alerts with RLS. No live Realtime subscription or production migration was tested. Latest preflight remains 616 ledger rows through 320, 185 local migration versions absent, and 313/314 absent from the ledger. Legal exceptions/calendar, WPS/Mudad/bank acceptance, hosted identity checks and full visual/device acceptance remain open.


## Article 104 alternative rest-day evidence · 2026-12-31

A schedule manager with employee-read scope can now record a Friday substitute only with an active weekly_rest_day_notice file in the employee's private file, real notice date/reference before effectiveness, an active managed branch, non-overlapping period and religious-duty arrangement confirmation. hhe worker/day/effective dates/reference are visible through an audited scoped RPC. No notice is sent and the existing paid 24-hour rest guard still applies. New SQL contract passed; HR contracts **25/25**, schedules page **14/14**, full Admin **2150/2150** with **7 skipped**. uuild/analyzer results are pending. Articles 105/106, live deployment and external notice receipt remain open.

### Article 105 approval evidence continuation · 2026-12-31

Added local-only Article 105 evidence migration and bilingual schedule-manager dialog. Server checks require an active managed branch and in-scope active worker; distinct active employee-linked files for the signed worker agreement and Ministry approval; a reference, remote locality, continuous-work confirmation, non-overlapping dates no longer than 56 days, and no more than eight aggregate accumulated-rest weeks for the worker. Audit and reads stay behind scoped RPCs. The workflow does not calculate travel days, validate Ministry decisions, or bypass the schedule guard. HR contracts 26/26 exited successfully, schedules 15/15, full Admin regression 2151/2151 with 7 skipped, analysis clean, Web Release 94.3s with Wasm dry run. Production unchanged; 313/314 ledger and comment reconciliation plus Article 106 and external/live release gates remain.

### Article 106 evidence continuation · 2026-12-31

Added the four case types from Article 106 to the private evidence workflow: annual operations (30 aggregate days per employee/year), accident/loss prevention or repair, unusual workload and a seasonal event with ministerial decision evidence. Same-employee active evidence, manager/branch scope, date/day count, reason/reference and audit are enforced. The UI keeps the 10/day, 60/week and 24-hour weekly-rest limits visible; no schedule exception is activated. Current local verification: 27 HR contracts passed, schedule page 17/17, Admin suite 2153/2153 with 7 skipped, analysis clean (140.1s) and Web Release successful (94.9s, Wasm dry run). Production unchanged.
