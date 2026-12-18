# Delivery Management Discovery and Implementation

## Phase 5 — final blocker resolution (2026-12-06)

This section supersedes earlier Phase 4 test counts and unverified UI statements below.

### Completed and verified

- Restored reliable local Flutter execution by using the workspace Flutter SDK and workspace-local `APPDATA`, `LOCALAPPDATA`, and `PUB_CACHE`; shared Windows SDK/package-cache paths were inaccessible or stalled. The customer app's locked dependencies were restored with `flutter pub get --enforce-lockfile`; `pubspec.lock` remained unchanged. Flutter test/build commands now complete with bounded runs.
- Installed PostgreSQL 17.12 client utilities from the official EDB Windows binaries archive after verifying its SHA-256. `psql`, `pg_dump`, and `pg_restore` all report version 17.12, compatible with the configured PostgreSQL 17.11 service. The full installer did not launch successfully; extracting the official client binaries worked.
- Reviewed the authenticated local admin app's Delivery Orders screen. The actual screen rendered at its current desktop size without an observed overflow. The live view contained customer data, so no real-data screenshot or customer details were retained in test artifacts or this report. Operational actions were not submitted.
- Fixed desktop queue row sizing and responsive delivery layout. Sanitized fixture regression covers 390 px, 760 px, 1365 px, and 1920 px in English LTR and Arabic RTL, with long names/addresses and a populated queue. All eight layout combinations pass. Fixture workflow coverage passes for no eligible representative, manual assignment, assigned-order handover preview, failed/delivered safeguards, cash discrepancy reason, and branch timing policy.
- Fixed two verified dialog defects: status/cash text controllers could be disposed while the closing transition still referenced them; and the handover panel's cash control failed to inherit the injected fixture repository. The handover UI and cash write paths now use the injected repository in tests.
- Added sanitized mobile golden screenshots for Orders, Representatives, and Settings: [Orders](../../app/admin_app/test/features/delivery/goldens/delivery_orders_mobile_en.png), [Representatives](../../app/admin_app/test/features/delivery/goldens/delivery_representatives_mobile_en.png), [Settings](../../app/admin_app/test/features/delivery/goldens/delivery_settings_mobile_en.png). They contain synthetic fixture data only.
- Delivery source and its focused widget tests analyze with **no issues**. Delivery widget suite: **8 passed**. Full admin suite: **1,635 passed, 5 skipped, 0 failed** on the final run against the repaired desktop source. The run also caught a compile error in the untracked development gallery; corrected its `Expanded` child and verified all four gallery variants. Admin web release build succeeded at `app/admin_app/build/web` in **220.5 seconds**; the Flutter web WASM dry-run reported the existing `google_identity_services_web` interoperability limitation.
- Customer web release build succeeded. Customer full suite completed **1,470 passed, 43 skipped, 1 failed**; the sole remaining failure is the migration-chain guard rejecting historical duplicate versions. It identifies duplicated versions 222, 223, 262, and 263; prior ledger auditing also found duplicate timestamp groups 20261130160000 and 20261130170000. These files were not renumbered without reconciling the live migration ledger. Customer Android release build is blocked because no usable Android SDK is installed/configured.
- Installed PostgreSQL clients are available at `.tmp/postgres-tools/bin`. Existing `.tmp/phase4-backup` artifacts are **not** a valid backup: the purported dump/schema files are empty and no restore rehearsal was completed.

### Recovery, compatibility, and deployment decision

- Read-only database review identifies project `webzzasosevzymftgszn`, `main` labeled **PRODUCTION**, PostgreSQL 17.11, latest ledger version 300, and migration 301 absent. The project has no available backup or isolated branch on its Free plan. The only configured DB password is staging-named and was not used against `main`.
- No verified recovery point, full integrity-checked database backup, storage-object recovery plan, isolated restore rehearsal, or authorized non-production target exists. Migration 301 was **not applied**; no remote schema/data/permission changes were made. No real order, representative, or cash transaction was modified, and no WhatsApp message was sent.
- Repository search found no in-repository caller of the legacy two-argument status RPC; that does not establish whether external clients exist. The migration's local plan revokes the legacy authenticated overload while installing the permission-checked replacement. External deployment/API usage evidence and remote function grants remain unavailable, so runtime compatibility/security is unverified.
- **NO-GO remains.** Required user action: provide or establish a verified isolated non-production project/branch with a recoverable backup and restore rehearsal, and authorize that target for migration/security/concurrency tests. Do not provide secrets in chat. Do not apply migration 301 until those readiness checks and deployment authorization are confirmed.

