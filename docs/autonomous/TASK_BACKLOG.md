# Task Backlog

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
  final run passed 1,962, skipped 44 and failed 0. Profile-form tests now scroll
  to actions below the fold, the shared auth skip target is located through its
  Material button, and coupon tests match the in-flight duplicate guard.
  Checkout quote refresh, bundle RPC contracts, screen audit handling, image
  fallback, locale direction, preview registration, loyalty snapshots and
  splash isolation have focused coverage.
- [x] Root and Admin analyzers pass with no issues after excluding the local
  Flutter SDK and vendored Moyasar source from root analysis.
- [ ] Wire a separately gated AI evaluation route using a genuine synthetic
  non-staff Auth identity for scoped RPCs while retaining operator authorization;
  add deterministic tests for scope, expiry, wrong branch/capability, and no
  fallback to business RPCs. Current Admin diagnostics use in-memory fixtures.
- [ ] Prepare a repeatable Auth provisioning and cleanup runner; live identity
  checks remain blocked by missing project-scoped Auth Admin access.
- [ ] Verify provider/model/cost control without exposing credentials or making
  a paid request; remain blocked until the effective hosted gate is evidenced.

## P2 — Integration and product verification

- [ ] Verify Customer and Admin workflows end to end, including authorization
  and database lifecycle behavior.
- [ ] Verify Edge Functions and external integrations using sandbox/synthetic
  data only.
- [ ] Verify Arabic/English, RTL/LTR, themes, responsive layouts, accessibility,
  error states, and reduced-motion behavior.
- [ ] Verify CI runs, supported builds, release configuration, backup/restore,
  and rollback procedures.

## HRMS assignment progress (2026-12-21)

- [x] Run all nine HR SQL contracts on an isolated PostgreSQL 17.12 clone after
  applying forward corrections; all passed and rolled back. No production
  database was used.
- [x] Reproduce and fix out-of-scope nested branch/role metadata in HR employee
  directory and file RPCs; self-service keeps the employee's own affiliations.
- [x] Reproduce and fix payroll preview net omitting approved additions.
- [x] Implement private employee document metadata, versioning, access/archive
  events, scoped Storage policies and an in-place employee-file UI; document
  branch isolation and direct-read denial pass in SQL. Real Storage byte
  transfer and approved retention remain unverified.
- [x] Exercise two-session same-period payroll generation, cross-period advance
  claims and compensation effective-date overlap. All three checks pass.
- [x] Add a formula-safe bilingual CSV export for authorized payroll statement
  details; CSV and page tests pass.
- [ ] Complete effective-dated employment/contract history, leave
  accrual/carryover/holiday policies, performance/disciplinary records,
  end-of-service settlement and the remaining HR lifecycle gaps without
  changing the 12 IDs in `docs/hr/HR_PAGE_INVENTORY.md`.
- [x] Record and test the exact ordered HR destination inventory; sidebar suite
  passed 8 tests.
- [x] Run targeted HR/staff Flutter tests: 59 passed across 16 files.
- [x] Re-run Admin analysis after HR changes; it passed with no issues in 9.0
  seconds.
- [x] Run the full Admin Flutter suite after changes: 2,118 passed, 0 skipped,
  0 failed, exit 0 (199.6 seconds).
- [ ] Finish the latest Admin Web build after document/export UI changes.
- [ ] Replay the full migration chain from a clean local Supabase stack; Docker
  is unavailable, so only incremental local PostgreSQL upgrade/test evidence
  exists.
- [x] Prepare a forward-only local payroll correction and rollback-contained
  regression for adjustment claims and statement gross/net defects. Applied
  only on an isolated local PostgreSQL clone; the SQL regression passed and
  rolled back.
- [x] Create HRMS audit, architecture, policy, permission, database, payroll,
  compliance, test, user and acceptance records under `docs/hr/`.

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
  42.3 seconds. Tests were not run.
- [x] Trace the quote failure from production logs to the out-of-scope `v`
  alias in `quote_checkout_legacy`; prepare a forward migration that uses
  `v_discount` in both post-SELECT expressions.
- [x] Add and run `supabase/tests/checkout_coupon_quote_test.sql` on an isolated
  PostgreSQL 17.12 clone. It reproduced the error before the fix and passed
  after the migration; its test transaction rolled back.
- [ ] Apply the production correction only after verified recovery safeguards.
  Latest read-only verification confirms the hosted function still has the
  alias bug, migration `20261221133000` is absent, and matching PostgreSQL
  errors continue. The user screenshot shows the same quote failure after the
  coupon was retained. No production migration or write has been made; the
  checkout quote correctly blocks payment until pricing succeeds.

## Customer scheduled pickup follow-up (2026-12-21)

- [x] Confirm Bathan's six weekly pickup windows are saved and enabled.
- [x] Trace the empty-days message to a PostgreSQL ambiguous `slot_start`
  reference in `public.available_pickup_slots`.
- [x] Prepare migration `20261221145002_fix_ambiguous_pickup_slot_capacity_lookup.sql`
  with a separate local slot timestamp and qualified capacity columns.
- [x] Show a localized retry state in Checkout when loading available days
  fails instead of reporting an empty schedule. Flutter analysis passed for
  Checkout and localization; tests were not run.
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
- [ ] Populate the best-seller strip through real completed sales or curated
  featured-product data; keep the public label tied to real source data.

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
