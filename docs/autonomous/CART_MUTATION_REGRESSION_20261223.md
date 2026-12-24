# Active Customer cart mutation regression · 2026-12-23

Latest checkpoint: the two reproduced causes are corrected in Production and
the installed Customer APK. **139** Cart/Checkout tests, final targeted
analysis, Debug build, isolated SQL contract and exact restore/reapply passed.
Actual bundle additions, quantity/resume, both branches/coupon, mutated-cart
cold restore, removals/original-cart cold restore and Popular were observed
successfully. Current final state: original Madrid Cheesecake 1×20, Abo Sbela,
server-confirmed Checkout 20, enabled Continue, zero pending local operations.
No order/payment was submitted by our tools. These are scoped observed results,
not a claim that every application path or future network failure was tested.

User supplied fresh screenshots at 19:52–19:53: Box French Toast 23 plus
Love & Coffee 46 (69), cart-sync failure toast, then only Box 23 and failed
Checkout quote/Retry. Do not claim resolved based on earlier fixed-cart rounds.
The old stress harness is stopped (it had completed three fixed-cart rounds,
then timed out reopening Checkout; no final ready capture). Latest task is to
fix product/bundle additions, pending writes, reloads, quote and coupon.

Current installed APK was independently replaced after our 19:14 build:
package update 19:55:37, current PID initially 26212. Backup pulled before any
replacement: `.tmp/cart-regression23-before.apk`, SHA-256
`b892c91cf7e1c91438f57de5201ccde715d5ad6f749db8d3b6b6762b59829549`.
Preserve all new theme/checkout/prefetch/other app changes now in git status.
Read-only current screenshot showed Abo Sbela + Madrid Cheesecake 20 ready;
the user has changed the cart since their screenshots. Do not overwrite it
with our old Box/Cookie 98 fixture. No current-task taps except an earlier
startup Retry; no purchase/order/payment created by our tools.

## Proven client defect and current patch

Two before-fix tests failed: background load replaced a locally added unsent
product; an addition during fetch was replaced by the older response.
`.tmp/cart-regression23-reproduce.log` (both actual one line, expected two).
CartCubit `_load` read server state without draining pending durable changes,
and `_restorePendingMutations` cleared/recreated an active queue on every load.

Current uncommitted CartCubit patch (after preserving all previous work):
- replay pinned idempotent pending operations before a server reload;
- keep local lines/error when a write remains unacknowledged;
- local edit generation prevents an in-flight read overwriting a newer edit;
- restore durable operations once per identity, merging any early live ops;
- reset queue ownership on actual identity transition.
Initial targeted Cart tests passed **36/36** in one second:
`.tmp/cart-regression23-cart-tests.log`. Save-failure/unknown-ack tests,
targeted Checkout tests, analysis/build and installed mutation acceptance were
then completed as recorded below.

## Proven Production failure

Management logs use the ClickHouse `/analytics/endpoints/logs` endpoint, not
`logs.all`. Script `.tmp/cart-regression23-logs.mjs` reads token internally and
prints only a sanitized summary. Initial incident evidence is retained in
`.tmp/cart-regression23-logs-summary.log`; later post-fix query output is
`.tmp/cart-regression23-postfix-logs.json` and corresponding summary log.
At **16:52:25–16:53:45 UTC** (19:52–19:53 local), seven `replace_cart_versioned`
requests failed HTTP 400 / SQLSTATE 23514:
`orders.upsert_cart_item`: `bundle b8ac3293-c279-4177-b9c5-b2269f75c211 has no price`.
Also two definite revision conflicts expected=5 / actual=0 at 16:59:24–26 UTC.
Do not conflate those 409s with the hard unpriced-bundle rejection.

Live catalog bundle b8ac... is active, name Coffee Lover💖, `bundle_price=NULL`.
NULL intentionally means automatically priced from components; local migration
`311_loyalty_auto_priced_bundle_rewards.sql` documents that existing policy,
and is live under ledger version **20261219180713**. However, live
`orders.upsert_cart_item` and `orders.reprice_cart_before_moyasar_snapshot`
still reject NULL prices. Need align those two cart write/reprice functions
with the existing automatic price contract, preserving explicit positive
prices and all availability/component/option/identity/revision protections.
Do not invent or store a hard-coded 46 price, or change catalog/business rows.

