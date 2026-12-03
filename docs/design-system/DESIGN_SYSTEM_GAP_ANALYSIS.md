# Design System Gap Analysis — V2

**Status:** review proposal. No production source appearance or behavior was changed.

## Critical source-backed issues

1. **Brand behavior is split by appearance.** Light uses mutable published/fallback color; dark returns hard-coded `#267660`. The published design setter affects light storage only. Source does not explain the split, and the live published value is unavailable in this checkout.
2. **Contrast defects are measurable.** Light `#797979` secondary text reaches only 4.35:1 on white and 3.99:1 on `#F5F5F5`; input text derived from border is about2.71:1 light and1.03:1 dark on the field surface. Dark primary button gradient end is about3.79:1 with light text. Existing control borders are about1.25:1 light and1.37:1 dark; use a 3:1 boundary role when the outline is needed to identify a control.
3. **Targets are below native guidance.** Back target44, category action/glyph28/36, quantity30, compact button40. Shared interactive minimum proposal is48 logical px, while visible controls can stay compact. Material48dp, Apple44pt, WCAG24 CSS px are separately documented.
4. **Grid and strip ratios were conflated.** Grid ratio0.60 describes width:height of whole card; strip wrapper is180×284 (0.634). Image fills remaining card space. V2 separates card ratio and image ratio.
5. **Typography is fragmented.** Source contains 10–40 px sizes, variable product prices, inherited line heights and no complete role map. V2 specifies every named role and permits scaling/content reflow.
6. **Spacing/radii are over-aliased.** Source has extra spacing 3/5/6/10/14/18 and radii 6/10/14/18/20/22/30. Proposal gives a scale plus role mapping; no automatic bulk rounding.
7. **Motion preference is partial.** Reduce Motion is consulted in selected animations only. Proposal expands the policy and keeps immediate operation.

## Proposed action by domain

- Colors: full semantic light/dark roles and calculated contrast matrix in V2 spec and token JSON. Dark blue family is an explicit approval choice, not asserted brand fact.
- Type/spacing/shape/effects: exact role values, source/current and proposed values, migration impacts, official benchmark links, and source pointers in the token CSV/JSON.
- Shared and commerce components: button, field, search, OTP, bars, categories, product cards/images, banners, quantity/cart/checkout/order/loyalty/subscription, dialog, sheet, snackbar, progress. Intrinsic dimensions remain explicitly content-driven where needed.
- Responsive/accessibility: source breakpoints retained, role-based formula, safe-area/keyboard/text-scaling/RTL rules, distinct platform units and contrast thresholds.
- Benchmarking: official Material, Apple, WCAG, Carbon and Atlassian sources; archived Shopify is clearly context-only. Exact values that official sources do not prescribe are labeled app proposals.

## Decision log

Requires product review: (1) approve/replace dark blue candidate `#93B4FF` against existing dark `#267660`; (2) decide published-theme override and contrast-gate policy; (3) review shared geometry in route captures before any production migration. These are left open; this report does not silently decide them.
