# Decision Log

## 2026-12-22 — scoped Admin AI Production authorization

- The owner explicitly authorized direct migrations and Edge Function
  deployments for the Admin AI Assistant on Supabase project
  `webzzasosevzymftgszn` and explicitly waived backup/restore verification for
  this scope. The waiver does not authorize destructive changes or unrelated
  customer, HR, payment, or business-data writes.
- Applied nine additive Admin AI migrations and deployed `ai-assistant` v63,
  `admin-ai-agent` v41, and `admin-ai-learning-worker` v2. Read-only production
  verification found 0 learning utterances and 0 generation jobs. No
  authenticated session was available, so no production learning job was
  started.
- Preserve zero-cost provider routing; do not invoke paid providers or change
  billing without explicit authorization. Do not treat local/fake tests,
  client-reported traces, or candidate rows as verified learning or server
  execution evidence.
- Recovery remains unverified, but it is not a blocker for this explicitly
  authorized scope. Continue to avoid unrelated Production mutations.

## 2026-12-22 — customer checkout evidence reassessment

- Supersede earlier notes attributing current coupon quote HTTP 404s to
  SQLSTATE `42P01` and `v.discount`: the latest read-only deployed function
  body uses `v_discount`, and project history records the prior fix as
  `20261221191235`. The seven current 404s remain unattributed without their
  exact database error and request arguments.
- Keep the confirmed coupon-line defect separate: the remote `STABLE`
  `coupon_line_breakdown` calls a cart-writing RPC, matching observed
  SQLSTATE `25006` / HTTP 405. Add a read-only, snapshot-matched implementation
  and verify its line allocation does not mutate cart revision.
- Keep pickup scheduling separate from coupon handling: an ambiguous
  `slot_start` in `available_pickup_slots` reproduces SQLSTATE `42702`; qualify
  the capacity lookup through local `v_slot_start` and retain a rollback-only
  regression.
- Do not deploy local pickup, coupon-breakdown, bundle-view, or RPC-grant
  migrations to the authorized Production project until recovery evidence is
  verified. User preference to proceed faster does not supply the repository's
  required backup/restore proof.

## 2026-12-21

- Preserved the pre-existing dirty worktree and untracked files; no reset,
  checkout, or cleanup command was used.
- Restored `CardPreviewData` to derive a masked number without retaining the
  complete PAN; only show the last four after supported length and Luhn checks.
  Add Card keeps last-four reveal disabled. This reduces duplicate exposure in
  the animated card preview while preserving the input field behavior.
- Restored the Admin dashboard refresh affordance through the shared
  `AdminRefreshAction`; `onRefresh` continues to power error retry as well.
- Did not make hosted DDL or deploy functions. The target is production and the
  prior recovery report says a full restore has not been proven; local fixes
  must be tested in an isolated database before any remote change.
- Treat the current full-test failures as unclassified until fresh runs and
  product requirements determine whether implementation or tests are stale.
- Updated stale Customer auth/category test contracts from current source/docs:
  disabled phone sign-in, pinned `AuthTopActions`, descending category order,
  and cache key v3. Focused test run passed 29/29.
- Full Customer suite completed with 1,891 passed, 44 skipped, and 24 failed.
  Failure categories are queued for focused reproduction; none are dismissed as
  unrelated.
- Refined Customer Settings with the app's shared CardTheme and spacing/type
  tokens, kept its existing destinations, and placed language/theme controls
  above grouped account links. Replaced the repeated calendar icon for
  subscriptions with the existing repeat glyph.
- Set both adjacent Home banner gaps to `AppSpacing.sm` (8 dp), preserving the
  larger spacing between ordinary sections.
- Removed the extra Settings header subtitle at the customer's request and
  centralized the horizontal gap shared by the two preference cards and three
  shortcut cards. Reduced the vertical gap between those rows to 12 dp.
- Emulator screenshots confirmed the prior settings layout and the banner gap
  in English/light mode. The final small header/icon refinement was not
  re-rendered; the Gradle APK metadata packaging step failed, and UI tests were
  not run.
- Revalidated checkout quotes immediately before order placement so a quote
  revision changed in another session is detected before creating the order.
- Corrected the Customer bundle repository test double to the localized RPC
  contract; verified native design fallback behavior; and injected preorder and
  first-launch-permission seams so tests do not depend on live RPC/OS prompts.
- Fixed root test assumptions for locale-aware marquee gestures, masked card
  preview data, registered preview routes, and loyalty card geometry. Updated
  four loyalty snapshots to include the current tier rail; targeted tests
  passed.
