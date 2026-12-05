# Design System V2 — Complete Numerical Proposal

**Status:** Review proposal only. No production files or runtime appearance were changed. Values below are exact app recommendations; standards are cited only where the official source defines the rule.

## V3 visual-review corrections (supersede affected V2 choices)

A read-only public settings query confirmed the effective published light brand: primary `#007C63`, secondary `#007B40`. Preserve these values in the current comparison. The source dark primary getter remains `#267660`. The earlier blue-family proposal (`#1D4ED8` / `#93B4FF`) is retired; V3 evaluates `#007E69` light and `#65D6BD` dark as unapproved green-family candidates. The candidate set is isolated in [v3_candidate_tokens.json](../../tools/design_system_catalog/assets/review/v3_candidate_tokens.json), and the observed snapshot is [published_theme_snapshot.json](../../tools/design_system_catalog/assets/review/published_theme_snapshot.json). The V2 contrast table below was calculated for the retired blue proposal; use the live V3 catalog's expanded current/candidate matrix for review. No database or production theme changes were made.

V3 visual candidates: IBM Plex Sans Arabic retained; product card title 16/600 and price 18/700; detail title 24/600 and price 24/700; button 52 high/radius12; compact button44 visual/48 hit; field min52/radius16; card radius16; icon24; interactive target48; sheet handle32×4 or40×4; compact page inset16/gutter12; tile min150/max240; product image1:1; banner16:9. The 150px tile threshold yields two columns at 360/390/430 widths and one column at320 under the stated 16px inset/12px gutter. These are review candidates, not approved migrations.

## Scope, units, and decision boundary

This is a native Flutter proposal for Ghem Sohob. Layout dimensions are Flutter logical pixels, font sizes are logical pixels, opacity is a 0–1 fraction, and motion is milliseconds. Apple HIG points and WCAG web CSS pixels are separate units and must not be directly converted. Proposed values do not authorize production migration. The live published design-theme value is not available in this source checkout.

## Brand/runtime finding

In [app_color.dart](../../lib/core/theme/app_color.dart), light primary is the mutable value initialized to fallback `#1D4ED8`; dark primary is a separate getter returning `#267660`. [DesignApplier](../../lib/features/design/data/design_applier.dart) writes the light storage only. [ThemeModeCubit](../../lib/core/theme/theme_mode_cubit.dart) switches the getter by appearance. Source provides no rationale for treating blue as approved identity or for switching to green in dark mode. The blue family below is therefore a proposal that requires product approval; the current dark green remains documented as runtime evidence until then. A published database theme must pass the same contrast gate before publication.

Recommended candidate: light `#1D4ED8`, hover `#2563EB`, pressed `#1E40AF`; dark `#93B4FF`, hover `#ADC6FF`, pressed `#7EA2F5`.

## Semantic color roles

Color values are opaque sRGB hex unless the role explicitly describes alpha. Do not use raw hue names in components. Text secondary is darkened to `#595959` for robust light-surface contrast; `#767676` is reserved for control boundaries and must still be checked per surface.

### light

| Semantic role | Value |
|---|---|
| `brand.primary` | `#1D4ED8` |
| `brand.primary.hover` | `#2563EB` |
| `brand.primary.pressed` | `#1E40AF` |
| `brand.secondary` | `#033A58` |
| `surface.canvas` | `#FFFFFF` |
| `surface.raised` | `#FFFFFF` |
| `surface.subtle` | `#F9FAFB` |
| `surface.selected` | `#DBEAFE` |
| `surface.disabled` | `#E5E7EB` |
| `text.primary` | `#1A1A1A` |
| `text.secondary` | `#595959` |
| `text.disabled` | `#4B5563` |
| `text.onPrimary` | `#FFFFFF` |
| `text.onSelected` | `#1E3A8A` |
| `text.onStatus` | `#FFFFFF` |
| `border.subtle` | `#D1D5DB` |
| `border.control` | `#767676` |
| `focus.ring` | `#1D4ED8` |
| `status.success.foreground` | `#166534` |
| `status.success.background` | `#F0FDF4` |
| `status.success.fill` | `#15803D` |
| `status.warning.foreground` | `#92400E` |
| `status.warning.background` | `#FFFBEB` |
| `status.warning.fill` | `#B45309` |
| `status.error.foreground` | `#B91C1C` |
| `status.error.background` | `#FEF2F2` |
| `status.error.fill` | `#B91C1C` |
| `status.info.foreground` | `#1E40AF` |
| `status.info.background` | `#EFF6FF` |
| `status.info.fill` | `#1D4ED8` |
| `overlay.scrim` | `#000000` |
| `skeleton.base` | `#E5E7EB` |
| `skeleton.highlight` | `#F3F4F6` |

### dark

