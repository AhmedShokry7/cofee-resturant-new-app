# Task Backlog

Purchasing P0 work takes priority. Follow [the recovery checklist](PURCHASE_RECOVERY.md).

## P0 — Security and data integrity

- [x] Prepare the forward-only local migration making `public.bundles` a
  `security_invoker` view and restricting anon to SELECT; its SQL contract and
  prior isolated PostgreSQL pass already exist. The hosted migration is absent.
- [ ] Verify restore/recovery and migration provenance, then evaluate the
  already-prepared view fix for a separately scoped hosted application.
- [ ] Finish review of the 11 anonymous SECURITY DEFINER function advisories
  against intended public contracts; verify each return shape and permission
  boundary. Three confirmed defects are customer-memory recall, customer-memory
  write, and aggregate coupon availability; their local revoke migration and
  privilege contract passed, but hosted ACLs remain exposed.
- [ ] Reconcile RLS, storage, RPC grants, Edge authentication and branch/customer
  isolation using current evidence.

## P1 — Release blockers

- [x] Reproduce and resolve the Admin suite failures. Full run passed 1,831
  tests, skipped 5, and failed 0. Reviewed delivery/shared golden changes and
  fixed the delivery golden scroll-state leak with a distinct harness key.
- [x] Rerun the full Customer suite serially after the final test fixes. The
  latest run passed 1,921, skipped 44 and failed 0. Profile-form tests now scroll
  to actions below the fold, the shared auth skip target is located through its
  Material button, and coupon tests match the in-flight duplicate guard.
  Checkout quote refresh, bundle RPC contracts, screen audit handling, image
  fallback, locale direction, preview registration, loyalty snapshots and
  splash isolation have focused coverage.
- [x] Customer library and touched Customer test files analyze with no issues
  in 62.3s. A later root-wide analyzer invocation reported one duplicate import
  in the Admin payroll page, outside the Customer scope.
- [x] Re-run the full Customer suite after the Toastification test harness
  fixes and reviewed Arabic product-card goldens. The final serial run passed
  2,266, skipped 44 and failed none. Full Customer analysis found no issues.
  The 40-route capture had no render exceptions, with 29 golden differences;
  keep the broader route baselines open for review instead of updating them in
  bulk.
- [x] Implement a separately gated AI evaluation route using a second
  short-lived synthetic non-staff Auth JWT for scoped RPCs while retaining
  operator authorization; 214 selected Deno tests and Edge type checking pass.
  Actual scoped SQL RPCs also pass a local PostgreSQL 17.12 contract under
  simulated request claims for branch/capability, customer/admin, expiry,
  disabled-identity, and cleanup cases. Genuine GoTrue sessions, hosted Edge
  calls, and provider acceptance remain blocked.
- [ ] Prepare a repeatable Auth provisioning and cleanup runner; live identity
  checks remain blocked by missing project-scoped Auth Admin access.
- [ ] Verify provider/model/cost control without exposing credentials or making
  a paid request; remain blocked until the effective hosted gate is evidenced.
- [x] Preserve bounded task metadata through the staff conversation-save RPC,
  expose the detailed bilingual task inspector, and serialize overlapping
  history restores. The rollback-only local PostgreSQL 17.12 contract checks
  grants, cross-staff isolation, task capture, and unknown-field removal; the
  focused Admin assistant panel suite passes 34 tests. Hosted persistence and
  end-to-end hosted verification remain open.
- [x] Add server-authoritative lifecycle rows for confirmation-gated write
  previews. Start is staff/conversation/session/permission/branch scoped and
  idempotent; verified receipts complete the task; cancellation revokes an
  unconsumed preview; stale previews expire; consumed actions can recover a
  receipt without re-running the business operation. Wire the Edge write tools
  and local catalog/category/coupon route. Local PostgreSQL 17.12 rollback
  contracts pass for order and banner recovery, replay, cancellation and
  cross-staff isolation. The saved server task list and safe recovery/cancel
  actions are surfaced separately from client-reported conversation traces.
  The migration remains local; genuine Auth and UI-to-hosted-DB acceptance are
  blocked.
