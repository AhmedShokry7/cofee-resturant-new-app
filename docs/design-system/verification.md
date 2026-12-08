# Verification status

## Current isolated Material 3 implementation (supersedes earlier route-skip notes below)

| Check | Result |
| --- | --- |
| Offline Modern route matrix | All 41 registered and 10 argument-driven destinations (51 total) are rendered by the real route generator at 390 × 844 across Arabic/English and light/dark (204 combinations). All pass; route count assertions guard against exclusions. Synthetic providers are used. |
| Address editors | Both address forms render in Arabic/English and light/dark with in-memory tiles and local place-search/geolocation fixtures (8 tests, 8 golden captures). No hosted map service is contacted. |
| Authenticated subscriptions | Active/available, expired history, and empty states use injected preview repositories; all five tests pass. Screen no longer constructs a Supabase product-subscription repository. |
| Responsive and large text | Home/product/checkout pass at seven widths in both locales and brightness modes; 2× text at 320 × 844 passes in all four locale/theme combinations. |
| Foundation/accessibility/motion | Theme contract, Classic fallback, complete M3 roles/type scale, 48dp controls, readable dynamic foregrounds, quantity semantics, and reduced-motion routes pass (18 focused tests). |
| Interactive catalog | M3 gallery dialog/bottom sheet test passes. |
| AST governance | 525 Dart files parsed; 161 individually classified AST candidates, 247 semantic token uses, 337 widget evidence records, 146 responsive sites, and 72 motion sites. The scanner reports zero unresolved unauthorized design values and `dart run tool/design_system_ast_audit.dart --check` passes. Typography, dimensions, icons, shapes, elevation, borders, and motion are included in the generated inventories. |
| Branch boundary | Work remains in the isolated `codex/customer-m3-standardization` worktree at the recorded baseline. No merge/publish or Admin/Supabase source edit was made in this implementation. |

The route smoke state is unauthenticated by design; authenticated subscription and signed-in address form states are covered in separate local-fixture tests. These results are widget/render tests, not physical-device or screen-reader certification. Only the screenshot sets named in `VISUAL_QA_REPORT.md` have pixel evidence. AST compliance applies to the verified Customer Dart scanner scope; physical devices, assistive technology and UI/raster profiling remain deferred to integration verification.

`design_published_reader_test.dart` passes and verifies Modern preset colors plus Classic reset behavior. `design_theme_contract_parity_test.dart` could not pass in this isolated checkout because it reads the Admin app package and `supabase/migrations/20261206223033_dynamic_theme_engine_v3.sql`; those sources are deliberately outside this workstream and were not changed. Full `flutter analyze` also scans the separate nested Admin workspace and reports its missing package imports; targeted analyzer invocations did not complete in this environment. Affected Customer files were compiled by the focused Flutter widget tests listed above.

## Completed (inherited baseline evidence)

| Check | Result |
| --- | --- |
| Source inventory | 523 first-party Dart files and 74 page/view candidates collected. |
| Dart AST scanner | Ran successfully on 523 Dart files. It emitted 406 candidate records, 930 resolved and 447 unresolved static declarations, 147 responsive-layout/dimension sites, 97 inherited-theme reads, 71 motion sites, 7 runtime `BoxShadow` definitions, 14 same-value token groups (including resolved ARGB colors and aliases), 88 icon aliases, 10 asset-path constants, one physical inset candidate, and source line references. Finding IDs include source offsets and are unique in the generated report. |
| Design Token Lints | 0.4.0 installed as workspace analysis plugin; configuration maps the existing color, spacing, radius and elevation classes. Baseline contains 110 raw-style findings across the scanned project and accepts them for reporting. It does not fix them. |
| Dart analyzer on app source | Prior `dart analyze lib` completed with exit code 0 and 24 info-level lints; no analyzer errors. A subsequent Flutter analyzer invocation started but its final process result was not captured, so it is not counted as a separate pass. |
| Widgetbook dependency/catalog | Widgetbook 3.25.0 resolved in `tools/design_system_catalog`, isolated from the production dependency list. The actual app button and field widgets rendered in bilingual 480 × 900 golden captures; `flutter test --update-goldens` passed (2 tests). Persisted images are `tools/design_system_catalog/test/screenshots/catalog-buttons.png` and `catalog-fields.png`. The preview build rendered in a web-server session. |
| Customer static-route harness | Corrected test rerun passed (1 test, 4m46s): 38 static routes rendered in Arabic/English at 390 × 844 and 1280 × 800; all 152 captures recorded; 0 widget render exceptions. 37 routes have visual baseline mismatches across all four locales/viewports (148 comparisons); one route matches all four. Errors are now labeled with the capture locale. This is widget-render evidence, not full visual parity. Three static routes and argument-based route cases were explicitly skipped. |
| Mobile Native Design System plugin | Pinned v2.0.0 repository inspected and plugin installed. Source was staged to exclude SDK/cache folders; its model and app audit completed. Heuristic review items were not labeled confirmed defects; its 232 “screens” count is rejected because it includes components. |
| Existing unrelated modifications | Admin assistant and Supabase working tree changes were left untouched. No backend, auth, payment or customer screen implementation was migrated. |