- Renamed `289_category_upload_order.sql` to
  `20261217200058_289_category_upload_order.sql` after read-only confirmation
  that the hosted ledger already uses that exact version and migration name.
- Full Customer suite remains red (1,899 passed, 44 skipped, 16 failed); the
  focused serial run passed 154 tests across 17 files. Full Admin suite remains
  red (1,814 passed, 5 skipped, 16 failed). A delivery mobile English golden
  showed a 21% pixel difference; generated images were preserved for review.
- Restored refresh affordances on delivery and nine HR pages. Root and Admin
  analyzers pass with no issues after excluding local SDK and vendored Moyasar
  sources from root analysis.
- A full serial Customer suite run passed 1,911 tests, skipped 44, and failed 3.
  The three failures were old static source expectations for the injected
  first-launch permission requester and the current phone signup entry route.
  Updated those assertions; the two files then passed 11/11. A full suite run
  after those test-only corrections is pending.
- Refined the Customer Profile editor around its existing account flow: added a
  profile summary/avatar, grouped personal and contact fields in the shared
  card surface, retained the locked email and phone verification rules, and
  gave password/deletion actions clearer hierarchy. Focused analysis of the
  four touched Dart files passed with no issues; the debug APK built and
  installed successfully, and the screen was visually inspected in
  English/light, Arabic RTL/light, and English/dark. Arabic/dark, enlarged text,
  and tests were not run for this visual change.

## HRMS work started 2026-12-21

- Recorded the exact pre-change HR navigation baseline as 12 ordered
  destination IDs. Staff and roles count because they are placed in the HR
  navigation section. Added an exact-ID regression in
  `app/admin_app/test/admin_sidebar_test.dart`; all 8 sidebar tests passed.
- Focused HR and staff tests passed 59/59 across 16 files. Existing changes in
  the HR attendance page were preserved.
- Audited the latest payroll generator and found that a deduction candidate
  was added to totals before fit validation and then counted a second time in
  the limit expression; approved additions also missed statement gross/net.
  Prepared forward-only migration
  `20261221101500_fix_hr_payroll_adjustment_claims.sql` and a rollback-
  contained regression. Exact source comparison shows the function differs from
  migration 242 only in addition totals, statement gross/net and the adjustment
  claim loop.
- No production SQL was applied. The SQL regression is not run because the
  current environment lacks Supabase CLI, Docker and `psql`.
- Created 14 HRMS audit, inventory, architecture, policy, permission, database,
  payroll, compliance, test, user and acceptance documents under `docs/hr/`.
- Admin `flutter analyze --no-pub` completed with no issues in 23.4 seconds;
  `flutter build web --no-pub` completed successfully in 110.6 seconds. Mobile
  and desktop builds were not run. The SQL regression remains unrun because
  Supabase CLI, Docker and `psql` are unavailable; production remains untouched.

## Saved-card verification waits (2026-12-21)

- Bound each `moyasar-save-card` request to 15 seconds and the complete
  post-3DS verification polling window to five minutes. A transport timeout
  ends polling rather than spawning overlapping requests.
- Keep the secure pending token after an uncertain result so a later saved-card
  list load can reconcile it. Show a localized message directing the customer
  to reopen saved cards before trying again, which helps avoid duplicate token
  requests when the first save may have completed late.
- Returning from Add Card through either the saved-card page or Checkout now
  reloads saved cards after an unsuccessful/uncertain outcome. A successful
  result skips the extra read because the Cubit already reconciles it.
- No payment request, production Supabase operation, or Edge Function deploy
  was performed.

## Final local verification updates (2026-12-21)

- Admin full suite passed: 1,831 passed, 5 skipped, 0 failed. Reviewed the
  delivery mobile and shared-component golden updates and fixed the delivery
  test harness scroll state with a distinct MaterialApp key.
- Root and Admin analyzers passed with no issues in 89.4 and 18.0 seconds,
  respectively; root analysis excludes the local SDK and vendored Moyasar.
- Located PostgreSQL 17.12 and psql under the ignored `.tmp` toolchain, cloned
  the clean local replay cluster to a new isolated HR test directory, applied
  the payroll correction there, and ran
  `supabase/tests/hr_payroll_workflow_test.sql`. The report reached
  `reached the end: no assertion failed`, including `adjustment_claim_guard =
  true`; the test transaction rolled back. Production was not used.
