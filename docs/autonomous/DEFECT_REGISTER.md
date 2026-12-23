# Customer Application Defect Register

**Updated:** 2026-12-22 UTC  
**Scope:** Customer Flutter app and its connected Supabase contracts. Production
was inspected read-only during this pass.

## Latest verified Customer findings (2026-12-22)

The latest post-Realtime Customer suite is **2,328 passed, 44 skipped, 0
failed** (exit 0; zero test error events). The route fixture captured 54
destinations / 13 argument fixtures / 216 Arabic-English phone/wide images,
with zero skipped routes and render exceptions. Golden review found 156
existing pixel mismatches and 60 missing baselines; none was changed. Root full analysis passed with no
issues in 522.0s; the final Release APK built in 179.8s at 86,649,500 bytes.
It was not installed/launched because the sole emulator held an active
Customer session and could not be cloned read-only. Older Customer totals and
the preceding APK measurement below are historical and superseded.

| Priority | Defect and evidence | Local fix / regression | Status and impact |
| --- | --- | --- | --- |
| P1 | Preview `AuthGuard` used only process auth state, so embedded preview routes hit the sign-in wall and hid real protected-page behavior. | Added `PreviewModeScope` wired by `AppProviders`; AuthGuard admits scoped preview while regular guests remain gated. `test/auth_guard_preview_mode_test.dart` proves both sides. | **Fixed locally.** Preview uses its closed repository layer; this does not authorize customer actions. |
| P1 | Personal bundle and reservation repositories read `SupabaseService.client` in constructors. No-backend preview failed during widget creation instead of showing a recoverable screen. | Client resolution is deferred until repository access. `customer_repository_startup_test.dart` proves construction succeeds and reads still fail explicitly. | **Fixed locally.** Pages now render and expose their normal recoverable failure state when backend is unavailable. |
| P1 | Reservation Cubit started reservations and event reads in parallel, then awaited sequentially. If both failed, the second Future's rejection escaped observation. | Replaced sequential Future awaiting with `Future.wait<Object>` and added a simultaneous backend-failure regression. | **Fixed locally.** Error is reduced to one recoverable reservation state. |
| P2 | Static route capture activated the card preview's native accelerometer on a VM without the plugin; asynchronous method-channel failures contaminated later route cases. | Route fixture sets system reduced motion, which is also the intended accessibility state. | **Harness fixed.** 212/212 images rendered and no route errors. This is not a device sensor runtime claim. |

| Priority | Defect and evidence | Local fix / regression | Status and impact |
| --- | --- | --- | --- |
| P0 | Seven `quote_checkout` 404s were recorded 2026-12-21 12:17–17:07 UTC. The same 17:07 minute has a PostgreSQL `42P01: missing FROM-clause entry for table "v"`, matching the former `v.discount` reference. | Production already recorded correction version `20261221191235`; its current function body uses `v_discount`. Read-only logs after that version contain zero quote 404s and four 200s. | **Historical root cause confirmed and corrected in Production before this pass.** One quote 400 was later recorded; available logs cannot correlate it to a specific SQL error. |
| P1 | `public.coupon_line_breakdown` is declared `STABLE` but calls `orders.replace_customer_cart()`. A read-only PostgREST transaction rejects the write with SQLSTATE 25006 / HTTP 405; five matching gateway events were observed. | `supabase/migrations/20261222073903_customer_coupon_breakdown_read_only.sql` resolves only the authenticated customer's synchronized cart. `supabase/tests/checkout_coupon_quote_test.sql` verifies line discount and unchanged cart revision. Synthetic PostgreSQL 17.12 fixture passed. | **Local fix prepared, not deployed.** Coupon line attribution can fail; authoritative quote coupon total is a separate contract. |
| P1 | `available_pickup_slots` compares an unqualified `slot_start` name while the PL/pgSQL function also has an OUT variable with that name. A direct read-only Production call reproduced SQLSTATE 42702; the connected ledger did not contain the local correction. | `supabase/migrations/20261221145002_fix_ambiguous_pickup_slot_capacity_lookup.sql` uses `v_slot_start`. `supabase/tests/pickup_schedule_availability_test.sql` covers both days and slots. Synthetic PostgreSQL 17.12 fixture passed. | **Local fix prepared, not deployed.** Customers can see no pickup dates or get a schedule error despite configured branch windows. |
| P1 | Hosted `public.bundles` is an updatable owner-privileged view without `security_invoker=true` and grants anon DML while base `catalog.bundles` relies on RLS. | Existing local migration `supabase/migrations/20261213110000_secure_public_bundle_view.sql` sets invoker security and reconciles grants; `supabase/tests/public_bundle_view_security_test.sql` asserts anon read-only plus Admin writes gated by base RLS. | **Confirmed hosted security gap; local fix only.** Do not apply until backup/restore safeguards are verified. |
| P1 | Hosted anon can execute customer-memory SECURITY DEFINER overloads and `coupon_availability()`, whose aggregate redemption count is global. | Existing local `supabase/migrations/20261213120000_revoke_exposed_customer_rpc_execute.sql` restricts memory RPCs to service role and coupon availability to authenticated/service role. `supabase/tests/customer_rpc_execute_privileges_test.sql` checks grants. | **Confirmed hosted information exposure; local fix only.** Keep invitation-token lookup and intentionally public catalog RPCs separately reviewed. |
| P1 | A full Customer test attempt exposed an unresolved `CustomTextButton` reference in `CategoriesStaleNotice`, caused by a missing import in dirty local category changes. | Added the existing shared widget import in `lib/features/categories/presentation/views/widgets/categories_stale_notice.dart`. | **Fixed and verified locally.** Full Customer suite: 1,934 passed, 44 skipped, 0 failed; root analyzer exited 0. |
| P2 | Personal bundle images had a distinct signed URL cache identity; lookup/signing also delayed image-ready data. | Existing local work starts signing and product lookup in parallel and uses an owner-scoped immutable Storage-path cache key. Focused repository coverage exists. | **Code path improved; first-load timing not measured on representative hardware.** Initial download still depends on network. |
| P1 | Checkout showed a generic price-refresh failure for a delivery-minimum rejection. Production logged one quote HTTP 400 near a PostgreSQL `23514: order total below delivery minimum` event, but no request ID correlates them. | `CheckoutCubit` maps that SQLSTATE/message to the existing localized minimum-order copy, checks successful authoritative quotes against the selected zone threshold, and suppresses retry for an unchanged rejected quote. Regression covers the server rejection and forced same-signature retry. | **Local fix and regression verified.** Other HTTP 400 causes remain unclassified until request-level correlation is available; Production was not changed. |
| P2 | Checkout can appear stuck or retain stale quote errors after route return/cart changes. | Existing implementation bounds requests, deduplicates quote/coupon work, guards stale generations, preserves cart snapshot and refreshes recoverable failures on route re-entry. Known business rejections are excluded from that retry. | **Local regression coverage passed.** Generic backend failures retain a manual Retry action. |

