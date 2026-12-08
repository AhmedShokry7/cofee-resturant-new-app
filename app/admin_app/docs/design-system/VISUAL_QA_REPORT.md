# Admin Material 3 visual QA report

Date: 2026-12-08. Worktree: `codex/admin-m3-standardization`, based on functional snapshot `1ab5c685` (root baseline `75ea2d6a`).

## Rendered evidence

The development component gallery was built as a Flutter web release and rendered in the browser. It includes synthetic table records and component examples without production data. Inspection caught and fixed two gallery-only issues: section captions now use the semantic `titleSmall` role and the actual inherited `Theme` context, and all 15 M3 typography samples explicitly use the current `ColorScheme.onSurface`. The corrected dark render has readable typography and caption contrast. The populated table, toolbar, form/dialog chrome, KPI cards, status badges, chart and page patterns were inspected in browser screenshots. RTL and LTR, light and dark, 1.3 text scaling, compact and comfortable density, keyboard focus progression and reduced-motion selection were exercised. No golden baselines were regenerated.

## Automated evidence

- M3 theme, semantic status contrast and density/touch target tests: passed.
- Focused suite: 44 tests passed across design-token AST/regex gates, the M3 theme, gallery, sidebar and Admin shell. After the gallery type ramp and dark text contrast refinements, the theme/gallery subset passed again (8 tests).
- Release Flutter web build of the development gallery: passed.
- Full `flutter analyze` reported informational/warning diagnostics in the inherited snapshot (25 findings on its first full run; two unnecessary imports in the new theme test and typography source were removed after that run). A targeted `dart analyze` over the modified theme, gallery and design-system tests returned no issues.
- No golden baseline has been regenerated.

## Coverage limits

Gallery samples exercise shared table, toolbar, form, KPI, status, dialog and chart contracts. Authenticated feature routes require a tenant/session and permission fixtures; the current isolated worktree has no live authenticated data source. Therefore this report does not claim every operational route was visually visited. Use synthetic module fixtures or the existing signed-in integration harness to complete dashboard, catalog, orders, payment, HR and delivery route captures before release.

## Required capture matrix

| Fixture | RTL | LTR | Light | Dark | Narrow | Desktop | Large text | Keyboard |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Shared gallery | rendered | rendered | rendered | rendered | pending | rendered | rendered | rendered |
| Dashboard route | required | required | required | required | required | required | required | required |
| Data table + filters | required | required | required | required | required | required | required | required |
| Form + dialog | required | required | required | required | required | required | required | required |
| Operational workspace | required | required | required | required | required | required | required | required |
