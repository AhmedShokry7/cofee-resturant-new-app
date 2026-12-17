# Final execution handover — 2026-12-16

## Readiness decision

Local implementation and release builds are complete for the work that can be validated safely here. Hosted database and Edge deployment is **NO-GO** because the existing project has no verified recoverable backup and its migration ledger materially disagrees with this checkout. Production release is also **NO-GO** pending that backend deployment, production identifiers, provider configuration, iOS build/signing, and owner device acceptance.

No customer, staff, catalog, order, payment, or financial records were changed. The only hosted changes were the explicitly directed disabling of Phone Auth and the Send SMS Auth Hook. No migration or Edge Function was deployed; no SMS, real payment, or provider activation occurred.

## Hosted project and deployment result

- Existing target verified: `cofee-resturant-new-app`, project ref `webzzasosevzymftgszn`, region `ap-northeast-2`, PostgreSQL 17.11, healthy. It matches the local Supabase project ref. No project was created.
- The project is on the Free plan. The dashboard reports that backups are not included and shows no backup. A paid upgrade is outside current authorization. The local Supabase CLI is unavailable.
- Hosted migration ledger: 491 entries. Local migration directory: 532 SQL files, including legacy/malformed entries. Comparison found 113 local versions without an exact hosted match, 72 hosted versions without an exact local version, and 22 duplicate/malformed/legacy prefixes requiring classification. This does not yield a safe exact pending list.
- These six feature/security versions were individually verified absent from the hosted ledger, but they are not a complete migration plan: `20261213110000`, `20261215120000`, `20261215130000`, `20261215140000`, `20261216100000`, `20261216110000`.
- No migration was applied, no ledger history was edited, and no hosted database data was reset or restored. The 504-input PostgreSQL replay is local captured-state evidence only.
- `send-sms` v22 remains present and active with the JWT gateway disabled; its Auth Hook is disabled. Phone Auth is disabled. The endpoint and secret were preserved and not rotated. No SMS was sent. `admin-sms-provider-status` is not deployed.
- Hosted Auth: Email with confirmation and Google are enabled. Apple, Phone Auth, manual identity linking, and the Send SMS Hook are disabled. Send Email remains enabled.
- Existing Moyasar Edge Functions remain active and unchanged. Secret values cannot be inspected through the available read-only tools, so the effective hosted payment mode was not confirmed. No payment, refund, order, or balance action was invoked.

## Security findings and recovery

The hosted `public.bundles` view is owner-executed (`security_invoker=false`) and grants anonymous SELECT. The underlying `catalog.bundles` table has RLS with an `is_active` read policy, but the view has no active-row filter; the owner view therefore bypasses that policy. This is a live release blocker. The reviewed local fix already exists in [the bundle security migration](../../supabase/migrations/20261213110000_secure_public_bundle_view.sql), with its [SQL permission/RLS contract](../../supabase/tests/public_bundle_view_security_test.sql). The contract has passed on isolated PostgreSQL; the migration is absent from the hosted ledger and remains unapplied.

