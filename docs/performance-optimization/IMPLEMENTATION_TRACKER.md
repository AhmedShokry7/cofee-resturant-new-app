# Performance Implementation Tracker

Status key: [M] measured, [C] confirmed by source/config, [S] suspected, [U] unverified, [E] estimate.

## Milestone status

| # | Milestone | Status |
|---|-----------|--------|
| 1 | Baseline and recovery checkpoint | Done. Checkpoint made; current-tree profile baseline measured (see Measurements). |
| 2 | Startup | Partial. Health probe overlapped with local reads; design cache read once. Gain not yet measurable on the emulator. |
| 3 | Caching | Home persists safe product/bundle presentation DTOs and Categories uses scoped snapshots. Product Details keeps a guarded 5-minute memory cache; Full Bundle details and Search remain live with short-lived in-memory reuse; Favorites persists IDs only. Commercial fields remain authoritative and live. |
| 4 | Home / Categories / Products | Partial. Home checkpoint preserved (87 focused tests +36 model/repository tests). Categories/Product Details/Full Bundles/Search/Favorites now have single-flight or stale-response protections where applicable. |
| 5 | Networking | Partial. Catalogue ID filters are capped at 40 with at most three concurrent batches; safe reads retry once after 180 ms; pagination tests cover all option links. Realtime teardown is source-reviewed; end-to-end payload/request measurement and non-catalogue retry review remain open. |
| 6 | Images and rendering | Partial. Compression pipeline is complete as described in section 8. DbImage now derives physical decode bounds from layout constraints and DPR with a 4096 px cap. Runtime scroll/memory measurements remain open. |
| 7 | Database preparation | Prepared locally. Query/index evidence and hosted read-only diagnostics are documented in `DATABASE_OPTIMIZATION_PREPARATION.md`; no hosted changes or speculative indexes. |
| 8 | Admin app | Partial. Customers/staff directories use bounded server-side search/filter pages, stable ordering, separate totals and stale-response protection. Customer exports now fetch bounded 100-row pages when the local RPC is deployed and retain the full legacy RPC fallback until then. Existing catalogue/inventory/marketing paging and aggregate dashboard remain; HR shared employee picker remains full-list to preserve complete selection. Orders/financial reports were not changed under payment-workstream coordination. |
| 9 | Regression testing | Latest full source checkpoint: Customer 1,838 passed/44 skipped/0 failed with explicit Sandbox test configuration; Admin 1,815 passed/5 skipped/0 failed. Current static-analysis coverage remains unverified for Customer and Admin. |
| 10 | Final verification | Device acceptance remains pending. No valid comparable Profile recordings or cold/warm/offline timing, request-byte, frame-time or memory measurements were collected. |

## Recovery checkpoint [M]

- Ref: `refs/perf-checkpoint/20261214-144839` → stash commit `bd32219d`.
- Archive: `.tmp/perf-checkpoint-20261214-144839/` (tracked patch, tar of 26 untracked files, file list, HEAD and stash commit IDs).
- Working tree was not modified to create it.
- Pre-existing `stash@{0}` belongs to another owner and was left untouched.

Rollback for this checkpoint: restore tracked files with `git diff` from the patch file, and untracked files from the tar archive.

## Changes made

### 1. Option-group link read no longer truncates (P1 correctness)

- File: `lib/features/menu/data/repositories/supabase_product_repository.dart`
- Before: one read with `.limit(2000)` for option-group bindings, both for the menu-wide and batch cases.
- After: `_allOptionLinks` reads pages of 1,000 with `.range()`, ordered by `product_id, group_id`, and stops on a short page.
- Why: a single PostgREST response is capped by the server's `max-rows` setting. If that cap is below 2,000 (the common default is 1,000 [U] for this project), the bindings beyond it are silently dropped and their products lose option groups. The hosted `max-rows` value was not checked (read-only diagnostics not authorized in this phase) [U].
- Test: `test/supabase_product_repository_parallel_test.dart`, new group `option links paging`. The fake server now honours `offset` and `limit`. The new test uses 2,500 bindings and asserts three link requests and that the last product resolves. Existing tests still pass.
- Verification: `flutter test test/supabase_product_repository_parallel_test.dart` → all 24 passed. `flutter analyze` on both files → no issues.
- Rollback: revert the `_allOptionLinks` block and restore `.limit(2000)` in `_optionsFor`.
- Note on ordering: a row set that changes between pages can still shift rows. The stable order keys reduce this risk but do not remove it [E].

### 2. Startup: health probe overlaps local reads; one design-cache read

- Files: `lib/core/startup/app_bootstrap.dart`, `lib/main.dart`.
- Before: `StartupGate._start` read the design cache, then `bootstrapApp` read it again; the health probe started only after locale and cache reads.
- After: the probe starts at the top of `bootstrapApp` and is awaited only before `Supabase.initialize`. `StartupGate` starts one design read and passes it into `bootstrapApp({lastKnownDesign})`.
- Unchanged on purpose: probe-before-init. Most consumers gate on `SupabaseService.isReady`, so creating the client before reachability is known would change offline behaviour.
- Verification: `flutter analyze` on both files → no issues. `startup_gate_test`, `startup_logging_test`, `splash_view_test`, `design_*` and `main_*` suites → all 55 passed.
- Not covered by a new test: the single-read behaviour. `SupabaseDesignRepository` is constructed inside `bootstrapApp` with no injection seam [U].
- Rollback: restore the two original blocks (`lastKnown()` inside `bootstrapApp`, and `await reachable` replaced by `isSupabaseReachable(...)` inline); remove the `lastKnownDesign` parameter.
- Expected gain: about 0.35–0.66 s off the serial critical path when the gateway is reachable [E]. Not confirmed (see Measurements).

### 3. Catalogue read: review totals run in the same batch (P2 latency)

- File: `lib/features/menu/data/repositories/supabase_product_repository.dart`; test: `test/supabase_product_repository_parallel_test.dart`.
- Before: `getProducts` ran images and branch prices together, then a third sequential `product_reviews` read (`_withReviewSummaries`), i.e. three round trips per catalogue page.
- After: the review totals read depends only on product ids, so it joins the same `Future.wait` as images and prices (`eagerError: true`). The fetch is split into `_reviewTotals` (swallows its own errors, returns empty) and `_applyReviewTotals`. `search` keeps `_withReviewSummaries`, since its ids come from the search response.
- Test change: the "one error when both follow-ups fail" test now expects 4 requests (the review read is started alongside the others). The 24 tests pass.
- Verification: `flutter analyze` on both files → no issues; `flutter test test/supabase_product_repository_parallel_test.dart` → all 24 passed.
- Rollback: restore the sequential `return _withReviewSummaries(products);` after the `Future.wait`, and drop `reviewTotalsFuture`.
- Expected gain: one fewer sequential round trip per catalogue page, about 0.6–1.4 s [E, based on the gateway floor measured earlier]. Not yet measured on device.
- Note: a failed review read still returns products without review data, as before.