## Phase 4 — final integration and operational verification (2026-12-06)

This section is the latest evidence and supersedes the Phase 3 statements below about the remote ledger, SQL access, backups, and current test totals.

### Authenticated UI follow-up (2026-12-06)

- Signed in to the local admin app at `127.0.0.1:8787` using the previously authorized saved test session. Read-only review confirmed the Delivery center Orders, Representatives, and Settings views render. No order, representative, policy, cash, status, or handover action was submitted. Customer-containing screen content was not saved to the repository or included in report artifacts.
- The initial overflow was traced to the delivery page content `Column` under a 375 px mobile constraint. With the local current-source debug server, the authenticated Orders view rendered and scrolled without the earlier overflow warning. A sanitized fixture regression now covers 390 px phone, 760 px tablet, 1365 px desktop, and 1920 px large desktop widths in English LTR and Arabic RTL, with long delivery addresses, names, queue data, and multiple status actions. It caught a separate 46 px section-title overflow; the title now wraps within its available width. The fixture test passes across all eight viewport/locale combinations. No real order was changed.
- Focused delivery tests pass. The complete admin suite passes: **1,595 passed, 5 skipped, 0 failed**. The authenticated debug server and responsive regression verified the actual delivery views and synthetic fixture layouts respectively. No sanitized screenshot artifact was retained, so screenshots are not claimed as deliverables. Runtime tests of assignment, cash collection, lifecycle changes, return, and handover remain limited to synthetic fixtures and have not been submitted against the production-labeled database.
- Customer dependencies were restored from the existing lockfile using a workspace-local package cache; `pubspec.lock` was not changed. The full customer suite ran: **1,440 passed, 43 skipped, 14 failed**. Failures include a test harness missing `MainCubit`, three profile tests that still expect phone changes to be written without the current OTP verification flow, a removed SplashBrandMark test API, eight subscription-page tests whose plan-selection finder no longer matches the current overview/detail flow, and the migration-chain duplicate-version guard. These require code/test-level follow-up; the full customer suite is not green.
- Flutter commands became reliable when run from the workspace-local SDK copy with workspace-local `APPDATA`, `LOCALAPPDATA`, and `PUB_CACHE`; the protected shared SDK/cache and its locks were avoided. Root and admin tests now start and finish. Full Flutter analysis still stalls, so analysis completion is not claimed. Customer release build and SQL integration tests remain outstanding.
- PostgreSQL 17.12 client utilities were extracted from the official EDB binary archive after verifying its published SHA256. `pg_dump`, `pg_restore`, and `psql` all start and report version 17.12, compatible with the project’s PostgreSQL 17 server. No PostgreSQL server was installed or started. The installer executable itself could not launch in this environment; the binaries archive worked.
- Local configuration exposes only a staging-named database password, with no verified production DB credential or isolated target. The configured Supabase ref is the production-labeled `main` project with no managed backups or restore point in the Dashboard. No backup, restore rehearsal, database mutation, or migration execution was performed. Migration 301 remains unapplied.
- Repository search still finds no in-repository caller of the legacy two-argument delivery status RPC; external client use remains unknown. Its local migration revocation therefore remains unverified and must be part of a safe compatibility transition review.

**Current decision remains NO-GO.** App-side delivery screens, responsive rendering, and the full admin suite are verified. Database recovery, isolated migration execution, customer suite/build completion, and compatibility evidence remain unresolved. Do not apply migration 301 until a verified recovery path, isolated test target, and explicit deployment authorization are established.

### Live database identity and recovery