- The final full Customer serial suite passed 1,962 tests, skipped 44 and failed
  0. The widget tests now scroll to profile actions below the viewport, locate
  the skip action by its material button, and verify the current coupon
  single-flight guard instead of expecting two overlapping requests.

## Customer coupon follow-up (2026-12-21)

- Read-only production inspection found `WELCOME` active and eligible for
  all-items carts, but did not retrieve the exact customer's RPC response.
- Replaced the coupon failure fallback that labeled every unsuccessful check as
  “Invalid coupon code” with a verification error for ambiguous failures. Kept
  actual server rejection messages distinct and localized.
- Added a single-flight loading state, a visible progress indicator, timeouts
  around cart synchronization and validation, and a captured branch ID. An
  inconsistent server response saying `applied` with zero discount is treated
  as a server check failure rather than a code rejection.
- Targeted `flutter analyze --no-pub` on seven touched Dart files passed with no
  issues in 42.3 seconds. Tests, live coupon validation, and production writes
  were not performed.

## Customer Profile editor rollback (2026-12-21)

- The user said the redesigned “Your Profile” page looked bad and requested the
  prior page back. Restored only `EditProfileForm` and `AccountDeletionTile` to
  their committed versions, removing the avatar summary and grouped form
  redesign. Kept the separately requested Settings redesign and its shared
  `ProfileMenuTile` changes.
- Removed the three localization strings used only by the reverted form. The
  restored page was not re-rendered or analyzed in this pass.

## Security and HR local SQL follow-up (2026-12-21)

- Rechecked the three customer RPC ACL defects from the read-only security
  review. Applied the existing bundle-view and customer-RPC revoke migrations
  only to the loopback PostgreSQL 17.12 clone. Their privilege contracts passed;
  production was not contacted for mutation.
- Reproduced the payroll preview omission: an approved 200 addition made the
  correct preview net 1700, while the old preview returned 1500. Applied
  `20261221140000_hr_payroll_preview_additions_net.sql` on the clone and reran
  the rollback-only workflow successfully.
- Reproduced nested branch metadata disclosure for an employee assigned to
  branches 1 and 2. Applied `20261221150000_hr_employee_branch_metadata_scope.sql`
  on the clone; branch 2 directory and employee-file responses no longer expose
  branch 1 names/roles, while the employee self file retains both affiliations.
- Applied `20261221133620_hr_payroll_claim_concurrency.sql` on the clone and
  verified the serial guard prevents an unsettled advance already held by an
  approved run from entering a second open run. This is not two-session race
  evidence.
- All eight inventoried HR SQL contracts passed with rollback-contained
  fixtures after the forward corrections. No production migration, deployment,
  provider request, payment, or notification occurred.

## Settings logout spacing (2026-12-21)

- Reduced the gap before the Log Out button from `AppSpacing.xl` (24 dp) to
  `AppSpacing.lg` (16 dp), and the list's trailing padding from `AppSpacing.xxl`
  (32 dp) to `AppSpacing.xl` (24 dp). No other Settings spacing changed. No
  tests or visual render were run for this adjustment.

## Checkout coupon quote failure (2026-12-21)

- The screenshot showed `Coupon applied` followed by a checkout quote retry
  error. Read-only production logs match this flow: the versioned
  `/rpc/quote_checkout` returned HTTP 404 while PostgreSQL recorded SQLSTATE
  `42P01`, `missing FROM-clause entry for table "v"`, inside
  `public.quote_checkout_legacy` at the coupon branch. This is a backend SQL
  error after validation, not an invalid coupon response.
- In `quote_checkout_legacy`, the SELECT stores the validated discount in
  `v_discount`, but two later expressions referenced query alias `v` outside
  that SELECT scope. Prepared forward migration
  `20261221133000_fix_coupon_checkout_quote.sql` replaces both with
  `v_discount` and preserves the existing function signature and grants.
- Added `supabase/tests/checkout_coupon_quote_test.sql`. It reproduced the
  error before the fix and passed after it on a separate local PostgreSQL 17.12
  clone; the regression transaction rolled back. No production mutation was
  performed. Do not apply the migration until full recovery is verified under
  the repository's production safeguards.

## Fresh Customer and Admin web builds (2026-12-21)

- `flutter build web --no-pub` passed in the Customer root in 141.5 seconds.
- `flutter build web --no-pub` passed in `app/admin_app` in 160.5 seconds.
- Android, iOS and desktop builds were not run. These web builds do not verify
  hosted Supabase, payment, notification or provider integrations.
