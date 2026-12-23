# Admin AI Learning and Execution Status

**Updated:** 2026-12-22 UTC
**Status:** The Admin AI schema and Edge paths are deployed to the authorized Production project. Candidate generation is wired end-to-end but has not been run against Production; the 1,200,000 validated-record target and authenticated acceptance gates remain unmet.

### Latest capacity migration — 2026-12-22

Production now records migration `20261222165009`
(`admin_ai_learning_index_capacity`). It removes the redundant stored
`normalized_text` value, uses a GiST trigram expression index for review and
near-duplicate search, and keeps full-text GIN indexing for published rows.
The authenticated RPC grants remain in place; anonymous execution is denied.
This was schema-only: Production still has 0 utterances, 0 scenarios, 0 jobs,
the scheduler is disabled, and no dispatcher Cron row exists. Current database
size is 46,675,635 bytes.

The rollback-only forward SQL contract passed on isolated PostgreSQL 17.12
against the cloned schema. It verified the compact indexes, candidate search,
near-duplicate lookup, published retrieval and RPC ACLs. A 10,000-row local
candidate benchmark measured 11,583,488 bytes (about 1,158 bytes per row);
linear projection to 1.2M rows is about 1.39 GB before broader database growth,
and the published full-text index adds further space. This is synthetic local
evidence, not a Production capacity guarantee; the current 450 MiB dispatch
guard cannot support the requested corpus at that measured rate.

The fresh full migration replay passed in a separate local cluster with the
captured hosted-state fixtures: all 591 migration files and schema assertions
passed, both filtered Admin AI learning SQL behavior contracts passed, the
dispatcher two-session concurrency test passed, and the remaining shared
multi-session tests ended with 0 failures. This verifies a clean local chain,
not an upgrade from the exact hosted ledger or authenticated UI-to-Production
job execution.

### Latest dispatcher state — 2026-12-22

The latest check supersedes older worker-version and scheduling notes below.
`admin-ai-learning-worker` v3 is deployed with JWT required; the new
`admin-ai-learning-dispatcher` v1 is deployed with JWT gateway verification
disabled and its own 256-bit Vault token checked through a service-role-only
authorization RPC. Unauthenticated requests to both endpoints returned HTTP
401. Production readback after deployment showed `enabled=false`, no Cron job,
no dispatcher Vault secret names, zero jobs/scenarios/utterances, and a database
size of 46,683,827 bytes. No generation was started and the Learning Center
switch remains off until a genuine staff session deliberately enables it.

The default server caps are one active dispatch/job, two 250-row batches per
dispatch, and 471,859,200 database bytes (450 MiB); staff controls are bounded
to one through four batches and 100 MiB through 1 GiB. A Production dispatch
currently checks database size before claiming work. Its deployed worker can
finish a page that crosses the cap; the next dispatch check suspends work. A
local follow-up migration adds a post-ingest fence that rolls back the complete
page and pauses its job and scheduler when the observed database footprint is
over cap. The scheduled URL is pinned to this project. Cron SQL holds Vault
secret names only.

### Local post-ingest capacity fence — not deployed

Migration `20261222171023_admin_ai_learning_ingest_capacity_fence.sql` keeps
the existing dispatch-state-then-job lock order. It checks database size after
candidate inserts and job updates inside a nested transaction. On an over-cap
result, that transaction rolls back the page; the function then clears the
job lease, pauses the job, disables the scheduler and invalidates the dispatch
generation. The Deno worker returns the explicit paused state without counting
or yielding the batch. The rollback-only SQL contract confirmed zero partial
scenario/utterance rows and unchanged job counters/cursor. It passed in the
fresh 591-migration PostgreSQL replay; the corrected workflow Deno test run
passed 233/233 and configured `deno check` passed.

The Learning Center now renders a localized explanation for the capacity
suspension, including that the latest page rolled back while earlier committed
pages remain. It blocks job creation, manual worker execution, retry and resume
until the authoritative scheduler status clears; cancellation remains
available. Staff with `settings.write` can edit the existing scheduler resource
limits from the panel within the server bounds of 100–1024 MiB and 1–4 batches;
the server RPC still enforces authorization. The dedicated widget file passed
**7/7** tests, including invalid-range rejection, and targeted analysis found no
issues. This verifies local UI behavior with a fake repository, not an actual
authenticated RPC; no UI-to-database job was run because the user requested
work without device control.

Do not deploy this migration yet. The earlier local
`20261222170000_delivery_branch_revision_invalidation.sql` is absent from the
hosted ledger, so the exact migration order must be reconciled without
including unrelated Delivery work. Production remains at zero jobs, scenarios
and utterances, with its schedule disabled.

