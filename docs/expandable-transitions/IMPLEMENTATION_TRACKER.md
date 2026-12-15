# Expandable Transitions — Implementation Tracker

## Package research (Phase A)
- Package: `expandable_animation` **0.6.1** (published 2026-12-04, verified publisher boffincoders.com)
- Pubspec (via pub.dev API): sdk `>=3.6.0 <4.0.0`, flutter `>=3.27.0`, dependencies: **flutter only (zero deps)**.
- Project: Flutter 3.51.0-1.0.pre-28 (custom stable channel), Dart 3.14.0, pubspec sdk `^3.13.4` → **compatible**. `flutter pub get` after adding the dep: *Changed 1 dependency* (plus the concurrent workstream's already-declared `flutter_image_compress` lock entries).
- API verified from official pub.dev docs AND the package source in the pub cache (all classes/params used exist in 0.6.1):
  - `ExpandableAnimation({child, expandedBuilder, controller, tag, mode, duration, reverseDuration, curve, reverseCurve, physics, borderRadius, expandedBorderRadius, collapsedColor, expandedColor, backgroundColor, backgroundOpacity, backgroundBlur, dismissOnBackgroundTap, enableDragToDismiss, gestureConfig, expandOnTap=true, enabled=true, hideSourceWhileExpanded, useRootNavigator, respectReducedMotion, transitionBuilder, semanticLabel, backgroundSemanticLabel, hoverScale, onExpanded, onCollapsed, onPhaseChanged})`
  - `ExpandableAnimationController.expand()/collapse()/toggle()`, `phase`, `progress`, `isDragging`, `isExpanded/isCollapsed/isAnimating`.
  - `ExpandableAnimationSlot({tag, child, fit, borderRadius})`, `ExpandableAnimationMode.fullscreen()`, `ExpandableAnimationGestureConfig({dismissThreshold, velocityThreshold, minScale, dragResistance, enableHapticFeedback, dismissFromScrollableContent, clampScrollPhysics, matchReleaseVelocity, dismissDirections})`.
- Package behavior verified in source (not just docs):
  - Expanded view = modal route on root Navigator; back/Escape/`Navigator.pop` collapse it; `PopScope` inside can veto.
  - `expandOnTap: false` adds **no** tap detector/semantics — source keeps its own InkWell (our integration relies on this so inner Add/Favorite buttons keep winning gestures).
  - Collapsed layer = the captured child widget **mounted again** while the source stays mounted (`hideSourceWhileExpanded` uses `Visibility(maintainState: true)`). Consequence: **any GlobalKey inside the source child exists twice** → duplicate-GlobalKey errors. Our only GlobalKey inside a card is the Fly-to-Cart anchor's `RepaintBoundary`. Handled by suppressing it for one frame before expanding (see Architecture).
  - Slot flight copies mount the slot's *child* again — GlobalKeys inside the slot child would duplicate too; the cart anchor therefore stays **outside** the slot on both sides.
  - Slots of cards *inside* an expanded page register into the outer transition's expanded registry; because `ProductCard` creates a fresh `CartAnimationAnchor` (new GlobalKey) per build, such slot elements remount on rebuild and the package reports duplicate slot tags. Handled by `ExpandableTransitionScope` (cards inside an expanded page fly no slot).
  - `clampScrollPhysics` only affects scrollables without explicit physics; the details `CustomScrollView` sets `BouncingScrollPhysics`, which is kept.
  - Tag must be unique among `ExpandableAnimation`s in one navigator (package docs) — we use a per-source-instance `Object`, never the product id alone.
- Known limitations (docs): themes carried into expanded route, providers below Navigator are not; child/expanded are separate instances; plain `InteractiveViewer` competes with drag-dismiss; expanded view needs Material/Scaffold (details pages have Scaffolds); `backgroundBlur` is expensive (we keep it 0).

## SDK compatibility
- Selected version: `^0.6.1`, resolved exactly 0.6.1. Compatible with installed Flutter/Dart (above).

## Navigation audit
- `ProductCard` (canonical card) is used by: `HomeProductsCarousel` (home featured/popular/recommendations, banner "you may like", product-details pairs), `design_sections.dart` (home design sections), `ProductsGridView` (categories, search, favorites, see-all). Integrating `ProductCard` covers all of these.
- Assistant rows (`assistant_product_list.dart`) — integrated (interest recording preserved via `onOpen`/fallback).
- Bundles: `BundleListTile` (categories Bundles tab) and home `_BundleCard` — integrated (container morph, no slot: tile picture ≠ details first-component picture).
- Deliberately unchanged (no visible product-card source / unsuitable flow):
  - Banner CTA product open (`banner_opener.dart`) — source is the banner, not a product card.
  - Customer bundle editor product chip (`customer_bundle_editor_page.dart`) — editor form, not a card.
  - Personal bundles open `CustomerBundleEditorPage` (a form) — not a details page.
  - Cart-row variant of `ProductCard` — horizontal cart row keeps named-route navigation.
  - Route generator / deep links / notification navigation — untouched; they build the same details pages.
- Providers: real app puts all repositories + global cubits **above MaterialApp** (`AppProviders`), and `DesignMotionScope`/`CartAnimationScope` wrap the Navigator via `MaterialApp.builder`, so the expanded route inherits them. The integration additionally captures the same instances lazily at activation (`.value` re-provision, never recreated/disposed) so hosts that scope providers inside a route (previews, widget tests) also work. Nothing provider-related is read at card build time; `CartCubit` stays behind the existing lazy `getCart:` closures.

## Architecture decisions
- Central layer: `lib/shared/widgets/expandable_transition.dart`
  - `ProductTransitionCoordinator` — pure, testable decisions: canExpand guard (collapsed/collapsing only), reduced-motion (OS setting or published reduced preset → zero duration), durations from `MotionTokens` (420ms open / 340ms close, expressive ×1.12), gesture config (down-only, threshold 0.18, velocity 650, minScale 0.92, resistance 0.85, no haptics, clampScrollPhysics).
  - `AppExpandableTransition` — owns the `ExpandableAnimationController` (disposed with the State) and per-source `Object` tags for source + slot. `expandOnTap: false`; the card's existing InkWell/GestureDetector calls `open`. Rapid-tap guard via controller phase + an `_opening` flag (also covers the one-frame suppression below). No-Navigator or disabled → caller's `fallback` (original `pushNamed`).
  - **GlobalKey suppression**: on activation, the source rebuilds one frame with `suppressGlobalKeys: true` (builders omit the cart-anchor `RepaintBoundary`) *before* `controller.expand()` captures the child, so neither the source nor the package's collapsed copy holds the anchor's GlobalKey during the transition. Restored on collapse (`onPhaseChanged`). The card's Add button is covered by the expanded route meanwhile, so capture is never needed in that window; Fly-to-Cart from the expanded details page uses the details page's own anchor (mounted once, unaffected).
  - `ExpandableTransitionScope` — marks expanded-page subtrees; `ProductCard` inside one flies no slot (nested taps still morph).
  - `ExpandableProductTransition` / `ExpandableBundleTransition` — supply the existing `ProductDetailsPage` (with `expandableSlotTag`) / `BundleDetailsPage`.
- Slot plumbing (additive, default-off): `ProductDetailsPage.expandableSlotTag` → `ProductDetailsBody` → `_CollapsingHero`, where the anchor wraps the slot (`anchor.wrap(Slot(image))`). In expandable mode the card keeps its editorial Hero widget (inert: no matching Hero in the expanded page) so existing hosts/tests see the same source tree; only the slot animates.
- Motion tokens added to `MotionTokens`: `productExpand` 420ms, `productCollapse` 340ms, `easeInOutCubic` both ways.
- `ProductCard.enableExpandableTransition` (default true) is the per-card kill switch; a caller `onTap` also bypasses expansion entirely (original behavior).

## Concurrent workstreams
- Baseline diff of target files at start: `concurrent-baseline-target-files.patch` (this folder). No git reset/checkout/restore/clean/stash used. Files re-read immediately before editing. One `flutter pub get` for the single new dependency (lockfile also gained the image-compression workstream's already-declared entries).
- Our edits to concurrently-modified files are additive (wrapper + conditional anchor) — the wrapper re-indents the wrapped subtree, which is inherent.
- Pub-cache instrumentation used briefly to diagnose the duplicate-slot issue was fully reverted (two exact inverse edits); the restored package files match the published 0.6.1 sources.

## Implementation progress
- [x] Phase A research + navigation audit
- [x] Phase B centralized layer (`expandable_transition.dart`, MotionTokens)
- [x] Phase C ProductCard integration (+ details slot plumbing)
- [x] Phase D verification: navigation/providers (capture), gestures (drag-dismiss test), accessibility (reduced-motion zero-duration, RTL test, package semantics/back), lifecycle (dispose, source-removal test), Fly-to-Cart coexistence (anchor outside slots; cart_animation + animated_add tests pass)
- [x] Phase E all entry points (ProductCard everywhere + assistant rows)
- [x] Phase F bundles (BundleListTile + home bundle card); personal-bundle editor documented unsuitable
- [x] Phase G regression tests + analyzer + real-app videos/profile measurements (below)

## Changed files (this workstream)
- `pubspec.yaml` (+1 line: `expandable_animation: ^0.6.1`), `pubspec.lock` (package entry)
- `lib/core/theme/motion_tokens.dart` (expand tokens)
- `lib/shared/widgets/expandable_transition.dart` (new)
- `lib/features/menu/presentation/views/widgets/product_card.dart` (expandable branch, slot image, `enableExpandableTransition`)
- `lib/features/menu/presentation/views/product_details_page.dart` (`expandableSlotTag` param)
- `lib/features/menu/presentation/views/widgets/product_details_body.dart` (slot plumbing)
- `lib/features/assistant/presentation/views/widgets/assistant_product_list.dart` (expandable row)
- `lib/features/bundles/presentation/views/widgets/bundle_list_tile.dart` (expandable tile)
- `lib/features/home/presentation/views/widgets/home_bundles_section.dart` (expandable bundle card)
- `test/expandable_transition_test.dart` (new, 11 tests)
- `docs/expandable-transitions/` (this tracker + baseline patch)

## Supported entry points
- Home carousels/sections, categories, search, favorites, see-all, banner related, details pairs (nested morph, no slot), assistant product rows — product details via expandable morph with image slot flight.
- Categories Bundles tab + home bundle cards — bundle details via container morph.
- Everything else keeps named-route navigation (listed under Navigation audit).

## Test results
- New: `flutter test test/expandable_transition_test.dart` → **11/11 pass** (coordinator guards, expand identity, add-to-cart independence incl. cart state change, rapid double-tap single open, back collapse, reduced motion, fallback route, source removal while open, RTL, drag-to-dismiss, bundle tile).
- Regression batch 1 (product_card_visual, product_card_price, modern_product_cards_visual, product_details_layout, product_details_load, banner_details_page, categories_navigation, categories_bundles_tab, cart_animation, animated_add_to_cart_button, favorites_load, featured_category, product_image_performance): **68 pass, 1 fail initially** (`modern_product_cards_visual` expected editorial Heroes) → fixed by retaining the inert source Hero (no test changes); re-run passes.
- Regression batch 2 (home_document_sections, home_section_order_parity, categories_document_sections, auth_login_navigation, product_subscription_navigation, search_debounce): **47/47 pass**.
- Bundle tests (bundle_pricing, bundle_product_image_strip) + categories_bundles_tab included above: pass.
- `flutter analyze` on all touched lib files + new test: **No issues found** (160s). `dart format` applied to touched files.

## Performance measurements
- Measured on the real app in profile mode on emulator-5554 (see "Real application verification" below). Google Sign-In's foreground activity had cleared; the signed-in Ahmed session and loaded catalogue were used. Config came from the project's own `tools/prepare_flutter_config.ps1` → `.env.flutter.json` (public allowlist, publishable key only).
- Package-published profile benchmarks (Flutter 3.50.1, 2026-12-04) for reference only — NOT this app/device: card-to-fullscreen with slot on iPhone 12 build avg 1.14ms / raster 2.64ms; on Snapdragon 765G Android build 3.04ms / raster 9.74ms with 56/422 raster frames over 16.7ms budget (gradient-artwork example content). Our integration keeps blur off, lays out content once (package scales surfaces), and reuses the existing image cache (no extra downloads/decodes).
- Frame timings: via Dart VM service `Flutter.Frame` events (`vm_service` collector, raw artifacts in `verification/frames-*.jsonl`). Android 17 emulator, x86_64 Skia/SwiftShader software raster, 1280×2856 @3x.
- Idle Home baseline (122 frames): build avg **3.74 ms** (p50 3.24, p95 8.26); raster avg **19.64 ms** (p50 19.28, p95 34.91). Emulator already exceeds the 16.7 ms raster budget at rest.
- 12 clean open/close cycles (453 frames): build avg **6.91 ms** (p50 4.81, p95 18.14, p99 29.04); raster avg **38.88 ms** (p50 35.29, p95 86.51, p99 116.46); total avg 77.03 ms (p95 162.74). Over 16.7 ms: build 29/453, raster 389/453. Incremental cost over idle: ~+3.2 ms build, ~+19 ms raster on this software-rendered emulator.
- Memory (`dumpsys meminfo`): TOTAL PSS 189,774 KB before → 196,895 KB after 20 cycles → 197,130 KB after 40 cycles (plateau, no unbounded growth). Native heap 44,224→46,120 KB; Dalvik heap did not grow.
- Network/image: `Flutter.ImageSizesForFrame` diff found no new product-image URLs during cycles (only 3 auto-advancing Home banner URLs). Structurally: the expandable path passes the already-loaded ProductModel into the same details page/cubit as the named route, does no repository reads, and wraps the same DbImage with the same cache keys. Per-interaction HTTP request counts are not exposed by this device (no tcpdump; 2 h netstats buckets) — no count is claimed.
- `dumpsys gfxinfo` does not reliably capture Flutter engine frames (4–16/burst); kept as raw evidence only.
- Visual review of 420 ms open / 340 ms close: coherent lift, corner-radius morph and scrim fade; no abrupt replacement or blank frame. **Durations unchanged** — no evidence justified a change.

## Real application verification (emulator-5554, profile mode)
Real-app flows recorded in `docs/expandable-transitions/verification/` (profile mode, signed-in session, approved public config): `flow1-home-expand-collapse.mp4`, `flow2-categories-expand-collapse.mp4`, `flow3-search-expand-collapse.mp4`, `flow4-favorites-expand-collapse.mp4`, `flow5-home-bundle-expand-collapse.mp4`, `flow6-nested-related-product.mp4`, `flow7-fly-to-cart-from-expanded.mp4`, `flow8-rtl-expansion.mp4`; screenshots `flow1-*.jpg`, `flight*.jpg`, `flow8-rtl-expanded.jpg`; helper `drive.ps1`.
- Nested related-product open: no duplicate GlobalKey / slot / provider errors / blank frames / navigation conflicts (logcat clean). Rapid open/close: 5 rapid taps → one page; 6 back/tap alternations → one page. Downward drag dismisses; scrolling does not. Quantity/options work. Rotation + resume while expanded kept the route alive; settings restored. Reduced motion (animation scales 0) appeared almost immediately; restored. Test favorite added then removed.
- Former blocker resolved: emulator became free; Google Sign-In activity cleared; project `prepare_flutter_config.ps1` supplied publishable-only config.

## Remaining limitations
- Personal-bundle editor, banner-CTA product opens, and cart-row taps intentionally keep normal navigation.
- Cards inside an expanded page (related/pairs) morph without their own slot flight (by design, see architecture).
- One-frame suppression delays expansion start by a single frame (~16ms) when the cart anchor is present.
- Drag-to-dismiss on the details page starts only from scroll-top (package coordination); with the page's explicit bouncing physics, overscroll bounce may precede the drag on iOS-style physics (kept intentionally).
- Nested expansion (pair card → its details) verified in the real app (`flow6-nested-related-product.mp4`).
- Shared-element image flight is load-dependent: the existing details page intentionally shows its skeleton until options/price/pairs load, so a cold open shows the skeleton in the expanded slot rather than the product image. When data is warm the image flight is visible. No blank frames. Changing this would require altering the details page's loading state, outside this task's boundary.
- Frame timings are from a software-rendered Android emulator at 3x density where even idle Home exceeds the 16.7 ms raster budget; no physical-device or 60/120 FPS claim is made.
- Per-interaction network request counts are not measurable with the available device tools; documented structurally above.
- One test cart line was added during Fly-to-Cart verification; other cart lines came from the concurrent Fly-to-Cart workstream. No cart business logic was modified.

## Safe rollback
1. Smallest: set `ProductCard.enableExpandableTransition` default to false / pass false at call sites — cards return to named-route + Hero behavior; assistant/bundle wrappers have their own fallbacks (set `enabled: false` equivalents by reverting their wrap).
2. Full: remove `expandable_animation` from `pubspec.yaml`, run `flutter pub get`, delete `lib/shared/widgets/expandable_transition.dart`, `test/expandable_transition_test.dart`, and this folder; revert the additive `expandableSlotTag` params in the two details files.
