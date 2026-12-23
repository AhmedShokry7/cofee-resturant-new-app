# HR Project State

**Updated:** 2026-12-22 UTC
**Status:** Active implementation and verification. **Production readiness: NO-GO.**

## Scope and safety

- Admin Flutter code is in `app/admin_app`; HR migrations and SQL suites are in
  `supabase/`.
- Preserve the exact 12 destination IDs and navigation order in
  [HR_PAGE_INVENTORY.md](HR_PAGE_INVENTORY.md). No destination page was added.
- Synthetic database writes and tests used only isolated PostgreSQL 17.12 at
  `127.0.0.1:55464`. Connected Production project/schema/catalog metadata was
  inspected read-only; no employee rows, Auth records, Storage objects,
  migrations, deployments or configuration were changed.
- Preserve unrelated dirty worktree edits. Do not reset or clean.
- Do not activate statutory or company financial policy without an approved,
  versioned source and effective date.

## Implemented and verified locally

- Employment history, employee cases, versioned leave and settlement policy
  workflows, and separate offboarding review/payment actors use existing HR
  destinations. The dashboard keeps its permission-gated links and passes the
  selected branch context to attendance.
- Payroll preview uses employment period and effective compensation. Existing
  SQL tests cover selected proration, adjustment/advance claims, preview and
  statement consistency, and duplicate generation. Five actual two-session
  tests pass for compensation overlap, attendance overlap, concurrent
  self-service missing-attendance, same-period payroll and cross-period
  advance claims; teardown verified zero synthetic residue.
- HR document UI follows the live private bucket and RPC contract, accepts the
  deployed direct-array list response, preserves `ready`, and does not infer
  version numbers absent from the remote API. The role editor localizes the
  four remote operations/organization permission codes.
- New private document uploads request `cacheControl: '0'` while signed
  downloads request 90-second URLs. Repository tests verify both contracts;
  live Storage/CDN behavior and existing object metadata remain unverified.
- Forward migration
  `20261222110000_hr_employee_documents_deployed_contract_bridge.sql` was
  applied transactionally and replayed against the existing isolated local HR
  schema. It retains legacy paths, adds the deployed 20 MiB bucket contract,
  requires an upload reservation, validates stored size/type, repairs
  out-of-order version linkage, and removes API-role execute access to its
  trigger helper. It has not been applied to Production or tested against a
  remote-shaped fixture.
- The deployed-document and prior-document rollback tests pass, as do the
  earlier **19/19 HR SQL suites**. The earlier full HR-focused Flutter batch
  passed **81/81**; the latest RPC and self-service batch passed **22/22**.
- The existing self-service destination now has a localized request-history
  tab backed by `hr_my_requests()`. It shows the employee's own leave and
  attendance-correction requests, status, dates/times and review notes; loading,
  empty, and retryable error states have widget coverage. The SQL test runs
  synthetic users from two branches under `authenticated`, checks exact
  duplicate counts and review metadata, verifies cross-employee isolation, and
  denies `anon` invocation.
- Employee self-service now submits attendance corrections for an existing
  session and requests a missing attendance record through the existing
  authenticated correction RPC. Wall-clock input includes the configured HR
  IANA zone in the `timestamptz` value so PostgreSQL applies its own timezone
  database. The correction remains pending until an independent manager
  reviews it. New correction, missing-record, repository and time-input tests
  pass **15/15**. The newer local forward migration requires explicit branch
  selection from the employee's assigned branches, with cross-employee and
  anonymous denial covered by SQL. Production still has the older no-branch
  RPC. A company rule for DST gaps/folds remains open.
- All 12 live HR destinations were inspected in Arabic RTL/light mode at
  1266×713; settings was additionally checked in English and dark mode. A
  final offboarding/document/settings Flutter rerun passed **23/23**.
- Local RLS is enabled on **27/27 HR tables**, there are zero anon-executable
  `admin_hr_*` RPCs, zero direct authenticated/anon table grants, and the new
  restricted-role tests exercise manager, cross-branch manager and cashier
  denial. This is not a complete role/action matrix.
- HR dashboard metric cards and chart rows expose one named screen-reader button
  with the localized metric value; chart hit areas have a 44 dp minimum. The
  final 23-file HR Flutter batch passes **81/81**.
- Before the shared toast adapter correction, Admin analysis and the Web release
  build passed in 61.2s and 128.6s respectively. The final post-fix results are
  recorded immediately below and supersede those durations.
- The latest Admin suite passes **1,946 tests with 5 skips and 0 failures**.
  The skips are one invitation probe, three credential-gated development E2E
  cases, and one opt-in welcome golden. Log:
  `app/admin_app/.tmp/hrms-admin-full-final-20261222-after-schema-fixture.log`.
