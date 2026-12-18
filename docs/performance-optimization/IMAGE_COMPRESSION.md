# Centralized Smart Image Compression and Upload — implementation report

Status: implemented and integrated in both apps. No hosted database,
storage, Edge Function, payment, or cart changes were made.

## 1. Audit of existing upload flows (before)

### Customer app (`lib/`)

| Flow | Entry point | Before | Storage |
|---|---|---|---|
| Profile avatar | `lib/shared/utils/profile_image_picker.dart` → `ProfileCubit.upload` → `SupabaseProfilePhotoRepository.uploadAvatar` | Picker hints only (`imageQuality: 80, maxWidth: 600`); repository sniffed JPEG/PNG/WebP magic and uploaded whatever arrived | Private `avatars` bucket (5 MiB, JPEG/PNG/WebP), versioned object path, old object removed only after the profile row points at the new one |
| Order-issue photo | `order_issue_panel.dart` | Picker hints (`960×960, q65`), hard reject over 300,000 bytes, base64 into DB | `orders.customer_issues.photo` text, server check `length(photo) ≤ 400000` base64 chars ⇒ ≤300,000 decoded bytes |

No customer review-photo, support-attachment, or receipt-upload flow
exists in the code today (verified by searching all `pickImage` /
`pickMultiImage` call sites and upload calls). Their policies are defined
in `ImageCompressionPolicies` ready for a future flow, and are not wired
to anything.

### Admin app (`app/admin_app/`)

