# Transient checkout failure and global Popular ranking

Date: 2026-12-23. Existing Android emulator `emulator-5554`, package
`com.example.new_coffee`, authorized Supabase project `webzzasosevzymftgszn`.

## Reproduced causes

1. `CartCubit.load()` cleared `_serverSnapshot` before announcing any loading
   state. Resume/reconnect reloads retained ready-looking lines with a null
   server revision. Checkout's clean synchronization barrier returned without
   waiting for that read, so quoting emitted the generic failed marker. Once
   the read completed a subsequent quote succeeded. A controlled real CartCubit
   reload reproduced this exact transient marker before the correction:
   expected null, actual `failed`.
2. Home populated Popular using branch-scoped `get_featured`. The live Abo Sbela
   ranking contained one product. The existing global completed-sales ranking
   contained five products, including both online and POS order sources. The
   history had not disappeared. The selected price branch was incorrectly also
   being used to restrict the population that determined popularity.

## Corrections

- Announce cart refresh before invalidating its revision, preserve visible
  items and expose the entire pending snapshot lifecycle. Emit readiness after
  the in-flight read is released so the visible checkout can schedule its quote.
- Defer quoting while the cart snapshot/branch is loading, including when a
  reload starts during synchronization or an existing quote request. These
  cases do not set a failure marker. Genuine ready-cart failures retain the
  explicit retry path and bounded sanitized diagnostics.
- Checkout actions show loading during refresh; error text and Retry are only
  applicable after the required cart inputs are ready. Keep the saved branch
  name visible during a branch-list refresh.
- Populate Popular from `get_best_sellers(p_branch_id: null)` with its existing
  30-day/completed-order policy, followed by one bounded batch read of the
  current selected branch's priced products. Restore ranking order after
  hydration and omit unavailable/inactive/presentation-only responses.
- Separate Home's `popular` and `featured` state/readiness. Published featured
  grids retain `get_featured` and their existing admin semantics. Priced cards
  still wait for complete data; no unsold filler or fake prices were added.

## Production readback

Read-only RPC definitions confirmed that `catalog.get_best_sellers` aggregates
`orders.orders` plus `orders.order_items` without filtering order_source. Recent
completed rows include online and POS. Abo Sbela's branch-specific result has
one ranked product; global ranking has five. `catalog_products_by_ids` returned
all five with current Abo Sbela prices: Box French Toast 23, Madrid Cheesecake
20, Iced V60 - Ethiopian 15, Hot V60 - Ugandan 15, Matcha 16.

No migration, policy, function deployment or business-row edit was required.
The database already supports both the global ranking and branch price read.
Evidence: `.tmp/home-transition23-rpc-definitions.json` and
`.tmp/home-transition23-priced-ranking.json`.

## Observed checks

- The before-fix targeted reproducer failed with the transient `failed` marker:
  `.tmp/home-transition23-reproduce.log`.
- Final combined Flutter regression: **191 passed, zero failed/skipped**, exit
  0, 12 seconds, 15 files. Includes both refresh/quote race directions, genuine
  error retry suppression, cart isolation/identity/synchronization, checkout
  and payment, global ranking/order/prices, complete product skeletons and
  published sections. Log: `.tmp/home-transition23-tests-final.log`.
- Final targeted analyzer: no issues, exit 0, **30.5 seconds**.
  `.tmp/home-transition23-analyze-final.log`.
- Final Android Debug build: exit 0, assembleDebug **46.3 seconds**.
  `.tmp/home-transition23-build.log`. Existing non-fatal Kotlin plugin warnings
  remain. APK SHA-256:
  `dc8dbd2f30a00dd9a435df1f37ebe83d2df00f247db7ffbec6701f17f8be9a2b`.
- A cart-page fixture required its normal ToastificationWrapper once refresh
  correctly cleared and re-emitted a real load error. The fixture was corrected;
  production failure handling was retained.

The previous installed APK was backed up before replacement at
`.tmp/home-transition23-before.apk`, SHA-256
`bea653dfbc10bee3cdbb3196531afd6b7540e349c38717caa9e7bee9c002efa6`.
## Installed runtime acceptance

- `adb install -r` returned Success; app data/session were retained. Confirmed
  package lastUpdateTime **18:19:04** and cold process PID **2944**. No Flutter
  attachment/hot reload was used for acceptance.
- Home rendered multiple Popular cards. View more displayed all **five** ranked
  products, with prices **23 / 20 / 15 / 15 / 16**, images and categories.
  Captures: `.tmp/home-transition23-home.png` and
  `.tmp/home-transition23-popular.png`.
- Original cart stayed **one Box French Toast + one Cookie Warmer = 98**.
  Opening Checkout showed the selected branch and provisional total while
  loading, with no Retry/price-failure copy, then authoritative total 98 and
  enabled Continue.
- Sent Android Home while Checkout was current, then brought the existing
  task back to the foreground. This triggers the resume cart refresh. Captured
  the in-progress estimate/loading state with **Abo Sbela** retained and no
  Retry/failure copy; then captured confirmed 98 and enabled Continue. Bounded
  current-process diagnostics had **zero** quote-failure/BackendRPC lines.
  Captures: `.tmp/home-transition23-enter.png`,
  `.tmp/home-transition23-resuming.png`, `.tmp/home-transition23-ready.png`.
  The 45-second local recording is `.tmp/home-transition23-checkout.mp4`;
  runtime claims here are based on inspected screenshots/hierarchies and logs,
  not an assertion that every video frame was reviewed.
- Applied WELCOME: discount **9.80**, confirmed **88.20**, enabled Continue.
  Opened Payment Method and the actual STC Pay mobile form at **88.20 SAR**.
  No phone, OTP or card data was entered, no verification code requested, and
  no order/payment submitted. Left this empty STC form open.
  Captures: `.tmp/home-transition23-coupon.png` and
  `.tmp/home-transition23-payment.png`.

This fixes the specifically reproduced refresh race. It does not claim that
future genuine network/provider failures are impossible or remove their retry
and payment verification safeguards. Production release key configuration and
the isolated provider lifecycle remain outside this scoped acceptance.
