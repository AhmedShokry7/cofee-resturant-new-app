# Verification Matrix

| Requirement | Status | Evidence / limit |
| --- | --- | --- |
| Branch and worktree preserved | PASS | `codex/backend-final-closure`; initial dirty status recorded before edits; no destructive Git operation. |
| Supabase target identity | PASS | Read-only project API returned exact ref `webzzasosevzymftgszn`, name `cofee-resturant-new-app`, status `ACTIVE_HEALTHY`. |
| Migration ledger | PASS | Read-only listing returned 519 entries and includes the three 2026-12-20 AI eval migrations. |
| Deployed Edge inventory | PASS | Read-only listing returned 23 active functions; `ai-assistant` v62, `admin-ai-agent` v40. |
| Current database security finding | FAIL | `public.bundles` lacks security-invoker, is updatable, and gives anon SELECT/INSERT/UPDATE/DELETE; base relation gives anon SELECT only and uses RLS `is_active`. Local fix/test exist and prior isolated replay passed; hosted migration is absent. No write was attempted. |
| Confirmed anonymous customer RPC execution | FAIL (hosted) / PASS (local contract) | Read-only review confirmed anon can execute customer-memory recall/write SECURITY DEFINER overloads and `coupon_availability()` (aggregate redemption count). Local revoke migration plus privilege contract passed on isolated PostgreSQL 17.12; hosted grants remain unchanged. |
| Other anonymous SECURITY DEFINER advisories | PARTIAL | 11 warnings were reviewed intent-by-intent. The other eight functions appear to serve public catalog/price/branch, token-gated invitation, and published-review reads in local source; hosted bodies and indirect data dependencies still need verification. |
| Customer payment preview masking | PASS | Focused test `test/payment_card_preview_test.dart`: 9 passed after the local fix; PAN is not stored in `CardPreviewData`. |
| Admin dashboard refresh | PASS | `flutter test test/dashboard_page_layout_test.dart`: 30 passed, including refresh callback. |
| Focused Customer auth/category regression | PASS | Four focused files passed, 29 tests, after correcting stale expectations against documented source behavior. |
| Full Customer test suite | PASS | `flutter test test --concurrency=1 --reporter json`: 1,962 passed, 44 skipped, 0 failed; exact run exited 0. |
| Full Admin test suite | PASS | `flutter test test --reporter json` in `app/admin_app`: 1,831 passed, 5 skipped, 0 failed. Delivery/shared golden changes were visually reviewed; a unique harness key fixed scroll-state leakage. |
| Supabase Edge unit tests and type check | PASS (local) | Exact `.github/workflows/deno-ai-edge.yml` Deno test command: 207 passed, 0 failed with no network permission. Exact Deno `check` command exited 0. GitHub Actions itself was not observed. |
| Analyzer | PASS | Root and Admin `flutter analyze --no-pub` report no issues. Latest durations: 89.4s root and 18.0s Admin. Root excludes local SDK and vendored Moyasar sources. |
| Customer web build | PASS (local) | `flutter build web --no-pub` in repository root completed in 141.5 seconds. |
| Admin web build | PASS (local) | `flutter build web --no-pub` in `app/admin_app` completed in 160.5 seconds. Android/iOS/Desktop builds were not run. |
| AI SQL fixture isolation | PASS (reported/live listing) | Phase 3.3 report records rollback-only SQL test pass; migrations are present in remote ledger. Latest test was not rerun in this pass. |
| AI genuine authenticated sessions | BLOCKED | No project-scoped Auth Admin access; no synthetic users or fabricated JWTs. |
| AI evaluation RPC use by assistants | FAIL | Admin diagnostics are sent through staff-only `admin_agent`, use an in-memory synthetic registry, set caller client to null, and never call scoped `ai_eval` RPCs. Those RPCs require a genuine synthetic non-staff Auth identity. No positive Auth-to-Edge-to-RPC path is proven. |
| AI provider and hard cost limit | BLOCKED | Effective hosted provider and enforceable bound are unverified; no provider calls. |
| Production DB change/recovery | BLOCKED | No tested full restore in existing reports; no production DDL applied in this pass. |
| GitHub Actions | NOT VERIFIED | Workflow source exists, but no remote run observed. |
| Customer Settings visual pass | PASS (partial matrix) | Android emulator 1280×2856, English/light, top and lower sections inspected; the header subtitle removal, 12 dp preference/shortcut gap, and latest Log Out spacing (16 dp above, 24 dp below) were not recaptured. |
| Customer Home banner spacing | PASS (visual) | Android emulator screenshot showed the inline banner closer to preceding categories and following Bundles; 8 dp token is used on both edges. |
| Customer Profile editor visual pass | NOT VERIFIED (restored) | The redesigned form was inspected in English/light, Arabic RTL/light, and English/dark, then reverted at the user's request. The restored form has not been re-rendered; Arabic/dark and enlarged text remain unverified. Profile widget tests pass within the full Customer suite. |
| Customer saved-card wait handling | PASS (static analysis) | Bounded 15-second function requests and five-minute polling deadline; returning from Add Card reloads saved cards to retry token reconciliation. `flutter analyze --no-pub` on six touched Dart files: no issues, 35.5s. Moyasar sandbox/3DS was not exercised. |
| Customer coupon failure handling | PASS (local) | Checkout serializes submissions, shows localized progress, bounds cart synchronization/validation, and distinguishes ambiguous failures from real rejection. Seven touched Dart files analyzed with no issues in 42.3s; `checkout_cubit_test.dart` and the full Customer suite pass. Read-only production inspection found `WELCOME` active; exact customer RPC response not obtained. No live validation RPC or production data changes. |
| Customer coupon quote regression | PASS (isolated local SQL) | Read-only logs show `quote_checkout_legacy` raised SQLSTATE 42P01 because `v.discount` was referenced outside its SELECT scope. The new versioned quote regression failed before migration `20261221133000_fix_coupon_checkout_quote.sql`, passed after it on an isolated PostgreSQL 17.12 clone, and rolled back. Production remains unchanged; applying the fix is blocked by unverified recovery. |
| HR payroll preview additions | PASS (isolated local SQL) | The rollback-contained test reproduced `net_preview=1500` while additions require 1700 before `20261221140000_hr_payroll_preview_additions_net.sql`; the full payroll workflow passed after applying it. |
| HR nested employee branch metadata | PASS (isolated local SQL) | A branch 2 reader's access to a shared employee included branch 1 names/roles before migration `20261221150000_hr_employee_branch_metadata_scope.sql`; the updated workforce SQL passed after applying it. Self-file affiliation visibility is covered. |
| Eight HR SQL contracts | PASS (isolated local) | Workforce, dashboard permission, leave/attendance, leave cancel scope, payroll workflow, finance exceptions, advance cancel scope, and offboarding SQL files all exited 0 against the isolated PostgreSQL 17.12 clone. Every test uses rollback-contained fixtures. Two-session races remain unverified. |
| Customer UI analyzer/build | PASS (targeted) | `flutter analyze --no-pub` on the four touched Dart files reported no issues; `flutter build apk --debug --no-pub` completed successfully. A prior `flutter run` invocation hit Gradle's APK metadata validation error. |
| Customer Categories load failure | PASS (targeted analysis) | Read-only production logs show category GET 200 and product GET 400 (`column products.archived_at does not exist`); the live `public.products` view omits it. The client stopped selecting/filtering that private base-table column; analyzer passed on the changed file in 52s. No tests or production writes. |
| Customer favorite add failure | ROOT CAUSE CONFIRMED | `FavoritesCubit` resolves a new heart through `CatalogRepository.getById`, which used the same invalid product projection. Logs show ten matching product-column errors, a successful favorites read, and no favorite insert. The local shared repository fix removes the invalid column; no production writes. |
| Customer Home product strips | DIAGNOSED | Published design contains both featured and recommendation strips. Recommendation fetch hit the product-view column mismatch above. Featured RPC returns 200 with zero rows for both active branches; active manual-featured count and 30-day bestseller counts are zero. No production data writes. |
| Customer settings order contract | PASS | Covered by focused serial tests; language/theme controls are expected above account sections. |
| Full system acceptance | FAIL | Multiple blocking security, integration, authentication, regression, and recovery gates remain open. |