| Semantic role | Value |
|---|---|
| `brand.primary` | `#93B4FF` |
| `brand.primary.hover` | `#ADC6FF` |
| `brand.primary.pressed` | `#7EA2F5` |
| `brand.secondary` | `#033A58` |
| `surface.canvas` | `#111827` |
| `surface.raised` | `#1B2432` |
| `surface.subtle` | `#232F3F` |
| `surface.selected` | `#1E3A5F` |
| `surface.disabled` | `#374151` |
| `text.primary` | `#F2F4F7` |
| `text.secondary` | `#AAB3C0` |
| `text.disabled` | `#B8C0CC` |
| `text.onPrimary` | `#111827` |
| `text.onSelected` | `#BFDBFE` |
| `text.onStatus` | `#111827` |
| `border.subtle` | `#374151` |
| `border.control` | `#8290A3` |
| `focus.ring` | `#93B4FF` |
| `status.success.foreground` | `#86EFAC` |
| `status.success.background` | `#052E23` |
| `status.success.fill` | `#86EFAC` |
| `status.warning.foreground` | `#FCD34D` |
| `status.warning.background` | `#422006` |
| `status.warning.fill` | `#FCD34D` |
| `status.error.foreground` | `#FCA5A5` |
| `status.error.background` | `#450A0A` |
| `status.error.fill` | `#FCA5A5` |
| `status.info.foreground` | `#7DD3FC` |
| `status.info.background` | `#082F49` |
| `status.info.fill` | `#7DD3FC` |
| `overlay.scrim` | `#000000` |
| `skeleton.base` | `#374151` |
| `skeleton.highlight` | `#4B5563` |

### Contrast matrix

Calculated using WCAG 2 relative luminance; text pairs require 4.5:1 and non-text focus/boundaries require 3:1 where needed to identify a control or state.