Other read-only Supabase findings: 11 anonymous-callable and 570 authenticated-callable SECURITY DEFINER functions, five mutable function search paths, 57 multiple-permissive-policy findings, 23 Auth RLS initialization-plan findings, and leaked-password protection disabled. Health advisors returned no findings. These require review and a recoverable change window; no hosted schema or password-security setting was changed. See the [SECURITY DEFINER view finding](https://supabase.com/docs/guides/database/database-linter?lint=0010_security_definer_view), [anonymous SECURITY DEFINER function finding](https://supabase.com/docs/guides/database/database-linter?lint=0028_anon_security_definer_function_executable), [mutable search path finding](https://supabase.com/docs/guides/database/database-linter?lint=0011_function_search_path_mutable), and [leaked password protection guidance](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection).

Use forward repair after a verified backup/restore path and full migration-ledger reconciliation. Never falsify migration history, reset hosted data, or restore an older SMS function while provider submission is possible. Before any legacy SMS function recovery, independently verify both Auth Hook disablement and provider-credential revocation in their respective control planes. Preserve SMS claims, budgets, cooldowns, attempts, and audit rows.

## Local acceptance evidence

- PostgreSQL 17.12 disposable captured-state replay applied 504 migration inputs and ran the current SMS operational SQL contract, budget race (8 reserved/4 limited), rollback containment, recent reauthentication, payment/suspension concurrency, and the public bundle security contract. Final replay: `Failures: 0`. This replay is not proof of pristine legacy migration provenance or hosted equivalence.
- Customer Flutter suite: 1,874 passed, 44 skipped. Those 44 are live Supabase/Auth/schema fixture cases unavailable without a configured acceptance runtime.
- Admin Flutter suite: 1,821 passed, 5 skipped; full Admin analyzer is clean. The skipped cases are one invitation lookup requiring a test invitation token, two product-image E2E cases and one option-pricing E2E case requiring a staff session and live project (these create temporary catalog rows), and one opt-in golden test (`GOLDENS=1`). They were not run against hosted business data.
- Focused auth/profile/Apple/identity/cart tests: 94 passed. SMS and rate-limit Deno tests: 68 passed. Moyasar Edge tests: 48 passed. Mocked payment Flutter cases: 76 passed. No real carrier or payment-provider call was made.
- Visual preview: 39 routes across 156 Arabic/English phone/wide variants passed. Ten argument-dependent routes, two map screens, and one backend-bound subscriptions screen were not represented in the offline preview.
- The current root analyzer reports 91 info-level findings and exits with code 1 for those informational lints; none is an analyzer error or warning, and changed implementation files pass scoped analysis. The findings are style/deprecation notices, including existing third-party Moyasar code. Dart formatting checked 32 changed Dart files with zero changes. `git diff --check` passes.

## Build artifacts

Release builds succeeded from current source. APK signatures verified, and APK/AAB certificates match within each app. Admin's certificate matches the externally configured allowlist. These builds retain the current placeholder Android package IDs; no app identifier or signing identity was changed. The artifact archives contain no `.env`, `.env.flutter.json`, or `key.properties` entries. Public client configuration only was used; no server credentials were passed to the build.

| App | Artifact | Size | SHA-256 | Certificate SHA-256 |
|---|---|---:|---|---|
| Customer (`com.example.new_coffee`, `1.0.0+1`) | [APK](../../build/app/outputs/flutter-apk/app-release.apk) | 84,032,329 bytes | `BEC3C371FFFB8BD83F96E9F9CB15C10CE78AEF685A989E983E502FB385A3C50E` | `8fbf66bdf40b7570cb4089081c819ccf2c170ae6d02ef762dfa531af32c8b044` |
| Customer | [AAB](../../build/app/outputs/bundle/release/app-release.aab) | 81,299,170 bytes | `07329213F37061FEAE0696C73430D01AAE1650C4525AD3106976F3884D2D5CF0` | same |
| Admin (`com.example.admin_app`, `1.0.0+1`) | [APK](../../app/admin_app/build/app/outputs/flutter-apk/app-release.apk) | 109,658,944 bytes | `332B396CC7F8DE968592782827F1BFEEF9DD1775AA03562A7632B8773ECD2475` | `b177226337b0459fc1bbe6c406fa9fd827a0ef2041925eeeaaaf3735d6663037b` |
| Admin | [AAB](../../app/admin_app/build/app/outputs/bundle/release/app-release.aab) | 100,761,943 bytes | `502FC1CFCA036594C25B0345BB01D9DEB90C5A8A2D83A0482A43EF7C1EC57264` | same; allowlist matched |
| Admin Web | [ZIP](../../app/admin_app/build/outputs/admin-web-release.zip) | 20,225,750 bytes | `BDA6FAAF374E8E59E812B2076660683AEE92EB4E97631D52B27D1758070A731A` | not applicable |

Customer `google-services.json` matches the current Android package. iOS is prepared with bundle ID `com.newcoffee.customer`, Apple entitlement, and local callback URL schemes. This host is Windows and has no `xcodebuild`; no iOS binary was produced. On macOS with the existing Xcode signing profile, run `flutter build ios --release` from the repository root. Android builds emitted a non-blocking future-compatibility notice for the `flutter_image_compress_common` plugin's Kotlin Gradle plugin usage.

## Owner-controlled acceptance checklist

Use a separate test device or an already designated test environment. The existing owner emulator and installed apps were not touched.

1. Install a Customer APK on a separate test device: `adb install "D:\final app\new_cofee\build\app\outputs\flutter-apk\app-release.apk"`; launch with `adb shell monkey -p com.example.new_coffee 1`.
2. Install Admin similarly: `adb install "D:\final app\new_cofee\app\admin_app\build\app\outputs\flutter-apk\app-release.apk"`; launch with `adb shell monkey -p com.example.admin_app 1`. For web, extract the ZIP and serve it on an owner-controlled internal host.
3. Use an existing owner-controlled test account to review email/password, email OTP, confirmation and recovery, session restoration, customer profile completion/skip, Arabic and English layout, catalog and product details, cart, addresses, delivery/pickup, reservations, notifications, loyalty and wallet views.
4. Review Admin login, staff/customer separation, permissions, current management features and SMS status UI. The new policy/SMS RPC migrations are not hosted, so dependent controls should remain unavailable; do not turn the suspension switch on.
5. Google is enabled in hosted Auth but still needs owner device/callback acceptance. Apple and phone OTP are disabled. Do not enable them until Apple credentials/callbacks or SMS provider/sender/rate-control acceptance is complete.
6. Do not create an order, send SMS, trigger payment/refund, modify balances, or run the catalog E2E tests on hosted data. Payment readiness in this closeout is mocked/local only.
7. Do not use these artifacts as a production release: the app IDs remain placeholders, backend migrations/functions are not deployed, and a separate static-route/device acceptance remains.

`adb install` intentionally omits `-r`; if the package already exists, installation will refuse replacement. Use a separate device rather than uninstalling or clearing an owner app.

## Remaining owner interventions

- Provide a verified backup and restore path for the existing Supabase project without unauthorized paid upgrades, then reconcile every remote/local migration version, dependency and checksum. The deployment authorization already exists; this is a safety prerequisite, not a new approval request.
- After that gate, deploy the exact reviewed migration set in order, validate SQL ownership/grants/RLS and existing customer/staff reads, then deploy only matching Edge Functions. Keep SMS Hook and Phone Auth disabled until controlled OTP acceptance passes.
- Complete Apple Developer app/service identifiers, key/domain setup and Supabase callbacks; verify Google client callbacks and Android certificate registration on an owner-controlled device. Do not alter existing production IDs or signing keys here.
- Owner-login tasks for Taqnyat/Infobip/4Jawaly remain parked. Confirm sender/trial/Saudi-recipient eligibility, actual request limits, supported balance reporting and operational cost controls before any live OTP request. Do not purchase or send until separately authorized.
- Provide a local GoTrue/test-number runtime or accept the documented provider/device acceptance steps; configure Supabase manual linking only after recovery and linked-account acceptance.
- Confirm the effective hosted Moyasar Sandbox configuration through the authorized control plane. No credentials were read and no transaction was run. Keep Live mode and real payments out of this acceptance.
- Build iOS on macOS with the existing signing profile, then complete visual and accessibility acceptance on actual Customer and Admin devices.

## Project records

- [Master implementation tracker](MASTER_IMPLEMENTATION_TRACKER.md)
- [Hosted deployment and recovery proposal](HOSTED_AUTH_SMS_DEPLOYMENT_PROPOSAL.md)
- [Apple Sign-In platform preparation](APPLE_SIGN_IN_CONFIGURATION.md)
- [Existing customer security audit](../customer-app-transformation/SECURITY_AUDIT.md)

The final source checkpoint is maintained outside the repository under the user's local Codex checkpoints directory. It contains the complete tracked patch and all untracked implementation files; build outputs remain under the ignored app build directories.
