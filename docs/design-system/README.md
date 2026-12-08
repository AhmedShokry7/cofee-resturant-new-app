# Ghem & Sohob — Customer Material 3 system

This directory contains both inherited audit artifacts and the current isolated Material 3 implementation evidence. Historical audit counts and route screenshots below describe the copied checkout; they are not the current implementation result. The route and visual status in [SCREEN_COMPLIANCE_MATRIX.md](SCREEN_COMPLIANCE_MATRIX.md), [VISUAL_QA_REPORT.md](VISUAL_QA_REPORT.md), and [verification.md](verification.md) supersedes those earlier observations.

## Inherited audit snapshot

- 523 Dart source files parsed; 74 page/view source candidates; 51 unique route classes found in the static route map and argument dispatcher. Static registration does not establish runtime reachability.
- The inherited route pass rendered 38 static customer routes in Arabic and English at 390 × 844 and 1280 × 800 (152 PNGs). Three routes and argument-driven cases were skipped in that historical pass. The current M3 test now covers all 41 registered routes plus 10 argument destinations.
- 249 source token entries and 16 asset files; 345 lexical candidates, 406 AST candidate records, and 110 Design Token Lints records (all accepted by the configured baseline, which records rather than fixes raw values). Candidate sources overlap.
- AST evidence includes 147 responsive-layout/dimension sites, 97 inherited `Theme.of(context)` reads, 71 motion sites, 14 repeated token-value groups (including value-resolved colors), 88 `AppIcons` glyph aliases, 10 asset-path constants, 7 semantic-color role groups, and one explicit physical inset candidate. These require contextual review.
- Widgetbook 3.25.0 is installed in an isolated tooling package. Golden tests passed and persisted bilingual 480 × 900 screenshots for the real shared controls: [buttons](../../tools/design_system_catalog/test/screenshots/catalog-buttons.png) and [fields](../../tools/design_system_catalog/test/screenshots/catalog-fields.png). These are component previews, not customer-screen captures.
- The audit dashboard, manifests, and inherited screenshots remain source-inventory artifacts; they should not be read as evidence that a current Modern screen failed or passed.
- The local route harness is [customer_screen_audit_test.dart](../../test/customer_screen_audit_test.dart); its capture manifest, skipped screens, fixture conditions and route-specific screenshot paths are in [route-capture-manifest.json](route-capture-manifest.json).

## Current implementation

- Modern applies a complete light/dark Material 3 `ColorScheme`, IBM Plex Sans Arabic Material 3 type scale, centralized component themes, semantic layout/motion tokens, and 48dp shared control targets. Classic remains the fallback; Modern is still preview-only.
- Subscription and address screens use the existing DI boundary with synthetic offline fixtures. Production repositories and network tile behavior remain configured in production DI.
- Current route, fixture, screenshot, and remaining limitations are recorded in the three current reports linked above. No app-wide compliance percentage is reported.
- `ast-review.md` contains individual dispositions for the 179 current AST candidate occurrences; run the scanner guard to catch new occurrences.

## Artifacts

- [Audit dashboard](dashboard.html) · [summary JSON](summary.json)
- [Dart AST report](ast-audit.json) · [AST candidates with file/line references](ast-findings.csv)
- [Token conflicts and same-value aliases](token-conflicts.json) · [component implementation/use evidence](component-conflicts.json)
- [Motion patterns](motion-patterns.json) · [Design Token Lints report](design-token-coverage.json) · [baseline](../../design_token_lints.baseline.yaml)
- [Screen source/route candidates](screens.json) · [component inventory](components.json) · [assets](assets.json)
- [Current system and token authority](current-design-system.md) · [canonical design system](canonical-proposal.md)
- [Design review and approval proposal](approval-review.md) · [exact definitions with lexical use counts](token-usage-inventory.csv)
- [Component catalog and state coverage](component-catalog.md) · [visual audit and unvisited screens](visual-defects.md)
- [Duplicate component candidates](duplicate-components.md) · [hardcoded candidates](hardcoded-violations.md)
- [RTL/localization](localization-rtl.md) · [accessibility](accessibility.md) · [motion audit](motion-audit.md) · [verification](verification.md)

## Reproduce

```powershell
node tool/design_system_audit.mjs
dart --packages=.tmp/pub-cache/global_packages/design_token_lints/.dart_tool/package_config.json tool/design_system_ast_audit.dart
```

The isolated catalog package is at `tools/design_system_catalog`; it depends on the root app by path and does not add Widgetbook to the shipped application dependencies. Deterministic local launch:

```powershell
cd tools/design_system_catalog
flutter pub get
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 5877
```

Open `http://127.0.0.1:5877`. See [approval-review.md](approval-review.md) for the proposal, critique, outstanding screen comparisons, and approval decisions. Lexical reference counts in `token-usage-inventory.csv` are source text counts (declaration excluded), not resolved runtime call counts; AST and design-token-linter candidate evidence remains in the linked reports.