| Appearance | Foreground role/value | Background role/value | Ratio | Threshold | Result |
|---|---|---|---:|---:|---|
| light | text.primary `#1A1A1A` | surface.canvas `#FFFFFF` | 17.4:1 | 4.5:1 | PASS |
| light | text.primary `#1A1A1A` | surface.raised `#FFFFFF` | 17.4:1 | 4.5:1 | PASS |
| light | text.primary `#1A1A1A` | surface.subtle `#F9FAFB` | 16.65:1 | 4.5:1 | PASS |
| light | text.primary `#1A1A1A` | surface.selected `#DBEAFE` | 14.27:1 | 4.5:1 | PASS |
| light | text.primary `#1A1A1A` | surface.disabled `#E5E7EB` | 14.06:1 | 4.5:1 | PASS |
| light | text.secondary `#595959` | surface.canvas `#FFFFFF` | 7:1 | 4.5:1 | PASS |
| light | text.secondary `#595959` | surface.raised `#FFFFFF` | 7:1 | 4.5:1 | PASS |
| light | text.secondary `#595959` | surface.subtle `#F9FAFB` | 6.7:1 | 4.5:1 | PASS |
| light | text.secondary `#595959` | surface.selected `#DBEAFE` | 5.74:1 | 4.5:1 | PASS |
| light | text.secondary `#595959` | surface.disabled `#E5E7EB` | 5.66:1 | 4.5:1 | PASS |
| light | text.disabled `#4B5563` | surface.canvas `#FFFFFF` | 7.56:1 | 4.5:1 | PASS |
| light | text.disabled `#4B5563` | surface.raised `#FFFFFF` | 7.56:1 | 4.5:1 | PASS |
| light | text.disabled `#4B5563` | surface.subtle `#F9FAFB` | 7.23:1 | 4.5:1 | PASS |
| light | text.disabled `#4B5563` | surface.selected `#DBEAFE` | 6.19:1 | 4.5:1 | PASS |
| light | text.disabled `#4B5563` | surface.disabled `#E5E7EB` | 6.1:1 | 4.5:1 | PASS |
| light | text.onPrimary `#FFFFFF` | brand.primary `#1D4ED8` | 6.7:1 | 4.5:1 | PASS |
| light | text.onPrimary `#FFFFFF` | brand.primary.hover `#2563EB` | 5.17:1 | 4.5:1 | PASS |
| light | text.onPrimary `#FFFFFF` | brand.primary.pressed `#1E40AF` | 8.72:1 | 4.5:1 | PASS |
| light | status.success.foreground `#166534` | status.success.background `#F0FDF4` | 6.81:1 | 4.5:1 | PASS |
| light | status.warning.foreground `#92400E` | status.warning.background `#FFFBEB` | 6.84:1 | 4.5:1 | PASS |
| light | status.error.foreground `#B91C1C` | status.error.background `#FEF2F2` | 5.91:1 | 4.5:1 | PASS |
| light | status.info.foreground `#1E40AF` | status.info.background `#EFF6FF` | 8.01:1 | 4.5:1 | PASS |
| light | focus.ring `#1D4ED8` | surface.canvas `#FFFFFF` | 6.7:1 | 3:1 | PASS |
| light | focus.ring `#1D4ED8` | surface.raised `#FFFFFF` | 6.7:1 | 3:1 | PASS |
| light | focus.ring `#1D4ED8` | surface.subtle `#F9FAFB` | 6.41:1 | 3:1 | PASS |
| light | focus.ring `#1D4ED8` | surface.selected `#DBEAFE` | 5.49:1 | 3:1 | PASS |
| light | focus.ring `#1D4ED8` | surface.disabled `#E5E7EB` | 5.41:1 | 3:1 | PASS |
| light | border.control `#767676` | surface.canvas `#FFFFFF` | 4.54:1 | 3:1 | PASS |
| light | border.control `#767676` | surface.raised `#FFFFFF` | 4.54:1 | 3:1 | PASS |
| light | border.control `#767676` | surface.subtle `#F9FAFB` | 4.35:1 | 3:1 | PASS |
| light | border.control `#767676` | surface.selected `#DBEAFE` | 3.72:1 | 3:1 | PASS |
| light | border.control `#767676` | surface.disabled `#E5E7EB` | 3.67:1 | 3:1 | PASS |
| dark | text.primary `#F2F4F7` | surface.canvas `#111827` | 16.1:1 | 4.5:1 | PASS |
| dark | text.primary `#F2F4F7` | surface.raised `#1B2432` | 14.17:1 | 4.5:1 | PASS |
| dark | text.primary `#F2F4F7` | surface.subtle `#232F3F` | 12.3:1 | 4.5:1 | PASS |
| dark | text.primary `#F2F4F7` | surface.selected `#1E3A5F` | 10.44:1 | 4.5:1 | PASS |
| dark | text.primary `#F2F4F7` | surface.disabled `#374151` | 9.35:1 | 4.5:1 | PASS |
| dark | text.secondary `#AAB3C0` | surface.canvas `#111827` | 8.38:1 | 4.5:1 | PASS |
| dark | text.secondary `#AAB3C0` | surface.raised `#1B2432` | 7.37:1 | 4.5:1 | PASS |
| dark | text.secondary `#AAB3C0` | surface.subtle `#232F3F` | 6.4:1 | 4.5:1 | PASS |
| dark | text.secondary `#AAB3C0` | surface.selected `#1E3A5F` | 5.43:1 | 4.5:1 | PASS |
| dark | text.secondary `#AAB3C0` | surface.disabled `#374151` | 4.87:1 | 4.5:1 | PASS |
| dark | text.disabled `#B8C0CC` | surface.canvas `#111827` | 9.67:1 | 4.5:1 | PASS |
| dark | text.disabled `#B8C0CC` | surface.raised `#1B2432` | 8.51:1 | 4.5:1 | PASS |
| dark | text.disabled `#B8C0CC` | surface.subtle `#232F3F` | 7.39:1 | 4.5:1 | PASS |
| dark | text.disabled `#B8C0CC` | surface.selected `#1E3A5F` | 6.27:1 | 4.5:1 | PASS |
| dark | text.disabled `#B8C0CC` | surface.disabled `#374151` | 5.62:1 | 4.5:1 | PASS |
| dark | text.onPrimary `#111827` | brand.primary `#93B4FF` | 8.63:1 | 4.5:1 | PASS |
| dark | text.onPrimary `#111827` | brand.primary.hover `#ADC6FF` | 10.39:1 | 4.5:1 | PASS |
| dark | text.onPrimary `#111827` | brand.primary.pressed `#7EA2F5` | 7.07:1 | 4.5:1 | PASS |
| dark | status.success.foreground `#86EFAC` | status.success.background `#052E23` | 10.52:1 | 4.5:1 | PASS |
| dark | status.warning.foreground `#FCD34D` | status.warning.background `#422006` | 10.11:1 | 4.5:1 | PASS |
| dark | status.error.foreground `#FCA5A5` | status.error.background `#450A0A` | 8.51:1 | 4.5:1 | PASS |
| dark | status.info.foreground `#7DD3FC` | status.info.background `#082F49` | 8.32:1 | 4.5:1 | PASS |
| dark | focus.ring `#93B4FF` | surface.canvas `#111827` | 8.63:1 | 3:1 | PASS |
| dark | focus.ring `#93B4FF` | surface.raised `#1B2432` | 7.59:1 | 3:1 | PASS |
| dark | focus.ring `#93B4FF` | surface.subtle `#232F3F` | 6.59:1 | 3:1 | PASS |
| dark | focus.ring `#93B4FF` | surface.selected `#1E3A5F` | 5.59:1 | 3:1 | PASS |
| dark | focus.ring `#93B4FF` | surface.disabled `#374151` | 5.01:1 | 3:1 | PASS |
| dark | border.control `#8290A3` | surface.canvas `#111827` | 5.46:1 | 3:1 | PASS |
| dark | border.control `#8290A3` | surface.raised `#1B2432` | 4.81:1 | 3:1 | PASS |
| dark | border.control `#8290A3` | surface.subtle `#232F3F` | 4.17:1 | 3:1 | PASS |
| dark | border.control `#8290A3` | surface.selected `#1E3A5F` | 3.54:1 | 3:1 | PASS |
| dark | border.control `#8290A3` | surface.disabled `#374151` | 3.17:1 | 3:1 | PASS |