- Read-only Supabase Dashboard and SQL Editor checks identified project ref `webzzasosevzymftgszn`, project `cofee-resturant-new-app`, database `postgres`, PostgreSQL `17.11`, user `postgres`, and branch `main` labeled **PRODUCTION**. The organization is on the Free plan.
- The dashboard overview showed the project healthy, a PostgreSQL request count of 112 and 413 total requests over the displayed last-60-minute window, and existing `core.branches`, `identity.staff_members`, and `orders.orders` relations contain records. This does not prove that customer traffic is live; the Dashboard cannot establish whether the recorded traffic and data are test, staff, or customer activity.
- The migration ledger contains **429 rows**, versions `001` through `300`; `301` is absent, and the latest recorded migration is `dashboard_top_products_by_id` (`300`). The ledger has gaps at `297`–`299`. No migration history was edited.
- The existing delivery schema is partially deployed: `delivery_assignments`, `delivery_representatives`, `delivery_branch_settings`, and `delivery_handovers` exist, each currently has zero rows, and `delivery_events` and `delivery_cash_collections` do not exist. The existing assignment status constraint only supports the earlier lifecycle states. `admin_delivery_set_status(uuid,text)` exists as a `SECURITY DEFINER` routine with an empty search path and is executable by `authenticated`; the new three-argument routine is absent. The four existing delivery tables have RLS enabled but no `pg_policies` rows. Direct table grants were not independently verified.
- Recovery is not ready: the Dashboard says Free Plan does not include project backups, shows **no backups**, and the project overview has no recent branch or backup. No isolated non-production branch is available in the project. The project’s production label alone was not used to infer customer traffic, but the observed drift, existing business records, recent requests, and lack of recovery point make a committed schema change unsafe.
- **Migration 301 was not executed.** No database data, functions, permissions, triggers, or schema were changed remotely. No credentials were entered, and no real WhatsApp messages were sent. There is no verified post-commit restore path for this project.

### Local migration correction

- Updated migration 301 to explicitly replace the legacy `delivery_assignments_status_check` with the complete lifecycle set. `CREATE TABLE IF NOT EXISTS` would otherwise leave the deployed constraint unchanged and reject new status updates.
- Added a guarded revoke for the existing two-argument `admin_delivery_set_status(uuid,text)` overload so it cannot remain callable by authenticated clients beside the new state/reason RPC.
- These are local migration edits only; their remote effects and SQL execution have not been verified against PostgreSQL.

### Current application verification

- Full admin suite: **1,568 passed, 5 skipped, 10 failed**. All delivery tests passed in this run. Nine failures are unrelated AI knowledge widget tests; the captured exceptions show decorated `ListTile` ink/background assertions and a 180 px compact-layout overflow with follow-on expectations. The tenth is `order_items_list_test.dart`, whose delete confirmation test finds two `Delete` labels. These current failures are not caused by missing Supabase test configuration; the app's public config is present. No delivery regression appeared.
- Full admin analysis: no delivery diagnostics; **11 unrelated diagnostics** remain (1 warning and 10 informational lints, including pre-existing AI knowledge, order issue, dining table, and visual editor files).
- Admin web release build succeeded at `app/admin_app/build/web`.
- Customer regression tests for checkout, address selection, delivery zones, order creation/tracking, payments, and loyalty were attempted, but compilation could not start because the customer package config references protected global cache paths and the available local cache lacks 44 dependency versions (including `material_ui 1.7.0` and `vector_graphics 1.2.3`). No customer tests completed.
- The admin app was built and the sign-in page had previously been observed, but authenticated delivery UI, RTL screenshots, responsive delivery screens, and operational workflows were not reviewed. The approved saved test credentials were scoped to the configured test project; the verified target is the production-labeled main branch, so those credentials were not entered there.

### Operational verification and release decision

