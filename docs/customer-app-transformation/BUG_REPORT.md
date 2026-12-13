# Bug report

## AUTH-RESTORE-CLASSIFICATION — fixed locally and regression-tested

**Severity:** High. **Root cause:** Restored sessions could accept an old cached profile without rechecking whether the account belonged to the customer population; transient profile lookup failures could also be cached as trusted. **Fix:** Added a new trusted-cache version, invalidate the legacy cache, return no customer identity when classification is unknown (while retaining the provider session for retry), protect against async session replacement, and clear the cache/session when refresh confirms the customer profile is gone. **Evidence:** 57 passing tests across four focused auth suites in `.tmp/customer-auth-session-regressions-20261213.log`. **Status:** Fixed and tested locally.

## HOSTED-HR-STORAGE-SOURCE — blocked on provenance recovery

**Severity:** High (reproducibility/security review). Read-only metadata shows a private HR documents bucket and three scoped authenticated policies backed by helper functions, with no matching local migration for the bucket, table, policies, or functions. The observed controls are private and scope checks by staff identity, HR permissions, ownership and document state; no public exposure was established and no document rows/contents were queried. Recover the authoritative original migration lineage before making changes. **Status:** Blocked; no safe synthetic migration prepared.

## PUSH-CHOICE-TRACKING — client behavior fixed; server lineage blocked

**Severity:** Medium. **Root cause:** Customer `NotificationPreferences` inferred push consent from any non-null `updated_at`. Hosted DDL evidence shows `push_choice_set` exists to distinguish an explicit push decision from email-only changes. **Effect:** Saving email/category settings could prevent automatic adoption of an already granted OS push permission. **Fix:** Prefer explicit `push_choice_set` when present; preserve timestamp compatibility for older responses. Explicit true/false and legacy parsing tests pass as part of the 89-test focused run. **Blocker:** The unmatched `270_push_permission_adoption` migration's exact body, backfill predicate and final ACL are unavailable, and the available hosted DDL snapshot is dated 9 December. No migration was synthesized; verify a current catalog/ACL read-only and recover authoritative source before claiming clean replay parity.

## ACCOUNT-DELETION-CLAIM-RACE — locally remediated; SQL validation blocked

**Severity:** High. Source review found the claim RPC permitted already-`processing` rows, allowing concurrent Admin workers to perform the same external Auth deletion. A later failure could unconditionally move a completed request back to `pending`. Added a five-minute claim token lease, one active claim at a time, pending-only rejection, token-checked finish, a legacy grace window, a legacy completion guard, and Auth absence verification after ambiguous deletion. Seven Deno handler tests, rollback SQL lifecycle/backfill contracts, and the two-session claim race pass on PostgreSQL 17.12 using a copy of the fixture-assisted replay. This is not hosted-state proof. **Status:** Fixed and tested locally, including PostgreSQL 17.12 rollback lifecycle/backfill and two-session contention checks; production rollout remains blocked on migration/Edge sequencing review. No linked DB modification occurred.

Status: active audit. Latest completed comprehensive Customer suite is historical at 1,674 passed/44 skipped/0 failed; the latest current-tree Admin suite is 1,751 passed/5 skipped/0 failed. Earlier totals counted hidden reporter events as passes and are corrected in TEST_MATRIX.md. See that report for scope, skip causes, and evidence logs.

## Confirmed defects fixed

- `DbImage` ignored a caller's requested `BoxFit`; fit parsing now maps supported values and has a safe fallback.
- Catalog shimmer's nested aspect ratio conflicted with its fixed-size skeleton.
- Product details fetched customer reviews but did not render review rows; the section now shows localized reviews, summary, verified marker, pagination, and empty/error/loading/retry states.
- Product-detail header controls lacked accessible 48dp targets and semantics; they now use `IconButton`s.
- Customer bundle aggregate edits were multiple network mutations and could partially apply. Owner-checked transaction RPCs and repository routing are added in a forward-only migration. Runtime SQL validation remains blocked pending an isolated local PostgreSQL server.
- Delivery order number/status rows and constrained workspace-tab labels overflowed on mobile. Both now wrap; the test covers four widths in Arabic and English.
- Admin Appearance had no permission requirement and could appear to a no-permission session. It now requires `settings.write`, with a destination-access invariant test.
- Customer fallback and test doubles retained stale `syncCart` methods after the OrdersRepository contract removed that operation. The unused methods and invalid overrides are removed; the focused order/assistant regressions and full customer suite pass.
- Customer assistant, navigation, product review/detail and subscription actions now use existing shared button components. Magic dimensions and the floating-navigation shadow are centralized in design tokens with their rendered values preserved.
- Product and home-bundle card add-to-cart controls had 44dp hit boxes. They now use the shared 48dp preferred target; the icon appearance is unchanged. Verified by the compact-button size assertion and 10 targeted card/button tests.

