# Resume Point

**Updated:** 2026-12-21 UTC

## Active task priority: Enterprise HRMS completion

The user resumed the 32-requirement Enterprise HRMS directive and requires
implementation to continue until independently executable work is exhausted.
Preserve the exact 12 HR destination IDs/order. Use the isolated PostgreSQL
17.12 clone only; do not apply anything to production. Recent work added
effective-date payroll corrections/concurrency, versioned proration rules,
private employee documents inside the staff-file dialog, and payroll statement
CSV export.

## Exact next task

Collect the current Admin Web build result and update the HR acceptance report
with the final per-destination table. Continue implementation of the next
independent HR gaps: effective-dated employment/contract history, configurable
leave accrual/carryover/holiday behavior, performance/disciplinary records, and
final settlement policy workflow. Do not use production or wait for another
phase prompt.

## Then continue

1. Keep implementing and verifying HR requirements inside existing
   destinations; use approved/versioned company rules and do not seed legal
   formulas.
2. After HR work, resume the existing Customer/Admin regression backlog and inspect golden
   differences before any baseline changes.
3. Keep analyzer, build and integration evidence tied to the exact observed run.
4. Update all eight `docs/autonomous/` records as work advances.

## Current task boundary

- Card preview privacy fix is implemented and its focused test passed 9/9.
- Dashboard refresh affordance is implemented; its focused test passed 30/30.
- Latest full Customer serial suite: 1,962 passed, 44 skipped, 0 failed after
  correcting stale layout and coupon-concurrency test expectations.
- Full Admin suite before the latest HR continuation: 1,831 passed, 5 skipped, 0 failed. The observed delivery
  golden and shared UI golden differences were reviewed; updated baselines and
  the scroll-state harness fix are recorded in the Admin test changes.
- Root and Admin `flutter analyze --no-pub` both pass with no issues. Root
  analysis took 89.4 seconds after excluding `.tmp_flutter_sdk/**` and
  `third_party/moyasar/**`; Admin analysis took 18.0 seconds.
- All nine HR SQL contracts now pass on the isolated PostgreSQL 17.12 clone;
  two-session payroll generation, cross-period advance claiming and
  compensation effective-date checks pass. HR table RLS count is 20/20; local
  admin HR RPC audit shows 0 anon-executable wrappers. The bundle-view and
  customer-RPC privilege SQL contracts also passed on the same clone. No
  production database was used.
- HR branch metadata, payroll preview, period eligibility and duplicate advance
  defects were reproduced before local fixes. The new private employee-file
  document flow and scoped payroll CSV export stay within the current 12 pages.
- Latest full Admin JSON test run: 2,118 passed, 0 skipped, 0 failed (199.6s).
  Latest Admin analysis: no issues (9.0s). Admin Web build after these HR
  changes is currently running.
- The read-only security-definer review confirmed three anonymous-executable
  customer RPC defects. Their local revoke migration and privilege contract
  pass, but the hosted ACLs remain unchanged pending verified recovery.
- The full Customer serial suite exited 0; its JSON log is in ignored `.tmp/`.
- Remote Supabase checks were read-only. No migration or Edge Function was
  deployed, and no AI provider, payment, or notification request was sent.
- Preserve the user's existing uncommitted files and worktree state.
- Customer UI work grouped the Settings page, moved language/theme controls to
  the top, removed the header subtitle, equalized card gaps, and reduced both
  Home banner gaps to 8 dp. The preference-to-shortcut gap is now 12 dp. The app
  was visually inspected on emulator, but the latest Settings refinements were
  not re-rendered. The Profile editor redesign was later reverted at the user's
  request; the prior form layout and account actions are restored. The visual
  inspection and focused analysis below describe the now-reverted version and
  do not verify the restored layout. The restored Profile editor is covered by
  the full passing Customer suite, while Arabic/dark and enlarged-text visual
  checks remain unverified. The earlier
  `flutter run` invocation still had the Gradle APK metadata packaging failure.

## Customer saved-card follow-up (2026-12-21)

The Add Card flow no longer waits indefinitely on `moyasar-save-card`: each
request is bounded to 15 seconds and the verification loop to five minutes.
Timeouts keep the pending token and show a localized instruction to reopen
saved cards before retrying. Returning from the saved-card page or Checkout
reloads the list and retries reconciliation. Targeted analysis of six touched
Dart files passed with no issues in 35.5 seconds. No card or live payment was
used. The isolated HR payroll SQL task now passes; continue the HR backend and
permission audit in `docs/hr/HR_RESUME.md`, and never use production as a test
target.

## Customer coupon follow-up (2026-12-21)

