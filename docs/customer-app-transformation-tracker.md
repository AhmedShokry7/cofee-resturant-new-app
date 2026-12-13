# Customer application transformation — execution tracker

Updated: 13 December 2026. Active work in `D:\final app\new_cofee`. This is a live work log, not a claim that the broad transformation is complete. The full transformation directive has now been received and is captured by the active persistent goal.

## Mission and guardrails

- Transform the customer Flutter app end to end; include Admin changes only where they directly govern customer-visible behavior, while preserving unrelated Admin scope and business workflows.
- Preserve existing user changes, all business data, the Moyasar immutable checkout/recovery/refund/settlement engineering, brand identity, authorization, and financial invariants.
- No linked-database reset/write, deployment, remote scheduled-job activation, or live financial transaction. Do not make schema changes without a separately reviewed SQL proposal and explicit approval.
- User supplied the complete transformation directive on 13 December 2026. The required deliverables and acceptance gates are being tracked under `docs/customer-app-transformation/`.

## Starting context (preserved)

See `docs/moyasar-payment-implementation-tracker.md` and `docs/engineering-upgrade-backlog.md`. At handoff: isolated fixture-assisted replay applied 479 migrations and passed six concurrency suites; 32 focused Edge tests, 88 customer payment tests, 51 Admin payment tests, 3 bilingual recovery layouts, one preview artifact test, and 24 cart/invoice targeted tests passed. Do not rebuild this milestone or weaken its financial checks.

## Repository inventory

- Customer application source: root `lib/` contains 529 files, of which 528 are Dart; 442 Dart files are in 31 feature folders. Root `test/` contains 1,036 files, of which 252 are Dart tests.
- Admin Flutter app: `app/admin_app/lib/` contains 1,125 files total and `app/admin_app/test/` contains 297 files total; there are 1,124 Dart files; `app/admin_app/test/` contains 297 files total, including 240 Dart tests. Existing customer/Admin full suite findings are in the engineering backlog.
- Product routes include onboarding/auth, home/catalog/search/product, cart/checkout/payment, orders/receipt/review, addresses, favorites, coupons, loyalty, subscriptions, reservations, notifications, profile/content and assistant/memory. Route source: `lib/app.dart`, `lib/core/navigation/app_route_generator.dart`.
- Existing page/design inventory: `PAGE_IMPLEMENTATION_TRACKER.md`. Historical UI audit: `docs/production-audit/UI_UX_AUDIT.md` (dated Nov 29, partial visual coverage; treat as historical evidence only).

## Initial comprehensive suite triage

Latest recorded run evidence: `.tmp/flutter-customer-full.log`, `.tmp/flutter-admin-full.log`. Individual prior event skip metadata: `.tmp/customer-comprehensive-current.jsonl`, `.tmp/admin-comprehensive-current.jsonl` (Dec 7 snapshots; compare against Dec 12 logs before calling current).

- Customer: historical run was 1,591 pass, 44 skip, 37 fail. Sixteen failures later passed focused follow-up groups; the focused work in this continuation has fixed multiple stale test contracts and a real missing reviews UI. A comprehensive rerun is still required; the current exact remaining count is not established.
- Admin: 1,710 pass, 5 skip, 23 fail. No baseline comparison was run; do not label these pre-existing.
- Customer skips: 43 integration checks require `SCHEMAS_EXPOSED=true`, Supabase URL/publishable key, and in some cases test-user credentials. They query real backend contracts and some mutate test-account state; run only with an isolated disposable project/account. The remaining image test is explicitly web-only (`skip: !kIsWeb`); Chrome execution was attempted but stalled in Flutter's iframe script diagnostic and was stopped, so it is classified but unverified.
- Admin skips: one invitation probe requires a test invitation UUID; three E2E checks require development Supabase credentials; the welcome-editor golden is explicitly gated by `GOLDENS=1`. A local `GOLDENS=1` attempt ran and failed at a 19.50% pixel mismatch; baseline was not regenerated.
- No skip is counted as passing. Convert safe cases to local fakes/contracts where appropriate; keep external credential-dependent checks gated until an isolated disposable project/account is explicitly provided.

## Work phases