- [x] Add service-role-only checkpoints for each Edge Agent plan batch and
  tool step. Persist only tool names, dependencies, state, bounded error codes,
  and result hashes; the Edge must save the start checkpoint before a tool
  call. SQL rejects early dependency execution, conflicting replays, and
  replay of completed steps/write previews. A verified action receipt
  completes its linked write step. Admin Workspace and AI Control Center read
  these rows separately from client-reported traces. Loopback PostgreSQL
  checkpoint/receipt-link contracts, workflow Deno tests/type check, and 60
  focused Flutter tests pass. The migration is local only.
- [x] Add owner-scoped cancellation for durable Agent task runs. It refuses
  cancellation while a recent tool call is active or when a consumed/missing
  preview needs receipt recovery, revokes unconsumed linked action previews through
  the existing lifecycle, closes stale steps after the bounded Edge deadline,
  and records staff ID/time/reason. The workspace action, Control Center
  cancellation count, owner denial, stale-step handling and repeated cancel
  are covered by local Flutter and rollback-only SQL contracts. The migration
  remains local only.
- [x] Resume fully checkpointed read-only plans across Edge invocations from
  the original saved user turn. The server revalidates owner, message
  ordinal/hash and exact registered tool/dependency metadata, then reruns
  authorized reads to rebuild current context. Result payloads and arguments
  remain omitted; attempt history records only status/hash metadata. The UI
  surfaces resume separately from run cancellation. Local PostgreSQL resume
  and attempt-history contracts, 218 Deno tests/type check, and 114 Admin
  assistant/AI knowledge Flutter tests plus targeted analysis pass. Write
  plans remain on explicit confirmation and receipt recovery;
  automatic background queue execution is not implemented.
- [x] Add run leases and fencing for Edge Agent checkpoints. Service-side
  leases last 90 seconds, renew every 25 seconds, store token hashes only,
  increment a fencing generation on read-only recovery, cap total lease claims
  (including the initial claim) at five, and cap each read step at three starts. Lease release is best effort;
  cancellation clears the active lease. A real loopback PostgreSQL multi-session
  contract passes lease contention and both confirmation/cancellation race
  orders. A consumed or missing preview now fails closed and requires receipt
  recovery. Rollback-only SQL contracts also reject late checkpoints from a
  cancelled or superseded worker. Hosted behavior remains unverified.
- [x] Automatically recover one stale read-only run when a staff member
  restores its conversation. The UI requires a 120-second server-reported
  inactivity window and rejects any plan with an incomplete write-preview
  step; the database still validates the lease, owner, saved-turn hash and
  current permissions. Current focused Admin AI/knowledge tests pass 114/114.
- [ ] Implement durable background dispatch and worker recovery for safe
  read-only plans. Current execution is still request-bound to an Edge call;
  automatic resume begins only when the user restores the workspace, and no
  queue/scheduler starts work after the request process exits.
- [x] Add the read-only aggregate HR workforce tool through the existing
  `admin_hr_dashboard` RPC. It requires `hr.employee.read`, sends no model-
  selected branch ID, and strips every non-headcount field. Workflow Deno
  checks, targeted Flutter tests/analyzer, and the local SQL permission
  contract passed. Hosted use is not verified.
- [ ] Use `docs/ai-agent/AI_ISOLATED_E2E_ENVIRONMENT.md` to bring up an isolated
  Supabase Auth/Postgres/Edge environment and run genuine JWT-to-RPC scenarios.
  Docker and project-scoped Auth Admin access are missing here; this does not
  block unrelated local assistant work.

## Admin Dashboard sales refresh (2026-12-21)

- [x] Verify production read-only: two completed paid Bathan orders total SAR
  23.00; the owner-scoped dashboard RPC returns both orders and the same sales.
- [x] Refresh the mounted dashboard when its tab is shown and when the app
  resumes; subscribe to order changes through the shared reconnecting feed.
- [x] Targeted Dashboard, shell, refresh-action, realtime-feed, and design-token
  checks passed (75 tests); targeted Admin analysis reported no issues.
- [ ] Release the Admin client change through the normal release process. No
  production data or schema was changed for this fix.

## P2 — Integration and product verification

- [ ] Add genuine response streaming and durable semantic conversation
  summaries; keep streamed client progress separate from server checkpoint
  state and business receipts.
- [ ] Verify Customer and Admin workflows end to end, including authorization
  and database lifecycle behavior.
- [ ] Verify Edge Functions and external integrations using sandbox/synthetic
  data only.
- [ ] Verify Arabic/English, RTL/LTR, themes, responsive layouts, accessibility,
  error states, and reduced-motion behavior.
