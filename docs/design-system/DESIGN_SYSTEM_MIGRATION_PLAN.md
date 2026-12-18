# Design System V2 — Review-Only Migration Plan

**No production changes were made.** This plan is staged so product decisions precede runtime edits.

## Stage 0 — Resolve decisions

1. Approve or replace the proposed blue light/dark family, including dark `#93B4FF` versus source runtime green `#267660`.
2. Approve the published-theme contrast gate and determine how published values are inspected in the runtime environment.
3. Approve or revise shared component sizes after reviewing the proposed matrix and route screenshots.

Do not implement dependent color migrations until these choices are recorded.

## Stage 1 — Build a non-breaking semantic layer

Add semantic theme roles for both appearances while preserving existing getters/aliases. Add approved text, on-action, surface, border, state, focus and overlay roles. Contrast-test every semantic foreground/background pair and block unsafe published overrides. Keep database/theme schema compatibility.

## Stage 2 — Shared foundations

Introduce spacing scale `0, 2, 4, 8, 12, 16, 20, 24, 32, 40, 48, 64, 80`, typography roles, radii, borders, icon sizes, elevation recipes, motion intents and responsive roles. Preserve source values as compatibility aliases while callsites migrate. Do not bulk-round feature geometry.

## Stage 3 — Shared components

Migrate button and field families, search/OTP, app bars/navigation/checkout bar, back/category controls, cards and feedback surfaces. Keep visual size separate from the48px hit region. Preserve callbacks, validation, loading, disabled, navigation, analytics, persistence and focus behavior.

## Stage 4 — Commerce flows

Migrate product grid/strip, image/hero/banner, quantity/cart, checkout, order, loyalty and subscription geometry. Respect dynamic text, RTL, safe areas, keyboard, image focal points, and intrinsic content height. Use staged route-by-route screenshot review.

## Stage 5 — Motion and accessibility verification

Extend reduced-motion preference to all nonessential motion. Validate semantics, keyboard/focus, status/error communication, 4.5:1 text and 3:1 necessary non-text contrast, 48px native hit regions, OS text scaling, small 320px viewport, 600/840/1200 breakpoints, safe areas, keyboard, landscape and RTL.

## Rollback and compatibility

Keep old aliases until migrated callsites are measured. Ship semantic roles in a reversible step; keep theme publisher schema and existing route behavior. If a route loses required content, hit area, contrast, localization, or transaction/action behavior, revert that component family and correct the token mapping before proceeding.

## Completion evidence

Before production release, record approved brand decision, published theme contrast-gate result, route capture review, accessibility checks, and source-to-token mapping. Testing/build execution is outside this documentation-only pass.