1. **Baseline and scope:** preserve current tree; read root instructions, product/design/architecture contracts, routes, feature/data boundaries, database/backend manifests, tests, and historical audit documents. Mark each customer journey and direct Admin dependency.
2. **Test triage:** inspect each remaining customer and Admin failure at its stack/finder/API contract; inspect all skip causes; fix production defects first and repair stale tests only when behavior is verified. Run focused regressions and eventually the comprehensive suites after the batch of fixes.
3. **Customer journey review:** auth/onboarding; discovery/search/product options; bundles/favorites/cart; checkout/payment/recovery; fulfillment/orders/reviews; loyalty/subscriptions; reservations; profile/addresses; notifications/content; assistant. For each, trace UI → state → repository → RPC/Edge → permission/data contract → error/offline/retry behavior and RTL/accessibility.
4. **System review:** shared widgets/design tokens/themes/locales/navigation, image/network/performance/memory, app lifecycle/Android/iOS/web configuration, security/privacy, tests/CI, Supabase schema/RLS/RPC/Edge dependencies. Preserve database state; propose rather than apply schema changes without approval.
5. **Targeted corrections:** implement the smallest complete changes, retain brand and valid business behavior, add focused coverage without deleting/weakening tests, keep this tracker current.
6. **Final validation:** format/analyze, comprehensive customer/Admin suites, applicable local SQL/Edge checks, responsive bilingual widget checks, build/platform checks when available. Report all remaining environmental/merchant/deployment limits and actual test totals.

## Current phase status

- [x] Read Flutter mobile development skill and existing Moyasar/backlog context.
- [x] Confirm D: checkout branch and preserve working-tree changes.
- [x] Inventory package, feature/file counts, routes, existing audit/page trackers.
- [x] Extract individual skipped-test metadata and classify credential-gated cases.
- [x] Source-classify the conditional web-only customer image test and `GOLDENS=1` Admin welcome-editor golden; record safe execution limits and actual attempts.
- [ ] Reproduce/classify 21 customer test failures and 23 Admin test failures, one by one.
- [ ] Review all customer journeys/components/data contracts and direct Admin dependencies.
- [ ] Implement and regression-test the transformation scope against the supplied directive.
- [ ] Rerun comprehensive suites and update acceptance status.

## Current continuation results (13 December 2026)

- Focused customer image/design/skeleton/splash/subscription/home batch passed **81/81** after `DbImage` began honoring supported caller fit values and the fixed-height catalog skeleton stopped advertising a stale aspect ratio. Focused product reviews and subscription-plan detail tests pass; the product-detail suite has one remaining golden mismatch (54.88%, 158,052 px). Screenshots were inspected side by side; the captured page currently differs in price formatting, detail sheet geometry and content visibility from the checked-in preview. Do not update reference images until the design intent and all four locale/preset captures are reconciled.
- Product reviews previously fetched review data without showing the review rows. A localized full reviews section was added, including average/count, reviewer, verified purchase, body/title, pagination, retry and empty state. Widget tests for reviews now pass. Product-detail header controls now use 48dp `IconButton` hit areas with accessible tooltips.
- Replaced obsolete local-cart repository tests with the current snapshot API contract. Updated stale radius, product hero token, duration localization and subscription `autoRenew` fixtures. Focused tests are green except the product-detail golden noted above.
- An earlier isolated replay (`.tmp/db-replay-moyasar-final-20261212-2`) failed the checkout finalization contract and its dependent concurrency harness. The later replay (`.tmp/db-replay-moyasar-final-20261212-5`, 23:20 Riyadh) ran after the fixture change and passed all 479 migration files, configured SQL behavior contracts, and six concurrency suites with `Failures: 0`. No linked database was used. This remains fixture-assisted isolated evidence, not current hosted-state proof.
- A customer-web Chrome test attempt stalled in Flutter's iframe diagnostic and was interrupted. No passing claim is made.
- Local Flutter test invocations use `TEMP`/`TMP` under ignored `.tmp/flutter-system-temp` because the system C: temp volume was nearly full. This fixed the local output.dill write failure without clearing unrelated caches.
- Three independent read-only reviews found: no confirmed customer architecture defect in the reviewed composition/routes; no direct Supabase calls from customer presentation; 20 statically referenced customer RPCs matched local SQL definitions. A potential multi-request/non-atomic customer bundle mutation is being investigated for a transaction-safe remedy. Existing payment code and local pending migrations remain protected.

## Immediate next actions

1. Build the required transformation artifact set and reconcile source/test counts from the checked-out tree.
2. Trace the current isolated finalization SQL assertion to the fixture/snapshot contract and rerun the affected local contract and concurrency pair.
3. Inspect remaining customer golden mismatches and make only evidence-backed baseline or implementation changes.
4. Continue triaging each known customer/Admin full-suite failure, then run complete suites at the next phase boundary.
5. Audit bundle mutation atomicity; implement a forward-only local migration and isolated tests if the inconsistency is confirmed.

## Resume notes

Do not repeat the accepted Moyasar migration/Edge/payment suite unless a changed dependency requires it. Full customer tests take roughly eleven minutes and Admin tests about five minutes; run them at phase boundaries, not per small fix. The broad instruction body is still missing from the user message.




