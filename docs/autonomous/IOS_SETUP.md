# iOS setup — status 2026-12-24

The iOS project in `ios/` was already substantially configured by earlier
work. This session completed everything that can be done from a Windows
host without Apple/Firebase portal access, and verified the project
structure. A first real iOS build still requires macOS + Xcode (the
`flutter build ios` subcommand does not exist on Windows at all) and the
four owner-only portal steps in §3.

## 1. Already in place before this session (verified)

- Bundle IDs: app `com.newcoffee.customer`, tests
  `…customer.RunnerTests`, NotificationService extension
  `com.newcoffee.customer.NotificationService` (target fully wired into
  the project: sources, frameworks, embed-copy, Info.plist with
  `com.apple.usernotifications.service`).
- Display name "Ghem & Sohob", Google Sign-In `GIDClientID` + URL schemes
  (`com.newcoffee.customer` and the Google reversed client id).
- Usage descriptions: location (when-in-use), camera, photo library,
  motion — matching the plugins the app uses (geolocator/image_picker/
  sensors). No `local_auth` usage in the customer app, so no Face ID key
  is needed.
- `UIBackgroundModes: remote-notification`; automatic signing style;
  deployment target iOS 15.0; complete AppIcon set (incl. 1024 marketing);
  LaunchScreen storyboard; Sign in with Apple + Apple Pay merchant entry
  in entitlements.

## 2. Fixed/completed in this session

- **Entitlements were silently not applied:** all three Runner build
  configurations resolved `CODE_SIGN_ENTITLEMENTS` through
  `$(MOYASAR_CODE_SIGN_ENTITLEMENTS)`, which `Payment.xcconfig` set to
  empty. The project now points straight at `Runner/Runner.entitlements`;
  `Payment.xcconfig` carries the conventional merchant id
  `merchant.com.newcoffee.customer` and the same entitlements path.
- **Push entitlement added:** `aps-environment = $(APS_ENVIRONMENT)` in
  `Runner.entitlements`, with `development` in `Debug.xcconfig` and
  `production` in `Release.xcconfig` (the Profile configuration builds
  on Release.xcconfig, so it inherits production).
- **`ios/Podfile` created** (standard Flutter template, platform iOS 15.0
  to match the project). CocoaPods install must run on macOS:
  `cd ios && pod install`.
- **`ios/Runner/PrivacyInfo.xcprivacy` created** and wired into the
  Runner target's Resources phase in `project.pbxproj`: no tracking;
  collected data declared (name, email, phone, photos, precise location,
  purchase history — linked, not tracked, app-functionality purpose);
  required-reason APIs declared (`UserDefaults CA92.1`, file timestamps
  `C617.1`). All modified plists verified well-formed XML.

## 3. Remaining steps — owner-only portal actions

These need the owner's Apple ID / Google account; none can be fabricated
or completed from this host:

1. **Apple Developer team:** open `ios/Runner.xcworkspace` in Xcode
   (after `pod install`), select the Runner target → Signing &
   Capabilities → set the Team (automatic signing is already selected).
   This also registers the Apple Push capability and the merchant id
   `merchant.com.newcoffee.customer` for Apple Pay on first signing.
2. **Firebase iOS app:** in Firebase console project
   `new-coffee-4d196` (the id inside `android/app/google-services.json`;
   number 644544428760 — note the `GIDClientID` in Info.plist belongs to
   a *different* Google project, 496541472556, which is fine for Google
   Sign-In but is not the Firebase project), register an iOS app with
   bundle id `com.newcoffee.customer`, download
   `GoogleService-Info.plist`, place it at `ios/Runner/`, and add it to
   the Runner target in Xcode. Firebase init in the app is guarded, so
   the app runs without it — push simply stays off until then.
3. **APNs key:** Apple Developer portal → Certificates, Identifiers &
   Profiles → Keys → create an Apple Push Notifications key (.p8);
   upload it in Firebase console → Project settings → Cloud Messaging →
   Apple app configuration. (Sandbox vs production APNs is selected by
   the `APS_ENVIRONMENT` values in §2.)
4. **First macOS build:** `flutter build ios --release` (or archive in
   Xcode). Expect first-build CocoaPods/download time; fix any signing
   prompts in Xcode as they appear. TestFlight submission additionally
   needs the Apple Pay merchant registration confirmed in the Moyasar
   dashboard if Apple Pay is enabled there.

## 4. Password policy (checked and fixed, same session)

Read live via the Supabase Management API (`GET /config/auth`):
`password_min_length` was **6**, `password_hibp_enabled` **false**,
no required character classes. Actions taken:

- Server: `password_min_length` patched to **8**, read back verified.
- Client: `AuthFormRules._minPasswordLength` 6 → 8 and the localized
  message updated to "٨ أحرف على الأقل / At least 8 characters", with the
  contract test updated (a 6-character password must now be refused).
  Existing accounts are unaffected (the floor applies to new/changed
  passwords); sign-in never rejects short passwords.
- `password_hibp_enabled` (leaked-password protection) cannot be enabled
  on the Free plan — the API returns `402 entitlement_required …
  available on Pro Plans and up`. Enable it together with the Pro
  upgrade recommended in `PERF_SECURITY_AUDIT_20261224.md`.