Latest local evidence: the exact configured workflow Deno command
(`--config supabase/functions/deno.json --allow-env`) passed **233/233**;
the listed `deno check` passed for both function entrypoints and tests,
`deno fmt --check` checked six files, the rollback-only SQL contract passed,
and two independent PostgreSQL sessions proved exactly one active dispatcher
lease. The focused Learning Center/repository Flutter suite previously passed
**18/18**; the latest capacity-state widget file passed **7/7** and its targeted
analysis reported no issues. The latest full serial Admin run completed after
843.8s with **2,225 passed, 5 skipped and 4 test errors** (exit 1, 264 files).
All Admin AI tests passed. The errors were a Delivery mobile golden mismatch,
two HR test compilation failures and a compact RTL Settings overflow. Exact
JSONL log: `app/admin_app/.tmp/admin_ai_capacity_ui_full_20261222_213842.jsonl`. A separate
exploratory Deno run without workflow config/permissions reported 24 Customer
index-test failures; its root cause was not established and it is not counted
as the configured workflow result. None of these checks proves authenticated
hosted job execution, ingestion throughput, learning quality or production
readiness.

Full Admin `flutter analyze --no-pub` also exited 1 after 352.9s with three
unused-import warnings in unrelated HR test files. Targeted analysis of the
Learning Center widget and test passed. Full analyzer log:
`app/admin_app/.tmp/admin_ai_capacity_ui_analyze_20261222_215547.log`.
The Admin Web release build passed in 1,402.3s with a successful Wasm dry run;
no deploy occurred. Build log:
`app/admin_app/.tmp/admin_ai_capacity_ui_web_build_20261222_220257.log`.

## Corpus counts

| Measure | Current evidence |
| --- | --- |
| Required validated corpus | 1,200,000 unique learning utterances and operational cases; not met. |
| Local generated seed file | 1,272 unique utterances, 53 canonical scenarios, 53 registered tools, 15 domains, and six dialect/language labels (212 rows each). |
| Candidate approval state | 1,272 candidates; 0 approved and 0 published. Generator output cannot approve or publish. |
| Normalized database corpus | 0 utterance rows in Production after schema deployment. No generation job was created or ingested. |
| Production database footprint | 46,675,635 bytes after the latest capacity DDL. Current project quota / remaining allowance was not exposed by the connected project metadata, so capacity is not inferred from this figure. |
| Independent evaluation cases | 281 unique IDs across 20 domains; they remain separate from learning generation and retrieval. |
| Hosted learning schema | Deployed to Production with RLS enabled on all four normalized corpus tables. |

The 1,272 generated rows are seed candidates, not validated training evidence. They are deterministic wording variants over one canonical request per registered tool. They do not establish broad semantic coverage, one million distinct user intents, or learning effectiveness.

## Implemented locally

- Added `learning-dataset.ts`, which derives one canonical bilingual operational scenario from each of the 53 registered capabilities, creates schema-valid synthetic tool arguments, checks multi-step context dependencies, and pages deterministically by candidate key. Every row is labelled `candidate` and uses synthetic fixtures.
- Added `supabase/scripts/generate_admin_ai_learning_candidates.ts` and the versioned JSONL seed at `supabase/seed/admin_ai_learning_candidates_v1.jsonl`. It refuses to overwrite an existing artifact without `--force`, checks normalized exact duplicates, and reports coverage by capability and dialect.
- Added `20261222080050_admin_ai_learning_corpus_v2.sql`: normalized scenario/utterance/job/audit tables, exact normalized-text hashes, full-text and trigram indexes, bounded 250-row ingestion, cursor fencing, 90-second worker leases, bounded claims, pause/resume/retry/cancel, service-role failure recording, and candidate-only ingestion.
- Added a human review state machine. Authors submit; a different staff member approves or rejects; publication requires an independently reviewed canonical scenario. Every transition is stored in an append-only review event table with actor, status transition, timestamp, and reason. Review RPC access is staff permission-gated; worker RPCs are service-role-only; direct table access is revoked.
- Added keyset utterance pages, near-duplicate lookup, corpus metrics, and paginated review history. Published-only retrieval is called before the existing reviewed operational-example retrieval in the AI Agent path.
- Extended the existing Learning Center with authenticated normalized-corpus metrics and keyset search, review-state filtering, submit/approve/reject/publish/archive, paired scenario/utterance transitions, rejection reasons, audit history, and generation job controls. It handles a missing hosted migration with an explicit unavailable state.
- Added a JWT-protected `admin-ai-learning-worker` Edge Function. It verifies the session with GoTrue, rechecks `settings.write` through caller-scoped RPCs, accepts only the pinned dataset/generator versions, claims a server lease, and ingests at most 250 candidate rows per database call. The UI can create and start the capability-candidate job; recovery uses the persisted cursor and fenced lease. The worker never approves or publishes.
- Applied the nine Admin AI migrations required by the current action lifecycle, durable plan/checkpoint execution, corpus lifecycle, learning retrieval and cancellation fence. Deployed `ai-assistant` v63, `admin-ai-agent` v41, and the then-current `admin-ai-learning-worker` v2. The worker was subsequently upgraded to v3 and the dispatcher deployed as v1; see latest state above.
- A post-deploy catalog check verified the expected RPCs and tables, RLS on normalized learning and task tables, and no `anon`/`PUBLIC` execution privilege on the authoritative cancellation RPC. Production SQL inspection confirmed its `FOR UPDATE` row lock and authenticated-only execute grant. No production candidate rows or jobs were created.

