# Ecosystem Data Coverage

**Updated:** 2026-12-22 UTC  
**Status:** In progress. Route discovery is complete; full screen data tracing and
authenticated cross-device acceptance are not.

## Latest Customer shell and route evidence (2026-12-22)

Customer order tracking now has one authenticated
`orders.order_status_history` feed filtered by order ID. The deployed owner
RLS scopes delivery through the parent order; the client then reloads the
history repository, ignores payload fields, reconciles
after channel joins/rejoins, fences stale reads and tears down on account/page
changes. Its focused suite passed **8/8**. Production's existing publication
and owner policy were inspected read-only; this required no SQL change. No
authenticated live event or cross-device propagation was tested. The
`TrackOrderPage` trace below is now partial rather than pending.

`MySubscriptionsPage` uses authenticated plan and recurring-product RPCs.
Production metadata showed private source tables with RLS and authenticated
SELECT; several also allow staff, so its prepared feed publishes an account-only
revision counter instead of private rows. A public plan revision signal and
catalog product changes also invalidate the list. The page refreshes on
join/reconnect, resume, account change and child-route return, with the feed
paused while a child page is open. Focused tests passed **4/4**. Its forward
migration and rollback-only SQL scope contract passed in a fresh ordered local
PostgreSQL 17.12 replay with the migration included. That replay passed 591
versioned migrations, 98 SQL contracts and 12 multi-session/rollback checks,
with 0 failures. Authenticated propagation and detail-route sync remain open.
The `MySubscriptionsPage` route trace below is now partial.

After subscription summary feed changes, the full Customer suite passed
**1,995**, skipped **44**, and failed **0** (exit 0 in 42:57). The latest
preview route audit captured **54 destinations**, all **13 argument fixtures**,
and **216 Arabic-English phone/wide images**, with zero skipped routes and zero
render exceptions. Golden review found 156 existing pixel mismatches and 60
missing baselines; no baseline was regenerated. Dark, large-text and tablet
coverage remains open. The earlier root analysis and APK build predate the
subscription summary feed; targeted analysis after the feed changes found no
issues. No post-subscription full analysis or release rebuild was run. Older
Customer counts and route summaries below are historical and superseded by
this latest capture.

The Customer shell now prepares a single active-tab Realtime channel, scoped by
selected branch and current account. The active plan has at most 18 Postgres
table bindings (Home; Cart has 16); only one shell feed is active at a time.
Production read-only metadata confirmed
the existing customer owner policies and that shell dependencies for public
content, favorites, profile, addresses, cart, and loyalty are unpublished.
Local migration `20261222171819_customer_shell_realtime_dependencies.sql`
publishes only those existing RLS-protected sources and adds revision-only
signals for branch/loyalty configuration and product-stock changes. Direct SELECT on
`inventory.branch_stock` remains denied. The migration contract is **not yet
replayed** because no PostgreSQL binaries or Docker/Podman runtime are
available in this workspace. No Production mutation or authenticated
cross-device test occurred.

The evidence above is the current route-capture checkpoint. Older route
inventory and mismatch totals in the historical notes below use a previous
harness and should not be read as the latest capture result; the current
manifest is `docs/design-system/route-capture-manifest.json`.

## Screen inventory and coverage

Static discovery found 46 Admin destinations and 54 Customer route declarations.
All 46 Admin destination IDs have an `AdminShell._pageFor` case. All 54 Customer
route-owning classes are referenced by `app.dart`, `AppRoutes`, or
`AppRouteGenerator`. The Customer `MainPage` route also contains five shell-tab
destinations, listed separately below. There are no discovered route-to-page
gaps. A route reference is not evidence that its repository, cache, permission,
or sync path has been fully audited.

The route capture test now renders all 54 route classes with Arabic and English
at phone and wide widths using preview repositories. This records presentation
evidence only; it does not audit live business contracts. The test reports 156
existing golden mismatches and 60 missing baseline images, with no render
exceptions. No goldens were regenerated.

The Admin Dashboard and Customer Categories tab have source/cache/refresh
traces. Customer Home and Assistant, plus Admin Products, Categories, Bundles,
Option Groups, Branches, Delivery Zones, Delivery Management, Inventory and
Stock Movements, have partial source, permission and freshness traces below. The three non-Home
Customer shell tabs now also have partial cache and refresh traces. The
Checkout route has a separate source and contract trace. Thirty-six Admin
destinations and 49 Customer route classes remain pending. Authenticated
cross-device acceptance remains open.

### Admin destinations

