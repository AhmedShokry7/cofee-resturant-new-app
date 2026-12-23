# Resume Point

## Critical purchasing recovery

Resume from [the execution log and checklist](PURCHASE_RECOVERY.md). The authorized production deployment is blocked until a fresh backup is restored and the [release gates](PURCHASE_CONTRACT_MATRIX.md) pass. Earlier green results below predate this recovery.

**Updated:** 2026-12-22 UTC

## Customer bundle image, Settings layout and checkout retry loop (2026-12-22)

Personal bundle image cache identity now comes from the owner-scoped immutable
Storage path and is used on both Home and My Bundles. A refreshed signed URL
can reuse the same native disk-cache entry; first-load latency was not measured
on a representative phone. Settings keeps language and theme in one row at a
320 dp viewport, and its three destination cards share one measured height.
Checkout retries a failed quote automatically only on page entry or return;
cart-state error emissions now leave the explicit Retry action available
instead of starting repeated cart-sync attempts.

Verification: the focused Settings, bundle repository and Checkout page suites
passed 11/11; the Arabic Settings layout also passed at 320 dp. Scoped
`git diff --check` passed. A separate targeted `dart analyze` process produced
no result and was stopped after stalling, so analysis is not claimed for this
change. No representative-device image timing or live checkout request was
performed.

## Customer checkout spinner audit (2026-12-21)

The customer reported that the Checkout confirmation button stayed on its
spinner. `PaymentMethodBottomBar` keeps its local busy flag until every awaited
step returns. The server order RPC, rate-limit preflight, local idempotency
storage and saved-card preparation/charge/verification did not all have a
bounded wait, so a stalled response could leave the customer on Checkout.
Checkout/order requests now time out after 20 seconds; the best-effort rate
limit preflight times out after five seconds and then lets the authoritative
database RPC decide. Saved-card payment preparation, charge and verification
also have a 20-second bound. The button now says “Confirming order…” while
busy, and a timed-out order retains its idempotency key so retrying the same
cart cannot insert a duplicate.

Verification: focused Checkout and payment tests passed 75/75. The final
serial Customer suite passed 2,266, skipped 44 and failed none. The two stale
Arabic product-card references were reviewed and updated; both dedicated visual
tests pass. Toastification harnesses include the required wrapper and reset
shared managers, and the affected loyalty, order and subscription test files
pass. Full Customer analysis completed with no issues (165.6 seconds). The
route audit captured 40 static routes in Arabic and English at phone and wide
sizes with no render exceptions; 29 differ from existing goldens and 11 match.
Ten argument-based routes and three backend/map-bound routes remain outside
that capture, so broad route golden review is still open. The suite skipped 44
checks requiring database/auth test settings. No live order, card charge or
production write was used.

## Order details issue action spacing (2026-12-22)

Added a 16 dp `AppSpacing.lg` gap between the order item card and its Report an
Issue action. The focused widget test pumps the English order-details surface
and measures the rendered gap; it passes. Targeted analysis of the details
view and test reports no issues.

## Active task priority: Admin AI Assistant operational execution

Continue the Admin AI Assistant from Phase 3.3. Client conversation traces are
diagnostic only; they remain distinct from server-owned agent task runs and
business execution receipts. The existing confirmation-gated write lifecycle
still checks owner, session, permission, branch, preview consumption and
expiry, then completes only after a verified database receipt.

The local migrations `20261222030000_admin_ai_agent_task_checkpoints.sql`,
`20261222060000_admin_ai_agent_task_run_cancellation.sql`, and
`20261222070000_admin_ai_agent_read_plan_resume.sql`,
`20261222080000_admin_ai_agent_execution_leases.sql`, and
`20261222090000_admin_ai_execution_cancel_confirmation_fence.sql` add
service-role-only
multi-step plan/step checkpoints, owner-scoped cancellation, and explicit
read-only plan resume, fenced worker leases, and cancellation/confirmation
serialization. The Edge Agent
persists tool names, dependency keys, states, safe failure codes and result
hashes; it does not store model arguments or business result payloads. The
database prevents a dependent step from starting before its prerequisites
complete, blocks replay of completed steps and write previews, and links a
confirmation-gated step to the existing action task. The receipt trigger marks
that step complete only after the existing receipt path verifies saved
business state. The conversation workspace displays these rows separately
from client traces; the AI Control Center reports their counts separately.

