# Admin Material 3 screen compliance matrix

## Scope and verification model

The registered Admin navigation model contains **43 feature destinations** plus the `more` destination index. The Admin app was built with the isolated synthetic Auth/PostgREST server (`tool/admin_m3_synthetic_api.mjs`); no hosted tenant, Supabase data, Customer app, or live write endpoint was used. The synthetic server returns 403 for non-GET requests. The captured route set contains an authenticated Flutter-rendered English/LTR, light, 1440px viewport for each registered destination and the `more` index.

The evidence is a rendered-screen review and a regression ratchet, not a waiver of design compliance. Shared tokens and components remain the approved implementation. The visual editor's authored preview/theme color values are the individually reviewed AST exceptions listed in `AST_EXCEPTIONS.md`.

## Shared system adoption

| Surface | Centralized treatment | Evidence |
|---|---|---|
| Theme | Material 3 light/dark ColorSchemes, complete type scale, semantic status ThemeExtension, controls and picker themes | `admin_design_system_theme_test.dart`; full suite |
| Density and geometry | Compact, Standard, Comfortable profiles, shared spacing/size/radius/border/elevation tokens | appearance and component tests; rendered density and responsive captures below |
| Shell and navigation | Common sidebar, app bar, search, locale/theme actions and page frame | authenticated route captures; shell tests |
| Headers/actions | shared page header, refresh, create, toolbar and filter actions | shared widget tests and all destination captures |
| Data surfaces | common directory panel, status badge, KPI, pagination, table patterns and state views | shared goldens after visual review; route captures |
| Dialogs/forms | shared dialog chrome, field/control geometry, focus styles and semantic colors | form/dialog focused tests and complete suite |
| Governance | AST scanner covers the complete Admin `lib/` tree; exact per-file/per-rule baseline with documented remaining preview-theme literals | `design_token_ast_scan_test.dart`; full-tree ratchet |

## Authenticated route evidence

All route links below are actual Flutter-rendered captures at 1440px, English/LTR, light theme. Synthetic fixtures populate operational screens where a page has a list or metric state. Pages that need an explicit user selection (such as employee compensation) were interacted with during the authenticated visual session. The Customer websites route initially painted as a flat gray rectangle. Replacing its feature-specific Card with the shared AdminDirectoryPanel resolved the issue. The refreshed authenticated fixture capture now visibly includes the record title, description, contact fields, and pagination.

| Group | Route | Rendered capture |
|---|---|---|
| Management | `dashboard` | [PNG](../../../../artifacts/admin-m3-route-dashboard-en-light-1440.png) |
| Management | `orders` | [PNG](../../../../artifacts/admin-m3-route-orders-en-light-1440.png) |
| Management | `products` | [PNG](../../../../artifacts/admin-m3-route-products-en-light-1440.png) |
| Management | `categories` | [PNG](../../../../artifacts/admin-m3-route-categories-en-light-1440.png) |
| Management | `bundles` | [PNG](../../../../artifacts/admin-m3-route-bundles-en-light-1440.png) |
| Management | `optionGroups` | [PNG](../../../../artifacts/admin-m3-route-optionGroups-en-light-1440.png) |
| Management | `carts` | [PNG](../../../../artifacts/admin-m3-route-carts-en-light-1440.png) |
| Operations | `pos` | [PNG](../../../../artifacts/admin-m3-route-pos-en-light-1440.png) |
| Operations | `kitchen` | [PNG](../../../../artifacts/admin-m3-route-kitchen-en-light-1440.png) |
| Operations | `delivery` | [PNG](../../../../artifacts/admin-m3-route-delivery-en-light-1440.png) |
| Operations | `tables` | [PNG](../../../../artifacts/admin-m3-route-tables-en-light-1440.png) |
| Operations | `eventRequests` | [PNG](../../../../artifacts/admin-m3-route-eventRequests-en-light-1440.png) |
| Operations | `inventory` | [PNG](../../../../artifacts/admin-m3-route-inventory-en-light-1440.png) |
| Operations | `stockMovements` | [PNG](../../../../artifacts/admin-m3-route-stockMovements-en-light-1440.png) |
| Operations | `payments` | [PNG](../../../../artifacts/admin-m3-route-payments-en-light-1440.png) |
| People | `customers` | [PNG](../../../../artifacts/admin-m3-route-customers-en-light-1440.png) |
| People | `auditLog` | [PNG](../../../../artifacts/admin-m3-route-auditLog-en-light-1440.png) |
| People | `deliveryZones` | [PNG](../../../../artifacts/admin-m3-route-deliveryZones-en-light-1440.png) |
| People | `branches` | [PNG](../../../../artifacts/admin-m3-route-branches-en-light-1440.png) |
| People and HR | `staff` | [PNG](../../../../artifacts/admin-m3-route-staff-en-light-1440.png) |
| People and HR | `roles` | [PNG](../../../../artifacts/admin-m3-route-roles-en-light-1440.png) |
| People and HR | `hrDashboard` | [PNG](../../../../artifacts/admin-m3-route-hrDashboard-en-light-1440.png) |
| People and HR | `hrAttendance` | [PNG](../../../../artifacts/admin-m3-route-hrAttendance-en-light-1440.png) |
| People and HR | `hrSchedules` | [PNG](../../../../artifacts/admin-m3-route-hrSchedules-en-light-1440.png) |
| People and HR | `hrLeave` | [PNG](../../../../artifacts/admin-m3-route-hrLeave-en-light-1440.png) |
| People and HR | `hrPayroll` | [PNG](../../../../artifacts/admin-m3-route-hrPayroll-en-light-1440.png) |
| People and HR | `hrOffboarding` | [PNG](../../../../artifacts/admin-m3-route-hrOffboarding-en-light-1440.png) |
| People and HR | `hrFinance` | [PNG](../../../../artifacts/admin-m3-route-hrFinance-en-light-1440.png) |
| People and HR | `hrCompensation` | [PNG](../../../../artifacts/admin-m3-route-hrCompensation-en-light-1440.png) |
| People and HR | `hrSettings` | [PNG](../../../../artifacts/admin-m3-route-hrSettings-en-light-1440.png) |
| Growth | `coupons` | [PNG](../../../../artifacts/admin-m3-route-coupons-en-light-1440.png) |
| Growth | `banners` | [PNG](../../../../artifacts/admin-m3-route-banners-en-light-1440.png) |
| Growth | `loyalty` | [PNG](../../../../artifacts/admin-m3-route-loyalty-en-light-1440.png) |
| Growth | `subscriptions` | [PNG](../../../../artifacts/admin-m3-route-subscriptions-en-light-1440.png) |
| Growth | `subscriptionPlans` | [PNG](../../../../artifacts/admin-m3-route-subscriptionPlans-en-light-1440.png) |
| Growth | `reviews` | [PNG](../../../../artifacts/admin-m3-route-reviews-en-light-1440.png) |
| Growth | `notifications` | [PNG](../../../../artifacts/admin-m3-route-notifications-en-light-1440.png) |
| Growth | `emailDesign` | [PNG](../../../../artifacts/admin-m3-route-emailDesign-en-light-1440.png) |
| Growth | `aiKnowledge` | [PNG](../../../../artifacts/admin-m3-route-aiKnowledge-en-light-1440.png) |
| Content | `content` | [PNG](../../../../artifacts/admin-m3-route-content-en-light-1440.png) |
| Content | `appearance` | [PNG](../../../../artifacts/admin-m3-route-appearance-en-light-1440.png) |
| Content | `visualEditor` | [PNG](../../../../artifacts/admin-m3-route-visualEditor-en-light-1440.png) |
| Content | `websites` | [PNG](../../../../artifacts/admin-m3-route-websites-en-light-1440.png) **Verified after shared-panel migration** |
| Navigation | `more` | [PNG](../../../../artifacts/admin-m3-route-more-en-light-1440.png) |

