# Project State

**Purchasing release remains NO-GO.** See [the current recovery evidence](PURCHASE_RECOVERY.md).

**As of:** 2026-12-22 UTC
**Repository:** `D:\final app\new_cofee`  
**Branch:** `codex/backend-final-closure` tracking `origin/codex/backend-final-closure`

## Customer bundle image, Settings and checkout retry follow-up (2026-12-22)

Personal bundle images use a stable owner-scoped cache key derived from the
private Storage path on Home and My Bundles, so rotating signed URL tokens do
not invalidate repeat-load entries. Settings preference cards stay side by
side at 320 dp, and Orders, Loyalty and Coupons use equal-height cards.
Checkout route entry and re-entry still retry a failed quote, while ordinary
cart error emissions no longer force another quote and cannot sustain a
quote/sync retry loop. The Settings, bundle repository and Checkout widget
batches passed 11 tests. No representative-device first-load image measurement
was run; a scoped analyzer process stalled without returning findings and is
not counted as passing. No live checkout was performed.

## Customer checkout spinner follow-up (2026-12-21)

Bound the order submission RPC and local attempt-key reads/writes so a stalled
step releases Checkout instead of holding its spinner indefinitely. Bound the
rate-limit Edge preflight to five seconds and keep the database RPC as the
authoritative rate limiter. Card payment intent, saved-card charge and
verification waits are bounded to 20 seconds. The confirmation button exposes
a localized busy label; a timed-out order explains that retrying the same cart
reuses the same key. Focused checkout/payment coverage passes 75/75. The final
serial Customer suite passed 2,266, skipped 44 and failed none. The two stale
Arabic product-card goldens were reviewed and updated; their dedicated visual
tests pass 2/2. Seven affected loyalty, order and subscription files passed
their focused reruns after adding missing Toastification wrappers and settling
toast transitions. `flutter analyze --no-pub` found no issues (165.6 seconds).
The route audit captured 40 static routes with no render exceptions, 29 golden
differences and 11 matches. Ten argument-based routes and three backend/map-
bound routes remain outside the capture; broader golden review is open. The
suite skipped 44 database/auth checks because its test settings were not
supplied. No real purchase was submitted.

Order Details now has a 16 dp `AppSpacing.lg` gap before the Report an Issue
panel. Its rendered widget test passes, and targeted analysis reports no
issues.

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

- Current priority is completing operational Admin AI Assistant task execution
  from Phase 3.3. Client traces remain diagnostic; server action tasks and
  receipt-backed step checkpoints are separate.
- Local migrations `20261222030000_admin_ai_agent_task_checkpoints.sql`,
  `20261222060000_admin_ai_agent_task_run_cancellation.sql`, and
  `20261222070000_admin_ai_agent_read_plan_resume.sql`,
  `20261222080000_admin_ai_agent_execution_leases.sql`, and
  `20261222090000_admin_ai_execution_cancel_confirmation_fence.sql` now
  checkpoints service-side tool plans, dependency metadata, step transitions,
  bounded error codes, result hashes, and read retry attempts. It stores no
  tool arguments or business-result payloads. Write steps link to the existing
  action task and finish only after verified receipt insertion. Admin Workspace
  and Control Center show server metrics separately from client trace counts.
- Owner-scoped plan cancellation revokes unconsumed linked previews through
  the existing action lifecycle, refuses recent active steps and consumed or
  missing previews awaiting receipt recovery, closes stale steps after five minutes,
  and records the requesting staff ID, timestamp and bounded reason. The
  Workspace exposes cancellation and the Control Center reports cancelled runs.
- Agent checkpoints now require a 90-second lease with a 25-second heartbeat,
  token hash, and monotonic fencing generation. Recovery claims stop after
  five total lease claims (including the initial claim) and read steps stop
  after three starts. Superseded and
  cancelled workers cannot checkpoint late responses. Action-task cancellation
  locks the preview row and fails closed when its consumed state cannot be
  disproved. Real loopback PostgreSQL sessions passed both confirmation-first
  and cancellation-first cases plus an active lease contention case.
