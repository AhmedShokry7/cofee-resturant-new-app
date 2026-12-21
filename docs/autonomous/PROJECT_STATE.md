# Project State

**As of:** 2026-12-21 UTC  
**Repository:** `D:\final app\new_cofee`  
**Branch:** `codex/backend-final-closure` tracking `origin/codex/backend-final-closure`

## Repository and worktree

- Root Flutter package is the Customer app. Admin Flutter package is
  `app/admin_app`. Backend is in `supabase/`.
- Root and Admin package each have `pubspec.yaml`, tests, and analysis options.
- The repository contains 560 migration files. Supabase currently reports 519
  ledger entries, including the three AI evaluation migrations dated
  2026-12-20.
- At the start of this pass, Git reported numerous pre-existing modifications
  across payment/profile UI, dashboard/delivery/HR UI, localization, a workflow,
  and tests, plus three untracked AI evaluation migrations and related docs.
  No inventory of those changes is discarded or reset.
- Changes made in this pass include masked card preview behavior, dashboard and
  HR/delivery refresh actions, checkout quote revalidation, localized RPC/test
  contract corrections, and injectable test seams for first-launch permission
  and preorder reads. Current `git status` remains the source of truth; test
  screenshot artifacts are retained for review.
- Customer UI pass: settings now groups existing account destinations, promotes
  language/theme and common shortcuts, and uses the shared card theme. Home
  banner gaps use 8 dp on both sides. The settings subtitle was removed and its
  preference/shortcut card gaps now share a single value. The vertical gap
  between those rows is 12 dp. The redesigned Profile editor was reverted at
  the user's request; `EditProfileForm` and `AccountDeletionTile` are back to
  their committed versions. The independent Settings redesign remains. The
  Log Out button now has a 16 dp preceding gap and 24 dp trailing list padding.

## Supabase snapshot

- Exact project `webzzasosevzymftgszn` is `ACTIVE_HEALTHY`, PostgreSQL 17.11.
- 23 Edge Functions are active. `ai-assistant` is version 62 with
  `verify_jwt=false`; its handler must still validate caller authorization.
  `admin-ai-agent` is version 40 with `verify_jwt=true`.
- Read-only security issues include one critical `security_definer_view` on
  `public.bundles` and 11 warnings about anonymous execution of SECURITY DEFINER
  functions. The latter include catalog reads and invitation lookup and need
  intent-by-intent review; names alone do not establish a vulnerability.
- Targeted ACL/body review confirmed three anonymous-executable customer RPC
  defects: customer-memory recall, customer-memory write and aggregate coupon
  availability. Prepared migration `20261213120000_revoke_exposed_customer_rpc_execute.sql`
  and `customer_rpc_execute_privileges_test.sql` both pass on the isolated
  local PostgreSQL clone. The hosted ACL findings remain unresolved.
- `catalog.bundles` has RLS and `bundles_public_read` restricts rows to
  `is_active`. The hosted `public.bundles` view has no security-invoker option;
  its single-table SELECT is updatable. Anon has SELECT/INSERT/UPDATE/DELETE on
  the view while the base table gives anon SELECT only. This leaves an
  owner-executed RLS bypass path; no write was attempted. Existing local
  migration `20261213110000_secure_public_bundle_view` and its SQL contract
  already exist; prior isolated PostgreSQL evidence records the bundle view
  and customer bundle contracts passing. The hosted ledger lacks that version.
- The phase reports state that the database has backups but no verified full
  restore. No live changes were made here.

## AI state

- Synthetic evaluation fixture and scoped RPCs are present in local migrations
  `20261220165037`, `20261220172125`, and `20261220175012`, and Supabase lists
  all three as applied.
- The handler's synthetic diagnostic path uses fixed in-memory fixtures rather
  than the scoped SQL RPCs. This is a local integration gap.
- Synthetic Auth provisioning returned HTTP 401 in the prior report; no
  production staff/customer identity was reused, and no fake JWT was created.