- Automatic/manual assignment, branch isolation, availability/capacity, concurrent and duplicate assignment, cancellation, failure/return/completion, COD discrepancies, payment deduplication, RLS denials, and server-side customer-data handover remain unverified against a database.
- Arabic/English WhatsApp message generation and the handover model are covered by local unit tests, but no authenticated record was used and no message was sent. Provider delivery is not implemented or claimed.
- **NO-GO for database deployment and operational release.** To continue, provide an existing recoverable non-production target for these tests, or establish a reviewed recovery point and explicitly confirm that this active `main` database is the authorized development target. Do not send passwords or service-role secrets in chat. Until then, do not apply migration 301 or use saved test credentials against this target.

## Phase 3 — lifecycle completion and operational verification (2026-12-06)

### Completed in the repository

- Added delivery outcomes for `failed`, `customer_unavailable`, `customer_refused`, `invalid_address`, `returning_to_branch`, and `returned_to_branch`, with enforced transitions and required reasons. Cancellation closes the active assignment and records the event. Reassignment preserves prior assignments and requires a reason.
- Added append-only delivery events for assignment, reassignment, status changes, cancellation, and cash collection. Delivery history and collection details are surfaced in the admin workspace and order handover panel.
- Added explicit cash-on-delivery confirmation. Delivery completion alone does not mark payment paid. Exact collection records a captured transaction in the existing payment table and updates payment status; short/over collections remain logged as discrepancies with a required reason and are not posted as paid. Duplicate confirmation is idempotent only when the submitted amount and reason match. Prepaid/card orders do not show cash controls.
- Kept staff notification manual. The existing push infrastructure targets customers and their preferences; no authenticated employee delivery channel was found. The app does not send WhatsApp automatically or claim that a message was delivered.

### Verification performed

- Delivery Flutter tests: **9 passed** (lifecycle choices, cash control, and existing handover/model coverage).
- Focused Dart analysis of delivery, order detail integration, navigation, and localization: **No issues found** after fixing the handover panel's async context lint.
- Admin web release build: **succeeded**. The local app rendered its staff sign-in screen. The authenticated delivery workspace and Arabic RTL views were not inspected.
- Full admin analysis after the final lint and unused-import fixes reported **11 unrelated diagnostics** (1 warning and 10 infos); delivery has no reported diagnostics.
- The full admin run completed **1,567 passed, 5 skipped, 11 failed**. Ten failures are AI knowledge widget tests without Supabase test settings. The remaining sidebar assertion incorrectly classified the `appearance` preferences page as a database feature; its scope was corrected, and the sidebar test file then passed **7/7**. The full suite was not rerun after this correction.
- Customer checkout/address regression tests and PostgreSQL/RLS/concurrency/E2E tests have not been run. The customer app's package configuration points to a global pub cache unavailable in the sandbox; its dependencies are not present in the admin app's local cache.

### Database and environment decision

- Repository config, the E2E manifest, and stored test settings all refer to project ref `webzzasosevzymftgszn`. During read-only environment verification, the already-open Supabase Dashboard identified the project's `main` branch as **PRODUCTION**. This conflicts with the repository comment that calls the same project TEST/DEVELOPMENT. The comment is not sufficient proof that the target is safe.
- No credentials were entered into the production-labeled project. Read-only SQL queries were run in the Dashboard; no database write, migration, or notification was sent. Migration 301 remains unapplied.
- The existing Management API token could not be read through the sandboxed shell, and direct PostgreSQL/REST checks were unavailable. The remote ledger and backup/recovery readiness therefore remain unknown. Migration scripts were inspected; `tools/apply_migration.ps1` is unsafe for this migration's nested transaction as currently written, and `tools/run_migration.ps1` does not preserve whole-migration transaction boundaries.
- Before any database validation, reconcile the environment identity and use a genuinely isolated non-production branch/project. Confirm its ref in both Supabase and local config, inspect the remote migration ledger, verify backup/recovery readiness, and use a transaction-safe deployment path. If only the production-labeled project is available, obtain explicit project-owner authorization before schema changes and do not treat the earlier approval to use a test account as approval to sign into production.

**NO-GO.** The repository implementation and focused app checks are complete, but the configured Supabase ref currently resolves to a production-labeled branch, authenticated delivery review and database verification were intentionally stopped, and migration/security/concurrency/operational workflows remain unverified. Do not apply migration 301 to this target until the environment mismatch is resolved and isolated verification passes.

