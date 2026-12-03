# Customer screen visual audit

## Coverage status

- Static customer routes captured: **38** in Arabic and English at two viewport sizes (152 PNGs).
- Baseline visual review: **38 route screens** captured in Arabic/English at 390 × 844 and 1280 × 800 logical pixels, then overview-reviewed from contact sheets. This is not the complete requested state/device verification matrix; fully verified screens remain **0**.
- Source screen candidates: **74** page/view files across 31 feature areas.
- Route classes found in `AppRoutes` and `AppRouteGenerator`: **51** unique classes; the source includes splash/session entry behavior as well. Static route declarations do not prove each screen is reachable in the current runtime.
- Component preview states visually inspected in Widgetbook: **7** states for shared app controls. These do not count as customer application screens.

Actual route PNGs were produced by the root Flutter widget-test harness mounting `MyApp(previewMode: true)` with the app asset bundle, IBM Plex Sans Arabic, and icon fonts loaded. It rendered the real `AppRoutes` screens with the app’s offline/unauthenticated preview repositories, then captured both locales at 390 × 844 and 1280 × 800. Reviewed contact sheets: [Arabic phone](screenshots/routes-ar-contact-sheet.png), [English phone](screenshots/routes-en-contact-sheet.png), [Arabic wide](screenshots/routes-ar-wide-contact-sheet.png), [English wide](screenshots/routes-en-wide-contact-sheet.png). The per-route capture and exception record is [route-capture-manifest.json](route-capture-manifest.json). These frames show offline/unauthenticated content, not live customer data.

The separate Widgetbook screenshots show actual `CustomBtn` and `CustomTextFormField` component states, not route screenshots.

## Unvisited and blocked

Three static routes are skipped by the offline capture harness: `addressFormRoute` and `addAddressRoute` embed an OpenStreetMap tile layer that would make external requests; `/my-subscriptions` directly constructs a Supabase repository and bypasses the preview provider. They are documented in the manifest. `AppRouteGenerator` also has model/argument route cases not represented by static `AppRoutes`; the exact route and fixture requirements are listed there. Product details, bundles, orders, banners, assistant, OTP, track order, review and see-all results therefore remain unvisited.

No customer session or live backend data was used. Auth-gated pages render their existing signed-out state; catalog and list pages render the offline/empty state where the preview repository supplies one. Loading/error/success data states, keyboard, accessibility, text scaling, wide layouts, navigation transitions and external payment interactions remain unverified. No live customer data was entered or transmitted.

## Required route walkthrough after test entry is available

For each reachable route, record screenshot files and source route, then check Arabic/English, small/large width, keyboard + safe area, system text scaling, focus/validation, semantics/tap targets, loading/empty/error/success, and navigation/back transitions. Record blocked routes with the exact prerequisite. Verify without altering backend, Supabase, authentication, payment or admin behavior.

No visual design defect has been confirmed from the baseline captures. Wide screenshots show that some primary content expands close to the full 1280 px width while other content stays narrowly centered. This is a responsive-design review candidate, not a confirmed defect; intended wide-screen composition needs review before any appearance change. AST and source-only candidates remain in [ast-findings.csv](ast-findings.csv) and [findings.csv](findings.csv).
