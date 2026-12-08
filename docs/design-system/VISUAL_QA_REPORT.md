# Customer Material 3 Visual QA

## Flutter-rendered evidence

All captures below are produced by Flutter widget rendering with the bundled IBM Plex Sans Arabic and Material icon fonts. Data is synthetic; external services are not required.

| Evidence set | Scope |
| --- | --- |
| `test/goldens/material3_light_ar_360px_large_text.png`, `material3_light_en_412px_large_text.png`, `material3_dark_ar_412px_large_text.png`, `material3_dark_en_960px_large_text.png` | Component/state gallery, 1.25× text, Arabic/English, light/dark, compact/expanded |
| `test/goldens/material3_routes/{home,product_details,checkout,orders}_{light,dark}_{ar,en}.png` | 16 real route captures for home, populated product details, populated checkout, and empty orders |
| `test/goldens/material3_routes/address_{address-book,checkout}_{light,dark}_{ar,en}.png` | Eight local-tile captures for both address editors |
| `test/goldens/material3_routes/subscriptions_{light,dark}_{ar,en}.png` | Four authenticated subscription captures with active and available fixtures |

Rendered screenshots were visually inspected after capture. Address tiles are generated in memory and use no hosted tile requests. Subscription rows use Provider-injected fakes and do not initialize Supabase.

## Current route and responsive verification

`test/material3_customer_route_smoke_test.dart` asserts all 41 `AppRoutes.routes` entries plus 10 argument-driven destinations (51 total) across both locales and both brightness modes at 390 × 844. It uses the actual `MyApp` route generator. The two map editors and the subscriptions route are no longer excluded. Signed-in map and authenticated subscriptions content are separately covered by fixture tests.

`test/material3_responsive_route_matrix_test.dart` passed the seven-width matrix (320/360/390/430/600/768/1024 logical pixels) for home, product details, and checkout in Arabic/English and light/dark. Its 2× text test also passed at 320 × 844 for those routes and all four locale/theme combinations.

The 38-route offline capture and mismatch report in the inherited route manifest remain historical baseline evidence. They are not Modern visual parity evidence. The live Modern smoke pass checks route construction for every current route; only the screenshot sets listed above have pixel baselines.

## Design and interaction checks

- `test/material3_theme_contract_test.dart`: complete light/dark ColorScheme roles, semantic states, IBM Plex Sans Arabic Material 3 type roles, Classic fallback, 48dp controls, and Material navigation.
- `test/quantity_stepper_accessibility_test.dart`: localized semantics and 48dp controls.
- `test/platform_route_reduced_motion_test.dart`: route timing follows the system reduced-motion preference.
- `test/material3_address_forms_offline_test.dart`: both address editors render across Arabic/English and light/dark with local search/geolocation/map fixtures.
- `test/material3_authenticated_subscriptions_test.dart`: active/available, expired history, and empty states using injected preview repositories.
- `tools/design_system_catalog/test/v3_m3_gallery_test.dart`: interactive dialog and bottom sheet.
- `dart run tool/design_system_ast_audit.dart --check`: exact AST exception inventory passes; every current candidate has an individual recorded disposition in `ast-review.md`.

These are widget tests, not physical-device certification. TalkBack, VoiceOver, switch control, platform keyboard traversal, and UI/raster profiling remain outside the evidence collected here. This report does not claim those checks or complete application-wide design-token compliance.

## Final foundation closure

The Customer AST scanner now reports 161 individually classified findings and zero unresolved unauthorized design values across 525 parsed Dart files. The report retains dynamic Theme Studio, welcome, and published home-section styling under centralized size/line-height/letter-spacing bounds and foreground contrast checks. Provider marks, locale/data direction, state gradients, and input masks have narrow occurrence-level dispositions. Color, typography, spacing, dimensions, icons, geometry, borders, elevation, opacity, motion, responsive sites, and shared component evidence are represented in the generated inventory.

Flutter-rendered captures listed above remain the visual evidence. The home route fixture now freezes the clock, eliminating a sun/moon golden difference after 17:00; the light/dark English/Arabic home captures were regenerated under that fixed fixture and inspected. Physical device, screen-reader, hardware-keyboard, and UI/raster performance checks are deferred to final integration verification.