One ingestion choke point already existed: `pickAdminImage` /
`adminImageSourceOf` in `lib/core/services/admin_image_picker.dart`,
used (directly, via tear-off, or via `CategoryImageDialog`'s fallback) by
the product gallery, category, banner, branch, bundle, staff,
subscription-plan, dining-table, visual-editor asset, design-upload, and
notification-campaign dialogs. It applied picker hints (2048px/q85) and
only re-encoded (pure-Dart `image` package, `adminImageShrinkToJpeg`)
when the result exceeded the 5 MiB bucket limit — a 2048px/4.9 MiB upload
passed through untouched. Repositories (`admin_product_repository`,
banner, branch, bundle, staff, subscription, notifications) upload
`Uint8List` bytes with `uploadBinary` into the public `product-images`
bucket (5 MiB, JPEG/PNG/WebP) and already validate size/type at the gate
(e.g. `_checkImage`) and clean up orphaned files on failure.

Two bypasses of the picker existed and are now covered:

- `campaign_push_image.dart` shrank oversized campaign images with its
  own `compute()` shrink to the FCM 1 MiB ceiling.
- `ProductImageEditor._save` re-encoded every crop to PNG and the
  product page hardcoded the result as `image/png`; a large PNG crop
  could upload at several times the size of the picked original.

Excel import/export flows handle spreadsheet files and catalogue URLs,
not image uploads. Link-based image sources (already-hosted URLs) never
touch the pipeline, by design.

## 2. What was built

`lib/core/image_compression/` in each app (the two apps are separate
packages with no shared code, so the core is mirrored with the same
design; customer package `new_coffee`, admin package `admin_app`):

- `image_compression_policy.dart` — `ImageFormatKind`, `ImageCompressionPolicy`
  (configurable edge/quality/target/hard ceiling/source & pixel budgets,
  ladder floor and attempt bound, WebP preference, metadata stripping,
  alpha-flattening opt-in, legacy pass-through switch) and
  `ImageCompressionPolicies` presets: avatar 512/q85/150KB, review
  1280/q80/350KB, complaint 1600/q85/500KB, support 1280/q80/350KB,
  product 1600/q85/400KB, category 1024/q85/250KB, marketing banner
  1920/q88/600KB, receipt 2400/q92/1.5MB (quality floor 75).
- `image_inspector.dart` — header-only sniffing: real format, dimensions
  (JPEG SOF, PNG IHDR, WebP VP8/VP8X/VP8L, GIF, BMP, HEIC `ispe`), alpha
  presence (PNG color type + `tRNS`, WebP flags/VP8L packed field), EXIF
  orientation (JPEG APP1 TIFF), metadata presence. No decoding, so
  hostile inputs are rejected before pixel work.
- `image_compression_service.dart` — `ImageCompressionService`,
  `ImageCompressionResult`, `ImageCompressionException`/`Failure`.
  Pipeline: byte/pixel budget guards → excluded-type pass-through
  (GIF/SVG/PDF) → skip when already compliant (approved format, size
  within target, dimensions within policy, no EXIF rotation pending, no
  metadata when stripping is on) → bounded ladder (≤ `maxAttempts`,
  quality steps then dimension scales, never below `minQuality`, every
  attempt from the original bytes) → per-attempt verification (real
  signature in an approved format, alpha not flattened to JPEG unless
  the caller opted in, dimensions within the intended bounds) → result
  with verified format/MIME/extension/dimensions, savings, attempts and
  duration. `compressAll` bounds concurrency (default 2) for multiple
  images. Cooperative cancellation is checked between attempts.
- `flutter_image_compress_adapter.dart` — production encoder over
  `FlutterImageCompress.compressWithList` (`^2.5.1`, added to both
  pubspecs) with `keepExif: false` (strips metadata incl. GPS) and
  `autoCorrectionAngle: true`. Both bounds passed are the service's
  explicit intended output dimensions — see §4.
- `dart_image_adapter.dart` (admin only) — pure-Dart `image`-package
  fallback encoder with the same bounded decode budget as the existing
  `adminImageMaxDecodePixels`, `bakeOrientation` for all eight EXIF
  orientations. Used on platforms the plugin does not implement and for
  containers it cannot decode (e.g. BMP).

### Smart-compression rules implemented

Format/dimension/orientation/alpha/size are all inspected from headers
before any decode. Aspect ratio is preserved; upscaling is impossible
(target = min(1, cap/longEdge) × source, floored, ≥1px). EXIF orientation
is applied to the dimension math and corrected by the encoder. Opaque
photos prefer WebP with JPEG fallback in the same attempt; alpha images
prefer WebP then PNG and are never offered JPEG (except the single
documented FCM opt-in, §3). HEIC input decodes where the platform codec
supports it and is always re-encoded to a bucket-approved format.
Already-compliant originals skip re-encoding entirely (no cumulative
quality loss). If the best encode is larger than a compliant original,
the original is kept; if the original is non-compliant (e.g. carries
metadata) the stripped encode wins even when larger. Targets are soft:
an over-target-but-within-hard-ceiling result is returned with
`targetExceeded` set (receipts rely on this); results above the hard
ceiling (default the buckets' 5 MiB) are refused. No unbounded loops:
attempts ≤ policy bound (default 4), formats per attempt ≤ 2.

## 3. Integration points (every applicable upload)

Customer app:

- `pickProfileImage` no longer sends picker hints; it returns the
  service-processed avatar bytes, so preview, local cache, and bucket
  hold identical bytes. Compression failures surface the existing
  `imagePickerFailed` message in the source sheet.
- `SupabaseProfilePhotoRepository.uploadAvatar` runs the avatar policy
  as the final gate before Storage (injectable service; picker output
  passes through untouched because it already complies). HEIC camera
  photos, previously rejected by the format sniff, now upload as
  WebP/JPEG. Existing object-path, profile-row, and old-object cleanup
  semantics are unchanged, as is the failure-token mapping.
- Order-issue photo: picker hints and the pre-emptive 300KB reject are
  replaced by the complaint policy clamped to `targetBytes: 300000`
  (the server column limit, §5). Photos the old flow rejected outright
  (over 300KB after a 960px/q65 picker pass) are now compressed into
  compliance when possible; only a still-over-limit result shows the
  existing `issuePhotoLarge` message.

Admin app:

- `adminImageSourceOf(picked, policy:)` is the single gate: chunked
  bounded read (unchanged), then the service. Skipped originals keep the
  established file-name/type behaviour; processed results carry the real
  name/MIME. Failures map to the established `imageTooLarge` admin
  message. `ProductImageSource` gained an optional `compression` result.
- Per-purpose policies at the call sites: product gallery and bundle
  and subscription plan → product; category dialog default → category;
  banner (both dialogs) and notification campaign picker → marketing
  banner; staff picture → avatar (512/q85/150KB); dining-table photo →
  category; visual-editor assets switch on asset kind
  (banner→marketing banner, category→category, else product).
  Branch pictures use the product policy (there is no branch preset in
  the agreed table; 1600/q85/400KB matches their display size).
- `CategoryImageDialog` shows the optimization summary during upload
  ("Image optimized: 2.4 MB → 380 KB (−84%). Uploading…" / Arabic
  equivalent) via the new `S.imageOptimizedSummary`. No other UI changed.
- Campaign images: the FCM shrink now delegates to the service with a
  derived policy (1536px historical edge, q85, target = hard ceiling =
  1 MiB, no over-target result, no WebP) and is the **only** flatten-
  alpha opt-in (`flattenAlphaToJpeg: true`): a push-notification image
  has no transparency to preserve and noisy lossless PNG cannot meet
  the FCM ceiling. Injected test shrinks still work unchanged.
- Product image editor: `_save` runs the product policy over the
  crop's PNG output and names the result for the produced format;
  `product_page_actions` now derives the content type from that name
  instead of assuming PNG. `processImageBytes` itself is unchanged.

Repositories and buckets are untouched: same buckets, same object-path
conventions, same auth/RLS, same `_checkImage` gates, same orphan
cleanup. No flow uploads both original and compressed copies.

## 4. Platform compatibility report

Plugin: `flutter_image_compress 2.5.1` (+ platform_interface 1.1.0,
web 0.1.5+1, macos 1.1.0, ohos). Verified from the resolved package
sources in the pub cache, not from memory.

| Platform | compressWithList | Output formats | Notes |
|---|---|---|---|
| Android | Yes (native) | JPEG, PNG, WebP encode; HEIC *encode* works, HEIC *decode* does not (plugin uses `BitmapFactory`, which cannot decode HEIF at any API level — verified on an API 37 emulator; see §10) | minWidth/minHeight act as bounds; service passes exact intended dims regardless |
| iOS | Yes (native) | JPEG, PNG, WebP, HEIC (iOS 11+) | HEIC camera input decodes here; output is never HEIC (buckets reject it) |
| Web (admin dashboard, customer web) | Yes (`flutter_image_compress_web`, canvas) | JPEG, PNG, WebP; HEIC throws `UnimplementedError` | **Critical semantics:** the web compressor scales by `min(srcW/minW, srcH/minH)` clamped ≥1. Passing the policy edge for both bounds would leave a 4000×1000 image unresized. The service passes the exact intended width *and* height, which makes the web math land on them; every output is then re-inspected and rejected if it exceeds intended dims (+1px) |
| macOS | Yes (separate bundled plugin) | JPEG/PNG/WebP-class coverage | Registered automatically; not a primary target of either app |
| Windows / Linux | No implementation in the plugin | — | compressWithList throws → admin falls back to the Dart `image` encoder automatically. Customer app is mobile/web only in practice; on an unsupported desktop target the service returns a compliant original when it has one and otherwise throws `corrupt`/`unsupportedFormat` rather than uploading blind. Adding a Dart fallback to the customer app was rejected as an unused dependency on its real platforms |

No `dart:io` is imported anywhere in the new code (byte-based
`compressWithList` throughout; no temp files are created, so there is
nothing to clean up). The service is encoder-injectable, which is how
the unit tests fake platform codecs.

Rotation: see §10 — the verified contract is `rotate: 0` +
`autoCorrectionAngle: true` + display-axis bounds on every platform
(the initially shipped `rotate: <corrective>` double-rotated on
Android; caught by the emulator test and fixed). Mirrored orientations
(2/4/5/7) are not flipped by the native handlers (Android reads only
`rotationDegrees`); the Dart fallback's `bakeOrientation` covers all
eight and is pixel-verified for every orientation in tests.

## 5. Security and privacy review (existing server side)

Already in place, unchanged (verified in migrations):

- `avatars` (private, 5 MiB, JPEG/PNG/WebP, per-user folder policies
  keyed on `auth.uid()`) and `product-images` (public-read catalogue
  bucket, 5 MiB, same format allowlist, path-scoped write policies).
- `customer_issues.photo` server check: ≤400,000 base64 chars, base64
  alphabet only. The client clamp (300,000 decoded bytes) sits exactly
  under it; the previous client-side 300,000-byte guard happened to
  match, and the new flow preserves that ceiling.

Gaps found (reported only — no hosted changes in scope):

1. Storage trusts the client-supplied `contentType`; neither bucket
   verifies bytes server-side. The client now always sends the
   *sniffed* format, which closes the accidental-mismatch gap, but a
   hostile client can still mislabel. Mitigation belongs server-side
   (e.g. an Edge Function or storage hook re-sniffing magic bytes, or
   bucket `allowed_mime_types` enforcement that already exists for the
   header value). Not changed here.
2. No server-side derivatives/thumbnails exist: every client downloads
   the (now right-sized) stored object. Client compression reduces
   upload and storage bytes; display decode sizing remains a separate
   concern (existing `cacheWidth` work).
3. `order_issue` photos are base64 in a text column with no MIME recorded;
   the client now always stores JPEG/WebP bytes, displayed via
   `Image.memory` which sniffs. Recording the sniffed format alongside
   would be a schema change for a separate, approved migration.

Client-side, the pipeline validates magic signatures (never extensions),
enforces byte (32 MiB source) and pixel (40 MP) budgets before decoding,
strips metadata/GPS on every re-encode, and never logs image bytes. One
documented compat exception: headers that cannot be parsed at all
(tiny synthetic fixtures in pre-existing tests) pass through untouched
when already within every size limit (`passThroughUnparseableWithinLimits`,
default on for legacy compatibility). Large unparseable inputs are
rejected. A strict policy can disable this.

## 6. Measurements

Measured in `app/admin_app/test/image_compression_measurement_test.dart`
through the Dart fallback encoder (the only codec runnable headlessly).
Fixtures are synthetic worst-case noise (real photos compress better),
so savings are conservative. Native/WebP results on device will differ
(WebP at equal quality is typically smaller than the JPEG shown here).

| Case | Source | Result | Notes |
|---|---|---|---|
| Product, 3000×2250 noisy JPEG q95 | 10.0 MB | 1360×1020, 258 KB (−97%), q60, 3 attempts, 2.9 s (VM, debug) | Within the 400 KB target; ladder traded dimensions (0.85 step) before quality below floor |
| Avatar, 1200×1600 noisy JPEG | 2.3 MB | 384×512, 70 KB (−97%) | Within 150 KB target at policy quality |
| Banner, 2400×1350 noisy JPEG | 3.4 MB | 1632×918, 495 KB (−86%) | Within 600 KB target |
| Alpha PNG, 900×700 random RGBA | 2.1 MB | 1.0 MB PNG | Alpha preserved (never JPEG); lossless noise is the worst case for PNG |

Before/after on the old code paths, for the same inputs: the old admin
picker would have uploaded anything ≤5 MiB untouched (e.g. the 3.4 MB
banner source at 2400px), and the old customer avatar path uploaded the
pickers' 600px-hinted file without verification — a picker that ignored
its hints uploaded the full-resolution original into the 5 MiB bucket
(or failed at the bucket).

Processing time above is debug-mode VM time for the pure-Dart codec on a
12 MP-equivalent decode; it is an upper bound, not a device figure. The
native/web encoder runs off the UI thread (platform codec / canvas) and
the service never holds more than the source bytes plus one encode
output per worker (batch concurrency default 2). No extra network
requests were added; compression strictly precedes the one existing
upload.

## 7. Tests run

New:

- `test/image_compression_service_test.dart` (customer, 21 tests) and
  `app/admin_app/test/image_compression_service_test.dart` (same 21,
  mirrored): header inspection incl. EXIF/HEIC/GIF; skip-if-compliant;
  excluded-type pass-through; legacy unparseable pass-through and strict
  rejection; aspect-preserving targets, never-upscale, EXIF-swap target
  math + rotation request; HEIC→approved output; alpha never offered
  JPEG; WebP→JPEG same-attempt fallback; fallback-encoder delegation;
  bounded ladder from original bytes with monotonically non-increasing
  quality; receipt quality floor; larger-than-original keeps compliant
  original; encoder failure with metadata original refused; cancellation
  between attempts; source-byte and pixel-bomb guards; empty input;
  `compressAll` concurrency bound (≤2) and order preservation.
- `app/admin_app/test/image_compression_measurement_test.dart` (4 tests):
  real `image`-package encodes for product/avatar/banner/alpha cases
  with the measurements in §6.

Existing suites re-run green: customer `profile_photo_test` +
`edit_profile_test` (38), admin `admin_image_picker_test` +
`campaign_push_image_test` (20 — including the real-codec campaign
shrink test), `category_image_dialog_test` +
`product_image_gallery_test` + `notification_compose_dialog_test` (23),
`admin_product_images_test` + `category_image_write_test` +
`staff_edit_dialog_test` (25). `flutter analyze` clean on all touched
lib and test files in both apps (one `unnecessary_import` info in the
new test was fixed).

Not run: on-device captures (no emulator/device session in this step),
iOS HEIC decode, and low-memory device behaviour — the fake-encoder
tests pin the service contract, and §6 is explicit that native sizes
are unmeasured. Focused suites only, per scope; no full-repo run.

## 8. Remaining unsupported / residual cases

- Windows/Linux customer builds: no native encoder (see §4); admin
  covers them via the Dart fallback.
- Animated GIF / SVG / PDF / QR / barcode / exact-pixel images: no
  upload flow for these exists in either app. The service passes
  GIF/SVG/PDF through untouched within the hard ceiling (previously a
  >5 MiB GIF picked in admin was silently flattened to a JPEG first
  frame by the old shrink; it is now refused with the established
  message instead — flagged as a behaviour change). A future QR/receipt
  flow must choose its policy deliberately (receipt preset already
  encodes the readability-first stance).
- Mirrored EXIF orientations (2/4/5/7) on the native Android path are
  rotated but not flipped (plugin reads only `rotationDegrees`);
  dimension verification cannot catch a missing flip. The Dart
  fallback flips correctly (pixel-verified, §10). iOS behaviour for
  mirrored orientations is unverified (no macOS host available).
- HEIC *input* on Android: plugin `BitmapFactory` decode cannot decode
  HEIF (verified on device, §10) and the Dart fallback has no HEIC
  decoder, so a HEIC file picked on Android is refused as
  `unsupportedFormat` — the same outcome the pre-compression code had
  on every platform. iOS decodes HEIC through ImageIO (unverified here:
  no macOS host).
- Upload progress/cancellation: `uploadBinary` in supabase_flutter
  exposes neither progress events nor a cancel handle, so progress
  remains phase-level (existing uploading/saving phases, now with the
  optimization summary) and cancellation is cooperative between
  compression attempts only. Duplicate-upload prevention is unchanged
  (versioned unique object paths, `upsert: false`).
- Review-photo, support-attachment, and receipt *flows* do not exist
  yet; their policies are defined and tested at the service level only.
- Server-side content verification and derivatives (§5) remain open
  items for an approved backend change.

## 9. Files changed

New: `lib/core/image_compression/` (4 files) and the admin mirror
`app/admin_app/lib/core/image_compression/` (5 files incl. Dart
adapter), the three test files above, this report.
Modified: both `pubspec.yaml`/`pubspec.lock` (+ `flutter_image_compress
^2.5.1`; generated macOS registrants updated by pub), customer
`profile_image_picker.dart`, `profile_photo_repository.dart`,
`profile_image_source_sheet.dart`, `order_issue_panel.dart`; admin
`admin_image_picker.dart`, `admin_product_image.dart` (optional
result field), `category_image_dialog.dart`, banner/bundle/staff/
subscription/visual-editor/tables dialog wiring,
`campaign_push_image.dart`, `product_image_editor.dart`,
`product_page_actions.dart`, and one new localized admin string
(`imageOptimizedSummary`, Arabic + English); the customer app reuses
existing strings only. No payment, cart, auth, migration, or
hosted-storage changes.

## 10. Production-readiness verification (second pass)

Evidence gathered on real runtimes; defects found by this pass were
fixed and re-verified, not just reported.

### 10.1 Admin Android release build + integration_test registrant

- **Clean release build passes**: `flutter clean` then
  `flutter build apk --release` in `app/admin_app` →
  `app-release.apk` (103.6 MB) built successfully. The previously
  reported `GeneratedPluginRegistrant.java` / missing
  `integration_test` failure did **not** reproduce from a clean state
  on this Flutter (3.51.0-1.0.pre-28 fork) / AGP 9.3.1 combo: the tool
  regenerates the registrant per build mode — debug/test builds
  correctly include `IntegrationTestPlugin`, release builds correctly
  exclude it and compile. The failure mode is consistent with a stale
  debug/test-generated registrant (a gitignored generated file under
  `android/app/src/main/java/io/flutter/plugins/`) being compiled by a
  release build from a dirty tree; `flutter clean` removes that state.
  No code change was needed or made for this item.
- One coordinated final clean release build was run after all changes
  below (453 s); emulator work used `emulator-5554` only.

### 10.2 flutter_image_compress_common KGP warning

- Warning persists on every Android build (debug, release,
  integration): `plugins that apply Kotlin Gradle Plugin (KGP):
  flutter_image_compress_common`. Builds succeed on the pinned Flutter.
- Root cause: app-side `android.builtInKotlin` was `false` in the admin
  app (customer app already `true`). Flipped admin to `true`
  (`app/admin_app/android/gradle.properties`), matching the customer
  app and Flutter's built-in-Kotlin migration for app developers. No
  Flutter/Kotlin/Gradle version changes.
- The plugin is already at its latest published versions
  (`flutter_image_compress 2.5.1`, `flutter_image_compress_common
  1.1.1` — checked against pub.dev; nothing newer exists), and 1.1.1
  already contains built-in-Kotlin detection logic. The warning
  nevertheless remains, attributable to the plugin's unconditional
  `kotlin-gradle-plugin` buildscript classpath declaration. Fixing it
  requires an upstream plugin change or vendoring a patched copy of
  the whole plugin (the project vendors `moyasar`, but copying this
  plugin's Android+iOS+macOS+web surface to silence a warning that
  does not break the pinned toolchain was judged higher-risk than the
  warning). **Residual risk**: a future Flutter that hard-fails on KGP
  plugins would break Android builds until the plugin is patched or
  replaced; tracked here deliberately.

### 10.3 Real runtime results

Integration harness: `app/admin_app/integration_test/
image_compression_android_test.dart` (in-memory fixtures only, no
uploads). Run on **Android emulator (API 37, emulator-5554)**: 5/5
pass. Run on **Windows desktop**: 5/5 pass (HEIC-fixture manufacture
skipped there — plugin absent — printed, not asserted; the
service-level HEIC mapping is unit-tested). **Web**: release build
succeeds (incl. Wasm dry run) and the built app boots in a browser
with no console errors; runtime canvas encode is **not** verified —
this Flutter reports “Web devices are not supported for integration
tests yet” and no chromedriver is installed (recorded, not worked
around with new tooling). **iOS/macOS**: no macOS host available;
logic verified from plugin sources only.

Device measurements (noisy synthetic fixtures, debug builds):

| Runtime | Case | Result |
|---|---|---|
| Android native | 2000×1500 JPEG product | 4.1 MB → **351 KB WebP** 1600×1200, q73, 2 attempts, ~0.8–2.5 s |
| Windows (Dart fallback in isolate) | same | 4.1 MB → 359 KB JPEG 1360×1020, q60, 3 attempts, ~1.3–1.9 s, UI isolate free |
| VM (Dart core) | 3000×2250 product | 10.0 MB → 258 KB (−97%); RSS delta ≈17 MB for the 12 MP decode; PSNR 48 dB on a smooth-photo proxy at policy quality (noise fixture scores 24 dB by construction) |

### 10.4 Defects found and fixed by this pass

1. **EXIF double-rotation (Android, real defect).** The service passed
   its corrective `rotate` *and* `autoCorrectionAngle: true`. Android's
   handler adds both (and swaps bounds), rotating EXIF-6 images 180°
   into landscape — caught by the emulator test (expected portrait,
   got 1360×1019). Fixed at the adapter: always `rotate: 0` with
   display-axis bounds (correct for Android, iOS byte handler, and Web
   per their sources). Re-verified on emulator: EXIF-6 now upright.
2. **GPS survived the Dart fallback.** `image` package encoders re-emit
   the decoded image's EXIF. A GPS-carrying but otherwise compliant
   JPEG came back with metadata intact. Fixed: `resized.exif.clear()`
   (+ thumbnail) after baking orientation, before encoding. Regression
   test asserts no `Exif`/GPS in output and `hasMetadata == false`.
   (The native path already strips via `keepExif: false`; verified on
   emulator.)
3. **Skip path unreachable for JPEG.** The inspector counted JFIF APP0
   as metadata, so virtually every JPEG (including encoder output)
   failed the skip check — the profile repository's final gate would
   have recompressed every already-optimized avatar. Fixed: only
   APP1/APP2/APP13 count as metadata. Verified: APP0-only compliant
   JPEG skips with zero encoder calls in both apps' suites; this is
   the exact composition the repository gate executes
   (`compress(...)` then upload `result.bytes`). A live-storage
   repository test was *not* run: it would upload to the real bucket.
4. **Fallback encoding blocked the UI isolate on desktop.** The admin
   Dart fallback ran synchronously on the caller's isolate. It is now
   wired through `compute` (background isolate; Web Worker on Web) as
   `dartImageCompressEncodeIsolate`; the synchronous core remains for
   tests. Proven by the isolate-fallback test and the Windows run.
5. **HEIC error taxonomy.** Valid HEIC on Android previously surfaced
   as `corrupt`; now `unsupportedFormat` (“HEIC decode unsupported on
   this platform”) in both apps, unit-tested. Android HEIC *decode*
   remains impossible with this plugin (BitmapFactory) — see §8.

### 10.5 All-eight-orientations and format verification

- Dart fallback: pixel-verified for orientations 1–8 (quadrant-colour
  fixture; dimensions swap exactly for 5–8; corner colours match
  standard EXIF semantics including transposes). Native Android:
  orientation 6 verified upright on device; 3/8 share the same
  `rotationDegrees` path; mirrored 2/4/5/7 rotate-but-don't-flip
  natively (documented residual).
- MIME/extension: result format/mime/extension/filename consistency
  asserted in unit tests (WebP and JPEG paths) and on device.
- Alpha: pixel-verified (alpha 0 kept, 255 kept) in VM, Android, and
  Windows runs. Complaint Base64: ladder lands ≤300,000 decoded bytes
  ⇒ ≤400,000 base64 chars, asserted in the customer suite.
- Cancellation: cooperative between attempts, unit-tested (native
  encodes are not interruptible mid-call; see §8).

### 10.6 Duplication decision (customer vs admin implementations)

The two implementations are mirrored copies (identical policy/
inspector/service modulo package imports; admin adds the Dart
fallback adapter). A shared local package (`packages/` or
`third_party/` path dependency, both apps already use path overrides
for `moyasar`) is the cleaner long-term shape, but was **deferred**:
both apps are mid-flight with concurrent workstreams, their dependency
graphs differ (admin carries `image`; customer must not), and an
extraction now would be a risky refactor across both apps for zero
behavioural change. Mitigations landed instead: identical preset-
parity tests in both suites (all eight policies' edge/quality/target
asserted in each app), identical 26-test service suites, and a
mirror-sync note in both policy files. Extract when a third consumer
or a policy change forces touching both copies anyway.

### 10.7 Regression results (this pass)

- Customer: `image_compression_service_test` (26) + `profile_photo_test`
  + `edit_profile_test` — 64 passed; analyze clean on touched files.
- Admin VM: picker + campaign + service (26) + measurement (8) +
  category dialog + product gallery + notification compose — 77
  passed in the combined run; analyze clean (one unnecessary-`!` info
  in the integration test fixed).
- Device: integration suite 5/5 on Android emulator (API 37) and
  5/5 on Windows (HEIC manufacture unavailable there, printed).
- Builds: admin clean release APK ✓; admin Web release ✓ (+ boot
  check); admin Windows debug integration build ✓. Customer release
  build not run in this pass (competing workstreams own the customer
  tree; its Android config already had `builtInKotlin=true`).
- Unchanged paths evidence: `git diff` shows zero changes to every
  admin upload repository and no bucket/path/policy changes anywhere;
  the customer repository's object-path construction is untouched.
  No synthetic image was uploaded to any real bucket in this pass.

**Production-readiness statement**: compression behaviour is verified
on Android (native), Windows (fallback), and VM/Web-build levels
above. It is **not** claimed production-ready for iOS (unverified, no
host), Web runtime encoding (build/boot only), or HEIC-on-Android
(physically impossible with this plugin). Those three items are the
explicit remaining verification debts.
