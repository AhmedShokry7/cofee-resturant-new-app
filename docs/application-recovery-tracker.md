# Application Recovery Incident Tracker

Updated: 2026-12-14 07:16 UTC

## Confirmed

- Linked project is `webzzasosevzymftgszn` (`cofee-resturant-new-app`, `ap-northeast-2`), verified against `supabase/config.toml` and Supabase project listing. Control-plane status is `ACTIVE_HEALTHY`; this does not establish Data API health.
- Missing customer content is caused immediately by PostgREST failing to acquire a pool connection: live 14 Dec 07:09 UTC logs show `PGRST003` and HTTP 504s for products, categories, brand, app settings, profile, loyalty, notifications, and push preferences. These independent reads fail together, so a single feature query, payment-method filter, auth/RLS denial, or one RPC is not the common cause.
- PostgreSQL sampling is dynamic: at 07:15:54 UTC it showed 18 client backends / max 60, 2 active, and no lock waiters; at 07:19–20 UTC it showed 4 active, 11 idle, 3 idle-in-transaction-aborted, with advisory-lock waits and blockers. Thus the global PostgreSQL connection ceiling is not reached, but lock contention is present in later samples.
- `quote_checkout` still receives repeated stale revisions: PostgreSQL logs at 07:14:58–59 UTC show `expected_revision=0 actual_revision=4` in separate PostgREST sessions. A later 07:19:50 UTC session snapshot showed PostgREST sessions waiting on advisory locks, including idle-in-transaction-aborted sessions in the blocker chain. The local cart revision migration uses a per-user transaction advisory lock. These facts make stale quote traffic and its lock contention a stronger plausible contributor to pool starvation; they do not yet prove why aborted transactions remain open or that they alone caused the cross-endpoint 504s. Logs still do not identify the originating device/app version.
- Prior read-only comparison recorded hosted `customer_moyasar_attempts` RPC 404s and payment migration/function drift. This is a separate payment recovery contract issue; it does not explain the failed catalog reads.
- Local checkout changes target the confirmed stale-revision/retry path; HomeCubit changes bound the initial content wait and stage optional reads; checkout reads are deferred. These reduce client-side pressure and improve failure handling but cannot repair the observed hosted PostgREST pool failure.
- Working tree at start: 33 modified tracked files, no untracked files; branch `codex/backend-final-closure`, HEAD `044330f651d3012319644c1b9b30e56c9fbc4a96`. Full tracked diff checkpoint: `.tmp/recovery-checkpoint-20261214-0712Z/working-tree.patch` (SHA-256 `6ED222987B98C1097717D3AD9DEF4CA668752CC6635F013CFB06177E98BDC411`), with manifest alongside it.

## Verification

- `home_cubit_test.dart`: 11/11 pass when run alone.
- `cart_page_loading_test.dart`: 4/4 pass when run alone.
- `checkout_cubit_test.dart`: 46/47 pass; `a failed checkout quote can retry the same cart safely` fails because `quoteError` is null where the new test expects `failed`. Investigate its checkout prerequisites/branch before accepting the test or changing production code.
- A combined multi-file test invocation produced a Home banner URL test failure that did not reproduce when Home ran alone; treat as cross-suite interference, not a confirmed Home regression.
- No code was changed during this audit. No migration, RLS, database, Edge Function, payment, or infrastructure changes were made. No build/install was attempted while the linked API is returning widespread 504s.

## Unresolved / blocked

- The exact hosted cause of PostgREST pool acquisition failures is not exposed by the available project-health endpoint or the sampled PostgreSQL activity. Current evidence does not justify changing limits, restarting services, terminating sessions, or altering schema/settings.
- No evidence identifies a genuinely working commit, and current repository history/worktree does not prove which source version last displayed real hosted content.
- Admin uses the same hosted project, so it is exposed to the same backend failure; no Admin runtime request was attributed in this sample.
- Controlled customer-stopped/Admin-stopped/API-baseline experiments and installed-app workflow checks remain blocked: project logs show other authenticated Dart clients are still making requests, source devices are not attributable, and no isolated staging project is available. Elevated `adb devices -l` listed two generic `sdk_gphone16_x86_64` devices, not a verifiable Pixel 10 Pro; subsequent shell checks timed out/failed to connect, so no app PID or running state was established. Do not generate additional load until the project owner correlates/halts stale clients and confirms API health.

## Next actions

1. Project owner/Supabase support: investigate PostgREST/PgBouncer pool health and internal pool wait/acquire metrics at 07:09–07:15 UTC, correlate the continuing revision-0 quote caller, and provide a safe remediation plan with validation and rollback before any hosted change.
2. Treat the database credential printed in the investigation tool output as exposed; rotate that credential through the project owner and replace local secret copies. The value is intentionally not recorded here.
3. After the API is healthy and stale callers are identified/stopped: rerun the failing quote test after checking its fixture, then controlled authenticated reads and customer/Admin emulator workflows, build/install the verified source, and compare fresh API/PostgreSQL logs.