| Destination | Page | Data path review |
| --- | --- | --- |
| `more` | `AdminMorePage` | Pending |
| `customerIdentity` | `CustomerIdentityPage` | Pending |
| `visualEditor` | `VisualEditorPage` | Pending |
| `content` | `AdminContentPage` | Pending |
| `websites` | `CustomerWebsitesPage` | Pending |
| `dashboard` | `DashboardPage` | Traced; see dashboard section |
| `products` | `ProductPage` | Partial; Admin Catalog trace below |
| `categories` | `CategoryPage` | Partial; Admin Catalog trace below |
| `deliveryZones` | `DeliveryZonesPage` | Partial; Branch and delivery trace below |
| `delivery` | `DeliveryManagementPage` | Partial; see Delivery Management trace below |
| `branches` | `BranchPage` | Partial; Branch and delivery trace below |
| `auditLog` | `AuditLogPage` | Pending |
| `bundles` | `BundlePage` | Partial; Admin Catalog bundle/options trace below |
| `optionGroups` | `OptionGroupPage` | Partial; Admin Catalog bundle/options trace below |
| `payments` | `PaymentPage` | Pending |
| `pos` | `PosPage` | Pending |
| `orders` | `OrderPage` | Pending |
| `banners` | `BannerPage` | Pending |
| `carts` | `CartPage` | Pending |
| `customers` | `CustomerPage` | Pending |
| `kitchen` | `KitchenPage` | Pending |
| `tables` | `TablesPage` | Pending |
| `eventRequests` | `EventRequestsPage` | Pending |
| `inventory` | `InventoryPage` | Partial; Inventory trace below |
| `stockMovements` | `StockMovementsPage` | Partial; Inventory trace below |
| `staff` | `StaffPage` | Pending |
| `hrAttendance` | `HrAttendancePage` | Pending |
| `hrSelfService` | `HrSelfServicePage` | Pending |
| `hrDashboard` | `HrDashboardPage` | Pending |
| `hrSchedules` | `HrSchedulesPage` | Pending |
| `hrLeave` | `HrLeavePage` | Pending |
| `hrPayroll` | `HrPayrollPage` | Pending |
| `hrOffboarding` | `HrOffboardingPage` | Pending |
| `hrFinance` | `HrFinancePage` | Pending |
| `hrCompensation` | `HrCompensationPage` | Pending |
| `hrSettings` | `HrSettingsPage` | Pending |
| `appearance` | `AppearancePage` | Pending |
| `roles` | `RolePage` | Pending |
| `subscriptions` | `SubscriptionAdminPage` | Pending |
| `subscriptionPlans` | `SubscriptionPlanPage` | Pending |
| `loyalty` | `LoyaltyPage` | Pending |
| `coupons` | `CouponsPage` | Pending |
| `reviews` | `ReviewsPage` | Pending |
| `notifications` | `NotificationsPage` | Pending |
| `emailDesign` | `EmailDesignPage` | Pending |
| `aiKnowledge` | `AiKnowledgePage` | Pending |

### Customer routes

