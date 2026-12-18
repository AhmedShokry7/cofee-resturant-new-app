# Release artifacts — 2026-11-30

All artifacts are local build outputs. Nothing was uploaded or deployed.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Android release APK | `build/app/outputs/flutter-apk/app-release.apk` | 80,765,515 bytes | `A5BF26F2606DA4A4009937D22D7D326A8A52A1752780BE97DCB3C0FE35000F40` | `apksigner`: verified, v2 true, one signer; `aapt`: `com.example.new_coffee`, version 1.0.0 code 1, min 24, target 36, compile 36; `zipalign -c -P 16 -v 4` passed; all 12 native libraries inspected by NDK `llvm-readelf`, with PT_LOAD minimum alignment >=16,384 bytes |
| Android release AAB | `build/app/outputs/bundle/release/app-release.aab` | 78,047,056 bytes | `9F85945CDE083511D3B5A6341A92A54C7C26889D935A21D82225D39DA6C8266B` | Gradle `signReleaseBundle` and `bundleRelease` succeeded; no store upload |
| Admin Web release | `app/admin_app/build/web` | 54,882,142 bytes total | Main JS: `F5216F3A9E32339D9E8B607BF539881934AEC8EC46C70D1D28788F97A2846053` | Earlier `flutter build web --release --no-pub` succeeded; subsequent rebuild stalled without output and was interrupted. Existing artifact may predate latest map/banner fixes; no hosting/deployment |

Android build command: `gradlew.bat assembleRelease bundleRelease -x uploadCrashlyticsMappingFileRelease --offline`. Crashlytics mapping upload was deliberately excluded. The 16 KB APK ZIP and native ELF alignment checks passed. The APK/AAB are **not production approved** because the package ID is `com.example.new_coffee`, version is still 1.0.0+1, and release device install/launch is unverified.

Admin build log: `.tmp/phase5-admin-web-build.log`. Android build log: `.tmp/phase5-android-release-build.log`. Test/build logs under `.tmp` are local ignored evidence and are not committed.

The web output contains `flutter.js.map` (58,794 bytes); no `main.dart.js.map` was listed. A private-secret scan checked 8 configured secret candidates against 4 artifacts and found no matches; values were never printed. Hosting headers/cache/source-map exposure were not tested because the bundle was not deployed. `main.dart.js` is 10,553,209 bytes. Later map attribution and banner overflow fixes were not confirmed in a newly built web artifact. A rebuild attempt produced no output and was interrupted; repeat the build before release.

## Updated customer Android artifacts — 2026-12-07

These local artifacts include the subsequent customer UI/accessibility, reservation localization, and assistant typing-motion changes. The earlier rows above document the 2026-11-30 candidate; they were superseded locally by these rebuilds.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Android release APK | `build/app/outputs/flutter-apk/app-release.apk` | 81,060,491 bytes | `564AB8A3EA2B0042F71C0E5F7ED1393EA951208CA17DCFDA5BBB389D0B9A63F1` | `apksigner`: v2 true, one New Coffee release signer; `zipalign -c -P 16 -v 4` passed |
| Android release AAB | `build/app/outputs/bundle/release/app-release.aab` | 78,690,336 bytes | `30893C9D99FA539AE1C7719CC5D7644E91E0AA79826ACFA28919F27E2193363F` | `jarsigner -verify` passed with the configured self-signed upload certificate; no upload |

The artifacts above were rebuilt once more after the final Arabic reservation-count wording change. These hashes supersede the preceding customer artifact hashes; both remain local and were not uploaded.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Android release APK | `build/app/outputs/flutter-apk/app-release.apk` | 81,060,491 bytes | `6413898B295F46CF73821BE906B25625EBC2152A5B0C05C8B3337E7A5B691C6D` | `apksigner`: v2 true, one configured New Coffee signer; `zipalign -c -P 16 -v 4` passed |
| Android release AAB | `build/app/outputs/bundle/release/app-release.aab` | 78,692,022 bytes | `8A10B90937392D638ADD446D3A00AE69B4D52AB6B6860D3768622F16C318DE6E` | `jarsigner -verify` passed; configured certificate is self-signed; no upload |

Final rebuild durations were 161.3 seconds for APK and 77.5 seconds for AAB. The package ID and device verification limits above still apply.

## Customer order refresh recovery build — 2026-12-07

