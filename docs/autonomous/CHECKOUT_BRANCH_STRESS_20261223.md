# Customer cold starts and branch/coupon regression · 2026-12-23

This is historical fixed-cart stress evidence. Superseded for overall cart
mutation acceptance by [CART_MUTATION_REGRESSION_20261223.md](CART_MUTATION_REGRESSION_20261223.md).
The complete binary finished its three fixed-cart rounds, but its subsequent
Checkout reopen timed out; fresh user additions exposed real unpriced-bundle
and stale-read data loss paths. Do not resume the old98 fixture or claim the
whole app was stable based on these earlier rounds.

Latest checkpoint: the 94b33 binary's three standard rounds passed, but a
stricter pretyped-coupon test exposed cancellation during reordered server
hydration. The 7930f98 binary fixes this, but its first cold launch stopped at
the startup connection gate before Home and recovered on Retry. A bounded
second startup health probe is now added. Latest ten-file regression passes
158 tests. Complete binary 643a92e5 is installed; its three-round pretyped
acceptance is IN PROGRESS.
Earlier final-binary labels below refer to intermediate builds, not this last
startup/cart-comparison correction.

## Scope and discovered defect

User authorized adb testing on emulator-5554 and confirmed the emulator would
remain untouched. Required path: force-stop/reopen, enter Checkout as soon as
available, switch Bathan/Abo Sbela, apply WELCOME, and verify Popular/prices.
No order, payment, OTP or credential change is authorized or submitted here.

An initial cold run restored Bathan with both original items and total 98.
Switching to Abo Sbela then emptied the cart. This was a real application bug,
not a failed quote: setBranch reloaded device cache instead of carrying the
currently visible server snapshot. A freshly server-restored cart can have no
device cache. That empty cache was mirrored into the target branch.

The focused regression failed before correction (actual empty, expected two
lines): `.tmp/checkout-stress23-cart-reproduce.log`. CartCubit now reprices the
visible lines, invalidates prior branch loads, adopts the target revision,
computes versioned deltas, and persists even matching target lines. Identity,
branch-generation and server revision guards remain. New tests cover absent
cache and a stale cache with a newer server cart carried into an empty branch.

Restored the two original lines through normal app Add to Cart controls on
Abo Sbela: Box French Toast 1 × 23 and Cookie Warmer 1 × 75. Observed ready
Checkout with server-confirmed 98 and enabled Continue before acceptance.
No production schema/function deployment or privileged business-row edit was
performed in this pass; ordinary app cart actions write the authenticated cart.

## Observed local verification

- Final nine-file Cart/Checkout/Home regression: 149 passed, zero failed,
  12 seconds. `.tmp/checkout-stress23-tests-final.log`.
- Targeted CartCubit/race-test analysis: no issues, 86.2 seconds.
  `.tmp/checkout-stress23-analyze.log`.
- Android Debug build succeeded, assembleDebug 29.1 seconds. Existing non-fatal
  Kotlin plugin future-compatibility warning remains.
  `.tmp/checkout-stress23-build.log`.
- `adb install -r` returned Success, preserving app data and authenticated
  session. APK SHA-256:
  `c19407ee05b143d9d5520a9189ddea561b88b92d3043ca045945f6395f81de33`.

## Acceptance evidence

Do not count the earlier initial-branch harness
timeout, unexpected Favorites navigation, or the real empty-cart failure as
completed rounds. Intermediate artifacts are under `.tmp/checkout-stress23-verified/`.

The intermediate binary completed three full rounds: PIDs 19833 / 21878 /
24195; six WELCOME approvals, total 88.20 on both branches, and five correct
Popular prices per round. Read-only quote samples: 1184 / 1199 / 1307;
zero quote errors. All 84 semantic hierarchy checks had zero Retry. Maximum
sample gaps were 543 / 549 / 1105 ms. Checkout navigation was triggered as
soon as its UI controls were observed; elapsed cold-process start to entering
Checkout was 24.340 / 28.320 / 27.048 seconds in this Debug/emulator harness.
These are not representative release startup measurements.