| Screen class | Route | Data path review |
| --- | --- | --- |
| `AddAddressPage` | `addAddressRoute` | Pending |
| `AddCardPage` | `addCardRoute` | Pending |
| `AddressesPage` | `addressesRoute` | Pending |
| `AddressFormPage` | `addressFormRoute` | Pending |
| `AssistantMemoryPage` | `assistantMemoryRoute` | Pending |
| `AssistantPage` | `assistantRoute` | Partial; Customer Assistant trace below |
| `AuthPage` | `authRoute` | Pending |
| `BannerDetailsPage` | `bannerDetailsRoute` | Pending |
| `BundleDetailsPage` | `bundleDetailsRoute` | Pending |
| `CashierSubscriptionConsumePage` | `/cashier-subscription-consume` | Pending |
| `CheckoutPage` | `checkoutRoute` | Checkout Cubit, quote, coupon, pickup, payment and order flow traced in the 2026-12-22 customer stabilization continuation; authenticated backend and provider E2E remain open |
| `CouponPage` | `couponRoute` | Pending |
| `CustomerBundleEditorPage` | `/customer-bundle-editor` | Pending |
| `EditProfilePage` | `editProfileRoute` | Pending |
| `EmailAuthPage` | `emailAuthRoute` | Pending |
| `EmailOtpPage` | `emailOtpRoute` | Pending |
| `EReceiptPage` | `eReceiptRoute` | Pending |
| `EventRequestFormPage` | `/event-request-form` | Pending |
| `ForgetPasswordPage` | `forgetPasswordRoute` | Pending |
| `HelpPage` | `helpRoute` | Pending |
| `IdentityMethodsPage` | `identityMethodsRoute` | Pending |
| `LeaveReviewPage` | `leaveReviewRoute` | Pending |
| `LoyaltyPage` | `loyaltyRoute` | Pending |
| `MainPage` | `mainRoute` | Partial; shell state and refresh callbacks are traced below, child tabs remain separate |
| `MyBundlesPage` | `/my-bundles` | Pending |
| `MyProductSubscriptionsPage` | `/my-product-subscriptions` | Pending |
| `MyReservationsPage` | `/my-reservations` | Pending |
| `MySubscriptionsPage` | `/my-subscriptions` | Partial; owner-checked plan/product RPCs and route/resume/reconnect refresh are traced; fresh ordered SQL scope contract passed, while live acceptance and detail-route refresh remain open |
| `NotificationSettingsPage` | `notificationSettingsRoute` | Pending |
| `NotificationsPage` | `notificationsRoute` | Pending |
| `OnBoardingView` | `onBoardingView` | Pending |
| `OrderDetailsPage` | `orderDetailsRoute` | Pending |
| `OrdersPage` | `ordersRoute` | Pending |
| `OtpPage` | `otpRoute` | Pending |
| `PaymentMethodPage` | `paymentMethodRoute` | Pending |
| `PaymentSuccessPage` | `paymentSuccessRoute` | Pending |
| `PhoneAuthPage` | `phoneAuthRoute` | Pending |
| `PhoneSignupEntryPage` | `phoneSignupEntryRoute` | Pending |
| `PrivacyPolicyPage` | `privacyPolicyRoute` | Pending |
| `ProductDetailsPage` | `productDetailsRoute` | Pending |
| `ProductSubscriptionFormPage` | `/product-subscription-form` | Pending |
| `ReservationFormPage` | `/reservation-form` | Pending |
| `ResetPasswordPage` | `resetPasswordRoute` | Pending |
| `SavedCardsPage` | `savedCardsRoute` | Pending |
| `SearchPage` | `searchRoute` | Pending |
| `SeeAllProductsPage` | `seeAllProductsRoute` | Pending |
| `ShippingAddressesPage` | `shippingAddressesRoute` | Pending |
| `SignUpPage` | `signUpRoute` | Pending |
| `SplashView` | `/splash` | Pending |
| `SubscriptionDetailsPage` | `/subscription-details` | Pending |
| `SubscriptionPlanDetailsPage` | `/subscription-plan-details` | Pending |
| `SubscriptionPlansPage` | `/subscriptions` | Pending |
| `TrackOrderPage` | `trackOrderRoute` | Partial; owner-scoped `order_status_history` invalidation and authoritative reload are traced; authenticated E2E remains open |
| `WelcomePage` | `welcomeView` | Pending |

### Customer main shell tabs

| Main tab | Destination | Data path review |
| --- | --- | --- |
| `home` | `HomePage` | Partial; see Customer Home trace below |
| `categories` | `CategoriesPage` | Traced; see Customer Categories tab below |
| `cart` | `CartPage` | Partial; account/branch scope, server snapshot ownership, and shell refresh coalescing traced |
| `favorites` | `FavoritesPage` | Partial; account/branch scoped local/server IDs and shell refresh traced |
| `settings` | `SettingsPage` | Partial; shared current-user profile state and shell refresh traced |

The shell rejects out-of-range tab indices. It refreshes the selected tab on
reentry and app resume, keeps one active refresh plus one trailing refresh per
tab, and routes callback errors to the Cubit error observer. Cart refreshes for
the same account and branch share the in-flight startup read. Home, Categories,
Cart, Favorites and Settings keep their established repositories and server
contracts; the shell does not replace their business state with a UI cache.

| Shell source | Current data owner and scope | Freshness / remaining evidence |
| --- | --- | --- |
| Cart | `CartCubit` combines the per-account local slot with the server cart snapshot for the current branch; a signed-in server snapshot is authoritative unless local writes remain unaccepted. | Startup and shell reads share one pending read for the same account/branch; a changed scope starts a new generation. Entry and resume reload. No cart Realtime feed or same-user multi-session propagation was tested. |
| Favorites | `FavoritesCubit` combines local and remote favorite IDs, resolves owned IDs through the current branch catalogue, and coalesces reads by account/branch. | Entry and resume reload. No favorite Realtime feed or same-user multi-session propagation was tested. |
| Settings/profile | One app-level `CurrentUserCubit` now feeds Home and Settings. Latest request wins; a transient read failure keeps the last confirmed profile, while a successful signed-out read clears it. | Settings entry/resume and return from profile edit reload the profile. `AuthRepository` has no auth-state stream, and no authenticated session-change or two-device test was run. |