## Phase 2 — integration and verification (2026-12-06)

### Gap matrix and remediation

| Area | Phase 1 gap | Phase 2 result | Verification |
|---|---|---|---|
| Representative handover | No message/courier handover or audit | Added an Arabic/English order snapshot preview, Saudi/international phone normalization, WhatsApp deep link, copy fallback, Web Share API when supported, customer/representative call links, customer map link, and per-action history metadata | 3 handover logic tests plus existing model tests pass; no real message sent |
| Handover data | No registered representative phone or pickup details; payment was only order status/total | Manager-scoped delivery RPC now exposes HR phone, branch pickup details, readiness, notes, exact address snapshot/coordinates, verified captured/refunded totals, and cash due net of server-verified captured transactions | SQL inspected; not executed against PostgreSQL |
| Automatic/manual assignment | Auto assignment persisted but no immediate communication; manual dialog omitted phone/availability | Assignment behavior remains server-side; candidate dialog now includes phone, availability and workload/capacity; after manual assignment, the handover preview opens immediately; no eligible rep remains queued | UI compile/build and model tests only; no database scenario tests |
| Order management integration | Delivery existed as a separate workspace | Added an authorized delivery handover panel to delivery order details, behind `delivery.manage`, and added handover from the delivery center | Web release build succeeded; browser showed the built app’s staff sign-in screen; authenticated workspace not visually reviewed |
| Messaging claims | No distinction between opening and sending | UI labels the action as opening WhatsApp and states that sending/receipt must be confirmed manually; history records only preview/open/copy outcomes and never stores the message or customer data | Code review and logic tests; no provider receipt exists |
| Lifecycle/security | Database-only checks not exercised | Preserved branch checks, order/representative locks, capacity enforcement, unique current assignment, reassignment reasons/history, and allowed order status transitions; added branch-checked handover logging for current assignments | Static SQL review only; live RLS, concurrency, and side-effect behavior unverified |

### Changed in Phase 2

- `supabase/migrations/301_delivery_management_center.sql` — handover audit table and RPC; branch-scoped representative phone, branch pickup fields, payment verification aggregates, and COD calculation.
- `app/admin_app/lib/features/delivery/domain/delivery_handover.dart` — phone normalization, map URL validation, and localized message composition from actual order data.
- `app/admin_app/lib/features/delivery/presentation/delivery_handover_panel.dart` — preview, WhatsApp, copy, native share fallback, phone and map actions.
- `app/admin_app/lib/features/delivery/presentation/delivery_native_share*.dart` — conditional browser share implementation with non-web fallback.
- `app/admin_app/lib/features/delivery/data/delivery_repository.dart`, `domain/delivery_models.dart`, and `presentation/delivery_management_page.dart` — audit calls, phone/workload details, and immediate handover after manual assignment.
- `app/admin_app/lib/features/orders/presentation/pages/order_page.dart`, `order_page_actions.dart`, `order_detail_page.dart`, and `widgets/order_detail_body.dart`; `app/admin_app/lib/features/shell/presentation/views/admin_shell.dart` — permission-gated order-details integration.
- `app/admin_app/test/features/delivery/delivery_handover_test.dart` — phone, map, message, invalid-location, and non-cash tests.
- `app/admin_app/lib/shared/widgets/admin_filter_button.dart` and `app/admin_app/lib/features/hr/leave/presentation/pages/hr_leave_page.dart` — fixed two unrelated missing/incorrect type references uncovered during full analysis; `admin_directory_toolbar.dart` — removed one unused import.

### Phase 2 verification

