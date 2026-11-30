# Marketing verification results

Updated: 2026-11-30 (Asia/Riyadh).

## Verified locally

- Focused marketing workspace widget tests cover the eight primary navigation destinations, overview rendering in English, campaign status filtering, and Arabic mobile rendering. Run: `flutter test --no-pub test/marketing_hub_page_test.dart` from `app/admin_app`.
- Admin marketing workspace source and its focused test analyze without issues with the repository-local Flutter SDK.
- Admin release web build succeeded earlier in this work. A fresh local web-server render displayed the real staff sign-in page at `http://127.0.0.1:8761`.
- Customer-app marketing event sources pass direct Dart analysis with zero errors (eight informational lints in the broader analyzed set).
- In an isolated synthetic PostgreSQL 17 database, extracted purchase, registration, and coupon trigger functions inserted the expected server-authored marketing events.

## Not verified

- Latest command `flutter test --no-pub test/marketing_hub_page_test.dart` passed: 3 tests, 0 failures.
- Latest focused `flutter analyze` on the marketing workspace page and test reported no issues.
- Latest `flutter build web --release --no-pub --dart-define-from-file=.env.flutter.json` succeeded (`Built build/web`).
- Full migration application, remote project identity, migration ledger, RLS/grants, analytics RPC, and all SQL objects were not verified against the intended development project. No migration was applied.
- The isolated PostgreSQL test used minimal synthetic schemas and extracted trigger SQL; it does not prove the complete migration works in Supabase.
- Customer app Flutter tests could not be run: the available customer dependency cache is incomplete, and a prior filtered-cache Flutter test attempt crashed in SDK dependency resolution. Direct analysis is not a substitute for those tests.
- Browser visual QA of the marketing workspace is incomplete. The browser reached the actual admin sign-in page, but no authorized test account was available, so no marketing route or screenshot matrix was reviewed.
- External provider APIs, OAuth, webhook delivery, campaign dispatch, automation workers, recovery delivery, and paid advertising were not exercised.

## Visual QA evidence

See `MARKETING_VISUAL_QA.md`. There are no marketing-route screenshots yet; no screenshot is represented as approved evidence.