## Measurements

Baseline numbers come from the audit (`docs/independent-performance-audit/PERFORMANCE_BASELINE.json`) and from a current-tree re-measure.

Current-tree profile build (`build/app/outputs/flutter-apk/app-profile.apk`, before startup changes), emulator-5554, n=5:
- Profile cold start TotalTime: 1593, 2024, 2533, 3254, 3464 ms; median 2,533 ms [M].

After startup changes (same APK method, n=5 valid samples, one sample discarded as `TotalTime: 0`, meaning the activity was already foregrounded). This build also includes the option-link paging change, which does not run at startup:
- TotalTime: 2161, 4377, 2125, 2359, 2388 ms; median 2,359 ms [M].
- Difference (~170 ms) is inside the run-to-run spread (~2.1–4.4 s). No significant improvement is claimed [M].

Audit baseline (earlier build):

- Profile cold start (emulator, n=5): TotalTime median 1,690 ms [M].
- Gateway floors: `/rest/v1/` 401 ~0.35 s; `/auth/v1/health` 200 ~0.66 s; categories read TTFB 0.64–1.37 s [M].
- Visible content upper bounds: tab bar ≤ 6.9–8.0 s, first "Add to cart" ≤ 8.0–11.9 s [M, coarse].

## Startup trace (partial)

- `main()` calls `runApp(StartupGate)` before bootstrap [C].
- `bootstrapApp()` order: error logging → `AppLocale.initialize` → `SupabaseDesignRepository.lastKnown()` (design cache read, twice in total) → health probe (`/auth/v1/health`, 3 s timeout) → `Supabase.initialize` [C].
- The health probe runs strictly before `Supabase.initialize` and adds ~0.35–0.66 s serial latency [C, M from gateway numbers].
- `CartCubit` self-loads on creation and is created eagerly in `app_providers.dart` [C]. Checked for duplicate server reads: the constructor load runs with no branch, so the server read is skipped; the first `setBranch` performs the only server read [C]. No duplicate found.
- `WeatherCubit.load()` runs at provider creation and calls Open-Meteo plus `Geolocator` [C]. It feeds the Home recommendation subtitle and assistant context, and is reached from several Home-related entry points. Deferring it would add triggers in many places for little gain on the default Home path, so it was left unchanged [E].
- `CategoriesCubit` is app-wide and loads lazily through `ensureLoaded()` [C].

## 4. Caching assessment (no code change)

- `CacheManager` is an in-memory LRU with a 5-minute TTL and 512 entries [C].
- Categories writes `categories_list`, `categories_products_<branch>` and `categories_bundles_<branch>` through `CacheManager().set` [C], but nothing in `lib` or `test` reads those keys [C]. These writes are dead code, and the Categories first load always goes to the network.
- Home reads and writes its sections through `CacheManager` with branch-scoped keys [C].
- `ProductModel.toJson` does not write `averageRating`, `reviewCount`, `allergens` or `relatedProductIds`, but `fromJson` reads them [C]. A persistent cache built on `toJson` would show products without ratings or allergens until revalidation. A complete snapshot serializer with a round-trip test is required first [C].
- Persistent SWR for non-financial catalogue data (categories, products, bundles) stays blocked until that serializer exists. Cart, checkout, price, stock, payment and loyalty data must stay out of any cache-first path.

## 5. ProductModel allergen fix and snapshot serializer (Milestone 2A)

- Defect [C]: `ProductModel.copyWith` dropped `allergens` and `nameCopy`. The repository copies every product for the gallery and branch price, so allergen information from `catalog.products` never reached the UI.
- Fix: `copyWith` now carries `allergens` (replaceable) and `nameCopy`. The fix is in `lib/features/menu/data/model/product_model.dart`.
- New `toSnapshot()` / `fromSnapshot()` with `snapshotSchemaVersion = 1`. It is lossless for every field, including ratings, review count, allergens, related ids, and image URLs as a JSON array (the old comma join broke URLs containing commas). It throws `FormatException` for a different schema version, missing id, or non-numeric price. `toJson()` is unchanged.
- Tests: `test/product_model_snapshot_test.dart` (round trip, comma URLs, absent allergens stay absent, validation, copyWith preservation); `test/supabase_product_repository_parallel_test.dart` gains "keeps allergen information through the enrichment copies".
- Verification: 70 tests pass across the snapshot, copyWith, model serialization, and repository files. `flutter analyze` on changed files: no issues.
- Still open: persistent cache read path is not wired. Snapshot is now a prerequisite that is met; cache wiring, expiry, and scoping remain.

## Security check

- `.env` is ignored by `.gitignore` (`*.env`, `.env.*`) and is not tracked; no git history for `.env` [M].
- Service-role key presence in build artifacts: byte-level search of the three APKs returned no hits. A control file returned a hit, so the method works [M]. Limitation: only the raw string was searched; encoded or split variants were not exhaustively checked [U].
- No key values were printed or written to any file. The temp key file was deleted.

## Bottlenecks still open

- Sequential client reads during startup and screen load [S].
- No client-side cache layer confirmed for catalogue reads [S].
- Post-first-frame data fetch and rendering gap (≈ 5 s between first frame and visible content) [S].
- Option-group `inFilter` with very large product id lists may exceed URL length limits [S]; the same pattern existed before this change.
- Cart-conflict statistic (57,496) remains unverified and is not used as a baseline.

## Pending approvals (no action taken)

- Any hosted database change, index or migration applied to the hosted project.
- Re-enabling paused scheduled jobs.
- Credential rotation, hosted secret or storage changes.
- Reading the hosted `max-rows` setting, which requires a read-only diagnostic against the hosted project.

## Limitations

- Emulator x86_64 Android 17, not a production device.
- Working tree contains many uncommitted changes from other work; only the two files above were edited in this step.
- No DevTools frame profiling was run in this step.
- Cubit load triggers were traced for Cart, Weather and Categories. Preview theme, Firebase/push init and Home's own loads were not traced in full [U].

