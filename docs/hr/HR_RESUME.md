# HR Resume Point

**Updated:** 2026-12-22 UTC
**Decision:** NO-GO for Production.

## Exact next task

Continue the outstanding HR acceptance work without changing the ordered 12
destination IDs. Next, reconcile the 19 missing live RPC names and the remote
migration ledger against a remote-shaped isolated fixture, then continue
restricted-role verification and compact/accessibility visual checks.
Production remains read-only until recovery is verified and explicit
Production write approval is recorded.

## Last verified evidence

- The exact ordered HR destination IDs are unchanged. Dashboard navigation is
  permission-gated and carries the selected branch into attendance.
- Latest full Admin suite: **1,840 passed, 46 failed, 5 skipped** out of
  **1,891**. The 46 failing paths contain **0 HR tests**. Log:
  `app/.tmp/admin-hrms-final-20261222-rerun.log`.
- The full HR-focused Flutter batch passed **83/83**. Admin `flutter analyze
  --no-pub` passed with no issues in **41.6 seconds**. Admin Web release build
  passed in **83.2 seconds**; Wasm dry run succeeded. Logs are recorded in
  `docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.
- All 12 live HR destinations were visually checked in Arabic RTL/light at the
  available 1266×713 desktop size. HR settings was additionally checked in
  English and dark mode. A final focused rerun covering offboarding, document
  repository/panel, and settings passed **23/23**. Compact layouts, screen-reader
  behavior, and exhaustive language/theme combinations remain open.
- All **16/16 HR SQL suites** passed on isolated PostgreSQL 17.12 at
  `127.0.0.1:55464`. A synthetic restricted-role document test checks
  branch/cashier denial, private bucket metadata, reserved upload paths,
  content type and size matching, out-of-order completion, version linkage,
  archive/expiry behavior and branch-scoped Storage reads.
- Four real two-session cases passed: effective-date compensation overlap,
  overlapping attendance corrections, same-period payroll generation and
  cross-period salary advance claims. The PowerShell SQL process launcher was
  fixed to quote Windows arguments; the script then passed all four cases.
- The forward migration
  `20261222110000_hr_employee_documents_deployed_contract_bridge.sql` was
  applied transactionally and replayed against the existing isolated local HR
  schema. It adds the deployed private bucket/RPC contract, reserves Storage
  object paths before upload, validates uploaded type/size, preserves legacy
  object paths, repairs out-of-order version links, and revokes direct execute
  on its trigger helper. The deployed contract and prior document SQL suites
  both pass.
- Local HR SQL/RLS checks pass. RLS is enabled on **26/26** local HR tables;
  there are zero anon-executable `admin_hr_*` RPCs and zero direct anon or
  authenticated table grants. The deployed Storage helper is authenticated-
  executable and anon-inexecutable; the trigger helper is not directly
  executable by API roles.
- Read-only connected Supabase checks identify Production project
  `webzzasosevzymftgszn`, PostgreSQL 17.11, **520** migration rows, **28/28** HR
  tables with RLS, and **116** authenticated-only HR RPC overloads. Nineteen
  RPC names used by current HR repositories are absent remotely.
- The live document list RPC returns a JSON array directly and exposes no
  version numbers. The client accepts that shape and its local wrapped shape,
  preserves `ready`, and does not invent versions. The local migration bridge
  has not been applied remotely and was not tested against a remote-shaped
  database fixture.
- A disposable clean migration replay stopped at historical migration 305
  because `public.admin_delivery_set_status(uuid,text)` was absent. No
  migration was skipped or edited. The remote ledger/source mismatch remains
  unresolved.

## Open blockers

- The complete Admin suite remains failed by 46 non-HR tests, and 5 tests were
  skipped.
- Full clean installation and upgrade from the connected migration ledger are
  unverified. The clean replay stopped at historical non-HR migration 305;
  connected HR migration names and versions also diverge from local files.
- The bridge passed against the existing local HR schema, not a remote-shaped
  fixture. Real Auth identities, Storage HTTP upload/download, signed URL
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
