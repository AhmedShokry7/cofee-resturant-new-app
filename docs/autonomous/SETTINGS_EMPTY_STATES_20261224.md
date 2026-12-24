# Settings, centred empty pages and subscription refresh · 2026-12-24

User requested a centred Settings photo, neutral outlined preference/shortcut
cards, and consistent centred empty messages/actions, particularly saved cards.
They also supplied a realtime subscription FlutterError at framework.dart1206.

## Implementation

- SettingsHeader is a centred photo/name/email/help column. Preserved photo
  replacement and all existing account metadata; did not change the separate
  profile-edit form. Photo native bounds534–810 on a1344px screen: centre672.
- Theme/language, order/loyalty/coupon shortcuts, section badges and profile
  menu icon surfaces now use neutral theme roles. Preference/shortcut cards
  have subtle borders; light/dark roles and RTL remain dynamic.
- Shared EmptyState accepts an action widget, centres the entire message and
  action group in bounded page space, constrains reading width, and scrolls
  on short screens/large text. Unbounded inline uses retain their compact form.
- Saved cards, addresses, notifications, fully empty subscription overview and
  empty event-request tab use that same full-page composition. Existing content,
  failed reads, retry, navigation, history and save reconciliation are preserved.
  Native visual review found a duplicate '+' on Add card (text already includes
  one); the redundant leading icon was removed and recaptured.

## Subscription error cause

`setState(() => _load = next)` returns the assigned Future. Flutter's exact
framework line1206 rejects a Future returned by its callback. The state update
now uses a synchronous block, while async work stays outside it. Refresh ignores
late callbacks after disposal and retains the single in-flight/queued refresh
model. A live-update factory allows deterministic join/disposal regression tests.
Reference: [Flutter setState contract](https://api.flutter.dev/flutter/widgets/State/setState.html).

The separate design.published_read TimeoutException already falls back to the
last compatible saved document. A new delayed local-server test observes the
five-second timeout, then confirms even the late empty response cannot erase
that document. No timeout was hidden or treated as a successful fresh read.
No Production migration, provider configuration or business data write was
needed for these client changes.

## Verification observed

- Initial focused suite61 passed; expanded focused suite92 passed, including
  realtime callback/disposal, saved-card flows, addresses, avatar centring,
 320/900px layout, RTL/dark empty state and2.5x text on a short screen, plus
  the actual delayed design request/cache test.
- Broader page regression suite85 passed: notifications, orders, coupons,
  product subscriptions, reservation redaction, subscription details,
  Checkout/cart and category loading. These suites overlap; not177 unique tests.
- Final post-refinement focused run **41 passed** on the final source, covering
  Settings, empty layout, saved cards, addresses and subscription realtime refresh.
- Targeted analyzer clean after the two brace-style findings were corrected.
  Final Debug APK built30.0s and was installed with adb install-r, retaining
  the real account, photo, saved cards and subscription records.
- Native emulator5554,1344×2992 physical / DPR3 (~448×997 logical), normal text:
  Settings/empty saved cards inspected in English light, English dark and
  Arabic dark. No clipping/overlap observed. Header photo centres correctly,
  neutral borders remain visible, and empty card text plus the add action
  stay together in the page centre. Widget tests cover320/900 widths and large
  text; those expanded sizes were not inspected on a physical device.
- Entered/exited My subscription **five times**, allowing realtime joins and
  late responses. The real existing plan row rendered; no renewal, payment,
  cancellation, profile edit, card add/delete or order action was performed.
  Final process24160 log: **0 Flutter/uncaught errors, 0 handled failure logs**
  in the observed run. Evidence `.tmp/settings-empty24-native-checks.json`.
- **3 skipped-frame messages remain in Debug** around startup/theme/language
  work. This task does not establish release/Profile frame performance, and
  must not be described as eliminating all jank or making hot restart instant.
- Restored the original English + Light preferences and left the emulator on
  Settings. Photo/card/account/subscription data were not edited.

Final installed APK SHA256:
`ef54372e70907bf25af19e6da8ee3e059880be42f80a0c2ab5f18828129e77d5`.
Before-task APK backup `.tmp/settings-empty24-before.apk` SHA256:
`a990a39f653f78b462bc596793853dad899b75bc3bf1001548d5a597118c3fc9`.

Native artifacts `.tmp/settings-empty24-*.png/xml`, particularly:
`delivered-settings`, `latest-cards-light-en`, `settings-dark-ar`,
`cards-dark-ar`, `latest-settings-dark-en`, `subscription-final`.
Snapshots may contain the account's private profile data; keep them local.
