# Marketing verification results

Updated: 2026-11-30 (Asia/Riyadh).

## Verified locally

- `flutter test --no-pub test/marketing_hub_page_test.dart` passed: **8 tests** covering all eight primary destinations, desktop overview, campaign status filtering and detail dialog, multi-condition audience rules, month/week/day/agenda calendar modes, automation draft canvas and zoom, the three-step campaign builder, and Arabic mobile overview rendering.
- `flutter analyze lib/features/marketing/presentation/pages/marketing_workspace_page.dart lib/features/marketing/presentation/widgets/marketing_campaign_builder.dart test/marketing_hub_page_test.dart --no-pub` reported no issues.
- The latest admin release web bundle built successfully with the repository-local Flutter SDK (`flutter build web --release --no-pub --no-wasm-dry-run --dart-define-from-file=.env.flutter.json`).
- Customer app marketing event sources passed direct Dart analysis with zero errors (eight informational lints in the broader analyzed set).
- In an isolated synthetic PostgreSQL 17 database, extracted purchase, registration, and coupon trigger functions inserted the expected server-authored events.

## Not verified

- Full migration application, remote project identity, migration ledger, RLS/grants, analytics RPC, and all SQL objects remain unverified against the intended development project. No migration was applied.
- The synthetic PostgreSQL fixture is not a full migration test and does not prove Supabase RLS, grants, or compatibility with the project’s existing schema.
- Customer app Flutter tests remain blocked by the incomplete dependency cache and a prior SDK dependency-resolution crash. Direct analysis is not a substitute for those tests.
- Browser visual QA remains incomplete. The admin app renders the staff sign-in route, but the marketing workspace was not inspected after authentication. No screenshots are claimed as marketing evidence.
- External provider APIs, OAuth, webhook delivery, campaign dispatch, automation workers, recovery delivery, and paid advertising were not exercised.

## Visual QA evidence

See `MARKETING_VISUAL_QA.md`. No marketing-route screenshots have been saved yet.
