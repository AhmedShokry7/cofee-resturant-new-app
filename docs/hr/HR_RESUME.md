# HR Resume Point

**Updated:** 2026-12-22 UTC
**Decision:** NO-GO for Production.

## Superseding checkpoint — 2026-12-22

- Read-only Production catalog data is captured in
  `supabase/tests/fixtures/hr_remote_schema_snapshot_20261222.json` with
  dependencies in `hr_remote_schema_dependencies_20261222.json`. The snapshot
  represents 28 remote HR tables plus support structures; it contains no
  employee/Auth/Storage object rows. The local fixture builder verifies the
  captured schema and creates an isolated structural database only.
- The Production migration ledger has **532 rows**, **2 unnamed versions**.
  The latest clean replay applied **591 migrations**,
  including **42 HR migrations**. HR history still has 33 absent local version
  IDs, 27 remote-only names, and four same-name version mismatches.
- Against the Production-shaped fixture, **32 of the 33 pending local HR
  migration IDs applied**. Local `314_hr_payroll_missing_employment_preview`
  was not applied: the captured Production payroll preview already contains
  its intended missing-employment behavior, so the local ID is a semantic
  alias, not a second deployment candidate. The post-migration fixture has all
  **36 HR tables** (the 28 remote tables and eight local additions), all with
  RLS enabled, and passes the exact **22/22 HR repository RPC contract** test.
- The fixture found a pending document migration assumption: Production's
  existing `hr.employee_documents` lacks local `document_key` and `version_no`.
  The still-pending local migration now adds these columns idempotently before
  creating dependent indexes. The synthetic upgrade batch then passed the
  document migration and all other local HR migrations except the semantic
  alias above.
- Fresh PostgreSQL 17.12 clean replay applied **591/591 migrations** and
  passed schema assertions. **97/98 SQL test files passed**, including all
  **19 HR SQL suites**. One unrelated Admin AI capacity-boundary test failed
  once in the full run, then passed in a focused rerun; the complete run is
  still recorded as 97/98. The shared multi-session harness had **0 failures**.
  The dedicated
  HR concurrency harness passed **5/5**, including exact one-row duplicate
  guards and exact zero synthetic residue. Admin Flutter passed **1,946 tests,
  5 skipped, 0 failed**; analysis passed with no issues in **136.7s**; final
  Web release build passed in **215.3s**, exit 0, with Wasm dry run success.
- The connected project remains Production. No remote schema, Auth, Storage,
  migration ledger, or configuration was changed. The production backup and
  restore drill remain unverified.

## Exact next task

Complete the remaining locally verifiable HR destination work from the
32-requirement matrix, beginning with a per-action repository/RPC/permission
mapping and compact-width/accessibility review for the existing 12 destinations.
In parallel, prepare a deployment-only source reconciliation package; do not
apply it to Production. The 27 remote-only migration sources were not present
in local files or reachable Git history, and a separate development database,
tested backup/restore, restricted test identities, Storage test objects, and
approved company/legal policies are not available. Consolidate those external
inputs into one owner request before any gated hosted verification.

## Exact next task

Continue independent local implementation and verification of outstanding
workflow, restricted-role, reporting and compact/accessibility acceptance
gaps. The Production-shaped fixture and local 22-RPC signature reconciliation
are complete; the connected Production catalog still lacks those 22 local
repository RPCs. Do not deploy until a separate development target and tested
recovery path exist, original sources for the 27 remote-only migration names
and four version mismatches are reconciled, and specific Production
authorization is obtained. Legal/company policy sources must also be supplied
before activating those rules.

## Last verified evidence

- The exact ordered HR destination IDs are unchanged. Dashboard navigation is
  permission-gated and carries the selected branch into attendance.
- Latest complete Admin suite: **1,946 passed, 5 skipped, 0 failed**. The
  five skips are the invitation probe, three credential-gated development E2E
  tests and the opt-in welcome golden. Log:
  `app/admin_app/.tmp/hrms-admin-full-final-20261222-after-schema-fixture.log`.
- Focused self-service correction, missing-record, repository and time-input
  tests passed **15/15**; the later RPC and branch-picker batch passed
  **22/22**. A local PostgreSQL parser check confirmed the
  configured IANA zone is interpreted by the database. The local explicit
  branch RPC is covered by the new clean-replay SQL contract; Production still
  has the legacy RPC. A company rule for DST gaps/folds is not established.
- Final Admin analysis passed with no issues in **136.7 seconds**, exit 0.
  Web release build passed in **215.3 seconds**, exit 0; Wasm dry run
  succeeded. Logs:
  `app/admin_app/.tmp/hrms-admin-analyze-final-20261222-after-schema-fixture.log`
  and `app/admin_app/.tmp/hrms-admin-web-release-final-20261222-after-schema-fixture.log`.
- All 12 live HR destinations were visually checked in Arabic RTL/light at the
  available 1266×713 desktop size. HR settings was additionally checked in
  English and dark mode. A final focused rerun covering offboarding, document
  repository/panel, and settings passed **23/23**. Compact layouts, screen-reader
  behavior, and exhaustive language/theme combinations remain open.
- The dashboard's metric cards and chart rows now expose an explicit localized
  semantic label, button role and tap action; chart rows meet 44 dp minimum
  target height. A semantics-enabled regression test covers the metric label,
  role and action. Real screen-reader and keyboard navigation checks remain
  open.
