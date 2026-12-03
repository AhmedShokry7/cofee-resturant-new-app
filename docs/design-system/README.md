# Ghem & Sohob — unified design system audit

This is a source and runtime evidence package for the customer Flutter app. The AST scanner is complementary to Design Token Lints and reads every `lib/**/*.dart` file. Inventory counts are candidate records, not verified defects; the tools have overlapping coverage and no coverage percentage is reported.

## Current evidence

- 516 Dart source files parsed; 74 page/view source candidates; 51 unique route classes found in the static route map and argument dispatcher. Static registration does not establish runtime reachability.
- 0 customer app screens visually verified. The app has not been entered through auth or customer data flows; every route remains unvisited at runtime.
- 249 source token entries and 16 asset files; 345 lexical candidates, 419 AST candidate records, and 110 Design Token Lints records (all accepted by the configured baseline, which records rather than fixes raw values). Candidate sources overlap.
- AST evidence includes 244 responsive-layout sites, 51 motion sites, 15 repeated token-value groups (including value-resolved colors), 10 asset-path constants, 7 semantic-color role groups, and 8 implementation/use families. These require contextual review.
- Widgetbook 3.25.0 is installed in an isolated tooling package. Golden tests passed and persisted bilingual 480 × 900 screenshots for the real shared controls: [buttons](../../tools/design_system_catalog/test/screenshots/catalog-buttons.png) and [fields](../../tools/design_system_catalog/test/screenshots/catalog-fields.png). These are component previews, not customer-screen captures.
- The root customer app blank web render is still undiagnosed. Flutter runtime assets were served, while the browser automation service timed out before console/DOM inspection; the issue is recorded as blocked evidence rather than attributed to a speculative cause.
- No code migration or rendered app change has been made. Confirmed violations remain 0 because candidate validation is incomplete; that is not a pass result.

## Artifacts

- [Audit dashboard](dashboard.html) · [summary JSON](summary.json)
- [Dart AST report](ast-audit.json) · [AST candidates with file/line references](ast-findings.csv)
- [Token conflicts and same-value aliases](token-conflicts.json) · [component implementation/use evidence](component-conflicts.json)
- [Motion patterns](motion-patterns.json) · [Design Token Lints report](design-token-coverage.json) · [baseline](../../design_token_lints.baseline.yaml)
- [Screen source/route candidates](screens.json) · [component inventory](components.json) · [assets](assets.json)
- [Current system and token authority](current-design-system.md) · [canonical design system](canonical-proposal.md)
- [Component catalog and state coverage](component-catalog.md) · [visual audit and unvisited screens](visual-defects.md)
- [Duplicate component candidates](duplicate-components.md) · [hardcoded candidates](hardcoded-violations.md)
- [RTL/localization](localization-rtl.md) · [accessibility](accessibility.md) · [motion audit](motion-audit.md) · [verification](verification.md)

## Reproduce

```powershell
node tool/design_system_audit.mjs
dart --packages=.tmp/pub-cache/global_packages/design_token_lints/.dart_tool/package_config.json tool/design_system_ast_audit.dart
```

The isolated catalog package is at `tools/design_system_catalog`; run `flutter pub get` there, then `flutter run -d chrome` (or use `web-server`). It depends on the root app by path and does not add Widgetbook to the shipped application dependencies.
