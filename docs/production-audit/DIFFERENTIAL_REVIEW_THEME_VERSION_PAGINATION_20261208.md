# Differential Security Review — Theme Version Pagination

**Scope:** `supabase/migrations/20261208024503_app_design_version_history_keyset_pagination.sql`, its Admin repository and dialog call path, and `supabase/tests/app_design_version_history_pagination_test.sql`. This is a focused review of the new local endpoint; it does not assess the full application or current hosted Supabase state.

## Executive Summary

| Severity | Findings |
| --- | ---: |
| Critical / High / Medium | 0 |
| Low | 0 |

**Overall risk:** Low for the reviewed change. **Recommendation:** Accept locally, with hosted authorization explicitly unverified until the migration can be safely reconciled and applied.

## Change and Baseline

The new RPC pages metadata from `core.app_design_versions` using the unique `version_number` key (`supabase/migrations/20261208024503_app_design_version_history_keyset_pagination.sql:4-82`). It preserves the existing one-shot RPC for compatibility. Admin's repository invokes the new RPC (`app/admin_app/lib/features/visual_editor/data/visual_editor_repository.dart:691-699`); the version dialog requests the first page and requests later pages only on user action.

Baseline review of migrations 226 and 252 and `git blame` confirms the existing RPC already required `identity.is_staff()` plus `design.edit`, used `SECURITY DEFINER` with an empty search path, and revoked execute from `PUBLIC` and `anon` before granting `authenticated`. This change retains those controls and caps each response at 100. No authorization check or historical SQL was removed. The table has a primary key on `id` and a unique constraint on `version_number` (`supabase/migrations/226_app_builder_design_document.sql:78-90`), supporting stable keyset ordering without another index.

## Adversarial Review

- Anonymous callers lack execute privilege. Authenticated callers can execute the wrapper but must still pass the active-staff and `design.edit` checks (`...sql:20-25`); the function is security-definer, so these checks are essential and are present.
- A cashier or other authenticated staff member without `design.edit` cannot read version metadata. The runtime SQL contract exercises this denial (`supabase/tests/app_design_version_history_pagination_test.sql:140-151`).
- A caller cannot request an unbounded response: null/default limits resolve to 30, values are clamped to 1–100, and the query reads at most one look-ahead row (`...sql:12-13,34-43`).
- Cursor traversal filters strictly below the prior version and orders by the unique key descending (`...sql:32-37`). There is no dynamic SQL or caller-controlled relation/column name.
- Returned fields are version metadata only; the design document is not included (`...sql:48-57`).

No concrete exploit was identified in this scope. Concurrent publish/delete operations can naturally change the set seen by later page requests; the API does not claim a snapshot held across requests. The dialog deduplicates appended records and retains the latest-page cursor.

## Test Coverage and Blast Radius

- The rollback-contained PostgreSQL contract creates 105 synthetic versions, traverses pages without duplicate or unordered versions, enforces the 100-row cap, verifies anonymous execute denial, and verifies cashier denial. The latest isolated replay containing this contract passed with zero failures (457 migrations, 35 schema assertions, 29 SQL behavior contracts, 2 concurrency checks).
- Admin RPC transport tests assert function name, cursor and limit; the editor test exercises appending a second page. The focused Admin editor/page-isolation/token suite passed 73/73.
- One runtime repository call site reaches the RPC through `VisualEditorCubit.loadVersionPage()` and the history dialog. This is a low caller blast radius; the RPC itself is a public PostgREST entry point and is reviewed as high-risk authorization code.
- The SQL contract runs against the disposable local PostgreSQL replay only. There is no hosted RLS/RPC/grant result because the migration remains unapplied pending verified recovery and current-ledger access.

## Result and Limits

No change was made during this review. The migration remains a local pending candidate; its hosted status is unknown. No remote database was queried or changed, no production data or active theme was touched, and Modern remains unpublished.

**Analysis coverage:** one migration, one repository boundary, one UI call path, and associated SQL/Dart tests. Historical context reviewed through the existing endpoint in migrations 226/252 and `git blame`; no security code was removed in the new migration. No full-project security audit, hosted authorization test, or device profile is claimed.
