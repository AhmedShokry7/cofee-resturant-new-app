# New Coffee — Phase 2 remediation report

> Historical Phase 2 snapshot. Phase 3 revalidated the Management token, ran live TEST integration cases, and rebuilt Admin Web. Current status and blockers are in [FINAL_RELEASE_CANDIDATE_REPORT.md](FINAL_RELEASE_CANDIDATE_REPORT.md).

**Date:** 2026-11-29 (Asia/Riyadh)  
**Release decision:** **NO-GO** for production and customer UAT handoff.

## Phase 1 → Phase 2 evidence

| Gate | Phase 1 | Phase 2 verified |
|---|---|---|
| Customer Flutter suite | 1425 passed, 36 failed, 43 skipped | 1463 passed, 1 failed, 43 skipped; `.tmp/phase2-customer-tests-final.log` |
| Admin Flutter suite | 1478 passed, 28 failed, 4 skipped | **1505 passed, 0 failed, 5 skipped**; `.tmp/phase2-admin-tests-verified.log` |
| Flutter tooling | Telemetry write blocked execution | Analytics disabled via Flutter setting; `flutter --version`, `flutter doctor -v`, tests and analyses executed |
| Admin Web | No verified release run | `flutter build web --release --no-pub` succeeded after fixes; `app/admin_app/build/web`; sign-in page inspected in a local browser (internal routes require TEST login) |
| Supabase TEST | No reachable endpoint | `/auth/v1/health` returned HTTP 200. No ledger, schema or user data read: `.env` management token is rejected as `Invalid access token`. |
| Database migrations | Duplicate versions 222, 223, 262, 263 | Duplicates remain. No renumbering or repair before remote ledger comparison. |
| Android | Earlier AAB existed; APK upload task failed | Fresh APK and AAB built with Gradle Release on 2026-11-29; Crashlytics mapping upload task excluded for this TEST build. The final signed APK installed and launched on Android emulator. |
| iOS | No Xcode; Firebase plist absent | Still blocked on Windows and missing `ios/Runner/GoogleService-Info.plist`. |

## Confirmed remediation

| ID | Cause and change | Verification | State / remaining risk |
|---|---|---|---|
| P2-01 | Assistant treated public Supabase configuration as an AI provider and could send sensitive actions to the model. Provider availability now requires explicit configuration/injection; order, cart and payment actions stay on the deterministic path. | 48 focused assistant tests passed; full suite improved. | Verified locally; live AI remains untested and no paid model was called. |
| P2-02 | Banner tests keyed link rows by category ID and assigned both fixtures to hero placement. Fixtures now use banner ID and hero/inline placements. | 12 banner tests passed. | Verified locally. |
| P2-03 | Subscription widget harness omitted the app-wide saved cards provider required by checkout. Added an isolated empty card vault to the three harnesses. | 29 subscription tests passed. | Verified locally; Moyasar TEST payment remains untested. |
| P2-04 | Admin narrow customer metrics, option group height, notifications toolbar and review directory overflowed or hid controls. Adjusted responsive layout and review scrolling. | Focused layout tests and full admin suite passed. | Verified by widget tests; authenticated browser navigation remains untested. |
| P2-05 | POS print control was enabled when seller tax identity was absent. Require seller identity and order ID. | POS print tests passed in the full admin suite. | Verified locally; OS printer and fiscal deployment remain untested. |
| P2-06 | Invitation, notification pagination, gallery and sidebar test fixtures targeted obsolete controls/routes while the current implementation uses an Edge Function, modal channel details, and a More destination. Updated fixtures against current behavior without changing access gating. | Focused sets and full admin suite passed. | Verified locally; live role authorization remains untested. |
| P2-07 | Preview authentication state could report a real customer session. Preview mode now always reports guest to shared session checks. | Preview isolation and notification routing focused set: 23 passed. | Verified locally; browser preview login paths still need authenticated TEST review. |
| P2-08 | Orders list had refresh on route return but no pull gesture. Added a refresh indicator and always-scrollable list. Search and catalogue tests assumed obsolete request counts and filter behavior; updated their assertions to match the current batched review read and local filter. | Orders/search focused set: 19 passed; home and catalogue focused sets passed; customer full suite now has one failure. | Verified locally; live order lifecycle remains untested. |

## Open release blockers

1. **AUD-001 P0:** Migration versions 222, 223, 262 and 263 collide. Official Supabase CLI v3.4.0 was installed in ignored `.tools/` after verifying the published SHA-256. The current `SUPABASE_ACCESS_TOKEN` cannot authenticate to the Management API; ledger reconciliation is pending a valid `database_read` token. Do not rename applied migrations or use `migration repair` yet.
2. **AUD-002 P1:** Customer suite still has 1 failure: migration versions 222, 223, 262 and 263 collide. The remaining 43 TEST integration cases are skipped. No green customer release gate yet.
3. **AUD-004 P1:** 43 customer and 5 admin integration tests remain skipped for TEST schema exposure, dedicated users or invite token. No authenticated RLS/CRUD/payment/end-to-end checks were performed. The user will provide local `.env.phase2.local` with read-only management token and TEST accounts.
4. **Android/iOS:** Android artifacts and release onboarding run are verified, but the customer suite and live TEST flow are not green. Firebase mapping upload remains pending and `com.example.new_coffee` requires an approved commercial ID. iOS requires macOS/Xcode and the missing Firebase plist. No production deployment occurred.

## Release artifacts and limits

- Admin Web release bundle: `app/admin_app/build/web` (built after Phase 2 changes). A local browser showed the sign-in screen; no TEST credentials were entered.
- Android APK: `build/app/outputs/flutter-apk/app-release.apk` (80,765,515 bytes), SHA-256 `34FB51F91D1CCFAC704035FF947883F38487CB4A2811BA5CAD70004DF99CECB7`.
- Android AAB: `build/app/outputs/bundle/release/app-release.aab` (78,047,056 bytes), SHA-256 `D51C97680FFE8C9A89E09FE9C0AA65DDFC369CA958C4E214140A6034B52D2A95`. Final rebuild log: `.tmp/phase2-android-release-final.log`.
- Release APK verifies with APK Signature Scheme v2, one `New Coffee` RSA 2048 signer. Manifest: `com.example.new_coffee`, version `1.0.0` / code `1`, min SDK 24, target SDK 36, `arm64-v8a`, `armeabi-v7a`, `x86_64`.
- The final release APK installed and launched on `emulator-5554` (Android API 37), with a live process after eight seconds. Screenshot `.tmp/phase2-release-final.png` shows the onboarding screen. Authenticated app journeys await TEST accounts.
- Crashlytics mapping file `build/app/outputs/mapping/release/mapping.txt` was retained (22,961,450 bytes). Upload must be done to a verified Firebase project before a production release.
- Backend: HTTP health only; no schema or data consistency claim.
- No production, shared-data, payment, email, or AI write was sent.

The customer UAT package must wait for the open gates above. Source changes and prior Git modifications were preserved without reset, checkout or clean.