- [ ] Review the Customer route-capture differences before updating goldens:
  29 of 40 routes differ (112 pixel comparisons) and four references are
  missing. The current Checkout capture is clean; the offline main-route
  fixture shows a recoverable home-load error. The capture test itself passed.
- [ ] Verify CI runs, supported builds, release configuration, backup/restore,
  and rollback procedures. Local Windows Debug build passed in 123.3s; release,
  installer, and CI build evidence remain pending.

## HRMS assignment progress (2026-12-21)

- [x] Preserve and assert the exact ordered 12 destination IDs; no destination
  page was introduced.
- [x] Implement employment history, employee relations records, versioned
  leave accrual/carryover policies, and independently reviewed source-backed
  manual settlement inside existing destinations.
- [x] Add attendance maker-checker enforcement, correction-to-session linkage,
  overlapping-request serialization, and active employees-without-employment
  payroll preview diagnostics.
- [x] Keep schedule/leave conflicts visible as localized diagnostics without
  silently applying an unapproved payroll or attendance rule.
- [x] Add permission-gated dashboard links to existing destinations and carry
  selected branch context into attendance; post-change focused tests pass 15/15.
- [x] Change nullable HR SQL assertions to `IS DISTINCT FROM` and rerun all 16
  HR SQL suites on isolated PostgreSQL 17.12: 16/16 passed.
- [x] Run four real two-session database cases: duplicate payroll generation,
  cross-period advance claims, overlapping compensation effective dates, and
  overlapping attendance entries. Each passed with exact resulting counts.
- [x] Local authorization audit: 26/26 HR tables have RLS, 0 anon-executable
  `admin_hr_*` RPCs, and 0 direct anon/authenticated grants on HR tables.
- [x] Resolve duplicate versions `20261222020000` and `20261222030000` by
  assigning unique versions to new HR migrations; the numbered-file scan has
  no remaining duplicates.
- [x] Full Admin `flutter analyze --no-pub`: no issues found in 41.6s.
- [ ] Full Admin suite remains blocked: latest serial run was 1,840 passed,
  46 failed and 5 skipped out of 1,891, with zero failing HR paths. The 10-file
  Admin AI/knowledge suite passed 114/114 after its read-recovery change.
  Review remaining non-HR failures within their scoped work.
- [x] Final Admin Web release build passes (`flutter build web --release
  --no-pub`, 83.2s; Wasm dry run succeeded).
- [ ] Replay the full migration chain cleanly and through a real existing
  Supabase ledger. Docker is unavailable; local incremental PostgreSQL tests
  do not prove either path.
- [ ] Exercise real private Storage upload/download and signed URLs. A running
  local Supabase Storage service is unavailable.
- [ ] Complete the 12-page manual visual matrix, full role × RPC action matrix,
  source-filtered drill-through beyond attendance, broad reporting and alerts.
- [ ] Obtain approved company/legal policy sources, payment/government sandbox
  evidence, and verified Production recovery safeguards before any Production
  deployment. No unsupported financial rule is activated.
- [x] Keep the HR audit, architecture, policy, permission, database, payroll,
  compliance, test, user and acceptance records under `docs/hr/` current with
  exact evidence and open blockers.

## Completed in this pass

- [x] Captured initial branch and dirty-worktree state without resetting changes.
- [x] Reinstated payment preview masking and the Add Card last-four privacy gate.
- [x] Reinstated the Admin dashboard refresh action using shared UI.
- [x] Restored refresh actions on delivery and nine HR pages using their
  existing busy states and load callbacks.
- [x] Read-only checked the hosted Supabase project, migration ledger, deployed
  Edge Function versions, and security issues.
- [x] Reconciled root auth/category test expectations with documented provider,
  sorting, cache-version, and skip-action behavior.
- [x] Polished Customer Settings using shared card, typography, spacing, and
  button components; retained account routes and updated the locale-order
  expectation in `test/settings_page_test.dart`.
- [x] Reduced the Customer Home banner's adjacent gaps to the shared 8 dp
  spacing token.
- [x] Removed the Settings header subtitle and unified preference/shortcut card
  spacing.
- [x] Reduced the vertical gap between Settings preferences and shortcuts to
  12 dp.