This later build includes the Orders stale-snapshot recovery fix in `ARCH-04`; these hashes supersede all prior local customer artifact hashes.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Android release APK | `build/app/outputs/flutter-apk/app-release.apk` | 81,060,491 bytes | `609579F57885EF19C67372288DA1D98E0483120F96BC1E09A9D68A1B1F5995F1` | `apksigner`: v2 true, one configured New Coffee signer; `zipalign -c -P 16 -v 4` passed |
| Android release AAB | `build/app/outputs/bundle/release/app-release.aab` | 78,687,242 bytes | `19E1E0D2908BAE93936F33D711D7C5DBA0E54133F80955ADEFCF5A01B0813CFF` | `jarsigner -verify` passed; signer certificate is self-signed; no upload |

Rebuild duration: APK 284.3 seconds and AAB 67.6 seconds. APK/AAB builds are local verification only and do not establish release device behavior or production readiness.

Flutter `--analyze-size` for an arm64 release reported 31.3 MB compressed APK, with 23.14 MiB in the native library tree and 5.46 MiB in Flutter assets. The size-analysis JSON is `C:\Users\Ahmed\.flutter-devtools\apk-code-size-analysis_02.json`. These builds do not change the earlier production-readiness limits: the package ID is still `com.example.new_coffee`, and device launch/install and store upload were not performed.

## Dynamic theme runtime milestone APK — 2026-12-07

This local APK includes the typed theme v3 reader, Modern palette and initial customer component variants, plus `DesignMotionScope` integration for assistant loading and payment-success feedback.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Android release APK | `build/app/outputs/flutter-apk/app-release.apk` | 81,060,491 bytes | `123305647292305FFCEC049F062F3929DC6C330D283FC65BE9358057F485C516` | `apksigner`: v2 true; one New Coffee signer (certificate SHA-256 `8fbf66bdf40b7570cb4089081c819ccf2c170ae6d02ef762dfa531af32c8b044`); `zipalign -c -P 16 -v 4` passed |

Build duration was 228.9 seconds. This milestone verifies a local APK only; the AAB has not been rebuilt after the theme work, and device installation/launch, store upload, and production configuration remain unverified.

## Dynamic theme visual scale milestone APK — 2026-12-07

This local APK additionally includes customer radius/spacing theme application, Modern preset component defaults, rounded-square category tiles, editorial product-card layout and the Modern checkout summary surface.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Android release APK | `build/app/outputs/flutter-apk/app-release.apk` | 81,076,875 bytes | `89D839FC09D9495AA45080293FDC515292948F7684979AD3B19BF477CF2E8395` | `apksigner`: v2 true, one New Coffee signer (certificate SHA-256 `8fbf66bdf40b7570cb4089081c819ccf2c170ae6d02ef762dfa531af32c8b044`); `zipalign -c -P 16 -v 4` passed |

Build duration was 148.9 seconds. The AAB remains from the earlier ARCH-04 build and does not include this source. This local APK has not been installed or launched on a device; package id remains `com.example.new_coffee`, and no store upload occurred.

## Loyalty redemption feedback APK — 2026-12-07

This local rebuild includes reward-specific redemption progress, its localized status text, and the existing one-spend guard. SQL rate-limit migrations are source-only and are not part of the APK.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Android release APK | `build/app/outputs/flutter-apk/app-release.apk` | 81,076,875 bytes | `BADE92FA8EF0B714FA9C8C2B6EBE5A8AC7F5F196B4D838C912569451D707EBE5` | `apksigner`: v2 true; one New Coffee signer (certificate SHA-256 `8fbf66bdf40b7570cb4089081c819ccf2c170ae6d02ef762dfa531af32c8b044`); `zipalign -c -P 16 -v 4` passed |

Build duration was 169.6 seconds. APK was not installed or launched; package id remains `com.example.new_coffee`, and no store upload occurred. The AAB is still stale.

## Reduced-motion loyalty correction APK — 2026-12-07

This later build includes the reduced-motion redemption label and constrained busy-state pill that resolved a 4px RTL/LTR row overflow in the widget regression.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Android release APK | `build/app/outputs/flutter-apk/app-release.apk` | 81,076,875 bytes | `ACF9D25AECDAF477C727CF77336EDE8B36D52961B5115BA8C2589C70E31503B8` | `apksigner`: v2 true; one New Coffee signer (certificate SHA-256 `8fbf66bdf40b7570cb4089081c819ccf2c170ae6d02ef762dfa531af32c8b044`); `zipalign -c -P 16 -v 4` passed |

Build duration was 291.1 seconds. A Gradle process sample during the build showed about 4.0 GiB resident memory; this is host build evidence, not an app runtime measurement. APK was not installed or launched; package id remains `com.example.new_coffee`, no store upload occurred, and the AAB remains stale.

