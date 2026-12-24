# Customer cold start, sign-in and Payment screen

Date: 2026-12-23. Target: Android emulator `emulator-5554`, package
`com.example.new_coffee`, authorized Supabase project `webzzasosevzymftgszn`.

## Findings and boundaries

- The installed APK had lastUpdateTime **16:35:48**. Earlier source corrections
  were loaded through Flutter attach/restart/reload; that did not replace the
  installed cold-start binary. Backed up that APK locally and installed the
  updated Debug APK with `adb install -r`, preserving application data.
  The first replacement was confirmed at **17:31:54**.
- The user's failed screen was the STC Pay preparation path. The corresponding
  recorded `moyasar-prepare-payment` invocation at **14:25:48.673 UTC** returned
  HTTP **200**, execution **5291 ms**. Its database reservation returned 200.
  The original client exception/response body was not retained. These facts do
  not establish a decoding error or a failed server reservation.
- Confirmed a client display defect: STC suppresses the shared payment error
  because its submitted form handles inline errors, but the preparation failure
  branch rendered only Retry before any form existed.
- A new password login was tested by signing out through the app. The user
  entered the password directly and reported success. Observed the authenticated
  Home afterward and gateway `/auth/v1/token` HTTP **200** at **14:34:33.169 UTC**.
  No password was read, recorded, reset or supplied programmatically.
- Rechecked the visible Home price **23**, original cart **23 + 75 = 98**,
  restored branch **Abo Sbela**, explicit branch picker, and WELCOME discount
  **9.80**, authoritative total **88.20**.
- Selected STC Pay and opened its actual preparation/form flow. Observed the
  amount **88.20 SAR**, mobile field and Send verification code. No phone,
  card, OTP or provider payment submission was entered or activated.

## Incremental source corrections

- Preparation failures now show a localized explanation beside Retry for
  STC Pay and cards, with a semantic live region and scrollable error content.
  Other payment-stage errors keep their existing handling. Retry still uses
  the current quoted draft and server reservation; no financial guard was
  relaxed.
- Record only the preparation exception's runtime type through SafeDiagnostics.
  Do not emit provider/database bodies or card/customer data into diagnostics.
- Preserve the app text theme inside the SDK Material boundary. Constrain STC
  header/security text to wrap, and give the card preview more height when
  system text is enlarged. These correct overflows found in the recovery tests.

## Verification evidence

- Final focused payment run passed **72 tests, zero failures/skips** in nine
  seconds across seven files. Includes six Arabic/English phone/wide recovery
  cases, card/STC paths, large text, card preview, stalled preparation,
  idempotency, recovery, environment checks and checkout payment guards.
  Log: `.tmp/payment-restart23-tests-final.log`.
- Controlled timeout fixtures prove a single explicit retry refreshes the draft
  and opens the form; no saved-card charge or verification is invoked by those
  fixtures. They are not provider integration tests.
- Six failure captures: `.tmp/payment-restart23-visual/`. Inspected English
  390, Arabic 390 at scale 1.4 and Arabic 840 inside the dedicated payment theme.
  The payment theme intentionally stays ivory even under the dark app fixture.
- Actual authenticated screenshots: `.tmp/payment-restart23-coupon.png` and
  `.tmp/payment-restart23-stc.png`.
- Final targeted analyzer passed with no issues, exit 0, **87.0 seconds**.
  Log: `.tmp/payment-restart23-analyze-final.log`.
- Final Debug APK build passed, exit 0, assembleDebug **44.0 seconds**.
  Log: `.tmp/payment-restart23-build-final.log`. Non-fatal plugin Kotlin
  compatibility warnings remain. Final APK SHA-256:
  `1b940aaac178f11dde264fe0704c4078a3174374e86a25621d3645d17ee23357`.
- Installed this final APK with `adb install -r` (Success); confirmed package
  lastUpdateTime **17:45:35**. No Flutter attachment was running. First cold
  launch PID **20165** restored the customer, Home price **23**, and cart badge
  **2**. Screenshot: `.tmp/payment-restart23-cold1.png`.
- Forced the app to stop again and confirmed no app PID remained before
  launching. The second cold process, PID **20733**, restored the same account,
  Home price **23** and exactly one of each original cart product (total **98**).
  Checkout retained **Abo Sbela**. Applied WELCOME and observed confirmed
  **9.80** discount / **88.20** total and enabled Continue.
- From this second cold process, STC Pay preparation opened the real mobile
  form with **88.20 SAR**, no Retry, and no matching failure diagnostics in
  the bounded current-process log. Its preparation returned HTTP **200** at
  **14:48:18.922 UTC**, execution **5254 ms**. Readback:
  `.tmp/payment-restart23-final-prepare.json`.
- Final screenshots: `.tmp/payment-restart23-final-checkout.png` and
  `.tmp/payment-restart23-final-stc.png`. Left the app on its empty STC mobile
  entry form. No Flutter attachment/hot reload was used after installing this
  final binary. The direct user password login used the prior intermediate
  APK with identical Auth source; final cold launches verified its session
  persistence, not an additional password attempt.

No migration or Edge Function was deployed in this continuation. Production
access was read-only diagnostics plus normal app cart/quote/coupon and payment
preparation/recovery requests. No order, charge or coupon redemption was created
by testing. Pending preparation reservations are not completed payments.
Production release packaging still requires its authorized live Moyasar public
key; no credential or payment mode was changed to bypass that gate.

References used for operational diagnostics: [current Supabase log querying](https://supabase.com/docs/guides/observability/advanced-log-filtering)
and [the Management API logs endpoint migration](https://supabase.com/changelog/48235-migration-of-supabase-management-api-logs-all-analytics-endpoint-to-logs-endpoint).
The removed `logs.all` returned 410; subsequent diagnostics used the documented
`logs` endpoint with bounded ClickHouse queries.
