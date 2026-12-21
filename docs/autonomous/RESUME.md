# Resume Point

**Updated:** 2026-12-21 UTC

## Active task priority: Customer account deletion

The Profile deletion action and owner-scoped recent-auth SQL migration are
prepared locally. The hosted database lacks the local lease and recent-auth
migrations, and the deployed deletion Edge Function is older than the local
lease-aware worker. Production remains unchanged because full recovery is not
verified.

## Exact next task

Review the local customer deletion flow and run focused Flutter, Edge, and SQL
checks when explicitly requested. Before any production release, verify recovery
safeguards and apply the required database migrations and matching Edge Function
as one scoped change. Then resume the Admin AI evaluation adapter backlog; do
not use production as a test target.

## Then continue

1. Audit high-risk HR backend contracts and implement policy-independent gaps.
2. Resume the existing Customer/Admin regression backlog and inspect golden
   differences before any baseline changes.
3. Keep analyzer, build and integration evidence tied to the exact observed run.
4. Update all eight `docs/autonomous/` records as work advances.

## Current task boundary

- Card preview privacy fix is implemented and its focused test passed 9/9.
- Dashboard refresh affordance is implemented; its focused test passed 30/30.
- Latest full Customer serial suite: 1,962 passed, 44 skipped, 0 failed after
  correcting stale layout and coupon-concurrency test expectations.
- Full Admin suite: 1,831 passed, 5 skipped, 0 failed. The observed delivery
  golden and shared UI golden differences were reviewed; updated baselines and
  the scroll-state harness fix are recorded in the Admin test changes.
- Root and Admin `flutter analyze --no-pub` both pass with no issues. Root
  analysis took 89.4 seconds after excluding `.tmp_flutter_sdk/**` and
  `third_party/moyasar/**`; Admin analysis took 18.0 seconds.
- All eight inventoried HR SQL contracts passed on the isolated PostgreSQL
  17.12 clone after the local payroll composition/claim, payroll preview net,
  and nested branch metadata migrations were applied. The bundle-view and
  customer-RPC privilege SQL contracts also passed on the same local clone.
  No production database was used.
- HR branch metadata and payroll preview regressions were reproduced before
  their local fixes. Payroll tests also verify an advance already held by an
  approved run is not claimed by a second open period. Two-session races remain
  untested.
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
clone; the test rolled back. No production writes were made or coupon RPC
called. Production migration remains blocked by unverified recovery.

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