All authored text, status, fill, focus, and boundary pairs are included. Transparent overlays require compositing against the actual image/surface; arbitrary published overrides require a runtime/publish-time contrast gate. Disabled text is evaluated but WCAG contrast exemptions do not mean it should be made unreadable.

## Typography

Font: IBM Plex Sans Arabic; weights 400, 500, 600, 700. Tracking is 0 px for Arabic shaping. Honor OS text scaling; text-driven cards grow with content.

| Role | Size | Weight | Line-height ratio | Tracking | Purpose |
|---|---:|---:|---:|---:|---|
| `type.display.large` | 40 | 700 | 1.2 | 0 | Display | hero/marketing title |
| `type.display.small` | 32 | 700 | 1.2 | 0 | Display | compact hero title |
| `type.pageTitle` | 28 | 700 | 1.3 | 0 | Page heading | app bars and page titles |
| `type.sectionTitle` | 24 | 600 | 1.3 | 0 | Section heading | screen sections |
| `type.subheading` | 20 | 600 | 1.35 | 0 | Subheading | card/details headings |
| `type.productTitle` | 18 | 600 | 1.35 | 0 | Product name | product cards and product detail |
| `type.price` | 20 | 700 | 1.2 | 0 | Price | product/cart totals |
| `type.body.large` | 16 | 400 | 1.5 | 0 | Body large | descriptions and primary reading |
| `type.body.secondary` | 14 | 400 | 1.5 | 0 | Body secondary | supporting copy |
| `type.button.primary` | 16 | 600 | 1.25 | 0 | Primary button | primary actions |
| `type.button.compact` | 14 | 600 | 1.25 | 0 | Compact button | secondary/compact actions |
| `type.input` | 16 | 400 | 1.5 | 0 | Input | editable and search fields |
| `type.navigation` | 12 | 500 | 1.3 | 0 | Navigation label | bottom nav and tabs |
| `type.caption` | 12 | 400 | 1.4 | 0 | Caption | metadata; never essential-only tiny type |

