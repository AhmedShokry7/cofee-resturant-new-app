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
  statement consistency, and duplicate generation. Four actual two-session
  tests pass for compensation overlap, attendance overlap, same-period payroll
  and cross-period advance claims.
- HR document UI follows the live private bucket and RPC contract, accepts the
  deployed direct-array list response, preserves `ready`, and does not infer
  version numbers absent from the remote API. The role editor localizes the
  four remote operations/organization permission codes.
- Forward migration
  `20261222110000_hr_employee_documents_deployed_contract_bridge.sql` was
  applied transactionally and replayed against the existing isolated local HR
  schema. It retains legacy paths, adds the deployed 20 MiB bucket contract,
  requires an upload reservation, validates stored size/type, repairs
  out-of-order version linkage, and removes API-role execute access to its
  trigger helper. It has not been applied to Production or tested against a
  remote-shaped fixture.
- The deployed-document and prior-document rollback tests pass, as do all
  **16/16 HR SQL suites**. The HR-focused Flutter batch passes **83/83**.
- All 12 live HR destinations were inspected in Arabic RTL/light mode at
  1266×713; settings was additionally checked in English and dark mode. A
  final offboarding/document/settings Flutter rerun passed **23/23**.
- Local RLS is enabled on **26/26 HR tables**, there are zero anon-executable
  `admin_hr_*` RPCs, zero direct authenticated/anon table grants, and the new
  restricted-role tests exercise manager, cross-branch manager and cashier
  denial. This is not a complete role/action matrix.
- Final Admin `flutter analyze --no-pub` passed with no issues in **41.6s**.
  Admin Web release build passed in **83.2s** and the Wasm dry run succeeded.
- Latest full Admin test run: **1,840 passed, 46 failed, 5 skipped** out of
  **1,891**, with zero HR failing paths. Log:
  `app/.tmp/admin-hrms-final-20261222-rerun.log`. The full-suite gate remains
  failed by 46 non-HR tests.

## Verification still open

- Full Admin acceptance is blocked by its 46 non-HR test failures and 5 skips.
- Clean installation and upgrade from the connected migration ledger are not
  established. A disposable clean replay stopped at historical migration 305
  because `public.admin_delivery_set_status(uuid,text)` was missing. It was
  not bypassed or edited. The local clone has a 499-row ledger (max version
  `306`) and newer HR SQL was manually exercised outside that ledger.
- Connected Supabase is Production, PostgreSQL 17.11, with 520 ledger rows.
  Remote HR has 28/28 tables with RLS and 116 authenticated-only RPC overloads.
  Nineteen RPC names used by the local HR client are absent remotely, and
  local/remote HR migration names and versions diverge.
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

Reconcile the 19 missing remote RPC names and migration drift with a remote-
shaped isolated fixture, then continue restricted-role and compact/accessibility
verification. Keep Production read-only until recovery evidence and explicit
Production approval are both available.