## Verification observed

- Earlier Deno AI Edge suite including worker tests: **228 passed, 0 failed**. Latest dispatcher continuation supersedes it with 232 passing tests; see latest state above.
- Rollback-only SQL contract on loopback PostgreSQL 17.12: **passed** after the latest migration changes. It checks role ACLs, no direct corpus table reads, rejection of an unchanged cursor and a batch over 250 rows, service worker ingestion, stale cursor replay rejection, author/independent-reviewer separation, scenario-before-utterance publication, published-only retrieval, audit history, failure/retry, cancellation fencing, and denial to staff without `settings.write`.
- Post-test local check: migration-created corpus schema is absent and matching synthetic Auth fixtures count is 0, confirming rollback cleanup.
- Focused Admin AI Knowledge/Learning Center and repository tests after worker UI integration: **15 passed**; targeted analysis reported no issues in 11.4 seconds.
- The latest complete serial Admin suite exited 0: **1,905 passed, 0 failed, 5 skipped** (1,910 total). The prior 1,847/46-failure run is superseded by this full rerun after the Toastification changes.
- Current full Admin analyzer: **no issues**, 104.1 seconds. The prior Admin Web release build passed in **79.3 seconds**, including the Wasm dry run; no Web build was rerun in this continuation.
- No authenticated Admin session was available for a live UI-to-Edge-to-Database run. Gateway checks without a JWT returned HTTP 401 for both protected Admin functions. No provider request, large-corpus load, performance benchmark, job creation, or candidate ingestion was performed.

## Production environment blocker

The connected project `webzzasosevzymftgszn` is the production project, named `cofee-resturant-new-app`; project metadata reports `ACTIVE_HEALTHY` and PostgreSQL 17.11. The owner’s latest directive explicitly authorized this scoped Admin AI rollout and waived backup/restore verification for these changes. The connected Supabase tools were used after verifying the project and existing migration ledger. Nine Admin AI migrations were applied and the three functions listed above were deployed. This authorization did not include unrelated customer, HR, payment or business-data operations.

Backup and restore remain unverified: the project is on Free, the earlier CLI schema dump returned HTTP 401 `Invalid access token`, and no production database password was available for `pg_dump`. The user explicitly waived that gate for this Admin AI rollout. This remains a material production recovery limitation; it does not negate the specific deployment authorization or claim that recovery was verified.

## Remaining acceptance gates

- Reach at least 1,200,000 **unique, quality-reviewed and validated** records. The 1,272 local candidates are not validated, not ingested, and too small to establish the requirement. Do not inflate counts with template noise or duplicate content.
- Expand scenario coverage beyond one canonical request per currently registered tool and prove labels, expected tool sequence, arguments, and dependencies against held-out evaluation cases without importing evaluation fixtures into learning.
- Verify the deployed worker through a genuine authenticated Admin session, create and run one reviewed test job, and verify the actual stored candidate count and job receipt in the UI and database. No test credentials/session were available, so production rows remain zero.
- Benchmark the deployed scheduled/background dispatch at realistic scale and verify job receipts, retries, and recovery through an authenticated hosted session. The durable dispatcher is implemented and deployed but disabled; the known 1,272 local seed rows are candidates only, and no Production generation has run.
- Implement correction capture, semantic conversation summaries, staff-scoped contextual/entity memory, expiry and deletion controls, and verified-data-grounded recommendations.
- Measure retrieval relevance and baseline-versus-learned intent, tool, argument, and dependency accuracy. No learned model/provider result has been measured.
- Run an authenticated UI-to-database integration and a large-scale ingestion/load benchmark. Widget/repository tests use fakes; genuine staff credentials/session are the immediate blocker. No hosted isolated Auth project was available.
- Resolve existing full Admin test failures and complete response streaming, provider routing/cost controls, and the broader operational acceptance gates recorded in the autonomous checklist.

## Runtime configuration

For a local Admin Flutter run, provide `SUPABASE_URL` and
`SUPABASE_PUBLISHABLE_KEY` using the existing `app/admin_app/.env.example`
and `--dart-define` flow. These are public client settings; never add the
service role key to Flutter configuration.

The worker reads `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and
`SUPABASE_SERVICE_ROLE_KEY` from the Supabase Edge Function runtime. Keep the
service role key server-side; do not add it to Flutter `.env` files, build
arguments, or client configuration. No credential values are recorded here.
