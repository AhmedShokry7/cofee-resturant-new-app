# Design system migration plan

No production design changes have been made. This is a sequenced plan for after review and approval.

| Phase | Work | Impact | Exit evidence |
|---|---|---|---|
| 0. Resolve evidence | Confirm exact token usage/resolution, color compositing, per-class component geometry, units, current AppBreakpoints and shadow recipes. | Low; audit only | Revised CSVs with unresolved flags reduced and source locations retained. |
| 1. Semantics | Add semantic aliases for states, spacing and component roles while preserving current numeric output. Keep brand colors/font. | Low visual / medium source | Token mapping and static checks; no screenshot diffs expected. |
| 2. Accessibility base | Add 48 logical px hit regions, focus roles and reduced-motion behavior; solve contrast pairs before palette edits. | Medium; buttons/icons/fields/navigation/motion | Keyboard, screen reader, touch-area and light/dark contrast validation. |
| 3. Shared controls | Align buttons, fields, search, OTP, chips, dialogs/sheets/snackbar to approved dimension matrix. | High, staged by component | Arabic/English screenshots, state matrix, large text and keyboard validation. |
| 4. Commerce components | Product/category cards, banner, cart quantity, checkout, loyalty and subscriptions. Preserve business behavior. | High, feature-by-feature | Product/checkout route before/after review; no behavior regression. |
| 5. Responsive and RTL | Verify min 320 logical px, orientations, folds/tablets, max content, safe areas, keyboard, Arabic mixed content. | Medium/high | Route matrix across locale, size classes, text scale and input states. |
| 6. Enforcement | Enable token lints with reviewed exceptions; remove baselines only when resolved. | Medium tooling | Deterministic analyzer/CI output and documented allowed exceptions. |

## Proposed deltas and scope

| Current | Proposed | Delta | Migration scope |
|---|---|---:|---|
| 44 logical px min target | 48 logical px | +4 | all interactive wrappers, especially icon-only controls |
| 40 px compact button | 44 px visual minimum; hit area 48 | +4 / +8 target | auth, commerce, compact actions; inspect constraints |
| 50 px tab bar token | 64 px container + safe inset | +14 | primary bottom nav; high visual risk |
| 10 px essential label use | 12 px | +2 | navigation/status/compact metadata; text scale check |
| radii 14/18/12 | semantic 12/16/16 | −2/−2/+4 | control/field/card roles; high screenshot review |
| 1.5 focus border | 2 px | +0.5 | fields and focusable outlines |
| spacing extras | role map; add 40/80 and retain documented exceptions | usage-dependent | hundreds candidate sites; migrate in component batches |
| no verified reduced motion | OS preference policy | n/a | loop, page, loading, carousel and feedback motions |

## Risk controls

Preserve existing primary/secondary brand primitives and IBM Plex Sans Arabic. Avoid blanket replacement of equal-valued tokens or odd measurements. Each visual delta must be approved against affected rendered states. Keep payment, authentication, backend, database, navigation, business logic, localization content and state behavior unchanged.
