# Design system gap analysis

## Executive finding

The application has a substantial design foundation, not a complete verified design standard. The principal gaps are accessibility evidence, role coherence across many dimensions, full component-level geometry, and interaction/reduced-motion standards. Existing declarations must be treated distinctly from values actually painted after theme inheritance and runtime state.

## Severity and classification

| Area | Current evidence | Classification | Priority |
|---|---|---|---|
| Touch size | min target token 44 logical px; no per-control coverage audit | NEEDS IMPROVEMENT / UNRESOLVED | High: set minimum 48 logical px tap region; verify compact icon controls |
| Contrast | whole-app states unresolved; #797979 on #FFFFFF computes 4.35:1, below 4.5:1 AA | ACCESSIBILITY FAILURE (light secondary on white); other pairs UNRESOLVED | High: calculate all light/dark/state pairs; alpha overlays dynamic |
| Typography | 10–40 px sizes, four bundled weights, six line ratios, one family | INCONSISTENT | Medium: semantic roles and essential-label minimum policy; verify text scaling |
| Spacing | semantic scale plus many extra 2–20 values and broad AppSizes inventory | INCONSISTENT | Medium: map by usage role; preserve exceptions for optical/content reasons |
| Radius | 15 radius values, 999 capsule, component aliases 6–18 | DUPLICATED / ACCEPTABLE | Low: semantic tiers; same-value groups are aliases, not automatically defects |
| Component sizing | 410 widget classes, dimension declarations; per-class extraction not reliable | UNRESOLVED | High: inventory geometry by shared component and variants |
| State colors | ThemeData maps major controls; complete hover/focus/selected/pressed state inventory absent | MISSING | High: add semantic roles and verify all themes/platforms |
| Motion | 8 global roles and 51 sites/29 expression keys; no global reduce-motion contract verified | MISSING | Medium: centralize duration/curve intent, honor OS setting |
| Responsive | 4 classes and 148 responsive sites; source breakpoints exist | ACCEPTABLE / UNRESOLVED | High: check min viewport, orientation, keyboard, 200%/large text and wide max constraints |
| RTL | locale direction present; candidates and mixed-content tests pending | NEEDS IMPROVEMENT | High: route-level Arabic and English verification |
| Icon registry | 88 aliases, 10 icon size token definitions | GOOD / UNRESOLVED | Medium: audit semantic labels, mirrored directional glyph rules and 44/48 hit area |
| Dark theme | ThemeClass.dark exists and maps semantic roles | ACCEPTABLE / UNRESOLVED | High: contrast and state-by-state visual audit |

## Confirmed numerical concerns

- `AppDimensions.tapTargetMin=44` logical px is below the recommended internal 48 logical px baseline. It still exceeds WCAG 2.2 AA's 24 CSS px threshold in raw number, but unit correspondence and actual hit-region geometry must not be conflated. Apple recommends 44 pt; M3 target guidance is generally 48 dp.
- 10 px label styles exist. This is not by itself a WCAG failure; for critical/essential labels recommend 12 logical px or larger and test text scale. Apple’s UI tips recommend 11 pt minimum; units differ.
- The spacing API contains base-grid values alongside numerous one-off values. This is a consistency concern, not evidence every odd value is visually wrong.
- In theme defaults, primary button height 52, small button 40, tab bar 50, search button box 46. Compare hit target area separately from visible height.
- A known contrast failure exists for the light secondary text role when rendered on white. `#797979` on white is 4.35:1 and fails AA for normal text; `#AAB3C0` on `#1B2432` is 7.37:1. The light secondary text pair is an accessibility failure wherever rendered on white; other state combinations still need pairwise calculation.

## Missing or unresolved standards

Per-component width/height/min/max/padding/radius/border/icon/text/touch target; category/card/banner/image aspect ratios for all variants; OTP and search error/focus states; checkout/rewards/subscription layouts; tooltip and progress dimensions; keyboard overlap; maximum content width usage; orientation behavior; reduced-motion and haptics policy; focus indicator dimensions/contrast; accessible labels, roles, live announcements and keyboard traversal; dark-mode alpha compositing; dynamic type scaling behavior.

## Duplicates and conflicts

15 token groups share values. Same value is not proof of duplicate intent; semantic aliases can remain separate. `token-conflicts.json` / `component-conflicts.json` give the raw groups. No confirmed conflict count is asserted.

## Migration decision

Proposed design values are an approval artifact only. No production design source was changed. See proposed specification and migration plan.
## Official benchmark references and unit handling

- Material touch target reference: 48×48 dp minimum, with target area allowed to extend beyond a smaller visible icon; spacing commonly 8dp. [Material accessibility](https://m1.material.io/usability/accessibility.html). This is long-standing official Material guidance and used here as the mobile target benchmark; M3 design is adaptive and does not prescribe every app component's pixel geometry.
- Apple HIG: 44×44 pt recommended iOS/iPadOS hit region and press state for custom buttons. [Apple buttons](https://developer.apple.com/design/human-interface-guidelines/buttons), [Apple accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility).
- WCAG 2.2 AA: 24×24 CSS px target minimum subject to documented exceptions; 4.5:1 normal text, 3:1 large text. These are conformance thresholds for web content, not Flutter logical-pixel design recommendations. [WCAG 2.2](https://www.w3.org/TR/WCAG22/), [contrast explanation](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum).
- Carbon current button specs: 24/32/40/48 px productive sizes and state color tokens; spacing scale includes 2/4/8/12/16/24/32/40/48/64/80/96/160 px. [Carbon button](https://www.carbondesignsystem.com/building-blocks/core/components/button/specifications), [Carbon spacing](https://www.carbondesignsystem.com/building-blocks/foundations/spacing/overview).
- Atlassian documents an 8 px base spacing unit, with tokens from 2 to 80 px and named semantic typography/color/space tokens. [Atlassian spacing](https://atlassian.design/foundations/spacing), [typography](https://atlassian.design/foundations/typography), [design tokens](https://atlassian.design/foundations/design-tokens).
- Shopify Polaris is used as a token architecture reference, not as a current native mobile metric standard. The current Polaris web components do not expose public CSS tokens; legacy token docs are archived. [Shopify Polaris migration note](https://shopify.dev/docs/apps/build/app-home/polaris2), [Polaris token archive](https://github.com/Shopify/polaris-tokens).
- M3 foundational model: role-based tokens, adaptive layouts and interaction states; exact generic values are marked NOT SPECIFIED where a platform-independent M3 number could not be sourced. [Material foundations](https://m3.material.io/foundations/).

Unit note: Flutter logical px are layout coordinates; Android dp use density-independent coordinates; Apple points are UIKit points; CSS px are browser reference pixels. Equal written numbers do not guarantee equal physical size across devices. The proposed 48 logical px is a native-app target baseline, and web WCAG checks must use CSS viewport/rendering units separately.