## HRMS verification additions (2026-12-21)

| Requirement | Status | Evidence / limit |
| --- | --- | --- |
| Existing HR navigation count/IDs | PASS (baseline guard) | 12 ordered IDs recorded and asserted by `flutter test test/admin_sidebar_test.dart`; 8 tests passed. Final implementation comparison remains required. |
| Focused HR/Admin staff tests | PASS | One observed run across 16 files: 59 passed. Does not exercise live database authorization. |
| Payroll adjustment claim/addition correction | PASS (isolated local) | The prepared migration and rollback-contained HR workflow SQL regression passed on a separate PostgreSQL 17.12 clone; production was not used. Broader payroll concurrency and policy cases remain open. |
| HR payroll SQL regression | PASS (isolated local) | Applied the prepared correction and ran `supabase/tests/hr_payroll_workflow_test.sql` on a separate PostgreSQL 17.12 clone. Verdict reached the end; `adjustment_claim_guard = true`; transaction rolled back. Production was not used. |
| Full Admin analyzer for active HR changes | PASS | `flutter analyze --no-pub` in `app/admin_app`: no issues, 18.0 seconds. |
| Admin web build for active HR changes | PASS | Fresh `flutter build web --no-pub` in `app/admin_app` completed in 160.5 seconds. Mobile and desktop builds were not run; hosted SQL behavior remains unverified. |