## Acceptance gates still open

- Isolated PostgreSQL 17.12 replay completed: 576 versioned files and all listed
  behavior/concurrency checks passed with 0 failures. This is not Production
  deployment evidence.
- Fresh full Customer suite completed: 1,936 passed, 44 skipped, 0 failed;
  targeted analysis of the five modified Dart files reported no issues (the
  earlier full root analyzer also passed). Android Release APK rebuilt after
  the Checkout quote fix in 152.3s (82.4 MB); Gradle emitted a future plugin
  compatibility warning but completed successfully.
- Static route capture rendered 40 screens in Arabic and English at phone and
  wide sizes. Eleven matched existing goldens and 29 differed. Some differences
  are reviewed (Home error state, welcome image, Loyalty empty state, phone
  authentication copy, shared button shape); the remaining pixels still need
  visual review. Ten argument routes and three map/backend-bound routes were
  not captured. The harness runs offline preview fixtures, not live journeys.
- Install/use a supported Deno runtime, then run Moyasar Edge tests and type
  checks. No external provider was called.
- Capture real sandbox payment, webhook/reconciliation and order-history
  evidence; no payment sandbox credentials were available in this pass.
- Measure representative-device startup, image, checkout, API, frame and memory
  performance before claiming improvements.
- Verify authenticated Customer end-to-end behavior in an isolated backend;
  no live payment/provider journey was performed. Android release build passed;
  iOS cannot be built on this Windows host.
- Verify a recoverable Production backup and restore drill before applying
  local database fixes. No Production DDL was issued in this pass.

## Latest Customer checkout verification (2026-12-22)

The current local Checkout changes close stale-response, pricing-invalidation,
coupon-breakdown, selection-preservation and payment-recovery defects in the
client. Repository network calls now have bounded deadlines, and online order
submission still requires an authoritative versioned quote. Focused Checkout
and payment regressions passed **120/120**. The complete Customer suite passed
**1,958**, skipped **44**, failed **0**. Full Flutter analysis reported no
issues in 185.7 seconds. One Android Release APK built successfully in 93.5
seconds at 82.6 MB.

Offline emulator startup with a local unreachable endpoint confirmed a
retryable connection failure state rather than an indefinite spinner. It did
not exercise authenticated checkout or payment. No performance improvement is
claimed: cold debug startup logged 245 skipped frames, and release performance
was not measured on representative hardware. The 40-route preview capture has
29 golden differences awaiting visual review, and ten argument routes plus
three map/backend-bound routes were not captured. Fresh SQL/Moyasar Edge
contracts, live charge/webhook/recovery and isolated authenticated E2E remain
blocked by missing local backend tools and sandbox credentials. Production
was unchanged.
