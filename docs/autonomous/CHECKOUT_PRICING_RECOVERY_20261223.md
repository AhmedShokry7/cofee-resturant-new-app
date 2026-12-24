# Customer price, checkout and coupon recovery · 2026-12-23

**Operational follow-up:** this task's SQL-only checks missed PostgREST 14's
native `40001` infinite retry behavior and did not clear existing looping
requests. See [the later Auth/API pool recovery](AUTH_POOL_RECOVERY_20261223.md)
for the corrected transport contract, actual pool recovery and remaining limits.

The scoped database fix is committed on `webzzasosevzymftgszn` as
`20261223132014_stabilize_checkout_cart_quote`. Customer source changes are
local and require a new application build/run. Existing unrelated work was
preserved; nothing was committed or pushed in this task.

## Observed causes

- Production Postgres logs showed repeated SQLSTATE `40001`
  `cart_revision_conflict`. The live call chain was versioned `quote_checkout`
  → `quote_checkout_unversioned` → `quote_checkout_legacy` →
  `orders.replace_customer_cart`. Quoting replaced unchanged cart lines and
  advanced their revision, invalidating coupon checks and other quote calls.
- The isolated regression using the exact original live function failed with
  `unchanged quote advanced cart revision from 1 to 3`.
- `CartCubit.flushServerSync` resolved products and emitted a new cart even
  when there were no pending changes. This put catalogue network reads before
  every quote/coupon validation.
- Cart mutation and coupon application depended on a separate Edge preflight
  although both installed database paths enforce their own authenticated
  quotas. A timed-out coupon validation was also retried while the first RPC
  could still be running and holding the cart lock.
- Home rendered cached names/images as product cards with no commercial
  record. Featured products, whose RPC already returns branch prices, were
  delayed behind the larger product/image/review request.

## Changes

- Reuse the customer's locked active cart when its complete price-free line
  multiset matches. Keep authoritative repricing, VAT, delivery, availability,
  coupon capacity and final payment guards. Reject different lines with
  `40001`. Preserve the legacy first-cart path.
- Skip product resolution on a cart synchronization barrier with no writes.
  Retain actual mutation synchronization and explicit snapshot refresh.
- Call versioned cart/coupon RPCs directly; the database remains the quota
  authority. Do not automatically replay a timed-out coupon RPC.
- Apply coupons to the synchronized live cart and retain exact revision,
  branch, generation and line checks. A stale approval cannot advance a
  changed cart's local revision.
- Start featured loading independently and publish its complete response.
  Popular strips and published product grids use the existing skeleton until
  priced products arrive, rather than presenting cached partial products.

## Production change and recovery

- Fresh preflight ledger: 580 entries, ledger fingerprint
  `15006c0df1d492dd10c9bd4ee379119c`.
- Scope: replace **one function body**, plus one migration ledger entry.
  No business rows, orders, payments, balances, financial receipts or existing
  carts were edited by the deployment. No Edge deployment was needed.
- The exact live function backup is in
  `supabase/rollback/20261223132014_stabilize_checkout_cart_quote.sql`.
  Isolated rollback restored the normalized definition fingerprint
  `0294534bdb2ada07b4be0bf903396dde`; reapply restored
  `f979ef9d7947161d0bfa8aee389acb8a`. The rollback refuses unrelated later
  definitions. Migration ledger reconciliation is separate from this
  function-only emergency recovery script.
- Deployment used one transaction with ledger/body fingerprint preconditions,
  a 3-second lock timeout, a 15-second statement timeout, and a post-change
  fingerprint assertion. It did not use a broad migration push.
- Live readback: ledger 581 entries; the exact tested forward fingerprint;
  unchanged legacy ACL `{postgres=X/postgres}`; both database quota guards
  present. The public wrapper signatures and permissions are preserved.
- Read-only `anon` execution of `get_featured` for Abo Sbela returned one
  product, with a non-null price of 23.00 alongside the product data.
- Managed backup inventory returned no backups and PITR disabled. Recovery
  verified here is limited to the changed function definition; a full database
  restore was not performed or claimed.

## Verification and limits

- The final combined Customer run passed **194/194 tests** across 15 files,
  with no skips or failures, in 19 seconds. Earlier 133/60/94 runs are subsets
  or prior checkpoints and are not added to this total. Exact log:
  `.tmp/checkout-latency23-combined-flutter.log`.
- Scoped Dart analysis passed, including the final test/grid cleanup. Exact
  logs: `.tmp/checkout-latency23-analyze.log` and
  `.tmp/checkout-latency23-final-analyze.log`. `git diff --check` passed.
- Seven isolated SQL suites passed: checkout/coupon/VAT/Admin reporting,
  coupon redemption serialization, coupon branch scope, option pricing,
  Moyasar checkout finalization, trusted quota structural checks, and trusted
  quota runtime checks. The coupon row-lock concurrency check passed.
- Guarded rollback → reapply → checkout/coupon regression passed again.
- A fresh full-chain replay applied 602 migrations, then stopped at the
  pre-existing Production-shape-specific
  `20261223130000_restore_role_permission_grant_guard_live_definition.sql`
  precondition. This was not a successful full-chain run. The scoped checkout
  migration and behavior suites were verified separately on that isolated
  database with the exact captured live quote body.
- Four rendered cases passed: widths 390/840, English/LTR and Arabic/RTL,
  light/dark, and Arabic text scale 1.4. Both Popular and the published
  featured grid render placeholders without stale names or `Price updating`.
  Skeleton semantics are excluded. No device screen-reader session occurred.
- Development Debug Android APK built successfully in 45.1 seconds:
  `build/app/outputs/flutter-apk/app-debug.apk`; SHA-256
  `1e2588e2e326bc6596a648f201dbb5e53605bef34a4c216bd911649ff52d5942`.
  It was not installed over the user's existing app or published.
- Production build was rejected by the existing configuration gate: the
  live Moyasar public key is not configured in `.env.production`. Mode,
  enabled payment flag, and card/Mada selection passed redacted checks.
  Credentials and live-payment flags were not changed to force a build.
- No authenticated Production checkout/coupon execution, customer financial
  order, provider charge, or iOS/store build was performed. Local contracts
  and read-only live metadata do not establish an end-to-end provider journey.

Evidence: ignored `.tmp/checkout-latency23-*` logs, readbacks, recovery proof,
deployment SQL, and four PNGs in `.tmp/checkout-latency23-visual/`.