- Explicit read-only plan resume uses the original saved user turn and exact
  server checkpointed tool/dependency metadata, then reruns current authorized
  reads to rebuild context. Read attempts retain only bounded statuses/result
  hashes. Write previews cannot use this resume path. On conversation restore,
  the client now requests one automatic resume for a run at least 120 seconds
  stale only when every incomplete step is read-only. This timestamp is only a
  candidate filter: the server lease, saved-turn hash, active staff identity,
  and current tool permissions decide whether execution proceeds.
- The exact Deno workflow test suite passed 218/218 and its full listed source
  and test type check passed. Current focused assistant/router/control-center
  Flutter tests passed 114/114 across the Admin assistant and AI knowledge test
  files; targeted analysis of the changed task Cubit and panel test reported no
  issues. The latest full Admin analyzer passed with no issues in 47.0 seconds.
  The current Admin Web build passed in 116.9 seconds and its Wasm dry run
  succeeded. Four rollback-only SQL contracts and the multi-session
  race harness passed on loopback PostgreSQL 17.12. Local
  rollback-only SQL tests passed for checkpoint
  idempotency, dependency enforcement, retry, data minimization, receipt
  linkage, read-only resume/attempt hash history, existing order recovery,
  owner cancellation/audit, expiry and evaluation scope. Durable background
  dispatch after the Edge process exits, genuine Auth and hosted E2E remain
  open. The latest full Admin run was 1,837 passed, 46 failed, and 5 skipped;
  that run preceded the automatic-recovery change. No production changes were
  made.
- Synthetic evaluation fixture and scoped RPCs are present in local migrations
  `20261220165037`, `20261220172125`, and `20261220175012`, and Supabase lists
  all three as applied.
- The `syntheticDiagnostic` path continues to use fixed in-memory fixtures.
  The separate `syntheticEvaluation` path now uses a second synthetic Auth JWT
  and exactly three scoped read-only RPC capabilities; its selected local Deno
  suite has 214 passing tests. Local PostgreSQL 17.12 scope-contract tests now
  call the actual scoped SQL RPCs under simulated request claims and pass for
  branch/capability separation, customer/admin separation, disabled and expired
  identities, and cleanup. Genuine GoTrue JWT issuance, hosted calls, and the
  Edge-to-database UI path remain unverified.
- Synthetic Auth provisioning returned HTTP 401 in the prior report; no
  production staff/customer identity was reused, and no fake JWT was created.
- The existing fixture-only diagnostic request stays in staff-only
  `admin_agent` mode with no caller RPC client. The new evaluation route
  forwards its separate JWT only to the scoped evaluation client; no positive
  Auth-to-Edge-to-Postgres path is proven because no synthetic user/JWT or
  project-scoped Auth Admin capability is available.
- Read-only migration reconciliation confirms that hosted ledger versions
  `20261202090552`, `20261202090637`, and `20261202090718` cover the base
  conversation, bounded task-trace, and task-run migrations under aliased
  names. Catalog inspection confirms both tables and four RPCs exist, RLS is
  enabled, anonymous execution and direct client SELECT are denied, and the
  deployed save RPC retains state, iterations, and operation outcomes.
- The current client also sends planning sources, retry delay, and recovery
  reason, which the deployed save RPC drops. Forward migration
  `20261222000000_admin_ai_preserve_task_traces.sql` safely preserves these
  additional bounded fields. The complete local conversation migration chain
  plus this migration passed the rollback-only PostgreSQL 17.12 contract,
  including untrusted-field removal and cross-staff isolation. The panel suite
  passes 34 tests and targeted Admin analysis is clean. The supplemental
  migration is not hosted, and authenticated UI readback remains unverified.
- Added a bilingual task inspector and coalesced overlapping conversation
  history restores. Saved task IDs remain explicitly client-reported traces,
  not execution proof.