## Cart quantity motion and accessibility APK — 2026-12-07

This current APK includes 48dp accessible cart quantity controls, localized labels, live count semantics, reduced-motion-aware count changes and the narrow-layout line-price fit regression fix.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Android release APK | `build/app/outputs/flutter-apk/app-release.apk` | 81,076,875 bytes | `A911C100F182A033E1667659102E725ED25BC8A0FEA8B7B9B18CA074FDE66FC9` | `apksigner`: v2 true; one New Coffee signer (certificate SHA-256 `8fbf66bdf40b7570cb4089081c819ccf2c170ae6d02ef762dfa531af32c8b044`); `zipalign -c -P 16 -v 4` passed |

Build duration was 154.2 seconds. APK was not installed or launched; package id remains `com.example.new_coffee`, no store upload occurred, and the AAB remains stale.

## Current Admin Web engineering bundle — 2026-12-07

Built the current Admin source into an isolated output directory so the earlier release artifact was preserved. This verifies compilation and the configured Pages base path only; no deployment or authenticated browser flow was performed.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Admin Web release bundle | `app/admin_app/build/web-engineering-20261207` | 55,825,019 bytes total | Main JS (`main.dart.js`): `FCBCE3D4A4D69BA4C037A1A315CD5E5632D401FF7C760BD335AAE299D96903F9` | `flutter build web --release --no-pub --no-wasm-dry-run --base-href=/cofee-resturant-new-app/admin/` succeeded in 101.9 seconds; `main.dart.js` exists; `index.html` base href matches. A local scan compared five non-public `.env` values (each at least 12 characters) against all 67 output files and found zero matches; values were not printed. |

The bundle is not deployed. Hosting headers/cache/source-map exposure, authenticated workflows, Supabase authorization, and browser accessibility were not exercised.

## Admin startup-log redaction rebuild — 2026-12-07

This subsequent isolated build includes the Admin startup and uncaught-error logging fix. It supersedes the preceding Admin Web bundle as the latest local compilation artifact.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Admin Web release bundle | `app/admin_app/build/web-engineering-20261207-redacted` | 55,825,049 bytes total | Main JS (`main.dart.js`): `5BEDA5C51EA550DF5D43E3B2566D3160ACAF8E1648864DBAE5C9D60FEAB33CC4` | `flutter build web --release --no-pub --no-wasm-dry-run --base-href=/cofee-resturant-new-app/admin/` succeeded in 81.4 seconds; the base href matches. Five non-public `.env` values (minimum length 12) were compared against 67 bundle files with zero matches; values were not printed. |

No deployment or authenticated browser workflow was performed. Hosting headers, runtime Supabase authorization, and browser accessibility remain unverified.

## Current Admin POS log-privacy rebuild — 2026-12-07

Rebuilt after removing sensitive order, customer, and cash-shift values from debug-gated Admin POS logs. This isolated output preserves the previously recorded artifacts.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Admin Web release bundle | `app/admin_app/build/web-engineering-20261207-privacy` | 55,825,050 bytes total | Main JS (`main.dart.js`): `5BEDA5C51EA550DF5D43E3B2566D3160ACAF8E1648864DBAE5C9D60FEAB33CC4` | `flutter build web --release --no-pub --no-wasm-dry-run --base-href=/cofee-resturant-new-app/admin/` succeeded in 74.7 seconds; the base href matches. Five non-public `.env` values (minimum length 12) were compared against 67 bundle files with zero matches; values were not printed. |

No deployment or authenticated browser workflow was performed. Hosting headers, runtime Supabase authorization, and browser accessibility remain unverified.

## Latest Admin Web bundle after Theme Studio auth fix — 2026-12-07

This local Web bundle includes the fix for isolated Theme Studio previews that previously failed to catch provider `ProviderNotFoundException`. The Admin suite after the change passes **1,669, skips 5, fails 0**. This verifies local Web compilation and artifact contents only; no deployment or authenticated browser workflow was performed.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Admin Web release bundle | `app/admin_app/build/web-engineering-20261207-auth-fix` | 55,825,050 bytes total | Main JS (`main.dart.js`, 10,969,799 bytes): `8B6F329C2550ED6158FB06DB57FBCA1D48E0CE6DFE6562137A34320FD43C2AF1` | Release build succeeded in 328.2 seconds with `/cofee-resturant-new-app/admin/` base path. All 67 files scanned against 5 non-public `.env` candidates (minimum length 12), with zero matches; candidate values were not printed. |