The Checkout coupon flow now blocks duplicate submissions, displays a localized
checking state, times out stalled cart/validation calls, and reports an
ambiguous cart/branch/server failure as a verification problem instead of
calling the code invalid. Checkout initializes its branch from `BranchCubit`.
Read-only production inspection found `WELCOME` active, percentage-based, and
unexpired. Aggregated PostgreSQL logs show the quote RPC failed with SQLSTATE
42P01, `missing FROM-clause entry for table "v"`, when applying a coupon. The
legacy quote function referenced the SELECT alias after its scope ended. The
forward migration uses the PL/pgSQL `v_discount` variable in both checks. Its
regression failed before the fix and passed after it on an isolated local
clone; the test rolled back. Rechecking after the latest screenshot found the
same alias in the production function, the migration absent from the production
ledger, and four matching PostgreSQL errors (latest 2026-12-21 13:57:25 UTC).
No production writes were made. Production migration remains blocked by
unverified recovery; the app correctly blocks payment while its authoritative
quote is unavailable.

## Customer scheduled pickup follow-up (2026-12-21)

Read-only production checks confirm Bathan is active in Asia/Riyadh and has six
enabled weekly pickup windows. Checkout's RPC logs show `column reference
"slot_start" is ambiguous`, which the previous client state mapped to “no
pickup days.” A forward migration uses a local `v_slot_start` for capacity
lookups; Checkout now shows a localized retry state when loading days fails.
Targeted Checkout analysis and localization analysis passed. No tests or
production writes were run.

## Customer Profile editor rollback (2026-12-21)

At the user's request, restored `EditProfileForm` and `AccountDeletionTile` to
their committed versions, removing the added avatar summary, grouped card form,
and destructive action treatment. Kept the separate Settings screen work.
The restored page has not been re-rendered or analyzed in this pass.

## Settings logout spacing (2026-12-21)

Reduced the gap above the Log Out button from 24 dp to 16 dp and the trailing
ListView padding from 32 dp to 24 dp, using existing spacing tokens. The layout
was not re-rendered; no tests were run.

## Customer Categories load failure (2026-12-21)

Read-only production logs showed category requests returning 200 while product
requests used by the Categories page returned 400 with `column
products.archived_at does not exist`. The live `public.products` view omits that
column even though the underlying `catalog.products` table has it; customer
RLS already excludes archived rows. The client repository now omits that
column and its filters from product list/detail reads. Targeted Flutter
analysis passed; no tests or production changes were made.

Favorites uses the same product projection before it can turn on a newly tapped
heart. Recent logs contain ten matching product-query failures, but no favorite
insert; `customer_favorites` reads returned 200. The shared projection fix
therefore also fixes the pre-save lookup used by `FavoritesCubit`.

## Home product strips (2026-12-21)

The published home design still has visible `catalog.featured` and
`catalog.recommendations` strips. Read-only production checks show
`public.get_featured` returns zero rows for both active branches; the catalogue
has 75 active products, none manually featured, and the 30-day best-seller RPC
also returns zero rows per branch. The featured request itself returns HTTP
200, and the widget intentionally hides an empty strip. Recommendations share
the `public.products` query fixed above. No product content was written.

## Customer account deletion (2026-12-21)

The Profile editor now prepares immediate account deletion after verified OTP:
the customer creates or reuses their own request, invokes the authenticated
`process-account-deletion` Edge Function, and signs out locally after success.
Local SQL extends the lease claim RPC for a request owner with recent Auth proof;
the existing admin processing path remains. The production project is missing
the local lease and recent-auth migrations, and still runs an older Edge
Function. Do not deploy the customer flow until recovery safeguards are
verified. No production writes were made. Tests and builds were not run.

## Customer Profile save failure (2026-12-21)

Read-only production checks confirm the sample account has a contact phone in
`identity.profiles.contact_phone`, but no verified Supabase Auth phone. Profile
update privileges and the owner update policy are present. `AccountDetailsCubit`
previously compared the form to only the verified Auth phone, so the saved
contact phone looked like a new identity phone and triggered SMS verification;
all errors were shown as “Profile update failed.” The local fix now compares
against the contact phone when there is no verified phone, and refuses a real
phone change with a specific message when phone OTP is disabled; the name is
saved separately and the old phone remains. Targeted
Flutter analysis passed; tests were not run. The screenshot alone did not expose
the provider's underlying error code.

## Customer payment and address empty states (2026-12-21)

The Addresses page already matches the supplied empty-state reference with a
centered location message and bottom Enter Your Location action. Saved Cards now uses a
leading plus on Add New Card; if a card read fails with no retained cards, it
shows retry only instead of inviting a potentially duplicate card add. Existing
uncertain-card-save reconciliation remains intact. Flutter analysis passed on
both pages; no tests were run.