## Historical baseline limitations (current M3 coverage is in the section above)

| Check | Status |
| --- | --- |
| Customer app runtime | The standalone web-server launch still appeared blank and the CUA browser service timed out twice, so its root cause remains unconfirmed. Separately, the root Flutter widget-test harness directly rendered 38 static routes; these captures verify widget construction and baseline appearance, not the browser startup path. |
| Route reachability | 51 route classes are present in static map/argument dispatch. The 38 static route map entries were directly rendered in the offline harness; three static routes and all generator-only model routes remain unvisited. |
| Customer screenshot files | 152 route PNGs plus four contact sheets were produced. These show offline/unauthenticated baseline frames only. |
| Arabic/English full-screen parity | Arabic and English baseline frames were captured at 390 × 844 and 1280 × 800. The latest route rerun reports 148 baseline mismatches (37 routes × 4 viewport/locale frames); one route matches all four. A representative Welcome screen mismatch shows teal in the capture and blue in its stored master. Text direction and layout were not fully assessed for every interactive or data state. |
| Small/large screens, keyboard, text scaling, accessibility, reduced motion | Route baselines include 390 × 844 and 1280 × 800. No keyboard/text-scale/system accessibility/reduced-motion/device run was completed. |
| Loading/empty/error/success and navigation transitions | Component-only loading/validation/destructive samples viewed. Customer route states and transitions remain unreviewed. |
| Test scope | The corrected route widget build records no render exception; 37/38 routes still differ from at least one stored baseline. The route audit records mismatches as evidence, so its test process passes while baseline parity remains unresolved. The two component golden tests passed in the prior turn. The entire pre-existing app test suite and interaction-specific state matrix have not been run. |
| Design-token coverage percent | Intentionally omitted. Current linter coverage includes partially supported categories and its root scan has not been proven first-party-only; reporting its percentage would misstate overall system coverage. |

## Tool versions and constraints

- Flutter 3.51.0-1.0.pre-29 · Dart 3.14.0.
- `design_token_lints` 0.4.0; `widgetbook` 3.25.0; Mobile Native Design System v2.0.0 (tag commit `eb6a3aaf8c6b77e33ba418b4eb05eb0227035ec3`).
- SDK/pub cache and app data were redirected into workspace-local folders because the supplied global SDK/cache is not writable/readable in this environment.
- No user credentials, live customer data, payment flows or backend mutations were used.

## Customer flow follow-up — cart and payment

- Modern cart summary, cart preset geometry, checkout empty flow, and reduced-motion payment-success regressions passed: 17 tests. Arabic/English payment copy, payment Cubit, checkout-to-payment safety flow, card-payment state, and payment-success tests passed: 52 tests. These checks use local widgets and fake repositories; no live payment was executed.
- The cart summary is verified through rendered widget shape/spacing assertions at non-default published scales and a checkout action assertion, not a device screenshot. Device performance and accessibility checks remain open.
- Targeted analysis of the changed Dart paths produced no diagnostics or completion for 60 seconds and was interrupted. Analyzer status remains unresolved.
