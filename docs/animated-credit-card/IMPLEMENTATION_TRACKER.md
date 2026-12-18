# Animated Credit Card Implementation Tracker

Updated: 2026-12-15

> Recovery note: the previous tracker was an untracked worktree file and was accidentally truncated during a failed edit. This version reconstructs the project record from retained source, test output, screenshots, video metadata, and the earlier tracker excerpts. It distinguishes the latest direct ADB run from historical measurements.

## Status

Concept A — Signature Coffee — remains the approved visual direction. The latest warm ivory, deep evergreen, and champagne presentation is wired to the production Payment and Add Card pages. The latest emulator run produced real ADB screenshots and a screen recording using the mocked integration scenario, but the app's Flutter Driver service disconnected before the scenario finished. The collected media is partial evidence, not final acceptance of all requested behavior or performance.

No real payment was submitted. No hosted database, credentials, deployment, business records, or Moyasar architecture were changed for this visual verification.

## Implementation matrix

| Area | Implementation | Verification status |
| --- | --- | --- |
| Brand surface | Screen-local ivory payment theme, evergreen actions, champagne card edge, app typography and tokens | Rendered on emulator in Payment and Add Card screenshots |
| Card surface | Custom production `CardPreview`: metallic chip, contactless mark, waves, branding, masked PAN, front/back presentation | Visible in device captures; stable front/reverse screen states were captured, but some were scrolled during keyboard focus |
| Entrance and float | Existing card entrance and subtle float animation | Entrance was already complete when the ADB recording began; not demonstrated in the video |
| Glare/reflection | Existing bounded pointer/sensor responsive surface effect | No reliable movement was demonstrated in the captured video; physical tilt remains pending |
| Network detection | Visa/Mastercard/mada detection and transitions are exercised by the synthetic integration scenario | Runtime snapshots show text fallback labels, not official network artwork or a clearly changing detected logo |
| CVV behavior | CVV focus presents the reverse; focus loss returns to the front; CVV remains masked | Reverse and keyboard-visible payment frame captured. Device screenshot shows the magnetic stripe and security field; manual swipe is not yet verified |
| Manual gesture | Gesture handling exists in the production card presentation | The integration test emitted hit-test warnings for tap/drag on `CardPreview`; the later native ADB swipe occurred after the scenario had advanced. Do not claim manual-flip acceptance |
| Inputs | Compact themed fields with animated focus border, localized labels and concise CVV helper | English focus and keyboard state captured; focused layout can scroll the card partially out of view |
| Amount and consent | Existing payable amount is shown on the full-width action; save-card consent starts unchecked | Visible in Payment screenshots; no submit action was taken |
| Lifecycle/reduced motion | Card motion is gated by route visibility, app lifecycle, reduced motion, processing state and widget disposal; accelerometer subscription is explicitly canceled | Code-level behavior remains covered by existing tests; physical sensors and route-cover behavior were not measured in this run |
| Payment/security | Existing Moyasar form/tokenization, saved-card, wallet, verification, recovery and 3-D Secure architecture retained | Mock repositories only; no real/provider transaction |

## Package and motion notes

- `flutter_credit_card` 4.1.0 was inspected during the earlier implementation. Its internal form controllers are private, its masking exposes the last four, Mada detection is not authoritative, and its gyroscope lifecycle does not expose the explicit subscription cancellation needed by this app. The package is not used by production presentation and was removed from the dependency files in the earlier work.
- The production card uses the app's custom `CardPreview`. The app-owned sensor stream uses `sensors_plus` and holds/cancels its subscription. Accelerometer gravity is used as a bounded tilt estimate; it is not a dedicated gyroscope/orientation source. No physical device was available to verify tilt.
- The payment preview receives only the masked card representation. The runtime screenshots contain no visible PAN or CVV. Synthetic values were used only by the mocked test scenario.

## Regression and analysis

- Previously run targeted payment, card, Checkout, Add Card, and saved-card regression set: **107 passed**.
- `moyasar_checkout_config_test.dart`: **3 passed**.
- These suites were not repeated for this verification-only turn, per instruction.
- A targeted analyzer run had previously succeeded before the last small test/display fallback edits. The latest targeted analyzer attempt then stalled without a result for more than six minutes; a direct Dart analyzer attempt also stalled. Those owned analyzer sessions were stopped. There is no clean analyzer result for the final edits.
- The direct on-device integration run below compiled the current payment sources into a Profile test target. It later lost its Flutter Driver service; this did not produce a usable final performance response.

## Direct emulator evidence — 2026-12-15

Device: `emulator-5554` (`sdk_gphone16k_x86_64`, 1280×2856). Before capture, `adb` confirmed the app PID and foreground `MainActivity`. The ADB capture watcher rechecked both before each screenshot. All listed PNGs decoded for visual inspection; they were not corrupted PNG files. They are actual emulator screenshots, not Flutter goldens.