- Final Admin analysis passed with no issues in **136.7s**. The final Web
  release build passed in **215.3s**, with a successful Wasm dry run. Logs:
  `app/admin_app/.tmp/hrms-admin-analyze-final-20261222-after-schema-fixture.log`
  and `app/admin_app/.tmp/hrms-admin-web-release-final-20261222-after-schema-fixture.log`.

## Latest SQL and remote-ledger continuation — 2026-12-22

- Read-only remote ledger is **532 rows**, with **2 unnamed versions**. The
  current isolated clean replay applied **591 migrations**; the migration tree
  has **42 HR files** and retains **33 absent local HR version IDs, 27
  remote-only HR names, and 4 same-name version mismatches**. Fetching
  reachable `origin` history did not recover the 27 missing SQL sources.
- The latest clean run executed **98 SQL test files**: **97 passed**, including
  all **19 HR suites**, and one unrelated Admin AI capacity-boundary test
  failed. The focused rerun passed; this remains a 97/98 full-run result. The
  shared multi-session harness had 0 failures and HR concurrency passed 5/5.
- The connected Production project remains unchanged. No backup/restore drill,
  independent development target, real restricted Auth run, or live Storage
  object transfer is available, so the deployment decision remains NO-GO.

## Verification still open

- The latest clean local replay applied **591/591 migrations**, passed schema
  assertions and **97/98 SQL test files**, including all **19 HR SQL suites**.
  One unrelated Admin AI capacity test failed in the full run and passed in a
  focused rerun. The shared multi-session harness had **0 failures** and HR
  concurrency checks passed **5/5**.
- Connected Supabase is Production, PostgreSQL 17.11, with **532 ledger rows**,
  including two unnamed records. The project is not an independent development
  target. No remote migration, deployment or business-data write occurred.
  Remote HR has 28/28 tables with RLS and 116 public function overloads whose
  names start `admin_hr_` or `hr_`. Of these, 91 `admin_hr_*` overloads are
  security definers with an empty search path, authenticated execution, and no
  anon execution. A fresh connected-catalog query confirmed all 22 HR
  repository RPC names used locally are absent remotely, including
  `hr_my_requests()` and both missing-attendance branch RPCs;
  local/remote HR migration names and versions diverge.
- Local migration replay now applies **591** files, including **42 HR-named**
  files. Drift remains **33 absent local HR version IDs**, four same-name HR
  version mismatches, and 27 remote HR
  migration names have no local file. A data-free Production-shaped fixture
  applied 32 of 33 absent local HR version IDs; local ID 314 was skipped
  because its behavior already exists in Production under another remote
  version. The fixture ended with 36 HR tables, all RLS enabled, and passes
  22/22 exact local repository RPC signatures. This is not a Production-ledger
  upgrade; source reconciliation for remote-only names and version mismatches
  remains open.
- The remote `hr.organization_assignments` table has `effective_from` and
  `effective_to`; local `identity.staff_roles` has no effective-date columns,
  and no verified contract maps organization placement to authorization. A
  latest branch listing returns default `main` with both project and parent
  refs equal to Production; there is no independent data-free database target.
  The SQL tool accepts only `project_id`, and no SQL/write was attempted through
  that branch listing.
- Read-only table comparison identifies nine remote-only HR tables:
  `employee_assets`, `employee_contract_revisions`, `employee_contracts`,
  `document_retention_policies`, `notifications`, `notification_preferences`,
  `organization_assignments`, `organization_departments`, and
  `organization_positions`. Eight local-only tables are `employee_case_records`,
  `employee_document_events`, `employee_settlements`,
  `employment_change_history`, `leave_accrual_runs`, `leave_policy_versions`,
  `payroll_proration_policy_versions`, and `settlement_policy_versions`.
- The schedule-template RPC read path's inherited `PUBLIC EXECUTE` grant was
  removed in `20261222120000_hr_schedule_templates_rpc_grants.sql`. The test
  calls it under `SET ROLE anon`, verifies denial, and confirms all three
  schedule-template RPCs remain available to `authenticated` with empty
  `search_path` and `SECURITY DEFINER`.
- The live private bucket is `hr-private-documents` (20 MiB). Bucket and policy
  metadata were inspected, but actual Auth identities, Storage transfers,
  signed URL expiry and byte-level isolation were not tested.
- Compact-width and screen-reader QA, exhaustive theme/language visual coverage,
  full branch/role authorization, source-filtered reporting and alerts remain
  open.
- Approved legal/company policies, payment/government sandbox tests, and
  verified Production backup/recovery and explicit write approval remain
  external gates.

## Next task

Continue local restricted-role and workflow coverage, plus compact-width,
screen-reader and sourced dashboard-reporting verification. The remote-shaped
fixture is complete. Its 22/22 local signatures do not resolve Production's
22 absent RPC names. Keep Production read-only until the migration sources,
backup/recovery proof, independent development target and specific approval
are satisfied.