## 6. Categories persistent snapshot cache and lifecycle tests (Milestone 3, partial)

- Categories now reads a single versioned `CategoriesSnapshot` (categories, products, bundles) per scope `<locale>|<branch or base>` from `PersistentCatalogueCache` (SharedPreferences) before the network, then refreshes in the background. Dead writes (`categories_list`, `categories_products_*`, `categories_bundles_*`) removed [C].
- A partial dataset is never published as a complete one; a failed load with no data shows the error/retry state, not an empty state [C].
- Sign-out clears the persistent catalogue store. A write started before `clear()` is refused via an epoch guard, so a pre-sign-out response cannot persist [C].
- In-flight `load()` calls for the same scope share one request [C].

## 6a. Home persistent presentation snapshot (2026-12-15, implemented; device acceptance pending)

- Home uses the existing `PersistentCatalogueCache` envelope for a locale/branch-scoped public presentation snapshot: banners, categories, product text/images/layout metadata, and bundle text/images/component presentation metadata.
- Product and bundle presentation DTOs exclude price, discount, stock, availability and allergen assertions. Existing production cards display cached metadata with localized pending-price copy; cached product/bundle purchase and other commercial interactions are disabled until live data arrives. These DTOs are not authoritative commercial models.
- Existing shared envelope behavior provides schema version, 24-hour expiry, entry/byte bounds, corrupt-payload removal, and write epochs. Existing sign-out clears all catalogue cache entries.
- Safe serialization, cache adapter scoping/expiry/invalidation, and a cold persistent relaunch (second Cubit reading metadata before delayed refresh responses) are covered. Existing cache envelope retains locale/branch scope, TTL, corruption recovery, bounded payload and write epoch/sign-out protections.
- Status reconciliation (2026-12-15): final Home/cache/Skeletonizer regression batch **87 tests passed** after adding explicit empty-category cache resolution, deterministic delayed-banner geometry, and offline-refresh cache retention; ProductModel snapshot/repository compatibility suites **36 passed**; serial image/presentation/cold-hydration rerun **8 passed** before the added banner test. Published design section contracts are covered by renderer/order/parity tests and production-card geometry assertions. Flutter-rendered comparisons are at `test/screenshots/home-loading-vs-cached-product.png`, `home-cached-product-only.png`, `home-cached-bundle.png`; app fonts and icon font were loaded in the golden harness and the images visually inspected.
- Image reveal uses DbImage, stable constraints, motion token and reduced-motion/cache-hit bypass. Deterministic image widget suite passes 3 tests. Background refresh keeps cached content visible; optional sections resolve independently.
- Runtime/analyzer acceptance is pending. Focused analyzer stalled at `Analyzing 15 items`; overlapping Dart workers produced VM OOM/thread-creation diagnostics. A fresh `flutter run -d emulator-5554 --profile --no-pub` remained at Gradle `assembleProfile` during a bounded 60-second attempt, with unrelated payment-flow instrumentation active on the emulator. Old emulator captures are torn and invalid. No valid runtime timings, layout shifts, network counts, or frame metrics are claimed.
- The earlier `Products, Home, and Bundles: persistent wiring deferred` summary applies to other catalogue surfaces; Home presentation hydration is implemented. This does not mark full Bundles, Search, or Product Details persistent wiring complete.

- Refresh failure with a stored snapshot: the cubit keeps the snapshot and records `error`; the views show the error state only when no categories are present, so cached data stays visible and no false empty state appears [C].
- Epoch path: a response that arrives after `clear()` is not written back. The lifecycle test captures the epoch before `clear()`, so the write is refused; the test fails without the guard [C].

Tests (all pass, `+60` across the Categories, snapshot, cache, and ProductModel suites; analyzer clean on touched paths):
- Categories widget suite (six files, `test/categories_*` plus `test/banner_details_page_test.dart`): **33/33 pass, exit 0** [M] (`.tmp/categories-rerun-20261214.log`).
- `test/persistent_catalogue_cache_adapter_test.dart` (real SharedPreferences): scope isolation (branch, locale, account), expiry removal, corrupted JSON removal, wrong schema version removal, `clear()` keeps unrelated keys.
- `test/categories_cache_lifecycle_test.dart`: failed load with no cache shows error; failed refresh keeps stored snapshot; branch switch; cross-branch and cross-locale snapshot isolation; sign-out during refresh (pre-clear response not persisted; post-clear load persists); in-flight de-duplication.

Not yet measured on device. Estimated, not measured: removal of one sequential catalogue round trip on warm Categories (~0.6–1.4 s) [E].

## 7. Banner test failures: Fly-to-Cart regression (resolved in the shared tree; not a performance change)

- Earlier, the 7 `banner_details_page_test.dart` failures (`Could not find the correct Provider<CartCubit>`) came from a build-time `context.read<CartCubit>()` in `ProductCard.build` [M]. HEAD passed 12/12 [M].
- Re-verified 2026-12-14 on the current tree: `banner_details_page_test.dart` +12 all pass, `cart_animation_test.dart` +2 all pass, zero CartCubit errors [M]. The Fly-to-Cart owner changed the read to a lazy `getCart` closure (`product_card.dart`, modified 21:04).
- Other build-time `CartAdditionSpec` constructions remain listed for the owner to confirm (see handoff).
- Handoff: `docs/performance-optimization/FLY_TO_CART_BANNER_REGRESSION.md`. The Fly-to-Cart files were not edited and the banner tests were not weakened.

## 8. Centralized image compression and upload (Milestone 6, partial)

Full report: `IMAGE_COMPRESSION.md` in this folder.

