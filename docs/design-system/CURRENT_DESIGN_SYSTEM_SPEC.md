# Current Design System — Source-Backed Runtime Specification

This report records checked-in source defaults and state-dependent behavior. A read-only public settings query confirmed the live light customer theme on 2026-12-03; the sanitized snapshot is at [published_theme_snapshot.json](../../tools/design_system_catalog/assets/review/published_theme_snapshot.json). Dimensions are Flutter logical pixels unless noted.

## Color and runtime behavior

- Light primary fallback: `#1D4ED8`; light hover/deep: `#2563EB` / `#1E40AF` (`lib/core/theme/app_color.dart:11-25`). The mutable light primary can be replaced by the published design theme (`lib/features/design/data/design_applier.dart:20-24`).
- Dark primary: `#267660`. The getter returns this value when dark mode is active; the design applier setter changes only light storage. Source contains no rationale for the light published green / dark runtime green distinction.
- Effective published light theme: primary `#007C63`; secondary `#007B40`; background `#F8FAF8`; surface `#FFFFFF`; text `#22332D` / `#07602C`; border `#E3E9E4`; success `#2E7D32`; error `#DC2626`; disabled `#667085`. Brand names read as `غيم وسحب` / `Ghem & Sohob`. No theme record was modified. Dark primary remains the separate source getter `#267660`.
- Light canvas/card: `#FFFFFF`; surface: `#F9F9F9`; border: `#E6E6E6`; default secondary text: `#797979`. Dark canvas: `#111827`; card/surface: `#1B2432`; primary text: `#F2F4F7`; secondary text: `#AAB3C0`; border: `#3A3A3A`.
- Source status values include success `#22C55E` / deep `#15803D`, error `#DC2626` / deep `#B91C1C`, unread `#FF3B30`; light skeleton `#E9E9E9` / `#F7F7F7` and dark skeleton surfaces.
- Input text is interpolated 35% from the active border toward black (`app_color.dart:84`): approximately `#969696` light and `#262626` dark. Computed contrast on the field surfaces is about 2.71:1 and 1.03:1. Secondary `#797979` on white is 4.35:1; on `#F5F5F5` it is 3.99:1. Each is below 4.5:1 for normal text.
- `CustomBtn` blends 18% white into the active primary endpoint. The dark green endpoint is approximately `#4D8F7D`, giving white text about 3.79:1.
- Scrim alpha is `0x8A` (54.12%); soft/medium/strong shadows use `0x14` (7.84%), `0x1F` (12.16%), `0x4D` (30.20%); photo scrim `0x59` (34.90%); subtle overlay `0x11` (6.67%).

## Type and foundations

- Typeface: IBM Plex Sans Arabic; weights 400, 500, 600, 700. Size inventory: 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 26, 28, 32, 36, 40 px. Line-height presets: 1.0, 1.15, 1.3, 1.4, 1.5, 1.75. Source: `lib/core/theme/typography.dart`.
- Spacing includes core 0, 2, 4, 8, 12, 16, 24, 32, 48, 64 and contextual 3, 5, 6, 10, 14, 18, 20 px.
- Radius aliases: 0, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 30, 32, 999 px. Current elevation aliases include 0, 1.5, 6.
- Responsive classes: compact <600; medium 600–839; expanded 840–1199; large ≥1200. Content max width 1024; reading width 720; page inset 16 compact/24 otherwise. Product grid min width150, max240, max4 columns, grid child aspect width:height0.60.

## Shared geometry

- `CustomBtn`: 52 default, 40 compact, horizontal inset16, radius14; 16/600 text; gradient to 18% white.
- `CustomTextFormField`: intrinsic height; radius18; horizontal inset18, vertical16; resting border1, focus1.5; input16/600, hint14/600, helper12/400 up to3 lines; icon20.
- `SearchPill` / `SearchTextField`: intrinsic height; inset16×12; icon20; input16/400, hint14/400; capsule radius999.
- OTP: default6 digits, width46 each, intrinsic height, radius12, text18/600, vertical inset12, spread with `spaceBetween`.
- Back control: visual circle40, touch44. Category circle actual diameter68, 80-wide slot, label12/500 up to2 lines. Product favorite visual28; add-to-cart visual36.
- Product grid uses whole-card width:height ratio0.60, max width240, min width150, gutters12. Product strip wrapper is180×284 (ratio0.634). These are separate contexts; neither ratio describes the product image. Grid image expands into remaining card area. Cart thumbnail76×76; detail hero height300.
- Home banner height216; source uses fill fitting and creative assets are noted as 16:9 in tokens. Quantity buttons include30×30 cart controls and an approximately26 px detail control.
- Main navigation is `MainBottomBar` with Flutter `BottomNavigationBar`; `PrimaryBottomBar` is the sticky checkout action bar: padding16 + button52 + divider1 =85 px content before host safe inset.
- Source shadows: tile black alpha31/255, blur4, spread0, offset(0,4); floating alpha31/255, blur10, offset(0,4); sheet alpha31/255, blur16, offset(0,4); lifted alpha20/255, blur16, offset(0,-4); focus accent alpha0.07, blur12, offset(0,3).
- Reduced-motion handling is partial: add-to-cart, shimmer, and category marquee consult the platform preference; there is no universal motion policy.

The adjacent token and component inventories hold the exhaustive source records. Proposed replacements, calculated contrast pairs, benchmarks, and migration implications are in the V2 reports. No application behavior or runtime appearance was changed in this report pass.
