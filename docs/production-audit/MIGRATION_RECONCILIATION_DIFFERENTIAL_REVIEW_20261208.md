# Migration Reconciliation Differential Review — 2026-12-08

## Superseding verification addendum — 2026-12-08

The review below records its original evidence snapshot. Later local verification supersedes its replay and map counts without changing the findings or hosted-state limitations:

- The current execution map contains **508 version groups** and all **457** canonical numbered migrations; deterministic map SHA-256 is `065665ACD7D0000EDC71DB76B0763E43B95CCD571C1B9595DCBAE752369271C8`. The generator pins the inspection date and fails closed if duplicate CLI versions reappear.
- The latest isolated PostgreSQL 17.12 replay passes **457 migrations, 35 schema assertions, 30 SQL behavior contracts, 2 concurrency checks, and zero failures**. The assistant privacy contract now invokes RPCs as `authenticated` and explicitly denies anon execution of consent read and mutation/retrieval RPCs. Replay transcript `.tmp/db-replay-assistant-anon-complete-20261208/replay-report.txt`, SHA-256 `FB5F5FBC7E0AAF23CA44978A93F4B213D4043B44A33F93A53B0C83A0DF8E28A6`.
- These newer local artifacts do not refresh the hosted ledger/catalog, prove the dated snapshot's delivery/marketing findings still exist, or meet the remote recovery gate. Do not apply any candidate based on this local replay.

## Executive summary

| Severity | Confirmed findings |
|---|---:|
| Critical / High | 0 confirmed in the reviewed local changes |
| Medium | 0 |
| Low | 1 evidence limitation |

**Recommendation:** Conditional acceptance for local, snapshot-only classification plus forward-only delivery-status and event-capture repairs. Neither applies migrations remotely or authorizes writes. The dated catalog shows a delivery authorization/schema gap and missing marketing event triggers; both remain subject to fresh hosted evidence and verified recovery.

## Scope and changes reviewed

- `tools/migration_reconciliation_map.ps1:146-153,229-230`: supports a hash-pinned review that explicitly expects a version to be absent from the saved ledger, and gives the reviewed classification priority for that local-only version.
- `tools/verify_migration_conflict_effects.ps1:108-147`: asserts the captured delivery status constraint and legacy RPC grants, plus the absent marketing event capture functions/triggers and the completed-order control.
- `supabase/migrations/20261207221751_restore_marketing_event_capture.sql` and `supabase/tests/marketing_event_capture_recovery_test.sql`: restore only the two missing trigger functions/triggers from the preserved foundation source, using empty `search_path`, qualified relation names, and revoked client execute privileges; fixtures roll back.
- `supabase/migrations/20261207225303_repair_delivery_status_authorization.sql` and `supabase/tests/delivery_status_authorization_contract_test.sql`: forward-only repair for the snapshot's legacy six-state check and authenticated two-argument status RPC. It installs the checked 11-state constraint and reason-aware RPC, revokes the old overload from client roles while preserving `service_role`, and tests authorization on the fresh chain with synthetic branch-scoped managers/orders. Cross-branch mutation and reasonless transitions are denied without side effects; an authorized reasoned transition records its event. Fixtures roll back.
- `supabase/tests/modern_theme_owner_approval_runtime_test.sql`: rollback-contained runtime test proves owner-only approval/revocation, required notes, audit events, and no Modern publication.
- `supabase/migrations/20261208100000_fix_app_design_restore_publish_overload.sql` and `supabase/tests/theme_version_restore_runtime_test.sql`: fix and exercise the positional-overload ambiguity in the existing restore RPC; restores now publish through the named overload and retain append-only version history.
- `supabase/migrations/20261208110000_restore_manager_customers_read_permission.sql` and `supabase/tests/avatars_staff_signed_read_test.sql`: restore the manager permission omitted because migration 080 preceded role seeding; runtime verifies manager avatar read and cashier/branch-manager denial. `invoice_documents_security_test.sql` now also runs in replay.
- `docs/production-audit/MIGRATION_CONFLICT_EFFECT_REVIEW_20261207.csv`: records hash-pinned source/catalog evidence for versions 301 and 20261130160000.
- Generated map and addendum: classify the delivery and marketing foundation sources as partially represented and both narrow forward repairs as pending against the dated snapshot; no historical migration source was changed.