## Test and fixture corrections

- The Admin shell test referenced removed route-sync and HR pages; it now exercises the current sidebar, More directory, staff destination, and no-access behavior.
- Customer tests assumed five-row pages while the directory uses nine; fixtures now exercise both pages and Arabic digits.
- Coupon cards use a lazy list, so the narrow-layout test scrolls the second card into view.
- Banner image deletion is conditional on an image URL, and the default action target is accessible; expectations now match one 48dp action for the fixture.
- Other stale expectations for cart snapshots, theme radius, hero height, subscription renewal/duration, and delivery action/widget types were aligned with current code.
- Six regular Admin goldens were visually inspected and selectively refreshed. Previous and current widget captures are in `evidence/before/` and `evidence/after/`. They are fixture captures, not device proof.

## Remaining findings and blockers

- **High severity — live anonymous catalog write path through `public.bundles`.** Read-only linked-schema inspection found the updatable owner-privileged view had anon SELECT/INSERT/UPDATE/DELETE and lacked `security_invoker`, despite the protected base table. No live write was attempted. Local forward fix and regression SQL are in `20261213110000_secure_public_bundle_view.sql` and `public_bundle_view_security_test.sql`; isolated execution passes, while authorized deployment and current hosted verification remain blocked. Treat as a production release blocker.
- **Hosted schema drift — bridge view differs from recorded migration source.** Linked migration version 032 is recorded as applied, and its local SQL defines `public.bundles` as invoker-secure with SELECT-only anon grants; the live relation does not. The cause is unknown and needs migration provenance review.
- **High severity — customer-memory SECURITY DEFINER RPCs executable by anon.** Live ACLs expose the current three- and seven-argument recall/write functions; local bodies trust the customer UUID parameter, while migration 230 revokes only older overloads. Anonymous access was not invoked. A local exact-signature revoke/grant migration and SQL contract are prepared; treat as a production blocker until isolated validation and authorized release.
- **Elevated privacy finding — coupon availability RPC executable by anon.** Local migration grants authenticated/service_role but fails to revoke default PUBLIC execute. It returns system-wide redemption totals as well as auth-scoped counts. The prepared migration revokes PUBLIC/anon and retains signed-in access.
- No reviewed item is declared defect-free solely from source scanning. The coverage matrix contains discovered and pending rows.
- Customer bundle lifecycle and public bundle security SQL contracts pass on a fixture-assisted PostgreSQL replay. Pristine clean-install and current hosted-state proof remain open; the linked/manual-acceptance database must not be used for writes.
- Actual device/runtime visual verification, linked database read-only schema/ledger comparison, deep RLS/security tests with isolated credentials, and performance profiling remain unverified.
- The optional welcome-editor golden previously failed during teardown because a 20-second preview timer remained pending. The test now closes the cubit; after visually reviewing the Arabic output against the tofu reference, the golden was refreshed and the focused opt-in test passed 1/1. See `TEST_MATRIX.md`.


## Additional confirmed defects fixed locally

- **Recurring schedule duplication on unknown RPC outcome.** `create_customer_product_subscription` previously generated a new schedule on every retry. Added a user-scoped idempotency key and canonical payload fingerprint under an advisory transaction lock; same payload returns the prior ID, conflicting payload reuse is rejected. Added the missing `daily` value to the database constraint because the form and RPC already supported it. Rollback contract passed on the fixture-assisted PostgreSQL replay. The form call-site edit is blocked pending approval to restore the currently modified form file.
- **Renewal wrong-row lookup and duplicate pending attempts.** Renewal previously required the selected row to be the newest row and then returned whichever row was newest after creation. It now locates the selected ID, uses the exact ID returned by the idempotent creation RPC, and the screen hides Renew while payment is pending. Cubit and detail-page suites passed 28 and 14 tests.
- **Stale edit of an archived customer address and first-default race.** Address update previously filtered only by ID, so an edit left open during soft deletion could update and return an archived row. Update now also filters `archived_at IS NULL`; the focused repository suite passed 10 tests. No authenticated integration account was used.






## Design catalog golden drift — resolved locally