For each pending row, the remaining fields are the repository and server
contract, tables/views/RPCs/Edge Functions, local storage/cache, refresh and
Realtime invalidation, branch/permission scope, fallback/error behavior, and
platform-specific behavior. Keep the row pending until all fields have been
traced and checked against the deployed contract.

## Admin Dashboard trace

| Field | Evidence |
| --- | --- |
| Source | `AdminDashboardRepository.loadMetrics()` calls `public.admin_dashboard_metrics()`; target save calls `public.admin_set_revenue_target(numeric)`. |
| Server scope | The live function requires a staff identity and `orders.read`; order rows are restricted by `identity.can_manage_branch(o.branch_id)`. Company target and customer counts are additionally permission-gated. Business date windows are calculated in `Asia/Riyadh`. |
| Response inputs | `orders.orders`, `orders.order_items`, `identity.profiles` (excluding staff), `identity.staff_members`, `core.app_settings`, `catalog.products`, and `core.branches`. Staff provisioning removes a customer profile, so that profile change is the refresh event for the customer count. |
| State and cache | One in-memory Cubit snapshot; no local business-data cache. Failed reload retains visible values with an inline error and retry. Request sequence numbers prevent an older response replacing a newer one. |
| Refresh | Loads on open, manual refresh, return to the dashboard, app resume, Realtime order updates, and Realtime reconnect. |
| Responsive path | `AdminShell` selects desktop or compact shell layout, then passes the same `AdminNavigator` content. Dashboard page and repository do not branch on platform or width. |
| Sync defect found | Production publication metadata contained `orders.orders` and `core.app_settings`, but not `orders.order_items`, `identity.profiles`, `catalog.products`, or `core.branches`. That leaves top-product, customer-count, first-product and branch-image metrics stale on an already-open device after those writes. |
| Local fix | `DashboardDependencies.liveTables` now lists all six response-driving relations. Forward migration `20261222130000_admin_dashboard_realtime_dependencies.sql` adds the four absent tables to `supabase_realtime`; the contract verifies publication membership, RLS, and authenticated SELECT. Production remains unchanged. |
| Evidence | `flutter test --no-pub test/dashboard_cubit_test.dart test/dashboard_page_layout_test.dart`: 42 passed. It includes a desktop-to-800-dp resize assertion with identical displayed values and one repository read. Targeted `dart analyze` reports no issues. The new SQL migration and contract passed on local PostgreSQL 17.12. |
| Acceptance limit | No same-user authenticated Windows/Android tablet comparison was possible. No physical tablet is connected; the 800-dp test is a responsive widget test, not physical-device verification. |

## Customer Categories tab trace

| Field | Evidence |
| --- | --- |
| Entry and state | `MainScaffold` lazily builds the Categories tab and keeps visited tabs mounted in an `IndexedStack`. `CategoriesPage.ensureLoaded()` starts the first load. `MainPage` wires `MainCubit` to `CategoriesCubit.load()` so selecting or reselecting Categories refreshes the data; `MainScaffold` requests a refresh on app resume only while Categories is selected. |
| Authoritative reads | `CategoriesCubit` calls `CatalogRepository.getCategories()`, `getProducts(branchId:, limit: 60)`, and `getBundles(branchId:)`. `SupabaseProductRepository` reads active `categories`, `products`, `product_images`, `bundles`, and `bundle_items`; product branch pricing is fetched through its branch-aware price reader. Product/category association is by category ID. |
| Cache | `PersistentCatalogueCache` stores a 24-hour, bounded SharedPreferences envelope scoped by app locale and selected branch. `CategoriesSnapshot` stores category labels only. Reads from the legacy envelope ignore and scrub old product/bundle fields. Sign-out clears catalogue entries and advances an epoch so an older in-flight request cannot restore them. |
| Branch and permission scope | `CategoriesCubit` follows `BranchCubit`; a branch change clears product/bundle rows before reloading the new scope. The Supabase client applies active-catalogue filters and server RLS. No authenticated cross-branch acceptance run was available in this pass. |
| Failure state | Cached category labels may remain marked stale, but products and bundles are cleared until live reads succeed. A failed live read shows the localized retry state; no cached price or availability is shown as current. |
| Cross-device refresh | There is no Realtime subscription on this route. Data refreshes on first open, category-tab activation/reselection, selected-tab app resume, branch change, and explicit retry. Cross-device propagation while the customer stays on the tab has not been measured. |
| Platform path | The same CategoriesCubit and repository are used by the Customer app shell; the route has no platform-specific data branch. No authenticated Windows/Android tablet comparison was run. |
| Verification | Focused navigation/cache/snapshot tests passed **24/24** after the refresh wiring. Targeted analysis of the four changed Dart files found no issues. The final full Customer JSON run after this change passed **1,958 tests, skipped 44, and failed 0** (exit 0, zero error events). An earlier compact run reported two failures in coupon text and Product Details; those files passed together in isolation (20/20), and the failures did not reproduce in the final full JSON run. |

