# Customer Screen Compliance Matrix

## Current Modern verification

The full route table is included. `test/material3_customer_route_smoke_test.dart` asserts and renders all 41 registered route entries plus 10 argument-driven destinations (51 total) at 390 × 844, in Arabic RTL and English LTR, light and dark modes. These are 204 route/locale/theme combinations. The harness uses preview repositories, a synthetic catalog/cart, local Modern design settings, and an in-memory map tile provider. No hosted Supabase or map tile service is used.

This route pass verifies route construction in the signed-out preview state. Authenticated feature content has separate fixture tests below; a successful signed-out route build alone does not imply its authenticated state was verified.

| Screen/state | Verification | Visual evidence |
| --- | --- | --- |
| Home shell | Seven widths: 320, 360, 390, 430, 600, 768, 1024; both locales/modes; no uncaught layout errors | Four route goldens |
| Product details | Populated synthetic product in all route modes; seven-width responsive pass | Four route goldens |
| Checkout | Synthetic populated cart in all route modes; seven-width responsive pass | Four route goldens |
| Orders | Empty state in all route modes | Four route goldens |
| All other 47 route destinations | Route generator/argument build in both locales and modes | Smoke assertion; not individually golden captured |
| Address book editor (`addressFormRoute`) | Guest route included above; signed-in page rendered with local place-search and in-memory map tile fixtures | Four `address_address-book_*` captures |
| Checkout address editor (`addAddressRoute`) | Route included above; signed-in page rendered with local place-search and in-memory map tile fixtures | Four `address_checkout_*` captures |
| `/my-subscriptions` | Guest route included above; authenticated page uses injected `SubscriptionRepository` and `ProductSubscriptionReader` fixtures | Four active/available captures; expired and empty states asserted |

The subscription fixture covers an active plan with remaining cups, an available product subscription, an expired plan in history, and explicit empty plan/product states. The screen now reads repositories through the existing Provider DI boundary. Production provider construction still uses the existing repository implementations.

The two address editors receive `TileProvider` through DI. Production DI supplies the real network-backed tile provider and normal OSM URL; offline fixtures supply a local synthetic tile and fixture URL. The place-search fixture returns an empty result and does not call a geocoder. Device geolocation is mocked in the address tests.

## Argument-driven destinations

The route smoke harness supplies synthetic values for assistant, product, bundle, subscription-plan details, order details, banner details, see-all products, OTP, order tracking, and leave-review routes. Email OTP also receives a synthetic email argument. Authentication, order progression, and review submission outcomes are not claimed as verified by route construction.

## Responsive, text and motion evidence

- Seven-width matrix across Arabic/English and light/dark passed for home, product details, and checkout.
- 2× text scaling at 320 × 844 passed on the same core routes in both locales and modes.
- Reduced-motion route behavior and the component-level motion token contract passed.
- The interactive M3 gallery dialog and bottom sheet open and dismiss in a local widget test.
- Current test evidence is Flutter widget rendering. Platform screen readers, physical device behavior, full keyboard traversal, and performance profiling remain unverified.

## Inherited baseline distinction

The inherited 38-route offline capture and its golden differences describe the copied shared-checkout baseline. They are not Modern-after screenshots and are not used as the pass criteria for the current 51-destination Modern matrix. Baseline commit and inherited paths are recorded in `implementation-baseline.md`.

## Foundation closure

The scanner scope covers all 525 Customer Dart files. Its 161 current candidates are individually classified in `ast-review.md`; the measured unresolved unauthorized design-value count is zero. Central governance includes semantic/state colors, the IBM Plex Sans Arabic Material 3 type scale, spacing and dimensions, icons, geometry, borders, elevation, opacity, motion, breakpoints, 48dp interaction targets, and text/contrast constraints for supported dynamic renderers. Dynamic theme, welcome, and published-section contracts remain available.

This matrix documents Flutter widget rendering and isolated synthetic states. Physical devices, assistive technology, hardware keyboard traversal, and raster profiling remain final integration checks.