Benchmark: Material role-based type guidance uses roughly 1.2 leading for large type and 1.5 for body; Apple calls for Dynamic Type and platform scaling. Sources: [Material typography](https://m3.material.io/styles/typography/applying-type); [Apple typography](https://developer.apple.com/design/human-interface-guidelines/typography).

## Spacing, shape, icon, elevation

- Spacing scale: `0, 2, 4, 8, 12, 16, 20, 24, 32, 40, 48, 64, 80` logical px. Semantic roles: `{"layout.page.compact":16,"layout.page.medium":24,"layout.page.wide":32,"layout.section":32,"layout.sectionInner":24,"layout.component":16,"layout.formGap":12,"layout.cardPadding":16,"layout.gridGutter.compact":12,"layout.gridGutter.wide":16,"layout.iconTextGap":8,"layout.controlInset":16}`. Existing 3, 5, 6, 10, 14, 18 values are deprecated as general-purpose spacing only; map each use by role, never by automatic rounding.
- Radius scale: `0, 4, 8, 12, 16, 24, 32, 999` px; full capsule 999 px. Roles: `{"button":12,"field":16,"card":16,"image":8,"badge":8,"dialog":24,"bottomSheet":24,"pill":999}`.
- Borders: 0, 1, 2 px; focus border 2 px.
- Icons: 12, 16, 20, 24, 32, 40, 48 px; interactive wrappers are 48×48 px minimum. Existing IconData stroke is not configurable; new vector strokes: 1.5 px at 20 px, 2 px at 24 px, 2.5 px at 40/48 px.
- Elevation levels: 0, 1, 3, 6. Recipes (color, alpha, blur, spread, x, y): `{"shadow.low":{"color":"#000000","opacity":0.08,"blur":4,"spread":0,"offsetX":0,"offsetY":2},"shadow.raised":{"color":"#000000","opacity":0.12,"blur":10,"spread":0,"offsetX":0,"offsetY":4},"shadow.modal":{"color":"#000000","opacity":0.16,"blur":24,"spread":0,"offsetX":0,"offsetY":8},"shadow.focus":{"color":"currentColor","opacity":0.07,"blur":12,"spread":0,"offsetX":0,"offsetY":3}}`. Omitted spread is 0. Exact cross-platform elevation recipes are app choices, not universal official values.
- Carbon’s published scale includes 2, 4, 8, 12, 16, 24, 32, 40, 48, 64, 80 px; Atlassian documents a related 8 px base scale. [Carbon spacing](https://www.carbondesignsystem.com/building-blocks/foundations/spacing/overview); [Atlassian spacing](https://atlassian.design/foundations/spacing). Shopify archive references are historical only and are not treated as current mobile guidance.

## Shared component and commerce geometry

Dimensions list intrinsic/content-driven behavior when fixed height would break text scaling. Hit region is distinct from visible glyph/control size.

### button

- Current: `{"height":52,"compact":40,"radius":14,"paddingX":16,"text":"16/600","gradient":"primaryColor → 18% white"}`
- Proposed: `{"height":52,"compactHeight":44,"minHitTarget":48,"paddingHorizontal":16,"radius":12,"text":{"size":16,"weight":600,"lineHeight":1.25},"icon":20,"disabledTreatment":"surface.disabled/text.disabled","fill":"solid semantic action role"}`
- Purpose: Primary, secondary, outlined, destructive action variants
- Evidence: `lib/shared/widgets/custom_btn.dart; lib/core/theme/tokens.dart`
- Benchmark: Carbon productive button48px; Apple target44pt; Android/Material target48dp https://www.carbondesignsystem.com/building-blocks/core/components/button/specifications https://developer.apple.com/design/human-interface-guidelines/buttons https://m1.material.io/usability/accessibility.html

### field

- Current: `{"height":"intrinsic; no fixed height","radius":18,"paddingHorizontal":18,"paddingVertical":16,"border":1,"focusBorder":1.5,"text":"16/600","hint":"14/600","helper":"12/400 max3","icon":20}`
- Proposed: `{"minHeight":52,"paddingHorizontal":16,"paddingVertical":12,"radius":16,"border":1,"focusBorder":2,"text":{"size":16,"weight":400,"lineHeight":1.5},"hint":{"size":14,"weight":400,"lineHeight":1.5},"helper":{"size":12,"weight":400,"lineHeight":1.5,"maxLines":3},"minHitTarget":48}`
- Purpose: Forms, addresses, checkout and auth
- Evidence: `lib/shared/widgets/custom_text_form_field.dart:11-280`
- Benchmark: WCAG text contrast; native target https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum https://m1.material.io/usability/accessibility.html

### search

- Current: `{"height":"intrinsic; no explicit fixed height","paddingHorizontal":16,"paddingVertical":12,"glyph":20,"value":"16/400","hint":"14/400","radius":999}`
- Proposed: `{"minHeight":52,"maxHeightAtBaseText":52,"paddingHorizontal":16,"paddingVertical":12,"glyph":20,"radius":999,"minHitTarget":48,"value":{"size":16,"weight":400,"lineHeight":1.5},"hint":{"size":14,"weight":400,"lineHeight":1.5}}`
- Purpose: Search entry and editable search field
- Evidence: `lib/shared/widgets/search_text_field.dart; lib/shared/widgets/search_pill.dart`
- Benchmark: M3 text-field design adapts to labels/errors; exact Flutter universal height NOT SPECIFIED. https://m3.material.io/foundations/

### otp

- Current: `{"length":6,"cellWidth":46,"height":"intrinsic","radius":12,"text":"18/600","verticalPadding":12,"gap":"MainAxisAlignment.spaceBetween"}`
- Proposed: `{"defaultLength":6,"cellWidthRule":"min(48, (availableWidth - 8*(digitCount-1))/digitCount); if below40 reduce gap to4; if still below40 use one accessible field","cellWidthMin":40,"cellWidthMax":48,"cellHeight":56,"gap":8,"radius":12,"text":{"size":18,"weight":600,"lineHeight":1.2},"hitTarget":48}`
- Purpose: One-time-code entry
- Evidence: `lib/features/auth/presentation/views/widgets/otp_code_input.dart:64-174`
- Benchmark: M3 touch target48dp; Apple44pt. Exact OTP cell dimensions NOT SPECIFIED. https://m1.material.io/usability/accessibility.html https://developer.apple.com/design/human-interface-guidelines/accessibility

### appBar

- Current: `"Material AppBar default toolbar; height not overridden in ThemeClass"`
- Proposed: `{"height":56,"systemSafeArea":"Scaffold/AppBar system inset, not in toolbar token","title":{"size":20,"weight":600,"lineHeight":1.3},"actionHitTarget":48}`
- Purpose: Page navigation and title
- Evidence: `lib/core/theme/theme_class.dart; app AppBar callsites`
- Benchmark: M3 small app bar; exact platform default varies by component/platform. https://m3.material.io/components/app-bars/

### bottomNavigation

- Current: `"Flutter BottomNavigationBar intrinsic platform geometry; label12/500; no explicit height"`
- Proposed: `{"contentHeight":64,"safeAreaInset":"add MediaQuery.systemGestureInsets.bottom / SafeArea bottom (not fixed token)","hitTarget":48,"icon":24,"label":{"size":12,"weight":500,"lineHeight":1.3}}`
- Purpose: Five-tab customer navigation
- Evidence: `lib/features/main/presentation/views/widgets/main_bottom_bar.dart`
- Benchmark: M3 switches to Navigation Rail at medium width; exact 64px is app choice. https://m3.material.io/foundations/desktop/components

### checkoutBottomBar

- Current: `{"padding":16,"borderTop":1,"buttonHeight":52,"composedContentHeight":85}`
- Proposed: `{"padding":16,"borderTop":1,"buttonHeight":52,"composedContentHeight":85,"safeArea":"system bottom inset added by host"}`
- Purpose: Sticky checkout/payment primary action; not main navigation
- Evidence: `lib/shared/widgets/primary_bottom_bar.dart`
- Benchmark: Apple layout respects system safe areas; exact bar dimensions NOT SPECIFIED. https://developer.apple.com/design/human-interface-guidelines/layout

### category

- Current: `{"circleDiameter":68,"slotGap":12,"slotWidth":80,"label":"12/500 x 2 lines at 1.5 plus4"}`
- Proposed: `{"circleDiameter":64,"labelGap":8,"slotWidth":80,"label":{"size":12,"weight":500,"lineHeight":1.5,"maxLines":2},"hitAreaMin":48}`
- Purpose: Home category carousel tile
- Evidence: `lib/features/home/presentation/views/widgets/category_circle_item.dart:15-115`
- Benchmark: No official universal category tile size; hit-area guidance https://m1.material.io/usability/accessibility.html https://developer.apple.com/design/human-interface-guidelines/accessibility

### productCard

- Current: `{"grid":{"maxWidth":240,"minWidth":150,"crossGap":12,"mainGap":12,"aspectWidthToHeight":0.6},"strip":{"wrapperWidth":180,"wrapperHeight":284,"ratio":0.634},"padding":12,"image":"Expanded remaining card area","title":"16/600 one line","metadata":"12/400 one line","price":"14–16 varies","favoriteVisual":28,"cartVisual":36}`
- Proposed: `{"grid":{"minTileWidth":160,"maxTileWidth":240,"maxColumns":4,"gutter":16,"widthRule":"min(240, (min(viewport,1024)-2*pagePadding-(columns-1)*16)/columns); columns=min(4,floor((available+16)/(160+16)))","minAspectWidthToHeight":0.6},"strip":{"width":180,"minHeight":300},"heightRule":"max(width/0.60, measured content height at active TextScaler); no fixed max height","imageAspectRatio":1,"padding":12,"title":{"size":18,"weight":600,"lineHeight":1.35,"maxLines":2},"metadata":{"size":12,"weight":400,"lineHeight":1.5,"maxLines":2},"price":{"size":20,"weight":700,"lineHeight":1.2},"favoriteHit":48,"addToCartHit":48}`
- Purpose: Product listings, carousel, cart variant
- Evidence: `lib/features/menu/presentation/views/widgets/product_card.dart:25-365; ProductsGridView:153-170`
- Benchmark: M3 adaptive layouts; Carbon uses component-size tokens, no universal product card ratio. https://m3.material.io/foundations/desktop/components https://www.carbondesignsystem.com/building-blocks/foundations/spacing/overview

### productImage

- Current: `{"grid":"Expanded within card ratio; no independent ratio","cart":{"width":76,"height":76},"hero":{"height":300,"width":"viewport"},"fit":"database-controlled cover/fill/etc"}`
- Proposed: `{"gridAspectRatio":1,"cartThumb":{"width":76,"height":76,"radius":8},"heroHeightRule":"min(0.75*availableWidth,420)","heroImageAspectRatio":1.3333333333333333,"fit":"cover with source focal point; do not stretch"}`
- Purpose: Catalog thumbnails, cart thumbnails, product hero
- Evidence: `lib/features/menu/presentation/views/widgets/product_image.dart; product_card.dart; product_details_body.dart`
- Benchmark: Image aspect ratios should be preserved; Apple guidance https://developer.apple.com/design/human-interface-guidelines/layout

### promoBanner

- Current: `{"height":216,"fit":"BoxFit.fill","assetCreativeRatio":"16:9 per tokens.dart comment","radius":"8 inline"}`
- Proposed: `{"aspectRatio":1.7777777777777777,"heightRule":"availableWidth*9/16","fit":"cover; center crop with editorial focal point","radius":8,"hitTarget":"full banner"}`
- Purpose: Hero and inline promotion banners
- Evidence: `lib/features/home/presentation/views/widgets/home_banner_section.dart; home_single_banner_section.dart; banner_image.dart`
- Benchmark: Preserve source image aspect ratio; Apple https://developer.apple.com/design/human-interface-guidelines/layout

### quantity

- Current: `{"productDetail":"18 glyph + 4px padding with BoxConstraints() →26 logical target","cartCard":{"visual":30,"glyph":18},"range":"1..99"}`
- Proposed: `{"visualButton":32,"hitTarget":48,"glyph":20,"stepperGap":8,"containerRadius":999,"value":{"size":16,"weight":600,"lineHeight":1.2},"minTouchSpacing":8}`
- Purpose: Increment/decrement quantity in product details and cart
- Evidence: `lib/features/menu/presentation/views/widgets/quantity_stepper.dart; product_card.dart:335-370`
- Benchmark: Current hit areas below Apple44/M3 48; WCAG target24 CSS px exception-based. https://developer.apple.com/design/human-interface-guidelines/accessibility https://m1.material.io/usability/accessibility.html https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum

### cartItem

- Current: `{"image":76,"padding":12,"marginBottom":12,"quantityButtons":30,"height":"content-driven"}`
- Proposed: `{"image":76,"padding":12,"marginBottom":16,"quantityHit":48,"height":"content-driven at text scale","title":{"size":16,"weight":600,"lineHeight":1.35},"supporting":{"size":12,"weight":400,"lineHeight":1.5}}`
- Purpose: Cart line item
- Evidence: `lib/features/menu/presentation/views/widgets/product_card.dart:_buildCartCard`
- Benchmark: M3 list rows adapt to content; no product commerce card size mandated. https://m3.material.io/foundations/

### checkout

- Current: `{"pagePadding":"AppLayout.pageBody 16 horizontal,12 top,16 bottom","sectionGaps":"12/16","stickyCTA":"52 button +16 padding"}`
- Proposed: `{"pagePadding":{"compact":16,"medium":24,"wide":32},"formGap":12,"sectionGap":24,"fieldMinHeight":52,"choiceRowMinHeight":48,"stickyButtonHeight":52,"hitTarget":48}`
- Purpose: Address, delivery, payment, totals and submit controls
- Evidence: `lib/features/checkout/presentation/views/widgets/checkout_page_body.dart; delivery_fulfillment_section.dart; primary_bottom_bar.dart`
- Benchmark: Apple safe-area layout guidance; M3 avoid overstretch on desktop. https://developer.apple.com/design/human-interface-guidelines/layout https://m3.material.io/foundations/desktop/components

### orderCard

- Current: `{"image":56,"padding":12,"radius":12,"contentHeight":"dynamic","actions":"source-defined"}`
- Proposed: `{"image":56,"padding":16,"radius":16,"actionTarget":48,"body":{"size":14,"weight":400,"lineHeight":1.5},"title":{"size":16,"weight":600,"lineHeight":1.35},"height":"content-driven"}`
- Purpose: Order history cards and actions
- Evidence: `lib/features/orders/presentation/views/widgets/order_card.dart`
- Benchmark: M3 list item height 56/72/88 dp based on line count; app card is content-driven. https://m3.material.io/foundations/

### loyalty

- Current: `{"cardPadding":12,"cardRadius":16,"redeemTargetMinHeight":44,"body":"14/400","icon/image":"source-specific"}`
- Proposed: `{"cardPadding":16,"cardRadius":16,"redeemVisualHeight":44,"redeemHitTarget":48,"body":{"size":14,"weight":400,"lineHeight":1.5},"balance":{"size":24,"weight":700,"lineHeight":1.2}}`
- Purpose: Points balance, reward card and redemption actions
- Evidence: `lib/features/loyalty/presentation/views/widgets/reward_card.dart; loyalty_page.dart`
- Benchmark: No official commerce loyalty metric; target recommendations https://m1.material.io/usability/accessibility.html https://developer.apple.com/design/human-interface-guidelines/accessibility

### subscription

- Current: `{"cardPadding":12,"icon":"Theme IconTheme size20","body":"Theme inherited","cardHeight":"intrinsic"}`
- Proposed: `{"cardPadding":16,"radius":16,"icon":24,"title":{"size":16,"weight":600,"lineHeight":1.35},"body":{"size":14,"weight":400,"lineHeight":1.5},"rowMinHeight":48,"cardHeight":"content-driven"}`
- Purpose: Subscription list summary and status
- Evidence: `lib/features/product_subscriptions/presentation/views/product_subscription_summary_card.dart`
- Benchmark: M3 list rows adapt to content; no subscription card size specified. https://m3.material.io/foundations/

### dialog

- Current: `{"radius":12,"width":"framework constraints","padding":"platform default"}`
- Proposed: `{"maxWidth":560,"viewportInset":16,"padding":24,"radius":24,"actionsMinHeight":48,"maxHeight":"viewport minus safe insets; content scrolls"}`
- Purpose: Alerts, confirmations, text entry
- Evidence: `lib/core/theme/theme_class.dart dialogTheme`
- Benchmark: M3 dialog adapts to window; no universal max-width transferable across platforms. https://m3.material.io/foundations/

### sheet

- Current: `{"topRadius":24,"handleWidth":100,"shadowBlur":16,"offsetY":4}`
- Proposed: `{"maxWidth":640,"viewportInset":0,"topRadius":24,"handleWidth":64,"handleHeight":4,"contentPadding":24,"actionHit":48,"maxHeight":"viewport minus safe/keyboard insets"}`
- Purpose: Bottom sheets and modal selection
- Evidence: `lib/core/theme/theme_class.dart; lib/core/theme/tokens.dart`
- Benchmark: Apple/M3 sheet measurements are platform/component-specific; exact shared value NOT SPECIFIED. https://m3.material.io/foundations/ https://developer.apple.com/design/human-interface-guidelines/layout

### snackbar

- Current: `{"floating":true,"radius":14,"hold":3000}`
- Proposed: `{"minHeight":48,"paddingHorizontal":16,"paddingVertical":12,"radius":12,"actionHit":48,"holdMs":4000}`
- Purpose: Transient status and undo feedback
- Evidence: `lib/core/theme/theme_class.dart; lib/core/theme/motion_tokens.dart`
- Benchmark: M3/Apple exact universal height/duration NOT SPECIFIED. https://m3.material.io/foundations/

### progress

- Current: `{"spinnerSize":"22 or 24","stroke":2.5,"track":"theme color"}`
- Proposed: `{"spinnerSize":24,"stroke":2,"linearTrackHeight":4,"circularTrackDiameter":24}`
- Purpose: Button loading and page progress
- Evidence: `lib/shared/widgets/custom_btn.dart; lib/core/theme/tokens.dart`
- Benchmark: Exact M3 values depend on progress variant; 24/4 are app decisions. https://m3.material.io/foundations/

## Responsive layout

Breakpoints retained from source: compact <600, medium 600–839, expanded 840–1199, large ≥1200. Minimum tested design viewport proposal 320 px. Page inset 16/24/32/32 px by class; content max 1024; reading max 720. Product grid min tile160, max tile240, max4 columns; gutter12 compact and16 otherwise. Let available width A = min(viewport,1024) − 2×pageInset; columns = min(4, floor((A+gutter)/(160+gutter))), bounded to at least1; tile width = min(240,(A−(columns−1)×gutter)/columns). Category grid tile min144, max columns2/3/4/4 by class. Safe areas come from Scaffold/SafeArea; keyboard causes scroll/reflow; text scaling stays content-driven; orientation recalculates width class; RTL uses directional insets and mirrors only directional glyphs. Material documents a 600–839 dp medium window range; exact product grid values are app decisions. [Material adaptive layouts](https://m3.material.io/foundations/desktop/components); [Apple layout](https://developer.apple.com/design/human-interface-guidelines/layout).

## Motion and haptics

Durations: `{"instant":0,"pressFeedback":100,"smallTransition":160,"stateTransition":220,"pageTransition":280,"sheetTransition":300,"complexTransition":400}` ms. Curves: `{"instant":"linear/no animation","pressFeedback":"easeOut","smallTransition":"easeInOutCubic","stateTransition":"easeInOutCubic","pageTransition":"easeOutCubic","sheetTransition":"easeOutCubic","complexTransition":"easeInOutCubic"}`. Reduce Motion sets nonessential transitions to 0 ms and pauses automatic marquee, autoplay, and shimmer; state changes remain immediate and navigation remains directly operable. Current source support exists in add-to-cart, shimmer, and category marquee but is not global. No haptics by default; optional discrete selection and completed-checkout feedback only when platform/customer preference permits. Official motion guidance is intent-based and does not set one universal duration. [Material motion](https://m3.material.io/styles/motion); [Apple motion](https://developer.apple.com/design/human-interface-guidelines/motion).

## Accessibility and interaction rules

- Shared native hit-region baseline: 48×48 Flutter logical px. Apple recommends 44×44 pt. WCAG 2.2 target-size criterion is 24×24 CSS px with defined exceptions; these units are not equivalent. [Material accessibility](https://m1.material.io/usability/accessibility.html); [Apple accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility); [WCAG 2.2](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum).
- WCAG AA text contrast: 4.5:1 normal and 3:1 large; non-text contrast 3:1 for visual information needed to identify controls/states. [WCAG contrast](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum); [WCAG non-text contrast](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html).
- Essential text baseline 12 px, system scaling allowed; no 10 px essential copy. Focus ring 2 px and 3:1 contrast. Provide screen-reader name/role/value and announce errors/loading completion. Errors use text and an icon/shape, not color alone. Keyboard/focus reaches every action.
- Respect safe-area and keyboard insets. Localize numbers/currency. RTL follows Directionality and mirrors semantic direction icons only.

## Explicit product approvals still required

1. Approve or replace the dark blue candidate `#93B4FF` versus current source green `#267660`; also confirm the whole light/dark brand family.
2. Confirm policy for published design overrides and enforce the contrast gate.
3. Review proposed shared component geometry on actual routes and approve before production migration.

Every canonical role has an explicit proposed value. Per-feature one-offs remain outside the canonical token set until measured and proposed explicitly.