- All **19/19 HR SQL suites** passed in the latest clean PostgreSQL 17.12 replay.
  That replay applied **588/588 migrations**, passed **96/96 SQL contracts**
  and the shared multi-session harness with **0 failures**. The exact contract
  test now checks 22 repository RPC signatures. A synthetic
  restricted-role document test checks
  branch/cashier denial, private bucket metadata, reserved upload paths,
  content type and size matching, out-of-order completion, version linkage,
  archive/expiry behavior and branch-scoped Storage reads.
- The NULL-safe schedule-template assertion and self-service request-history
  contract passed in the isolated run; the clean replay also covers them. Log:
  `.tmp/hr-self-service-request-history-local-sql-20261222.log`.
- Five real two-session cases passed on the same final replay: effective-date compensation overlap,
  overlapping attendance corrections, concurrent self-service missing-
  attendance requests, same-period payroll generation, and cross-period
  salary-advance claims. The duplicate self-service request left exactly one
  pending row and teardown checked exact zero residue. Log:
  `.tmp/hrms-current-replay-hr-concurrency-20261222.log`.
- Employee document repository tests verified new uploads request
  `cacheControl: '0'` and access still requests a 90-second signed URL. The
  live HTTP and existing-object cache headers remain unverified. The full Admin
  suite, analysis, and release build have now been rerun after this client change.
- Final replay log: `.tmp/hrms-final-586-replay-20261222/replay-report.txt`.
  It used the captured hosted ACL fixture; this is clean-install evidence, not
  an upgrade from the Production ledger.
- The forward document migration
  `20261222110000_hr_employee_documents_deployed_contract_bridge.sql` was
  applied transactionally and replayed against the existing isolated local HR
  schema. It adds the deployed private bucket/RPC contract, reserves Storage
  object paths before upload, validates uploaded type/size, preserves legacy
  object paths, repairs out-of-order version links, and revokes direct execute
  on its trigger helper. The deployed contract and prior document SQL suites
  both pass.
- A local privilege audit found the schedule-template read RPC inherited
  PostgreSQL's default `PUBLIC EXECUTE` grant. New forward correction
  `20261222120000_hr_schedule_templates_rpc_grants.sql` revokes public/anon
  execution for all three schedule-template RPCs and grants authenticated
  execution. A real `SET ROLE anon` call is denied, manager/branch checks pass,
  all three RPCs are `SECURITY DEFINER` with empty `search_path`, and the
  updated schedule contract passes in both the isolated clone and clean replay.
- The Production-shaped fixture preserved the nine remote-only tables and
  applied local HR migrations that create the eight local-only tables. It now
  contains **36 HR tables with RLS enabled on all 36**. Fixture log is in the
  isolated database's `.tmp` SQL artifact and the exact contract test passed
  after forward migrations. The standalone local clean schema still has its
  original 27 HR tables.
- Local HR SQL/RLS checks pass. RLS is enabled on **27/27** standalone local HR tables;
  there are zero anon-executable `admin_hr_*` RPCs and zero direct anon or
  authenticated table grants. The deployed Storage helper is authenticated-
  executable and anon-inexecutable; the trigger helper is not directly
  executable by API roles.
- Read-only connected Supabase checks identify Production project
  `webzzasosevzymftgszn`, PostgreSQL 17.11, **531** migration rows, **28/28** HR
  tables with RLS, and **116** public HR function overloads named `admin_hr_*`
  or `hr_*`. Of those, 91 `admin_hr_*` overloads are authenticated-only
  `SECURITY DEFINER` functions with empty `search_path`. A read-only exact
  catalog query found none of the **22** local HR repository RPC names
  (including both missing-attendance branch RPCs) remotely.
- The live document list RPC returns a JSON array directly and exposes no
  version numbers. The client accepts that shape and its local wrapped shape,
  preserves `ready`, and does not invent versions. The local migration bridge
  remains undeployed, but its forward path was exercised against the captured
  Production-shaped schema; actual Storage HTTP transfers and signed URL
  expiry/isolation remain unverified.
- The working local migration ledger has **502 rows**. The current repository
  has **588 versioned migration files** and **42 HR-named files**. The connected ledger
  has 40 HR-named rows; 33 local HR version IDs and four same-named version
  variants do not reconcile, while 27 remote HR names lack a local file. The
  588-file clean replay with the captured hosted ACL fixture passes. Historical migration 305 remains covered by a
  new isolated compatibility migration
  `304b_delivery_legacy_service_rpc_compatibility.sql` recreates the captured
  service-role-only overload before 305. The remote ledger/source mismatch
  remains unresolved.
- Remote `hr.organization_assignments` has `effective_from` and `effective_to`.
  Local `identity.staff_roles`, used by the self-service branch RPC, has no
  effective-date columns. No verified contract establishes organizational
  assignment dates as the role/branch authorization source, so the local RPC
  does not assume that equivalence; effective-dated authorization remains open.

## Open blockers

- The full Admin suite now has **0 failures**; five credential-gated or opt-in
  tests remain skipped as detailed in `HR_TEST_MATRIX.md`.
  The latest 591-migration replay passed all 19 HR suites; one unrelated
  Admin AI test failed in the full SQL run. An upgrade
  from the connected Production ledger is unverified because its HR migration
  names and versions diverge from local files.
- The bridge and 32 pending local HR migration IDs passed against a
  Production-shaped synthetic schema. The fixture did not copy remote data,
  activate all pre-existing Production policies/triggers, or emulate hosted
  Auth/Storage. Real Auth identities, Storage HTTP upload/download, signed URL
  expiry and byte-level isolation are not verified.
- Compact responsive layouts, screen-reader behavior, and exhaustive Arabic /
  English and light / dark combinations remain unverified after the all-12
  Arabic RTL/light desktop pass. Dashboard source filters, broader reporting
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
