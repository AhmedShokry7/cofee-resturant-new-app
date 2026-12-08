# Admin design-system governance

## Contribution rules

1. Reuse the shared theme, tokens and component contracts. Add a semantic token or shared component when a repeated role is missing.
2. Do not add feature-local colors, text ramps, spacing profiles, button dimensions, shapes or table density when an approved role exists.
3. Keep user-visible text localized; retain `AppLocale` direction and number-format behavior.
4. Preserve route IDs, permission checks, calculations and integrations when replacing presentation.
5. Add/update component and route fixtures for a behavioral or visual change. Review screenshots before updating golden files.
6. An exception must be an exact path or a narrowly justified renderer boundary. Never expand a whole-tree exemption to make a ratchet pass.

## Automated gates

- `test/design_token_ast_scan_test.dart` and `test/design_token_audit_test.dart` scan every Dart file under `lib/`, including core, shell, shared widgets, visual editor, email design, PDF and exporter features. The AST gate detects colors, type, radii, motion, spacing and component dimensions. `test/design_token_ast_baseline.dart` stores exact per-file, per-rule counts of inherited findings; reduce them as modules migrate, never raise them to pass. No feature family is excluded.
- `test/admin_design_system_theme_test.dart` verifies both M3 schemes, all type roles and bundled fonts, status contrast and density/touch sizing.
- `test/dev_gallery_test.dart`, sidebar/shell tests and shared widget goldens cover component build and behavior.
- Run `dart format` on changed Dart files, targeted Flutter tests and `flutter analyze`. Do not use `--update-goldens` to silence a mismatch; inspect and approve each intentional visual delta.

## Review checklist

- Does the change use `ColorScheme`, `AdminSemanticColors`, typography roles and geometry tokens?
- Are Arabic RTL and English LTR both readable, including digits and financial values?
- Are focus, keyboard activation, semantics, contrast, touch target, disabled/loading/error states and large text handled?
- Do compact, standard and comfortable profiles remain coherent at phone, tablet and desktop constraints?
- Did permissions, calculations, route destinations or integrations change? A design-only change should preserve them.
- Is a rendered screenshot or targeted widget evidence attached to the change record?

## Phase 2 additions

- The global theme now styles date and time picker surfaces, selected days,
  date ranges, focus borders and dialog shapes. Feature call sites continue to
  use Flutter's shared picker APIs.
- Compact, Standard and Comfortable density is persisted in the Admin
  Appearance preference and applied to both root themes, including the global
  data table dimensions.
- `AdminMasterDetailLayout` is the shared responsive two-pane composition. It
  stacks at the page-canvas breakpoint and uses the same semantic list width on
  wide screens.
- `AdminRefreshAction`, `AdminFilterButton` and `AdminSegmentedControl` use
  density-aware control dimensions. Segmented controls expose selected state
  and an explicit keyboard focus color.
- Fixture tests cover appearance preference persistence, refresh sizing,
  segmented-control semantics and master/detail pane geometry. Route-level
  synthetic data coverage is tracked separately in
  `PHASE_2_QA_INVENTORY.md`.

## Exact scanner source boundaries

The AST gate excludes only these centralized source files, each of which owns
its corresponding semantic definitions rather than feature presentation:

- `lib/core/constants/app_dimensions.dart` — canonical geometry values.
- `lib/core/theme/admin_semantic_colors.dart` and `app_color.dart` — central
  semantic and compatibility palette definitions.
- `lib/core/theme/app_icons.dart` — approved icon mapping and dimensions.
- `lib/core/theme/typography.dart` — font families, weights and type tokens.
- `lib/core/services/app_pdf_layout.dart` — PDF renderer typography and layout
  metrics, which use a separate rendering contract.

`theme_class.dart` and every feature widget remain in scope. These paths are
listed individually in `design_token_ast_scan_test.dart`; do not add directory,
substring, package or feature-name exemptions.