- [x] Prototyped a Customer Profile editor redesign and inspected it in three
  locale/theme combinations; the user later rejected it and requested rollback.
  `EditProfileForm` and `AccountDeletionTile` are restored to their committed
  versions. The prior visual and analysis results apply only to the reverted
  version.
- [ ] Re-render the latest Settings refinements and verify Arabic/dark and
  enlarged text. The restored Profile editor has not been re-rendered or
  analyzed; an earlier `flutter run` invocation hit Gradle's APK metadata
  packaging error.
- [x] Bound the Customer saved-card verification wait, retain pending tokens for
  recovery, refresh saved cards on return from an uncertain result, and add
  localized guidance before retry.
- [ ] Verify card tokenization, 3DS return, and saved-card recovery with Moyasar
  sandbox data; no live payment was used for the local fix.

## Customer checkout coupon follow-up (2026-12-21)

- [x] Prevent duplicate coupon requests and show localized in-progress state;
  bound cart sync and validation waits and distinguish ambiguous failures from
  actual coupon rejections.
- [x] Initialize Checkout with the selected branch and handle a contradictory
  applied-with-zero-discount validation response as a check failure.
- [x] Targeted analysis of seven touched Dart files passed with no issues in
  42.3 seconds. The latest full Customer suite also passed, with 1,921 passing,
  44 skipped and 0 failed; no production writes were made.
- [x] Trace the quote failure from production logs to the out-of-scope `v`
  alias in `quote_checkout_legacy`; prepare a forward migration that uses
  `v_discount` in both post-SELECT expressions.
- [x] Add and run `supabase/tests/checkout_coupon_quote_test.sql` on an isolated
  PostgreSQL 17.12 clone. The current rerun first exposed a clone-only missing
  prerequisite, `identity.normalize_customer_contact_phone(text)`; after
  applying local migration `20261215120000_customer_contact_phone_signup.sql`,
  the quote returned subtotal 20 and coupon discount 2. The test transaction
  rolled back and left zero fixture rows.
- [x] Apply the production correction after the user explicitly instructed us
  to bypass the recovery-evidence gate once. Supabase recorded
  `fix_coupon_checkout_quote` as migration version `20261221191235`; read-only
  verification confirmed both post-SELECT checks use `v_discount`. No live
  customer checkout was run after application.

## Customer Checkout route re-entry retry (2026-12-21)

- [x] Retry the authoritative quote when an app-scoped CheckoutCubit route
  becomes current after a cover, including forcing a retry when quoteError is
  present.
- [x] Add a widget regression test for leaving and returning to failed Checkout.
- [x] Focused batch passed 71 tests; full Customer suite passed 1,921, skipped
  44, and failed 0. Customer library and touched-test analysis passed in 62.3s.
- [x] Apply the hosted coupon quote correction and verify the live function.
- [ ] Apply the separate pickup SQL correction only after verified production
  recovery safeguards.

## Customer scheduled pickup follow-up (2026-12-21)

- [x] Confirm Bathan's six weekly pickup windows are saved and enabled.
- [x] Trace the empty-days message to a PostgreSQL ambiguous `slot_start`
  reference in `public.available_pickup_slots`.
- [x] Prepare migration `20261221145002_fix_ambiguous_pickup_slot_capacity_lookup.sql`
  with a separate local slot timestamp and qualified capacity columns.
- [x] Show a localized retry state in Checkout when loading available days
  fails instead of reporting an empty schedule. Flutter analysis passed for
  Checkout and localization; the later focused Checkout batch passed pickup
  Cubit and repository coverage.
- [ ] Apply the production migration only after backup and recovery safeguards
  are verified; production remains unchanged.

## Customer Profile editor rollback (2026-12-21)

- [x] Restore the previous account form and deletion row after the user rejected
  the redesign. Settings page redesign is retained.
- [ ] Re-render the restored account page; no tests or visual verification were
  run for the rollback.

## Settings logout spacing (2026-12-21)

- [x] Reduced vertical space around Log Out to 16 dp above and 24 dp below
  through existing spacing tokens.
- [ ] Re-render the Settings page to verify the latest spacing. No tests were
  run for this small layout adjustment.

## Customer Categories load failure (2026-12-21)

- [x] Remove `archived_at` from product reads through `public.products`, which
  does not expose that base-table column. RLS continues to filter archived rows.
- [x] Confirm the production response/log evidence with read-only tools and
  analyze the changed Dart file; no tests were run.
