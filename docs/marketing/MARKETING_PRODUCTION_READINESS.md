# Marketing readiness

Status: **development work in progress; not production ready.** The operator confirms that the configured database is still under development. No marketing migration was applied during this work.

## Verified in this workspace

- The admin marketing workspace exposes eight primary destinations. The focused workspace suite passed (8 tests), including all destination render paths, campaign builder/details, audience rules, calendar views, and automation canvas.
- The updated marketing workspace and focused test analyze with no issues, and the latest admin release web bundle built successfully.
- Customer-app first-party events are wired for app opens, category/product views, cart changes, accepted checkout submission, and notification opens. The recorder is best-effort and cannot block ordering; direct analysis passed with informational lints only.
- The migration source includes segment, analytics, provider metadata, workflow and cart-recovery foundations. A database trigger records completed orders as verified server-side purchases.
- Extracted registration, completed-order, and coupon trigger functions inserted expected events in a synthetic PostgreSQL 17 test fixture; this is not a full Supabase migration test.

## Not verified against a running database

- The migration has not been applied or executed against PostgreSQL. Remote project identity, migration ledger, backup/recovery safeguards, RLS behavior, function permissions, and trigger execution remain unverified.
- The local Supabase CLI could not be run successfully in this environment. Do not infer a production or development link from cached files alone.
- Root customer-app analysis could not be completed in the current environment because its package cache points outside the accessible workspace and an offline dependency restore is missing development packages.

## Remaining runtime work

- Workflow and recovery workers, provider OAuth/adapters, delivery/publishing, live ad management, content/media publishing, end-to-end attribution, and a nested/RFM audience pipeline are not available yet. Segment rules currently support a flat list combined by a single AND or OR operator.
- Real provider credentials, sender identities, webhook URLs, platform approvals, and legal consent configuration must be supplied by the owner before external delivery can be enabled.
- Browser and visual QA of the admin workspace has not been completed.

## Safe next verification sequence

1. Confirm the Supabase project reference in the CLI matches the intended development project and inspect its migration ledger.
2. Confirm a restorable development backup/snapshot and run the additive migration against that project only.
3. Verify schema objects, grants, RLS, event RPC, completed-order trigger, and analytics RPC with development data.
4. Run customer-app regression tests and browser visual QA, then record evidence in `MARKETING_TEST_RESULTS.md`.

Do not activate customer messaging or spend advertising money using this build.
