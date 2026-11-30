# New Coffee — Phase 5 release candidate assessment

**Current status (2026-11-30): NO-GO.** The latest local results, current artifacts, exact score and remaining release gates are in [FINAL_PRODUCTION_READINESS_REPORT.md](FINAL_PRODUCTION_READINESS_REPORT.md). Fresh Admin regression is 1,518 passed / 5 skipped; Customer regression is 1,463 passed / 43 skipped / 1 migration-chain failure. Android APK/AAB and Admin Web were rebuilt locally. No database writes, payments, public deployment, or store submission occurred. The emulator was detected, but release install/launch could not be confirmed because ADB shell commands stalled. The following Phase 3 assessment is retained as historical evidence.

---

# New Coffee — Phase 3 release candidate assessment

**Date:** 2026-11-29 (Asia/Riyadh)  
**Overall decision:** **NO-GO** for customer UAT handoff, Google Play, App Store and production deployment. This is an evidence report, not a release declaration. No production deployment, store submission, live payment or paid AI call occurred.

## Decisions by gate

| Gate | Decision | Evidence / reason |
|---|---|---|
| Supabase TEST access and identity | CONDITIONAL GO | New `.env` Management token worked (Management API HTTP 200, database read/write scope). Project ref `webzzasosevzymftgszn` matches `.env` and config. The CLI describes its branch as `production`; the owner explicitly confirmed this is a shared TEST project. Its pre-existing users and orders require isolated test records. |
| Database migration chain | **NO-GO P0** | 360 local SQL files, 329 TEST ledger rows, duplicate local versions 222/223/262/263. Four local 262/263 bodies were applied under timestamp ledger versions; renaming or pushing them blindly is unsafe. `migration_chain_test.dart` still fails the duplicate-version assertion. No remote migration or ledger write performed. See [migration reconciliation](MIGRATION_RECONCILIATION.md). |
| Database schema/security | CONDITIONAL GO | Read-only inventory found 124 app/storage base tables with RLS enabled and zero disabled among the examined schemas; functions, policies, indexes, constraints and triggers exist. Two new customers saw only their own profiles; a customer could not read staff or create staff; owner and branch manager signed in and returned their scoped staff record. This is meaningful coverage, not a full proof of every policy or migration. |
| Customer Flutter tests | **NO-GO** | Fresh Phase 3 full suite: 1,463 pass, 1 fail (migration chain), 43 skip with default settings. Separately, 41 of those 43 customer integration cases actually ran and passed against TEST; 2 ran but skipped for absent catalogue fixtures. The 8 read-only files yielded 50 pass, 0 fail, 2 skip; authenticated, address, avatar and denial runs were green. These are overlapping runs, not additive full-suite totals. |
| Admin Flutter tests | **NO-GO** | Fresh Phase 3 full suite: 1,505 pass, 0 fail, 5 skip with default settings. Separately, 3 skipped live E2E cases passed (2 product-image, 1 option-pricing). The previously skipped Golden was enabled and **failed**: final 9.59% pixel difference after RTL panel-order and width fixes. Five focused editor layout tests passed after the last width adjustment. The invitation probe remains skipped because no dedicated TEST invite exists. |
| Admin Web release and UI | CONDITIONAL GO | Rebuilt release Web bundle successfully after RTL fix. Owner TEST login worked in browser; Dashboard, Products and Orders were viewed at narrow width, Products/Orders in Arabic RTL, Orders at wide desktop width; owner signed out. Screenshot evidence is in ignored `.tmp/phase3-admin-products-rtl.png` and `.tmp/phase3-admin-orders-rtl.png`. Other screens and controls remain unverified. No screenshot containing existing customer data is committed. |
| Android release | CONDITIONAL GO | Phase 2 signed APK/AAB remain the latest Android artifacts; APK installed and launched on API 37 emulator. Runtime TEST URL/public key match `.env`. Three private secrets were absent from the APK and rebuilt Admin Web bundle. The app was not retested through authenticated ordering after Phase 3. |
| Pickup order and in-app notification | CONDITIONAL GO | After separate approval, one marked product was visible to Customer A, one SAR 1.00 pickup order was created, Customer B saw zero rows, owner `admin_orders` included it, cancellation succeeded, and one in-app notification was generated. Product is inactive; order remains cancelled/unpaid as immutable TEST evidence. This proves a narrow API journey, not every Android UI screen. See [one-order UAT record](TEST_ORDER_UAT_PLAN.md). |
| POS, subscriptions, Moyasar payment, AI | **NO-GO** | No new POS sale, subscription cycle, Moyasar transaction or paid AI provider call was run. Moyasar TEST key identity was not established. No claim these journeys work end to end. |
| iOS / App Store | **NO-GO** | Windows host has no Xcode/macOS build path; `ios/Runner/GoogleService-Info.plist` absent. Commercial application ID/signing choices require owner approval. |

## Work completed in Phase 3

