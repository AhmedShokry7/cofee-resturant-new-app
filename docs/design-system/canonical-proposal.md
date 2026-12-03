# GHEM & SOHOB — Unified Design System

## Single source of truth

This proposal consolidates the existing application foundations without changing brand values or rendering. The canonical palette remains `AppColor`; the token APIs remain `tokens.dart`, `typography.dart`, and `motion_tokens.dart`; `ThemeClass.light()`/`.dark()` remain the Flutter theme builders. IBM Plex Sans Arabic stays the single Arabic and Latin family.

### Canonical token map

| Token family | Purpose | Permitted use | Canonical component surface |
| --- | --- | --- | --- |
| `AppColor` | Brand, neutral, semantic status, surfaces, borders, text and runtime light/dark roles | Read semantic getters; preserve published/runtime values. No screen-local color literals except domain/data visualizations shown to customers when separately reviewed. | `ThemeClass`, `CustomBtn`, `CustomTextFormField`, app navigation and feature widgets |
| `AppSpacing` | Repeated gaps and insets by semantic scale | Use for padding/gaps; choose by role, not numeric coincidence. | Shared controls, sections, cards, lists |
| `AppSizes` | Concrete icon strokes, separators and reusable small/large measurements | Use when the exact repeated measure is intended; component dimensions should prefer `AppDimensions`. | Shared controls and visual primitives |
| `AppIcons` + `AppIconSize` | Glyph aliases and named icon scale | Use the registry glyph aliases and size by role; use direction-aware icon mapping for navigation semantics. | Shared buttons, toolbar actions, navigation |
| `AppRadius` | Reusable shape radius scale | Use the role-specific radius rather than raw `BorderRadius` values. | Buttons, fields, cards, sheets, badges |
| `AppDimensions` | Control heights/tap targets, image/grid bounds, content widths, skeleton sizes and page-layout limits | Use the named component or layout role; preserve responsive business and content bounds. | Buttons, form fields, cards, grids, sheets, skeletons |
| `AppElevation` + `AppShadows` | Depth level and runtime shadow recipes | Use named depth recipes; do not flatten runtime/dynamic shadows into static lint tokens without value equivalence. | Cards, floating actions, sheets, focus affordance |
| `AppBreakpoints` + `AppLayout` | Responsive layout thresholds and shared insets | Use to adapt composition at observed breakpoints; do not replace with fixed screen widths. | Customer page shells, grids, reading columns |
| `AppFontFamily`, `AppFontWeights`, `AppFontSizes`, `AppTextHeights`, `AppLetterSpacings`, `AppFonts` | Font identity, supported weights, type scale, line height, tracking and composed text styles | Use `AppFonts` or ThemeData text roles; avoid per-screen font metrics. Values must remain accessible through system text scaling. | Buttons, inputs, page titles, body copy, status messages |
| `MotionTokens` | Interaction and transition timing/curve names | Reuse a token only when interaction intent matches; otherwise review the behavior before adding a named token. Respect reduced-motion settings where supported. | Focus/state change, entrance, page transition, dots, carousel/message timing |
| Localization APIs | Arabic/English strings, locale selection and direction | Keep customer copy localized; use `EdgeInsetsDirectional`, alignment and locale direction where reading order is the intended rule. | All customer-facing screens and reusable components |
| Asset manifest/aliases | Approved logo, icons, images and font files | Use packaged asset aliases or a verified `assets/` path. | Brand mark, catalog content, currency indicator, typeface |

Full declaration names, source line references and current use counts are recorded in [tokens.json](tokens.json), [ast-audit.json](ast-audit.json), and [ast-findings.csv](ast-findings.csv). The inventory does not infer a unique purpose from a numeric name; purpose follows the source comments and semantic family above.

### Canonical reusable components

- **Action:** `CustomBtn` (primary, secondary, outlined, destructive; enabled and loading) is the shared full action. `CustomTextButton` is the compact text action; `AppBackButton` is the back-navigation control. A destructive color variant does not establish a separate success state.
- **Input:** `CustomTextFormField` is the common editable form field with focus, helper, validation, icon, read-only and typography behavior. Search, OTP and payment inputs remain specialized candidates until their user task and keyboard behavior match.
- **Page heading:** `PageTitle` is the existing title primitive. Page app bars and section headers remain distinct where hierarchy or navigation differs.
- **Navigation:** `PrimaryBottomBar` is the customer bottom navigation; `AppBackButton` is the navigation-back control. Other `TabBar`/local navigation uses need screen-flow comparison before consolidation.
- **Cards:** preserve feature-specific card composition for now; rely on current theme color/radius/shadow tokens. The AST identifies many card/tile classes, not proof they are visually equivalent.
- **Loading:** preserve skeletons and feature loading states where they communicate different data structures. A shared progress indicator is not automatically equivalent to a page skeleton.

## Evidence and status

- 516 first-party Dart files parsed by the AST scanner. Unsupported linter categories remain audited through AST/source inventories.
- The current AST pass reports category findings and evidence only. Static numeric constants resolve where syntax permits; imported getter values, dynamic theme roles and inherited themes may remain unresolved.
- 15 same-value token groups are alias candidates, not distinct-value conflicts. Color values now resolve for literal ARGB constructors and simple aliases. The four repeated color-value groups include intended semantic aliases (for example, background/card surface to white) and dark surface/card same-value roles; they do not prove a conflict. Seven semantic color role groups still require call-site review. Component and motion families are also candidates pending a screen walkthrough.
- Widgetbook is runnable in an isolated package and uses actual app components. Current rendered preview states are listed in [component-catalog.md](component-catalog.md).
- Customer application visual verification: 0 screens; 51 static route classes found, with runtime reachability and gated routes unverified.
- Confirmed violations: 0 to date because the visual audit has not established any; this must not be read as a successful audit. Exceptions: 0 documented.

## Appearance approval gate

No application appearance migration has started. The next controlled phase requires approval of this canonical map and review of evidence-backed differences. After approval, migrate one verified component/screen batch at a time, preserve behavior, attach before/after screenshots, enforce tokens with analyzer rules, and rerun Arabic/English, accessibility, responsive, keyboard and route verification. Backend, Supabase, admin assistant, authentication, and payment logic remain outside this design-system work.