- One pipeline per app (`lib/core/image_compression/`, mirrored designs): header inspection (format/dimensions/alpha/EXIF) → budget guards → skip-if-compliant → bounded quality/dimension ladder from the original bytes via `flutter_image_compress` (`compressWithList`, `keepExif: false`) → signature/dimension verification. Configurable per-purpose policies (avatar, review, complaint, support, product, category, banner, receipt) with soft targets and hard ceilings.
- Integrated at every real upload entry point: customer avatar (picker + repository final gate) and order-issue photo (target clamped to the server column's 300,000 decoded-byte limit); admin picker choke point with per-dialog policies, campaign FCM shrink, and product-editor save. Repositories, buckets, paths, RLS, payment and cart code untouched [C].
- Measured (Dart fallback codec, synthetic worst-case noise fixtures, debug VM): product 10.0 MB → 258 KB, avatar 2.3 MB → 70 KB, banner 3.4 MB → 495 KB, all within targets [M]. Native/WebP on-device sizes not yet measured [U].
- Tests: 25 new service/measurement tests per app mirror set (21 service + 4 measurement in admin; 21 service in customer) plus 106 existing focused tests re-run green; analyze clean on touched files [M].
- Open: on-device/Android/iOS/Web verification, server-side content sniffing and derivatives (reported, not changed), review/support/receipt flows do not exist yet (policies ready), Windows/Linux customer builds have no native encoder (admin covered by Dart fallback).

### Section 8 addendum: production-readiness verification (second pass)

Full evidence in `IMAGE_COMPRESSION.md` §10. Summary:

- Admin clean release APK builds (integration_test registrant issue does not reproduce from clean; debug registrants include it, release correctly excludes it). Admin `android.builtInKotlin` flipped `false → true` (matches customer app); the `flutter_image_compress_common` KGP warning persists because the latest published plugin (2.5.1/1.1.1, verified on pub.dev) still declares a KGP buildscript classpath — builds pass on the pinned Flutter; upstream fix tracked, vendoring a patched plugin rejected as higher-risk [C].
- Integration suite (`app/admin_app/integration_test/image_compression_android_test.dart`) passes 5/5 on Android emulator API 37 (native: 4.1 MB → 351 KB WebP) and 5/5 on Windows (Dart fallback via isolate). Web admin release build + browser boot verified; web runtime encode unverified (no chromedriver; integration tests unsupported on web devices). iOS unverified (no macOS host) [M/U].
- Defects found by device/real-codec verification and fixed: EXIF double-rotation on Android (adapter now always sends `rotate: 0` + display-axis bounds); GPS re-emitted by the Dart encoder (now cleared after bake); JFIF APP0 counted as metadata making JPEG skip unreachable and the profile-repo gate recompress optimized avatars (inspector narrowed to APP1/APP2/APP13, regression-tested); Dart fallback moved off the UI isolate via `compute`; HEIC-on-Android now surfaces `unsupportedFormat` (plugin BitmapFactory cannot decode HEIF — verified on device; iOS ImageIO path unverified).
- All-eight EXIF orientations pixel-verified through the Dart fallback; orientation 6 verified upright on Android native; mirrored orientations rotate-but-do-not-flip natively (documented residual).
- Duplication decision: keep mirrored implementations for now (identical 26-test suites + preset-parity tests in both apps pin consistency); shared local package extraction deferred until a third consumer or forced double-edit, to avoid a risky refactor across concurrent workstreams.
- Regression: customer 64 tests + admin 77 VM tests + 5/5×2 device runs, analyzers clean, zero diffs to upload repositories/buckets/paths. Production readiness is claimed only for the verified Android/Windows/VM surface; iOS, Web runtime encode, and HEIC-on-Android remain explicit debts.

## Catalogue strategy and stale-response protections (2026-12-15)

- Search remains memory-only: query, filter and sort results depend on live catalogue state. The first result page is fetched using the shared base query, reused for local filter/sort changes for 30 seconds, and deduplicated while in flight. A generation guard discards obsolete search responses. Branch changes clear old branch-priced results before loading.
- Product Details retains its 5-minute in-memory product/options cache, but branch price is refreshed from the live source. Same-scope reads coalesce; generation and captured-branch checks prevent an old branch response from replacing current content.
- Full Bundle details remain live and non-persistent because their members and pricing are commercial. Same bundle/branch loads coalesce; old responses are dropped, and branch changes clear stale member rows before refresh.
- Categories retain locale/branch-scoped persistent snapshots. Branch changes clear product/bundle rows carrying the old branch's commercial values, while stable category labels remain visible.
- Favorites persist IDs by guest/account scope; product details are live. Concurrent loads coalesce per identity/branch and a branch switch clears previous branch-priced product rows.
- Tests added/updated: `test/product_details_load_test.dart`, `test/bundle_details_load_test.dart`, `test/search_debounce_test.dart`, `test/favorites_load_test.dart`, `test/categories_cache_lifecycle_test.dart`. A serial focused run covering categories, product details, bundles, search and favorites passed **43 tests**.

## 9. Catalogue and network safeguards (2026-12-15)

- `SupabaseProductRepository` caps every ID-based PostgREST/RPC batch at 40 IDs and uses a repository-wide cap of three concurrent filtered reads, even when separate helpers start together. It restores requested order for `getByIds` and pages option links in stable order. This covers product images, branch prices, review totals, unavailable IDs, option links/prices, GET RPC product resolution and bundle items.
- Safe read batches retry once after 180 ms for timeout/socket errors or HTTP status codes 408, 429 and 5xx exposed by PostgREST. The three-worker cap bounds simultaneous retries. No write, cart, payment or financial code uses this helper.
- Existing page requests use explicit `limit/offset` or range APIs where implemented; option-link pagination reads until a short page. Search first-page reuse no longer mistakes different sort/filter shapes for different server pages.
- Verification: `test/supabase_product_repository_parallel_test.dart` **28 passed**. It asserts 2,500 option links survive pagination, ID filter size ≤40, an 89-ID GET RPC splits 40/40/9, and concurrent cross-helper filtered reads never exceed three. The current combined image/banner/skeleton/repository batch passed **66 tests**.
- Remaining network review: measure payload bytes and request counts across complete screen flows; inspect retry interaction for every repository outside the catalogue helper. No measured network savings are claimed.

## 10. Image display and Admin application (2026-12-15)

- `DbImage` now uses bounded layout constraints and device pixel ratio to request decode dimensions for network and asset images when callers do not supply them. Explicit dimensions remain authoritative; dimensions are capped at 4096 px. Existing `CachedNetworkImage` disk cache, Flutter memory cache, token reveal, reduced-motion bypass, stable placeholder and error fallback remain in place.
- Admin product branch-pricing reads now select the fields declared by the local pricing schema rather than `*`. The Admin catalogue RPC already implements server-side search/pagination; inventory directory RPC bounds page size, filtering and branch scope; dashboard metrics are aggregated in one RPC. Notifications/marketing lists have server filters and paging, with the audience picker capped at 20. HR schedules/attendance are bounded by date windows and payroll runs have a limit; the employee-reference RPC still returns the full nested list. No permission or branch-scope logic was changed.
- Admin local evidence identifies `admin_customers()` as one all-customer JSON aggregate with a per-customer lateral orders aggregate, and `admin_orders()` as one aggregate containing all orders and item rows. Customer UI selection/export spans the full filtered dataset; directory export now uses server pages when the new RPC is present. Orders remain in the active refund-allocation workstream.
- Database recommendations and diagnostics: `DATABASE_OPTIMIZATION_PREPARATION.md`. It records local query/index evidence and completed bounded hosted read-only statistics/plans. No hosted schema, configuration or business data was changed.
- Verification: the updated serial image/banner/skeleton/repository batch passed **66 tests**. The 43-test catalogue cubit batch also passed. Targeted `dart analyze` on the customer cubits, repository and DbImage reported no issues; Admin product repository analysis reported no issues. Admin catalogue/search/branch-settings tests passed **19**.
- Realtime lifecycle source review: Admin PostgresChangesFeed debounces event bursts and uses capped reconnect backoff with channel teardown; customer notification subscriptions are user-filtered and removed on sign-out/Cubit close; published-design subscriptions close with the Cubit. No code change was warranted from source inspection [C].
- Runtime coordination check: the shared command session `6495` remained active with unclear ownership, so this continuation did not take control of the emulator. Existing `artifacts/home_runtime/home_loading_emulator_clean.png` was inspected and rejected because the frame contains severe repeated horizontal tearing/duplication. The existing startup diagnostic MP4 is not a controlled Profile before/after recording; no runtime performance evidence is claimed.
- Historical checkpoint superseded by section 11: customer/staff directory paging and bounded customer export are implemented. Remaining runtime evidence (cold/warm recordings, request bytes/counts, UI/raster frame times and memory) still requires exclusive emulator ownership and a comparable baseline/candidate capture. Orders remain coordinated with the refund-allocation owner; full HR employee reference lists remain intact for selection workflows.

## 11. Admin customer and staff directory paging (2026-12-15)

- Normal customer browsing calls `admin_customer_directory` with a 9-row limit, debounced search/filter, separate total and stable `created_at DESC NULLS LAST, id DESC` ordering. Export preserves search/filter and selected-ID semantics, using complete 100-row server pages after migration deployment; if the RPC is absent, it keeps the existing permission-checked full-list compatibility path.
- Staff browsing calls `admin_staff_directory` with an 8-row limit and separate total/global active/invited/suspended counts. Search covers name, email, status, role code and localized role names, and permissions. The existing `admin.staff.read` permission check is retained; the staff RPC is global in the pre-existing `admin_staff()` contract. Stable `created_at,id` ordering.
- Both cubits debounce at 300 ms at their page owners, deduplicate identical in-flight queries, and reject older responses by generation. Directory widgets render only the returned page; totals drive pagination. Existing permission-gated actions and customer export semantics remain.
- Added local migration `supabase/migrations/20261215100000_admin_customer_staff_directory_pages.sql`; hosted version 289 remains `favorite_product_alerts`. The local replay verified unique migration versions across 499 files. Added rollback-only synthetic SQL contract `supabase/tests/admin_directory_pagination_test.sql` and registered it in `tools/db_replay/replay.ps1`.
- Verification: prior serial focused customer/staff regression suite **47/47 passed**; current compatibility/export + customer cubit tests **8/8 passed**, including a 103-row bounded export and preserving authorization failures. Targeted analyzers: Admin changed files **No issues found**; the customer performance paths have no warnings/errors (four style infos remain). Network repository suite **29/29 passed**, including simultaneous multi-instance global concurrency-cap verification.
- PostgreSQL 17 local replay applied 499 migrations with unique versions and all 8 multi-session suites passing. After checking the final local timestamp (`20261215094325`) and hosted ledger (latest timestamped versions were Dec 10; hosted numeric 289 remains favorite alerts), the standalone migration was assigned `20261215100000`. That exact file was applied to the isolated replay database; its rollback-only synthetic directory contract passed (`PASS admin directory pagination, filtering, permissions and rollback`). The rollback file was also executed locally and both RPC signatures were confirmed absent afterward. The earlier full behavior run included the corrected directory test's stale-fixture failure and one active payment-workstream `moyasar_checkout_finalization_test.sql` permission failure; the payment test was not modified. No hosted migration was applied. Earlier full replay output: `.tmp/admin-directory-accept-20261215-b/replay-report.txt`.
- Historical pre-finalization Admin run (superseded by the final acceptance below): **1,811 passed, 5 skipped, 4 failed**. The four token ratchet failures and five attribution deprecation usages were fixed; the final Admin suite now passes **1,815/1,815 with 5 skips**.
- Historical pre-finalization customer run (superseded by the final acceptance below): **1,817 passed, 44 skipped, 14 failed**. With the required synthetic Moyasar sandbox compile-time configuration and the Favorites/localization fixes, the final customer suite now passes **1,831/1,831 with 44 skips**.
- Static analysis reconciliation: the previous Admin run reported five `SimpleAttributionWidget` deprecation infos; final Admin `flutter analyze --no-pub` is clean. Customer full analysis still cannot be claimed: the whole workspace exceeded 6 GB, and a later serial batch grew to about 4 GB on one feature and stalled; only the recorded bounded feature batches completed. See the final stabilization addendum below.
- Deployment handover: exact local migration is `supabase/migrations/20261215100000_admin_customer_staff_directory_pages.sql`; it is standalone and unapplied. Rollback is `supabase/rollback/20261215100000_admin_customer_staff_directory_pages.sql`. The app recognizes a missing RPC and falls back to the current permission-checked customer/staff RPCs; 42501 and other failures are not hidden. Deploying the migration is not authorized/performed here.
- Hosted read-only diagnostics are recorded in `DATABASE_OPTIMIZATION_PREPARATION.md`. No device or controlled payload/performance comparison was collected; runtime acceptance remains pending emulator ownership and valid baseline/candidate evidence.
- HR's `admin_hr_employees` remains intentionally unchanged: schedule, compensation, finance and offboarding consume complete lists. Orders/refunds/settlements/financial reports are unchanged for active payment-workstream coordination. Until migration deployment, customer export compatibility mode still receives the legacy full-list RPC; after deployment, export is bounded.

## Final stabilization acceptance · 15 December 2026

- Customer regression suite: `flutter test --no-pub --concurrency=1` with synthetic Moyasar sandbox defines (`USE_MOYASAR=true`, `MOYASAR_MODE=sandbox`, `MOYASAR_PUBLISHABLE_KEY=pk_test_local`, `EXPECTED_MOYASAR_CONFIGURED=true`) completed **1,831 passed, 44 skipped, 0 failed** in `.tmp/customer-sandbox-final.log`. This includes the card payment cubit/config tests; the isolated card-payment suite had also passed 6/6 with that configuration. The initial default-config payment failures were the intended compile-time disabled-provider guard, not production payment behavior. Two residual suite failures were fixed: deterministic gating in the Favorites single-load test preserves its overlapping-load assertion, and Arabic supported-network/CVV strings now contain localized copy. The route visual audit captured all supported configured routes but recorded golden differences for newly added cashier-subscription captures; no goldens were replaced.
- Admin regression suite: serial `flutter test --no-pub --concurrency=1` completed **1,815 passed, 5 skipped, 0 failed** in `.tmp/admin-final-suite.log`. This includes token AST/audit ratchets, directory and staff suites, and the supported `SimpleAttributionLayer` map migration. `flutter analyze --no-pub` completed with **No issues found** in 68.9 seconds (`.tmp/admin-final-analyze.log`). No `SimpleAttributionWidget` usages remain under `app/admin_app/lib`.
- Database acceptance: fresh isolated PostgreSQL 17 run at `.tmp/final-stabilization-pg17` applied all **499 CLI-numeric migrations** from the 527 SQL files present (the 28 nonnumeric `legacy_*`/letter-suffix archives are intentionally excluded by the replay's Supabase CLI version rule). Migration versions were unique, including `20261215100000_admin_customer_staff_directory_pages.sql`; 59 SQL behavior tests, all 8 concurrency suites and rollback/containment checks ran. **One unexpected failure remains**: `tests/moyasar_checkout_finalization_test.sql`, unknown-outcome recovery did not settle the expected exact cumulative amount (`.tmp/final-database-replay.log`). A prior direct `payments` schema permission failure was a fixture role-context error; the test now inspects fixture state as the harness owner and re-enters `service_role` for the provider completion RPC, without granting schema access. The remaining failure is in the active payment refund-recovery behavior and is not represented as passing.
- Customer static analysis remains incomplete. The original whole-workspace analyzer exceeded 6 GB resident memory. A serial per-feature attempt passed Addresses, Assistant, Auth, Branch and Bundles (**106 production Dart files**); while analyzing Bundles the analyzer process rose from about 2.7 GB to 4.0 GB. The invocation was stopped before the previously observed 6 GB failure. The shared Core/Widgets/root analysis identified and removed two unused imports in `lib/shared/widgets/loading/app_skeletonizer.dart`; its recheck and even a single-file analysis stalled before producing diagnostics. Test-scope analysis has not completed. No exclusions or global settings were changed. Logs and file manifests are under `.tmp/analyze-*`.
- Runtime acceptance remains blocked by shared command session `6495` with no verified owner handoff or safe exclusive emulator slot. We did not terminate or take control of it. Existing route captures have golden diffs; existing emulator image/video captures were already determined invalid/torn. No Profile before/after measurements, valid cold/warm/offline recordings, request counts/bytes, UI/raster frame data or memory measurements are claimed.
- Deployment remains unapplied. Current exact local pending additions include payment migrations `20261214195242_admin_moyasar_control_status.sql`, `20261214201934_admin_moyasar_operational_controls.sql`, `20261215001500_payment_bank_reconciliation.sql`, `20261215013000_moyasar_refund_allocation.sql`, and the standalone directory migration `20261215100000_admin_customer_staff_directory_pages.sql`. `20261215094325_moyasar_card_not_saved_only_by_default.sql` is documented as already registered in the hosted ledger and must not be reapplied. The deployed consolidated cutover's eleven input migrations must not be pushed again; see the hash/dependency inventory in `docs/payment-production-readiness/INVENTORY.md`. No hosted writes or deployment occurred in this acceptance run.

## Final stabilization blocker-resolution continuation · 15 December 2026

- Historical checkpoint note (before the fresh replay below): reconciled the refund-allocation recovery defect with the payment tracker. Allocation-backed refunds that consume all remaining minor units now execute the saved per-unit policy; the legacy full-order-cancellation shortcut no longer bypasses effects. Focused SQL lifecycle acceptance passed in the recorded prior replay after this change, but a final fresh full replay was not run in this continuation.
- Historical checkpoint note (before the fresh replay below): added and corrected an allocation-specific concurrency harness for a one-unit order. Its holder/waiter setup now tests concurrent claims to the final refundable unit and asserts one reservation/review/plan plus a fail-closed competing request. The script passes PowerShell syntax parsing; the replay was pending at that historical point. The fresh replay below supersedes that pending status.
- Analysis, runtime and visual status are unchanged from the preceding stabilization entry: customer analysis coverage is incomplete (106 production files completed; remaining production/test manifests uncovered), Admin analysis is clean per prior run, and the 49 skips retain their existing environment/platform explanations. Shared emulator session 6495 has no verified handoff. No new device capture or comparable performance measurements were made. The cashier-subscription golden differences remain consistent with the current published green primary design token across English/Arabic and phone/wide captures; golden files were not replaced. Screen-specific semantics assertions remain uncollected.
- No hosted writes, deployments, payment submissions, signing-identity changes, or unrelated code changes occurred in this continuation.

## Checkout availability blocker · 15 December 2026

- Owner's report was reproduced from configuration and read-only backend evidence. Android Studio's existing `main_dart` run configuration omitted Dart defines; the current `.env.flutter.json` contains valid local Sandbox settings (`USE_MOYASAR=true`, `MOYASAR_MODE=sandbox`, `pk_test_` key format, `card,mada`). Android Studio and VS Code Customer Sandbox configurations now pass that file; VS Code also regenerates it from `.env` before launch. The secret key itself was never printed.
- Fixed the inverted `AddCardTile` condition so new-card entry is present only in a correctly configured build. Kept wallet methods disabled unless their merchant/platform configuration is present.
- COD's live failure is not an inference: hosted log event at `2026-12-15 14:04:50.243 UTC` shows the versioned `place_order_with_quote` RPC returning HTTP 403, with the PostgreSQL event 327 ms later reporting SQLSTATE `42501`, `verified phone required`. Gateway request ID: `01a27a05-30c3-78ce-90f5-e6048946ac9c`. Read-only function-signature/ACL/migration checks confirm the required 11-argument RPC, authenticated execute permission, and phone/cart-revision migrations exist. The request passed the cart-revision wrapper and stopped at the Auth-backed verified-phone guard before inventory/branch/fulfillment processing; final quote-total comparison did not run. No order was committed. Preserve this security check; user must verify the account phone before retrying.
- Changed the rate-limit Edge preflight so temporary unavailability is not a hard blocker for order creation: an explicit 429 still stops; otherwise the existing database transaction makes the authoritative rate-limit decision. Added isolated mock tests for both cases. Localized specific phone-verification/cart-conflict errors and sanitized RPC diagnostics are covered.
- Focused verification: 84 distinct customer tests passed across Checkout (49), order RPC contract/preflight (6), rate-limit client (7), config/eligibility (3), payment flow (6), Add Card form (12), and diagnostic redaction (1). Config/eligibility suite also passed in its default provider-disabled build (3/3). Tests use mocks and synthetic data; no shared hosted order/payment was submitted.
- Targeted Flutter/Dart analysis stalled without diagnostics in bounded attempts and was stopped. Focused Flutter test compilation succeeded. Current emulator session remains reserved/unverified; runtime/device capture, successful isolated COD order, new/saved card transaction, and downstream inventory/VAT/loyalty/order-visibility acceptance remain pending. No database writes, deployment, real payment, or account mutation occurred.

## Customer expandable ProductCard runtime regression · 15 December 2026

- Reproduced the reported failure before the widget fix in `test/expandable_transition_test.dart`: opening the actual `ExpandableProductTransition` around a cart `ProductCard` caused `_InkResponseStateWidget` to throw `No Material widget found` while the package rendered its copied collapsed child in the Navigator overlay. The cart card is a custom `Container` with no `Material`; catalogue cards have an inner clipped Material, which explains why the cart quantity controls were affected.
- Shared fix: `AppExpandableTransition` now gives its child a `Material(type: MaterialType.transparency)`. The transition package copies that surface into its overlay route. This preserves the existing card clipping, decoration, InkWell splash/border radius and design tokens; no assertions were disabled.
- The pre-fix route also emitted extremely large overlay Flex dimensions/overflows while the missing-Material error was being built. After the shared fix, the same production-context route test at a 288 px cart-row width passed with `tester.takeException() == null`; no vertical or huge overlay overflow remained. A deliberately narrow 180 px card still has an independent 64 px horizontal overflow before and after the Material fix. Cart rows on the 320 px test viewport use 288 px content width and pass; the remaining 180 px case is outside the app's 320 px minimum test viewport and was not suppressed with clipping or flex changes.
- The route test now taps both quantity controls and verifies their callbacks do not open details, then opens the card and checks the expanded details and both localized tooltips. Focused verification passed: `expandable_transition_test.dart` (12), `product_card_price_test.dart` (8), `cart_animation_test.dart` (2), and `push_notifications_test.dart` (22): **44 tests passed, 0 failed**. This covers the overlay, repeated activation, back-collapse, reduced motion, RTL expansion, source disposal, cart quantity animations and fly-to-cart behavior in local synthetic widget hosts.
- Guest push warning: the FCM token-refresh listener previously attempted RPC registration without checking authentication; `PushRepositoryImpl` correctly throws `PushSignInRequiredException` when no customer is signed in. Token refresh now keeps the token locally for guests and only registers for an authenticated customer. The existing auth-state listener invokes `_enable` after sign-in and re-reads/registers the current token without prompting for OS permission. Two focused tests cover the guest deferral and authenticated registration. No notification safeguards were weakened.
- Separate startup findings: (1) `flutter_image_compress_common` 1.1.1 still emits the upstream Kotlin Gradle Plugin migration warning recorded above; no dependency or SDK modification was made. (2) `android/app/src/debug/AndroidManifest.xml` explicitly opts the **debug** emulator build out of Impeller; release renderer settings were not changed because no controlled emulator comparison was available. (3) guest token registration was the application-side source of `PushSignInRequiredException` and is now deferred as described. (4) no current logcat/Crashlytics event containing the reported marker `IOException` was present in the bounded local logs, so its origin remains unproven; error reporting was not suppressed or changed.
- Static analysis of the four touched Dart files was attempted with both project-local `flutter analyze --no-pub` and project-local `dart analyze`; each remained without diagnostics for a bounded interval and was stopped. No other Flutter process or SDK was terminated. The focused Flutter test compilation and formatting completed successfully.
- Emulator acceptance is still pending: the stabilization thread replied that it did not use or verify ownership of `emulator-5554` and could not authorize release. No device interaction, install, restart or business-data write was performed. Repeat the same cart-card expand/quantity interaction on the actual app after the current device owner confirms release.

## Final integration checkpoint · 15 December 2026

- Fresh isolated PostgreSQL 17.12 replay (`.tmp/final-project-replay-20261215-b/replay-report.txt`): **499** migration files replayed with unique versions; **60** SQL behavior suites passed; **9** concurrency suites passed; all **3** rollback containment checks passed; **0 failures**. The allocation contention harness now provisions and validates one exact one-unit order line before issuing concurrent requests. The holder reserved the last unit and the competing waiter failed closed. This corrects a local test-fixture defect; no production payment or refund behavior was relaxed. All data was synthetic and local.
- Full Customer Sandbox Flutter suite on this source checkpoint: **1,838 passed, 44 skipped, 0 failed**, using `--dart-define-from-file=.env.flutter.json --dart-define=EXPECTED_MOYASAR_CONFIGURED=true`. The first full invocation omitted the test-only EXPECTED define and failed that one configuration sentinel; the explicit Sandbox and provider-disabled config file runs each passed **3/3**, followed by the correctly configured full-suite pass. The suite generated `docs/design-system/route-capture-manifest.json` with 38 routes and 152 Arabic/English phone/wide captures; all 38 routes recorded baseline pixel differences. I inspected representative Home, Checkout, and Payment Method comparisons in `test/failures`: current Home uses a green header while its baseline is white/blue; current Checkout shows the empty-cart preview state while its baseline has branch/pickup/coupon content; current Payment Method is the logged-out screen. No golden baseline was replaced. These fixture/design differences mean visual parity is not accepted. logs: `.tmp/final-customer-test-sandbox-20261215.log` (initial invocation) and `.tmp/final-customer-test-sandbox-correct-defines-20261215.log` (accepted run).
- Full Admin Flutter suite: **1,815 passed, 5 skipped, 0 failed**; log `.tmp/final-admin-test-20261215.log`.
- Skip review for this run: Customer 43 skips are integration tests gated on configured Supabase exposed schemas and disposable test-user credentials; 1 DbImage case is web-only while this suite ran on the VM target. Admin 3 are gated on separate E2E credentials, 1 on an explicit live invitation token, and 1 temporary golden probe requires `GOLDENS=1`. No skip was added to obtain a passing result.
- Current full static-analysis coverage is still **not verified**. Prior Customer analysis batches covered 106 production Dart files before analyzer memory growth/stalls; test scope remains unverified. The prior clean Admin analysis predates this final source checkpoint. No analyzer exclusions or global settings were changed.
- Runtime/performance acceptance remains pending: shared command session 6495 and an independent Skeletonizer golden-update Flutter test are active without a confirmed handoff. No device was touched; current-source APK/AAB fingerprints are recorded below, but no device installation, cold/warm/offline recording, post-change checkout screen capture, or controlled Profile comparison is claimed.
- A Profile APK appeared in the shared output directory while another workstream was operating. Its producing command/source fingerprint and handoff are not verified, so it is not treated as this checkpoint's deliverable. No hosted migrations, RPC deployments, order creation, or payment submission occurred.
- **Verified current-source Android/web artifacts (15 December):** Customer Sandbox APK `build/app/outputs/flutter-apk/app-release.apk` (85,146,145 bytes, SHA-256 `B7E8DB714DD626F8382C3539D687102FA565F6DC263F1E62AEBC800782C28FF5`) and AAB `build/app/outputs/bundle/release/app-release.aab` (82,159,457 bytes, SHA-256 `3919942978ADF9A1F91A5ADACF6700A1C2C666A808C44575D30314BBAFA31169`). APK v2 verification and AAB JAR verification pass; both use the same established New Coffee certificate. APK manifest is `com.example.new_coffee`, version `1.0.0` / code `1`. Their artifact timestamps are later than the latest customer Dart source. The APK was built by a concurrent release command using `.env.flutter.json`; no emulator install or runtime acceptance is claimed.
- **Verified Admin artifacts:** release APK `app/admin_app/build/app/outputs/flutter-apk/app-release.apk` (109,478,720 bytes; SHA-256 `1B55A9092E081C6733BF992F8C6D3D31890ADBD4B3E64EBC1BDDA7E4F3656899`) and AAB `app/admin_app/build/app/outputs/bundle/release/app-release.aab` (100,534,081 bytes; SHA-256 `1A3153ACB82D0065E7EAEDC3B9704D77BD52FCA3468815BF3815A8E441C07610`). APK and AAB signatures verify against the permanent Admin certificate SHA-256 `B177226337B0459FC1BBE6C406FA9FD827A0EF2041925EEEAAF3735D6663037B`. APK/AAB timestamps follow the latest Admin Dart source. The fresh AAB was built with `flutter build appbundle --release --no-pub --dart-define-from-file=.env.flutter.json`; build log: `.tmp/final-admin-aab-build-20261215.log`.
- Admin Web release: `app/admin_app/build/web/` (68 files, 56,257,489 bytes), `index.html` SHA-256 `80F2D6EA46B1A3A0B075C3DEE81F4D4ACF30C8832B9AF758B5917A2F8587793C`; built from the current source after latest Admin Dart modification. The release-artifact audit reports Customer APK and Admin Web contain none of the two private values present in the scanned local environment. Customer AAB and Admin APK/AAB were also independently scanned with the same private-value checks; none were embedded. Audit command: `tool/audit_release_artifacts.ps1`.
- A concurrent Customer release command removed the dev-only `IntegrationTestPlugin` registration from the ignored generated `android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java` before compilation. That generated Java file is ignored by `android/.gitignore`; no tracked source was modified for it. This does not affect the production binary, but regenerate the file before Android integration tests if Flutter has not done so automatically.

## Release artifact and deployment package closure · 15 December 2026

- Verified the latest customer release APK (`build/app/outputs/flutter-apk/app-release.apk`, 85,146,145 bytes) and AAB (`build/app/outputs/bundle/release/app-release.aab`, 82,159,457 bytes): both signatures are valid and both carry the same signer. Their build times are after the ProductCard overlay and guest push-token source changes. `tool/audit_release_artifacts.ps1` also passed: configured customer URL/key match the expected public build config, and the two checked private values were absent from the Customer APK and Admin Web bundle.
- The Admin AAB rebuild completed successfully (`app/admin_app/build/app/outputs/bundle/release/app-release.aab`, 100,534,081 bytes); its JAR signature is valid and matches the preserved production signing identity. The current Admin APK artifact (`109,478,720` bytes) also verifies and matches the AAB signer, but a further Admin APK release build was active during this checkpoint; recheck the APK hash/signature after that command exits before treating it as final.
- The release wrapper temporarily removes `IntegrationTestPlugin` from the ignored generated customer registrant. The pre-build snapshot `.tmp/GeneratedPluginRegistrant.java.pre-release-recovery` remains available (SHA256 `EADDE53B2D6622AB73A1B77BDEB85E8973CB6E1509F879865214DA86AB1A9D60`). The wrapper's release build and the separate `--update-goldens` test were still active; no generated-file restore/regeneration or golden edits were performed while those commands ran. Compare the generated file with this exact snapshot after both commands finish and retain/restore the generated output only after confirming the build owner has completed its cleanup.
- Supabase deployment inventory was refreshed read-only in `docs/payment-production-readiness/INVENTORY.md`; the missing rollback for `20261214195242_admin_moyasar_control_status.sql` was added. The corrected refund-allocation hash now matches the current migration, but its full isolated replay remains a deployment gate. No hosted change or Edge deployment occurred. Deno remains unavailable, so the local pending Edge suite cannot yet be accepted.
- Targeted static analysis of `expandable_transition.dart` was retried independently with the workspace-local Dart SDK; it remained at 0.08 CPU seconds / 51.5 MB with no diagnostics for 35 seconds and was stopped as our own process. Earlier four-file runs stalled similarly. No other test/build process was stopped. Retry after the active golden/build work releases Flutter resources; the focused Flutter tests still provide successful compile/runtime-assertion coverage for this fix.
- Emulator acceptance remains pending exclusive ownership. The stabilization workstream has not confirmed a device owner or release; no device actions were taken.
