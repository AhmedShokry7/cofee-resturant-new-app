# Unsupported-category audit candidates

Design Token Lints covers only its configured color, spacing, radius and elevation rules. The complementary analyzer AST scanner covers additional syntax, aliases and theme declarations. The generated dashboard reports category counts without a global percentage.

## Candidate record inventory

- 345 lexical source candidates in `lib/`.
- 420 Dart AST candidate records across 516 parsed files.
- 110 Design Token Lints raw-value records, all listed in the baseline (baseline acceptance does not mean fixed or compliant).
- 875 combined candidate records across those three inputs; the sources overlap, so this is not a count of unique violations.
- Confirmed violations: 0 so far because manual/runtime review is incomplete. Documented exceptions: 0.

## Categories the AST scanner inventories

Semantic typography overrides and aliases; runtime shadows; icon declarations and sizes; font weight and line-height definitions; gradients and opacity methods; animation durations and curves; literal user-facing strings; asset path constants and constructors; inline component styles; local `Theme`/`ThemeData` constructions; responsive dimensions and `MediaQuery`; fixed `TextDirection` and physical left/right insets; repeated token values; component implementation/use families.

Category rows, counts and file/line references are in [ast-audit.json](ast-audit.json) and [ast-findings.csv](ast-findings.csv). The first-party raw Design Token Lints evidence and baseline are [design-token-coverage.json](design-token-coverage.json) and [design_token_lints.baseline.yaml](../../design_token_lints.baseline.yaml).

## Interpretation

AST/source candidates are not automatically defects. Literal values can be data-driven or purpose-specific. Color aliases may resolve to dynamic light/dark roles; runtime shadows are constructed lists; physical directions can be intentional; strings can be server data or debug copy. The scanner reports evidence and resolution limits. A visual or semantic violation is confirmed only after its source role, use sites, localization, component behavior and rendered result are checked.
