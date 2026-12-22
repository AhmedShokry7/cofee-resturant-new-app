# Customer iOS CI status

**Updated:** 2026-12-22 UTC

## Workflows

- `.github/workflows/ios-unsigned-release.yml` builds the root Customer Flutter
  app on the `codex/backend-final-closure` branch. It uses Flutter 3.50.4,
  the macOS 26 Intel hosted runner, and Xcode 26.6, builds Release without
  signing, verifies
  `build/ios/iphoneos/Runner.app`, and uploads a ZIP plus complete command logs.
- `.github/workflows/ios-signed-ipa.yml` is manual and separately prepares a
  manually signed App Store IPA. It uses the protected `ios-app-store`
  environment and consumes Apple signing material only from environment
  secrets. It is not an upload to App Store Connect.

## Dependency resolution

- The checked-in `pubspec.lock` is installed with `flutter pub get
  --enforce-lockfile`.
- Flutter 3.50.4 is a published stable release with Dart 3.14.4; the lockfile
  requires Flutter 3.47.0+ and Dart 3.14.0+.
- The iOS Xcode project already links
  `FlutterGeneratedPluginSwiftPackage`. The 18 native-build iOS plugins
  resolved from the lock were inspected; each has an iOS/Darwin
  `Package.swift`. `path_provider_foundation` declares `native_build: false`.
  The source tree,
  pubspec, and lockfile contain no `card_flutter` package.
- No CocoaPods manifest or lockfile exists. The build uses the project’s
  existing Swift Package Manager integration. Flutter can fall back to
  CocoaPods for a plugin without SwiftPM support, but the currently resolved
  iOS plugin set does not need that fallback.
- Xcode `Package.resolved` was absent before the first hosted build. The
  unsigned workflow uploads the resolved file as a bootstrap artifact. Commit
  that file at
  `ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`
  before treating subsequent builds as dependency-locked or running the signed
  workflow.

## Secure configuration for signing

Create environment `ios-app-store`, then add these values there:

- Variables: `APPLE_TEAM_ID`, `MOYASAR_LIVE_PUBLISHABLE_KEY`.
- Secrets: `IOS_DISTRIBUTION_P12_BASE64`,
  `IOS_DISTRIBUTION_P12_PASSWORD`, `IOS_APP_STORE_PROFILE_BASE64`, and
  `IOS_NOTIFICATION_PROFILE_BASE64`.

Use an App Store distribution profile for `com.newcoffee.customer` and a
separate profile for `com.newcoffee.customer.NotificationService`. The
certificate and profiles are decoded only into the ephemeral hosted runner and
removed during cleanup. No App Store Connect API credential or privileged
backend key is used by these workflows.

## Cloud verification

- `actionlint` 1.7.12 validation: passed for both workflows.
- Unsigned hosted release: pending.
- ZIP artifact and resolved package file verification: pending.
- Signed IPA: intentionally not run until the protected environment is
  configured.