- Focused analysis: **No issues found** for delivery, order-detail integration, shell, and delivery tests.
- Delivery tests: **5 passed** (3 handover cases and 2 existing model cases).
- Full admin tests: **1,563 passed, 5 skipped, 11 failed**. The failures were the existing `appearance` destination metadata assertion and 10 AI knowledge widget tests that require configured Supabase test settings; no delivery test failed.
- Full admin analysis after the safe unrelated fixes: no compile errors; **12 remaining diagnostics** (2 warnings and 10 informational lints in pre-existing AI knowledge, test/sidebar, order issue, dining table, and visual editor code). Delivery has no reported diagnostics.
- Admin web release build: **succeeded** (`app/admin_app/build/web`). A local browser load rendered the staff sign-in screen. No staff credentials were supplied, so delivery screens, Arabic/RTL in the authenticated workspace, and assignment dialogs could not be visually reviewed. No screenshot of the delivery screen is available.
- Database and backend tests: not run. This environment has no `psql`, Supabase CLI, or Docker command, and no isolated PostgreSQL service was available. Migration 301 was **not applied** to any database. No linked project identity, migration ledger, or recovery readiness was asserted.
- Follow-up SQL syntax fix: removed an extra closing parenthesis before the `ORDER BY` within `jsonb_agg` in `admin_delivery_staff_candidates()`, matching the parser error reported after the Phase 2 work. This correction has not been executed against PostgreSQL in this environment.
- Customer app and backend regression suites: not run; they cannot establish migration behavior without an isolated database. No real WhatsApp/native share message was sent.

### Remaining operational gaps and release decision

- Automatic assignment has no authorized notification channel; it persists and appears in the center, but the representative is not automatically notified. The manual action opens an operator-controlled handover.
- WhatsApp handover depends on the representative’s HR phone being a valid WhatsApp destination. Phone-number registration accuracy is not verified; an opened share target does not confirm sending or delivery.
- Delivery failure currently has no explicit customer-unavailable or return-to-branch state, and cash collection is communicated but not confirmed by a representative.
- Scenarios A–F (automatic/manual/no representative, reassignment history, completion side effects, cross-branch denial, and concurrency) remain database integration tests, not verified outcomes.

**NO-GO for production.** The app-side handover, order integration, focused tests, and release build are implemented and verified. Migration execution, database security/concurrency/lifecycle behavior, automatic representative notification, authorized visual review, and end-to-end operational delivery confirmation remain unverified. Do not apply the migration remotely until the target project, ledger, and recovery readiness are reviewed and isolated verification passes.

## Discovery

- The repository contains a customer Flutter app at the root and a separate Flutter Web admin app at `app/admin_app`.
- Customer checkout already supports delivery and pickup, resolves branch delivery zones server-side, and stores the accepted address details and coordinates in `orders.orders.delivery_address_snapshot` (`supabase/migrations/051_delivery_address_snapshot.sql`, `297_delivery_zone_polygons_priority_delete.sql`, `298_delivery_zones_for_branch_polygon.sql`).
- Orders already have a fulfillment branch, delivery zone, payment state, an existing order status state machine, and an order event log (`011_orders_01_schema.sql`). Admin order reads already enforce `orders.read` and branch scope (`186_admin_orders_payments_branch_scope.sql`).
- Staff identities and roles already live in `identity.staff_members` and `identity.staff_roles`; staff are branch scoped. The HR module is separate and was not duplicated.
- The admin app already has order management, branch zone management, localization, responsive shell navigation, and a HugeIcons catalog. No delivery representative assignment or delivery progress module existed.

## Architecture and rules

- Migration `301_delivery_management_center.sql` adds branch-specific representative eligibility, capacity, availability, branch assignment timing, and append-only assignment history in the existing `orders` schema.
- Representatives reuse active `identity.staff_members` rows and existing branch grants. No separate user table or login system was added.
- The new `delivery.manage` permission is granted to the existing manager and branch manager roles. Every RPC also checks active staff identity and the caller's branch access. Tables have RLS enabled and no direct client table grants; the admin app only calls scoped RPCs.
- The assignment engine runs at the configured order status. With exactly one active, available, branch-authorized representative below capacity, it creates an automatic assignment and an order event. With zero or multiple eligible representatives, the order remains available in the unassigned queue.
- Manual assignment locks the order and representative rows, checks branch eligibility and capacity, and requires a reason for reassignment. Prior assignment rows remain stored. Repeated same-representative assignment is idempotent.
- Delivery progress is separate from physical pickup. Confirming out-for-delivery and delivery completion also update the existing order status only when the existing `orders.status_transitions` table permits it, and add order status history. Cancelling an order closes its active delivery assignment.
- Customer name, phone, address snapshot, coordinates, payment method, payment status, and total are returned only from the branch-scoped `admin_delivery_center()` RPC to callers with `delivery.manage`.
- Branch policies are `on_accept` (default), `on_preparation`, `on_ready`, or `manual`.

