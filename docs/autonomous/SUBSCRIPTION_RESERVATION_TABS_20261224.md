# Subscription and reservation page tabs · 2026-12-24

## Requested behavior and scope

Customer My Subscriptions and My Reservations now have persistent top tabs in
the same underlined style as Orders. Pressing a tab or swiping horizontally
changes the content and selected label together. Arabic uses RTL ordering and
the corresponding swipe direction.

- Subscriptions: Plans / Products / Previous (الباقات / المنتجات / السابقة).
  Existing current-plan, recurring-product and historical subscription content
  moves into its matching panel. Status filtering and details route arguments
  remain unchanged.
- Reservations: My Reservations / Event requests (حجوزاتي / طلبات المناسبات).
  The former segmented selector is replaced; reservation/event cards, forms,
  quote responses, cancellation controls and filtering remain in place.
- Shared PageTabs extracts the existing Orders header style. Orders retains its
  Cubit selection behavior. SwipeTabs uses a disposable DefaultTabController,
  TabBarView and kept-alive panels; no package was added.
- Tabs remain visible during loading, empty and error states. Panels share the
  existing page request/state; tab changes do not fetch data. Tab selection
  survives subscription refresh; panel scroll positions survive tab changes.
- Reservations has one route-return refresh observer and one error listener
  outside the panels, avoiding duplicate listeners from retained pages.
- Minimum 48dp header targets, selected semantics, wrapping labels and reduced
  motion preference are supported. Existing tokens and localizations are used.

No database migrations, functions, provider configuration or business records
were changed for this UI task. Pre-existing workspace work was preserved.

## Observed validation

Final test command:

```text
flutter test --no-pub test/page_tabs_test.dart test/customer_reservations_tabs_test.dart test/my_subscriptions_page_test.dart test/orders_page_test.dart test/subscription_details_page_test.dart test/product_subscription_navigation_test.dart test/customer_reservations_error_redaction_test.dart --reporter expanded
```

**38 tests passed** in 11 seconds, `.tmp/tabs24-final-tests.log`. Coverage includes
tap/swipe synchronization in both directions at 320/900 widths and LTR/RTL,
2x Arabic text, scroll retention, subscription category/history placement,
selection retained on realtime refresh, no additional repository reads on tab
changes, Orders behavior, details navigation, refresh/disposal regression and
reservation error redaction.

`flutter analyze --no-pub` on the shared header, both pages, Orders adapter and
three affected test files: **No issues found**, 64.6s
(`.tmp/tabs24-flutter-analyze.log`). An earlier standalone `dart analyze` did not
finish and was stopped; it is not counted as a successful check.

`tools/build_apk.ps1 -DebugBuild --no-pub`: **built successfully**, Gradle 55.2s,
`.tmp/tabs24-build.log`. The existing flutter_image_compress_common Kotlin
Gradle migration warning remains; this was not a dependency upgrade task.

Installed with `adb install -r` on emulator-5554, package
`com.example.new_coffee`, keeping app data and the signed-in session. APK SHA256:
`7429225f96e1cacc303a31c10adaafea86812c4d6c436673dee3654da722c519`.
Previous installed APK was saved locally as `.tmp/tabs24-before.apk`.

## Native emulator evidence

English/light and Arabic/light were exercised on the installed APK. Fresh
UIAutomator dumps were required before tapping; a failed initial startup dump
was retried after the real UI appeared. Screenshots were inspected.

| Page | Observed behavior |
| --- | --- |
| Subscriptions EN | Existing pending-payment plan rendered; tap Products shows its empty state; swipe forward shows Previous; swipe back and tap Plans restores the plan. |
| Subscriptions AR | Same content and transitions; RTL forward/back swipes and rightmost initial tab work. |
| Reservations EN | Tap Event requests shows its empty message/action; reverse swipe returns to reservation overview/empty state. |
| Reservations AR | Same behavior with RTL tab order and reverse swipe direction. |

Ten saved UI dumps independently verified the selected semantics against the
expected panel (`.tmp/tabs24-native-results.json`). Representative captures:

- `.tmp/tabs24-subs-en-plan-ready.png`
- `.tmp/tabs24-subs-en-products-tap.png`
- `.tmp/tabs24-subs-en-previous-swipe.png`
- `.tmp/tabs24-subs-ar-plan-retained.png`
- `.tmp/tabs24-subs-ar-previous-swipe.png`
- `.tmp/tabs24-events-en-tap.png`
- `.tmp/tabs24-reservations-en-swipe.png`
- `.tmp/tabs24-events-ar-tap.png`
- `.tmp/tabs24-reservations-ar-swipe.png`

Process-filtered diagnostics: **0 Flutter/uncaught errors, 0 handled Failure
events**. Two Debug skipped-frame notices (88 and 34 frames) were observed;
release performance was not measured. `.tmp/tabs24-native-diagnostics.log`.

Original English/Light settings were restored and read back; left on Settings
(`.tmp/tabs24-restored-settings.png`). No purchases, renewals, reservations,
cancellations, quote responses, card changes, profile edits or sign-outs were
performed. Live history, product subscriptions, reservations and event requests
were empty for this account; populated history/product content was validated
with widget fixtures, not fabricated in Production. iOS/device and dark-mode
native runs were not performed for this change.