- Added `20261222020000_admin_ai_authoritative_action_tasks.sql`. It creates
  server-owned pending action checkpoints for the reviewed write-preview
  operations, owner/session/permission/branch checks, idempotent starts,
  cancellation/expiry, recovery of consumed previews, and completion only when
  a saved-state-verified execution receipt is recorded. Both the Edge Agent
  confirmation path and local product/category/coupon router path are wired.
  The UI reads these task rows separately from client traces and exposes safe
  cancellation or receipt recovery. Rollback-only local PostgreSQL 17.12 tests
  pass for banner and order recovery, replay, cancellation, receipt links, and
  cross-staff denial. The migration is not hosted, and authenticated UI-to-DB
  E2E remains unverified.
- Added a read-only Admin Agent workforce summary through the existing
  `admin_hr_dashboard` RPC. It requires `hr.employee.read`, passes no
  model-selected branch ID, and normalizes the response to five aggregate
  employment counts before the model sees it. Employee identity, attendance,
  finance, payroll, and self-service fields are stripped. Its rollback-only
  local SQL permission contract, workflow Deno tests/type checks, and targeted
  Admin Flutter tests/analyzer passed.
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
- `flutter build windows --debug`: **PASS**, 123.3s; produced
  `build/windows/x64/runner/Debug/new_cofee.exe`. NuGet was absent from PATH,
  and Firebase native libraries emitted non-fatal LNK4099 missing-PDB warnings.
  The user's CMP0175 warning is in the `webview_windows` plugin CMake file.
- Earlier root-only and Admin analyzer runs passed after excluding the local
  Flutter SDK and vendored Moyasar source. In this Checkout pass, Customer
  `lib` and touched tests also analyzed cleanly in 62.3s. A root-wide analyzer
  invocation descended into Admin and reported one duplicate import in
  `app/admin_app/lib/features/hr/payroll/presentation/hr_payroll_page.dart`.
  This does not establish a successful device build.

- `flutter test test/payment_card_preview_test.dart`: **PASS, 9 tests** after
  restoring masked preview behavior.
- `flutter test test/dashboard_page_layout_test.dart`: **PASS, 30 tests**,
  including the restored refresh callback.
- `flutter test test/auth_login_navigation_test.dart test/auth_session_marker_test.dart test/categories_cache_lifecycle_test.dart test/categories_snapshot_test.dart`:
  **PASS, 29 tests** after correcting documented stale expectations.
- Latest full root `flutter test --no-pub --reporter expanded --concurrency=1`:
  **PASS**, 1,921 passed, 44 skipped, and 0 failed. The exact run exited 0. It
  includes scroll-aware profile tests, the current shared auth skip-button
  target, the in-flight duplicate coupon guard, and the Checkout route-return
  quote retry regression. The earlier serial run was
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
- Forward migration `20261221133000_fix_coupon_checkout_quote.sql` uses
  `v_discount` after the `SELECT INTO`. The rollback-only quote regression
  passed on an isolated PostgreSQL 17.12 clone. On the latest rerun, that clone
  lacked `identity.normalize_customer_contact_phone(text)`; applying the
  existing prerequisite migration `20261215120000_customer_contact_phone_signup.sql`
  locally allowed the coupon regression to pass. Its fixture rows were absent
  after rollback.
- The latest user screenshot showed `WELCOME` retained while quote refresh
  failed, matching validation succeeding before the authoritative quote.
  Read-only checks at 2026-12-21 17:20 UTC found both stale `v.discount`
  references and seven matching PostgreSQL errors in the previous 24 hours.
  The user later explicitly directed us to bypass the recovery-evidence gate
  once. Migration `fix_coupon_checkout_quote` was applied to production and
  recorded as ledger version `20261221191235`; read-only verification confirmed
  `v_discount` is now used in both post-SELECT checks. No live customer checkout
  was run after the migration.

## Customer Checkout route-return quote retry (2026-12-21)

