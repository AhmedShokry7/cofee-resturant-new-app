# Theme Studio Publish Lock-Order Differential Review

## Executive summary

| Severity | Findings |
|---|---:|
| Critical | 0 |
| High | 0 |
| Medium | 0 open; 1 resolved concurrency defect |
| Low | 0 |

**Review result:** CONDITIONAL PASS for the local forward migration and synthetic replay. The pre-fix implementation had a reachable deadlock between authorized Modern publication and owner approval revocation. The forward migration aligns lock order and the deterministic two-session regression passes. Hosted Supabase behavior remains unverified because the documented authentication and recovery prerequisites remain unmet.

## Scope and baseline

- Baseline: repository `HEAD`, including `supabase/migrations/253_app_design_publish_name.sql` and the Modern approval migration `20261206231944_modern_theme_owner_approval.sql`.
- Changed production SQL: `supabase/migrations/20261208170000_app_design_publish_lock_order.sql`.
- Test changes: `supabase/tests/modern_theme_owner_approval_test.sql`, `tools/db_replay/design_publish_concurrency_test.ps1`, and registration in `tools/db_replay/replay.ps1`.
- Related trust boundary: authenticated staff with `design.publish` can publish; only an active owner can change Modern approval. Both operations write protected settings through audited `SECURITY DEFINER` RPCs.

## Resolved finding

### Medium — Modern publish and approval revocation acquired locks in opposite orders

**Baseline location:** `supabase/migrations/253_app_design_publish_name.sql:43-57` (pre-fix implementation). `git blame` attributes the original named RPC body to `fd7678b9` (2026-11-21). The version insert has the approval trigger from migration `20261206231944_modern_theme_owner_approval.sql`, which takes the Modern-approval advisory lock. The revocation RPC locks `core.app_settings['app_design_published']` first and then the advisory lock.

**Attack and failure scenario:** A staff publisher with `design.publish` starts publishing a valid Modern document and owns the approval advisory lock in the version trigger. At the same time, an active owner revokes approval and owns the published-settings row lock. Publication then waits for the row while revocation waits for the advisory lock. PostgreSQL detects the cycle and aborts one authorized operation. The issue requires a narrow concurrent timing window and does not allow bypassing either authorization check or committing a partial version/settings update; it is a reliability/integrity-of-operation hazard, not an authorization bypass.

**Blast radius:** One active Admin full-document RPC caller in `app/admin_app/lib/features/visual_editor/data/visual_editor_repository.dart:576`, plus the legacy overload and restore path. Page-scoped publication already locks draft/published rows before inserting a version. SQL rollback/runtime callers are covered by the migration-chain contracts.

**Fix:** Migration `20261208170000_app_design_publish_lock_order.sql:43-48` adds `FOR UPDATE` to the published-row read before version insertion. Its legacy two-argument overload delegates to the same lock-ordered three-argument implementation, retaining the note and its explicit authenticated grant. Staff and `design.publish` checks, document validation, approval trigger, version history, published setting, audit write, and transaction atomicity remain in place.

Migration SHA-256: `BE8E6CE84DADDC9960A3AEAB9AF3D5D4FA45A9F7016B4640A5DC031BC402C5F5`.

**Verification:**

- Structural contract confirms the named RPC locks the published row first and the legacy overload delegates through it: `supabase/tests/modern_theme_owner_approval_test.sql:116-130`.
- Expanded rollback-only runtime contract confirms a manager with `design.publish` is denied a valid Modern publish when approval is absent, and the denied attempt leaves no version or publish audit row; the updated contract passed when rerun on the isolated PG17.12 schema.
- Deterministic PostgreSQL concurrency test pauses the version trigger after its approval lock, observes the publisher wait and then the owner wait, releases the gate, verifies publish commits and revocation fails with `modern_theme_must_be_rolled_back_before_revoking_approval`, and checks state/history consistency.
- Full isolated PostgreSQL 17.12 replay: 459 migrations, 35 schema assertions, 42 SQL behavior contracts, 4 multi-session concurrency tests, zero failures. Transcript hash is recorded in the engineering backlog.
- The current concurrency test was rerun after adding a residue assertion; it verified no synthetic Auth users, staff, employment, settings, version, or audit rows remained.
- Migration chain, dependency, and reconciled ACL tests pass 19/19.

## Coverage and limitations

- Reviewed all changed SQL and test code, baseline grant/auth checks, the version trigger and revocation lock sequence, the current Admin caller, restore wrappers, and the existing page-scoped publish implementation.
- No authorization predicate, grant, RLS policy, destructive schema operation, or external call was removed. No existing customer or Admin data was accessed.
- The local `supabase` CLI is unavailable. A disposable PostgreSQL replay verified SQL semantics and cleanup, but does not emulate Supabase Auth, PostgREST overload resolution, hosted privileges, or the current linked project's catalog.
- No hosted migration was applied and no real theme was published. Recovery prerequisites for hosted writes remain unmet.

## Recommendation

Keep the migration as a local forward-only candidate. Apply it to the existing hosted project only after confirming the current ledger/schema and satisfying the verified backup and tested restore requirements. Do not publish Modern as part of this remediation.