## Responsive, locale, theme, density and input evidence

| Scenario | Actual Flutter capture |
|---|---|
| English/LTR light, 360px | [PNG](../../../../artifacts/admin-m3-orders-en-light-360.png) |
| English/LTR light, 768px | [PNG](../../../../artifacts/admin-m3-orders-en-light-768.png) |
| English/LTR light, 1024px | [PNG](../../../../artifacts/admin-m3-orders-en-light-1024.png) |
| English/LTR light, 1280px | [PNG](../../../../artifacts/admin-m3-orders-en-light-1280.png) |
| English/LTR light, 1440px | [PNG](../../../../artifacts/admin-m3-orders-en-light-1440.png) |
| English/LTR light, 1920px | [PNG](../../../../artifacts/admin-m3-orders-en-light-1920.png) |
| Arabic/RTL light, 360px | [PNG](../../../../artifacts/admin-m3-orders-ar-light-360.png) |
| Arabic/RTL light, 1440px | [PNG](../../../../artifacts/admin-m3-orders-ar-light-1440.png) |
| Arabic/RTL dark, 1440px | [PNG](../../../../artifacts/admin-m3-orders-ar-dark-1440.png) |
| Keyboard focus traversal | [PNG](../../../../artifacts/admin-m3-orders-keyboard-focus-1440.png) |
| Compact density | [PNG](../../../../artifacts/admin-m3-orders-compact-1440.png) |
| Standard density | [PNG](../../../../artifacts/admin-m3-orders-standard-1440.png) |
| Comfortable density | [PNG](../../../../artifacts/admin-m3-orders-comfortable-1440.png) |
| Gallery English/dark/large text/compact/360px | [PNG](../../../../artifacts/admin-m3-phase2-gallery-en-dark-large-compact-360.png) |

The six requested viewport widths were visually reviewed on the Orders route; narrow layout uses responsive cards and horizontally scrollable status tabs. Arabic RTL was inspected at narrow and desktop widths. Dark and light variants, density controls, keyboard focus, and large-text layout were exercised in the Flutter renderer/gallery. These cross-cutting variants are representative checks, not a claim that every single route was captured in every combination.

## Outstanding visual QA

- `websites`: re-rendered after the shared-panel migration; title, description, customer ID, email, phone, theme, search, and pagination are visible in the refreshed 1440px capture.
- Browser logs also include the fixture server's expected realtime WebSocket 404 because the isolated server deliberately does not implement Realtime.
- HR dashboard and compensation have populated values in the local session. Compensation requires choosing the synthetic employee, consistent with its normal interaction.
- Five test skips are environment-gated; details are in `PHASE_2_QA_INVENTORY.md`.