## Findings

### LOW — Source history unavailable for differential baseline

The reviewed source and evidence files are untracked in this checkout, so `git log` and `git blame` have no committed baseline for these exact files. The review therefore checked the complete current implementations, hash pins, and captured snapshot rather than asserting historical intent from Git. The two PowerShell scripts have one direct documented invocation each; the map is generated manually, and the verifier is run against the saved snapshot. This limits historical confidence but did not reveal a regression in the checked behavior.

## Delivery snapshot finding (not caused by this tooling change)

The saved schema review (`C40481ADDF9C9A65B47F5DC77550BE60149BBB889F508478D8AB6706C0520BFA`, status check at `schema-review.sql:55452`, RPC grants at `schema-review.sql:75182-75183`) shows:

- `orders.delivery_assignments_status_check` still allows only the legacy six values.
- `public.admin_delivery_set_status(uuid,text)` remains `SECURITY DEFINER`, executable by `authenticated` and `service_role`.
- Local migration `301_delivery_management_center.sql:54,505,567-573` adds a reason-aware three-argument RPC and revokes the old overload, but version `301` is absent from the saved ledger.

An authenticated caller can still invoke the older status transition path in the captured snapshot, which does not enforce the newer reason/lifecycle contract. The new forward migration repairs only the missing status effects; it does not replay 301 or change delivery/order data. Current hosted state is unknown, so do not apply the candidate until a current ledger/catalog refresh and tested restore point exist.

### Marketing event capture gap — snapshot only

The saved exports also lack `marketing.capture_profile_registration()` and `marketing.capture_coupon_redemption()` and their triggers. Their local source is `supabase/migrations/20261130160000_marketing_cloud_foundation.sql:51-67,409-434`. The completed-order capture routine and trigger are present as a control. Registration and coupon-redemption events are therefore not produced by those triggers in the captured snapshot. Recheck current state before remediation; do not replay the broad foundation migration.

The forward repair reuses those preserved function bodies. Each function uses `SECURITY DEFINER` with an empty search path and qualified references, and client execute privileges are revoked. The repair performs no backfill and writes only future events. The synthetic test verifies both event paths and client-role denial inside a rollback-contained transaction.

## Verification and coverage

- Snapshot conflict/effect verifier: **42/42 checks passed**, transcript SHA-256 `68083DA44C1D080860D24C2EEB3D3E81ED086BF8A8BBCE6B99C56B563D35119E`.
- Disposable PostgreSQL 17.12 replay: **456 migrations**, **35/35** schema assertions, **23/23** SQL behavior contracts, **2/2** concurrency regressions, zero failures. Report SHA-256 `183119AC6B81BBFA7DA18A80FF48C7161E713EE47B6710136CB37AB62A40BBC1`.
- Migration map regenerated twice to 507 version groups, deterministically with SHA-256 `EB37F2C09C118F5BCD257E21E964C4BB4601EF73F57C9FCC0F2A5E09D07EA01C`.
- Synthetic negative control added version 301 to a temporary copy of the saved ledger while retaining the `__ABSENT__` review marker; the map generator rejected the mismatch.
- No remote connection, schema write, migration application, or production data change occurred.

## Limitations

This review covers the migration reconciliation tooling, the narrow marketing event-capture repair, and the cited snapshot effects. It does not prove current hosted state, complete migration-body equivalence, remote data/backfill effects, recoverability, application behavior against Supabase, or production readiness. Remote writes remain gated by a tested recovery procedure and current hosted evidence.