The release build in the shared working directory twice reached `compileReleaseJavaWithJavac` with a dev-only `integration_test` reference reintroduced into `GeneratedPluginRegistrant.java`; Flutter Gradle correctly excludes that dev plugin from release classpaths. To prevent the shared generated file from being rewritten by another Pub refresh during compilation, a temporary source snapshot was built in `.tmp/admin-release-snapshot-20261207` with the normal release command; its release registrant omitted `integration_test` and the build completed in **990.3 seconds**. The verified APK was copied to `.tmp/admin-release-current-20261207.apk`. The 2.09GB source/build snapshot remains in `.tmp` because automatic filesystem review rejected its removal; no cleanup retry was made.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Admin Android release APK | `.tmp/admin-release-current-20261207.apk` | 106,636,768 bytes | `36DFA48FDBC384C5447EA8C5094B7D4E607A4DD3D85BE4BC4FEA0FFD4F61C6D7` | Isolated-source `flutter build apk --release` succeeded. `apksigner verify` and `zipalign -c -P 16 -v 4` passed. Zero matches for 5 non-public `.env` candidates (minimum length 12). Signer is the Android debug certificate (SHA-256 `01b18e40d67467d10d524a8846039e66b0d26bb67b7ea87fd214aa8b16a2e3d8`), not store-ready. |

The previous APK remains preserved at `app/admin_app/build/app/outputs/flutter-apk/app-release.apk`, 106,292,612 bytes, SHA-256 `C78064FD6C44A043D4ABF80BECCE44EB29A0AD1D109A485D6CA91BC972202CE4`. No APK was installed/launched or uploaded. The isolated build used the current Admin source at snapshot time; hosting headers/cache and source-map exposure, authenticated workflow, Supabase authorization, and browser accessibility remain unverified. The current Web bundle is not deployed.

Hosting headers/cache and source-map exposure, authenticated workflow, Supabase authorization, and browser accessibility remain unverified. The current Web bundle is not deployed.

## Current customer Android release APK — 2026-12-07

This local APK contains the current customer source, including session cleanup when account classification fails. Build compilation succeeded; signature and alignment were checked. It was not installed/launched, the AAB remains older, and iOS was not built from this Windows environment.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Customer Android release APK | `build/app/outputs/flutter-apk/app-release.apk` | 81,388,171 bytes | `E07462E2F004FB5CF3034AB2CA26DDAC7EE4C81EB7C484299F96ED1D21088F5E` | `flutter build apk --release --no-pub`; 587.4 seconds. `apksigner verify --print-certs` passed; signer certificate SHA-256 `8fbf66bdf40b7570cb4089081c819ccf2c170ae6d02ef762dfa531af32c8b044`. `zipalign -c -P 16 -v 4` passed. |

Previous APK was preserved at `.tmp/customer-release-pre-refresh-20261207.apk`. No store upload occurred. The AAB is stale, the APK has not been installed or launched, and device/runtime behavior remains unverified.

## Customer Android App Bundle for the requested running build — 2026-12-07

Built once to finish the already-running release task. Subsequent local security and lifecycle fixes postdate this artifact, so it is preserved for the requested build verification but is stale against the current working tree. Further APK, AAB, and Web release builds are paused until meaningful engineering implementation milestones are complete.

| Artifact | Path | Size | SHA-256 | Verification |
|---|---|---:|---|---|
| Customer Android App Bundle | `build/app/outputs/bundle/release/app-release.aab` | 78,874,789 bytes (75.2 MB) | `11A67B183502F30152C188A0EAEB0A591690F019A2E76D6A687B15C65255C538` | `flutter build appbundle --release --no-pub --dart-define-from-file=.env.flutter.json` succeeded in 659.2 seconds. Reverified against the current file: SHA-256 matches and `jarsigner -verify` exits 0 with `jar verified`. It also reports a self-signed signer/no trusted chain, no timestamp, and 636 JarFile-versus-JarInputStream signature-entry consistency warnings (primarily BUNDLE-METADATA plus META-INF/MANIFEST.MF); this is not store-signing verification. The original eight private key/token/password candidate scan across five environment files had zero matches. Candidate values were not printed. |

The previous AAB was preserved at `.tmp/customer-release-pre-refresh-20261207.aab` (78,841,046 bytes; SHA-256 `C5D317F1116B0D5B2BCFFB5DAE6AC6E2643038548CC67A8344E9D94435A02B00`). The bundle has not been uploaded or installed; the corresponding current APK has not been installed/launched. Rebuild only after the implementation milestone stabilizes.