The Workspace can resume an interrupted, fully checkpointed read-only plan
from its original saved user turn. The server verifies owner, conversation,
message ordinal/hash, current plan metadata and step state, then the same
registry re-runs its reads to rebuild context. Read attempts retain only
bounded states and result hashes. Resume fails closed if the saved prompt no
longer matches, the plan includes a write preview, tool/dependency metadata
changes, or a step is still active. Writes continue through the existing
confirmation and receipt recovery lifecycle.

Conversation restore now requests one automatic resume when the server-listed
run is at least 120 seconds stale and every incomplete checkpoint is
read-only. The client uses server `updated_at` only to select a candidate; the
lease claim, saved-turn hash, staff identity and current permissions remain
authoritative. A fresh or active lease is rejected by the database, and any
plan containing a write preview is excluded. This recovers interrupted reads
when the staff member returns to the workspace; it is not a scheduled worker
that continues after the Edge process exits.

Cancellation revokes unconsumed linked write previews, closes planned/failed
work and stale steps older than five minutes. It refuses to claim cancellation
while a tool step is recently active or a consumed preview needs receipt
recovery. The run records the requesting staff ID, time and bounded reason.
The Workspace exposes this action and the Control Center counts cancelled runs.

Migrations `20261222080000_admin_ai_agent_execution_leases.sql` and
`20261222090000_admin_ai_execution_cancel_confirmation_fence.sql` add
server-owned 90-second leases, a 25-second Edge heartbeat, monotonic fencing
generations, five total lease claims including the initial claim, three starts per read step, and
best-effort lease release. Tokens are stored only as hashes. Recovery remains
explicit and read-only; writes never resume through the Agent worker. The
action-task cancellation RPC now locks the source preview before checking its
consumed state. Missing preview state fails closed for receipt recovery. This
fix was required after a real two-session local test reproduced cancellation
winning incorrectly against a consumed banner preview.

Local evidence: the exact Deno workflow suite passes 218 tests and its full
listed type check passes. The current 10-file Admin assistant/AI knowledge
Flutter set passes 114 tests; post-change analysis of the task Cubit and panel
test reports no issues in 7.5 seconds. Loopback PostgreSQL
17.12 rollback-only contracts pass for plan idempotency, dependencies, safe
retry, bounded total lease claims, stale-generation rejection, cancellation
fencing, receipts, owner isolation and recovery. The real multi-session
PowerShell contract at
`supabase/tests/admin_ai_agent_execution_concurrency_test.ps1` passes both
confirmation-first and cancellation-first races and proves a competing worker
cannot replace the active lease. It verifies that fixtures are cleaned up.
The full Admin analyzer on the current source found no issues in 47.0 seconds,
and the current Admin web build succeeded in 116.9 seconds with the Wasm dry
run succeeding. The full Admin test run
before the recovery change ended at 1,837 passed, 46 failed and 5 skipped;
the 114-test focused suite passed after the change. Production remains
unchanged. Durable background dispatch after the Edge process exits, full-suite
failures, genuine Auth, hosted UI-to-DB execution, provider route/cost
verification, and verified production recovery remain open; do not claim
production readiness.

## HRMS continuation

The HRMS implementation remains Production **NO-GO**. The exact 12 destination
IDs/order are preserved. Latest local evidence: all 16 HR SQL suites and the
83-test HR-focused Flutter batch passed; four two-session payroll, advance,
compensation and attendance cases passed. The complete Admin run ended at
1,840 passed, 46 failed and 5 skipped out of 1,891, with zero failing HR test
paths. Full Admin analysis found no issues in 41.6s; the release Web build
passed in 83.2s and its Wasm dry run succeeded.

All 12 live HR destinations were then visually reviewed in Arabic RTL/light at
1266×713. HR settings was additionally checked in English and dark mode without
activating write controls. A focused rerun of offboarding, document repository /
panel and settings tests passed 23/23. Compact layouts, screen-reader behavior,
and exhaustive page × language × theme coverage remain unverified.

The forward-only document bridge was applied transactionally and replayed on
the isolated PostgreSQL 17.12 clone. Its synthetic restricted-role contract
checks upload reservation, size/type matching, out-of-order version completion,
cross-branch and cashier denial, and private Storage reads. The PowerShell
concurrency test launcher was repaired for Windows argument quoting and all
four cases then passed. The bridge has not been applied remotely or verified
against a remote-shaped database fixture.

