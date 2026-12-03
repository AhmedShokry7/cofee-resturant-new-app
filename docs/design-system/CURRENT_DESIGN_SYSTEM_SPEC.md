# Current design system specification

Generated from current Flutter source and existing audit evidence. See [CURRENT_DESIGN_TOKENS.csv](CURRENT_DESIGN_TOKENS.csv) for the full declaration and deduplicated source candidate inventory and [COMPONENT_DIMENSIONS_MATRIX.csv](COMPONENT_DIMENSIONS_MATRIX.csv) for every widget declaration and dimension token.

## Coverage and limits

The AST audit parsed 516 Dart files, extracted 249 tokens (44 color declarations), identified 410 widget classes, 838 resolved static constants, 423 unresolved constants, 96 inherited-theme reads, 148 responsive sites, 51 motion sites and 15 same-value groups. It reported 110 token-lint findings (all baselined) and 875 overlapping unreviewed candidates. Zero manually confirmed violations means full manual/runtime confirmation was not completed; it is not a pass.

AST parsing does not resolve imports/types or effective inherited ThemeData. Per-widget geometry, actual rendered states, alpha compositing and exact reference counts cannot be tied to every component by existing evidence; they remain UNRESOLVED.

## Current numerical foundations

| Family | Current values | Status |
|---|---|---|
| Brand | Light primary #1D4ED8; end #2563EB; deep #1E40AF; dark primary #267660; secondary #033A58. | Runtime mutable role exists. |
| Surface/text | Light background/card #FFFFFF; surface #F9F9F9; border #E6E6E6; text #000000/#797979. Dark background #111827; surface/card #1B2432; border #3A3A3A; text #F2F4F7/#AAB3C0. | 44 color declarations total; pairwise contrast not fully audited; #797979 on #FFFFFF computes 4.35:1 and fails WCAG AA for normal text. |
| Status | Success #22C55E/deep #15803D; error #DC2626/deep #B91C1C; unread #FF3B30. | Warning/info semantic roles missing from canonical spec. |
| Typography | IBM Plex Sans Arabic; weights 400/500/600/700; sizes 10,11,12,13,14,15,16,18,20,22,24,26,28,32,36,40; line ratios 1,1.15,1.3,1.4,1.5,1.75; tracking 0,.2,.8,1,2. | TextTheme display 40/36/32; headline 28/24/20; title 20/16/14; body 16/14/12; label 14/12/10. |
| Spacing | AppSpacing 0,2,4,8,12,16,24,32,48,64 plus measured 3,5,6,10,14,18,20. | Flutter logical px; extra values need role review. |
| Sizes/icons | AppSizes holds named values 1–520 and many one-offs; AppIconSize 12,14,16,20,18,20,24,32,40,48; 88 icon aliases. | Glyph size distinct from hit size. |
| Shape/border | Radius 0,4,6,8,10,12,14,16,18,20,22,24,30,32,999. Component radii field 18/control 14/card 12/image 8/badge 6. Border 1; active 1.5. | Semantic overlaps do not prove duplication defects. |
| Elevation | 0,1.5,6; five runtime shadow recipes; alpha levels 8%,12.2%,30.2%. | Runtime blur/offset/spread. |
| Dimensions | Button 52; small button 40; min target 44; social 56; search 46; tab bar 50; product card 180×284/aspect .60; image 76; category 56; banner 216; product hero 300. | Full declarations listed in CSV; consumers not fully cross-resolved. |
| Motion | Entrance 300ms/easeOutCubic; state 200ms; dot 220ms; page 280ms; holds 5000/2500/3000ms. | 51 sites, 29 expression keys; reduced-motion/haptics policy unverified. |
| Responsive | compact/medium/expanded/large; generic 1/2/3 columns; page padding 16 compact / 24 otherwise. | 148 sites; keyboard/orientation/text-scale behavior unverified. |
| Direction | Arabic RTL and English LTR; 14 fixed-direction and one physical-inset candidate. | Route-wide RTL not verified. |

ThemeClass maps light and dark themes for buttons, fields, cards, dialogs, sheets, chips, lists, snackbars, progress, checkbox, radio and switch. State contrast, focus appearance, semantics, keyboard traversal and per-component geometry remain incomplete.


## Responsive source dimensions

`AppBreakpoints` declares compact below 600 logical px, medium at 600, expanded at 840, large at 1200; content max width 1024, reading column 720, grid minimum tile width 160 and max 5 columns; product grid minimum width 150, max 4 columns and card max width 240. Generic `ResponsiveMetrics` content columns are 1/2/3. Source: `lib/core/theme/tokens.dart:461-494` and `lib/core/theme/responsive.dart`. Keyboard, orientation, font scaling and min viewport limits remain unresolved.