The harness uses observed Android semantic controls plus read-only Dart VM
heap samples of quote state. Heap sampling is not a subscription to every
state emission, and UIAutomator reads are not a review of every video frame.
The completed final-binary acceptance below records the actual sample gaps.

## Early Apply race

During the first installed-binary rounds, an additional deterministic test
reproduced a coupon failure when Apply starts during an active cart read:
`applyCoupon` flushed writes but did not wait for the in-flight snapshot. Its
temporarily null revision was interpreted as a failed coupon. Before-fix log:
`.tmp/checkout-stress23-early-coupon-reproduce.log`.

Coupon application now waits for branch/snapshot readiness with the existing
request timeout, then rechecks request ownership, flushes and validates the
authoritative revision. Identity/branch cancellation and revision checks are
retained. Two tests cover background refresh and branch switching; neither
contacts coupon validation before readiness or emits a coupon failure.

The nine-file suite after this addition passed 151 tests in 24 seconds:
`.tmp/checkout-stress23-tests-latest.log`. Final binary acceptance uses
`.tmp/checkout-stress23-final-binary/`, with early Apply (no ready-total wait
between branch choice and coupon entry). Keep intermediate and final binary
results separate.

Final four-file analyzer passed with no issues in 109.7 seconds:
`.tmp/checkout-stress23-analyze-latest.log`. Final Debug build succeeded in
59.4 seconds; `.tmp/checkout-stress23-build-latest.log`. Installed with
`adb install -r` Success. Final APK SHA-256:
`94b33bc16ec6f629b6cbce380d5ef98dc5eb42aca89fb4e114c80edfd365ccb2`.

## Readiness-only installed binary: three completed rounds

Confirmed package update time 18:59:25. No Flutter attachment or hot reload.
All three force-stop/new-process cycles completed with the original two-item
cart, authoritative 98, Bathan and Abo Sbela selection, WELCOME twice per
round (six approvals), discount 9.80 and authoritative 88.20. Continue was
enabled after each approved quote. Every round returned Home and opened
Popular/View more: Box French Toast 23, Madrid Cheesecake 20, Iced V60 -
Ethiopian 15, Hot V60 - Ugandan 15, Matcha 16, in the expected rank order.

| Round | PID | Start to Checkout | Quote samples | Max sample gap | Quote errors |
| --- | --- | --- | --- | --- | --- |
| 1 | 26453 | 41.939 s | 775 | 470 ms | 0 |
| 2 | 28119 | 25.137 s | 782 | 468 ms | 0 |
| 3 | 29815 | 28.430 s | 807 | 447 ms | 0 |

The timing includes Debug cold start and UIAutomator observation/interaction;
it is not a release-performance result. All 62 semantic hierarchy checks
reported no Retry, price-failure or Price updating text. All 2364 read-only
Checkout-state samples reported no quote error. There were zero harness
failures; `.tmp/checkout-stress23-final-binary/summary.json` and
`.tmp/checkout-stress23-final-binary.log`, process exit 0.

Inspected final round coupon and Popular screenshots. Both lines/prices,
WELCOME, discount, final total and enabled Continue are visible; all five
Popular products/prices are visible without truncation of their titles.
Artifacts: `cycle-{1,2,3}-{Bathan,Abo-Sbela}-coupon.png`,
`cycle-{1,2,3}-popular.png`, and `cycle-{1,2,3}.mp4` in the final-binary folder.
Videos are retained as evidence; no claim that every recorded frame was
reviewed. The extra pretyped-coupon runtime overlap check is still pending.

## Reordered server cart during early Apply

