# Final deployment checkpoint · 2026-12-23

Resume from this file. Do not repeat the Customer/Admin suite, initial SQL passes, initial build, checkout audit or credential attempts. The latest committed and pushed source is `04fa53970cd1f710daf8831b23ad9a128bafd508`. The immediately preceding implementation commit is `84a34c96adf5b96fff7aa71b206590077361ad7c` on `codex/backend-final-closure`. Confirm local and remote hashes before continuing.

## Priority and access state

The user has authorized non-destructive changes on production project `webzzasosevzymftgszn`, waived the backup requirement and reiterated preservation of existing data. No Production migration, function deploy, ledger write, payment, order or refund has happened.

The latest `.env` access token now authenticates CLI project listing and confirms `webzzasosevzymftgszn`, Seoul region, PostgreSQL 17.11, ACTIVE_HEALTHY. `migration list --remote` succeeds with a 527-row remote versus 592 recognized local. One `db push --dry-run` was stopped by CLI error `DbPushMissingLocalError`: 21+ remote IDs have no recognized local files, including short suffix versions and legacy names. The CLI suggests migration repair, which would alter the production ledger and mask provenance. No repair, migration, or Edge deploy was attempted. The connector remains unavailable.

## Last observed source and CI

The complete Customer and Admin suites were started exactly once with `flutter test --no-pub --concurrency=2`. Session limits required stopping the runners. At interruption Customer showed 1,436 passing and 44 skipped. Admin showed 559 passing. These are **partial runs, not suite passes**. The one-shot production Admin web build succeeded against its recorded snapshot, but finished after two Admin source files changed. The preserved zip is explicitly pre-final and is not final release evidence.

Local evidence is retained under ignored `.tmp/closure23/` and `.tmp/recover22/`. No logs there contain required production credentials. The complete 598 migration replay and extended SQL sweep were started on isolated PostgreSQL. The last observed lines were 69 SQL contract passes and 34 migration applications in the tail. Both runners were stopped on request. The replay is **incomplete and must be rerun once** to completion after the planned changes below.

Verified before interruption:

- The distinct read-only SQL/payment notification contract passed. Forced notification-write failure left the order and payment writes intact. The paid notice occurred once on replay.
- The isolated HR remote-shape test passed without copying employee, Auth or Storage rows. The isolated HR concurrency test passed 6 checks and cleaned its synthetic rows.
- The original Deno suite on the then-pushed source passed **477/477** with Edge type checks. CI initially exposed a nondeterministic `esm.sh/tslib` lock hash mismatch. The Assistant SDK now uses the pinned npm artifact. The targeted Deno run passed **98/98**. New CORS boundary tests then showed 405 gaps. The correction is committed but requires a fresh targeted test. The GitHub run for `84a34c96` subsequently passed Deno tests and type checks.
- Production DB anonymous catalog limit-zero reads returned 200. OPTIONS probes found 405 in verification, refund, card and Assistant paths. Handler changes adding authenticated CORS preflight support are committed but the targeted test had not yet been run on that exact pushed revision.
- Exact GitHub integration settings show no `ios-app-store` environment or signing credentials. No production APK, AAB or signed iOS artifact is available. Existing unsigned iOS artifacts are from an earlier commit.
- Provider sandbox secrets and an isolated hosted staging DB are absent. No provider payment was mocked as real success.

## Reconciliation artifacts

`FINAL_DEPLOYMENT_MIGRATIONS.csv` has 192 uncommitted candidate or alias rows. `FINAL_DEPLOYMENT_RPCS.csv` compares production PostgREST inputs with local RPC definitions and application callers. It has 607 matching input-name rows, 13 overload reviews and caller-referenced missing endpoints. The comparison is a discovery aid, not a deployment manifest. `FINAL_DEPLOYMENT_SMOKE.csv` contains public read and OPTIONS observations, including the discovered CORS failures. Historical hosted observations are in `PURCHASE_CONTRACT_MATRIX.md`, `PURCHASE_LEDGER.csv`, `PURCHASE_ROUTINES.csv` and `PURCHASE_EDGE.csv`.

