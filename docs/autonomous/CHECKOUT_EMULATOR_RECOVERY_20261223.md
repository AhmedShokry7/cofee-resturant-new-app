# Customer checkout recovery on the actual emulator

Date: 2026-12-23. Authorized production project: `webzzasosevzymftgszn`.
This is the latest continuation of the pricing and API-pool incident reports.

## Remaining causes

- Missing branch selection and an in-flight branch cart load were treated as
  failed price requests. The failed signature then prevented the ready cart
  from requesting its actual quote.
- A failed initial branch read left an empty, disabled selector. Reloads could
  overlap, and an older failed response could overwrite a newer selection.
- Switching to a branch with identical cart lines retained the previous
  branch's server revision.
- The first branch selection replaced visible branchless items with an older
  saved server cart. This was observed during runtime verification: Box French
  Toast disappeared from the original two-item cart.

## Changes

- Wait for a selected branch and a ready cart before quoting. Missing inputs
  clear obsolete quote state without recording a server failure.
- Make the bottom action open branch selection when needed. Permit recovery
  of an unavailable branch list, bound its request to eight seconds, coalesce
  overlapping loads and fence stale failed responses.
- Fence branch cart transitions and always adopt the target cart revision.
- Carry visible branchless quantities into the first branch through the
  existing persisted, idempotent mutation queue. Matching lines use the larger
  quantity rather than being added twice; independent server lines remain.
- Keep authoritative quote, cart revision, coupon and final-payment checks.
  The two earlier production function migrations remain applied. No additional
  schema/function deployment was needed in this continuation.

## Actual emulator acceptance

The user confirmed Android on Windows and explicitly authorized adb to test
branch/coupon controls without completing a purchase. Native capture had
failed; adb was used only after this authorization.

- Device: `emulator-5554`; app: `com.example.new_coffee`.
- Attached to the existing development app, hot restarted, then hot reloaded
  the cart fix. No replacement installation, app-data clearing, password
  extraction or sign-out occurred. The existing customer session restored.
- Home showed Box French Toast with its price **23**, without `Price updating`.
- With no branch, the checkout action opened branch choices without a false
  server-price failure. Selected the user's original branch, **Abo Sbela**.
- Restored the original dropped Box French Toast through its Home Add to Cart
  control. Verified exactly one Box French Toast (**23**) and one Cookie Warmer
  (**75**), authoritative total **98**, and an enabled Continue to Payment.
- Applied **WELCOME** once. Observed approved discount **9.80**, authoritative
  total **88.20**, and an enabled Continue to Payment. The first hierarchy
  capture at 2.77 seconds still showed Checking; a later capture showed
  approval. This is functional evidence, not a precise latency benchmark.
- Continue opened Payment Method displaying **Total to pay 88.20**. Returned
  to Checkout with both items, the coupon and authoritative total retained.
  Did not activate Confirm Payment or create an order/charge.
- Read-only production activity inspection after application reported **zero**
  authenticator coupon backends active longer than ten seconds.
- Detached the additional Flutter session using `d`, leaving the original IDE
  run and the app available. The final screen is Checkout with WELCOME applied.

Screenshots (local, ignored): `.tmp/checkout-branch23-home.png`,
`.tmp/checkout-branch23-ready.png`, `.tmp/checkout-branch23-coupon.png`,
`.tmp/checkout-branch23-payment.png`, `.tmp/checkout-branch23-final.png`.

## Verification

- Final combined Flutter run: **127 passed, zero failed/skipped**, exit 0,
  eight seconds, across seven files. Covers branch retry/selection in Arabic
  and English, stale loads, cart branch revisions, first-branch adoption,
  cross-device mutations, quote readiness and payment navigation guards.
  Log: `.tmp/checkout-branch23-final-tests.log`.
- Debug Android APK build passed, exit 0, Gradle assembleDebug **41.2 seconds**.
  Log: `.tmp/checkout-branch23-debug-build.log`. Non-fatal plugin Built-in
  Kotlin compatibility warnings remain. This build was not installed because
  the existing development app had already loaded the source fixes.
- Final targeted analyzer passed with no issues, exit 0, **19.0 seconds**.
  Log: `.tmp/checkout-branch23-analyze-final.log`. `git diff --check` passed.
- Debug APK SHA-256:
  `ecaa8735b1ff0a0b156ae8824f90dd3f4755a14266fd9bc0065577a9913b9d5c`.
- Additional Flutter attachment exited after detach; adb confirmed the same
  app PID remained alive. Earlier failing test-fixture compilation (missing
  image argument) and a cart brace lint were corrected before these final runs.

Production release packaging still requires the authorized live Moyasar public
key in the existing configuration process. No payment credentials or payment
mode flags were changed. A new password-login attempt, real payment/provider
journey and iOS/store release are outside this runtime acceptance evidence.