- Checkout's failed quote signature previously suppressed a fresh request when
  the app-scoped CheckoutCubit survived navigation. Checkout now observes route
  re-entry and forces another quote refresh while an error is present.
- A widget regression covers leaving and returning to failed Checkout. A
  focused batch passed 71 tests, and the full Customer suite passed 1,921 with
  44 skipped and 0 failed.
- `flutter analyze --no-pub lib test/edit_profile_test.dart
  test/checkout_page_test.dart test/checkout_cubit_test.dart
  test/pickup_schedule_repository_test.dart`: **PASS**, 62.3s.
- The hosted coupon quote defect is fixed and its live function verified.
  The separate pickup SQL correction remains unapplied pending verified
  production recovery safeguards.
- The same route-capture audit rendered 40 routes without render exceptions.
  Its manifest reports golden differences on 29 routes (112 pixel comparisons)
  and four missing reference images. Checkout itself has no golden mismatch;
  the main-route capture shows a recoverable home-load error in the offline
  preview fixture. No broad golden update was accepted without visual review.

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
- Latest read-only production checks show `public.get_featured` returns Box
  French Toast for Bathan and no row for Abo Sbela. Bathan has one completed,
  paid order in the last 30 days; its additional paid pending order is not yet
  counted by the best-seller function, which ranks completed orders only.
- The Customer app cached featured rows for five minutes and did not refresh the
  app-scoped `HomeCubit` when checkout replaced the route with Main. Returning
  from a non-demo payment success now forces a Home refresh. A focused widget
  regression test passed; no production data was changed.

## Admin Dashboard sales refresh (2026-12-21)

- Read-only production verification at 16:57 UTC found two completed, paid
  Bathan orders, totaling SAR 23.00. Calling `public.admin_dashboard_metrics()`
  under the active owner scope returned 2 today/week/all-time orders, SAR 23.00
  today and for the last 30 days, and two recent orders.
- AdminShell keeps visited pages mounted offstage. Dashboard previously read
  only on its first mount, so a board left open or revisited kept old zeroes.
- Dashboard now reloads when its tab becomes visible and when the app resumes,
  and listens to the shared reconnecting `orders.orders` realtime feed. Hidden
  tabs defer live reload until shown.
- Targeted dashboard, shell, shared refresh, realtime-feed and design-token
  tests passed (75 total); targeted Admin analysis reported no issues in 34.6s.
  No production data or schema was changed.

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

  oriented.
- Preserved the exact 12 HR destination IDs/order. Current implementations
  include employment history, versioned leave accrual/carryover, performance
  and disciplinary records, source-backed manual final settlement with
  independent approvals, attendance maker-checker/concurrency protection,
  schedule/leave warnings, payroll preview eligibility diagnostics, and
  permission-gated dashboard links to existing destinations.
- All 16 rollback-contained HR SQL suites pass on isolated PostgreSQL 17.12.
  Four actual two-session checks pass: same-period payroll generation, shared
  salary advance claims, overlapping compensation versions and overlapping
  attendance requests. Local audit: 26/26 HR tables have RLS, 0 anon-executable
  `admin_hr_*` RPCs, 0 direct anon/authenticated HR table grants.
- Focused dashboard, attendance cubit and sidebar tests pass 15/15 after the
  dashboard branch context was carried into attendance. Full Admin analysis
  passes with no issues.
- The latest full Admin test run has 1,840 passes, 46 failures and 5 skips out
  of 1,891; no failure is in an HR test file. The Admin analyzer reports no
  issues in 41.6 seconds. The Admin Web release build passes in 83.2 seconds.
- All 12 live HR destinations were visually reviewed in Arabic RTL/light at
  1266×713; HR settings was additionally checked in English and dark mode. The
  final offboarding/document/settings rerun passed 23/23. Compact layouts,
  screen-reader behavior, real Storage byte transfer/signed URLs, source-filtered
  drill-through beyond attendance, broad reports/alerts, approved legal/company
  policies, and Production recovery remain open. HR remains NO-GO. Continue
  under `docs/hr/HR_RESUME.md`.

