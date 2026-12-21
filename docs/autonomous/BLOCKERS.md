# Blockers

## External credentials

- **Synthetic Auth provisioning:** prior exact-project Auth Admin/Management API
  request returned HTTP 401. Need valid project-scoped Auth Admin capability to
  create confirmed `@ai-eval.invalid` accounts and genuine sessions. No secrets
  should be sent through chat.
- **Provider verification:** effective hosted provider route and enforceable
  runtime cost ceiling are unverified. No model request was made. Keep live
  scoring disabled until this is evidenced.

## Recovery and database verification

- Existing reports document protected backups but no successful isolated full
  restore. Production DDL is not safe to apply until recovery is proven.
- The local machine previously lacked the Supabase extension runtime needed for
  full migration replay. An isolated supported environment is needed for the
  view-policy regression test and migration replay.

## Verification

- Full Customer suite now passes (1,962 passed, 44 skipped, 0 failed), and the
  full Admin suite passes (1,831 passed, 5 skipped, 0 failed). Customer widget
  tests now follow the scrollable profile layout, target the shared auth skip
  control through its Material button, and assert the duplicate coupon guard.
  Admin delivery/shared golden differences were reviewed and test scroll-state
  leakage was fixed.
- Root and Admin analyzers pass with no issues. Latest durations were 89.4s
  (root, excluding `.tmp_flutter_sdk` and `third_party/moyasar`) and 18.0s
  (Admin).
- GitHub Actions results have not been observed during this pass.
- Live Customer/Admin AI, authenticated branch/customer isolation, provider
  behavior, sandbox payment, and real notification delivery are not verified.
- Read-only function review confirmed anonymous execution of the customer
  memory recall/write RPCs and `coupon_availability()`. Their local revoke
  migration and contract passed, but hosted grants have not been changed.
- Admin synthetic diagnostics currently require a staff operator, use in-memory
  fixtures, and do not call the scoped `ai_eval` RPCs. A genuine synthetic,
  non-staff Auth session is required for a positive scoped evaluation path.
- The Customer debug build failed during `copyFlutterApksDebug` because Gradle
  reported missing `output-metadata.json`. A generated APK was installed and
  rendered manually. A later `flutter build apk --debug --no-pub` completed and
  the built APK installed successfully. The final Settings subtitle/gap
  changes, including the latest 12 dp row gap, have not been re-rendered or
  analyzed. The Profile editor design previously inspected in English/light,
  Arabic RTL/light, and English/dark was later reverted at the user's request.
  The restored form has not been re-rendered or analyzed; Arabic/dark and
  enlarged text remain unchecked. Prior analysis applies only to the reverted
  version.

No blocker prevents safe local code/documentation work or read-only project
inspection.

## Restored Profile editor

- The user rejected the redesigned account form. `EditProfileForm` and
  `AccountDeletionTile` have been restored to their committed versions; the
  separate Settings screen changes remain. The restored account page has not
  been visually checked in this pass.
- Settings Log Out spacing was tightened by one spacing step above and below;
  the latest spacing adjustment has not been re-rendered.

## HRMS task

- The rollback-contained payroll SQL regression passed on a separate local
  PostgreSQL 17.12 clone after applying the prepared migration; the test ended
  in `ROLLBACK`. All eight inventoried HR SQL contracts now pass on that
  isolated clone. The tools were found under `.tools` rather than PATH. Do not
  use the production project as a substitute. True two-session concurrency
  remains unverified.
- The payroll preview and nested employee branch metadata issues were
  reproduced before local fixes. Their forward migrations and regressions pass
  in the isolated clone; no hosted schema change occurred.
- Current legal/company policy review is needed before implementing statutory
  deductions, leave accrual, overtime, notice or final settlement formulas.
- Production migration readiness remains blocked by unverified recovery. HR
  and security forward migrations were applied only to the local isolated clone;
  no production migration has been applied.

## Saved-card validation

- The client-side indefinite wait is bounded locally. End-to-end Moyasar 3DS
  and Edge Function behavior still needs sandbox verification; no card or live
  provider request was used for this change.

## Coupon validation

- Read-only inspection found `WELCOME` active with no date restriction and an
  all-items scope. Production requests returned HTTP 200 at the REST layer, but
  this does not reveal the coupon RPC's domain-level result. The exact
  customer's validation response and server cart subtotal were not obtained.
- The local UI previously used “Invalid coupon code” as its fallback for any
  false result, including missing branch or a cart that changed during the
  request. Production data was not changed and no rate-limited validation RPC
  was called. A checkout/sandbox pass is still needed to verify the exact
  customer account and cart end to end.
- Recent read-only PostgreSQL logs identify the separate quote failure:
  `public.quote_checkout_legacy` raises SQLSTATE `42P01`, `missing FROM-clause
  entry for table "v"`, after coupon validation. The local forward fix is
  `20261221133000_fix_coupon_checkout_quote.sql`; its rollback-only regression
  passed on an isolated local PostgreSQL clone after reproducing the failure
  before the fix.
- Production still has the faulty function. No migration was applied because
  full restore/recovery has not been verified; production correction remains
  blocked until the required recovery safeguards are established.