- [ ] Release the client fix through the normal app release process.

## Customer Home best-seller refresh (2026-12-21)

- [x] Force the app-scoped HomeCubit to refresh after a non-demo purchase and
  cover the route return with a widget regression test (6 tests passed).
- [x] Recheck production sales read-only: Bathan has a Box French Toast
  best-seller from one completed paid order; Abo Sbela has no completed sales
  in the 30-day ranking window. Pending paid orders are not ranked.
- [ ] Add curated featured products for branches with no completed sales if the
  product owner wants the strip populated before real sales accrue.

## Customer account deletion (2026-12-21)

- [x] Prepare the Profile flow for immediate deletion after verified email/phone
  reauthentication, including local sign-out after the server confirms success.
- [x] Prepare an owner-scoped, recent-auth lease claim migration and keep Auth
  service-role deletion inside the Edge Function.
- [x] Analyze the nine touched Flutter files and recheck the account editor
  callback after fixing its async context lints. No tests were run.
- [ ] Run focused Edge and SQL checks before release.
- [ ] Deploy the ordered missing database migrations and matching Edge Function
  only after verified production recovery safeguards. Production remains
  unchanged.

## Customer Profile save failure (2026-12-21)

- [x] Confirm the production account has a contact phone but no verified Auth
  phone, and confirm the profile owner UPDATE policy and grants exist.
- [x] Compare the profile form against the stored contact phone when no verified
  Auth phone exists; save the name and report that the phone stays unchanged on
  actual phone changes when OTP is disabled.
- [x] Analyze the three changed Dart files; no tests or production writes were
  made.

## Customer payment and address empty states (2026-12-21)

- [x] Keep the address empty state centered with its add action at the bottom.
- [x] Add a plus affordance to Add New Card and hide that action after an empty
  failed card read so Retry remains the single recovery action.
- [x] Analyze Saved Cards and Addresses pages. No tests were run.

## Customer and Admin Toastification migration (2026-12-21)

- [x] Add `toastification 3.2.2` and wrap each `MaterialApp` with
  `ToastificationWrapper` for contextless toast calls.
- [x] Migrate 275 message call sites across 122 Customer and Admin files;
  preserve actions such as Undo and use the existing design tokens and RTL.
- [x] Set and test auto-close durations: success 3s, info 4s, warning 5s,
  error 6s, and action 6s.
- [x] Pass focused widget suites: 127 Customer tests and 15 Admin tests.
- [x] Pass targeted analysis of both app roots, toast helpers, and duration
  tests and all migrated call-site files with no issues found.

## Customer payment success celebration (2026-12-21)

- [x] Add `flutter_confetti` and launch an in-page celebration after a real
  order is created, for online payment and payment on delivery.
- [x] Respect reduced motion and exclude isolated demo previews.
- [x] Dismiss a toast retained during route transition and suppress foreground
  order-status pushes while the success page is visible.
- [x] Run targeted analysis on the success page and push-banner manager; no
  issues found. Widget tests and rendered visual QA were not run.

## Customer personal-bundle image cache (2026-12-21)

- [x] Trace the delayed `My Bundles` image to its private Storage signed URL;
  the URL-based cache identity rotated when bundle data was refreshed.
- [x] Add an optional `DbImage.cacheKey` and pass a user-scoped immutable-path
  key for personal bundle photos.
- [ ] Measure first-load latency and repeated loads on a representative device.
  No widget tests were run.

## Customer bundle image, Settings layout and checkout retry loop (2026-12-22)

- [x] Use one owner-scoped immutable-path cache key for personal bundle images
  on Home and My Bundles so a new Storage signature can hit the same cache.
- [x] Keep language/theme cards beside each other on the 320 dp Arabic Settings
  fixture, and give all three shortcut cards equal rendered heights.
- [x] Limit automatic Checkout quote retries to opening or returning to the
  route; leave cart-sync failures to the visible Retry action.
- [x] Pass focused Settings, bundle repository and Checkout page tests (11/11)
  and scoped `git diff --check`.
- [ ] Measure personal-bundle first-load and repeated-load latency on a real
  phone. No device trace was captured.
- [ ] Run targeted analysis. The attempted `dart analyze` process stalled
  without output and was stopped; no analyzer pass is claimed.

## Customer checkout spinner and full-app verification (2026-12-22)