Evidence:
- `.tmp/cart-regression23-live-defs.json` — replace/get cart functions/tables.
- `.tmp/cart-regression23-cart-backend.json` — snapshot/unlimited replacement.
- `.tmp/cart-regression23-bundle-definition.json` — upsert/reprice and live row.
- `.tmp/cart-regression23-bundle-contract.json` — inner repricer and ledger.

Historical pre-deployment checkpoint (now completed; see below). Before applying:
verify target/ledger/scope, back up exact two definitions + owner/grants/hashes,
prepare a guarded forward migration using CLI naming if available, test real
cart-save/reprice/quote/coupon contract in isolated PostgreSQL, prove restoring
the backup and reapplying. Portable PostgreSQL 17.12 is available at
`.tmp/postgresql-17.12-portable/pgsql/bin/`; older full fixture replay data under
`.tmp/db-replay-migration-catchup-20261208/data/` may be reusable by copying
only after confirming its server is stopped/cluster shut down. Do not touch
another live local cluster. Supabase skill was read and docs/changelog fetched.

## Acceptance requirements (completed below)

Test actual bundle addition, quantity edits/removal, rapid navigation,
background refresh while saving, cold restore, both branches, coupon and
Popular. Preserve/restore the current user's cart, not the obsolete 98 fixture.
No payment/order/OTP submission. Previous all-channel Popular/snapshot fixes
and their passing rounds remain valid limited evidence, not mutation acceptance.

## Database correction and verified recovery

CLI 3.4.0 generated
`20261223172306_support_automatic_bundle_prices_in_carts.sql`. It changes only
the two inspected pricing functions. NULL automatic prices and attribution
now use the selected branch's canonical `resolve_product_base_price` results;
explicit positive bundle prices retain the existing allocation. Unavailable,
unpriced or missing components still fail; identity, date, options, complete
quantity, revision/idempotency and security boundaries remain.

All four active catalog bundles currently have NULL automatic prices.
Coffee Lover's component base total is 50; the user's visible Love & Coffee
is another bundle (`9d5b6777-6157-48b0-a692-5bfba0542d2d`), base total 46.
Do not conflate their names or invent a fixed price. The logged Coffee Lover
failure can block later durable queued writes; no catalog rows were edited.

Isolated cluster copied only after checking the source server was stopped and
cluster state shut down. Bound to 127.0.0.1:56472 under
`.tmp/cart-regression23-pg/`. Bootstrapped versioned-cart protocol from the repo,
added the later contact_phone fixture column locally, and restored exact live
pricing definitions plus wrapper. No Production data was copied or tested.

`automatic_bundle_cart_pricing_test.sql` failed before the fix with the same
23514 NULL-price error, then passed after correction: automatic 46 + standalone
23 = 69, receipt replay without revision/quantity duplication, quote 69,
coupon discount 6.90, explicit bundle 35 + 23 = 58, two automatic instances
plus standalone =115, branch override changes total to100 and component unit
to18, and unavailable/membership/incomplete guards. All fixture writes roll
back; no order is created. Corrected one fixture-only quantity edit to update
line_total consistently with the existing table constraint.

Guarded recovery restored both exact pre-change definitions, owners and ACLs;
reapplied and reran the SQL contract successfully. Logs:
`.tmp/cart-regression23-bundle-before.log`, `bundle-after.log`,
`guarded-restore.log`, `guarded-reapply.log`, `bundle-reapply.log` (same prefix).

Production target/ledger and scoped function hashes were read immediately
before applying. The transaction rechecked ledger hash and both original
function hashes, altered only definitions and inserted its new ledger row.
Postflight verified expected hashes:
- upsert: `66103eda288e227eff28ae5647c0768b`, postgres owner, authenticated
  execute retained and no PUBLIC/anon execution added;
- inner repricer: `3c86747b6aca051b339535aaa8a7da14`, postgres-only execution.

