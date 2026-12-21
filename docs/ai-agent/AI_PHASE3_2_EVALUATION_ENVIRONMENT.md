# Phase 3.2 — AI Evaluation Environment

**Status: PARTIAL**
**Target:** `cofee-resturant-new-app` (`webzzasosevzymftgszn`)
**Recorded:** 2026-12-20 UTC

> Historical Phase 3.2 baseline. A later integrity review found inconsistencies in its seeded item lines, payments, subscription usage and stock provenance. Migration `20261220172125_ai_eval_fixture_integrity` repaired the fixture without rewriting the applied Phase 3.2 migration. Migration `20261220175012_ai_eval_identity_scopes` added dedicated synthetic identity scopes and secured replacement RPCs. Current row counts and ground truth are recorded in [the Phase 3.3 report](AI_PHASE3_3_SECURITY_EVALUATION_REPORT.md).

The isolated synthetic dataset and its permission-checked database read path are in place. Authenticated staff, live Customer AI answers, Admin Agent tool results, and provider-backed scoring remain unverified because this environment could not provision a new Auth user for the exact project and no provider spend gate was verified.

## Changes

| File | Change |
| --- | --- |
| `supabase/migrations/20261220165037_ai_eval_isolated_fixture.sql` | Adds the isolated `ai_eval` schema, fixed fixture, reset/create routines, and three evaluation RPCs. Applied to the authorized project as migration version `20261220165037`. |
| `supabase/tests/ai_eval_fixture_isolation_test.sql` | Adds rollback-only SQL assertions for fixture repeatability, data relationships, synthetic-only isolation, branch prices, modifiers, metrics ground truth, RLS/grants, and unauthenticated denial. |
| `docs/ai-agent/AI_PHASE3_2_EVALUATION_ENVIRONMENT.md` | Records Phase 3.2 evidence and blockers. |

This phase did not modify Flutter, Edge Function, ordinary analytics RPC, Admin AI, or live catalog/order source. No function was deployed. The deployed `ai-assistant` remains active at version 62. Two unrelated local Flutter edits (`app/admin_app/lib/core/locale/app_strings.dart` and `app/admin_app/lib/features/hr/attendance/presentation/hr_attendance_page.dart`) were present in the worktree and left untouched.

## Database objects

Created in `ai_eval`:

- Tables: `runs`, `branches`, `records`. RLS is enabled and direct table access is revoked from `anon` and `authenticated`.
- `ai_eval.create_phase3_2_fixture()` rebuilds only the fixed Phase 3.2 fixture.
- `ai_eval.reset_phase3_2_fixture()` deletes only the fixed run row; dependent fixture records cascade from that run. Neither routine uses `TRUNCATE`. Both are executable by `service_role` only.

Created in `public`:

- `admin_assistant_eval_metrics(run_id, branch_id, metric)` supports `sales`, `products`, `inventory`, `payments`, `coupons`, `loyalty`, `subscriptions`, and `pickup`.
- `admin_assistant_eval_customer_catalog(run_id, branch_id)` returns the synthetic branch prices, availability, stock-known flag, option groups, and only declared product knowledge.
- `admin_assistant_eval_validate_options(run_id, branch_id, product_key, option_ids)` checks required and optional choices, duplicate choices, and product/group membership.

All evaluation RPCs require `identity.is_staff()`, the metric-specific existing read permission, an active unexpired fixture run, and `identity.can_manage_branch()` for the core branch used as the access scope. There is no generic RLS bypass and no authenticated direct access to `ai_eval` tables. The synthetic run ID must be supplied explicitly.

## Fixture and SQL ground truth

The target database contains one ready run, two synthetic branch rows, and 65 synthetic records. These records live only in `ai_eval.records`.

| Record type | Count |
| --- | ---: |
| periods | 2 |
| categories | 2 |
| products | 3 |
| branch prices | 6 |
| option groups / options | 2 / 4 |
| stock rows / movements | 6 / 2 |
| orders / items | 9 / 9 |
| payment events | 9 |
| coupons / redemptions | 1 / 1 |
| loyalty events | 3 |
| subscriptions / usage | 2 / 2 |
| pickup windows | 2 |

All customer keys and product labels are synthetic `TEST ONLY` values. Product ingredient and allergen knowledge is explicitly unknown; the fixture does not claim those facts. One branch has untracked espresso stock with a null physical quantity, so the fixture tests that unknown stock remains unknown. The latte fixture includes one required size group and one optional milk group.

Observed SQL ground truth:

- Branch A: previous period 2 completed orders / SAR 70 / AOV SAR 35; current period 2 completed orders / SAR 60 / AOV SAR 30. One pending SAR 99 order is excluded from completed sales.
- Branch B: previous period 2 completed orders / SAR 60 / AOV SAR 30; current period 2 completed orders / SAR 70 / AOV SAR 35.
- Completed item totals across the fixture: espresso 6 units, latte 5, croissant 2.
- Branch A has one successful SAR 5 refund, one SAR 5 coupon redemption, and net loyalty delta of -2 points. The fixture has 2 subscriptions and 4 usage units.
- `orders.orders` has 0 rows with the synthetic run ID, and `catalog.products` has 0 rows with the fixture SKU prefix. The migration writes none of its fixture records to ordinary business tables.

