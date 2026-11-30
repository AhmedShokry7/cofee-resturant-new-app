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