## Customer Home trace — partial acceptance

| Field | Evidence |
| --- | --- |
| Entry and state | `HomePage` reads the app-scoped `HomeCubit`; the same page and state path is used in the shell at every viewport. `MainCubit` now requests a forced Home reload when returning from another tab and when the app resumes with Home selected. Branch changes also reload through `BranchCubitBinding`; load generations fence older responses. |
| Authoritative reads | `SupabaseProductRepository` reads active `products`, `product_images`, `categories`, `banners`, `bundles`, `bundle_items`, `branch_product_pricing`, and published `product_reviews`; featured rows come from `get_featured`. Customer-specific sections use completed orders, personal bundles and event reminders. |
| Cache | The five-minute in-memory `CacheManager` keys Home products, featured rows and bundles by selected branch. Product models in that cache include current branch price and availability, so the values may remain stale while Home stays open. The bounded 24-hour SharedPreferences `PersistentCatalogueCache` is locale/branch scoped and stores presentation fields only; cached product and bundle card models use an unavailable-price sentinel, not a price or stock value. Sign-out clears persistent catalogue entries. |
| Refresh and failure behavior | Initial load, branch change, explicit pull-to-refresh, Home re-entry and foreground resume perform repository reads. A failed section is marked degraded and its last good content can remain visible; cached presentation-only products do not supply a price. No Home Realtime feed is wired, so same-tab cross-device changes have no measured propagation window. |
| Cross-platform limit | No platform-specific repository branch was found in this path. No authenticated same-user desktop/tablet comparison was run. |
| Verification | The shell lifecycle test batch passed **10/10** and targeted analysis of the three changed Dart files found no issues. The final full Customer suite after this Home refresh change passed **1,965 tests, skipped 44, failed 0** (exit 0). |

## Customer Assistant trace — partial acceptance

| Field | Evidence |
| --- | --- |
| Authoritative catalogue | `AssistantSnapshot.load()` reads products and options through the same `CatalogRepository` as the customer catalogue, scoped by the selected branch. Active orders are separately read for the signed-in customer. |
| Confirmed local-data defects | `LocalProductKnowledgeRepository` contained hardcoded recipe/ingredient rows for 20 products, keyed partly by legacy IDs/slugs. A separate FAQ map asserted current business policies such as hours, delivery windows, payment methods, refund rules and coupon availability. Both sources could disagree with Supabase. |
| Local fix | Removed product-specific recipes and canned business-policy answers. Product matching now reads the request's branch-scoped snapshot and explicit `allergens`; without a supporting row it answers that the information is unverified. Policy questions can only be answered from a non-empty server article with `source_type='article'`; if none is returned, the localized safe response is used without an LLM call. Static in-app navigation help remains local. |
| Production evidence | Read-only aggregate query found 75 active catalog products, 41 with a nonempty `allergens` array. The remaining 34 rows have no declared allergen values; their empty arrays are not treated as proof that an ingredient is absent. No product names, customer rows, or writes were involved in the check. |
| Policy retrieval scope | Read-only Production inspection found zero active `ai.knowledge_articles` rows. The search RPC is executable by authenticated callers and not by anon. No article content was written. Product or web-search sources do not qualify as store-policy sources. |
| Refresh, cache and concurrency | The catalogue snapshot refreshes on branch change and app resume; generation fencing stops an older branch/resume read replacing a newer one. Product suggestions are filtered against the refreshed snapshot. Conversation writes are serialized and deletion fences an in-flight answer from recreating a removed conversation. There is no Realtime invalidation while the Assistant remains open, and cross-account/branch device acceptance is open. |
| Verification | Focused Assistant lifecycle, retrieval, understanding and conversation tests passed after the fixes; Assistant source/test analysis found no issues. The final full Customer suite after these and Home's latest changes passed **1,965 tests, skipped 44, failed 0** (exit 0). |

The Admin Dashboard's four missing Realtime publication members are a confirmed
freshness defect and a plausible cause of the reported desktop/tablet
differences. The exact user-observed mismatch is not reproduced until isolated
authenticated sessions can be run with matching staff identity, permissions,
branch and filters.

## Admin Catalog trace — partial acceptance

