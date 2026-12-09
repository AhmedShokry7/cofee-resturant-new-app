# Real Application Test Tracker — 2026-12-09

**Worktree:** `codex/security-performance-hardening` at `a4b228f6bd8805b8be1405ee795cab449676fc63`
**Hosted target:** `webzzasosevzymftgszn`
**Status:** Deployment authorized but stopped at read-only preflight before any hosted write because unresolved payment records depend on pre-migration checkout payloads. No hosted schema change, Edge deployment, financial transaction, customer/admin record mutation, or load stage was run.

## Deployment preflight — 2026-12-09

- Project listing confirmed `webzzasosevzymftgszn`, `cofee-resturant-new-app`, production, `ACTIVE_HEALTHY`, region `ap-northeast-2`. `supabase/config.toml` in the security worktree names that exact project. No project was created.
- Both target migration versions are absent from `supabase_migrations.schema_migrations`; the pre-migration state matches the expected release gate: `orders.carts.revision` and `orders.cart_mutation_receipts` are absent, versioned cart RPCs are absent, and the old `replace_cart` / coupon-validation signatures remain. Hosted `catalog.search_products` remains executable only by `service_role`, as expected. The full historical chain was not replayed.
- Current deployed function baseline was captured read-only: `catalog-search` v1 (`verify_jwt=false`), `moyasar-prepare-payment` v19 (`verify_jwt=true`), and `moyasar-charge-saved-card` v19 (`verify_jwt=true`). No unrelated function was selected for deployment.
- Recovery archive exists at the private local backup path; 4,768,600 bytes, SHA-256 `60AE0DEED99F07334F1F535BB160AF576DD5FC82DCD95575CC1164034491CB77`. The archive manifest hash matches and `pg_restore --list` succeeds (4,923 entries). It contains table data, including auth and migration-history data. Full isolated restoreability remains unproven; earlier rehearsals failed on hosted-role `ADMIN OPTION` and unavailable `pg_cron`.
- **Blocking payment dependency:** live read-only counts show 4 `pending` rows in `public.moyasar_checkout_intents`; none has a `cart_revision` in `checkout_payload` (created Nov 28–29). There are also 8 `pending` rows in `payments.payment_transactions` with no matching checkout intent (created Nov 26–28). The approved finalizer rejects a captured intent lacking a cart revision. Provider state/expiry for these rows is not verified. Deploying the approved RPC/function contract could strand a later payment completion, so no migration or function was deployed. No payment rows were changed.
- The CLI migration-list query from the security worktree could not authenticate its database login role with the supplied CLI token. Direct read-only SQL using the existing configured DB credentials confirmed the target versions and relevant prerequisites. Project and function metadata reads through the CLI succeeded. No credentials were printed.

## Completed and verified

- **Tool recovery:** PostgreSQL 17.12 and Supabase CLI 3.4.0 were recovered from `.tools` and invoked by absolute path. Supabase CLI listed the existing linked project successfully; no project was created. A schema-only dump of the live app schemas was restored to an isolated local PostgreSQL 17 cluster at port 55465. Hosted app-schema role names and relevant extension versions were mirrored; no customer rows were copied.
- **Migration replay:** `20261209071012_cart_revision_idempotency.sql` and `20261209100000_catalog_search_normalize_input.sql` both applied to that isolated hosted-schema baseline. Function/table ACL contracts passed, including the live catalog search grants. Synthetic catalog normalization matched canonical Arabic normalization. Payment finalization test passed on the isolated DB after correcting its identity-profile fixture to the actual schema; test transaction rolled back.
- **Cart concurrency/idempotency:** Two concurrent local `replace_cart_versioned` calls with the same starting revision produced one accepted cart update and one `cart_revision_conflict`. Retrying the winning operation ID returned the same cart and revision 3; the receipt table contained one operation receipt. All fixtures and records were local to the isolated DB.
- **Customer app:** Existing synthetic Customer identity authenticated in an isolated Chrome profile. Home, live category/product content, and authenticated read flows rendered. Session survived reload. Read-only profiling mode was used; no customer/cart/order writes were sent. `get_my_cart_snapshot` returned 404 because the pending migration/RPC is not deployed, so hosted cart synchronization and checkout remain release-gated. No insecure fallback was added.
- **Admin app:** Existing synthetic Owner and Branch Manager identities each authenticated successfully in separate isolated browser contexts (Auth token endpoint 200). Owner dashboard rendered live metrics and management navigation. Branch Manager dashboard rendered branch-scoped operational counts and omitted Owner-only Products and other management sections. No Admin mutation controls were used.
- **Idle performance:** Before the marquee change, 3 normal 5-second Home windows showed renderer CPU 4.70–5.42 CPU-seconds per 5 seconds, GPU 1.99–2.17, frame p95 26.8 ms, 75–113 frames over 16.7 ms, and up to four long tasks. Reduced-motion samples showed renderer 0.62–0.68 and GPU 0.27–0.30 CPU-seconds per 5 seconds. A first scroll-throttle-only change did not materially help. Replacing the per-frame ticker with a lifecycle-managed 33 ms timer kept marquee motion and pause/resume behavior; three normal windows then showed renderer 2.37–3.01 (median 2.51), GPU 1.27–1.57 (median 1.38), frame p95 13.5 ms, one missed frame per window, and no long tasks. Idle windows had no repeated network requests after the initial banner image load. The focused marquee suite passed **13/13** after the final timer change. This is an isolated Chrome profile build; process-group memory varied about 1.19–1.21 GB and includes browser/GPU overhead, so it is not tab-only Flutter memory.
- **Other focused suites:** Cart/checkout/payment suite passed **74/74** before cleanup; the focused post-cleanup subset passed **9/9**. Deno check/lint passed for `catalog-search`, `moyasar-prepare-payment`, and `moyasar-charge-saved-card`; focused Deno tests passed **14/14**.

