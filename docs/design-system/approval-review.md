# Design system review and approval package

Status: **proposal for review; not approved; no production appearance changes made.**

## Evidence used and limitations

The baseline is `summary.json`, `tokens.json`, `ast-audit.json`, `ast-findings.csv`, the route capture manifest, Widgetbook, and 152 actual Flutter route screenshots (38 static routes × Arabic/English × phone/wide). The captures use offline repositories and an unauthenticated session. Three static routes and ten argument-route cases are not captured. Only seven shared-control preview states have been visually inspected. There are zero fully verified screens; “zero confirmed defects” means no candidate has completed validation, not that the UI passed review. Use `dashboard.html` and the four `screenshots/routes-*-contact-sheet.png` sheets for the current visual overview.

The declaration-level exact inventory remains [tokens.json](tokens.json), which lists names, source file, line, definition, and category for 249 declarations; [tokens.csv](tokens.csv) is its tabular counterpart. AST/token candidates and source/use evidence are in [ast-audit.json](ast-audit.json), [ast-findings.csv](ast-findings.csv), [design-token-findings.csv](design-token-findings.csv), and [components.csv](components.csv). Candidate counts overlap and should not be summed as unique violations. Visual swatches for current colors and typography are in the Widgetbook review workspace. This package does not fabricate usage counts where the scanner has candidate sites rather than resolved references.

## Professional critique

### Retain

- **Brand and locale identity:** retain the coffee brand, the current light brand blue (`#1D4ED8`), Arabic/Latin IBM Plex Sans Arabic, and Arabic RTL / English LTR. Runtime brand editing is an application feature and remains a constraint on any palette refactor.
- **Semantic ownership:** keep `AppColor`, the light/dark theme builders, named spacing/layout APIs, named component controls, localization, and local font assets as the foundation. The system already has a better semantic base than scattered screen-only constants.
- **Responsive intent and touch floor:** keep breakpoint-driven layouts and the 44 logical-pixel minimum target as a floor; test against actual rendered screens and system text scaling before changing dimensions.
- **The shared button and field:** keep them as the starting point for component review, while documenting which states their APIs do and do not represent.

### Improve and validate

- **Brand color coherence:** light primary is blue while `darkPrimaryColor` is green; the source also includes a separate navy secondary, green completion color, and a green legacy state role. This makes semantic role versus brand hue ambiguous. Proposed roles keep the light blue recognizable, derive dark-theme brand tints from that hue, and separate success from brand. The exact dark/interactive color decisions need approval and contrast checks.
- **Neutrals and contrast:** several distinct neutral roles share white/black or near-neutral values, while mutable editor roles and static defaults coexist. Centralize role names and document theme behavior. Check all text, disabled, border, focus, and status pairs in both themes; the current audit has not measured contrast.
- **Typography hierarchy:** the existing size list spans 10–40 and includes many near-neighbor sizes (10–16 by one point, then 18/20/22/24/26/28/32/36/40); this can weaken hierarchy and small 10/11/12 text is a readability risk. The proposed role scale trims routine choices while retaining exceptions only when a real component needs them. Preserve Arabic-friendly line heights and text scaling. Review product price/name and button labels at large text sizes.
- **Spacing and dimensions:** the source has a useful 4-point core but also many measured one-off values in `AppSpacing`, `AppSizes`, and `AppRadius`. Some values are meaningful component dimensions, while others duplicate scales. Consolidate repeated gaps and corners by role after viewing the component/screen gallery; do not round measured image or business geometry blindly.
- **Shapes and depth:** radii from 4 to 32 plus pill and dimensions that alias radii can create inconsistent softness. Establish four surface/control roles and keep pill only for genuinely capsule-shaped elements. Prefer flat cards and reserve a restrained shadow for floating surfaces; avoid shadow as the only grouping cue.
- **Responsive experience:** wide captures are 1280 px and some content expands across most of the viewport while other content remains narrow. Define centered content and reading widths by page role; compare the real home, category, product, checkout, and profile screens before selecting the final bounds.
- **Icons, RTL, and motion:** the 88-entry icon registry is a useful starting point, but icon sizes, direction-aware navigation, stroke/fill variants, semantic labels, and baseline alignment need one catalog pass. Motion has eight named shared tokens and 51 AST sites; verify that feedback is brief, transitions are consistent, auto-motion pauses appropriately, and reduced-motion settings are respected.

## Proposed system (review values, not applied)

All values are logical Flutter pixels unless stated. These roles are deliberately smaller than the current raw-value vocabulary. The 4-point base preserves current rhythm; the existing measured component geometries remain documented exceptions until screen review. Do not change production code until approval.