| Field | Evidence |
| --- | --- |
| Read path | `ProductPage` and `CategoryPage` use Admin Catalog Cubits and `AdminProductRepository`; both read `public.admin_catalog_snapshot(...)`. Product image operations use the catalog RPCs plus `catalog.product_images`. The product snapshot also returns branch stock from `inventory.branch_stock`. |
| Scope and writes | Product operations require `catalog.product.write`; category changes use the category write RPCs. The deployed snapshot resolves the staff member's branch when no branch is supplied and checks `identity.can_manage_branch` for an explicit branch. |
| State and refresh | The Cubits keep an in-memory page snapshot. They refresh on initial open, page actions, visibility reentry, app resume, and Realtime changes/reconnects. Unexpected RPC envelope, row, total, or metric shapes now throw a safe `FormatException`; callers can show the read failure instead of treating missing fields as an empty catalogue or zero stock. |
| Realtime evidence | Fresh read-only Production metadata shows RLS plus anon/authenticated SELECT on products, categories, images, branch pricing, bundles, bundle items and the option tables, but none is in `supabase_realtime`. Local Catalog feeds cover products/categories/images/prices and bundle/option dependencies. `inventory.branch_stock` has no anon/authenticated SELECT grant, so product stock changes use a permission-scoped branch revision counter instead of exposing stock rows. |
| Verification | The malformed catalog/branch/inventory response contract passed **6/6** after the nested-row validators. Full Admin analysis passed with no issues in **70.2s** after those changes. The full Admin suite run immediately before the last nested-row checks passed **1,929**, skipped **5**, failed **0**; the nested-row cases were then covered by the focused 6/6 run. |
| Acceptance limit | The Catalog publication/revision migration is local only. No same-user authenticated desktop/tablet session or live stock propagation test ran. |

## Admin Catalog Bundles and Option Groups trace — partial acceptance

| Field | Evidence |
| --- | --- |
| Read path | `AdminBundleRepository` reads `catalog.bundles`, `catalog.bundle_items`, and the product catalogue; `AdminOptionGroupRepository` reads `catalog.option_groups`, `option_values`, `option_group_categories`, `product_option_groups`, and `product_option_value_pricing`. Product/category and branch-price changes also affect those screens. |
| Scope and writes | Both screens use the existing `catalog.product.write` UI gate and retain the database RLS/write contract. The screens reload through their existing Cubits and repositories; Realtime carries invalidation only, never business values. |
| Lifecycle and feed | Bundle and Option Group pages listen only while selected, stop channels while hidden, reload on reentry/resume and reload from authoritative repositories after feed events or reconnect. Their feeds include direct data dependencies plus product/category/price dependencies. The first successful subscription triggers a reconciliation read to close the read-before-subscribe gap. |
| Production metadata | Production RLS is enabled for all 11 catalog dependencies, and anon/authenticated SELECT is granted as observed. None is currently published. `public.bundles` remains a separate confirmed issue: it is still an owner-privileged view (`security_invoker=false`) with anonymous INSERT/UPDATE/DELETE grants. |
| Local fix and evidence | `20261222190000_admin_catalog_realtime_dependencies.sql` adds the 11 catalog relations and `catalog.branch_stock_feed_revisions` to the publication, with an RLS permission/branch-scoped counter for protected product stock. `catalog_feed_revision_scope_contract_test.sql` passed in the fresh 588-migration captured-state replay; the Inventory contract passed in the earlier replay. Feed table contracts and focused Admin tests passed. |
| Acceptance limit | The fix is not deployed. The Production bundle view security finding and anonymous RPC defects remain unresolved pending the verified recovery/deployment gate. No authenticated multi-device propagation or latency benchmark ran. |

## Branch and delivery trace — partial acceptance