Read-only inspection confirms the connected target is Production Supabase
project `webzzasosevzymftgszn`, with a 520-row migration ledger and divergence
from checked-in HR migrations. Remote HR has 28/28 tables with RLS, no direct
table grants, and 116 authenticated-only RPC overloads. Nineteen repository RPC
names remain absent remotely. The live private bucket and RPC contracts were
inspected, but real Auth sessions, Storage HTTP transfers and signed URLs were
not exercised. A clean migration replay stopped at historical migration 305
because `public.admin_delivery_set_status(uuid,text)` was missing; no migration
was bypassed. Backup/recovery and explicit Production approval remain blocking.
The clean replay covered an earlier 562-file snapshot and has not been repeated
against the current 565-file migration directory.
See `docs/hr/HR_RESUME.md` and `docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.

## Prior Admin AI work carried forward

- Reproduced and fixed task-trace loss in the staff conversation save RPC. The
  new forward migration preserves only bounded, allowlisted task metadata; its
  rollback-only SQL contract passes on the loopback PostgreSQL 17.12 clone.
- Added a bilingual task inspector and coalesced concurrent history restores.
  The Admin assistant panel suite passes 34 tests; targeted analyzer is clean.
- Continue durable lifecycle work for the remaining multi-step read/planning
  checkpoints, retention/reconnection, and interactive result recovery. Keep
  task traces labeled as client-reported and keep approval recovery fail-closed.
- Reconcile complete local migration/test coverage and prepare safe real
  integration scenarios. Do not call production ready until authenticated
  Supabase, provider/cost gates, and UI-to-database E2E are observed.

## Prior repository verification notes (not Admin AI acceptance)

- Card preview privacy fix is implemented and its focused test passed 9/9.
- Dashboard refresh affordance is implemented; its focused test passed 30/30.
- Latest full Customer serial suite: 1,921 passed, 44 skipped, 0 failed after
  correcting stale layout, coupon-concurrency, and profile-save test expectations.
- Full Admin suite before the latest HR continuation: 1,831 passed, 5 skipped, 0 failed. The observed delivery
  golden and shared UI golden differences were reviewed; updated baselines and
  the scroll-state harness fix are recorded in the Admin test changes.
- Root and Admin `flutter analyze --no-pub` both pass with no issues. Root
  analysis took 89.4 seconds after excluding `.tmp_flutter_sdk/**` and
  `third_party/moyasar/**`; Admin analysis took 18.0 seconds.
- The current isolated HR verification is 16/16 SQL suites plus 4/4 two-session
  payroll/advance/compensation/attendance cases. Local HR RLS is enabled on
  26/26 tables, with 0 anon-executable Admin HR wrappers. The bundle-view and
  customer-RPC privilege SQL contracts also passed on the same clone. No
  Production database was used for workflow tests.
- HR branch metadata, payroll preview, period eligibility and duplicate advance
  defects were reproduced before local fixes. The new private employee-file
  document flow and scoped payroll CSV export stay within the current 12 pages.
- The current final Admin run executed 1,891 tests: 1,840 passed, 46 failed,
  and 5 skipped, with 0 failing HR paths. Admin analysis has no issues (41.6s)
  and Admin Web release build passed in 83.2s. See the HR continuation above
  for the exact log and blockers.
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
clone; the test rolled back. The latest rerun also passed on isolated
PostgreSQL 17.12 after adding the clone's missing local prerequisite
`20261215120000_customer_contact_phone_signup.sql`; the regression fixtures
were absent after rollback. Rechecking after the latest screenshot found the
same alias in the production function, the migration absent from the production
ledger, and seven matching PostgreSQL errors in the prior 24 hours (latest
2026-12-21 17:07:20 UTC). After the user explicitly instructed us to bypass
the recovery-evidence gate once, `fix_coupon_checkout_quote` was applied to
production and recorded as ledger version `20261221191235`. Read-only
verification confirmed the live function now uses `v_discount` in both
post-SELECT checks. No live customer checkout was run after the migration.

## Customer Checkout route re-entry retry (2026-12-21)

The user reported that leaving Checkout after a coupon/quote failure and
returning showed the old price-refresh error. Checkout uses an app-scoped
`CheckoutCubit`, which retained the failed quote signature and suppressed the
same request. `CheckoutPageBody` now observes `didPopNext` and retries the quote
on return, forcing a retry while `quoteError` is present. A route-cover/re-entry
widget regression test verifies this behavior. The focused Customer regression
run passed 71 tests. The full serial Customer run passed 1,921 tests, skipped
44, and failed 0. Customer library and touched-test analysis passed in 62.3s.
The hosted quote SQL defect remains separate and unapplied pending verified
recovery safeguards.

## Windows Debug build check (2026-12-21)

`flutter build windows --debug` completed successfully in 123.3s and produced
`build/windows/x64/runner/Debug/new_cofee.exe`. NuGet was absent from PATH, but
Flutter continued with its download/cache fallback. The build emitted missing
PDB linker warnings from Firebase native libraries; no build errors occurred.
The user's `CMP0175` notice comes from `webview_windows`' plugin CMake file and
is a development warning, not a project CMake failure.

## Customer scheduled pickup follow-up (2026-12-21)

Read-only production checks confirm Bathan is active in Asia/Riyadh and has six
enabled weekly pickup windows. Checkout's RPC logs show `column reference
"slot_start" is ambiguous`, which the previous client state mapped to “no
pickup days.” A forward migration uses a local `v_slot_start` for capacity
lookups; Checkout now shows a localized retry state when loading days fails.
Targeted Checkout and localization analysis passed. The later focused Checkout
regression run included pickup Cubit and repository coverage; no production
writes were made.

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
`catalog.recommendations` strips. Latest read-only checks show Bathan has one
completed paid order in the last 30 days and `public.get_featured` returns Box
French Toast. Abo Sbela has no completed sales in that window and returns no
featured row. Paid orders in `pending` status do not count yet. The app-scoped
HomeCubit cached featured rows for five minutes and checkout did not refresh it
when navigating back to Main; non-demo payment success now forces a Home reload.
The focused payment-success widget suite passed. No production data was written.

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
saved separately and the old phone remains. Targeted Flutter analysis passed.
The full Customer suite later passed after updating the phone-disabled test to
verify the name saves separately while the old unverified phone stays
unchanged. The screenshot alone did not expose the provider's underlying error
code.

## Customer payment and address empty states (2026-12-21)

The Addresses page already matches the supplied empty-state reference with a
centered location message and bottom Enter Your Location action. Saved Cards now uses a
leading plus on Add New Card; if a card read fails with no retained cards, it
shows retry only instead of inviting a potentially duplicate card add. Existing
uncertain-card-save reconciliation remains intact. Flutter analysis passed on
both pages; no tests were run.

## Customer and Admin Toastification (2026-12-21)

Added `toastification 3.2.2` to both Flutter apps and placed each `MaterialApp`
inside `ToastificationWrapper`, so the shared toast APIs can be called without
a `BuildContext`. Migrated 275 notification call sites across 122 customer and
Admin source files, keeping actions such as cart Undo attached to the toast.
Success, info, warning, error, and action toasts close after 3, 4, 5, 6, and 6
seconds. Tests assert those durations and suppress timers only in widget-test
harnesses. Focused suites passed: 127 customer tests and 15 Admin tests.
Targeted analysis of both app roots, toast helpers, and toast tests reported no
issues. Analysis of every migrated call-site file also reported no issues.

## Customer payment success celebration (2026-12-21)

The Customer payment-success page now launches an in-page `flutter_confetti`
celebration after a real order is created, for online payment and payment on
delivery. It respects reduced-motion settings and stays scoped to the page.
The page clears a toast that arrived during navigation, and foreground order
status pushes are suppressed while it is visible so they do not cover the
celebration. Targeted Flutter analysis passed for the success page and push
banner manager. Widget tests and rendered visual QA were not run.

## Customer personal-bundle image cache (2026-12-21)

The `My Bundles` card already uses `DbImage` and the cached network renderer on
mobile. Its private Storage image URL is newly signed when bundle data reloads,
so the query token changes and the default URL-based cache identity misses.
`DbImage` now accepts an optional cache key, and personal bundle images use a
user-scoped key based on the immutable Storage path. This targets repeated
loads; the initial image fetch still needs network access. No before/after
device measurement or widget tests were run.