- The Admin diagnostic request is forced into staff-only `admin_agent` mode.
  The handler sets the synthetic caller client to null and executes in-memory
  tools; it never calls the scoped `ai_eval` RPCs. Those RPCs require a genuine,
  short-lived, non-staff evaluation Auth identity. No positive Auth-to-Edge-to-
  scoped-RPC path is proven.
- Hosted provider route and enforceable cost ceiling remain unverified. No
  provider request was sent.

## Verification snapshot

- Customer Settings and home banner were visually inspected on the Android
  emulator in English/light mode at 1280×2856. Arabic, dark mode, enlarged text,
  and a post-refinement screenshot remain unverified.
- The redesigned Profile editor was visually inspected on the Android emulator
  in English/light, Arabic RTL/light, and English/dark, then reverted. That
  inspection, its focused analysis, and debug APK build do not verify the
  restored form. The restored form has not been re-rendered or analyzed;
  Arabic/dark, enlarged text, and profile tests remain unverified.
- A debug APK was assembled and installed manually after `flutter run` failed in
  Gradle's `copyFlutterApksDebug` step because `output-metadata.json` was absent
  at task validation. The screen rendered; this does not establish a passing
  Flutter build.
- Root and Admin analyzers pass with no issues. The latest root analysis took
  89.4s after excluding the local Flutter SDK and vendored Moyasar source; Admin
  analysis took 18.0s. This does not establish a successful device build.

- `flutter test test/payment_card_preview_test.dart`: **PASS, 9 tests** after
  restoring masked preview behavior.
- `flutter test test/dashboard_page_layout_test.dart`: **PASS, 30 tests**,
  including the restored refresh callback.
- `flutter test test/auth_login_navigation_test.dart test/auth_session_marker_test.dart test/categories_cache_lifecycle_test.dart test/categories_snapshot_test.dart`:
  **PASS, 29 tests** after correcting documented stale expectations.
- Full root `flutter test test --concurrency=1 --reporter json`: **PASS**,
  1,962 passed, 44 skipped, and 0 failed. The final exact run exited 0. It
  includes scroll-aware profile tests, the current shared auth skip-button
  target, and the in-flight duplicate coupon guard. The earlier serial run was
  1,911 passed, 44 skipped, 3 failed; all were resolved. The earlier parallel
  run was 1,899 passed, 44 skipped, 16 failed.
- Full Admin `flutter test test --reporter json`: **PASS**, 1,831 passed,
  5 skipped, and 0 failed. Delivery and shared UI goldens were visually
  reviewed and updated; a distinct delivery golden harness key fixed scroll
  state leaking between tests. Generated screenshot diffs remain available in
  `app/admin_app/test/failures/` for audit history.
- Exact local Deno Edge test command from `.github/workflows/deno-ai-edge.yml`:
  **PASS, 207 tests**, with `--allow-env` and no network permission. The exact
  CI Deno `check` command also passed with exit code 0. This does not establish
  hosted Auth, provider or database integration.
- The category upload-order migration was locally renamed to
  `20261217200058_289_category_upload_order.sql` after read-only confirmation
  of the exact hosted ledger version/name; no remote change was made.
- Local SQL privilege contracts for `public.bundles` and the customer-memory/
  coupon RPCs passed on the isolated PostgreSQL 17.12 clone after their local
  forward migrations. Hosted findings are unchanged.
- Remote GitHub Actions status has not been inspected in this pass.
- No full production readiness or deployment claim is supported.

## HRMS assignment state

- Baseline is 12 in-shell HR navigation destinations, preserved in
  `docs/hr/HR_PAGE_INVENTORY.md` and asserted exactly in
  `app/admin_app/test/admin_sidebar_test.dart`.
- HR/staff test run: 59 passed across 16 files. Sidebar run: 8 passed, including
  exact ordered destination preservation.
- Payroll statement, preview-net, cross-branch nested metadata and duplicate
  advance claim defects have local forward corrections. All eight inventoried
  HR SQL contracts passed on an isolated PostgreSQL 17.12 clone and rolled back.
  The nested branch and preview net failures were reproduced before their fixes.
  No production database was used. Admin `flutter analyze --no-pub` passed
  with no issues in 18.0 seconds. Fresh Customer and Admin web builds passed
  in 141.5 and 160.5 seconds. Mobile and desktop builds were not run. The next
  action is recorded in `docs/hr/HR_RESUME.md`.