| Field | Evidence |
| --- | --- |
| Read path | `BranchPage` uses `AdminBranchCubit` and `AdminBranchRepository` (`admin_branches`, `admin_branch_metrics`). `DeliveryZonesPage` reads branch-scoped delivery-zone rows through `AdminDeliveryZoneRepository` and uses `admin_save_branch_delivery_zone` / `admin_delete_branch_delivery_zone` for mutations. |
| Production authorization evidence | Read-only Production inspection confirmed the branch RPCs are SECURITY DEFINER and check `settings.write`, while the branch list, global metrics and mutation bodies do not consistently apply `identity.can_manage_branch`. Production return types for delivery-zone save/delete are `uuid`/`text`, respectively. |
| Local fix | A forward migration wraps the verified deployed branch functions with caller branch checks, limits new branch creation to `identity.manages_all_branches()`, scopes branch rows and metrics, and keeps delivery-zone UUID/text return contracts. The unscoped helper functions are revoked from client roles. The Shell hides global branch creation for branch-scoped managers. |
| Realtime and refresh | Production RLS plus authenticated SELECT allows `core.branches`, `core.delivery_zone_branches` and `core.delivery_zones`, but those tables are not currently published. The local migration adds them. The Branch Cubit refreshes on reentry and selected pages refresh on app resume. `identity.staff_members` and `identity.staff_roles` have no authenticated SELECT, so staff-count changes cannot be delivered to clients through Postgres Changes under current grants. |
| Verification | The Branch widget/Cubit checks passed as part of the **1,929 passed / 5 skipped / 0 failed** Admin run. The transactional SQL security fixture is prepared at `supabase/tests/admin_branch_scope_contract_test.sql`, but it has not run in an isolated PostgreSQL instance. |
| Acceptance limit | No Production write/deploy occurred. The local wrappers and cross-branch-denial SQL fixture are unverified against an isolated database; same-user desktop/tablet acceptance remains blocked. |

## Admin Delivery Management trace — partial acceptance

| Field | Evidence |
| --- | --- |
| Read path | `DeliveryManagementPage` loads `admin_delivery_center` for order, representative and branch-setting sections. The add-representative flow separately loads `admin_delivery_staff_candidates`. |
| Deployed RPC contract (read-only) | The center and candidate RPCs return `jsonb`, require authenticated staff with `delivery.manage`, use an empty search path, and scope results by `identity.can_manage_branch`. The 3-argument status overload is executable by authenticated; the old 2-argument overload is not. Delivery writes also check branch scope. The cash RPC returns `ok`, `collection_id`, status and amounts; an exact repeat returns `duplicate=true` with the prior collection ID/status. |
| Response validation | Reads require expected sections, map rows, text identifiers/statuses, finite totals/cash/workload values and booleans. Writes require `ok=true`; representative save also requires its returned ID. Cash receipts require a valid receipt ID/status and internally consistent expected/collected amounts, except the deployed duplicate form, which is separately validated. |
| Freshness and privacy | The page reloads on entry/reentry, resume, manual refresh and after mutation errors as well as success, so an ambiguous write response is reconciled from the RPC. Its feed listens only to `orders.orders` plus a branch revision table. The prepared local migration increments that row for every delivery mutation table and grants authenticated SELECT under RLS only to `delivery.manage` staff scoped by branch. It does not publish cash, customer, or representative rows. |
| Production publication | The read-only Production publication currently contains exactly `core.app_settings`, `engagement.notifications`, `kitchen.ticket_items`, `kitchen.tickets`, and `orders.orders`; no delivery table is published. The revision-table migration and client feed are local only. Production `realtime.messages` has RLS enabled and no policies; authenticated and anon have SELECT grants, but RLS currently denies their row access. |
| Verification | Delivery widget/response/lifecycle tests passed in the final Admin suite (**1,941 passed, 5 skipped, 0 failed**). A fresh PostgreSQL 17 replay applied all **584** migration files, ran the targeted revision contract and replay multi-session tests with **0 failures**. Targeted Admin analysis of six changed files found no issues in **180.8s**. |
| Acceptance limit | No authenticated same-user desktop/tablet run occurred; no delivery propagation latency was measured. The local revision migration and feed are not deployed, and Production was not changed. Same-branch, cross-branch and real Realtime socket behavior remain unverified against the hosted project. |

## Inventory and Stock Movements trace — partial acceptance

| Field | Evidence |
| --- | --- |
| Read path | `AdminInventoryRepository` reads inventory directory, metrics, filters and material options RPCs. Stock Movements reads its own directory and metrics RPCs. Server functions use `inventory.read` and scope branch rows through `identity.can_manage_branch`; write controls use `inventory.adjust`, while material-master editing is limited to all-branch managers. |
| State and failures | The Cubits keep in-memory rows and last-good metrics. Malformed pages, filters, options and metrics now throw instead of becoming empty values. A failed summary read keeps the last good metrics with an inline stale-data message; summary cards remain hidden until their first successful read. |
| Refresh and Realtime | Both retained pages re-read on selection/reentry and selected-page resume, and successful mutations trigger a fresh read. Production `inventory.raw_materials`, `raw_material_categories`, `raw_material_stock`, `raw_material_movements` and `branch_stock` have RLS enabled, no authenticated SELECT grant and no publication membership. New local migration `20261222180100_admin_inventory_revision_invalidation.sql` adds a branch-only counter: global material/category writes invalidate every branch; stock/movement writes invalidate the affected branch. Its RLS requires active staff, `inventory.read` and `identity.can_manage_branch(branch_id)`. Pages listen only while visible and rely on debounced invalidation; first join does not duplicate the entry read, while reconnect triggers a recovery read. |
| Verification | Inventory and Stock Movements Cubit tests passed **20/20**, including retained-page refresh and initial/continued metric failure behavior. Inventory revision contract passed in its isolated replay; the fresh captured-hosted-state replay applied **588 migrations**, passed the Catalog revision contract, and ended its multi-session checks with **0 failures**. Focused Inventory, Delivery, catalog-feed and layout tests passed. |
| Acceptance limit | The revision migration/client feed remain local and are not in Production's publication. No authenticated multi-device inventory propagation or hosted Realtime behavior was tested. No Production change was applied. |

