# Customer Design-System Governance

## Ownership

- Customer UI tokens belong to `lib/core/theme/app_color.dart`, `tokens.dart`, `typography.dart`, `motion_tokens.dart`, and `ThemeClass`.
- Modern remains explicitly gated by the existing versioned design configuration. The default remains Classic; only the existing approval/publish mechanism can change customer selection.
- Use `ColorScheme`, `AppSemanticColors`, `ThemeData` component themes, semantic typography, the existing token classes, and `MotionTokens`. Do not add a second token or theme owner.
- Preserve Customer route/state/repository boundaries and business behavior. Keep Admin and Supabase/database scope out of Customer UI changes.
- Do not use one-off `Color(0x...)`, spacing, font, radius, icon, or duration values in product widgets when a semantic token exists. A published dynamic value should flow through its existing theme-engine boundary.

## AST guard

Run the Customer scanner from repository root:

```powershell
dart run tool/design_system_ast_audit.dart --check
```

The guard parses first-party Dart sources, fingerprints each candidate by file, category, and syntax, and compares it with `docs/design-system/ast-exceptions.json`. New unmatched candidate multiplicity fails the command. The current source scan records 161 occurrences across 121 source groups; each has one of the seven required review classifications and an evidence-based disposition in `ast-review.md`. It recognizes 247 centralized semantic token reads and reports zero unresolved unauthorized design values. The AST also measures typography, component styling, responsive dimensions, icon usage/sizing, shape/radius, borders, elevation, and motion. The exact occurrence baseline is updated only after source changes and disposition review; do not regenerate it merely to dismiss a failure.

`--write-baseline` is a reviewed maintenance operation after a candidate is migrated or an exact exception is approved. Broad file/category exclusions are not accepted. Re-run `--check` after each UI migration.

## Required change gates

1. Keep shared-checkout inherited changes distinct from new implementation; record the exact baseline and copied paths in `implementation-baseline.md`.
2. Preserve Classic and assert its fallback in tests.
3. Test both color modes, contrast, font role mapping, 48dp controls, and large text when changing shared themes/components.
4. Render changed components with controlled fonts and fixtures; inspect screenshots before updating goldens.
5. Test reduced motion for motion changes. Preserve native route/back behavior and keep business outcomes independent from animation completion.
6. Add authenticated/backend fixtures only with deterministic local fakes; no live user data, credentials, or backend mutations in UI verification.
7. Update the screen matrix when route/state coverage changes. Static offline routes alone are not full app coverage.
8. Never publish Modern, merge, or update Admin/Supabase as part of Customer UI implementation without explicit approval.

## Current baseline and residuals

The current candidates are resolved as centralized token usage, valid bounded dynamic renderer values, required payment-provider/state styling, intentional directional/behavioral values, or narrowly described scanner false positives. Legacy customer color roles used by shared screens have context-specific Modern mappings with explicit Classic fallbacks. The live M3 gallery verifies actual Material controls and modal states. Authenticated subscription and signed-in address screens use local fixtures. Physical-device accessibility, keyboard traversal, and performance profiles remain deferred to final integration verification and are tracked in the screen and visual-QA reports.
