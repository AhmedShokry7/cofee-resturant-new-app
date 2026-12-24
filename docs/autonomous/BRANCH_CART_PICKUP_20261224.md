# Customer branch, cart intent, pickup and rejected coupon · 2026-12-24

Implemented in the installed Customer app and Production. **151** scoped tests,
final analysis and Debug build passed. Native checks covered cold restoration,
branch changes, clearing/adding a different product, pickup and rejected coupon
payment readiness. Initial baseline was **empty cart, Bathan** (the user had
completed a purchase before our first read). Temporary Box/Madrid test products
were removed. No order or payment was submitted by our tools.

## Scope and causes

- BranchCubit restored only a device preference or a sole branch. It now
  restores an account-scoped last choice (upgrades v1 once), otherwise chooses
  the nearest active real branch using bounded Geolocator location. Saved or
  manual choices supersede location; unavailable/denied location leaves manual
  choice available. A later guest preference cannot change the migrated choice.
- First branch selection explicitly merged old server lines into the visible
  cart. Two before-fix tests failed: clear + one new product; clear + restart +
  first branch. Cart now carries exact current intent, including an explicitly
  empty cart persisted across reopening. Preparation folds concurrent edits
  into the latest desired cart and drains pinned operations before mirroring.
  A third before-fix regression caught immediate startup clear vs cached
  unassigned intent; the local edit generation now gives that newer clear
  priority over cached entries too.
- Clearing a rejected coupon called removeCoupon and erased a valid base-price
  quote although coupon inputs remained unchanged. No quote-input listener
  restarted it, leaving payment disabled. Clearing unapplied text now preserves
  the server quote; removing an actually applied discount still invalidates it.
- Pickup previously offered 14 days and used phone-local calendar/time labels.
  One server response now supplies today's branch calendar bounds, configured
  slots, capacity and branch-local labels. Client rejects expired/past/out-of-
  day slots; server blocks new future-day reservations too.

## Authoritative pickup source

Admin **Branches → Pickup schedule** (`pickup_schedule_dialog.dart`) reads
`admin_pickup_schedule` and writes `admin_save_pickup_window` /
`admin_save_pickup_exception`. The real sources are
`core.branch_pickup_windows`, `core.branch_pickup_exceptions`, and branch
`time_zone`. General `core.branches.opens_at/closes_at` are separate reference
hours; they do **not** create pickup slots.

Fresh direct Production read: Abo Sbela has **0** pickup windows and no dated
overrides. Bathan has **6**, weekdays **0–5** (Sunday–Friday), 00:00–23:59,
15-minute step/preparation, capacity8. Both have general hours00:00–23:59.
The user explicitly requested configured pickup periods only; no fallback or
invented periods were deployed. No hours/windows/exception rows were modified.
At live readback Bathan had52 remaining slots today; both returned0 tomorrow.

## Production change and recovery

Authorized target `webzzasosevzymftgszn`, migration
`20261224071742_same_day_pickup_from_configured_windows`, ledger **584→585**.
Scope: replace available_pickup_days/slots and reserve_pickup_capacity; add
private core.pickup_windows_for_date and public pickup_schedule_today.
Existing function owners/ACLs preserved, private helper postgres-only, new RPC
authenticated/service_role only. All five definitions/owners/semantic ACLs
matched isolated expected output; pickup configuration hash unchanged.

Scoped backup `.tmp/branch-pickup24-live-backup.json`; checked-in rollback
`supabase/rollback/20261224071742_same_day_pickup_from_configured_windows.sql`.
Exact original function hashes restored in isolated Postgres, new functions
removed, migration reapplied and SQL regression rerun successfully. The SQL
test covers no invented windows, today's slots, no past/future dates, dated
closures, disabled/missing weekdays, reservation and full capacity. All fixture
writes rolled back; Production was never used for fixture testing.

Deployment postflight initially compared ACL strings in their stored order;
new RPC grantees had the same permissions in a different order. Independent
order-insensitive verification passed. No second deployment was needed.