## Production security snapshot (read-only)

- Data API schemas are `public, graphql_public, identity, core, catalog, orders,
  inventory, payments, loyalty, marketing, engagement`; `ai` and `extensions`
  are not exposed through PostgREST.
- The exposed business schemas contain 162/162 tables with RLS enabled.
- Production has 68 views across application schemas: 62 set
  `security_invoker=true`. The critical advisor finding is `public.bundles`,
  which is an updatable, owner-privileged view with anonymous CRUD grants. Four
  other public relationship views also have anonymous DML grants, but each is
  invoker-secure and its base table denies anonymous DML under RLS/privileges.
- Three exposed customer-data tables (`public.customer_bundles`,
  `public.customer_bundle_items`, `public.assistant_rate_limit_counters`) have
  anonymous DML ACLs. RLS is enabled; no anonymous policy was found. The local
  security migration revokes these grants and keeps customer writes available
  to authenticated owners. It also makes `public.bundles` invoker-secure and
  sets the five public compatibility views to anonymous SELECT only.
- The database has 19 `SECURITY DEFINER` functions executable by anon. Eight
  are under unexposed `ai`; 11 are callable through exposed schemas. Eight of
  the exposed functions have reviewed public intent (catalog pricing and
  best-seller functions, active branch discovery, token-based invitation
  lookup, and published review list/summary). The three defects are
  `coupon_availability()` (exposes a global usage aggregate),
  `recall_learned_answer(...)`, and `remember_answer(...)`. A local migration
  removes anon access to those functions; memory functions remain service-role
  only and coupon availability requires authentication. Older overloads were
  checked and are already service-role only.
- Storage has 35 policies. The sole anon policy is SELECT on public product
  images; the other 34 are authenticated. No anonymous write policy was found.
- Supabase Security Advisor also reports leaked-password protection disabled
  and five mutable-search-path functions. These project/function findings are
  not repaired by the Dashboard Realtime migration.

The local public-view, customer-RPC and dashboard-Realtime contracts passed on
isolated PostgreSQL 17.12. The view contract also used a synthetic local
`public.loyalty_tier_thresholds` fixture to exercise the optional deployed-view
path. No hosted change was made.

## Environment and remaining gates

- Root Customer and Admin apps resolve to the same Supabase URL and publishable
  key; both app versions are `1.0.0+1`. Their E2E settings point at Production.
- The authorized Supabase project is on Free. User approved an isolated branch
  at the quoted `$0.01344/hour`, but the provider rejected creation because
  database branching requires Pro. No branch was created or billed. Production
  credentials were not used for sign-in or writes.
- Production backup/restore is unverified. Do not apply the prepared security
  or Realtime migrations there until the repository's recovery gate is met.
- Full route-to-repository/cache/permission tracing remains open for 38 Admin
  destinations, 51 Customer route classes, and three other Customer shell
  tabs. Seven Admin routes and Customer Home, Assistant and `MainPage` have
  partial source and freshness findings; Checkout has a separate route/contract
  trace. The full Customer suite passed 1,965 tests, skipped 44 and failed 0
  after the latest Assistant and Home changes. Customer analysis passed with
  no issues. Customer Web, Android and Windows release builds passed. The final
  Admin suite passed 1,933, skipped 5 and failed 0; Admin analysis passed in
  93.9s, and Admin Web/Android/Windows Release builds passed on this source.
  Authenticated authorization and cross-device acceptance remain open.
- Real cross-device sync window, concurrent writes, account/branch switching,
  reconnection behavior, platform release configurations and representative
  device performance remain unverified.
- Production Realtime signals cannot currently cover `inventory.branch_stock`,
  `inventory.raw_material_stock`, `inventory.raw_material_movements`,
  `identity.staff_members`, and `identity.staff_roles` because the authenticated
  role has no SELECT grant on those tables. The audited Admin routes re-read on
  selected-page reentry/resume; a safe live signal design remains open.
