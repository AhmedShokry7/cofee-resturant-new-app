# Backend Integration Handoff — 2026-12-08

## Baseline

- Existing production project: `webzzasosevzymftgszn` (`cofee-resturant-new-app`), PostgreSQL 17.11.
- Approved Edge batch: 13 functions deployed and source/JWT/version checked. Do not add or deploy other functions.
- Accepted database baseline plus final legacy checkout repair: 21 non-destructive forward repairs applied and verified. Direct ledger count 450.
- Current CLI view: 469 local, 445 parseable remote, 400 matched, 69 local-only, 45 remote-only. Five malformed remote IDs are skipped by CLI parsing.
- PostgreSQL and Storage backups and Edge rollback snapshots remain under ignored `.tmp/verified-recovery-20261208-113203/`. Storage integrity is verified, but a complete isolated PostgreSQL restore/recovery rehearsal remains unproven.

## Targeted migration and contract classifications

| Area | Classification | Current evidence and action |
|---|---|---|
| Auth and customer checkout | **Confirmed defect fixed; applied and verified** | The normal `place_order_with_lines`, quote, pickup-schedule and Moyasar finalization paths route through the Auth-backed phone guard. Live catalog inspection found legacy `public.place_order` still executable by `authenticated`, calling `orders.place_order` without the guard. Migration `20261208144700` adds the trusted Auth check after the idempotent replay return and before order writes. Live postconditions confirm the phone check, replay ordering, original grants/security attributes, and denial on the internal unlimited helper. |
| Catalog search and inventory | **Applied/equivalent** | `20261208142349` restricts the exposed catalog search RPC to `service_role`; deployed `catalog-search` enforces the trusted quota. Customer repository uses the Edge boundary. Existing inventory/RLS/RPC contracts remain present. |
| Orders, checkout, payments and refunds | **Applied/equivalent, with handler coverage closed** | `20261208180000` and the previously accepted payment repairs cover claim/finalize serialization. New mocked handler tests cover prepare-payment idempotency and server pricing, confirmed refund sequencing, ambiguous outcomes, and counter refunds. No provider request is made by tests. |
| Coupons and loyalty | **Applied/equivalent** | Coupon transaction serialization, branch scoping, loyalty redemption and returned-balance contracts are present in the accepted repairs and focused SQL tests. No balance or coupon rows were changed. |
| Subscriptions and reservations | **Applied/equivalent** | Branch authorization and customer subscription scope were live-checked; reservation integrity/cancellation contracts exist. No subscription or reservation business rows were changed. |
| Delivery and marketing | **Applied/equivalent** | Delivery authorization/state and marketing event capture repairs are among the accepted 21. Current tracker evidence covers the live postconditions; no events/orders were manufactured. |
| Notifications | **Applied/equivalent** | Error-redaction repair and notification RPC compatibility are verified. Real email, SMS and push sends were not run. |
| HR and finance | **Equivalent for reviewed schema/RPC contracts; end-to-end hosted workflows unverified** | Finance privilege and HR scope contracts are retained in the reconciliation artifacts and local SQL suite. Their differences from historical migration filenames/bodies are provenance-only unless a current contract fails; do not replay those historical files. |
| Admin AI | **Applied/equivalent** | Approved `ai-assistant` v58 is deployed; public health output is generic; all approved Edge suites/type checks passed. Admin workflow remains part of final integrated testing. |
| Theme Studio | **Equivalent/currently verified** | Read-only live validator checks accepted v3 screen overrides and reject unknown screens/presets and v2 overrides. Modern helper/trigger functions remain private; authenticated publish and preset RPCs retain `SECURITY DEFINER` and pinned empty search paths. Classic remains active; Modern remains unpublished. |
| `appSettings` | **Intentionally unavailable** | Earlier owner decision keeps the destination disabled until a safe allowlist exists. This is not authorization to restore broad `settings.write` access. |
| Historical migration differences | **Superseded, historical-only, or provenance-unresolved** | The preserved statement/body CSVs reflect dated pre-remediation snapshots. Exact filename matches alone do not prove equivalence. Do not replay historical migrations or fabricate ledger rows; current targeted contracts above determine repairs. Five malformed legacy IDs remain CLI-unparseable. |

## Applied migrations

The 17 previously accepted versions remain the baseline: `20261208113212`, `20261208114155`, `20261208115335`, `20261207221751`, `302`, `304`, `305`, `306`, `20261208024503`, `20261208100000`, `20261207114325`, `20261207192600`, `20261207192700`, `20261207210000`, `20261208150000`, `20261208170000`, and `20261208180000`.

Four later verified versions bring the total to 21: `20261208135443`, `20261208141126`, `20261208142349`, and `20261208144700`.

`20261208144700` was applied with the owner's exact approval after the CLI safety gate. Live verification confirmed ledger version/name, guarded function body, preserved ACL/search_path, idempotent replay ordering, and current direct ledger count 450. The CLI comparison now reports 469 local / 445 remote / 400 matched / 69 local-only / 45 remote-only.

## Focused verification

- Approved 13-function deployment: 321/321 Deno tests; `deno check` across all 13 entrypoints; safe unauthorized/method probes.
- New prepare-payment/refund-order handler coverage: 3 focused Deno tests passed, covering existing/new checkout intent behavior, authentication, confirmed refund sequencing, ambiguous provider outcomes, and counter refunds. Both entrypoints and both test files pass `deno check`; all provider interactions are mocked.
- Migration chain and dependency tests after the pending legacy guard: 15/15 Flutter tests.
- Live read-only Theme Studio checks: valid v3 overrides pass; unknown screen/preset and v2 override return the expected validation codes; private Modern helper denied to anon/authenticated; publish/preset RPC privileges remain as expected.
- Live read-only checkout inventory: current routes use the guarded core; the legacy public route is now covered. The new phone check preserves same-key replay and precedes new order work.
- No real deletion, payment, refund, message, theme publication or business data mutation was performed in verification.

## Integration file overlap

Compared the backend worktree's changed paths with the two isolated M3 worktrees. Customer overlaps are:

- `lib/features/auth/data/repositories/supabase_auth_repository.dart` — backend now sources verified-phone state from Supabase Auth `phoneConfirmedAt`; merge this contract with the Customer auth UI work.
- `test/auth_provider_contract_test.dart`
- `test/migration_chain_test.dart`
- `test/migration_chain_dependency_test.dart`

No modified backend file intersects the isolated Admin M3 worktree. No files in either UI worktree were changed. Shared migration and Edge Function changes do not overlap the UI branches by path.

## Remaining integration gates

1. Integrate Customer and Admin M3 worktrees, resolving the Customer auth repository overlap above.
2. After integration, run the comprehensive suites and release builds once. Include authenticated Customer/Admin workflows and the backend domains above; keep real provider/destructive operations mocked or disabled.
3. Keep restore status as **unproven** until a complete isolated PostgreSQL restore/recovery rehearsal is completed. Do not treat the verified archive/Storage hashes as a restore test.

## Integration readiness

**Ready for Customer/Admin integration:** The legacy checkout bypass is closed and verified; the trusted Auth phone guard covers the legacy and current customer checkout entry points while preserving existing idempotent replay. Integrate the isolated visual worktrees next. Comprehensive final tests and release builds belong after all three workstreams are integrated.