## Customer and Admin Toastification (2026-12-21)

- Added `toastification 3.2.2` and wrapped both app `MaterialApp` roots with
  `ToastificationWrapper`; contextless static APIs are available to Cubits and
  widgets.
- Migrated 275 call sites across 122 source files. Toasts follow each app's
  theme, color tokens, spacing, and RTL direction; existing actions such as
  Undo remain available.
- Set auto-close durations by severity: success 3s, info 4s, warning 5s,
  error 6s, and action 6s. Widget-test harnesses disable timers to prevent
  cross-test leaks; dedicated tests verify the production duration values.
- Focused tests passed: 127 Customer and 15 Admin. Targeted analysis of the
  app roots and shared toast helpers/tests found no issues; analysis of all
  migrated call-site files also found no issues.

## Customer payment success celebration (2026-12-21)

- Added `flutter_confetti 0.9.2` to the Customer app and scoped its controller
  to the payment-success screen. Real completed orders trigger the celebration
  for online payment and payment on delivery; demo previews and reduced-motion
  settings do not.
- The success page dismisses a toast already visible during route transition.
  Foreground order-status pushes are suppressed while that page is current.
- Targeted `flutter analyze` on the screen and push-banner manager passed with
  no issues in 126.0 seconds. Widget tests and rendered visual QA were not run.

## Customer personal-bundle image cache (2026-12-21)

- Confirmed the personal-bundle hero uses `DbImage` and the cached network
  renderer on mobile. The private Supabase Storage URL is signed again when
  bundle rows reload, changing the default URL-based cache identity.
- Added an optional `DbImage.cacheKey`, propagated it through the cached
  network implementation, and keyed private bundle images by user ID plus
  immutable Storage path. The direct browser `<img>` fallback does not use this
  key. First-time fetch latency is unchanged; repeated signed-URL changes can
  reuse the same cached object.
- No device/network before-after measurements or widget tests were run.

## Connected HRMS production audit (2026-12-22)

- Read-only project/catalog inspection confirms the connected Supabase target
  `webzzasosevzymftgszn` is Production. No employee rows or Auth user records
  were read, and no remote writes, migrations, Storage transfers or config
  changes were performed.
- Remote HR has 28/28 tables with RLS, 0 direct grants to API roles, and 116
  authenticated-only SECURITY DEFINER RPC overloads. Checked-in migration files
  do not reconcile with the 520-entry remote ledger; 19 HR RPC names used by
  the Admin client are absent remotely.
- Corrected the Admin HR document client to use the deployed private bucket,
  two-phase RPC contract and direct JSON-array list response. It preserves
  remote `ready` status and does not invent version history absent from the
  API. Read/manage controls now use `hr.operations.read/manage`; the role
-  editor localizes the remote operations and organization permissions. The
  full HR-focused Flutter batch passes 83/83. Real Auth identities, Storage
  bytes, backup recovery, compact/accessibility visual coverage and remote
  migration safety remain unverified. All 12 pages were visually inspected in
  Arabic RTL/light at 1266×713; settings was also checked in English and dark.
- A forward-only document bridge has been exercised against the existing
  isolated local HR schema, including restricted-role, upload reservation,
  size/type and out-of-order version tests. All 16 HR SQL suites pass. The
  latest full Admin run ended at 1,840 passed, 46 failed and 5 skipped out of
  1,891, with zero failed HR paths. The Admin analyzer passed in 41.6s and the
  Web release build passed in 83.2s. Exact logs are recorded in
  `docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.
- A fresh clean replay using the in-repo PostgreSQL harness stopped at
  `305_delivery_status_security_completion.sql` because
  `public.admin_delivery_set_status(uuid,text)` was absent. It was not bypassed
  or changed; later migrations did not run. See the HR acceptance report.
- Production stays NO-GO. The acceptance evidence and exact migration counts
  are maintained in `docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.
