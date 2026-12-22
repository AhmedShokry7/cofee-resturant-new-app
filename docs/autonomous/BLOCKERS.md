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
- New Admin AI migrations `20261222000000`, `20261222020000`,
  `20261222030000`, `20261222060000`, `20261222070000`, `20261222080000`, and
  `20261222090000` remain local. The
  latest local SQL tests pass, but the
  hosted migration ledger is divergent and a restorable backup/recovery path
  has not been verified. Do not apply these migrations to the authorized
  production project.

## Admin AI Assistant execution

- The server task ledger now checkpoints planned steps, dependency metadata,
  observed RPC outcomes and write receipt linkage; it is distinct from
  client-reported conversation traces. Local Deno, Flutter and loopback SQL
  contracts pass. The lease layer uses 90-second leases, 25-second heartbeats,
  token hashes and monotonically increasing fencing generations, with a cap of
  five total lease claims (including initial acquisition) and three starts per
  read step. Local real concurrent PostgreSQL sessions
  now verify active lease contention and both confirmation/cancellation race
  orders.
- Explicit cross-invocation resume for fully checkpointed read-only plans is
  implemented locally. The server verifies owner, conversation, saved-turn
  hash and original tool/dependency metadata, then re-runs authorized reads to
  rebuild dependent context while retaining attempt hashes only. Write plans
  remain on the existing confirmation and receipt-recovery path. Owner-scoped
  cancellation refuses active calls and consumed or missing previews needing
  receipt recovery; cancellation locks the source preview before checking and
  deleting it. Workspace restore now requests one automatic resume for a
  server-listed run that is at least 120 seconds stale and whose incomplete
  steps are all read-only. Database leases and current caller authorization
  still decide whether that request proceeds. This local change still needs
  genuine Auth and hosted UI-to-DB verification. There is no scheduled worker
  that dispatches tasks after the Edge request process exits.
- True response streaming and durable semantic conversation summaries are
  still local implementation gaps. The existing bounded context/history path
  and read-plan resume do not satisfy those acceptance criteria. Broad business
  tool coverage also remains local work, including HR write/read operations,
  delivery/content/report operations, additional order/review workflows and
  branch schedule edits; each requires its own permission, risk and audit
  review before being exposed.
- A real UI-to-Edge-to-Supabase integration run needs genuine staff Auth
  credentials for the isolated project, and live model evaluation needs a
  verified provider route/cost gate. Synthetic credentials must not be
  fabricated, and production must not be used as a test target.

## Verification

- Full Customer suite now passes (1,962 passed, 44 skipped, 0 failed). The
  latest full Admin serial run ended at 1,837 passed, 46 failed, and 5 skipped
  (1,888 total); captured failures include missing Toastification wrappers in
  legacy widget tests and POS/visual-editor cases. The 10-file Admin Assistant
  and AI knowledge set passed 114/114 after the current recovery change. The
  latest full Admin analyzer passed with no issues in 47.0s, and the current
  Admin Web build passed in 116.9s with the Wasm dry run succeeding. Customer
  widget tests now follow the scrollable profile layout, target the shared auth skip
  control through its Material button, and assert the duplicate coupon guard.
  Admin delivery/shared golden differences were reviewed and test scroll-state
  leakage was fixed.
- Root and Admin analyzers pass with no issues. Latest durations were 89.4s
  (root, excluding `.tmp_flutter_sdk` and `third_party/moyasar`) and 47.0s
  (full Admin).
- GitHub Actions results have not been observed during this pass.
- Live Customer/Admin AI, authenticated branch/customer isolation, provider
  behavior, sandbox payment, and real notification delivery are not verified.
- Exact latest Admin AI local runs: 218/218 Deno tests, full listed Deno type
  check, all 114 Admin assistant/AI knowledge Flutter tests, and current
  targeted analysis of the task Cubit and panel test passed. Four rollback-only
  PostgreSQL contracts and the multi-session psql race harness passed on
  loopback PostgreSQL 17.12. This is local evidence only, not hosted or
  production acceptance. The full Admin suite result above predates the latest
  automatic-recovery change; no current full Admin rerun has been observed.
- Read-only function review confirmed anonymous execution of the customer
  memory recall/write RPCs and `coupon_availability()`. Their local revoke
  migration and contract passed, but hosted grants have not been changed.
- The older `syntheticDiagnostic` route requires a staff operator and uses
  in-memory fixtures. A separate `syntheticEvaluation` route now forwards a
  second synthetic JWT only to scoped read-only `ai_eval` RPCs in local code;
  mock tests pass, but a genuine project-scoped synthetic Auth session and
  positive hosted Edge-to-RPC result are still unavailable.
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