- [x] Trace the Checkout button's busy state through final order submission;
  add 20-second limits to order/attempt storage and card payment requests, and
  a five-second limit to the non-authoritative rate-limit preflight.
- [x] Show a localized confirmation label and a timed-out response message;
  preserve idempotency so a same-cart retry reuses the original attempt.
- [x] Pass 75 Checkout/payment tests and 27 tests for the corrected
  Toastification widget harnesses. Final targeted analysis passes for 14 Dart
  files; the earlier full Customer analysis also passed with no issues.
- [x] Re-run the complete Customer suite after test-wrapper fixes and reviewed
  product-card goldens. Final serial result: 2,266 passed, 44 skipped, zero
  failed. The two dedicated Arabic product-card visual tests pass after their
  references were updated.
- [ ] Review the 29 route-capture golden differences out of 40 static routes
  in Arabic and English at phone and wide sizes. Ten argument-based routes and
  three backend/map-bound routes remain outside the capture; no render
  exceptions occurred. Keep broad references until differences are reviewed.

## Customer order details issue spacing (2026-12-22)

- [x] Add the design-system `AppSpacing.lg` gap (16 dp) between the order item
  card and Report an Issue. The rendered spacing test passes, and targeted
  Flutter analysis reports no issues.

## HRMS connected-backend continuation (2026-12-22)

- [x] Verify the connected Supabase project identity and inspect the remote
  migration ledger, HR schema/RLS/grants, RPC ACLs, Storage bucket and Storage
  policy metadata read-only.
- [x] Correct the employee document repository to the live private bucket and
  deployed begin/upload/complete/cancel, path/signed URL, expiry and archive
  RPC contracts, direct-array list response and deployed read/manage
  permissions; add local repository contract tests and permission labels.
- [x] Add forward-only document contract bridge
  `20261222110000_hr_employee_documents_deployed_contract_bridge.sql`. It keeps
  legacy paths, mirrors observed manager/branch-manager document permission
  grants, scopes Storage inserts to reserved upload metadata, checks object
  type/size, repairs out-of-order version links, and revokes direct execution
  on the trigger helper. Its deployed-contract test and the prior document SQL
  test pass on isolated PostgreSQL 17.12.
- [x] Run all HR-focused Flutter tests and role catalog coverage (**83/83**);
  final Admin Flutter analysis reports no issues (**41.6s**).
- [x] Run all **16/16 HR SQL suites** and four two-session payroll, advance,
  compensation and attendance concurrency cases on the isolated database. The
  PowerShell SQL session launcher now applies Windows-safe argument quoting.
- [ ] Reconcile the 28 HR migration versions and 19 absent remote RPC names in
  a forward-only migration set; validate the bridge against a remote-shaped
  isolated fixture and reconcile clean/upgrade failures before any remote
  action. The existing full replay remains blocked at historical migration 305.
- [x] Reconcile the local employee-document schema/bucket mismatch with the
  deployed `hr-private-documents` 20 MiB shape on the existing isolated schema.
  Preserve prior migrations and test with synthetic restricted-role rows. No
  remote-shaped fixture, Storage HTTP transfer or Production migration has
  been performed.
- [ ] Obtain/verify backup and recovery evidence and explicit Production
  approval before any remote write. Provider tooling currently exposes no
  backup export or restore drill.
- [x] Rerun the complete Admin suite and Admin Web release build. The final
  suite ended at **1,840 passed, 46 failed and 5 skipped** out of **1,891**,
  with zero failed HR paths. Admin Web build passed in **83.2s** and the Wasm
  dry run succeeded. Older 2,159 and 1,888 totals are superseded by the final
  run at `app/.tmp/admin-hrms-final-20261222-rerun.log`.
- [x] Attempt clean migration replay using the in-repo isolated PostgreSQL
  harness without Docker. It stopped at historical migration 305 due to the
  missing `public.admin_delivery_set_status(uuid,text)` function; no skip or
  historical migration edit was made.
- [x] Visually inspect all 12 live HR destinations in Arabic RTL/light at
  1266×713; inspect settings additionally in English and dark mode without
  activating write controls. Re-run the offboarding/document/settings tests
  (23/23 passed).
- [ ] Complete real restricted-role Auth tests, Storage transfer and signed URL
  isolation, compact-width and screen-reader review, and exhaustive page ×
  language × theme visual coverage without using employee records as fixtures.
