# Card payment rejection diagnosis · 2026-12-24

## Actual failed operation

The customer confirmed that the reported operation was the 686 SAR subscription
attempt created at 2026-12-24 19:24:28 UTC, provider payment reference
`4f99f04e-75dc-4e75-8057-039c19913923`. They also confirmed entering a real card
while expecting sandbox to accept it because no real funds were involved.

Read-only diagnostics against authorized Production `webzzasosevzymftgszn`:

- The Moyasar callback at 19:26:54 UTC had `status=failed` and the exact message
  `DECLINED: INVALID CARD OR NOT FOUND`.
- Its authenticated webhook receipt is `environment=sandbox`,
  `event_type=payment_failed`, processing outcome `processed`, reconciliation
  status `verified`, no processing failure class.
- `payment_transactions.status=failed`, linked to the reported subscription;
  no captured transaction was recorded for that attempt. Verification and
  target finalization returned HTTP200. This is an actual provider rejection,
  not a successful payment lost by a timeout or a local false success.
- The earlier provider_unavailable issue was written by reconciliation before
  card submission finished; it does not explain the subsequent explicit decline.
- Current migration ledger count was586. No migrations/functions, payment mode,
  provider credentials, existing terminal transaction states or subscription
  entitlements were manually changed for this task.

Moyasar's [test-card documentation](https://docs.moyasar.com/guides/card-payments/test-cards)
states that sandbox accepts its documented card scenarios; numbers outside the
list fail. The approved Visa fixture is `4111111111111111` and approved Mada
fixture `4201320111111010`, with a two-word name, future expiry, and three-digit
CVC. These are public synthetic fixtures, never actual customer card data.
[Authentication/environment documentation](https://docs.moyasar.com/api/authentication)
distinguishes test keys from live processing. No live-key switch was attempted.

## Client correction

- The card form now explains sandbox mode before entry, including that a
  Moyasar test card is required and no real money is charged. Live builds do
  not show this sandbox notice.
- The known invalid-card/not-found callback message is translated to a useful
  Arabic/English rejection message, with sandbox-specific guidance. Only the
  exact allowlisted message is mapped; arbitrary provider text is never echoed.
- The callback supplies a display hint only. The authenticated server result
  still controls success, pending and failure. A callback hint cannot override
  a server-confirmed paid or pending result.
- The rejection explanation and Retry action are centred together using the
  shared EmptyState; retry retains the existing fresh-reservation workflow.
- Native re-entry exposed a separate recovery defect: pending subscription
  details had only Check payment status, so leaving the declined card page
  removed the customer's path back to payment. Continue to Payment now opens
  the same unpaid subscription with its loaded plan price, without subscribing
  again or renewing it. A navigation guard prevents duplicate opens; loading,
  stale data, unavailable/invalid pricing and exceptions fail closed. The
  original status-check action remains available as a secondary button.
- A new 320px widget case exposed an independent card-preview overflow
  (20px with the app font): the fixed aspect ratio was too short for chip,
  masked number and holder details. A token-based minimum height, scaled with
  text, fixes it while preserving the normal-width ratio and motion lifecycle.
  A historical native FlutterError had no stack, so it is not asserted to be
  the same overflow or the cause of the provider rejection.

## Observed automated validation

90 tests passed in4s (`.tmp/pay24-complete-verified-tests.log`):

```text
flutter test --no-pub test/subscription_details_page_test.dart test/card_payment_decline_recovery_test.dart test/card_payment_cubit_test.dart test/card_payment_page_test.dart test/card_payment_preparation_recovery_test.dart test/checkout_payment_flow_test.dart test/payment_redirect_policy_test.dart test/payment_card_preview_test.dart --reporter expanded
```

Includes canonical server authority despite a misleading callback, safe unknown
message fallback, translated known decline, retry with a newly returned intent,
no automatic charge on retry, EN/light and AR/dark narrow layouts with enlarged
Arabic text, existing verification/cart/redirect contracts and preview motion
disposal, resuming the original pending subscription, duplicate-tap protection
and rejection of unpriced recovery. Earlier new-test runs failed on the narrow preview; those failures
were investigated and the final run above passed after the minimum-height fix.

The pre-update installed APK was backed up locally as `.tmp/pay24-before.apk`,
SHA256 `b9455cfe05ed209d5fe87708c908a05e3202d332d7794f4db87d73b4d0f68e39`.
This task preserves all prior uncommitted work and the signed-in session.

Final scoped `flutter analyze --no-pub` on9 affected source/test files:
**No issues found**,25.1s (`.tmp/pay24-complete-analysis.log`). An earlier concurrent analyzer did not finish
and was stopped; only the final completed run is counted.

Final `tools/build_apk.ps1 -DebugBuild --no-pub` succeeded, Gradle29.1s
(`.tmp/pay24-complete-build.log`). The existing Kotlin plugin migration warning
remains. Installed with `adb install -r`; SHA256
`170dbfe49f71a1305ca1c79bad6dbd0a1f440b1ee139c49eed5bf3cca2274dd7`.
Native cold launch retained the package/app data; Supabase initialization was
observed. Installed native EN/light inspection completed:

- Home restored the signed-in account; My Subscriptions still had exactly the
  two existing pending subscriptions. Opened the reported Love & Sip subscription.
- Continue to Payment and the original secondary status check rendered on
  details (`.tmp/pay24-pending-subscription-resume.png`).
- Verified saved Moyasar card count0 before opening the normal recovery form,
  so this navigation could not auto-charge a saved card.
- Continue opened the card form with blank inputs, explicit sandbox notice and
  authoritative686 SAR total (`.tmp/pay24-resumed-payment-form.png`, inspected).
- The normal app preparation reserved a fresh pending target attempt
  `6c699daa-30be-45c3-9588-359398340ebc` for the SAME subscription ID and686 SAR.
  The previous `4f99f04e...` transaction remained failed. No renewed/duplicated
  subscription was created and no card/provider submission was made by tools.
- Current-process diagnostics:0 Flutter/uncaught errors,0 Failure events,
  2 Debug skipped-frame notices. `.tmp/pay24-native-diagnostics.log`.

The customer was given the approved public Visa fixture, name Test User,
expiry12/30 and CVC123, and asked to complete the sandbox confirmation themselves
so the subsequent authoritative provider/database outcome can be checked.
That confirmation remains pending at this checkpoint. Do not capture input
screens or dump field contents while the customer is entering card information.

No successful provider transaction was fabricated. End-to-end success requires
the approved sandbox card and provider confirmation; passing widget fixtures
does not establish a newly successful live-provider payment.