## Customer saved-card state (2026-12-21)

- The customer Add Card flow now bounds each `moyasar-save-card` request to 15
  seconds and its verification loop to five minutes. A timeout returns the
  Cubit to an actionable failure state and preserves the secure pending token
  for later recovery.
- The Arabic/English copy explains that verification is uncertain and asks the
  customer to reopen saved cards before retrying.
- Returning from Add Card through Settings or Checkout refreshes saved cards
  after an uncertain outcome, which also retries pending-token recovery.
- `flutter analyze --no-pub` on the six touched Dart files reported no issues
  in 35.5 seconds. No payment sandbox or live integration was used.

## Customer coupon state (2026-12-21)

- Checkout now initializes `CheckoutCubit` with the selected branch, prevents
  overlapping coupon validation calls, and shows an in-progress state.
- Coupon validation and cart synchronization use the existing 20-second
  checkout request bound. An inconsistent applied-with-zero-discount result or
  stale/missing checkout context is reported as a verification failure instead
  of “Invalid coupon code”.
- Read-only production data showed `WELCOME` active, unexpired, with a 10%
  percentage discount, all-items scope, and zero total redemptions at inspection
  time. Recent aggregated logs show the quote RPC failed after validation with
  SQLSTATE 42P01 because `quote_checkout_legacy` references `v.discount` after
  the SELECT alias is out of scope.
- Forward migration `20261221133000_fix_coupon_checkout_quote.sql` changes both
  out-of-scope references to `v_discount`. The new rollback-only coupon quote
  regression reproduced the failure before the migration and passed after it
  on an isolated PostgreSQL 17.12 clone. No production data or function was
  modified. Applying the production fix remains blocked until recovery is
  verified.
- The latest user screenshot still shows `WELCOME` retained while quote refresh
  fails, which matches validation succeeding before the authoritative quote.
  Read-only production checks confirm the live function still has the stale
  alias, migration `20261221133000` is absent from the ledger, and four matching
  PostgreSQL errors remain (latest 2026-12-21 13:57:25 UTC). No write occurred;
  checkout remains blocked until the server quote succeeds.

## Customer scheduled pickup state (2026-12-21)

- The production Bathan branch is active in `Asia/Riyadh` and has six enabled
  weekly pickup windows. Its current two-week range has no date exceptions.
- Read-only PostgreSQL logs show `column reference "slot_start" is ambiguous`
  in calls to `available_pickup_days` / `available_pickup_slots`. The returned
  slot column conflicts with the same-named capacity-table column in the
  function body; the latest matching error was at 2026-12-21 14:45:55 UTC.
  The production migration ledger does not contain the new correction.
  Checkout was collapsing that RPC error into the empty-schedule message.
- Local migration `20261221145002_fix_ambiguous_pickup_slot_capacity_lookup.sql`
  uses a distinct local `v_slot_start` and qualified capacity columns. Checkout
  now distinguishes a failed days request from a successful empty result and
  offers a localized retry action. Targeted Checkout analysis (55.7s) and
  localization analysis passed. No tests, production writes, or deployments
  were run; production recovery remains unverified.

## Customer Profile editor state (2026-12-21)

- At the user's request, reverted the Profile editor's added summary/avatar,
  grouped form card, and destructive button styling. The form and deletion row
  are restored from the committed versions. Settings page changes are retained.
- The restored page was not re-rendered or analyzed in this pass.
- The latest Settings Log Out spacing adjustment was not visually re-rendered.

## Customer Categories load failure (2026-12-21)

- Read-only production evidence: `/rest/v1/categories` returned 200, while the
  product query used by the Categories screen returned 400 and PostgreSQL logged
  `column products.archived_at does not exist`.
- The live `public.products` view does not expose `archived_at`; it is present on
  `catalog.products`. The customer RLS policy already filters archived products.
- Removed the invalid projection and filter from the shared product list/detail
  repository queries. Targeted `flutter analyze --no-pub` on that file passed in
  52 seconds. Tests were not run; production was not changed.