Never replay 192 migration files. Reconcile each candidate against the current production ledger and exact installed object. Preserve alternate IDs and deployed versions.

## Dependency ordered deployment candidates

1. Refresh production identity, complete migration ledger, read-only object signatures, grants, policies, triggers, indexes, cron state and deployed Edge bundle hashes. Confirm which candidates already exist. Resolve alternate AI and coupon migration versions from current function definitions before creating any object.
2. Branch identity and shared database dependencies: coupon branch report scope, public bundle invoker/grants, pickup slot qualification and branch pricing inputs.
3. Realtime: revision feeds for order items, delivery, inventory, catalog, Customer shell and subscriptions. Keep existing publication members unchanged. Publish no private profile, order or employee row. Verify Delete and cascade behavior with actual policy-limited sessions.
4. Role delegation guard and pickup/private function boundaries.
5. Customer phone and profile writes. Before applying check Auth trigger ownership/permissions, deployed phone shape, uniqueness and current conflicting verified phones. Migration adds a partial unique verified phone index.
6. Checkout and coupon breakdown: read-only coupon projection, Admin payment mutation fence, intent/finalization holds and coupon/cart repricing. Validate aliases `20261221133000` versus `20261221191235` first.
7. Only after verified definitions and a successful complete isolated replay, test each forward migration independently with a short lock timeout. Keep recovery and callback paths working. Read back every affected definition and privilege. Never use db push or reset.
8. Deploy Edge recovery consumers before producers. Reconcile current versions and method routing first. Expected project config flags are documented in `supabase/config.toml`. Shared Moyasar imports require rebuilding every affected live consumer.
9. Repeat read-only schema/ledger checks, test non-financial smoke only, confirm no new transactions, run provider journeys only in an isolated Moyasar sandbox and release clients built from the verified commit.

### Candidate Edge Function release set

`moyasar-verify-payment`, `moyasar-webhook`, `moyasar-reconcile`, `moyasar-settlement-reconcile`, `moyasar-admin-status`, `moyasar-prepare-payment`, `moyasar-charge-saved-card`, `moyasar-refund-order`, `moyasar-partial-refund`, `moyasar-save-card`, `moyasar-delete-card`, `admin-ai-agent`, `ai-assistant`, `admin-ai-learning-worker`, and `admin-ai-learning-dispatcher`. This list includes paths added or changed during recovery. Deploy only bundles proven different from the exact live version. Keep the AI scheduler disabled and do not seed production.

### Forward SQL recovery set

Coupon, pricing and payment candidates include `20261207192800`, `20261221133000` or a verified forward replacement, `20261222073903`, `20261222210000`, `20261222211000`, and `20261222212000`. Also check `20261207192700` and `20261213110000` against installed objects.

New checkout infrastructure candidates are `20261223113000`, `20261223114000`, `20261223120000`, and `20261223121000`. Realtime and Admin/HR candidates are listed individually in the CSV. Validate their preconditions before use. The Admin pickup and legacy Edge function boundaries now require explicit grants. The phone migration needs future Auth events for the profile verification projection.

## Exact next actions

1. In a fresh turn, read this checkpoint and check `git status`, local/remote hashes, the latest GitHub run and whether any verified local database process remains. Do not restart the full UI tests or builds.
2. Run the targeted Deno tests once for the new preflight implementation and the exact shared Edge module tests changed since 477/477. If they pass, record CI link and result.
3. Finish or rerun `tools/db_replay/replay.ps1` once on its own clean isolated port and fresh path with `-CapturedHostedStateFixture $true -AllContracts`. Record all test lines and explicit skipped/blocked proposals. Do not use a production connection string.
4. Complete the local RPC/schema reconciliation against a fresh production read-only definition snapshot once a valid authenticated, read-only path is restored. Never request or print its token.
5. Do not deploy until alternate versions and every migration anchor are resolved against current Production and all isolated tests pass. Then apply verified migrations in the order above and deploy only changed Edge versions. Report exact applied IDs and versions.

**Decision remains NO-GO.** Production release, full suite passes, sandbox payments, production builds and deployed Edge versions have not been verified.