Five current-side Arabic catalog route goldens (Cart, Checkout, Login, Product details, Subscriptions) recorded the prior primary CTA gradient. Current route captures use the shared button's solid disabled presentation. Visual inspection confirmed the difference was limited to that CTA across all five captures. Preserved before/after images and refreshed only the affected references. Focused catalog suite now passes 27/27. Evidence: `docs/customer-app-transformation/evidence/{before,after}/design-system-catalog/` and `.tmp/design-catalog-v3-focused-20261213.log`.
The entire catalog package was rerun after the shared-widget baseline refresh and passed 29/29. The shared-button visual test also asserts that all eight controls, both destructive variants, and a clean widget tree are present before golden comparison.
## Permission prompt timing and location disclosure — fixed locally

**Severity:** Medium (customer consent and onboarding). **Root cause:** Welcome and sign-in scheduled location and push OS prompts on page entry, before the customer selected either feature. Additionally, the address map's “last known location” check reused a helper that requested permission during widget initialization, despite the code comment promising a silent lookup. **Fix:** Welcome/Auth are stateless and no longer prompt on entry; cached position checks only inspect existing permission; the current-location action retains the location request; push permission remains in the notification settings enable action. iOS location copy now discloses address, nearby-branch, and weather-based recommendation use, with Arabic and English photo/camera descriptions. **Evidence:** contextual-consent regression 3/3 and location/address workflow batch 33/33 pass; `.tmp/location-permission-context-final-20261213.log`, `.tmp/location-address-flow-tests-20261213.log`. Auth/push end-to-end rerun remains blocked because the modified product-subscription form source is empty; do not overstate device verification.
## Account deletion status stale after background return — fixed locally

**Severity:** Medium. The profile tab is retained in an IndexedStack, so AccountDeletionTile.initState ran only on first visit and did not refresh after an Admin processed a request while the app was backgrounded. The tile now reads again on AppLifecycleState.resumed, suppresses stale out-of-order responses with a generation token, and keeps the last known status when a refresh fails. Three focused widget tests passed (.tmp/account-deletion-tile-tests-20261213.log). Rejection explanation remains an improvement blocker because the Admin workflow currently stores a generic note, not a useful customer-safe reason.


## Admin repeats account-deletion actions / dialog disposal race — fixed locally

The Admin dialog kept both row actions enabled during a request and could update state after being closed while a status read was unresolved. Added a per-request busy state, button disabling and progress feedback, generation-guarded list loads, a repository boundary, and a mounted guard. Five focused repository/widget tests pass; targeted analysis reports no issues. Current Admin suite: 1,751 passed, 5 skipped, 0 failed. Logs: .tmp/admin-account-deletion-focused-20261213.log, .tmp/admin-account-deletion-analysis-20261213.log, .tmp/admin-transformation-current2-20261213.jsonl. Rejection still sends only a generic note; business policy and meaningful-note workflow remain open.


## AI assistant memory RPC overload ambiguity — fixed locally

**Severity:** Medium. Legacy and customer-aware SECURITY DEFINER memory overloads coexist with default arguments. The Edge caller supplied only shared parameters, so PostgREST could reject overload resolution; the Edge path treated the recall error as a cache miss, silently bypassing memory and potentially spending provider quota. Added explicit null customer/scope named arguments to select the intended shared-memory signatures. A request-capturing regression test confirms the recall payload; `deno check` passed and the AI-assistant suite passed 78/78. The change is local and undeployed.

## Saved-card 3DS launch failure left checkout waiting — locally remediated, page integration blocked

**Severity:** Medium. In the saved-card flow, a false return or exception from `url_launcher` was swallowed after setting the redirect as launched; the page continued showing “processing” without a way to reopen the already-created charge. Launch state now reflects the actual platform result, and failure shows a recovery action that reopens the same transaction URL only after Moyasar-host validation. The retry does not create another charge. The extracted notice passes two fixture widget tests, including untrusted URL rejection. Full page test compilation is blocked by the truncated product-subscription form. No live payment was used.

## Recovery banner ignored browser refusal — fixed locally

**Severity:** Medium. The recoverable-payment banner checked `canLaunchUrl` but treated `launchUrl == false` as success, leaving the customer without feedback even though the retry button remained. It now checks the actual launch result, shows a localized retry-later notice on false/exception, and keeps the same unresolved attempt and safe authentication URL available. A focused widget test verifies the false result and preserved CTA. Combined payment recovery batch: 4 passed; sandbox compile settings only, all provider/browser calls mocked.
