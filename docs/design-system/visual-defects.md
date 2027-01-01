# Customer screen visual audit

## Latest route comparison review · 2026-12-31

The current `route-capture-manifest.json` records **54 route entries** across
Arabic/English and phone/wide viewports (**216 comparisons**). **60 comparisons
have no golden file** across these 15 routes: `/splash`,
`phoneSignupEntryRoute`, `/my-subscriptions`, `addressFormRoute`,
`addAddressRoute`, `assistantRoute`, `productDetailsRoute`,
`bundleDetailsRoute`, `/subscription-plan-details`, `orderDetailsRoute`,
`bannerDetailsRoute`, `seeAllProductsRoute`, `otpRoute`, `trackOrderRoute`,
and `leaveReviewRoute`. No baselines were generated.

The route harness initially passed a raw `SubscriptionPlan` to the details
route, whose generator requires `SubscriptionPlanDetailsArgs`. The synthetic
fixture now uses that wrapper, and the isolated route audit passed **1/1** with
all 54 routes rendered and **0 render errors**. The manifest lists 216 intended
captures; the screenshot folder contains 156 files because the other 60 have
no golden file. This test records visual differences without treating an
unreviewed image as approved.

The other **156 comparisons differ** from an existing golden, with reported
pixel deltas from **0.08% to 93.29%**. Spot review of the stored master/test
images identified fixture and content changes that need separate review before
any baseline update:

- `/subscription-details` (about 92.9–93.3%) and `addCardRoute` (about
  59.6–72.7%) compare the current `MyApp(previewMode: true)` rendering against
  older sign-in-wall goldens. `AuthGuard` intentionally reveals protected
  destinations in preview mode; a normal signed-out app session still shows
  the sign-in wall. These are capture-fixture mismatches, not evidence that the
  production auth gate was removed.
- `welcomeView` (about 59.0–60.9%) shows different hero artwork in the current
  capture and golden. The images do not establish whether the artwork change
  was an approved product decision, so this remains an owner/design review
  item.
- `/subscription-plan-details` has no golden at all. The new subscription
  buyer/quote path is covered by widget tests, but its route appearance is not
  covered by a golden comparison.

These findings explain representative failures; they do not clear all 156
differences. The route audit still has no approved matching baseline set for
the changed fixture/assets, and the new Subscription Details route plus the
Admin ZATCA workspace need dedicated visual captures. Preserve the existing
goldens until their intended fixture and artwork are reviewed.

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