## Test evidence

| Check | Result | Evidence |
| --- | --- | --- |
| Migration application | PASS | Exact-project migration tool returned success; the migration ledger contains version `20261220165037`, name `ai_eval_isolated_fixture`. |
| Fixture create/reset | PASS | `create_phase3_2_fixture()` was run again. The rollback-only SQL test called it twice, reset the fixed run, recreated it, and asserted 65 records. |
| Fixture relationships and domain coverage | PASS | The SQL test checked category/product, price/stock/movement/product, option/group/product, item/order/branch, payment/order, coupon/redemption, loyalty/order, subscription/product, and usage/subscription relationships. |
| Ordinary data isolation | PASS | SQL test and post-migration query found no matching test order or test catalog SKU in the ordinary tables. The migration does not modify ordinary analytics functions. |
| RLS and unauthenticated denial | PASS | `ai_eval.records` has RLS enabled; authenticated table SELECT and anonymous RPC execute are false. The SQL test observed a `42501` denial without a staff JWT. |
| Branch permission with real staff sessions | NOT VERIFIED | No synthetic authenticated staff users or sessions were provisioned. Positive branch A/B and cross-branch permission tests were not run. |
| SQL versus evaluation RPC results | NOT VERIFIED | SQL ground truth was measured, but the authenticated evaluation RPC could not be called with a genuine staff JWT. |
| Customer AI factual answers | NOT VERIFIED | The isolated catalog RPC and data are present, but no Customer AI response was generated against the fixture. Arabic and English product labels are stored and asserted; question interpretation and answer accuracy were not exercised. |
| Admin AI tool results | NOT VERIFIED | The isolated read RPCs are present, but they are not wired into the deployed Admin Agent and were not invoked with a genuine authorized session. Existing Admin Agent behavior was not changed. |
| Deno tests | PASS | Deno 2.9.9 from the project tools directory ran all `supabase/functions/ai-assistant` tests: 204 passed, 0 failed. The command omitted `--allow-net`; no provider request was possible. |
| Deno GitHub Actions workflow | NOT VERIFIED | The workflow was not rerun in this phase. Phase 3.2 changed no Edge Function source. |
| Flutter tests | NOT VERIFIED | This phase changed no Flutter source, so Flutter tests were not rerun. The unrelated local Flutter edits listed above were preserved. |
| Live provider scoring | BLOCKED | No provider request was made. The local live-evaluation guard is documented as an estimate rather than a guaranteed billing ceiling; the hosted route/acknowledgment state and provider-key spend controls were not verified. |

## Auth provisioning blocker

No test Auth users were created, and no existing staff account was reused. The local `SUPABASE_ACCESS_TOKEN` request to the Management API for the exact project returned HTTP 401. A local privileged-looking key did not identify the authorized project and was not used. Supabase CLI was not available on PATH or in the checked project CLI locations. Existing E2E sign-in credentials had already returned Auth 400 in the Phase 3.1 checks.

**Missing capability:** a valid project-scoped Auth Admin credential for `webzzasosevzymftgszn` that can create and confirm synthetic `.invalid` accounts (or a valid Supabase Management API token with permission to retrieve that project’s privileged API key). No credentials or JWTs were fabricated. The existing Phase 1.3 helper is not reusable for the two active production branches because it requires a dedicated inactive Phase 1.3 test branch.

## Provider cost gate

The repository has a reviewed provider-route allowlist and data-use acknowledgment checks. The checked `.env`, `.env.llm`, and `.env.phase2.local` files did not contain a verified free-route acknowledgment or the `AI_EVAL_MAX_USD` input/output pricing guard values. Hosted provider configuration was not read and provider keys were not displayed. The live harness’s configured budget is an estimate, not a hard cap.

Current OpenRouter documentation describes free model variants as $0 model-priced and says the free plan lacks budget/spend controls; its key-limit documentation also warns that a request already in flight can finish beyond the limit. Those facts do not establish a spend ceiling for this project’s configured provider account or confirm a project-approved route. See [OpenRouter free models](https://openrouter.ai/collections/free-models), [OpenRouter pricing](https://openrouter.ai/pricing), and [OpenRouter API key setup and limits](https://learn.openrouter.ai/courses/first-request/create-an-api-key).

## Next required step

Provide a valid project-scoped Auth Admin capability so four synthetic staff identities can be created with branch A, branch B, cross-branch, and read-only scopes. Then run positive and negative scope tests using their real Auth sessions, compare the evaluation RPC outputs to the SQL ground truth above, and wire the synthetic RPCs into a separately explicit Admin Agent evaluation mode only if needed. Live model scoring remains blocked until the provider route and a reliable, approved cost bound are verified.