- English Payment, blank: [adb_payment_en_blank.png](../../artifacts/animated_credit_card/runtime/adb_payment_en_blank.png)
- Visa prefix: [adb_payment_en_visa_detection.png](../../artifacts/animated_credit_card/runtime/adb_payment_en_visa_detection.png)
- Entered Visa state: [adb_payment_en_filled_visa.png](../../artifacts/animated_credit_card/runtime/adb_payment_en_filled_visa.png)
- Mastercard prefix: [adb_payment_en_mastercard_detection.png](../../artifacts/animated_credit_card/runtime/adb_payment_en_mastercard_detection.png)
- mada prefix: [adb_payment_en_mada_detection.png](../../artifacts/animated_credit_card/runtime/adb_payment_en_mada_detection.png)
- CVV focus/back with numeric keyboard: [adb_payment_en_card_back_cvv.png](../../artifacts/animated_credit_card/runtime/adb_payment_en_card_back_cvv.png)
- Front-face frame after attempted test gesture (not proof of a successful swipe): [adb_payment_en_manual_swipe_front.png](../../artifacts/animated_credit_card/runtime/adb_payment_en_manual_swipe_front.png)
- Arabic Payment, reduced-motion fixture: [adb_payment_ar_full_reduced_motion.png](../../artifacts/animated_credit_card/runtime/adb_payment_ar_full_reduced_motion.png)
- Mock saved-card pending state: [adb_payment_en_saved_card_processing.png](../../artifacts/animated_credit_card/runtime/adb_payment_en_saved_card_processing.png)
- Add Card English: [adb_add_card_en_full.png](../../artifacts/animated_credit_card/runtime/adb_add_card_en_full.png)
- Add Card CVV focus: [adb_add_card_en_cvv_focus.png](../../artifacts/animated_credit_card/runtime/adb_add_card_en_cvv_focus.png)
- Foreground/PID and PNG capture log: [adb_capture_manifest.txt](../../artifacts/animated_credit_card/runtime/adb_capture_manifest.txt)

Visual review found no PNG file corruption or frame tearing in the stills. Some are transitional or incomplete captures: the CVV keyboard scrolls the card partly above the viewport; the Add Card CVV frame shows the card reverse magnetic stripe; the first logo position was blank while the image loaded. Visa/Mastercard/mada rows visibly fell back to text labels in the captured states. The entered-card screenshot did not provide clear visual proof of holder/expiry updates or changing official network marks.

The Arabic Add Card capture was skipped because no foreground activity was present at its capture checkpoint. No landscape or small-screen device capture was produced. The saved-card screenshot shows the mocked pending spinner state, not a saved-card selection list.

### ADB recording

[Download the native ADB screen recording](../../artifacts/animated_credit_card/runtime/premium_card_adb_runtime_20261215.mp4). Video metadata: 136.20 seconds, 720×1600, no audio track. It contains the Payment screen, focus/keyboard changes, Arabic Payment, and a CVV reverse transition. The card entrance occurs before the recording begins; manual swipe and Add Card are not demonstrated in the clip. The recording is supporting runtime evidence, not a complete motion walkthrough.

### Runtime interruption and performance limits

The mocked integration scenario started in the foreground and captured the states above. During the scenario, Flutter's widget tester reported that its tap/drag offsets for `CardPreview` did not hit-test. A native ADB swipe was issued only after the sequence had moved on, so it cannot establish manual swipe behavior. The process then lost the Flutter Driver service while entering the final Add Card CVV checkpoint; Arabic Add Card and landscape checkpoints were not collected. No payment action was submitted.

The emulator logged severe skipped-frame events during the combined profile test, ADB capture, and screen recording, including 619 skipped frames (~10.9 s), 1,146 (~20.0 s), and 1,930 (~32.7 s). Recording and test/capture overhead were active, so these are not comparable app-only frame-time measurements. The driver's performance response was lost and `dumpsys meminfo` found no app process after exit. No new UI/raster percentile, memory, or repeated-navigation measurement is claimed.

A Flutter-rendered golden fallback was attempted with the production Payment/Add Card widgets and mock repositories. The host test generated glyph/rendering mismatches against the emulator (including placeholder glyphs), so those outputs and the temporary golden harness were discarded. No Flutter golden is presented as device evidence or accepted as a faithful static substitute.

## Historical baseline (pre-refinement; not current acceptance)

The earlier 15-frame route sample recorded build average 5.265 ms, p90 8.039 ms, p99/worst 11.624 ms, missed UI frames 0; raster average 41.451 ms, p90 205.331 ms, p99/worst 248.203 ms, missed raster frames 7. Earlier process-memory samples were 152,211 KB, 160,530 KB, 168,116 KB, and 154,319 KB. These measurements belong to the earlier capture and must not be compared with the current recording session.

## Remaining verification

- Complete uninterrupted runtime walkthrough: entrance, live masked values, Visa/Mastercard/mada logo changes, CVV forward/reverse, manual swipe, reflection movement, reduced motion, and Add Card in both languages.
- Verify small-screen, landscape, keyboard-aware scrolling, and accessibility text scaling on the running app.
- Obtain clean final analyzer output, app-only UI/raster frame samples, process memory samples, and repeated route navigation without recording overhead.
- Verify sensor cancellation and motion on a physical device.
- Investigate the visible network-label fallback in the actual runtime screenshot; the current delivery verification did not change UI source.