### Color roles

| Proposed role | Exact value | Purpose |
|---|---:|---|
| brand / primary | `#1D4ED8` | Existing light primary; principal action and selected navigation |
| brand / pressed | `#1E40AF` | Existing deep blue; pressed/strong emphasis |
| brand / bright | `#2563EB` | Existing gradient endpoint; reserve gradient for the main CTA only |
| brand / secondary | `#033A58` | Existing deep navy; secondary emphasis, not a second primary |
| canvas / light | `#FFFFFF` | Light page background |
| surface / light | `#F9F9F9` | Quiet inset surface; cards on white stay white |
| surface / raised-light | `#FFFFFF` | Cards, dialogs, and sheets |
| content / primary-light | `#1A1A1A` | Primary text (slightly softer than pure black) |
| content / secondary-light | `#595959` | Supporting text; proposed darker replacement for `#797979`, pending contrast review |
| border / light | `#D1D5DB` | Visible neutral dividers and control borders; proposed replacement for faint `#E6E6E6` |
| brand / dark | `#93B4FF` | Proposed readable dark-theme primary tint; pending brand approval |
| canvas / dark | `#111827` | Existing dark page background |
| surface / dark | `#1B2432` | Existing dark card and raised surface |
| content / primary-dark | `#F2F4F7` | Existing primary dark-theme text |
| content / secondary-dark | `#AAB3C0` | Existing supporting dark-theme text |
| border / dark | `#3A3A3A` | Existing dark divider/border |
| status / success | `#15803D` | Single status fill/label candidate; contrast review required |
| status / error | `#B91C1C` | Error foreground; pair with light error surface |
| status / error-soft | `#FEF2F2` | Error background |
| status / warning | `#B45309` | Warning foreground |
| status / warning-soft | `#FFFBEB` | Warning background |
| status / info | `#1D4ED8` | Informational state uses brand blue |
| state / disabled opacity | `0.38` | Disabled content treatment; retain contrast and state cues beyond opacity |
| state / scrim opacity | `0.54` | Modal/photo dimming target (current scrim is alpha `0x8A`, about 0.54) |
| state / focus ring | `#1D4ED8` at 2 px | Keyboard focus indicator; never communicate focus with tint alone |

Use solid fills for ordinary controls; the blue gradient remains a narrowly-scoped brand expression, not a general-purpose semantic token. Gradients are authored as explicit direction-aware recipes, and must preserve text contrast. Dark primary, success and warning are approval/contrast decisions, not settled facts.

### Typography roles

| Role | Size / weight / line-height | Purpose |
|---|---|---|
| display | 32 / 700 / 1.25 | Hero heading, rare |
| page-title | 24 / 600 / 1.35 | Screen heading |
| section-title | 20 / 600 / 1.35 | Section and product name |
| body | 16 / 400 / 1.5 | Primary reading and product descriptions |
| body-emphasis | 16 / 600 / 1.5 | Important values and selected labels |
| supporting | 14 / 400 / 1.5 | Secondary details |
| control | 16 / 600 / 1.2 | Button and field value |
| label | 14 / 500 / 1.3 | Form labels and navigation labels |
| caption | 12 / 400 / 1.4 | Metadata, minimum routine text size |
| price | 20 / 700 / 1.2 | Product/cart amount; currency symbol aligned with locale |

Family: IBM Plex Sans Arabic for Arabic and Latin; bundled 400/500/600/700 only. Letter spacing defaults to `0`; use `0.2` only for short Latin labels where tested, never apply tracking indiscriminately to Arabic. All text remains system-scalable. Any 10/11 px content becomes a specific, justified exception and must be checked at 200% text scale.

### Spacing, layout, dimensions

| Token | Value | Purpose |
|---|---:|---|
| space-0 | 0 | No gap |
| space-1 | 4 | Tight internal gap |
| space-2 | 8 | Related inline items |
| space-3 | 12 | Compact control padding |
| space-4 | 16 | Default screen inset/card padding |
| space-6 | 24 | Section internal separation |
| space-8 | 32 | Major section separation |
| space-12 | 48 | Rare page-block separation |
| screen-inset-compact | 16 | Phone side inset; use directional padding |
| screen-inset-wide | 24 | Tablet/desktop side inset |
| content-max | 1200 | Centered main content proposal |
| reading-max | 720 | Long text column |
| breakpoint-compact | 600 | Compact to medium layout |
| breakpoint-expanded | 840 | Medium to expanded layout |
| breakpoint-large | 1200 | Centered large layout |
| tap-target-min | 48 | Proposed accessible target floor, upgrade from current 44 |
| control-height | 52 | Primary button/input target; current button 52 |
| control-height-compact | 44 | Secondary compact control; preserve 44 target |
| product-grid-min | 160 | Minimum product tile width before reducing columns |
| product-image-square | 1:1 | Catalog imagery where crop allows |
| product-hero | 4:3 | Product detail imagery proposal |
| promo-banner | 16:9 | Existing campaign creative ratio |