## Observed verification

- Final scoped suite: **151 tests passed** (`branch-pickup24-final-tests.log`),
  including nearest/manual/account preference, cart intent/preparation race,
  reused coupon rejection + clear retaining authoritative quote, branch-time
  midnight expiry and valid empty pickup UI without Retry/future day picker.
- Final targeted `dart analyze` clean; final Debug build43.2s. Installed with
  `adb install -r` preserving session/cart, using tools/build_apk.ps1 public
  development configuration. Final APK SHA256:
  `1f95c0f5b87b293bbaecff81983657e490d4877138727f050e72c14ab24984c2`.
  Pre-task installed APK backup `.tmp/branch-pickup24-before.apk` SHA256
  `6873f292ca25bf9c8e82ed91e7d89f2a0773086512b9bfa24202d6bb9bff4ca9`.
- Real WELCOME refusal: "You have already used this coupon the allowed number
  of times". Continue remained clickable after refusal and after clear; opening
  Payment Method showed total23 and normal methods. Stopped before payment.
- Real Bathan today schedule showed Dec24 only and configured15-minute slots.
  Selecting a slot made Continue clickable. Switching to Abo preserved exactly
  Box1×23 and cleared old slot. ASAP restored payment readiness. A redundant
  Retry in a valid empty schedule was found and removed; native final-widget
  retest confirmed no Retry, no selectable future day and correct disabled
  scheduled submission until a valid slot is selected (ASAP remains available).
- Initial cold installed home retained signed-in session and Popular prices
  Box23/Madrid20/IcedV60 15. Screenshot artifacts `.tmp/branch-pickup24-*.png/xml`.
- Three cold rounds on the final-widget build restored Abo/Box23, Bathan/Box23,
  then Abo/Madrid20. After explicitly clearing Box and adding only Madrid,
  switching branches and reopening retained only Madrid1×20, confirmed quote,
  clickable Continue; no old Box returned. The last startup-clear guard build
  was then installed and the empty→Madrid→Bathan/Abo workflow reverified;
  `.tmp/branch-pickup24-last-before-restore.xml` confirms Abo/Madrid20 ready.
- Reused WELCOME on final-widget build: settled rejection XML
  `r2-rejection-settled`, clickable Continue, and `final-coupon-cleared` screenshot
  after clear. Initial "final-coupon-rejection" capture was still Checking;
  use the later settled XML for the refusal evidence.
- Startup/branch probes sometimes captured splash/loading before readiness;
  fresh reads after the response confirmed ready state. These probe assertions
  were not reported as successful immediate-load checks. Native XML snapshots
  do not prove the absence of a message in every video frame.
- Production logs07:23:15–07:35:15 UTC: snapshot24, pickup_today4, quote12,
  replace5 and coupon validation2 requests, **all200**; no REST failures or cart
  Postgres errors returned in that window. No claim beyond this observed range.
- Final local restoration before last cold check: empty entries0,
  pending_operations0, unassigned_intentfalse, account preference Bathan.
  `.tmp/branch-pickup24-delivered-state.json` (no credentials/customer IDs).
- Last actual force-stop/relaunch on APK1f95c0f5 confirmed Popular23/20/15 and
  empty Cart after its initial server-read loading state settled. Final evidence:
  `delivered-cold-home.png` and `delivered-cold-cart-settled.png/xml`. Local state
  was rechecked after this cold run: entries0/pending0, Bathan retained.
- Final log read07:30:24–07:42:24 UTC: snapshot33, pickup_today2, quote13,
  replace7 and coupon validation1, **all200**, no REST failures or cart Postgres
  errors in the returned window (`branch-pickup24-delivery-logs-summary.log`).
  Isolated Postgres cluster on56472 was stopped after verification.

Nearest location algorithm and manual-race behavior are covered by injected
tests. We have not cleared the real customer's preferences or location to fake
a first-use native GPS/permission run. Fresh password entry was not repeated
in this task. No claim of error-free behavior for every future network condition.