The extra pretyped run did overlap application with an active branch snapshot
read (observed `applying=true`, `cartReading=true`). It then returned to Apply
without a coupon approval or error and timed out. The two products/quantities
were unchanged, but Bathan restored Cookie Warmer before Box French Toast.
The order-sensitive cart signature treated that presentation reorder as a
cart edit and cancelled the in-flight coupon. This was an application failure;
zero quote errors alone did not establish a successful coupon attempt.
Artifacts: `.tmp/checkout-stress23-pretyped/` and corresponding `.log`.

A deterministic test with the actual Cart-to-Checkout change listener and
reversed server lines reproduced the cancelled approval before correction:
`.tmp/checkout-stress23-reorder-reproduce.log`. Cart comparison now sorts a
copy by stable line identity before including its quantities. Display order
is preserved. Branch, line identity, quantity and server revision fences are
retained, so real cart edits still cancel stale approvals.

The nine-file Cart/Checkout/Home suite now passes 152 tests in 14 seconds;
`.tmp/checkout-stress23-tests-accepted.log`. Debug build succeeded in 34.0
seconds; `.tmp/checkout-stress23-build-accepted.log`. New APK installed with
data/session preserved, SHA-256:
`7930f98c48908e7a648fb4e439687bd8e8f03db3cc15ca3bf237b9ba403f9ba7`.
Final pretyped evidence will be under `.tmp/checkout-stress23-accepted/`.

## Startup preflight during the stricter rerun

The first 7930f98 launch showed StartupGate's connection error before Home;
the harness correctly aborted and did not count a round. Supabase initialization
had not logged its configured/init messages. Clicking its observed Retry
immediately produced configured=true and completed Supabase initialization.
The exact first HTTP/socket failure type was not recorded, so do not label it
a proven DNS, TLS or database exception. Emulator DNS/ping worked afterwards.
Read-only Production pg_stat_activity inspection found zero active client
requests and zero coupon requests older than 30 seconds; no backend was stopped.

The startup probe previously allowed one credential-free HTTP health request
with a three-second bound. It now permits one additional bounded attempt before
declaring unavailable (at most six seconds of request waits). Persistent DNS
and server failures still return unavailable; the existing startup timeout and
explicit error/retry UI remain. No backend security check was bypassed.

The transient-failure regression failed before this change:
`.tmp/checkout-stress23-startup-reproduce.log`. Latest ten-file regression
passed 158 tests in 12 seconds, including permanent DNS/server failure bounds,
explicit startup failure/retry/timeout and the prior Checkout/cart/Home cases.
Log: `.tmp/checkout-stress23-tests-complete.log`. The first 7930f98 aborted run
is preserved in `.tmp/checkout-stress23-accepted/`; complete-binary artifacts
will use `.tmp/checkout-stress23-complete/`.

## Complete build verification

Final targeted six-file analysis passed with no issues in 116.4 seconds;
`.tmp/checkout-stress23-analyze-complete.log`. Debug APK build succeeded in
30.2 seconds, `.tmp/checkout-stress23-build-complete.log`; existing Kotlin
plugin future-compatibility warning remains non-fatal. `adb install -r`
returned Success after a force-stop; app data/session preserved. Confirmed
package update time 19:14:38. APK SHA-256:
`643a92e51f3a85ba344ae929d3e8b7a66798a3cf0a3369e5a4e7477235ce5b2e`.

Read-only VM heap inspection and UIAutomator add load to a Debug process.
Startup timing and the isolated initial connection failure were observed
under this instrumentation, not on an uninstrumented production device. The
startup failure's exact transport cause was not captured. Do not infer a
production outage, DNS/TLS defect, or performance improvement from this run.

Runtime matrix: actual Android emulator, English, light theme, normal text,
physical screenshot 1344 × 2992; cold restore, cart refresh, branch change,
coupon loading/approval and Popular. This pass does not rerun dark/expanded
rendering or submit a payment. Existing focused Home widget fixtures include
Arabic, enlarged text and compact/expanded constraints.