Use safe-area insets from Flutter `SafeArea`/media padding, not fixed token values. Grid columns adapt to available width and minimum tile width; cap content before columns become visually loose. Keep the existing photographed component dimensions as evidence-backed exceptions until screen comparisons establish replacements.

### Shapes, effects, iconography, motion

| Family | Proposed values | Purpose |
|---|---|---|
| radius / tight | 4 | Badges and small marks |
| radius / control | 12 | Buttons, fields, compact chips |
| radius / card | 16 | Product and content cards |
| radius / sheet | 24 | Dialog/sheet top corners |
| radius / pill | 999 | True capsules only |
| border / hairline | 1 | Resting border/divider |
| border / focus | 2 | Focus/selected outline |
| elevation / flat | 0 | Default content surfaces |
| elevation / floating | 1 shadow: black 12%, blur 16, y=4 | Bottom bar and floating control |
| elevation / modal | black 16%, blur 24, y=8 | Dialog/sheet separation |
| icon / inline | 16 | Inline text and fields |
| icon / control | 20 | Buttons and nav |
| icon / prominent | 24 | Standalone icon action |
| icon / empty | 40 | Empty/error illustration glyph |
| motion / feedback | 120 ms, easeOut | Press/focus feedback |
| motion / state | 180 ms, easeInOut | Component state change |
| motion / route | 240 ms, easeOutCubic | Page transition |
| motion / entrance | 280 ms, easeOutCubic | Deliberate entrance |
| motion / reduced | 0 ms | Nonessential motion when reduced motion is requested |

Use named AppIcons aliases and direction-aware back/forward/next semantics. Registry glyphs should be reviewed for filled/outline parity and consistent optical size; do not alter glyph choices until catalog review. Respect `MediaQuery.disableAnimations`; never make an auto-advancing carousel the sole way to access content.

## Catalog and screen comparison plan

Extend the isolated Widgetbook at `tools/design_system_catalog`, using the real shared controls, app theme, and packaged IBM font. Current component specimens live in the existing catalog. The current route gallery is already available as the 152 Flutter captures in `docs/design-system/screenshots` and the capture manifest. The next proposal-only preview should pair each existing component with the proposed role values and then mount offline fixture screens through the established preview repositories. No production screen is to be changed before approval.

The Widgetbook now has specimen sections for overview, tokens, responsive layout, effects, icons, motion, controls, product/commerce UI, navigation, dialogs, and feedback. This is a first review surface, **not yet the full catalog matrix**: the current component coverage remains limited to button and field interaction states, and several sections show representative specimens instead of every actual component, exact measurements, full state/language/direction/viewport variants, or a complete icon registry. No proposed-vs-current screen renders exist yet for home, listing, product detail, cart, checkout, login, profile, orders, loyalty, or subscriptions. This is an explicit remaining approval-package gap, not implied completion. Use the Flutter route harness and synthetic/offline fixtures for route comparisons. Current screen evidence and route limitations are in [visual-defects.md](visual-defects.md) and [route-capture-manifest.json](route-capture-manifest.json).

## Decisions for approval

1. Keep the recognizable light blue brand and IBM Plex Sans Arabic.
2. Approve or revise the proposed coherent dark-theme blue (`#93B4FF`) versus existing dark green (`#267660`).
3. Approve semantic status palette consolidation and the proposed darker success/error/warning foregrounds after contrast review.
4. Approve `48 px` target floor (current token floor is `44 px`) and the simplified shape/spacing scales.
5. Approve typography role hierarchy, especially `12 px` minimum routine caption and 20 px product-name/price emphasis.
6. Approve the proposed responsive content widths and image ratios after real screen comparisons.
7. Approve motion durations/reduced-motion handling and shadow recipes.

The proposed values are reviewable decisions, not authorization to apply a material visual change. Do not begin application-wide migration until the user explicitly approves the system and the missing visual comparison workspace is complete.

## Local review commands

```powershell
cd tools/design_system_catalog
flutter pub get
flutter run -d chrome
```

With the fixed launch command in [README.md](README.md), the local URL is `http://127.0.0.1:5877`. The server was not confirmed listening during this turn, so start it with that command before opening the URL. Current versus proposed route images are not yet generated, so this is not a complete approval gate.
