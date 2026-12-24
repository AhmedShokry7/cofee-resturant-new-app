# Customer sign-in / API pool recovery · 2026-12-23

This is the latest Customer recovery checkpoint. The earlier price/checkout
report did not establish live API health: its isolated PostgreSQL tests missed
the PostgREST 14 behavior that was keeping existing coupon requests alive.

## Observed failure

- The customer's password exchange succeeded with HTTP 200 at 13:36:43 UTC.
  The following `profiles` Data API read failed with HTTP 503/504. The app
  then closed the unclassified session and displayed a generic sign-in error.
- Authenticated owner-role SQL could read that customer's profile, and measured
  profile queries were fast. PostgREST logs instead reported `PGRST003`,
  connection-pool acquisition timeout, including schema-cache reload failures.
- All seven request-pool backends were occupied by repeated
  `validate_coupon_for_cart` transactions. Database logs correlated the exact
  backend PIDs with native SQLSTATE `40001` errors. Errors repeated without
  a new gateway request: these were server transaction retries.
- PostgREST was version 14.18. Supabase documents this native `40001` retry
  bug and the explicit HTTP conflict workaround in its
  [troubleshooting article](https://supabase.com/kb/troubleshooting/high-cpu-and-infinite-transaction-retries-when-using-custom-error-codes-in-rpc-functions-77326b).

## Production recovery and containment

- Target: `webzzasosevzymftgszn`. No project restart, credential/password
  change, financial order, charge, balance edit, or customer-data deletion.
- Stopped six backends whose user, PostgREST application, exact query ID,
  full query fingerprint and PID matched the observed looping coupon request.
  These were coupon-validation transactions, not order/payment operations.
  Subsequent inspection found zero remaining coupon-loop requests.
- Applied `20261223134230_map_customer_cart_conflicts_to_http409` to seven
  Customer quote/coupon/quoted-order functions. An outer exception boundary
  maps native serialization conflicts to SQLSTATE `PGRST` with HTTP 409.
  The JSON response retains application code `40001`, message, details and
  hint so installed clients still recognize stale-cart conflicts.
- Business checks, ownership, verification, totals, idempotency, signatures,
  function owners and ACLs are unchanged. Failed operations still roll back;
  conflicting requests are returned rather than silently accepted.
- Captured all seven exact live function definitions and ACLs. Isolated
  restore matched every original normalized fingerprint, and reapply matched
  every forward fingerprint. The deployment transaction checked the live
  ledger, all original bodies/ACLs and all expected resulting bodies/ACLs.
- Before deployment: 581 ledger entries; fingerprint
  `76d3845cf33c0a6428f0833f7dec36c8`. The scoped migration is now in the
  production ledger and all seven mapping boundaries were read back.
- Recovery source:
  `supabase/rollback/20261223134230_map_customer_cart_conflicts_to_http409.sql`.
  It restores function code only. It is a diagnostic/emergency backup;
  restoring native `40001` while still on PostgREST 14 reintroduces the risk.
  Restore/reconcile the migration ledger separately and in reverse order
  before considering the earlier single-quote rollback.
- This is verified function-level recovery, not a full database restore.

## Customer source changes

- Password and Apple sign-in now use one owner-scoped profile response for
  account classification and profile data, removing the second serial read.
- The classification read has a 6-second per-attempt limit and one transient
  GET retry. Staff accounts and unavailable/unclassified profiles remain
  denied; no cached or provider-only identity bypass was introduced.
- `PGRST000`–`PGRST003` and timeouts map to the existing localized service
  unavailable message rather than the generic sign-in failure.
- The application changes are local. The database recovery benefits the
  running app without requiring those source changes to be installed first.

## Observed verification

- Exact live original functions failed the new isolated conflict contract;
  mapped functions passed. The contract exercises stale/missing revisions
  and mismatched lines through seven calls, verifies the HTTP 409 envelope
  and retained `40001` application code, and asserts no order/cart mutation.
- Seven isolated SQL suites passed: the new HTTP conflict contract,
  checkout/coupon/VAT/reporting, Moyasar finalization, coupon serialization,
  coupon branch scope, trusted quota structure, and trusted quota runtime.
  The separate coupon row-lock concurrency check passed.
- Customer Auth batch: **91 tests passed**, no skips/failures. New cases prove
  a single profile response, recovery from one 503 without a second password
  exchange, and the service-unavailable message. Existing staff/session,
  Apple, Google, email, phone, identity-linking and navigation tests passed.
- Follow-up checkout and authentication diagnostics batch: **94 tests passed**,
  including a wire-level HTTP 409 coupon response that retains `40001` and
  finishes after one request. Exact log:
  `.tmp/auth-recovery23-checkout-regression.log`.
- Scoped analyzer passed with no issues:
  `.tmp/auth-recovery23-analyze.log`.
- Debug Android build passed in **46.8 seconds**, producing
  `build/app/outputs/flutter-apk/app-debug.apk`. It was not installed over the
  user's app. The existing non-fatal image-compression Kotlin warning remains.
  APK SHA-256: `d6a1da8c65ce66f7c5f80514b4f47e8923f2c75ed8d0e6c1e20535bb491fd8ce`.
- Live public HTTP checks after recovery: branches 200 / 1660 ms, products
  200 / 1489 ms, featured products 200 / 1338 ms. Own-profile SQL read passed
  under authenticated owner RLS. These are observed separate checks, not an
  end-to-end authenticated sign-in claim.
- The queried post-deployment log window returned no matching coupon retry
  errors or `PGRST003` events. No new token/profile requests were recorded in
  that same window, so user-visible sign-in success is not established by it.
- Computer Use could not inspect the target runtime: the Chrome remote
  desktop window was minimized and the local emulator screenshot crop was
  outside the captured monitor. No credentials were read, entered or changed,
  no app window contents were manipulated, and no device install occurred.
  A concise asynchronous request asked the user whether login now succeeds.
- Production store/release configuration still lacks the live Moyasar public
  key described in the previous report. No provider/live configuration was
  changed to force a release build.

## Follow-up boundaries

Other Admin-specific RPCs still contain native custom `40001` raises. They are
outside this seven-function Customer incident fix and need their own scoped
transport audit or a verified PostgREST upgrade. Do not claim global platform
closure or a completed live financial journey from this recovery.

Evidence: ignored `.tmp/auth-recovery23-*` captures, SQL proofs, exact live
backups, deployment/readback, source tests, health requests and build logs.