- Reloaded `.env`; verified Management token/project and local release configuration without printing secret values. Added public variable-name template `.env.phase2.example`; generated credentials remain in ignored `.env.phase2.local` and IDs in ignored `.env.phase2.manifest.local`.
- Retrieved the full TEST migration ledger and local inventory, compared versions/names/bodies, and documented exact collisions in [migration reconciliation](MIGRATION_RECONCILIATION.md), [local inventory](MIGRATION_LOCAL_INVENTORY.csv) and [remote ledger](MIGRATION_REMOTE_LEDGER.csv). No `db push`, repair, reset, DROP or TRUNCATE.
- Created four user-approved TEST identities: Customer A/B, owner and branch manager. Two customers have profiles and no staff role; two staff have roles and no customer profile. The pre-existing 12 Auth users were untouched. See [provisioning record](TEST_PROVISIONING_PLAN.md).
- Exercised live anonymous/customer/staff RLS and 41 customer plus 3 admin previously skipped integration cases. The full [skip inventory](INTEGRATION_SKIP_INVENTORY.csv) records each outcome. Two customer cases still skip because no `bundles` category and no product bound to an option group in the current TEST catalogue. The invite probe needs a TEST invitation. Golden now fails rather than silently skipping.
- Corrected product image E2E queries to use public bridge views, replaced filename assumptions with a URL/HTTP check, made image and option products use explicit unique slugs, and tightened teardown. Corrected avatar test to clear its reference. An initial image test left one active TEST product, which was matched by UUID/slug/date and deactivated. The four image/option products created by these runs are all inactive; the admin delete RPC soft-deletes by design, so physical rows remain. A read-only follow-up found zero related Storage objects, image rows, option links and option price overrides. No existing product was changed.
- Fixed the visual editor workspace Row to use the current text direction so RTL puts layers at the right and properties at the left. Balanced desktop panel widths; visual Golden difference fell from 28.68% to 9.59%. Static analysis and five focused layout tests passed. The Golden remains failed. An attempt to refresh the reference was **rejected by automatic approval review** because changing expected output while a 9.59% visual difference remains could hide a regression under the user's instruction; no workaround was used. Rebuilt Admin Web Release successfully; `main.dart.js` SHA-256 `39808B144B0B949B0F777753779FA913C5CAF348777DC344E63050B9447DD81A`.
- Ran the separately authorized one-order UAT: quote matched a SAR 1.00 order with 15% VAT included (VAT amount SAR 0.13), zero extra tax/discount, Customer A ownership and Customer B denial. Owner cancelled that exact order and saw it through `admin_orders`; one notification exists. The order is unpaid and its product inactive. An attempted post-creation `test_only` marker update was rejected by the database's immutable-classification guard, so the order remains `test_only=false` and may affect shared TEST metrics. No second order was created; see [UAT record](TEST_ORDER_UAT_PLAN.md).

## Test and artifact details

| Evidence | Result |
|---|---|
| `.tmp/phase3-live-readonly-tests.log` | 50 pass, 0 fail, 2 content skips |
| `.tmp/phase3-customer-full-final.log` | 1,463 pass, 1 fail, 43 default skips |
| `.tmp/phase3-admin-full-final.log` | 1,505 pass, 0 fail, 5 default skips |
| `.tmp/phase3-auth-readonly-tests.log` | 8 pass, 0 fail |
| `.tmp/phase3-address.log` | 3 pass, 0 fail |
| `.tmp/phase3-avatar.log` | 2 pass, 0 fail |
| `.tmp/phase3-staff-denial.log` | 9 pass, 0 fail (8 overlap authenticated subset) |
| `.tmp/phase3-admin-images.log` | 2 pass, 0 fail in final run |
| `.tmp/phase3-admin-options.log` | 1 pass, 0 fail |
| `.tmp/phase3-admin-golden-final.log` | 0 pass, 1 failed; 9.59% pixel diff |
| `.tmp/phase3-visual-editor-layout-final.log` | 5 pass, 0 fail after final width change |
| `.tmp/phase3-migration-chain.log` | 3 pass, 1 failed; duplicate 222/223/262/263 versions |
| Static analysis of changed customer/admin test files and visual editor page | No issues |
| Full Flutter analyze | Admin: 0 errors, 0 warnings, 16 info lints. Customer: 0 errors, 0 warnings, 127 info lints in `.tmp/phase3-customer-analyze-final.log` after two unused imports were removed. `--no-fatal-infos` returned success for customer. |
| `.tmp/phase3-admin-web-build-final.log` | Web release built successfully after final width change |
| Android signed APK/AAB | Phase 2 artifacts: SHA-256 `34FB51F91D1CCFAC704035FF947883F38487CB4A2811BA5CAD70004DF99CECB7` / `D51C97680FFE8C9A89E09FE9C0AA65DDFC369CA958C4E214140A6034B52D2A95` |

## Remaining decisions and work

1. **Migration P0:** obtain a disposable Supabase/PostgreSQL environment and a verified TEST backup/restore point. The owner confirmed no isolated environment is currently available. Reconcile local-only and remote-only bodies, apply a canonical chain from empty state, then prepare exact forward-only TEST changes and ledger recovery commands for approval. Docker and `psql` are unavailable on this host; the existing TEST ledger must not be edited to make a test pass.
2. **Golden:** [visual comparison and root-cause review](GOLDEN_VISUAL_REVIEW.md) found the old reference selects the third welcome node while current intentional `loadPage` behavior selects the first content node (second in the list). The user chose to retain the failure for design review. The automatic reviewer rejected refreshing the reference while the diff remains 9.59%; no workaround was used. Rerun Golden and the full admin suite after the design decision.
3. **TEST fixtures:** add a dedicated `bundles` category/product option binding if these represent intended catalogue features. A TEST invitation is needed to run the invite probe. Payment, subscription and POS UAT still require separate exact authorization and TEST-specific credentials/configuration. The first E2E batch and one-order UAT approvals do not cover them.
4. **Release verification:** rerun both full Flutter suites, database/RLS/security tests, analyze and performance gates after migration and UI fixes; re-test Android authenticated journey and rebuild signed APK/AAB if customer source changes. Upload Crashlytics mapping only after Firebase project identity is confirmed. Complete macOS/Xcode iOS setup, Firebase plist and commercial app IDs/signing before store submission.

**Required from owner:** provide or approve an isolated database and backup for migration replay when available; later approve exact payment/subscription/invitation TEST writes and commercial app IDs/signing. The owner already confirmed this project is shared TEST and separately approved the completed one-order UAT. No future payment or migration approval is inferred from those permissions.