Artifacts: `.tmp/cart-regression23-live-function-backup.json`,
`new-function-hashes.json`, `deploy-preflight.json`, `scoped-deploy.sql`,
`deploy-result.json`, `live-readback.json` (same prefix). Forward migration and
guarded rollback are in the repository. No Edge deployment, catalog/cart row
edit via privileged SQL, or financial write occurred.

## Client verification update

Four new races/recovery cases now cover unsent addition before reload, edit
during read, failed save/reload/recovery retaining both lines, and unknown
acknowledgement replay without quantity duplication. Seven-file Cart/Checkout
regression passed 139 tests in 13 seconds; `.tmp/cart-regression23-client-tests.log`.
First analyzer found five brace-style infos; corrected them without changing
behavior. Final Debug build passed in30.8s with existing non-fatal Kotlin
plugin warning. APK SHA-256:
`e7d165139bdac96a63bd9c753175d2033e386373e14f5395f77c665d71965670`.
Final observed analyzer and installed acceptance outcomes follow.

## Final installed mutation acceptance

- Final Flutter targeted analyzer: no issues,87.9s after waiting for the SDK
  lock; `.tmp/cart-regression23-analyze-final.log`. Direct Dart fallback also
  returned No issues, `.tmp/cart-regression23-dart-analyze.log`. Format/diff
  checks passed. Final build30.8s and `adb install -r` Success were observed;
  authenticated app data retained. No attach/hot reload used for acceptance.
- Baseline immediately before this test was Madrid Cheesecake1×20/Abo Sbela.
  Added **Love & Coffee46** using its real Home bundle Add control: Cart66,
  server-confirmed Checkout66 and enabled Continue. Then added the originally
  rejected **Coffee Lover50**: three cart wrappers total116.
- Increased Love & Coffee to2 and immediately sent Android Home/resumed the
  task to exercise a save with a background reload. Both bundles remained;
  total162 (92+50+20). Checkout confirmed162. WELCOME approved16.20, final
  **145.80**, Continue enabled. Switched to Bathan; same products/quantities,
  confirmed162 and the same successful coupon result.
- Force-stopped/reopened with both bundles still present: PID14187,
  cold script passed5 hierarchy checks in20.239s; original/bundle wrappers and
  quantities retained, Checkout162 ready. Artifact folder
  `.tmp/cart-regression23-runtime/`, `added-bundles-result.json`.
- Removed both test bundles through observed decrement controls, retaining
  the original Madrid line. Bathan confirmed20; switched back to Abo Sbela
  and force-stopped/reopened during the return/sync lifecycle. PID15767,
  passed7 hierarchy checks in25.901s: only Madrid1×20, Abo restored,
  server-confirmed20 and enabled Continue. Removed bundles did not resurrect.
  `restored-original-result.json` in the same runtime folder. The first cold
  harness invocation raced Android pidof before process creation, checked no
  UI and was not counted; the harness now waits for process creation.
- Reopened Popular/View more after cold restore and asserted all five exact
  labels/prices:23/20/15/15/16. Capture
  `.tmp/cart-regression23-popular-verified.png`. An incidental Categories
  initial stale/loading notice later resolved to priced products; no Categories
  change was made in this scope.
- Final page is Checkout/Abo Sbela, Madrid1×20, Total20, Continue enabled.
  Read-only device cart check: one matching original product/quantity and
  **zero pending operations**. Captured
  `.tmp/cart-regression23-final-checkout.png` and restored-cart screenshot.

Post-fix log window17:33:59–17:45:59UTC: cart snapshot25×200, replace_cart8×200,
quote13×200, coupon2×200, zero matching PostgreSQL cart errors. All eight
normal app cart writes in the acceptance window succeeded. Two unrelated
`record_customer_event` telemetry requests returned400; do not claim all APIs
were error-free. They did not block cart/quote/coupon operations.

Inspected the bundle coupon and final Checkout screenshots. With three rows,
the coupon's final total is below the initial scroll viewport;145.80 was
verified through the live semantic hierarchy, not claimed visible in that
initial screenshot. Final one-line Checkout and Love+Madrid66 captures show
their totals and enabled action. Video `.tmp/cart-regression23-mutations.mp4`
retains the first180s of mutation testing; not every frame was reviewed.
No claim that sampling rules out every possible transient error.
