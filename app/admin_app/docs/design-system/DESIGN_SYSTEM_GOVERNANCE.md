# Admin design-system governance

## Contribution rules

1. Reuse the shared theme, tokens and component contracts. Add a semantic token or shared component when a repeated role is missing.
2. Do not add feature-local colors, text ramps, spacing profiles, button dimensions, shapes or table density when an approved role exists.
3. Keep user-visible text localized; retain `AppLocale` direction and number-format behavior.
4. Preserve route IDs, permission checks, calculations and integrations when replacing presentation.
5. Add/update component and route fixtures for a behavioral or visual change. Review screenshots before updating golden files.
6. An exception must be an exact path or a narrowly justified renderer boundary. Never expand a whole-tree exemption to make a ratchet pass.

## Automated gates

- `test/design_token_ast_scan_test.dart` and `test/design_token_audit_test.dart` scan the full `lib/` tree and enforce the existing zero-literal UI baselines. Token source files are explicitly excluded. PDF layout is an exact-path exception because `pw.TextStyle` belongs to the independent PDF renderer. Canvas editors retain their documented renderer boundary.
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