## Requirements traceability

| Requirement | Implementation | Evidence / remaining gap |
|---|---|---|
| Reuse branches, zones, staff and order lifecycle | Existing schema and records reused | Existing customer checkout and admin order flows remain untouched |
| Delivery admin workspace | New Operations destination with Orders, Representatives and Settings tabs | Admin UI implemented; runtime browser review remains |
| Single eligible representative auto assignment | Database trigger and atomic assignment routine | Requires applying and testing migration on an isolated database |
| Multiple/no eligible representatives | Unassigned queue and server-side eligibility | No representative push notification channel exists in this repository |
| Branch isolation and capacity | Each RPC checks branch permission; capacity checked under row lock | SQL security tests and concurrent DB tests remain to run |
| Reassignment/history | Reason-required RPC; old assignment rows retained and shown by name | Full event timeline/report export is not implemented |
| Delivery progress | Separate progress state; gated order status changes and history | Driver confirmation is currently an admin action; there is no courier app |
| Assignment timing | Per-branch policy RPC and Settings tab | Database behavior not exercised against PostgreSQL yet |
| Customer/payment handover | Scoped RPC returns the existing snapshots and payment fields | No courier-facing channel or notification delivery verification |
| English/Arabic | New strings use existing `S` locale and RTL shell | Rendered RTL visual review remains |
| Tests | Delivery model tests added | Model tests pass; backend/RLS/concurrency/E2E tests remain |

## Changed files

- `supabase/migrations/301_delivery_management_center.sql`
- `app/admin_app/lib/features/delivery/domain/delivery_models.dart`
- `app/admin_app/lib/features/delivery/data/delivery_repository.dart`
- `app/admin_app/lib/features/delivery/presentation/delivery_management_page.dart`
- `app/admin_app/lib/features/shell/presentation/models/destinations/operations_destinations.dart`
- `app/admin_app/lib/features/shell/presentation/views/admin_shell.dart`
- `app/admin_app/lib/core/locale/app_strings.dart`
- `app/admin_app/test/features/delivery/delivery_models_test.dart`

## Validation and deployment

- Dart analysis of the delivery feature, admin shell integration, navigation destination, and localization completed with **No issues found**.
- `delivery_models_test.dart`: **2 tests passed**.
- Full admin Dart analysis completed with no compile errors, but returned nonzero for **12 existing diagnostics** in unrelated AI knowledge, order issue, dining table, and visual editor files (2 warnings and 10 infos).
- Full admin test suite ran **1,560 tests: 5 skipped and 11 failed**. Failures include AI knowledge tests without configured Supabase test configuration and the existing destination metadata assertion for `appearance`. The new delivery test passed. The destination list assertion was updated to include `delivery`; its independent `appearance` expectation still fails.
- The migration was not applied to any database. No local `psql` or Supabase CLI was available, and the shared database target was not verified in this task, so no database state was changed.
- No migration SQL integration, RLS, concurrency, supported web build, RTL screenshot review, or live handover notification test has been run.
- No delivery representative application or driver notification channel currently exists to receive assignment, reassignment, pickup, or failure notifications. Assignments are persisted and visible in the admin center, but real representative communication is not verified.

## Phase 1 release decision (historical)

**NO-GO for production.** The admin delivery center and additive migration are prepared, but deployment and production readiness require PostgreSQL migration/security/concurrency tests, a supported representative communication and progress-confirmation channel, full admin regression/build checks, and visual review in English and Arabic. Do not claim the migration is deployed until its target ledger is reconciled and the migration is applied through the approved database process.