## Analyzer status

- The previous full Customer Flutter analysis reported **189 diagnostics** and exit 1. The raw machine output from the current rerun was not produced, so an updated error/warning/info classification is not available.
- The earlier repository static audit is a separate source-level inventory: 10 WARNING records and 14 INFO records (12 lint-style recommendations, 1 static warning, and 1 hint). It must not be presented as the classification of the 189 Dart analyzer diagnostics.
- Two supported CLI attempts (`flutter analyze --no-pub --no-plugins --machine`, then Dart SDK `dart analyze --format machine`) stalled without output. The IDE Dart language server was already active and grew from roughly 1.7 GB to over 4 GB during the attempts; the CLI spawned its own analysis server and plugin/compiler processes. Only processes started by these attempts were stopped. The IDE server and parallel emulator sessions were left intact. Analyzer diagnostics still need a stable, lower-memory run before classification and fixes can be completed; no lint rules were weakened and no diagnostics suppressed.

## Confirmed source changes in this worktree

- `lib/features/cart/presentation/manager/cart/cart_cubit.dart`: explicit empty-branch guard before branch cart synchronization.
- `lib/features/checkout/presentation/manager/checkout/checkout_cubit.dart`: removed unnecessary null assertions.
- `lib/features/home/presentation/views/widgets/category_marquee.dart`: replaced per-frame `AnimationController` tick updates with 33 ms timer-driven scroll updates while retaining continuous marquee behavior and existing pause/resume/reduced-motion behavior.
- `test/home_categories_marquee_test.dart`: coverage for coalesced scroll updates; 13/13 focused tests passed.
- `supabase/functions/_shared/moyasar.ts`, `catalog-search/index.ts`, `moyasar-prepare-payment/index.ts`, `moyasar-charge-saved-card/index.ts`: typed provider result guards and record validation; Deno checks passed.
- `supabase/tests/moyasar_checkout_finalization_test.sql`: corrected synthetic profile fixture to actual `identity.profiles` columns.

## Remaining release gates

- Hosted `get_my_cart_snapshot` is absent until the migration is deployed. Hosted cart sync, coupon validation against the new RPC contract, cart mutation, checkout/order creation, loyalty/wallet mutations, payment preparation/finalization, and payment provider callbacks were not exercised against hosted writes. Payment tests were isolated and rolled back; no real money was moved.
- Customer search, account changes, cart, favorites, offline mutation replay, coupons, subscriptions, notifications, and AI remain unverified or require additional controlled tests. The customer UI session used read-only profiling safeguards.
- Admin dashboard and role navigation were verified, but deep branch permission enforcement, product CRUD, order workflows, payments, reports, notifications, and AI were not exercised. No Admin writes were made.
- Supabase CLI authentication to the existing project is usable for listing, and database read-only access succeeded through the configured environment. Management API reads remain unavailable with the CLI token context previously reported as `401 Invalid access token`; do not expose or print credentials. If an action requires refreshed credentials, request only that supported login action.
- Local schema replay confirms migration behavior against the captured hosted app schema, not hosted deployment permissions, live data edge cases, operational rollback, or resource headroom. No hosted writes/deployment occurred.
- The old 10-user load stage remains aborted and unrun. Prepare the corrected Dart HTTP harness only after separately approved deployment, then obtain explicit approval before any hosted workload. Do not increase concurrency without measured stage success and verified infrastructure headroom.

## Coordinated candidate deployment package

1. `20261209071012_cart_revision_idempotency.sql`
2. `20261209100000_catalog_search_normalize_input.sql`
3. Edge Functions: `catalog-search`, `moyasar-prepare-payment`, `moyasar-charge-saved-card`
4. Matching Customer client release using the versioned cart and checkout contract

Order remains: resolve and verify the pending-payment provider states without changing customer/payment records, confirm the release preconditions again, apply the two migrations in timestamp order, deploy the three functions, then release the matching client. A hosted 10-user stage requires separate explicit approval after deployment.
