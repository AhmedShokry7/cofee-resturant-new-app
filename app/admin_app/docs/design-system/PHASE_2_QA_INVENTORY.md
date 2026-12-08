# Phase 2 Admin Material 3 QA inventory

## Verification results

| Check | Result | Evidence |
|---|---|---|
| Full Admin Flutter tests | 1,742 passed, 5 skipped, 0 failed | Final run after page-level migration: `flutter test` |
| Focused website and AST tests | 14 passed | `flutter test test/customer_websites_workflows_test.dart test/design_token_ast_scan_test.dart` |
| Coupon narrow regression | Fixed and covered by `coupon_page_layout_test.dart` | 360px page layout assertion |
| Responsive representative route | Orders at 360, 768, 1024, 1280, 1440 and 1920px | Screens linked in `SCREEN_COMPLIANCE_MATRIX.md` |
| RTL / LTR / light / dark / density | Exercised in rendered Admin and gallery variants; tests cover semantic tokens and controls | Variant screenshot links in compliance matrix |
| AST/token governance | Full Admin `lib/` AST scan and exact per-file/per-rule ratchet pass; remaining 51 color literals are individually documented visual-editor preview/theme authoring values | `AST_EXCEPTIONS.md`; scanner test |
| Authenticated route reachability | 43 registered feature destinations plus `more` index reached in isolated synthetic tenant | 44 route captures linked in compliance matrix |
| Customer websites visual content | Resolved: the browser render was rechecked after migrating to the shared AdminDirectoryPanel; the synthetic record displays all fields at 1440×1000 with no document overflow. | `admin-m3-route-websites-en-light-1440.png` |

## Classified skipped tests

- `invite_probe_test`: intentionally skipped unless a live `INVITE_TOKEN` is supplied; hosted invitation probing is outside this isolated UI implementation.
- `product_option_pricing_e2e_test`: requires hosted Supabase URL/key and tenant credentials; no hosted data is used for this task.
- `product_images_e2e_test` (two skips): requires hosted Supabase URL/key and tenant credentials; no hosted data is used for this task.
- `tmp_welcome_golden_test`: opt-in reference check only when `GOLDENS=1`; the production test suite deliberately does not regenerate/update goldens implicitly.

## Local synthetic authentication

`tool/admin_m3_synthetic_api.mjs` is an isolated test-only Auth and PostgREST fixture. It exposes a synthetic owner session and fixture rows for the Admin routes, does not connect to hosted Supabase, and rejects non-GET data writes. Example local web build inputs use `SUPABASE_URL=http://127.0.0.1:54321` and a synthetic-only publishable key. The script is not a production service. The realtime socket is intentionally absent, so browser console 404s for `/realtime/v1/websocket` are expected during this local-only session.

## Visual verification follow-up

Customer websites was migrated from a feature-specific Card to the shared directory panel, then rebuilt and inspected in authenticated Flutter rendering. The route now shows its synthetic title, description, customer ID, email, phone, theme, and pagination in the updated screenshot linked from the compliance matrix.

## Analyzer classification

Final `flutter analyze` after fixes reports 22 pre-existing diagnostics and no source errors: 2 warnings in untouched test support (`admin_segmented_control_test.dart` unused import; `ai_knowledge_page_test.dart` unused fake repository), 4 localization deprecation infos in the existing websites workflow test, and 16 style/deprecation infos in Admin files (curly-brace style, interpolation, underscore naming, and package import deprecations). The four duplicate imports introduced during migration and the websites-page Material import warning were removed.