- The same projection is used by the product lookup before Favorites adds a
  heart. Recent logs show ten matching product-column failures and no favorite
  insert; the favorite list read itself returned 200. The local repository fix
  covers the add flow as well as Home and Categories.

## Home product strips (2026-12-21)

- The published design still includes both visible home strips: `catalog.featured`
  and `catalog.recommendations`.
- Read-only production checks returned zero rows from `public.get_featured` and
  the 30-day best-seller function for both active branches. There are 75 active
  products and zero active manual-featured products. The featured RPC succeeds
  with HTTP 200; `HomePopularSection` hides an empty result.
- The recommendation strip uses the product query fixed above. No sales or
  featured-product data was changed, and no tests were run for this diagnostic.

## Customer account deletion (2026-12-21)

- The Profile deletion action now describes immediate deletion, retains the
  existing verified email/phone OTP step, calls the account-deletion Edge
  Function, and clears the local session after success.
- Added a forward migration allowing the authenticated owner of a deletion
  request to claim it only with recent Auth proof; the administrator claim path
  remains unchanged. The local lease-aware Edge Function handles the service
  role work server-side.
- Production currently has neither the local lease-claim migration nor the
  recent-auth migration, and its deployed deletion function is older than the
  local source. Do not deploy until the project recovery requirements are met.
  No production writes, tests, or builds were run for this task.

## Customer Profile save failure (2026-12-21)

- Read-only production checks show the account has `contact_phone` but no
  verified Auth phone. The profile row exists, and the authenticated role has
  UPDATE privilege with an owner-scoped RLS policy.
- The editor compared the visible phone only to the verified Auth phone, so an
  existing contact phone could be treated as a new Auth phone and trigger SMS
  verification. Its broad error mapping hid the provider reason behind “Profile
  update failed.”
- The account form now uses the saved contact phone as the comparison fallback
  and shows that the name was saved but the phone stayed unchanged when an
  actual phone change is attempted while SMS verification is disabled. Targeted analysis of the three
  changed Dart files passed; tests were not run. No production writes occurred.

## Customer payment and address empty states (2026-12-21)

- The address empty state already uses a centered location icon/message and a
  bottom anchored Enter Your Location action, matching the supplied reference.
- Saved Cards now shows a plus icon on Add New Card. When the card read fails
  and no cached cards remain, only Retry is offered; a real successful empty
  read still shows No saved cards yet and Add New Card.
- Kept existing uncertain-card-save reconciliation on return from Add Card.
  Flutter analysis passed on both pages; no tests were run.

## Enterprise HRMS continuation (2026-12-21)

- Preserved the exact existing 12 HR destination IDs and order. No HR
  destination was added.
- Added forward-only isolated HR migrations for payroll date eligibility and
  effective proration, payroll/advance concurrency, sourced proration policy
  versions and RLS, readable maker/checker history, and private employee
  document metadata/Storage policies.
- Added private versioned employee documents inside the existing staff-file
  dialog and a formula-safe bilingual CSV export inside payroll run detail.
- Nine rollback-contained HR SQL contracts pass. Actual two-session checks
  pass for same-period generation, cross-period shared advance claims and
  compensation effective-date overlap. Local audit: 20/20 HR tables have RLS,
  0 anon-executable `admin_hr_*` functions, 3 HR Storage object policies.
- Full Admin suite: 2,118 passed, 0 skipped, 0 failed in the observed JSON run.
  Admin analysis: no issues in 9.0 seconds. Admin Web build after HR changes is
  still pending.
- Clean migration replay is blocked by missing Docker. Real Storage byte
  transfer is unavailable in the isolated SQL harness. Production restore and
  recovery safeguards remain unverified; no production writes/migrations were
  made.
- HR remains NO-GO: effective-dated contract history, leave accrual/carryover,
  performance and disciplinary records, approved-source final settlement,
  broad reporting/alerts and all-page visual/accessibility review remain open.
  Continue under `docs/hr/HR_RESUME.md` and keep the next task implementation-
  oriented.
