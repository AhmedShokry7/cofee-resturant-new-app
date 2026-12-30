# Project resume

Current live/local/unverified capability matrix: see
`docs/autonomous/AI_AGENT_CAPABILITY_ASSESSMENT.md`.

## AI Agent continuation · 2026-12-30

- Zurich now runs `ai-assistant` v16 and `admin-ai-agent` v16; worker remains
  v3. Migration `20261230205000_admin_ai_agent_result_terminal_state` was
  rehearsed with rollback, committed, and verified in the Zurich ledger.
- Admin task state stays `running` until the server-owned result checkpoint is
  saved. A fresh authenticated synthetic order task completed with a persisted
  result (client response 6.0 s; DB task total 5.919 s). An inventory request
  from a test role without `inventory.read` returned a persisted blocked task
  and no inventory result.
- Focused Edge tests passed 228/228; PGlite migration/result-state/rollback
  contracts passed. Updated Customer and Admin debug APKs built, installed,
  and launched on the Android 17 emulator. They are not release builds.
- Customer memory consent is still off. Factual answer accuracy, held-out
  learning gain, forced live worker recovery, and authenticated UI sign-in are
  still unverified. See `AI_AGENT_CAPABILITY_ASSESSMENT.md` for the matrix.

## Customer product subscription audit · 2026-12-30

- The Customer app now labels these as recurring product orders, shows current
  branch prices and quantities, and requests a server quote for each occurrence
  including tax and delivery. It explains price/availability revalidation and
  that no charge happens automatically. Editing preserves stored product
  options and notes. Existing pause, resume, skip, cancel, and normal checkout
  paths remain in use; pending runs expire after 24 hours without an order or
  charge.
- Admin subscriptions now separates paid packages from recurring product
  schedules. The workspace has authorized branch filters, search, status and
  creation date filters, pagination, schedule details, recent occurrences,
  customer/branch/product information, and estimates clearly excluded from
  revenue. Lifecycle and unavailable product notifications use the existing
  notification table and branch permissions.
- Customer focused tests passed 12/12; Admin workspace, responsive layout, and
  provider tests passed 13/13. Scoped recurring feature analysis and Admin
  analysis passed. PGlite checks compiled the recurring quote/admin function
  definitions and exercised the option ID parser; the SQL contract test has
  not run against a database.
- Migration `20261230220000_recurring_product_orders_workspace.sql` remains
  local and unapplied. The configured Supabase project did not match the
  authorized Zurich ID, and no Supabase CLI, psql, or approved database
  credential was available to verify production identity and ledger. Live
  scheduling, notifications, permissions, checkout, and payment behavior
  remain unverified. Do not deploy until those safeguards are met.
- Customer and Admin debug APKs built locally at
  `build/app/outputs/flutter-apk/app-debug.apk` and
  `app/admin_app/build/app/outputs/flutter-apk/app-debug.apk`. These are
  installable debug builds; they were not installed or launched in this task.
  Both builds reported the existing non-blocking Kotlin Gradle Plugin warning
  for `flutter_image_compress_common`.
- Full Customer `flutter analyze` still reports one unrelated info lint in
  `tools/performance/summarize_screens.dart`; scoped recurring feature analysis
  is clean.

## Customer order number display · 2026-12-30

- Customer facing order labels now show the trailing six digits, including the
  order list, tracking, checkout receipt, and subscription preorders. Full
  order identifiers remain in QR payloads and backend operations.
- Focused order, receipt, and payment-success tests passed 26/26. Scoped Flutter
  analysis passed. The e-receipt goldens were updated for the shorter label.

## Admin reservation navigation badge · 2026-12-30

- The unified Admin Reservations destination now adds pending customer
  table/room reservations to its existing pending event request badge. The
  count is branch scoped in `admin_nav_counts` and a `floor.reservations`
  Realtime subscription refreshes it as requests arrive. The local migration is
  `20261230210000_admin_customer_reservation_nav_count.sql`.
- Admin nav count, live feed, and sidebar tests passed (32/32). The migration is local and
  has not been applied or deployed to Zurich.

## On-device learning and response speed · 2026-12-30

- Customer self-contained replies and local app destinations (including the
  Coupons route) now use the current snapshot instead of waiting for catalogue
  I/O. Product, order, shop-fact, and ambiguous questions retain the fresh-data
  wait.
- A customer correction can teach a local read-only intent only when Assistant
  Memory consent is enabled and the existing scorer has a clear, sufficiently
  strong result. Ambiguous corrections and order/payment writes are rejected.
  Automatic topic replay no longer maps cart topics to add-to-cart or prices to
  Coupons.
- The two focused Customer assistant suites passed 43/43 tests; scoped Flutter
  analysis reported no issues. These client changes are local and have not been
  deployed or released. Live Customer memory remains unverified pending the
  account owner's consent toggle.
- The final full Customer suite passed 2,152 tests with 45 environment-dependent
  skips. Admin was not rerun in this subphase; its prior observed suite result
  remains 1,997 passed and 5 skipped.
- Customer Android debug APK built at `build/app/outputs/flutter-apk/app-debug.apk`.
  Admin Android debug APK built at
  `app/admin_app/build/app/outputs/flutter-apk/app-debug.apk`. Both builds
  reported the same non-blocking Kotlin Gradle Plugin compatibility warning
  for `flutter_image_compress_common`; these are local debug builds, not
  releases or Zurich deployments.

## Keyless speed and regression follow-up · 2026-12-30

- Zurich remains on the previously verified `ai-assistant` and
  `admin-ai-agent` version 14. Five synthetic keyless Admin workflows were
  observed: three single-read durable tasks, one two-step durable task, and a
  contextual date-range follow-up. All four durable runs completed and their
  results persisted; the follow-up was answered inline. No provider call or
  business write occurred.
- In that five-sample live set, request response latency was p50 3.477 s / p95
  7.665 s. Time from the durable-task HTTP response to observing its persisted
  result was p50 2.229 s / p95 3.534 s. These are small-sample end-to-end
  measurements. The 1–3 s response target is not met consistently.
- Added migration `20261230190000_admin_ai_agent_task_timing` to return task
  dispatch delay, total worker execution, and per-step execution timings from
  existing server timestamps. The isolated PGlite forward/rollback contracts
  passed. Zurich identity and ledger were checked; the migration was rehearsed
  with rollback, committed, and read back. An authenticated synthetic staff
  read then observed 16 completed tasks with 16 persisted results and timing
  data for 16 runs / 17 steps: dispatch p50/p95 2.042/38.974 s, worker
  execution p50/p95 0.606/1.896 s, total elapsed p50/p95 3.801/39.124 s.
  This history includes both immediate and scheduler-delayed starts.
- The worker dispatch secret was rotated after an accidental value exposure
  in a local diagnostic result; the Edge configuration and Vault value were
  updated and matched, and a protected direct worker request returned `idle`.
  The Management API logs request returned HTTP 403, but an authorized
  read-only PostgreSQL check showed 20 successful cron runs and 20 matching
  HTTP 200 `idle` worker responses in the same 20-minute window. No secret
  value is recorded here.
- Customer Flutter regression suite passed 2,146 tests. Admin Flutter passed
  1,997 tests with 5 skipped. Admin analysis passed. The POS layout test
  fixtures now match the existing AppBar controls, its six-viewport golden
  test passed after the announced header/spacing update, and narrow checkout
  padding was reduced enough to keep payment content reachable without scroll.
- Customer long-term server memory remains disabled on the synthetic account;
  no consent setting was changed. Admin conversation recall was previously
  verified, but that does not prove customer memory retention. Learning
  retrieval remains advisory/model-path only; there is no held-out live
  correction-learning or factual-answer accuracy result. The 320-case local
  suite measures intent classification only.
- The current scoped Management API credential cannot read logs (HTTP 403);
  the scheduler was verified through the existing read-only PostgreSQL path.
  Do not repeat the failed logs request. External providers remain optional
  and were unused.

## Live acceptance update · 2026-12-30

- Authenticated Zurich smoke checks previously observed live Customer catalog
  reads and local product recommendations, plus Admin sales metrics and
  synthetic conversation save/recall/delete. No provider calls were made.
- Supabase CLI deployment was denied because its active CLI identity lacked
  project write access. The existing private Zurich Management API token was
  independently validated (project/functions reads 200; two `bundleOnly`
  checks 201); the existing authorized Management API route deployed
  `ai-assistant` and `admin-ai-agent` as version 11, then verified both in the
  function inventory (200). No credentials were printed.
- A live authenticated Admin aggregate request now returns 202 with a durable
  task. The scheduled worker claimed and completed three aggregate tasks:
  `get_order_metrics` (47.2 s), `get_product_performance` (29.6 s), and
  `get_payment_metrics` (47.1 s). Each advanced to lease generation 2 / attempt
  2, completed one step, and persisted its result. Each active grant allowed
  only its task's read tool across one currently managed branch. No provider
  request or business write occurred.
- A second authenticated read task was cancelled live. It persisted as
  `cancelled`, had zero completed steps and no result, and its active
  delegation count returned to zero. This verifies cancellation; crash/restart
  recovery remains locally covered but has not been forced on a live task.
- Customer server memory was not enabled on the test account; its consent
  setting remains off. Admin synthetic conversation recall was verified, but
  this does not establish persistent semantic memory or correction learning.
- Re-ran 320 independent local intent-classification cases: Customer 160/160
  and Admin 160/160, with 40 cases each for Arabic, Egyptian Arabic, Saudi
  Arabic, and English. These measure intent classification, not factual answer
  accuracy, multi-step completion, or live model quality.
- Focused Edge tests now pass 251/251 and `deno check` passes for the changed
  assistant handler, Admin runtime, and worker. A local deterministic Admin
  planner permits only reviewed aggregate order, product, and payment reads;
  keyless read tasks hand off to the durable worker before executing.
- Previously observed full Flutter regression runs remain red: Customer had
  2,137 tests with 8 failures (localization and subscription-plan tests);
  Admin had about 1,976 tests with 6 failures (shell/event-request UI tests).
  They are unrelated concurrent UI work and were not changed in this update.
- Provider-backed workflows, broad factual answer accuracy, and multilingual
  multi-step reasoning remain unverified because provider configuration is
  absent under the zero-cost policy. Actual live completion measured 3/3 for
  the three supported aggregate task types and 1/1 cancellation; these are
  workflow checks, not a general answer accuracy benchmark.

## Prior AI Agent deployment checkpoint · 2026-12-30

Superseded by the live acceptance update above.

- Owner-authorized Zurich work proceeded without a database backup or restore
  rehearsal. No further backup investigation was performed.
- Applied and verified exact ledger rows for AI migrations 315–320,
  `20261229144900`, `20261229193029`, `20261230150000`, and
  `20261230170000`. HR migrations 313/314 remain absent. PGlite replay and
  SQL contracts pass; the live rollback-only delegated authorization contract
  passed with synthetic fixtures.
- Deployed `ai-assistant`, `admin-ai-agent`, and `admin-ai-agent-worker`.
  Zurich cron job 16 is active every minute. A direct authenticated internal
  worker request returned `idle`; live read task count is zero, so no real
  background business task has run. `supabase functions list` is denied with
  403 for the current account, so deployment versions could not be listed.
- Authenticated Admin Flutter keyless answer and Customer Flutter local
  greeting fallback passed. Direct Customer and Admin Edge model requests
  returned provider-policy/unavailable errors because no approved zero-cost
  provider credential/configuration is available. Do not claim live model
  workflows or provider-dependent reasoning verified.
- Current read-only DB state: AI ledger rows above present, 313/314 absent,
  cron active, no delegations or Admin task runs. User-controlled test accounts
  were used; no production business records were changed by the contract test.
- Focused Deno suite passed 247/247; `deno check` passed the touched worker and
  handler; PGlite migration/contracts passed; Admin assistant panel tests
  passed 43/43; authenticated Admin and Customer Flutter smoke tests each
  passed 1/1. Full app suites and physical-device verification were not run.
- Remaining delivery blocker: actual model-driven workflows and background
  task execution require an approved free provider configuration and an
  authenticated eligible synthetic task. The deployment itself is live, but
  full acceptance is not complete.

## Customer reservation inbox · 2026-12-30

- The customer reservation form calls `create_customer_reservation`, which
  inserts a `source='customer'`, `status='pending'` row in
  `floor.reservations`. Admin listing uses
  `admin_list_customer_reservations`; its historical body calls the undefined
  `identity.is_admin()` helper, which causes the pending inbox RPC to fail.
- Local correction: `20261230180000_customer_reservation_admin_scope_fix.sql`
  uses `identity.can_manage_branch`, includes `reservation_type` in returned
  rows, and fixes the related status RPC. Customer review workflow migration
  `20261230120000_customer_reservation_review_workflow.sql` is also local.
- Neither migration was applied. Local Supabase config points at a different
  project ref, the Supabase CLI and production migration connection are
  unavailable, and the remote ledger still needs reconciliation before these
  reservation changes can be applied safely.

## Owner authorization update · 2026-12-30

- The project owner explicitly waived a complete Zurich database backup and
  restore rehearsal as a gate for this AI Agent goal and directed that backup
  investigations stop. No further export, network, pg_dump, or backup-path
  investigation is authorized or planned for this goal. This exception does
  not permit data deletion, migration-history edits, unrelated HR changes, or
  weakened permissions. Production changes still require exact target and
  ledger reconciliation, scoped migrations, synthetic verification, and the
  existing authorization checks.
- Historical state at this checkpoint: Zurich's latest migration version was
  `20261229105000`. The deployment checkpoint at the top of this file
  supersedes the pending-migration and worker-status notes below it.
- The delegated Admin worker now has static read adapters for orders, product
  performance, and payment metrics; it rechecks current staff, permission,
  branch, lease, cancellation, and expiry, then saves a bounded final result.
  See the latest deployment checkpoint above for current live evidence.

## Current Zurich export-path recheck · 2026-12-30

- Rechecked the direct database host for `rvmrcmxktkfjaknohopv`: AAAA DNS
  returned one address, IPv4 DNS had no address, and TCP/5432 failed with
  `ENETUNREACH`. Windows reports no IPv6 default route, so direct export cannot
  run from this workstation. No pg_dump retry was made.
- Read-only Management API calls again verified the exact healthy Zurich
  project and returned zero entries from `GET /v1/projects/{ref}/database/backups`.
  The documented v2 downloadable-backups endpoint explicitly reports that this
  project uses non-downloadable physical backups. The documented cloneable
  backups endpoint reports that project cloning is unavailable for this
  organization; clone status has no active clone. No backup or restore was
  started.
- Concrete supported path: run the existing pinned PostgreSQL 17.12
  `pg_dump`/restore tooling from an IPv6-enabled host using Zurich's direct
  `db.<ref>.supabase.co:5432` endpoint, or enable the project's IPv4 direct
  endpoint. The Zurich backup tool now validates either the exact direct host
  and `postgres` user or the existing session-pooler host and scoped username.
  A remote IPv6 runner/IPv4 add-on is not available in the current environment;
  a complete encrypted backup and isolated restore remain pending.

## Zurich AI delivery checkpoint · 2026-12-29

- Loaded the existing private Zurich config without printing values. The
  Management API confirmed project `rvmrcmxktkfjaknohopv` is healthy in
  `eu-central-2`; PostgreSQL 17.12 connected over the configured IPv4 session
  pooler with TLS `verify-full` and a read-only transaction.
- Captured and authenticated-decrypted encrypted local backups of the active
  AI Edge Function bodies: `ai-assistant`, `admin-ai-agent`,
  `admin-ai-learning-dispatcher`, and `admin-ai-learning-worker` (all version
  6). Files are outside Git under
  `%USERPROFILE%/.supabase-migration-backups/zurich-ai-edge-20261229`.
- The Management API reports no database backups, `walg_enabled=true`, and
  `pitr_enabled=false`. PostgreSQL 17.12 `pg_dump` remained idle through the
  session pooler and produced only its archive header, including in
  schema-only mode. Both attempts were stopped; no Zurich DB backup or restore
  is claimed. The dedicated Zurich tool now has a 120-second fail-closed limit.
- Zurich's migration ledger currently ends at `312`. Local migrations `313`
  and `314` (Admin HR) are absent remotely, and AI migrations 315–320 plus
  `20261229144900` are also pending. Do not skip/rewrite the ledger or include
  unrelated HR changes in an AI deployment without an approved migration
  sequence.
- Added the Admin final-result checkpoint migration and a rollback-only
  PGlite contract. The runner applied 315–320 and `20261229144900`; all five
  SQL contracts passed, including service-only result writes, generation
  fencing, staff ownership, immutability, and owner readback. This is a
  minimal contract fixture, not a full Zurich schema replay.
- Real provider calls were skipped: the existing config does not select a
  free OpenRouter model and the free/business-data acknowledgements for both
  OpenRouter and Gemini are false. No prompt was sent to an external provider.
- Zurich has 14 existing cron jobs; the only assistant/agent-named job is
  transcript pruning. No durable Agent task dispatcher is scheduled. The
  existing Admin learning worker is not an Agent task worker.
- Full authenticated workflows and the durable autonomous worker remain
  blocked on verified DB recovery, safe migration sequencing, and a worker
  authorization design that preserves each staff member's permissions.

## Zurich provider and HR gate update · 2026-12-29

- Reviewed supported export routes: Supabase's Free-tier backup guidance points
  to CLI `db dump`/`pg_dump`; the installed CLI 3.4.0 uses the same logical
  dump route. Zurich direct PostgreSQL DNS has an IPv6 address, but workstation
  TCP reachability is false. The verified IPv4 session pooler uses port 5432;
  `pg_dump` over it stalls before catalog output. The Management API backup
  inventory is empty and the attempted downloadable-backup endpoint rejects
  this project. No supported route has produced a database archive yet.
- Reviewed current provider policies before any prompt call. OpenRouter's
  Free plan advertises free model variants, but its FAQ states an initial
  aggregate 50 requests/day and the Free plan lacks data-policy-based routing;
  ZDR policy is endpoint-specific and has legal/CSAM exceptions. Groq says
  inference payloads are not retained by default, but reliability/abuse logs
  may retain payloads up to 30 days unless its ZDR controls are enabled. Google's
  unpaid Gemini terms allow product improvement and human review of prompts;
  additionally its terms say only Paid Services may be used for API clients
  made available to EEA/Swiss/UK users. Thus Gemini is unsuitable for a
  zero-cost customer-facing deployment; no provider prompt was sent.
- Migration 313 depends on existing `identity`, `hr`, branch-scope, permission,
  and audit functions; it changes the attendance permission description and
  replaces existing staff-picker/request RPC definitions with audited,
  pending-only manual attendance requests.
  `hr_attendance_manual_entry_test.sql` exercises that contract but expects the
  function to exist before the test. Migration 314
  dynamically replaces an exact block in `admin_hr_preview_payroll`; it fails
  closed if the function definition differs. Existing
  `hr_payroll_workflow_test.sql` covers missing-data preview behavior. Neither
  pending migration was applied or fully rehearsed: available local PostgreSQL
  is a blank database and Docker/Supabase stack is unavailable. Rollback must
  restore the exact pre-migration function definitions and permission comment;
  no repository rollback files exist for 313/314. Explicit owner approval is
  required before any future production application, after isolation and
  recovery gates pass.
- A local 17.12 PostgreSQL server was started only on loopback for isolation
  inspection and stopped cleanly. It had only the empty `postgres` database,
  so it was not misrepresented as HR migration test evidence.
- Read-only inspection of Zurich's secret names and in-memory value status
  confirmed OpenRouter/Gemini/Groq API credentials and model IDs are unset or
  placeholders; `AI_FREE_ONLY` and provider acknowledgements are false. Secret
  values were never output. Therefore the earlier synthetic-only live model
  comparison is blocked at credential/configuration, not merely by missing
  test data.
- Focused Deno coverage passed 136 tests across the existing learning
  dispatcher/worker, shared runtime, learning dataset, Customer agent, and
  Admin agent. These validate local contracts only. The durable Agent task
  execution still depends on an authenticated staff/customer request context;
  the persisted Admin lease can recover a read-only plan, but a scheduled
  service-role worker cannot safely call current user-authorized business RPCs
  without a new, reviewed delegated-authorization boundary. No worker was
  added that bypasses that boundary.
- Following the owner's new location instruction, created
  `D:\Zurich-Backups\` with protected ACLs for the current user and SYSTEM.
  A fresh encrypted capture of the four version-6 AI Edge bodies was written
  there and verified by authenticated decryption/hash checks. The DPAPI
  recovery key remains in the separate profile key directory, not on D:.
  This is Edge recovery evidence only; it does not satisfy database backup or
  recovery.
- Installed Supabase CLI 3.8.0 under ignored `.tmp` from the official GitHub
  release and matched the publisher-provided SHA-256. Its supported
  `db dump --data-only --use-copy` path still invokes `pg_dump`. A further
  bounded `pg_dump --schema=public --schema-only` attempt also produced no
  output after roughly one minute; it was stopped. Earlier backend observation
  showed the pooler session idle in transaction after `dumpFunc(28715)`. This
  localizes the stall to the pooler/dump execution path but does not establish
  Supavisor's internal cause. No partial export was accepted.
- Current local-first suites passed: Customer local coverage, local-first
  routing, hybrid retrieval, and learning (53 tests); Admin offline responder
  (41 tests). This is evidence that both apps retain useful keyless behavior,
  not proof of actual authenticated hosted workflows.
- Read-only Zurich function-definition checks show both functions replaced by
  migration 313 already exist and are `SECURITY DEFINER`. Migration 314's exact
  expected inner-join/reason text does not match Zurich's current payroll
  function; the current function already contains a left-join / no-employment
  branch. Do not apply migration 314 as written: its own guard would abort, and
  any rewrite needs a separately reviewed HR migration with current-definition
  evidence, isolated tests, rollback, and explicit owner approval.

## Local embedding probe · 2026-12-29

- Added a standalone Node benchmark under
  `tools/testing/semantic-embedding` with `@huggingface/transformers` pinned to
  4.4.0. Its lockfile is separate from both apps; `npm audit` reports zero
  vulnerabilities. Model weights stay in ignored local package cache and are
  not tracked.
- Expanded the corpus to 31 synthetic two-candidate probes with E5
  `query:` / `passage:` prefixes and alternating target positions. E5 Q8 top-1
  is 22/31 (70.97%) versus 3/31 (9.68%) for token Jaccard overlap. Arabic-only
  wording is 4/7, English 4/5, Egyptian 3/5, and Saudi 4/4. These authored
  probes are not held out and do not measure mobile latency, peak memory,
  battery or download impact.
- A rerun on the current development host measured 1,104.57 ms cold model
  initialization and 4.32 ms p50 / 8.58 ms p95 across 93 embedding calls
  (476.79 ms total inference). These are Node-host measurements, not Flutter
  device performance or a deployment-quality result.
- Ran the frozen Q8 model once against a separate, previously unused 32-pair
  synthetic holdout: 21/32 top-1 (65.63%) versus 11/32 (34.38%) for token
  Jaccard. By language, model accuracy was English 5/6, Arabic 5/6, Egyptian
  4/6, Saudi 4/6, Arabic-to-English 2/3, English-to-Arabic 0/3, and mixed 1/2.
  Two runs measured 881.45–1,441.77 ms cold initialization and 4.73–5.15 ms
  p50 / 9.40–10.47 ms p95 over 96 calls. The set is synthetic and authored
  in-repo, not user data, and has no independent review. The result fails the
  integration quality gate; keep
  this model out of the app. Rerun with `npm run benchmark:holdout`.
- Tested the quantized multilingual MiniLM candidate against the same frozen
  holdout: 19/32 (59.38%) top-1, below E5's 21/32 and above token Jaccard's
  11/32. Arabic was 3/6, Egyptian 3/6, Saudi 5/6, Arabic-to-English 3/3,
  English-to-Arabic 1/3, and mixed 0/2. This run measured 1,929.57 ms model
  initialization and 6.40/14.83 ms p50/p95 over 96 calls on the Node host.
  It also fails the quality gate and is not integrated.
- Admin historical conversation recall now combines trigram similarity with
  token-level full-text matching. Results remain staff-owned, bounded, and
  excluded from shared operational learning. The English and Arabic
  token-order SQL cases pass in the minimal PGlite contract runner with
  migrations 315–320. This is still lexical hybrid retrieval, not embedding
  semantics or a full Supabase schema replay.
- The rerunnable command is `npm ci; npm run benchmark` from the benchmark
  directory. The Customer app still needs a model adapter and vector storage
  integration. Do not enable the model for users from this probe alone.

## Embedding adapter feasibility checkpoint · 2026-12-29

- Verified the local environment has no Python, Ollama, or existing ONNX model
  runtime, so there is no local embedding backend to benchmark yet.
- Reviewed the Arabic-English E5-small retrieval v2 model card: it is 118M
  parameters, targets Arabic/English retrieval, requires `query:` / `passage:`
  prefixes, and has reported cross-language gains on Wikipedia-style QA; the
  card also reports Arabic-only regressions and does not evaluate cafe or
  dialect memory. Its listed memory footprint is about 449 MB. The currently
  documented Flutter FFI embedder supports Gemma/Jina/Qwen/BGE/MiniLM, not E5.
- At that checkpoint, no model weights/runtime were downloaded and no app
  dependency was added; a later isolated temp-folder probe is recorded above.
  Candidate evidence: [E5-small v2 model card](https://huggingface.co/mzahran1/arabic-english-e5-small-retrieval-v2),
  [Flutter embedder model support](https://pub.dev/packages/flutter_embedder).
  A compatible runnable adapter and a representative held-out corpus are still
  required before enabling vector memory.

## Customer memory hybrid recall · 2026-12-29

- Added migration 319 to combine bounded trigram matching with PostgreSQL
  `simple` full-text matching for consented Customer memory. Owner identity,
  memory consent, expiry, secret redaction and result limit remain enforced;
  this improves lexical recall but is not vector-semantic retrieval.
- Extended the rollback-only PGlite contract with English and Arabic
  phrase-overlap memory recall cases. The local runner applied migrations
  315–319 and passed all four SQL contracts. No hosted schema replay or Zurich
  write was performed.
- Arabic-capable embedding quality, dialect recall and device cost remain
  unmeasured; the vector-memory requirement stays open.

## Admin capability routing checkpoint · 2026-12-29

- Reworked Admin tool selection to combine explicit intent keywords with
  domain rules and dependency expansion, and to include the last four user
  turns for follow-up requests. Added targeted selectors for coupon drafts and
  activation, branch-specific catalog changes, financial reconciliation,
  audience segments, kitchen and review metrics, and Arabic product ranking.
- On the 281-case multilingual fixture corpus, static expected-capability
  coverage rose from 351/458 (76.64%) to 458/458 (100%). Mean selected tool
  schemas fell from 26.36 to 12.14 per case. This measures local routing only;
  it is not model accuracy, live workflow validation, or hosted performance.
- Added bounded routing regressions for the 281-case corpus and a separate
  27-prompt natural-language set spanning English and Arabic dialect wording.
  It covers all 36 expected assignments after rewards-program and product
  ranking synonyms were added. Complete AI Edge
  suite passed 239/239;
  `deno check` passed; the local minimal-schema PGlite runner applied migrations
  315–319 and all four SQL contracts. Zurich production was not used.
- Remaining work includes semantic retrieval evaluation, held-out validation,
  hosted model-driven workflows, complete-schema replay, and the existing
  recovery gate. No deployment occurred.

## Customer home search backdrop · 2026-12-29

- Extended the green backdrop below the home search field by increasing only
  its bottom inset. The search field, header controls, and rounded bottom edge
  remain in the same relationship; the next section simply starts lower.
- Formatting and scoped diff checks passed. Tests and runtime visual QA were
  not run.

## Customer payment result redesign · 2026-12-29

- Reworked the payment result layout with a soft success/pending badge, a
  responsive order-and-total summary, and equal-width primary/outlined actions.
  A pending payment now uses a gold clock state instead of a green check.
- The content scrolls on short screens and keeps the footer actions inside the
  safe area. Existing confirmation semantics, reduced-motion behavior, demo
  handling, and Home refresh remain connected.
- Targeted Dart analysis and formatting passed. Flutter tests and emulator
  visual QA were not run.

## Customer receipt PDF and sharing · 2026-12-29

- Added an order-reference QR to the end of the thermal receipt; it uses the
  official invoice QR only when the server supplies that payload. The existing
  stepped feed animation now reveals the QR last.
- Added PDF copy creation, native OS file sharing, and a save-file flow. When a
  signed official invoice PDF is available the app downloads/shares those exact
  bytes; otherwise it creates a clearly labelled receipt copy with an order
  reference QR. Files are saved through the system picker.
- Added `pdf`, `share_plus`, `cross_file`, and `file_saver` after checking their
  current platform/API requirements against Flutter 3.51 and Dart 3.14.
  Formatting and targeted Dart analysis passed. Flutter tests and runtime
  device QA were not run.

## Customer category swipe · 2026-12-29

- Replaced the velocity-only horizontal drag detector in the category product
  area with a `PageView`. Swiping changes the active category and keeps the
  category tabs in sync; tapping a tab animates the product pages to match.
  Pages opened for a single category remain pinned to that category.
- `dart format` and scoped `git diff --check` completed. Flutter tests and
  runtime visual QA were not run.

## Unified Customer e-receipt · 2026-12-29

- Replaced the receipt page's split green backdrop and detached invoice card
  with one white surface containing the thermal printout, share action and
  embedded invoice details/download. The printer housing is solid primary
  brand colour; its coffee glyph is now the app logo. Share and invoice actions
  use outlined styling inside the unified surface.
- At this iteration, invoice reads and the receipt contents remained connected;
  the share-copy behavior described in the earlier pass was later replaced by
  the native PDF sharing flow above.

## One-time active-order status request · 2026-12-29

- Read-only query of authorized Zurich `orders.orders` found 16 orders:
  13 `completed`, 2 `ready`, and 1 `cancelled`. The screenshot-matched Madrid
  Cheesecake order is currently `ready`, which is why Customer groups it under
  Active.
- The owner clarified the one-time scope to active orders only. A fresh
  read-only query found exactly two, both `ready`; cancelled and already
  completed orders are outside scope. No database write was made because
  current Zurich backup/restore recovery is unverified and the existing
  Production recovery gate has not been cleared.
- Independently reduced the Customer order-action height to the shared 44 px
  token, then placed Track Order in the total row and shortened that control to
  40 px. Formatting and diff checks were run; Flutter tests were not.

## Customer orders follow-up · 2026-12-29

- The Customer Orders screen now uses a horizontal `PageView` coordinated with
  the Active/Completed/Cancelled tabs. A customer-scoped Realtime subscription
  watches updates to `orders.orders` and refreshes the current server-filtered
  bucket, so a completed order can leave Active while the screen stays open.
  The existing migration already includes this table in `supabase_realtime`; no
  database migration or deployment was made.
- Active tracking is below the order summary. Completed review, save-as-list
  and reorder actions share one equal-width outlined row. Review field
  decorations explicitly remove all inner borders and padding.
- Files were formatted and `git diff --check` passed. Flutter tests and runtime
  visual QA were not run in this pass.

## Moyasar 3DS callback deployment · 2026-12-29

- Deployed `moyasar-token-callback` version 8 to the explicitly authorized
  Zurich project `rvmrcmxktkfjaknohopv`; the dashboard showed version 8 ACTIVE
  with `verify_jwt=false`. The live fixture response was HTTP 302 and its
  `Location` was the app deep link `com.newcoffee.customer://moyasar-return`
  with only allowlisted payment fields. Hosted Edge Functions rewrote the
  previous GET HTML response to `text/plain`, so v8 uses an HTTP redirect.
- Saved exact remote function snapshots for v6 and v7 under `.tmp/` before
  replacing each version. No database write or migration deployment occurred.
  The pure Deno callback checks passed, as did 27 targeted Flutter payment
  tests. A debug APK was installed on emulator `5554`; Android resolved and
  launched the synthetic app deep link successfully. This does not prove a
  real successful Moyasar 3DS transaction end to end.
- Flutter app changes remain local. The production app configuration currently
  sets `USE_MOYASAR=false`, so no release APK was built or distributed. A
  customer app build with the deep-link handler is still needed for physical
  customers. Production database recovery remains unverified; the function
  deployment was scoped to this backed-up Edge Function and made no DB change.

## Zurich access and local Customer Agent continuation · 2026-12-29

- Reused the private Zurich configuration at
  `%USERPROFILE%\.supabase-migration-config\zurich-destination.env` without
  printing values. The destination ref is `rvmrcmxktkfjaknohopv`; the existing
  `aws-1-eu-central-2.pooler.supabase.com:5432` connection, TLS root CA, and
  password passed a read-only PostgreSQL preflight. Management API project and
  Edge Function reads also work with the saved token. No Seoul connection or
  production write was made.
- The Zurich migration ledger has 597 rows. Its latest entries use the
  destination's `20261229…` sequence. Local AI migrations 315 and 316 are not
  present in the ledger and remain local-only.
- The Zurich Migration token is active and its dashboard permission summary
  includes Backups read/write for the scoped project; the permission is not
  missing. The authenticated project dashboard identifies Zurich as Free and
  states scheduled project backups are not included; PITR is a Pro add-on
  starting at USD 100/month. The Management API backup list still returns 403,
  so its record-level status/date could not be read. Do not upgrade billing
  without explicit cost approval.
- The available 117-file encrypted recovery set is a **source-project** set,
  not a Zurich restore point. Its manifest/hash verification does not prove a
  Zurich restore. The latest local verification checked all 117 file hashes
  and explicitly returned `restore_verified=false`; there is no
  restore/readback receipt in that set. Required
  additional evidence: authorized current Zurich backup metadata; a compatible
  isolated Supabase restore rehearsal covering managed extensions and platform
  behavior; then read-only parity/readback checks for database, Storage bytes,
  Edge bodies/settings, Auth configuration and Vault handling, with recorded
  recovery results. Do not use Production as the rehearsal target.
- The Customer Agent server response already returned task checkpoint ID and
  state. Local conversation persistence, explicit resume/cancel controls, and
  the one-shot resume ID now connect to the server checkpoint. Resume binds to
  the task's original request hash, branch, and owned conversation. A 120-second
  inactivity threshold and execution-generation fence allow stale read recovery;
  old Edge calls cannot checkpoint after a replacement execution. Task status
  refreshes on chat restore and app resume. Memory opt-out removes task rows and
  clears local server links while retaining local chat text. Customer/handler
  Deno tests passed 99/99 and `deno check` passed. Focused Flutter
  conversation/LLM/learning/storage/orders/page tests passed 70/70; targeted
  analysis passed after correcting two test lint issues (53.5s). Admin
  assistant durable-task/workspace coverage passed 42/42. Forward migrations
  315/316 and rollback-only SQL tests remain local and unexecuted in an isolated
  database. The Moyasar 3DS callback remains
  a separate application/function change and is not part of the AI release.

## Agent Runtime continuation · 2026-12-29

- Added a branch-bound Customer comparison tool backed by the existing live
  catalog-search route. It rejects one-row or unpriced comparisons and includes
  verified price/availability rows in Customer answer sources. Customer and
  handler Deno tests passed **99/99**; handler type-check passed.
- The broad focused Customer conversation, learning, model-request,
  storage-scope, and Orders Flutter set passed **55/55**; the latest
  conversation/LLM/learning rerun passed **44/44**. Admin assistant
  conversation/task UI tests passed **42/42** from `app/admin_app`. Targeted
  analysis of 12 changed Customer/Orders files found no issues (149.6s); the
  final eight-file conversation/LLM analysis also found no issues (100.7s).
- Customer conversation IDs now survive local history save/reopen and flow in
  the next Edge request. New `assistant_recent_conversation_messages` reads
  only the authenticated owner's selected transcript; preference memory stays
  in its existing consent-governed path. Customer/handler Deno tests again
  passed **99/99**, and handler type-check passed. A rollback-only SQL test
  was added for cross-conversation and cross-owner isolation. The new SQL
  migration/test have not been run against an isolated database.
- Memory opt-out now invalidates an in-flight model turn before it can save a
  task checkpoint, removes server conversation/task anchors and updates local
  conversation rows. A regression test covers this consent boundary. Customer
  stale task status decoding was also added. The focused Flutter set passed
  70/70, handler Deno passed 99/99, shared runtime/Customer/Admin agent Deno
  passed 118/118, and handler type check passed. Targeted analysis passed with
  no issues after those corrections (53.5s); the two-file Flutter rerun passed
  28/28.
- Customer task recovery now reloads up to 20 owner-scoped transcript turns,
  finds the original user turn by SHA-256, and replans from that exact text.
  If the owner-scoped conversation no longer contains the turn, recovery fails
  closed before model inference. Handler tests verify both paths and pass
  99/99; the handler type check passes. Migration 316 now rejects a resumed
  plan that changes the tool or dependencies of an already completed step.
  Its rollback-only SQL test adds a stale-recovery mutation case but cannot be
  executed until an isolated PostgreSQL/Supabase environment is available.
- Shared Agent Runtime now treats a successful read retry as recovery of that
  evidence path while keeping the original failed attempt in diagnostic trace.
  A Customer regression test makes the model observe a read failure, replan,
  successfully read current evidence, and complete. Shared runtime/Customer/
  Admin tests passed **119/119**; handler tests passed **99/99**, with handler
  type check and formatting passing.
- Customer tasks now attach the bounded read-only agent run to the Edge runtime
  background lifecycle after the first durable plan checkpoint. The final
  answer/sources and assistant transcript are committed atomically on the
  owner-scoped task row under the current consent lock; opening or resuming the
  chat retrieves and appends the result. The SQL contract checks that both
  writes commit together, but it cannot be executed before isolated PostgreSQL
  is available.
  Mocked background dispatch, result checkpointing/retrieval, stale recovery,
  and deduplicated UI insertion are covered by handler and Flutter tests.
  Handler passed **99/99**, shared runtime/Customer/Admin agent tests passed
  **119/119**, the focused Customer order/conversation/learning/LLM set passed
  **59/59**, and Admin assistant UI/background polling tests passed **43/43**.
  Targeted Customer and Admin analysis reported no issues (59.8s and 3.1s).
  Admin read plans now dispatch through `EdgeRuntime.waitUntil`, checkpoint the
  answer under the task lease generation, and refresh an open panel every five
  seconds for up to 90 seconds. Migration `20261229144900` and both Agent SQL contracts
  remain unexecuted in an isolated database, and hosted runtime behavior is
  unverified. Supabase
  documents that `EdgeRuntime.waitUntil` keeps the isolate alive only until
  completion or its hard runtime limits; durable recovery remains the
  checkpoint fallback.
- Continuation rerun: the complete AI-assistant Deno set passed **218/218**;
  Admin panel tests passed **43/43**; the affected Customer orders test passed
  **8/8**. Targeted Admin analysis found no issues. Customer orders analysis
  found no issues (104.6s). Static review confirmed the Admin
  background dispatcher is entered only after an initial read-only plan is
  durably checkpointed; later writes remain confirmation-preview gated. No
  isolated SQL validation, live provider workflow, or Zurich deployment was
  performed.
- Local learning-seed structural check parsed all **1,272/1,272** rows, found
  zero contract violations, duplicate candidate keys, or exact duplicate
  utterances, and confirmed 53 canonical scenarios with four generated
  variants for each of six dialect labels. The dataset generator's four Deno
  contract tests passed. Semantic quality and held-out
  retrieval effectiveness remain unmeasured; no examples were ingested.
- No deployment or live model workflow was run. Customer durable tasks,
  background source implementation, and confirmation-gated model cart actions
  are not live verified. Admin result persistence is now implemented in source;
  background dispatch, durable answer recovery, and bounded in-session result
  refresh are implemented in source but not live verified. The server
  resume/cancel flow and consent-gated semantic memory path are implemented in
  source but not live verified.

## Continuation checkpoint · 2026-12-29

- Local-first continuation: Customer model routing now skips an external call
  when the answer carries an explicit reviewed-article grounding marker.
  Admin checks stable local facts and approved article retrieval before the
  model Agent Runtime; a repository test proves a retrieved article bypasses
  `admin-ai-agent`, while operational questions remain on its permission-
  scoped path. Customer local-first tests passed 10/10 and the deterministic
  76-task routing fixture recorded 59 previous-policy requests versus 5
  current requests (91.5% reduction in that fixture; not a held-out or
  production-call result). Targeted Customer analysis found no issues. Admin
  offline-responder tests passed 41/41 and targeted analysis of both source
  files plus test found no issues. No embedding runtime/model was added:
  candidate packages lack cross-platform Arabic evidence and some conflict
  with app platform minimums. Shared semantic retrieval and independent
  dialect/device evaluation remain unfinished.
- Additional persisted-memory and conversation isolation tests passed **76/76**
  for Customer; Admin panel plus offline-responder tests passed **80/80**
  before the approved-knowledge route was added.
  The complete local AI-assistant Deno set passed **234/234**, and the Edge
  entry point type-checked. Deno formatting differences in `admin-agent-prompt.ts`,
  `learning-dataset.ts`, and `index.ts` were corrected; formatting check now
  passes across all 22 AI-assistant files. The Deno suite and type check passed
  again after formatting.
- Local PostgreSQL-compatible PGlite fixture applied the Admin task-result
  migration and passed role-scoped writes/reads, conflict rejection, direct
  write denial, and generation fencing checks. This is a local fixture, not a
  full Supabase schema verification. Zurich is production, no isolated
  environment is available, and its recovery state remains unverified; no
  migration or AI workflow was run there.
- Extended the PGlite fixture to apply Customer migrations 315/316 and execute
  both rollback-only Customer SQL contracts. They pass against a minimal local
  Supabase-compatible schema. This exposed an invalid implicit function alias
  in both test scripts (`assistant_log_message` was referenced as `logged`);
  explicit aliases are now present and both contracts pass. This does not
  replace replay against the complete Supabase schema or hosted verification.
- Promoted the PGlite Customer contract runner to
  `tools/testing/assistant_pglite_contracts.ts`, with its limited schema
  coverage stated in the source. It reran migrations 315/316 and both SQL tests
  successfully. Customer learned-intent recency now refreshes when a repeated
  successful lesson keeps the same intent; a 300-entry eviction regression
  proves a refreshed lesson survives. Near-duplicate lookup now prefers the
  strongest match and chooses the newest recorded intent on ties; negative
  feedback retracts the same selected near-match. Lessons expire after 180
  days without confirmation, and v2 local maps migrate to timestamped entries.
  Customer learning tests passed **26/26** and targeted analysis found no
  issues (63.1s).

- `OrderGroup` exposes `orderId` as its stable domain identity; the order list
  now keys cards by that field. `orders_page_test.dart` passed 8/8.
- Agent results retain the selected product across turns. Selecting an item and
  saying “add it to cart” now creates the existing confirmation draft. Signed-in
  cart writes flush server sync before reporting success. Agent/cart/order tests
  passed 34/34; targeted Flutter analysis passed and reported no issues.
- Current Zurich remains Production. No deployment, live model workflow, or
  customer mutation was run. Customer durable task/background resume and Zurich
  recovery verification remain unfinished.

## Agent Runtime priority correction · 2026-12-29

- Added a Customer-only, authenticated `customer_agent` route to the existing
  Edge handler. It runs `runCapabilityAgent` with a separate read-only registry
  bound to the selected branch and the caller JWT, using the existing
  `assistant_search_knowledge` RPC. The Flutter LLM client opts into this path
  only for a signed-in, branch-selected, non-web-search turn;
  other turns retain the prior path. Empty retrieval cannot satisfy the
  required evidence gate. Customer sources are returned for the UI. The agent
  forwards only the latest user turn, excluding legacy client-assembled shop
  context; prior turns now come from the caller-scoped server transcript only
  when fresh memory consent is enabled. Caller-scoped preference memory is
  retrieved by query under the same consent; only non-secret, sufficiently
  confident preferences enter a bounded data block. Consent-off tests verify
  that no transcript or memory RPC is called. The focused four-file Edge set
  passed 213/213; handler type-check passed.
- A second Customer-only read tool calls the owner-scoped
  `get_my_cart_snapshot` RPC for the selected branch and exposes product IDs,
  quantities, counts and revision, omitting notes and other fields. Cart-related
  requests require observed cart evidence. The
  Customer/handler test set passed 97/97 after this addition.
- A third read tool uses the Customer app's existing `catalog-search` Edge
  route with the branch bound on the server and an optional maximum price.
  Direct authenticated `search_products` returned 403 on Zurich, so the tool
  was corrected to use the supported Edge route; an authenticated read-only
  probe there returned six rows. It projects current effective
  price and availability, omitting image URLs and unrelated fields. Budget
  questions require this evidence. Customer/handler tests passed 98/98 after
  the addition.
- The owner supplied test account credentials in chat and confirmed they are
  on Zurich Production, not an isolated environment. Credentials were used
  only in transient authentication commands and were not printed or saved in
  project files. Read-only authenticated probes passed for both accounts,
  Customer consent/knowledge/cart/memory and Admin conversations. No model
  call or business mutation was run; recovery/isolated safeguards still gate
  deployment and state-changing workflows.
- A staff-authenticated read-only Zurich `list_admin_capabilities` call returned
  53 registered capabilities (36 reads, 17 confirmation-gated previews).
  This confirms the deployed registry inventory only, not provider execution.
- A focused handler test exercises a multi-tool customer request: the model
  selects current-shop and cart reads, both execute under the same caller JWT,
  then the model receives both observations. This uses a mocked provider/RPC,
  not a Zurich live model. The full four-file Edge set passed 212/212.
- Customer agent source IDs now select product cards from the refreshed local
  branch snapshot; a focused Cubit test passed. No model-directed cart write
  was added. The cart read projects product IDs and quantities (notes omitted)
  so a future confirmed action can be verified by readback.
- Edge Customer/handler tests passed 97/97 after the empty-evidence guard;
  the earlier broader Edge set passed 211/211 before that final guard.
  Focused Flutter tests passed 27/27 and targeted Flutter analysis found no
  issues. Deno type-check of the handler passed.
- No Zurich deployment or genuine model/provider interaction was performed.
  This route has three read tools; cart changes, persistent customer agent tasks,
  semantic memory, and background workflows remain open.
- Owner prioritized a genuine shared server-side runtime over isolated chatbot
  fixes. Extracted bounded tool-batch primitives into
  `supabase/functions/ai-assistant/agent-runtime.ts` and integrated them into
  the existing Admin model/tool loop. Independent reads run with at most three
  concurrent calls; ready reads precede a write preview, and at most one
  preview is prepared before confirmation.
- Focused Deno runtime and Admin agent suite passed 115/115. This is local
  code verification, not a Zurich deployment or live provider workflow.
- Next dependency: integrate Customer with a separate authorized tool registry
  and the shared runtime; preserve the current local fallback. Then establish
  authenticated Zurich, provider, persistence and interruption evidence.

## Assistant intelligence upgrade · 2026-12-29

- The owner requested a staged Customer/Admin agent upgrade on Zurich only. First
  slice prevents a negatively rated Customer reply from replaying its learned
  local intent; exact and near-identical lessons are removed within the current
  account scope. No database or Edge deployment was made.
- Focused Customer tests passed 21/21 after the change. Targeted analysis of
  four affected Dart files reported no issues. A read-only anonymous
  Zurich GET check observed `ai-assistant` 200, `admin-ai-agent` 401,
  `admin-ai-learning-worker` 401, and dispatcher 405. These statuses establish
  route reachability only, not deployed version, scheduler state, authenticated
  behavior, or provider success.
- Next: establish a reviewed intelligence and latency baseline, inspect Zurich
  learning/scheduler state with authorized read access, and implement the next
  dependency-ordered slice. Preserve existing unrelated working-tree changes.

## Customer permissions, phone inputs, and navigation · 2026-12-29

- First launch calls the native location and notification permission requests
  sequentially; the two duplicate in-app rationale dialogs and their Settings
  paths were removed. A new once-only marker lets installations that previously
  skipped those explanations reach the native requests after upgrading.
  Customer phone hints and reduced-motion-aware 180 ms route transitions remain.
  Android permission declarations and iOS usage/push configuration were reviewed.
- Earlier focused batches passed **106 tests**, including Google Sign-In
  regression coverage; the prior permission, phone-hint, and route set passed
  **9/9** before this UI removal. The current edit has not been test-run or
  analyzed.
- Built and verified the signed Release APK at
  `.tmp/customer-permissions-phone-navigation-20261229/customer-release.apk`
  (SHA-256 `535E7F2EA3F4D524F83D69BB1E1AE4EDB0571DDE58478726C21206C8428620CB`).
- A later clean `flutter build apk --release` passed in **293.6s** and produced
  `build/app/outputs/flutter-apk/app-release.apk` (**83.1 MB**). The initial
  compile errors came from stale Gradle plugin compile jars; the
  `flutter_image_compress_common` KGP compatibility warning remains.
- Android runtime permission prompts and comparable Profile/Release route
  timings remain unverified: the existing emulator stalled and then stayed
  offline, and the fresh QA AVD also failed to come online. No usable baseline
  or after measurements were captured. The temporary QA AVD was removed. iOS
  runtime testing was unavailable on this Windows host.

## Current continuation

- The owner's Google account is now registered on the Android emulator and is
  on Zurich's OAuth Testing audience. A real native sign-in using the Zurich
  Web server client failed in Google Credential Manager (`28444`). A diagnostic
  build using the existing legacy-project Web client passed native account
  selection and reached Zurich Auth, where the ID-token exchange returned 400.
  Zurich's Auth log gives the exact reason: `Unacceptable audience in id token`
  for that legacy Web client. A fresh Zurich Google provider page showed Google
  enabled, Skip nonce checks on, and only the Zurich Web Client ID saved. The
  earlier four-client readback was stale and is superseded. The owner confirmed
  adding that specific legacy Web client as a second accepted audience. A
  fresh provider navigation read back both saved IDs. The real Android build
  then signed in through native Google, reached the signed-in Home/profile,
  restored its session after force-stop/relaunch, and returned to Sign In on
  logout. Web and iOS continue using their Zurich client IDs. Public availability
  through the legacy Google project has not been verified.
- The emulator had a System UI ANR at its original 1344x2992, 480 dpi
  display setting. A temporary 720x1600, 280 dpi override made Home and
  Add Account responsive. The original display settings were restored after
  the native sign-in test. The account was added through Android's own UI;
  its credentials were not read or handled.
- Matched authenticated Zurich workstation search calls (3 warmups, n=30)
  improved p95 **2445.6 → 632.9 ms** after the Customer app requested
  `forceFunctionRegion=eu-central-2`. All pinned calls reported the Zurich
  region and returned the same body as the default route. Admin dashboard
  and order RPCs on this workstation measured p95 231.9 and 235.3 ms;
  Admin first-load order/branch reads now start together. These are not
  physical-device or full-screen performance claims.
- Focused Customer search tests passed 11/11 and Admin Orders tests passed
  14/14. Targeted analysis passed for both changes. The two temporary private
  test-password define files under `.tmp/supabase-migration/` were removed.
  The Customer AAB and Web release outputs were rebuilt and staged as `-v3`;
  the unchanged Admin Web output remains `-v2`. The signed AAB's signer matches
  the recorded production key. Both Web JS bundles and the new AAB contain
  Zurich and no Seoul project reference; the AAB contains Android's approved
  legacy-project Web audience. Current hashes are in
  `.tmp/supabase-migration/final-release/manifest.json`. The earlier password
  scan covered 10,424 Git-visible, log and `-v2` staged-artifact files (one
  active PostgreSQL log separately) and found zero test-password matches.
  Google configuration tests passed 18/18 after the native sign-in fix.
  Details are in
  `FINAL_SERVER_INDEPENDENCE_PERFORMANCE_20261228.md`.

## Previous finalization checkpoint · 2026-12-29

- The earlier Zurich access-control deep-link observation is superseded by
  the current browser session's direct project/provider access above.
- Both app endpoint guards reject Seoul before HTTP client creation.
- Authenticated Customer and Admin Zurich runtime probes both passed with
  Seoul routed to a dead local proxy and zero Seoul attempts. The Admin probe
  verified a staff session and dashboard read, then signed out. Migration and
  server-independence work is closed.
- Offline Profile sweeps captured 53 Customer routes and 46 Admin
  destinations. Focused Add Card raster p95 improved 118.291 to 58.810 ms;
  Product Details raster p50/p90 improved while p95 remained flat. These are
  synthetic emulator measurements, not a physical-device acceptance claim.
- The Admin full suite completed once (1,977 passed, 5 skipped, 0 failed).
  The Customer full suite completed once before the final golden correction
  (2,108 passed, 44 skipped, 1 failed); its remaining Product Details test now
  passes 1/1. No full suite was repeated.
- Final optimized release artifacts have been rebuilt and staged: signed
  Customer AAB plus Customer and Admin Web outputs. AAB signature and SHA-1
  match the preserved production key. Current hashes and paths are in
  `.tmp/supabase-migration/final-release/manifest.json`.
- The earlier project-permissions blocker was superseded by direct provider
  access in the current native browser session.

## Current continuation · 2026-12-28

- The mandatory native Google flow and current remote setup gates are recorded
  in [FINAL_SERVER_INDEPENDENCE_PERFORMANCE_20261228.md](FINAL_SERVER_INDEPENDENCE_PERFORMANCE_20261228.md).
- Native Android SDK UI opened on the emulator and cancellation returned to the
  app. No Google account was configured on that emulator, so a successful token
  exchange was not verified. Auth/session focused tests passed 92/92.
- Existing Android clients map to the current local debug/release fingerprints
  and can be reused through Zurich's accepted Google client list. Zurich
  provider access, consent publication, Play App Signing SHA-1 and real-device
  account sign-in remain open.
- Existing performance measurements are in
  `docs/supabase-migration/ZURICH_APPLICATION_BENCHMARK_20261229.md` and
  `PERFORMANCE_EXECUTION_20261226.md`. Search/Admin p95 tails and broad
  screen/device coverage remain open; no broad performance pass is claimed.

## Prior verified checkpoint · 2026-12-29

## Final application cutover · 2026-12-29

- Owner-approved cutover is complete. Customer and Admin source defaults,
  development/production config and built release artifacts target Zurich.
  The Customer production config has `USE_MOYASAR=false`; the development
  sandbox configuration remains intact. No Live payment was attempted.
- All 14 prepared Zurich cron jobs were activated using the supported
  `cron.alter_job` function after guarded dependency/uniqueness checks. Live
  read-back confirmed 14/14 active, unique commands, no Seoul URL, no pending
  pg_net request or worker run, and both Moyasar dispatch rows still disabled.
  The first four due jobs completed successfully.
- The final Customer Android AAB is signed (82,699,805 bytes; SHA-256
  `1888EF8C42258F1860F6E77C8D53D133F76F1CD0DD998630496F57AF5B98F1FC`).
  Customer Web and Admin Web `main.dart.js` SHA-256 values are recorded in the
  manifest at `.tmp/supabase-migration/final-release/manifest.json`.
  Compiled Customer/Admin outputs contain zero Seoul Supabase reference
  strings. No artifact was published to an app store.
- Actual post-switch smoke results: authenticated Customer sign-in/catalog
  read passed, authenticated Admin sign-in/dashboard read passed, and a
  Zurich Firebase Android test push was accepted and delivered to the emulator.
  Google Web client ID matches the private Zurich OAuth client configuration.
  Previously verified Brevo SMTP, Storage SHA-256 parity, and Realtime checks
  were unchanged and not repeated.
- Customer Live card/Mada remains disabled until valid Moyasar Live credentials
  are configured. Physical iOS Apple Pay verification remains a separate
  release gate. Seoul and all existing backups remain preserved.
- The unavailable source design image had no matching Zurich object. Its stale
  URL was cleared from both active Zurich design settings under guarded
  migration `20261229105000`; the existing UI empty-image fallback is active.
  TLS-verified database read-back confirms the ledger row, zero stale design
  URLs, 14/14 active jobs, and zero Seoul cron commands.

## Authenticated Customer checkout and Admin refund

- Completed a real Customer Flutter integration checkout against Zurich and
  Moyasar Test Environment, using test card/3DS. The final successful provider
  payment is `ab4f5546-cfe1-47e0-a3f7-7a4266ca2d33`; Zurich checkout intent
  finalized as order `6a546834-7342-42dc-a1da-94227a74b425`,
  `ORD-2026-001170`, 12 SAR, paid. The Customer test exited 0.
- An authenticated Admin Flutter integration run loaded the paid order through
  its Admin order repository and invoked the supported full refund workflow.
  Test exited 0. Refund `f6c7b675-37ee-464b-943e-cd2a088cca6b` succeeded.
- Read-only Zurich and Moyasar Test Environment verification: order cancelled
  and payment refunded; transaction `07af6a53-bd01-4b83-a702-79853a58ae6a`
  refunded and server-verified; requested/confirmed refund 12.00 SAR; provider
  reports 1,200 of 1,200 minor units refunded. Both `payment_paid` and
  `payment_refunded` webhook receipts processed and reconciliation-verified,
  one attempt and zero duplicates.
- Customer test command:
  `flutter test integration_test/zurich_customer_checkout_probe_20261229_test.dart --device-id emulator-5554 --dart-define-from-file=.tmp/supabase-migration/zurich_customer_checkout_defines.json --reporter expanded`
- Admin test command:
  `flutter test integration_test/zurich_admin_refund_probe_20261229_test.dart --device-id emulator-5554 --dart-define-from-file=../../.tmp/supabase-migration/zurich_admin_refund_defines.json --reporter expanded`
- Temporary test source files and Admin define were removed after both passed.
  Financial rows and test identities remain associated for audit continuity.
  Seoul and Moyasar Live were not contacted/changed.
- Refund-effects returned `legacy_no_allocation`. The completed refund has its
  refund snapshot and financial rows; the direct repository test bypassed the
  UI review/allocation-plan path. No audited financial history was changed.
- The profile `contact_phone` failure is explained by missing authenticated
  column UPDATE grants on the security-invoker `public.profiles` view. A
  narrowly scoped ACL migration passed in isolated PostgreSQL; production
  application remains gated on verified recovery safeguards.
- The complete Seoul reference inventory and classifications are in
  `docs/supabase-migration/SEOUL_REFERENCE_AUDIT_20261229.md`. It records active
  Zurich service URLs, two enabled Seoul Moyasar dispatch rows, the dormant
  Admin AI scheduler guard, and two missing Zurich design-image references.
  The service-routing/profile corrections are now applied and live-verified
  under the scoped owner exception; all 14 jobs remain inactive.
- pg_net discrepancy is resolved as TTL/archival lifecycle: 78 historical
  responses are preserved in the archive, 10 unexpired rows are in Zurich's
  live response table, and the queue is empty. No requests were replayed.
- Zurich's managed backup API has no restorable record and independent
  detached-backup custody/read-back remains unverified. A fresh encrypted
  read-only database dump stalled before data output; its incomplete header
  was removed. The owner approved a narrowly scoped exception for only the
  two reversible configuration migrations below; no other production
  protection was changed.
- Applied `20261229103000_zurich_pre_cutover_service_routing` and
  `20261229104000_customer_profile_view_update_acl` in guarded transactions
  and recorded both in the Zurich migration ledger. Email/push URLs now target
  Zurich; both Moyasar worker rows are Zurich-bound and disabled; the Admin AI
  scheduler URL guard now accepts Zurich. All 14 scheduled jobs remain
  inactive. The profile-view grant is least-privilege and passed an
  authenticated Flutter repository update. Migration rollback arrays are
  recorded in the ledger; isolated forward/rollback rehearsal passed.
- Fresh read-only verification on 2026-12-29 confirmed both migration rows
  have rollback statements and every captured pre-change email/push URL,
  worker ref/enabled value, scheduler definition, and profile ACL reversal
  matches the live rollback ledger. Captured configuration SHA-256:
  `c090db803c119d8f4701934c7402773896896f9044624db8e4ce4eb778423805`;
  profile ACL snapshot SHA-256:
  `302da5e3f243ffb5495f6a0eb2a4b20a777f8425f608a1830842904f4849b12b`.
  Zurich still has 14 total jobs and zero active jobs.
- Real Zurich app repository measurements (Android emulator, 3 warmups, n=30)
  and the matched public catalog comparison are recorded in
  `docs/supabase-migration/ZURICH_APPLICATION_BENCHMARK_20261229.md`. For the
  same 4,831-byte public 20-product response, existing frozen Seoul p50/p95/p99
  was 1092.3/1700.1/1881.7 ms; Zurich measured 381.8/661.6/812.7 ms. Customer
  authenticated featured products p95 was 348.7 ms, search p95 3061.4 ms,
  Admin dashboard p95 1034.7 ms, and Admin orders p95 1609.6 ms. No equivalent
  authenticated Seoul workload was collected.
- Zurich Admin production config and web review build succeeded. The Customer
  Zurich review build succeeded with Moyasar disabled. The saved Seoul
  `.env.production` files were restored byte-for-byte. Customer card/Mada
  release config remains blocked because its existing production env has no
  valid `pk_live_` publishable key; Moyasar Live was not touched.
- Continue remaining acceptance tasks in `TASK_BACKLOG.md`; do not repeat the
  successful checkout/refund unless a change invalidates it. Production-write
  safeguards in the repository `AGENTS.md` remain binding.

---

# Historical checkpoint · 2026-12-28

## Continuation evidence · 2026-12-28

- Direct authenticated read-only Storage downloads were obtained from Seoul
  through the authorized Management API, then compared to Zurich by SHA-256:
  all 18 objects match byte-for-byte (3,918,077 bytes total). No object was
  written or changed.
- Dedicated Zurich-only Customer and Admin accounts were created and used for
  authenticated REST/RPC checks. Customer product/category reads and active
  branch lookup passed; Admin's staff record resolved to the intended
  `staff` role. Both sessions were signed out. Test Auth users, staff rows,
  generated registration events and test search quota rows were removed and
  checked absent. No order, payment or provider write was made.
- A fresh frozen-source archive contains 328 COPY tables / 11,327 rows
  (snapshot `0df83a9c44b799028fc765ad0caecf35f497eae9b3622ec5ad8d12e4a734d788`).
  The content audit found 11 table-level differences. These are scoped to
  project-bound Auth runtime, Zurich-owned identity/session state, managed
  Realtime/Storage migration timestamps and subscriptions, and a Zurich-only
  dashboard-feed invalidation row. Current catalog option tables match
  directly. The remaining 11 omitted/service-managed tables are documented
  in `docs/supabase-migration/ZURICH_REMAINING_ACCEPTANCE_20261228.md`.
- All 23 deployed Edge Function packages still match the accepted 49-file
  source set. Safe live probes passed for the two read-only GET functions;
  19 invalid-token POST guards returned 401. `catalog-search` was also
  exercised and its test quota row removed. The malformed-body probe returned
  400. OPTIONS returned 2xx for 15 handlers and 405 for eight handlers that
  do not accept OPTIONS. These are guard/runtime checks, not complete
  authenticated provider workflows. The isolated Deno suite remains 467/467.
- Profile route sweeps completed on the Android emulator: Admin 46 routes and
  Customer 53 routes, using synthetic offline preview inputs. They are
  exploratory UI measurements, not populated-backend or release-device
  acceptance benchmarks.
- Moyasar documentation confirms the webhook setup flow requires an
  authenticated dashboard and one-time endpoint verification. The shared
  merchant currently has a verified Seoul endpoint and the docs do not
  establish per-project sandbox event routing. No Zurich webhook was added
  and no charge/refund was created. The native Brave tab is open at the
  entity account login page; the owner must sign in and pass Cloudflare before
  endpoint routing can be inspected safely. Keep the Seoul endpoint intact.
- Seoul, its recovery set and both app defaults remain unchanged. The final
  application switch remains approval-gated.

- Owner-approved Seoul freeze is active: Supabase dashboard read-only mode,
  database default `transaction_read_only=on`, all 14 cron jobs preserved but
  inactive, and zero queued pg_net requests. This is a managed soft freeze;
  privileged sessions could still explicitly request read-write. Seoul rows
  were not deleted. The 117-file D: recovery set remains intact.
- The atomic Zurich synchronization committed from one read-only Seoul
  statement snapshot. Exact row-content verification passed for the 12
  persistent delta tables, with one Zurich-owned Google identity retained for
  an existing source user. The catalog timestamp trigger was disabled only
  inside the sync transaction and verified enabled afterward. A read-only
  integrity check passed all 529 foreign keys.
- A fresh direct source-to-Zurich read-only verifier now passes all 12 delta
  tables: 0 missing rows, 0 extra rows, and 0 changed cells. Both DB clients
  confirmed read-only mode. `node --check` passed for the sync and verifier
  scripts. This closes the changed-table content gate, not every project-wide
  parity or application acceptance gate.
- Project-bound Auth challenges/sessions/refresh tokens, one-time tokens,
  realtime subscriptions, and inactive schedule state are not treated as
  portable business records. `realtime.schema_migrations` versions and
  `storage.migrations` names/hashes match; managed execution timestamps differ
  because Zurich restored them independently.
- Source Storage metadata for all 18 objects matches the encrypted backup;
  Zurich's 18 object bytes match that backup (3,918,077 bytes). Source bytes
  were not re-read after the freeze, so current source-to-destination byte
  parity is not claimed independently of that metadata/backup evidence.
- Downloaded Seoul and Zurich Edge Function source trees match the accepted
  source snapshot for 23 functions / 49 files. The isolated Deno suite passed
  467/467; only two safe live GET probes are recorded. The Management API's
  raw deployment-body artifacts differ from the archived packages, so raw
  bundle byte parity is not claimed.
- Google OAuth sign-in, Brevo SMTP delivery, and Firebase test push have prior
  successful evidence. Moyasar tokenization passed; sandbox charge/refund and
  Apple Pay remain unverified. Full authenticated Admin workflows and
  23/23 live behavior coverage remain incomplete.
- Both normal Flutter app defaults still point to Seoul. No app switch or
  final cutover occurred. Off-machine recovery custody remains an accepted,
  unverified risk.

- Google owner consent was submitted for Zurich Auth. The first stale callback
  expired at stopped `localhost:3000`; a fresh sign-in from the Zurich-configured
  test app on `127.0.0.1:8767` then succeeded. The authenticated app showed the
  owner's profile, home/catalog and `latte` search results. A read-only Auth
  check found exactly one matching owner record with a Google identity. No
  duplicate was created. The temporary `8767` redirect was removed and the
  saved prior empty Auth allow-list was restored and verified. Session refresh
  and logout were not separately tested.
- All 23 Edge Functions are deployed to Zurich from the current repository
  source; inventory and `verify_jwt` checks matched, active cron jobs and queued
  `pg_net` requests were zero. The isolated Deno suite passed **467/467**.
  Safe live GET checks passed for `ai-assistant` and
  `moyasar-token-callback`; this is not functional verification of all 23
  functions. Payment, mail, SMS and privileged side-effect paths remain
  untested or intentionally inactive.
- Brevo SMTP authentication and actual test delivery passed earlier. A new
  read-only `/v3/senders` check returned HTTP 403; sender inventory/active
  status cannot be confirmed with the current REST key. No mail was sent by
  this check.
- The earlier pending-sync note below is superseded: the approved freeze and
  atomic delta sync are complete. Remaining acceptance gates are complete
  all-table/runtime classification, direct frozen-source Storage byte parity,
  authenticated Admin workflows, broader live function behavior, safe
  Moyasar sandbox/refund and Apple Pay checks, and final app cutover. No app
  switch or cutover occurred. Off-machine recovery custody remains the
  explicitly accepted, unverified risk.

# Historical OAuth checkpoint before consent · 2026-12-27 (superseded above)

- Owner-supplied Web OAuth JSON was validated locally without displaying
  values: Zurich client ID matches, secret is present, and the Supabase
  callback is included. Configured only Zurich Auth; read-back confirms the
  provider is enabled and the secret is present. A read-only handshake reached
  Google with HTTP 302. Seoul was not contacted.
- Read-only Zurich Auth listing found the owner account among two users. The
  Customer web OAuth flow selected `ahmedshokry8001@gmail.com` and reached
  Google's consent page for name, profile picture and email. **Owner consent
  is pending; sign-in is not yet verified.**
- A real web attempt exposed that `google_sign_in_web` does not implement
  `authenticate()`. Fixed web to use Supabase PKCE OAuth while retaining the
  native ID-token flow. Focused Google auth/config tests passed 20/20.
- Zurich Auth temporarily allows `http://127.0.0.1:8767` for this isolated
  callback test. The prior empty allow-list is saved outside Git at
  `%USERPROFILE%\.supabase-migration-config\zurich-auth-redirects-before-local-test.json`;
  restore it after the test.
- No application source config was switched and no cutover occurred. Keep the
  browser consent page open until the owner decides whether to press Continue.

# Latest: Google OAuth UI state and sign-in blocker · 2026-12-27

- Authenticated native Brave session is on Google project `new-coffee-zurich`.
  It shows one Web client, `Zurich Supabase Auth`; its redirect URI already
  matches `https://rvmrcmxktkfjaknohopv.supabase.co/auth/v1/callback`. The
  project is separate from Seoul, so rotating this Zurich client will not
  invalidate Seoul. No Android/iOS OAuth client rows are present.
- A Zurich Web OAuth client secret appeared in an earlier browser tool result;
  do not use it. Read-only Zurich Auth config reports Google disabled and a
  client ID that does not match this Web client; no Auth setting was changed.
  Computer-use credential policy requires the owner to perform the final
  secret create/reset action. Save the replacement JSON directly in the
  private config directory, then resume Auth provisioning and sign-in tests.
- Since that read-only check, only Zurich `external_google_client_id` was
  staged to the listed Web client. Read-back confirmed Google is still
  disabled, the secret digest is unchanged, and Seoul was not contacted. The
  Web client's callback was already correct. Android/iOS OAuth rows are not
  present in the Google client inventory, and the new Firebase files contain
  no native OAuth client IDs.
- Added build-time `GOOGLE_IOS_CLIENT_ID` support while retaining the existing
  source default. `tools/test_prepare_flutter_config.ps1` passed 37 checks;
  focused Google build-override and existing sign-in config tests passed. No
  app configuration was switched.
- The in-app browser still reports missing project access for the same account;
  the original native Brave session has project access. Do not grant broader
  IAM access based on the stale in-app error.
- Existing Jazan network/API/PostgreSQL benchmark is documented in
  `docs/supabase-migration/ZURICH_BENCHMARK_20261227.md`; it already has 100
  samples per phase and is not repeated here. It is not authenticated
  application workload evidence.
- Seoul, the encrypted D: recovery set and both app source configurations are
  intact. No final sync or app switch occurred. Independent backup custody is
  still the user-accepted, unverified risk.

# Latest: Zurich integration and app verification · 2026-12-27

- Brevo Auth SMTP is configured in Zurich; TLS/Auth passed. A real SMTP test
  message was accepted and found in the owner inbox. The Brevo REST email test
  returned HTTP 201; `/v3/account` still returns 403, so account-read scope is
  unavailable. No sender/template changes were made.
- Moyasar test-key API auth returned HTTP 200. A documented Mada `save_only`
  tokenization test passed and the test token was deleted (204); no payment or
  refund was created. A verified Seoul webhook and a verified Zurich webhook
  are registered, so sandbox payment events are deferred to protect Seoul.
- Zurich Firebase Android/iOS app configs were identity-checked and kept in
  the private config directory. A real FCM notification reached the Pixel 10
  Pro XL emulator and the integration test passed. The original Android config
  was restored byte-for-byte.
- Customer/Admin Zurich web builds passed with isolated define files. Customer
  opened to Welcome with location permission denied. Admin remained at its
  startup auth gate. All four local E2E customer/admin candidates are absent
  in Zurich (HTTP 400); authenticated app workflow parity is not verified.
- Google Auth setup is waiting at the required Google API services user-data
  policy checkbox. Owner action is needed before client/callback setup and
  real Google sign-in. Seoul and app source configs remain unchanged.
- Off-machine recovery custody remains the accepted, unverified risk. Final
  source freeze/sync and app switch still require the previously stated
  separate approvals.

Reusable FCM probe: `integration_test/zurich_fcm_delivery_test.dart` and
`tools/supabase_migration/fcm_device_probe_server.mjs`.

# Latest: Zurich Firebase service account provisioned · 2026-12-27

- Generated a service-account key in the authenticated Firebase console and
  saved it only under `%USERPROFILE%/.supabase-migration-config/`.
- Confirmed the key belongs to Firebase project `new-coffee-zurich`; updated the
  private Zurich config and provisioned `FIREBASE_SERVICE_ACCOUNT` to Zurich
  Edge secrets. Supabase Management API digest read-back matched.
- Service-account OAuth token mint passed. An FCM `validate_only` request with
  a deliberately invalid synthetic device token returned `400 INVALID_ARGUMENT`;
  it did not deliver a message. This verifies credential/API reachability, not
  device delivery. No real device token was available for a delivery check.
- Local Deno regressions passed for the shared FCM client (11/11) and
  `send-push` handler (27/27); these tests use local doubles.
- The downloaded Android/iOS Firebase client configs remain private and have
  not been copied into either app. No app switch, final synchronization, or
  cutover occurred. Google OAuth, real push delivery, full authenticated app
  workflows, and final source synchronization remain pending. Seoul and all
  backup material remain intact; off-machine backup custody is the accepted
  risk, not a completed verification.

# Supabase migration source backup and offline handoff · 2026-12-26

Operator handoff update: `docs/supabase-migration/EDGE_OPERATOR_HANDOFF.md`
contains all 27 custom Edge names, statuses (10 recovered / 17 missing),
deployed-bundle references and provider acquisition steps. Brave Search remains
unresolved: generic word occurrence but no identified credential/endpoint.
The private placeholder file is outside Git at
`%USERPROFILE%/.supabase-migration-config/zurich-destination.env`, with a
current-user/SYSTEM ACL. `load_destination_config.ps1` reports seven fields
pending for read-only Zurich checks and rejects placeholder loading. Session
pooler host is copied from the new project's Connect dialog; destination
checks require TLS `verify-full` with its CA certificate. Independent external
recovery media are unavailable, so off-machine custody remains pending. The
accepted v8 117-file set was reverified unchanged. No destination access or
write has occurred; see `docs/supabase-migration/OPERATOR_HANDOFF.md`.

The accepted source backup is a five-member shared read-only database snapshot,
plus encrypted Storage (18 objects), Edge (23 functions), Vault root key and
project configuration. A 117-file detached recovery set at
`%USERPROFILE%/.supabase-migration-backups/source-backup-set-20261226-v8`
verified from its copied toolkit with the portable encrypted key envelope and
locally protected passphrase; no source contact. A fresh stage from that set
reverified database content, 18 Storage objects and 23 Edge bodies offline.
All 32 roles and 25 membership
edges restored exactly in a local fixture. Full database restore correctly
rolled back at the real missing pg_cron extension; no complete Supabase restore
is claimed. Ten of 27 custom Edge values matched source digests and were
encrypted; 17 need secure destination provisioning. External custody and
read-back of the portable recovery passphrase is still required. See
`docs/supabase-migration/OPERATOR_GUIDE_AR.md` and
`docs/supabase-migration/MIGRATION_READINESS_REPORT.md`. No production or Zurich
writes occurred. Do not cut over without approved managed restore and full
parity verification.

# In progress: Performance and Saudi region evaluation · 2026-12-26

See [PERFORMANCE_EXECUTION_20261226.md](PERFORMANCE_EXECUTION_20261226.md).
Cache, independent Admin order reads and lazy shell callbacks changed locally;
Admin full suite passed, Customer suite remains unresolved. Jazan/Riyadh/Jeddah
measurements and a provisional Zurich region review are documented. Customer
screen probe is partial; Admin probe reached 13 destinations. No production
writes, resource creation or migration. Do not treat this as completed
acceptance.

# Latest: Personal bundle, QR closure and pickup queue · 2026-12-25

Personal bundle cards now use a neutral card/image surface, and adding one
keeps the saved bundle as one visible cart row with its own image. The second
published Home banner section gets additional space above it. Subscription QR
dialog listens to the subscription cubit's realtime refresh and closes when
the QR token is cleared after collection; returning to the app also refreshes
the subscription. Admin subscription pickup cards show customer name/phone in
a bordered identity block and search includes both. Prepared local migration
`20261225050000_subscription_pickup_kitchen_access_and_customer_summary.sql`
to return customer identity and let branch-authorized kitchen staff read pickup
requests. Admin targeted analysis passed; Customer targeted analysis passed.
No tests/build/device session or live database migration was run. Production
remains unchanged pending the documented backup/recovery verification.

# Latest: Personal bundle image, startup and permissions · 2026-12-25

Saved customer bundles now add their own signed image to cart, falling back to
the first product only when the bundle has no image. Restoring a signed-in
customer bundle refreshes its private signed URL so an expired URL cannot
replace its image. Splash handover starts from cached/default settings without
waiting for the published-design request; first-run permission prompts begin
after Welcome is visible, and the completion flag is written only after both
system APIs respond. Startup health check and Supabase initialization now run
in parallel. Targeted `flutter analyze` passed for five changed app files;
no tests/build/device verification or live integration was run.

# Latest: Profile photo refresh and product allergens · 2026-12-25

ProfileCubit remains shared by Settings and Home. Profile photo loading and
upload now publish the server-confirmed/new bytes before best-effort device
cache writes, so a cache write failure cannot leave the old avatar displayed.
Returning from edit profile reloads both user details and photo when no upload
is still in flight. Product allergens moved from the top of the details sheet
beside calories, with RTL-aware text wrapping. Not deployed or device-verified.

# Latest: Numeric subscription QR rejected by Admin pickup queue · 2026-12-25

Customer screenshot confirms the rejected input is the numeric code under the
subscription QR and the Admin Orders → Subscription pickups → Confirm
collection action. Existing production RPC checks only the private pickup
request code, while the customer dialog shows the separate QR number. It raises
`invalid pickup code` before moving reserved credits, explaining the displayed
no-deduction message. Prepared migration
`20261225030000_subscription_pickup_accepts_subscription_qr.sql` to accept a
fresh QR only for that request's same user/subscription and burn it atomically
with completion. Admin copy and synthetic SQL test updated. Admin pickup suite
8/8, Customer subscription-details/consume 22/22, both targeted analyzers clean.
The synthetic SQL test was not run (no Supabase CLI, Docker, or psql available).
Do not apply to Production: backup/recovery remains unverified under AGENTS.md.
The live project is still on the old behavior pending recovery verification.

# Resume Point

## Latest: Subscription pickup fulfilment · 2026-12-24

Read [SUBSCRIPTION_PICKUP_REQUESTS_20261224.md](SUBSCRIPTION_PICKUP_REQUESTS_20261224.md).
Payment top sandbox description removed. Active plans now offer products/
quantities → today's preparation request → Admin Orders/Subscription pickups.
Reserve at send, deduct once with customer's pickup code at collection,
release on cancellation; durable same-key recovery and existing QR retained.
Production additive migration20261224200938, ledger586→587, exact isolated
acceptance/concurrency/recovery and postflight hashes/RLS/grants passed.
Business baselines unchanged; real requests0, used0, reserved0, entitled26.
The686 SAR payment is now captured/verified and its subscription active.
Customer124/Admin41 tests passed, scoped analysis clean. Customer Debug35.9s
APKcb2f5ad5 installed; final Admin Web93.5s built, not publicly hosted.
Native real form/three units/branch change/reopen verified without submitting
or consuming actual credits. Left new form English/Light with quantities0.
Native0 Flutter errors; one pre-existing design-read timeout and4 Debug frame
notices remain. Full historical migration replay hit the documented legacy
repair guard; exact relevant live definitions were overlaid only in isolation.

## Latest: Real card rejected in Moyasar sandbox · 2026-12-24

Read [CARD_SANDBOX_REJECTION_20261224.md](CARD_SANDBOX_REJECTION_20261224.md).
Customer confirmed real card used for686 SAR subscription in sandbox. Exact
provider callback: DECLINED: INVALID CARD OR NOT FOUND; authenticated sandbox
webhook and failed transaction agree. No false paid state, no DB repair needed.
App now explains sandbox/test cards, translates this exact rejection safely
after canonical verification, centres message/retry, and fixes the independent
320px preview overflow exposed by tests. Pending details now resume payment on
the same subscription, without renew/subscribe or duplicate navigation; stale
or unavailable pricing blocks it.90 tests passed; scoped analysis clean
(25.1s), Debug29.1s built/installed170dbfe4. Native same-row resume opens686 SAR
form with sandbox notice,0 Flutter/Failure events (2 Debug frame notices).
Preparation attempt6c699daa subsequently read back captured/verified and its
subscription active; old4f99f04e stays failed. Do not capture customer input
fields. No provider POST
by tools, no payment-mode/secret/DB deployment.

## Latest: Subscription/reservation swipe tabs · 2026-12-24

Read [SUBSCRIPTION_RESERVATION_TABS_20261224.md](SUBSCRIPTION_RESERVATION_TABS_20261224.md).
Both pages use persistent top tabs matching Orders: subscriptions Plans /
Products / Previous; reservations My Reservations / Event requests. Tap and
horizontal swipe share one controller; RTL, scroll retention and refresh
selection are covered. Tab changes do not refetch data; existing actions and
status filters remain. 38 tests passed, scoped Flutter analysis clean, Debug
55.2s build installed (APK7429225f). Native EN/AR light taps/swipes verified;
0 Flutter/uncaught errors and 0 Failure events, 2 Debug skipped-frame notices.
English/Light restored, left Settings. No database deployment or business edits.

## Latest: Settings/empty pages/subscription refresh · 2026-12-24

Read [SETTINGS_EMPTY_STATES_20261224.md](SETTINGS_EMPTY_STATES_20261224.md).
Settings photo restored to the centre; theme/language/order/loyalty/coupon and
menu decorations use neutral bordered surfaces. Shared empty message/action
composition centres full-page cards, addresses, notifications, empty subscription
overview and event-request tab, with short-screen/large-text scrolling.
Subscription realtime crash was a Future returned from setState's assignment
expression; synchronous block and disposed refresh guard fix it.92 focused and
85 broader regression tests passed (overlap), analysis clean, final Debug30.0s
build installed, APK ef54372e. Real Settings/cards checked EN light/dark and AR
dark; five subscription entries/returns rendered without Flutter/uncaught errors.
Original English/Light restored, left on Settings, no account/business data edits.
Debug still logged3 skipped-frame notices; no Profile/release performance claim.


## Latest: iOS setup completion + password policy fix · 2026-12-24

- Password policy read live via Management API: min length was 6, HIBP
  off. Server patched to `password_min_length=8` (read-back verified;
  HIBP returns 402 on Free — enable with the Pro upgrade). Client
  `_minPasswordLength` and localized copy raised to 8 with the contract
  test updated; auth suites pass. Existing passwords unaffected.
- iOS: see [IOS_SETUP.md](IOS_SETUP.md). Fixed silently-unapplied
  entitlements (empty xcconfig variable), added `aps-environment`
  (development/production per configuration), created the missing
  `ios/Podfile` (iOS 15) and a wired-in `PrivacyInfo.xcprivacy`, set the
  conventional Moyasar merchant id. Remaining are owner-only portal
  steps (Apple team in Xcode, Firebase iOS app + plist for project
  `new-coffee-4d196` — note the Info.plist GIDClientID belongs to a
  different Google project — APNs .p8 upload) and the first macOS build;
  `flutter build ios` does not exist on this Windows host.

## Latest: production readiness assessment · 2026-12-24

Full evidence and verdict in
[PRODUCTION_READINESS_20261224.md](PRODUCTION_READINESS_20261224.md):
Customer analyze clean; Customer suite 2,100 passed / 0 failed / 44
skipped (two root-caused failures fixed en route: stale featured test
after the Popular-sales redesign, Arabic phone-example string); Admin
analyze clean, suite 1,967/0/5; Deno payment+messaging edges 164/0;
release-signed sandbox APK built and cert-verified
(`CN=New Coffee…`, 86,682,268 bytes). **GO for client demo; NO-GO for
public launch** until Moyasar live switch + one real transaction,
verified live SMS/email/push sends (provider secrets exist by name,
`MOYASAR_MODE=sandbox`), Supabase Pro upgrade (Free = no backups), iOS
configuration (no GoogleService-Info.plist/APNs, no macOS host), and the
Auth password-policy dashboard check.

## Latest: Your Profile avatar (reverted form) · perf/security audit · 2026-12-24

- Your Profile: the sectioned-card redesign was reverted to the original
  flat form at the customer's request; the only addition is the customer
  photo centered at the top (same tap-to-change avatar control as
  Settings, `ProfileCubit` via `maybeRead` so previews without the
  provider still render). Edit-profile tests pass (16).
- Full audit in [PERF_SECURITY_AUDIT_20261224.md](PERF_SECURITY_AUDIT_20261224.md):
  client queries are bounded/batched, images decode at display size,
  RLS is on for every app table, sessions use Secure Storage, no real
  `.env` exists in any git ref, storage converge on owner-folder policies.
  The binding scale ceiling is the Supabase **Free plan** (50k MAU,
  200 Realtime peak connections vs the app's always-on per-user channel,
  5 GB egress, 500 MB DB, no backups). Millions of simultaneous users
  require Pro/Enterprise + egress/CDN work + a Realtime diet + staging
  load tests; no such claim is made. Top residual risks: no backups on
  Free, Auth password policy unverifiable via SQL (check dashboard),
  realtime partition retention, public-bucket egress cost.

## Latest: categories stale-banner root fix · Your Profile redesign · 2026-12-24

- Categories banner root cause: `CategoriesPage` keyed the "may be out of
  date" notice off `isStale` alone, but the cubit publishes cached labels
  (or an empty cache-miss state) with `isStale:true` for the whole duration
  of every normal refresh — so the alarm appeared on every cold start and
  vanished when the refresh landed. Added `CategoriesState.showStaleNotice`
  (`isStale && !isLoading && error != null`) and used it in both banner
  sites (`categories_page.dart`, `all_categories_view.dart`); the notice
  now only shows after a refresh actually failed. Loading skeletons carry
  the in-flight state. Commercial-data protection (cached labels only,
  products/bundles always live) unchanged.
- Your Profile (`edit_profile_form.dart`): presentation-only regrouping
  into titled cards — Personal details (first/last name), Contact details
  (read-only email + phone), Security & password (change password +
  account deletion). Fields, validators, controllers and save flow
  unchanged.
- Targeted analysis clean; categories cache/initial/bundles/race/
  navigation + edit-profile tests passed (49 cases).

## Latest: checkout clock picker · Settings redesign · subscription QR preview · 2026-12-24

- Checkout pickup: presentation-only clock dial over the existing server
  slots (today-only configured windows, prep buffer, capacity). Picking a
  dial time snaps to the next offered slot at/after it; past slots are
  hidden and `setScheduledPickup` + the DB trigger still revalidate.
  Slot chips remain as quick picks. No cubit/DB logic change beyond an
  additive `pickupNow` getter.
- Settings: header card with email, icon-chip section headers, soft icon
  tiles with a short subtitle per destination, circled shortcut icons.
  All routes/actions unchanged.
- Subscriptions principle (verified read-only against Production
  `webzzasosevzymftgszn`): the live consumption path is branch QR —
  `generate_subscription_qr` (5-min single-use token) →
  `consume_subscription_qr` (075: `subscriptions.consume` permission +
  managed branch, quota incl. reservations, writes `subscription_usage`,
  increments `cups_used`, burns token, event row, one transaction) →
  visible in customer usage history, the subscription Realtime feed, and
  Admin `admin_subscription_usage`. The in-app preorder path is NOT
  deployed: `place_subscription_preorder` and
  `list_my_subscription_preorder_*` exist only in
  `supabase/proposals/` + tests (Production count 0), so its button was
  silently hidden; it is now removed from the details page pending the
  finance/invoice decision recorded in the proposal. Preorder page code
  remains in the app, unreachable from details.
- Production migration `20261224120000_subscription_qr_preview` applied
  and read back (ledger 585→586): additive read-only
  `public.preview_subscription_qr` (staff-gated, anon denied) so the
  cashier verifies plan/customer/balance before deducting. Rollback file
  in `supabase/rollback/20261224120000_subscription_qr_preview.sql`.
  Cashier page now uses a branch product picker + quantity stepper +
  verify step instead of typing a product UUID.
- Targeted tests passed: checkout page+cubit, subscription details/
  consume/plans/my-subscriptions, settings page (77 + 79 cases in the
  batches run). No authenticated live QR deduction was performed
  (Production has 0 active subscriptions / 0 usage rows).

## Latest: branch/cart intent/pickup/coupon corrected · 2026-12-24

Read [BRANCH_CART_PICKUP_20261224.md](BRANCH_CART_PICKUP_20261224.md).
Production20261224071742 read back584→585, configured pickup windows only,
branch timezone and today-only reservation guard; no configuration row edits.
Abo pickup windows0; Bathan6 weekdays0–5. Admin Branches→Pickup schedule is
separate from general branch hours. Nearest/account-scoped remembered branch,
exact carried cart intent (including startup clear), rejected-coupon clear
preserving base quote and valid-empty schedule without Retry implemented.
151 tests, final analysis and43.2s Debug build passed. Latest installed APK
1f95c0f5; prior three cold rounds plus last guard-build add/branch checks
observed. WELCOME refused correctly; Continue worked after refusal/clear and
Payment Method showed23. No order/payment by our tools. Actual baseline restored:
empty cart, Bathan, entries0/pending_operations0/unassigned_intentfalse.
Preserve all other tracked/untracked work. Nearest first-use tested with injected
coordinates; real customer preferences/location were not cleared for a fake run.


## Latest: cart additions / automatic bundles corrected · 2026-12-23

Read [CART_MUTATION_REGRESSION_20261223.md](CART_MUTATION_REGRESSION_20261223.md).
Fresh user failures exposed two missed paths: NULL automatic bundle prices
were rejected by old cart functions; reloads overwrote unsent additions.
Production20261223172306 is applied/read back (583→584), exact two-function
scope, owners/ACLs preserved; isolated pricing/receipt/quote/coupon/branch
tests and exact restore/reapply passed. Client139 tests, final analysis and
Debug build passed; updated APK e7d16513 installed preserving all newer work.
Real Love&Coffee46 and CoffeeLover50 additions, quantity/resume, both branch
coupons, mutated162 cold restore, removal/original20 cold restore and Popular
all observed. Final Checkout:Abo Sbela, Madrid1×20, enabled Continue, no pending
operations. No order/payment by our tools. See report for limits and telemetry
400s; do not replace scoped evidence with a whole-app/release guarantee.

## Historical diagnosis: cart save failure and disappearing bundle · 2026-12-23

Read [CART_MUTATION_REGRESSION_20261223.md](CART_MUTATION_REGRESSION_20261223.md)
first. Fresh user screenshots invalidate a general stability claim. Proven:
old server reloads overwrite unsent additions; client patch passes 36 Cart
tests but is not installed. Exact Production logs match screenshots: seven
23514 unpriced-bundle save failures at 19:52–19:53 local. Bundle price NULL is
the existing automatic component-price contract, but cart upsert/inner repricer
reject it. Need guarded two-function correction with scoped backup, isolated
contract/recovery verification, live readback, and mutation acceptance.
Production **20261223172306** now applied/read back (583→584), two exact
function changes with owner/ACL preserved; isolated rollback/reapply and SQL
cart/quote/coupon/branch-price contract passed. Client tests139 passed, final
Debug build30.8s hash e7d16513. Install and actual mutation acceptance are now
in progress; final targeted analysis pending (Flutter SDK lock; Dart fallback).
Preserve the newer independently installed
APK/theme/prefetch edits; current visible cart is Madrid Cheesecake 20 at Abo
Sbela. Do not restore the obsolete Box/Cookie 98 fixture. See report for all
exact paths, pending checks and user authorization. No purchases by our tools.

## Cold-start branch/coupon stress · in progress 2026-12-23

Read [CHECKOUT_BRANCH_STRESS_20261223.md](CHECKOUT_BRANCH_STRESS_20261223.md).
Repeated testing found and reproduced server-restored cart loss on branch
switch when device cache was empty/stale. Branch changes now carry the visible
snapshot and persist it; restored the original two products through the app.
Two intermediate binaries each completed three standard rounds, six coupon
applications, all five Popular prices correct, no sampled/rendered Retry.
Stricter pretyped Apply overlapped a branch read but exposed cancellation when
the same server lines reordered. Checkout now waits for snapshot readiness and
compares stable line identities/quantities independent of presentation order.
The next cold launch stopped at the single-attempt startup health gate before
Home and recovered on Retry; one bounded additional probe is now allowed.
Latest ten-file suite passes 158 tests; Debug build passed. APK SHA-256 starts
643a92e5; six-file analysis passed (116.4s), and it is installed preserving
data/session (package update 19:14:38). Currently running
`.tmp/checkout-stress23-complete.mjs`: three cold rounds, pretyped early Apply
overlap asserted in every round, normal reverse-branch coupon and Popular.
Do not count aborted `.tmp/checkout-stress23-pretyped/` (cancelled coupon) or
`.tmp/checkout-stress23-accepted/` (startup failure) as passing rounds. Final
evidence will use `.tmp/checkout-stress23-complete/`. No order/payment or
production deployment was performed; read-only pool check found zero loops.

## Checkout refresh race / global Popular · latest 2026-12-23

Read [CHECKOUT_REFRESH_POPULAR_20261223.md](CHECKOUT_REFRESH_POPULAR_20261223.md).
Reproduced the transient failed quote before correction: an unannounced cart
reload temporarily cleared the server revision. Loading/readiness now spans
that full lifecycle; both quote race directions defer without setting failure.
Popular now uses global completed sales plus selected-branch priced hydration;
published featured grids keep their separate source. Live data already held
five products across online/POS; no backend write/deployment was needed.
191 tests, targeted analysis and Debug build passed. Installed APK preserving
data; actual Home/View more showed all five. Entry/resume Checkout captures
showed loading then ready 98 without Retry/failure; WELCOME 88.20 and the STC
form also worked. No payment was submitted. See the report for exact artifacts.

## Installed Customer APK / cold-start payment · latest 2026-12-23

Read [PAYMENT_COLD_START_20261223.md](PAYMENT_COLD_START_20261223.md).
The earlier attach-only runtime correction is now installed using `adb install
-r`; data was retained and the prior APK backed up. A new password login was
performed by the user and observed in Home and Auth HTTP 200. Two final APK
cold launches restored the account, price 23 and cart badge 2. STC preparation
opened its actual 88.20 form during testing without provider submission.
Fixed the bare Retry preparation error and payment text/preview overflows.
Final payment regression passed 72 tests; analysis and Debug build passed.
The exact original preparation exception was not captured; its server call
returned 200. Do not invent a backend/decoding cause. No real charge/order
was created. Existing production release credential gate remains.

## Actual Customer emulator checkout · latest 2026-12-23

Read [CHECKOUT_EMULATOR_RECOVERY_20261223.md](CHECKOUT_EMULATOR_RECOVERY_20261223.md).
Source fixes are loaded in the user's existing Android development app via
Flutter attach/restart/reload. Authorized adb testing verified Abo Sbela,
the original two products totaling 98, WELCOME discount 9.80, authoritative
88.20, enabled Continue and successful Payment Method navigation. Returned
to ready Checkout without ordering or paying. Fixed missing-input quote
failures, unavailable branch recovery, branch revision adoption and first-branch
item loss. Final focused regression passed 127 tests; Debug APK build passed.
Earlier statements that no runtime test occurred are superseded by this report;
no replacement APK was installed. Release payment configuration remains open.

## Customer sign-in / exhausted API pool · latest 2026-12-23

Read [AUTH_POOL_RECOVERY_20261223.md](AUTH_POOL_RECOVERY_20261223.md) first.
Password auth succeeded, but PostgREST 14.18 was infinitely retrying native
`40001` coupon conflicts and starving all Data API reads. Six exact matching
loop backends were stopped; remaining loop count became zero. Production
`20261223134230` now maps seven Customer API conflict boundaries to explicit
HTTP 409 while preserving JSON code `40001`. Live reads returned 200 again.
Auth source uses one bounded profile read; 91 Auth tests and Debug build
passed. User-visible login retry is awaiting confirmation; no credentials or
financial records were changed. The earlier SQL-only price fix did not prove
recovery from these existing PostgREST loops.

## Customer pricing recovery · 2026-12-23

Read [the scoped recovery report](CHECKOUT_PRICING_RECOVERY_20261223.md) first
for the current price-card/checkout/coupon task. Production migration
`20261223132014` now reuses matching carts during quoting instead of rewriting
them. Live definition and ledger readback passed; scoped rollback was proved
locally. Customer source fixes and a successful Debug APK are local. The
production build is blocked by the missing live Moyasar public key. Do not
claim a shipped app or a live financial checkout from these checks.

## Critical purchasing recovery

Resume from [the production execution log](PRODUCTION_CLOSURE.md). The owner waived the backup prerequisite on 2026-12-23. The older backup gates below are historical. Preserve existing financial records and check current management access before deploying.

**Updated:** 2026-12-22 UTC

## HRMS continuation — latest evidence (2026-12-22)

- The read-only connected Production ledger has **532 rows**, including two
  unnamed versions. The latest fresh isolated PostgreSQL 17.12 replay applied
  **591/591 versioned migrations**, passed migration/schema assertions and
  **98/98 SQL behavior contracts**, and completed **12 multi-session/rollback
  checks** with 0 failures. It used captured-hosted-state fixtures;
  Production stayed read-only. HR concurrency previously passed **5/5**.
- Migration reconciliation remains **33 absent local HR version IDs**, **27
  remote-only HR migration names with no source in reachable Git history**, and
  **four same-name version mismatches**. Production remains read-only and
  NO-GO. See `docs/hr/HR_DEPLOYMENT_MANIFEST_BLOCKED.md` for the exact drift
  and deployment gates.

## Customer subscription summary Realtime continuation (2026-12-22)

- `MySubscriptionsPage` combines authenticated plan and recurring-product RPCs.
  Read-only Production metadata confirmed private source tables have RLS,
  authenticated SELECT and no anon SELECT; several have staff policies, so
  private invalidations use an owner-only revision counter rather than raw
  subscription, usage or schedule rows.
- Added one account-filtered private revision binding, one public plan
  revision, and public catalog product invalidation. The page refreshes after
  join/reconnect, resume, account change and child-route return, and closes its
  feed while a child page is open.
- Prepared `20261222180525_customer_subscription_realtime_dependencies.sql`
  and `customer_subscription_feed_scope_contract_test.sql`. A fresh ordered
  PostgreSQL 17.12 replay including the migration passed **591 migrations,
  98/98 SQL contracts, and 12 multi-session/rollback checks**, with 0 failures.
  Production was only inspected read-only.
- Hardened `tools/db_replay/replay.ps1` to reject occupied ports and verify the
  connected server's data directory before bootstrap. A prior attempt hit the
  pre-existing `.tmp/hr-payroll-isolated-20261221` local server on port 55464,
  ran bootstrap plus migrations `001` and `002`, then stopped at `003` because
  `profiles` already existed. That existing server was left running; audit its
  local state before reuse. The guarded collision check and clean replay both
  passed afterward.
- Feed-plan and timeout tests passed **4/4**; targeted analysis of the feed,
  page and tests found no issues. Authenticated live propagation and the separate
  plan-detail/recurring-product route refresh remain open.

## Customer stabilization — latest verification (2026-12-22)

- After the subscription summary feed changes, the serial full Customer suite
  passed **1,995 tests, skipped 44, failed 0**, exit 0 in **42:57**. Evidence
  summary: `.tmp/customer_full_suite_after_subscription_20261222_summary.txt`.
- The route fixture rendered **54 destinations / 13 argument fixtures / 216
  Arabic-English phone-wide captures**, with 0 skipped destinations and 0
  render exceptions. Golden review reports **156 existing pixel mismatches and
  60 missing baselines**; no baseline was changed. Dark, large-text and tablet
  coverage remains open.
- A fresh isolated PostgreSQL 17.12 replay applied **591 versioned migrations**
  from 613 SQL files, passed **98 SQL behavior contracts and 12
  multi-session/rollback checks**, and reported 0 failures. The 23
  unversioned files are outside the CLI migration chain. Captured hosted-state
  fixtures reproduced the known notification-grant divergence locally. Report:
  `.tmp/customer_subscription_chain_captured_20261222_002/replay-report.txt`.
- The latest full serial Admin run after the Admin AI capacity UI update exited
  1 after **2,225 passed, 5 skipped and 4 test errors** (843.8s, 264 files).
  All Admin AI tests passed. The four errors were a Delivery golden mismatch,
  two HR test compilation errors, and a narrow RTL Settings overflow. Exact log:
  `app/admin_app/.tmp/admin_ai_capacity_ui_full_20261222_213842.jsonl`. Targeted Learning
  Center tests passed **7/7** and targeted analysis was clean. Full Admin
  analysis exited 1 after 352.9s with three unused-import warnings in HR tests;
  exact log: `app/admin_app/.tmp/admin_ai_capacity_ui_analyze_20261222_215547.log`.
  The Admin Web release build then passed, including the Wasm dry run, in
  1,402.3s; log: `app/admin_app/.tmp/admin_ai_capacity_ui_web_build_20261222_220257.log`.
- Customer payment and account-deletion Edge tests passed **60/60**; `deno
  check` passed all **26** relevant Moyasar/account-deletion TypeScript files.
  Reports: `.tmp/customer_payment_edge_tests_20261222_scoped.log` and
  `.tmp/customer_payment_edge_check_20261222.log`.
- The prior root full analysis and Android Release build predate the subscription
  summary feed. Targeted analysis of the subscription feed, page and tests found
  no issues. No post-subscription full analysis or release rebuild has been run.
  Gradle reported the non-fatal future KGP compatibility warning for
  `flutter_image_compress_common`.
- Runtime install/launch was not performed: the only emulator instance had the
  Customer app active with an unknown persisted session, and Android refused a
  second read-only instance while the first was writable. I did not interrupt
  that session or risk a Production request. Hosted integration, authenticated
  payment lifecycle, cross-device acceptance and recovery safeguards remain
  open.
- Verification uses base commit `f7edca93d60406f98d2b88ea11b0bf2226f3de02`
  on `codex/backend-final-closure`; the working tree is dirty and uncommitted.
- Environment: Windows 11 Pro build 26300, Flutter 3.51.0-1.0.pre-28 / Dart
  3.14.0, Deno 2.9.9, isolated PostgreSQL 17.12, Android 17 x86_64 emulator.
  Commands were the full Customer test/analyze/release commands recorded above,
  full Admin `flutter test --no-pub --concurrency=1 --reporter json test`,
  restricted-permission Deno tests/type-check, and
  `tools/db_replay/replay.ps1 -CapturedHostedStateFixture $true` on port 55441.
- Older Customer test, route and migration totals below are historical
  checkpoints; this latest block is authoritative for the current tree.

## Customer order tracking Realtime continuation (2026-12-22)

- Added one `orders.order_status_history` Realtime subscription scoped to the
  opened order ID and started only for an authenticated Customer. Production
  read-only metadata confirmed it is published, denies anon SELECT, and applies
  authenticated owner RLS through the parent order; payloads only invalidate
  and re-read authoritative history.
- The tracking Cubit now fences overlapping reads, keeps the last successful
  history visible during refresh, derives the active timeline step from the
  latest history event, clears cached history on account change, and disposes
  its channel with the page.
- Focused tracking tests passed **8/8**; targeted analysis found no issues in
  `order_tracking_realtime_feed.dart`, `order_tracking_cubit.dart`,
  `track_order_page_body.dart` and `order_tracking_cubit_test.dart`. No SQL
  migration or Production mutation was needed or made.
- Authenticated live Realtime, reconnect timing, same-account cross-device
  propagation and end-to-end order status update remain unverified. Continue
  the subscription/address route audit after the targeted analysis completes.

## Customer shell Realtime continuation — current resume point (2026-12-22)

- Production metadata and policy readback confirmed that Customer shell
  dependencies for storefront content, favorites, profile, addresses, carts,
  and loyalty are not published. Private rows retain RLS; the owner policies
  use `auth.uid()` (cart child tables resolve ownership through the parent
  cart). No Production writes occurred.
- Added one active-tab Customer Realtime channel. It scopes branch prices and
  stock revisions to the selected branch, scopes row-keyed private feeds to
  the current user, uses existing owner-through-parent RLS for cart children,
  debounces events for 350 ms (maximum 18 table bindings for the active tab),
  and refreshes authoritative repositories after
  successful join/rejoin. Branch, loyalty configuration and protected stock
  changes use revision-only tables; no raw stock grant was added.
- Added local forward migration
  `20261222171819_customer_shell_realtime_dependencies.sql` and its rollback
  contract. The current full migration chain was replayed in isolated
  PostgreSQL 17.12; see the latest verification block above. No Production
  migration was applied.
- Customer shell plan/state tests passed **16/16**; the combined run including
  lazy MainPage tests passed **19/19**. The full Customer suite after the
  subscription summary feed passed **1,995/44/0**. Detail-route feeds for plan
  and recurring-product subscriptions, route-to-data/security audit, and
  authenticated same-identity desktop/tablet propagation remain open. The
  authorized Production project remains read-only for this Customer work.

## HRMS final-execution checkpoint — canonical (2026-12-22)

- Local PostgreSQL 17.12 clean replay: **588/588 migrations**, **96/96 SQL
  contracts**, all **19 HR SQL suites**, and **0** shared multi-session
  failures. Dedicated HR concurrency: **5/5**.
- Data-free Production-shaped HR fixture: **32/33** absent local HR migration
  IDs applied; `314_hr_payroll_missing_employment_preview` is a semantic alias
  for behavior already in Production under another version. Fixture union:
  **36/36 HR tables with RLS**. Exact local repository RPC contract: **22/22**.
- Connected project `webzzasosevzymftgszn` is Production. Read-only ledger has
  **531 rows**, two unnamed records; local tree has **588 versioned files**.
  HR history still has 33 absent local version IDs, 27 remote-only migration
  names and four same-name version mismatches. Production lacks all 22 local
  repository RPC names. No remote write, migration or deployment occurred.
- Admin suite **1,946 passed / 5 skipped / 0 failed**; analysis clean in
  **136.7s**; Web release build passed in **215.3s**. Detailed evidence and
  migration blockers are in `docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.
- HR remains **Production NO-GO**. Continue independent local workflow,
  restricted-role, reporting and compact/accessibility work. Do not deploy
  without source reconciliation, a separate development target, verified
  backup/restore and specific authorization.

## Customer application final stabilization — canonical checkpoint (2026-12-22)

- Canonical final source verification: serial `flutter test --no-pub
  --concurrency=1 --reporter json test` exited 0 with **1,978 passed, 44
  skipped, 0 failed** and no Flutter test error events. The 44 skips are
  Supabase/Auth integration cases without isolated test credentials or schema,
  plus one web-only image test on the VM runner. Log:
  `.tmp/customer_full_suite_20261222_verified.jsonl`.
- `flutter analyze --no-pub` exited 0 with no issues in **349.2s**. One
  Android Release APK build completed after the suite in **254.5s** (exit 0),
  producing `build/app/outputs/flutter-apk/app-release.apk` (**86,567,580
  bytes**, shown by Flutter as 82.6 MB). Gradle logged a non-fatal future
  Kotlin Gradle Plugin compatibility warning for `flutter_image_compress_common`.
  Exact output: `.tmp/customer_release_final_20261222.log`; exit code:
  `.tmp/customer_release_final_20261222.exit`.
- Route audit rendered **53 destinations, 13 argument fixtures, 212 Arabic /
  English phone / wide captures**, with zero skipped destinations and zero
  render exceptions. Reduced-motion is enabled in this static fixture so the
  card preview does not call an unavailable native accelerometer plugin.
  Existing golden files were preserved; the route manifest records baseline
  differences for visual follow-up.
- Corrected defects exposed by the expanded audit: AuthGuard now allows the
  scoped preview repository boundary while regular signed-out customers remain
  gated; customer bundle and reservation repositories no longer require a
  Supabase client during widget construction; reservation list reads use
  `Future.wait` so a simultaneous second-read rejection is observed rather
  than escaping the Cubit.
- Focused regression batches passed: startup and reservation/bundle repository
  checks **13/13**; AuthGuard, subscriptions, main tabs and local map checks
  **24/24**. SQL evidence remains isolated/local: PostgreSQL 17.12 replay of
  **583 migration files, 91 SQL behavior contracts and 10 concurrency suites**
  with zero failures. Customer/Moyasar Deno coverage observed in this
  continuation: **459/459**; the entire Deno tree still has a separate Admin
  AI worker type-check blocker (`worker.ts` is missing).
- Production remains read-only for Customer work. Coupon breakdown SQLSTATE
  25006, pickup slot SQLSTATE 42702, bundle-view/RLS and anonymous RPC fixes
  are local only. Production restore has not been verified; no isolated Auth
  project or Moyasar sandbox credentials were available. Do not claim payment,
  webhook, cross-device or production acceptance from the local suite.
  Customer route-to-data/security trace, dark/accessibility visual matrix and
  representative-device performance remain open.
- This block is the canonical Customer checkpoint. Older Customer counts,
  route totals, replay totals and build measurements below are historical and
  must not be presented as the latest result.

## Admin AI capacity migration — latest resume point (2026-12-22)

- Production migration `20261222165009`
  (`admin_ai_learning_index_capacity`) is applied and confirmed in the hosted
  ledger. It replaces stored normalized text with compact expression indexes.
- Production readback: 46,675,635 database bytes, 0 jobs/scenarios/utterances,
  schedule disabled and no dispatcher Cron row. Authenticated search/retrieval
  RPC grants are retained; anon execution remains denied.
- The local forward contract passed on isolated PostgreSQL 17.12 for index
  definitions, candidate and duplicate search, published retrieval and ACLs.
  A local-only follow-up migration,
  `20261222171023_admin_ai_learning_ingest_capacity_fence.sql`, now checks the
  database footprint after each bounded ingest page. On an over-cap result it
  rolls the page back, pauses the job, clears its lease, disables dispatch and
  invalidates the dispatcher generation. Worker code returns `paused` without
  yielding or counting the uncommitted page. This follow-up is not deployed.
- A fresh replay with captured hosted-state fixtures passed all 591 migration
  files and schema assertions, both filtered Admin AI learning SQL contracts,
  the dispatcher two-session lease test and all shared concurrency checks
  (0 failures). The exact configured Deno workflow passed **233/233** and its
  corrected source/test `deno check` passed. Exact hosted-ledger upgrade and
  authenticated UI-to-Production job execution remain unverified.
- The local fence cannot be applied through the current unresolved migration
  history: `20261222170000_delivery_branch_revision_invalidation.sql` is an
  earlier local migration absent from the hosted ledger. Do not apply the AI
  fence remotely until the migration order is reconciled without bundling that
  unrelated Delivery change.
- A measured 10,000-row candidate benchmark used 11,583,488 bytes; 1.2M rows
  project to about 1.39 GB before published full-text overhead. Do not ingest
  the 1.2M target under the current 450 MiB guard.
- The Learning Center now explains the capacity suspension and distinguishes
  the rolled-back last page from earlier committed pages. While the server
  reports `database_size_limit`, it blocks job creation, worker runs, retry and
  resume; cancellation remains available. Staff with `settings.write` can
  adjust the existing scheduler limits from the panel (100–1024 MiB and 1–4
  batches), with client-side range checks and server-side RPC authorization.
  The targeted widget suite passed **7/7**, and targeted analysis is clean.
  The user requested internal work without device control, so no UI action or
  hosted generation job was performed; live UI acceptance remains open.

## Admin AI Learning dispatcher — previous resume point (2026-12-22)

## Admin AI Learning dispatcher — latest resume point (2026-12-22)

- Durable background dispatch is implemented and deployed: worker v3 requires
  JWT; dispatcher v1 has JWT verification disabled only because its own
  server-side Vault token is checked before it can claim a job. Both
  unauthenticated endpoint probes returned HTTP 401.
- Production schema ledger includes versions `20261222155938`
  (`admin_ai_learning_continuous_dispatch`) and `20261222160354`
  (`admin_ai_learning_scheduler_url_binding`). No generation job or learning
  rows were created. The Cron schedule is absent, scheduler is disabled, and
  no dispatcher Vault secret names exist. Latest database size: 46,683,827
  bytes.
- The Production cap defaults to 450 MiB and two 250-row batches per dispatch,
  with at most one active dispatcher/job. Its deployed version checks size
  before claiming each dispatch; the local post-ingest fence is recorded in
  the latest capacity section above and is not deployed.
- Latest local verification: Deno AI suite **233/233**, configured Deno type
  check pass, 591-migration replay with zero failures, local capacity rollback
  contract pass, real two-session PostgreSQL dispatcher-lease test pass,
  focused Learning Center/repository Flutter tests **18/18**, and targeted
  Admin analysis clean.
- The user reports authenticated Admin windows but requested no device control.
  No UI action or server-backed test job was performed. Keep the scheduler
  disabled until live Learning Center status, confirmation, receipts and stored
  candidate readback are actually verified.
  The 1,272 local synthetic rows are candidate seeds, not validated learning;
  no Production generation occurred.
- Still open: 1.2M quality-reviewed examples, realistic throughput/recovery
  benchmark, authenticated hosted UI-to-DB acceptance, semantic summaries and
  correction memory, independent provider/retrieval measurement, and broader
  streaming/routing/cost acceptance. Production backup/restore was explicitly
  waived for this Admin AI scope and remains unverified.

## Shell and Delivery synchronization continuation — 2026-12-22

- Customer `MainCubit` now guards invalid tab indices, refreshes all five shell
  tabs on entry/reentry and on foreground resume, coalesces overlap to one
  trailing read, and reports refresh errors. `CurrentUserCubit` is shared by
  Home and Settings, fences older responses, preserves the last confirmed
  profile on transient read errors, and clears it after a successful signed-out
  read. `CartCubit.load()` now shares an in-flight read for the same account
  and branch.
- Admin Delivery now refreshes on visibility, resume, reconnect, manual refresh,
  mutation success and mutation error. Repository writes require `ok=true`; the
  cash receipt requires a valid server ID/status and consistent amounts, while
  the RPC's exact duplicate response is accepted as idempotent success. Read
  validation rejects missing/invalid financial and workload fields.
- Production read-only metadata showed only five published tables: core app
  settings, customer notifications, kitchen tickets/items, and orders. Delivery
  assignment/representative/policy/handover/cash tables are absent. The local
  `20261222170000_delivery_branch_revision_invalidation.sql` publishes a
  branch-only revision counter under RLS, with no direct read access to those
  sensitive tables. This migration and the client feed are not deployed.
- Inventory and Stock Movements now use local migration
  `20261222180100_admin_inventory_revision_invalidation.sql`. The counter is
  branch-scoped under `inventory.read` and assigned-branch RLS; global material
  or category edits invalidate all branches, while stock/movement edits bump
  their branch. Pages listen only while visible. First-join reconciliation
  stays enabled to close the gap between an entry read and channel join.
  Catalog feeds now cover products, categories, images, branch pricing, bundle
  composition and option bindings. Protected product stock is signalled by an
  RLS/permission/branch-scoped counter.
- Fresh captured-hosted-state PostgreSQL replay applied **588 migrations**,
  passed `catalog_feed_revision_scope_contract_test.sql`, and finished its
  multi-session checks with **0 failures**. The Inventory revision contract
  passed in the earlier isolated replay. Latest focused Catalog/feed/Inventory/
  Delivery Admin batch passed **68 tests**. The Admin full suite just completed
  with **1,946 passed and 5 skipped**; full Admin analysis found no issues in
  **177.8s** after removal of two redundant imports. The full Customer suite passed **1,972**,
  skipped **44**, failed **0**.
- Fresh read-only Production metadata still shows all 11 Catalog dependencies
  unpublished, protected Inventory sources unreadable directly, and the public
  `bundles` view missing `security_invoker=true` while anon retains DML grants.
  No Production migration or data write occurred.
- Route coverage remains partial: 36 Admin destinations and 51 Customer route
  classes need full data-contract tracing. The three non-Home Customer shell
  tabs have partial ownership/refresh traces only. The normalized Customer
  route capture passed for **54/54 route classes**, Arabic/English, phone/wide,
  with zero render exceptions. It records 156 existing golden diffs and 60
  missing baselines; none were regenerated. No authenticated same-identity
  desktop/tablet session was available; physical tablet, Production changes
  and live hosted propagation were not used.

Continue with isolated authenticated route-by-route contract work and the
remaining staff Realtime gap. Keep Production read-only until a tested restore
and recovery plan is available. Do not mark route parity or deployment complete
from local/widget evidence.

## HRMS self-service continuation — 2026-12-22

The latest local missing-attendance contract is in migration
`20261222160000_hr_self_service_active_attendance_branch.sql`. The picker
lists only the authenticated employee's assigned active branches and remains
inside `hrSelfService`. The clean replay passed **584/584 migrations in its
18:44:25 +03 snapshot**, schema assertions, **88/88 SQL contracts** including **20 HR contracts**, and
the replay multi-session harness with **0 failures**. Separate HR two-session
tests passed **5/5**, including concurrent self-service duplicate rejection
and exact-zero synthetic cleanup. New document uploads request
`cacheControl: '0'`; local repository verification passed, while live Storage
and CDN behavior remain unverified. After that replay, one unrelated Admin AI
migration appeared, making the current versioned tree count 585; all 42 HR
migrations were already in the 584-file replay. Production still has the older RPC.

Latest complete Admin suite: **1,941 passed, 5 skipped, 0 failed**. Admin
analysis reported no issues in **76.7s**; Web release build passed in **226.3s**
with successful Wasm dry run. Observed run record is
`.tmp/hrms-admin-cache-control-verification-20261222.txt`.

Build a remote-shaped synthetic schema fixture, reconcile migration/table/RPC
drift, and continue restricted-role plus compact/accessibility review. Branch
listing returned default `main` with its `project_ref` equal to the Production
project ref, so it is not an isolated database. SQL tooling accepts only
`project_id`. Real isolated Auth/RPC and Storage byte/signed-URL
tests remain open. Production recovery is unverified; no remote write occurred
and Production remains **NO-GO**.

## Admin Dashboard and ecosystem consistency — current continuation

- The Dashboard uses one repository, Cubit and widget path at desktop and
  compact widths. Read-only Production inspection found its metrics RPC also
  reads `orders.order_items`, `identity.profiles`, `catalog.products` and
  `core.branches`, but those four relations were missing from the Realtime
  publication. The local dependency list, forward migration, and publication /
  RLS / authenticated-SELECT contract now include them. No Production write
  occurred. The 42 focused Dashboard tests passed, including a desktop-to-800
  dp resize with unchanged metrics and one repository read.
- Full Customer analysis on the final source found no issues in **110.2s**.
- Final full Customer rerun after the Assistant and Home refresh changes used
  `flutter test --no-pub --concurrency=1 --reporter compact test` and passed
  **1,965**, skipped **44**, failed **0**, exit 0. The route audit uses preview
  repositories, not live-service E2E. An earlier compact run showed two
  failures in coupon text and Product Details; those two files passed together
  in isolation (20/20). After the Catalog, Branches, Inventory and Stock
  Movements work, the full Admin suite passed **1,933**, skipped **5**, failed
  **0**, exit 0 after the final Delivery response validators. Full Admin
  analysis after that change found no issues in **93.9s**. Inventory and Stock
  Movements Cubit tests passed **20/20**.
- Final Customer release checks passed: Web Release in 93.5s with a successful
  Wasm dry run, and Android Release APK at 82.5 MB (Gradle assembleRelease
  165.9s). Customer Windows Release passed in 116.0s. Final Admin Windows
  Release passed in 94.6s, with a non-fatal CMake policy warning from
  `webview_windows`. Android emitted a non-fatal KGP migration warning for
  `flutter_image_compress_common`. Final Admin Web Release passed in 99.6s
  with Wasm dry run; its Windows Release passed in 94.6s, and its standard
  Android Release APK passed at 107.7 MB (Gradle assembleRelease 22.0s). The
  preceding `--no-pub` APK attempt failed after 121.8s on a generated
  `integration_test` registration; the standard build regenerated the
  registrant and passed. No lockfile change was observed.
  macOS/iOS builds were not run because this Windows host has no Xcode toolchain.
- Discovered and mapped 46 Admin destinations and 54 Customer route classes,
  plus five Customer shell tabs. Dashboard and Customer Categories have source
  traces. Products, Categories, Branches, Delivery Zones, Delivery Management,
  Inventory and Stock Movements, Customer Home, Assistant and `MainPage` have
  partial source, scope and freshness findings; Checkout has a separate
  route/contract trace. Thirty-eight Admin destinations, 51 Customer route
  classes and three other
  Customer shell tabs remain open in
  `docs/autonomous/ECOSYSTEM_DATA_COVERAGE.md`.
- Production read-only checks confirmed the Catalog/Branch Realtime tables are
  RLS-protected and SELECT-readable but not published. Staff-role and stock
  tables have no authenticated SELECT; the local screens refresh on reentry and
  resume, but those sources still lack live cross-device signals. Production
  branch RPCs also lack consistent branch checks. Local scoped wrappers and a
  rollback-only SQL contract are prepared; no SQL runtime was available to run
  the contract.
- Customer Home now force-refreshes its app-scoped `HomeCubit` when returning
  from another tab and on foreground resume, so the branch price cache does not
  persist through those transitions. The full Customer run on this code passed
  1,965 tests, skipped 44 and failed none. It still has no Home Realtime feed
  or measured same-tab propagation window.
- The Customer Assistant's hardcoded product recipes and canned shop-policy
  answers are removed. Product claims use the current branch snapshot and
  otherwise answer as unverified. Business-policy answers require a non-empty
  authenticated server article of the expected source type; Production has
  zero active articles. Snapshot resume and conversation-delete fencing are
  covered by the final full suite. No live same-user cross-device acceptance
  occurred.
- Authenticated desktop/tablet comparison remains blocked. The user approved
  a Supabase branch, but project `webzzasosevzymftgszn` is on Free and branch
  creation requires Pro. No branch was created or charged, and Production E2E
  credentials were not used. No physical tablet is connected; the 800 dp
  resize is a widget test only. Production backup / restore is still
  unverified, so local security and Realtime migrations are not deployed.
- Resume with the remaining route source/cache/permission/synchronization
  matrix, then repeat the same-user desktop/tablet comparison in a genuinely
  isolated authenticated backend. The Supabase Free plan blocked the approved
  branch before creation; local PostgreSQL and Docker are unavailable. Do not
  call the ecosystem assignment complete based on these local passes.

## Latest Admin AI continuation — deployment and acceptance state

This section supersedes earlier Admin AI notes below that say the worker is
missing, the migration is not hosted, or all Production changes are blocked by
backup recovery. The owner authorized the scoped Admin AI Production rollout
and waived backup/restore verification for this scope; no unrelated business
operations were authorized.

- Applied nine earlier Admin AI migrations plus continuous-dispatch and
  verified-project URL binding. The latter ledger versions are `20261222155938`
  and `20261222160354`. Deployed `ai-assistant` v63 (`verify_jwt=false`),
  `admin-ai-agent` v41 (`verify_jwt=true`), learning worker v3
  (`verify_jwt=true`) and dispatcher v1 (`verify_jwt=false` with its own
  server-side Vault-token authorization). Project status is `ACTIVE_HEALTHY`,
  PostgreSQL 17.11.
- Production read-only SQL after deployment confirms zero utterances, scenarios
  and jobs; scheduler disabled; no Cron row or dispatcher secret names; and
  database size 46,683,827 bytes. The cancel RPC still uses a `FOR UPDATE` row
  lock, denies `PUBLIC`/`anon` execution and grants `authenticated` execution.
- The Learning Center controls server jobs/scheduler. Dispatch claims a
  single-flight lease, uses fenced job leases, heartbeats, bounded pages and
  retry/yield recovery. Defaults are two 250-row pages per dispatch and a
  450 MiB database-size cap. Schedule is intentionally off pending live
  authenticated validation.
- Current generated seed remains 1,272 candidate examples. They are not
  validated, approved, or stored; the 1,200,000 quality-reviewed target is
  unmet. No paid provider request was made.
- Verification: 232 Deno tests passed, listed Deno checks and formatting
  passed, 18 focused Learning Center/repository Flutter tests passed, targeted
  Admin analysis is clean, the local SQL contract passed, and two concurrent
  PostgreSQL sessions proved exactly one dispatcher lease. Both uncredentialed
  Edge endpoint probes returned 401. This is not a live authenticated job run.
  The earlier replay without the captured hosted-state fixture stopped at
  `20261208115335_notification_error_redaction_forward.sql`; the latest
  fixture-backed 588-file replay passed. The latest complete serial Admin test suite
  exited 0 with 1,905 passed, 0 failed, and 5 skipped at the AI checkpoint; the
  later HR continuation supersedes that count with 1,913 passed, 0 failed, and
  5 skipped. This supersedes the
  earlier 46-failure run.
- Immediate resume: use a genuine Admin Auth session to verify scheduler
  controls, job creation, worker execution, stored rows, and UI readback; add
  scale testing;
  expand only semantically grounded data, then measure held-out quality.
  Durable semantic summaries, correction capture, true response streaming,
  broad capability coverage, provider cost/routing acceptance, and the
  1.2-million quality target remain open.

## Critical Customer app stabilization — 2026-12-22

The current Production evidence supersedes older coupon notes. All seven
`quote_checkout` HTTP 404s occurred before the already-recorded correction
version `20261221191235`. The 17:07 UTC PostgreSQL log contains `42P01: missing
FROM-clause entry for table "v"`, matching the old `v.discount` reference;
the deployed body now uses `v_discount`, with no later 404 and four subsequent
HTTP 200 responses. A later quote HTTP 400 occurred at 22:57:34 UTC; a
PostgreSQL `23514: order total below delivery minimum` appeared 195 ms later,
but the logs do not expose a shared request ID, so the cause is suggested
rather than proven.
A separate `coupon_line_breakdown` call is confirmed to write through
`orders.replace_customer_cart()` while declared `STABLE`, causing SQLSTATE
`25006` / HTTP 405. Its local replacement reads the signed-in
customer's synchronized cart without mutation. The pickup slot RPC separately
fails with SQLSTATE `42702` because its `slot_start` output name collides with
an unqualified capacity-table column; a local forward migration qualifies it.
Both fixes and rollback-only checks passed against a synthetic PostgreSQL
17.12 fixture. Security review also confirmed the hosted `public.bundles`
invoker-view/RLS gap and anonymous access to aggregate coupon usage and
customer-memory RPCs; least-privilege local migrations and contracts exist.

The current pass has not changed Production. Its backup/restore safeguard is
still unverified. The Checkout Cubit now maps that SQLSTATE/message to the
existing localized delivery-minimum message, checks the threshold against the
returned authoritative quote, and suppresses automatic retries for an
unchanged rejected quote, including route re-entry. Its regression verifies
the copy, cleared quote/loading state, and ordinary plus forced retry
suppression. A fresh serial Customer suite completed with **1,936 passed, 44
skipped, 0 failed** (1,980 visible cases; runner exit 0;
`.tmp/customer_full_suite_20261222_final_quote.jsonl`). Targeted analysis found
no issues in the five changed Dart files; the earlier full root analyzer also
reported no issues.
The isolated PostgreSQL 17.12 replay applied all 576 versioned files and passed
the listed behavior and concurrency checks with 0 failures. After the Checkout
quote fix, a release-aware `flutter build apk --release` completed in 152.3s
and produced an 82.4 MB APK; running without `--no-pub` regenerated Android
plugin registration without the
dev-only integration test plugin. Deno/Moyasar Edge tests cannot run because
Deno is absent. The actual payment/provider journey and representative-device
performance profile still need separate evidence. See
`docs/autonomous/DEFECT_REGISTER.md` for remaining gates.

## Customer category cache and cross-platform data audit (2026-12-22)

The Categories page previously restored cached product and bundle records,
including prices, discounts and branch availability, before refreshing. Its
cache now stores category labels only. A cache hit is marked stale, commercial
rows are cleared until Supabase returns live products and bundles, and legacy
envelopes are rewritten without those fields even when the refresh fails.
Arabic and English stale/retry UI is present. An expired cache miss now clears
the Cubit's prior prices before revalidation, and the short-viewport retry
state scrolls without overflow. The focused category suite passed 39/39; the
final complete Customer run passed **1,935 tests, 44 skipped**. Targeted
analysis of the changed category files found no issues.

An earlier root analysis run exited 1 on the deprecated `hasFlag` reference in
the already-modified Admin HR dashboard test. The latest root Customer
`flutter analyze --no-pub` run exited 0 with no issues. The separate Admin
analyzer at that earlier checkpoint reported no issues in 14.2s. The Admin
suite then ended at **1,847 passed, 46 failed, 5 skipped** out of 1,898. Those
Toastification initialization failures across shell, delivery, product,
subscription and editor tests were later resolved by the adapter fix recorded
in the current HRMS continuation above.

Read-only checks found the root and Admin Flutter Supabase URL/publishable-key
inputs resolve to the same project and key; both app versions are `1.0.0+1`.
The generated Flutter config still targets Production and no isolated hosted
environment was available. Production is `webzzasosevzymftgszn`, has 529
migration ledger rows (latest version 306), and remains untouched. Its
`public.bundles` view is updatable, lacks `security_invoker`, and grants anon
all four CRUD privileges; three exposed anon RPC grants also include confirmed
customer-memory and aggregate-coupon defects. The local PostgreSQL 17.12
contracts for both prepared least-privilege fixes passed. No verified backup or
restore drill is available, so hosted changes stay blocked.

This pass is not a complete screen-to-source inventory or cross-device
acceptance. A first pass found direct Supabase calls in presentation code in
both apps, and there was no same-user/same-branch comparison on Windows, macOS,
Web, Android, iOS or tablet. Auth switching, Realtime propagation, all-entity
cache invalidation, non-Web release builds and device concurrency remain
open. Do not mark the ecosystem synchronized until those checks and the
remaining screen inventory are completed.

## Admin dashboard cross-device freshness and ecosystem coverage (2026-12-22)

The reported desktop/tablet difference was in the Admin Dashboard. The
authenticated `public.admin_dashboard_metrics()` RPC and Dashboard repository
are shared across responsive layouts. The RPC reads orders and order items,
customer profiles, the company revenue target, active products, and managed
branches. The Dashboard's Realtime feed previously watched only
`orders.orders` (plus the already-published `core.app_settings` source). The
read-only Production publication check showed that `orders.order_items`,
`identity.profiles`, `catalog.products`, and `core.branches` were absent. A
device left on the Dashboard could therefore keep old best-seller, customer,
first-product, or branch-image metrics after another device changed those
sources.

`DashboardDependencies.liveTables` now lists all six metric sources. Forward
migration `20261222130000_admin_dashboard_realtime_dependencies.sql` adds the
four missing tables to `supabase_realtime`; its contract checks publication
membership, RLS, and authenticated SELECT. Production remains unchanged.
Local PostgreSQL 17.12 contracts passed for Dashboard publication, bundle/view
grants, and customer RPC grants. The existing view contract also exercised the
optional `public.loyalty_tier_thresholds` compatibility view using a synthetic
local fixture.

The Admin Dashboard Cubit and page layout suite passed **42/42** after adding
an 800 dp resize assertion that keeps the same metric values with a single
repository read. Targeted analysis of the Dashboard dependency/test files
reported no issues. This confirms shared responsive state locally; it does not
reproduce the authenticated two-device report.

Static route discovery records **46/46** Admin destinations with page builders
and **54/54** Customer route classes with app/router references, plus five
Customer shell tabs. The Dashboard and Categories tab now have source/cache/
refresh traces in `docs/autonomous/ECOSYSTEM_DATA_COVERAGE.md`. Forty-five
Admin destinations, all 54 Customer route classes, and four other shell tabs
still need tracing. The Categories trace confirms refresh-on-activation and
selected-tab resume behavior; it does not establish live cross-device
propagation.

The authorized Supabase project is on Free. The user approved the quoted
`$0.01344/hour` branch, but Supabase rejected creation because branching
requires Pro; no branch was created or charged. Production E2E credentials
remain unused. Production backup/restore is still unverified, so do not apply
the prepared security or Realtime migrations there. Read-only security review
counted **19** anonymous-executable `SECURITY DEFINER` routines across the
database; 8 are in unexposed `ai`, while 11 are in exposed Data API schemas.
Three exposed defects (coupon aggregate and the two customer-memory RPCs) have
local least-privilege fixes; the remaining eight exposed functions have
reviewed public contracts.

## Customer bundle image, Settings layout and checkout retry loop (2026-12-22)

Production Storage metadata showed one customer bundle image at 51.8 KB versus
13 product images averaging 284.9 KB, so the delayed bundle was not a large
payload. The repository had serialized image URL signing and product lookup;
they now start in parallel. Personal bundle images also share an owner-scoped
immutable-path cache key on Home and My Bundles, allowing a refreshed signed
URL to reuse the same native disk-cache entry. First-load latency was not
measured on a representative phone. Settings keeps language and theme in one
row at a 320 dp viewport, and its three destination cards share one measured
height. Checkout retries a failed quote automatically only on page entry or
return; cart-state error emissions now leave the explicit Retry action
available instead of starting repeated cart-sync attempts.

Verification: the focused Settings, bundle repository and Checkout page suites
passed 12/12; the Arabic Settings layout also passed at 320 dp, and a repository
test confirms image signing and product lookup start in parallel. Scoped
`git diff --check` passed. A separate targeted `dart analyze` process produced
no result and was stopped after stalling, so analysis is not claimed for this
change. No representative-device image timing or live checkout request was
performed.

## Customer checkout spinner audit (2026-12-21)

The customer reported that the Checkout confirmation button stayed on its
spinner. `PaymentMethodBottomBar` keeps its local busy flag until every awaited
step returns. The server order RPC, rate-limit preflight, local idempotency
storage and saved-card preparation/charge/verification did not all have a
bounded wait, so a stalled response could leave the customer on Checkout.
Checkout/order requests now time out after 20 seconds; the best-effort rate
limit preflight times out after five seconds and then lets the authoritative
database RPC decide. Saved-card payment preparation, charge and verification
also have a 20-second bound. The button now says “Confirming order…” while
busy, and a timed-out order retains its idempotency key so retrying the same
cart cannot insert a duplicate.

Verification: focused Checkout and payment tests passed 75/75. The final
serial Customer suite passed 2,266, skipped 44 and failed none. The two stale
Arabic product-card references were reviewed and updated; both dedicated visual
tests pass. Toastification harnesses include the required wrapper and reset
shared managers, and the affected loyalty, order and subscription test files
pass. Full Customer analysis completed with no issues (165.6 seconds). The
route audit captured 40 static routes in Arabic and English at phone and wide
sizes with no render exceptions; 29 differ from existing goldens and 11 match.
Ten argument-based routes and three backend/map-bound routes remain outside
that capture, so broad route golden review is still open. The suite skipped 44
checks requiring database/auth test settings. No live order, card charge or
production write was used.

## Order details issue action spacing (2026-12-22)

Added a 16 dp `AppSpacing.lg` gap between the order item card and its Report an
Issue action. The focused widget test pumps the English order-details surface
and measures the rendered gap; it passes. Targeted analysis of the details
view and test reports no issues.

## Active task priority: Admin AI Assistant operational execution

Continue the Admin AI Assistant from Phase 3.3. Client conversation traces are
diagnostic only; they remain distinct from server-owned agent task runs and
business execution receipts. The existing confirmation-gated write lifecycle
still checks owner, session, permission, branch, preview consumption and
expiry, then completes only after a verified database receipt.

The local migrations `20261222030000_admin_ai_agent_task_checkpoints.sql`,
`20261222060000_admin_ai_agent_task_run_cancellation.sql`, and
`20261222070000_admin_ai_agent_read_plan_resume.sql`,
`20261222080000_admin_ai_agent_execution_leases.sql`, and
`20261222090000_admin_ai_execution_cancel_confirmation_fence.sql` add
service-role-only
multi-step plan/step checkpoints, owner-scoped cancellation, and explicit
read-only plan resume, fenced worker leases, and cancellation/confirmation
serialization. The Edge Agent
persists tool names, dependency keys, states, safe failure codes and result
hashes; it does not store model arguments or business result payloads. The
database prevents a dependent step from starting before its prerequisites
complete, blocks replay of completed steps and write previews, and links a
confirmation-gated step to the existing action task. The receipt trigger marks
that step complete only after the existing receipt path verifies saved
business state. The conversation workspace displays these rows separately
from client traces; the AI Control Center reports their counts separately.

The Workspace can resume an interrupted, fully checkpointed read-only plan
from its original saved user turn. The server verifies owner, conversation,
message ordinal/hash, current plan metadata and step state, then the same
registry re-runs its reads to rebuild context. Read attempts retain only
bounded states and result hashes. Resume fails closed if the saved prompt no
longer matches, the plan includes a write preview, tool/dependency metadata
changes, or a step is still active. Writes continue through the existing
confirmation and receipt recovery lifecycle.

Conversation restore now requests one automatic resume when the server-listed
run is at least 120 seconds stale and every incomplete checkpoint is
read-only. The client uses server `updated_at` only to select a candidate; the
lease claim, saved-turn hash, staff identity and current permissions remain
authoritative. A fresh or active lease is rejected by the database, and any
plan containing a write preview is excluded. This recovers interrupted reads
when the staff member returns to the workspace; it is not a scheduled worker
that continues after the Edge process exits.

Cancellation revokes unconsumed linked write previews, closes planned/failed
work and stale steps older than five minutes. It refuses to claim cancellation
while a tool step is recently active or a consumed preview needs receipt
recovery. The run records the requesting staff ID, time and bounded reason.
The Workspace exposes this action and the Control Center counts cancelled runs.

Migrations `20261222080000_admin_ai_agent_execution_leases.sql` and
`20261222090000_admin_ai_execution_cancel_confirmation_fence.sql` add
server-owned 90-second leases, a 25-second Edge heartbeat, monotonic fencing
generations, five total lease claims including the initial claim, three starts per read step, and
best-effort lease release. Tokens are stored only as hashes. Recovery remains
explicit and read-only; writes never resume through the Agent worker. The
action-task cancellation RPC now locks the source preview before checking its
consumed state. Missing preview state fails closed for receipt recovery. This
fix was required after a real two-session local test reproduced cancellation
winning incorrectly against a consumed banner preview.

Local evidence: the exact Deno workflow suite passes 218 tests and its full
listed type check passes. The current 10-file Admin assistant/AI knowledge
Flutter set passes 114 tests; post-change analysis of the task Cubit and panel
test reports no issues in 7.5 seconds. Loopback PostgreSQL
17.12 rollback-only contracts pass for plan idempotency, dependencies, safe
retry, bounded total lease claims, stale-generation rejection, cancellation
fencing, receipts, owner isolation and recovery. The real multi-session
PowerShell contract at
`supabase/tests/admin_ai_agent_execution_concurrency_test.ps1` passes both
confirmation-first and cancellation-first races and proves a competing worker
cannot replace the active lease. It verifies that fixtures are cleaned up.
The full Admin analyzer on the current source found no issues in 47.0 seconds,
and the current Admin web build succeeded in 116.9 seconds with the Wasm dry
run succeeding. The full Admin test run
before the recovery change ended at 1,837 passed, 46 failed and 5 skipped;
the 114-test focused suite passed after the change. Production remains
unchanged. Durable background dispatch after the Edge process exits, full-suite
failures, genuine Auth, hosted UI-to-DB execution, provider route/cost
verification, and verified production recovery remain open; do not claim
production readiness.

## Admin AI learning continuation (2026-12-22)

The existing Admin AI execution engine and versioned AI Knowledge workflow
remain in place. The published-example retrieval path validates examples
against currently registered tool schemas and dependencies. Local deterministic
generation now creates **1,272 unique candidate utterances** across 53 tools,
15 domains, and six dialect/language labels. The 281-case evaluation corpus
remains separate; generated candidates are not approved, published, or counted
as validated training data.

The new local migration `20261222080050_admin_ai_learning_corpus_v2.sql` adds
normalized scenarios/utterances, bounded service-role ingestion, exact
deduplication, keyset browsing, 90-second leases and fencing, bounded retries,
failure/cancellation handling, independent author/reviewer workflow, rejection
reasons, and durable review audit events. A rollback-only loopback PostgreSQL
17.12 contract passes for ingestion limits, cursor replay, role separation,
published-only retrieval, audit history, retry and cancellation fencing. The
existing Learning Center now reads corpus metrics/pages and jobs, reviews
utterance/scenario pairs atomically, shows audit history, and controls stored
jobs. Focused Flutter/repository tests pass 12/12, targeted analysis is clean,
and both design-token ratchets pass. The schema and fixtures were confirmed
rolled back. The UI cannot create jobs or start ingestion because no background
worker/dispatcher is implemented. No large-scale ingestion, isolated hosted
Auth, provider request, production migration, or deployment occurred.

The new user target is **1,200,000 unique, validated records**; current local
candidate generation is 1,272 and none are validated or stored. This is a
substantial open gate, not a completed phase. The connected production project
is on the Free plan; automatic backups are unavailable there, a CLI schema dump
returned HTTP 401 `Invalid access token`, and no production database password
was available for `pg_dump`. Backup/recovery is unverified, so no production
write is allowed. Full counts, evidence, and remaining gates are in
`docs/ai-agent/AI_LEARNING_CENTER_STATUS.md`.

**Current resume point:** implement a server-side isolated worker and guarded
job creation/import flow; benchmark resumable ingestion; expand semantically
meaningful capability and multi-step scenario coverage; and prove held-out
quality. Keep rows in candidate status until independent review and validation
pass. Continue semantic memory, corrections, streaming, provider controls, and
effectiveness work. Do not call the system production-ready.

## HRMS continuation

**Superseding checkpoint:** the HRMS remains Production **NO-GO**. Exact 12
destination IDs/order are preserved. The clean isolated PostgreSQL 17.12 replay
passed **584/584 migrations in its 18:44:25 +03 snapshot**, schema assertions, **88/88 SQL contracts**
including **20 HR contracts**, and the multi-session harness with **0 failures**.
Payroll/compensation/attendance concurrency passed **5/5**; the latest
self-service RPC and branch-picker Flutter batch passed **22/22**. The complete
Admin suite passed **1,941**, skipped **5**, failed **0**; final analysis found
no issues in **76.7s**, and the Admin Web release build passed in **226.3s**.

All 12 HR destinations were visually reviewed in Arabic RTL/light at 1266×713;
HR settings was also checked in English/dark. Compact widths, screen-reader and
keyboard behavior, and exhaustive page × language × theme review remain open.
The connected Supabase target is Production project `webzzasosevzymftgszn` with
a 529-row ledger. All 22 local HR repository RPC names are absent remotely;
the 584-file local chain has 42 HR migrations, with 33 HR version IDs absent,
four same-name version mismatches and 27 remote HR migration names missing
locally. No verified backup/recovery,
isolated Supabase branch, real Auth session or Storage HTTP transfer/signed URL
test is available. No Production write occurred. The detailed acceptance report
and exact next task are in `docs/hr/HR_RESUME.md` and
`docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.

The continuation details below are historical and superseded by this checkpoint.

The HRMS implementation remains Production **NO-GO**. The exact 12 destination
IDs/order are preserved. The final isolated PostgreSQL run passed **19/19 HR
SQL suites**, including the new self-scoped request history and the existing
four two-session payroll, advance, compensation and attendance cases. The
23-file HR-focused Flutter batch passed **81/81**.

The earlier full Admin run's 46 failures were traced to the shared toast
adapter assuming `ToastificationWrapper` in widget test routes. It now uses
the configured Toastification overlay when present and falls back to the route
SnackBar when absent. The final full Admin run after self-service correction
changes is **1,913 passed, 5 skipped, 0 failed**; the skips are the invitation
probe without `INVITE_TOKEN`, three development Supabase E2E tests without
four `E2E_*` variables, and the welcome golden without `GOLDENS=1`. Admin
analysis passed with no issues in 83.1s; the Web release build passed in
150.5s with successful Wasm dry run.
A previous 575-file clean replay passed schema assertions and 18 HR suites,
then reported three payment concurrency fixture failures. The latest fresh
579-file replay with captured hosted ACLs passes schema assertions, all 86 SQL
contracts including all 19 HR suites, and the multi-session harness with 0
failures. Without the captured fixture, the notification grant preflight still
blocks. Upgrade from the current 529-row Production ledger remains unverified.

All 12 live HR destinations were then visually reviewed in Arabic RTL/light at
1266×713. HR settings was additionally checked in English and dark mode without
activating write controls. A focused rerun of offboarding, document repository /
panel and settings tests passed 23/23. Compact layouts, screen-reader behavior,
and exhaustive page × language × theme coverage remain unverified.

The forward-only document bridge was applied transactionally and replayed on
the isolated PostgreSQL 17.12 clone. Its synthetic restricted-role contract
checks upload reservation, size/type matching, out-of-order version completion,
cross-branch and cashier denial, and private Storage reads. The PowerShell
concurrency test launcher was repaired for Windows argument quoting and all
four cases then passed. The bridge has not been applied remotely or verified
against a remote-shaped database fixture.

The local schema review found that `public.admin_hr_shift_templates` inherited
PostgreSQL `PUBLIC EXECUTE`. Forward correction
`20261222120000_hr_schedule_templates_rpc_grants.sql` now revokes public/anon
execution from all three schedule-template RPCs and explicitly grants
`authenticated`. Its rollback-only contract invokes the read RPC under `SET
ROLE anon`, confirms denial, checks manager branch scope, and verifies hardened
function settings. Local HR RLS now covers 27/27 tables and no `admin_hr_*`
RPC is anon-executable.

The dashboard metric cards and chart rows now expose one localized semantic
button with metric value and a 44 dp minimum chart hit target. A
semantics-enabled Flutter regression verifies the label, button role and tap
action. The existing self-service destination also has a bilingual request-
history section backed by `hr_my_requests()`, with status, dates/times, review
notes, empty/error/loading states and retry. It adds no route. Manual screen-
reader and keyboard traversal remain open.

Read-only inspection confirms the connected target is Production Supabase
project `webzzasosevzymftgszn`, with a 529-row migration ledger and divergence
from checked-in HR migrations. Remote HR has 28/28 tables with RLS and no direct
table grants. Its 116 public HR-named function overloads start with
`admin_hr_` or `hr_`; the 91 `admin_hr_*` overloads are authenticated-only
`SECURITY DEFINER` functions with empty `search_path`. A read-only exact
signature query confirmed **20/20** repository RPC signatures are absent
remotely. The live private bucket and RPC contracts were
inspected, but real Auth sessions, Storage HTTP transfers and signed URLs were
not exercised. Current local files include 579 versioned migrations and 40
HR-named files; 31 HR versions are absent from the remote ledger, four
same-named files have version mismatches, and 27 remote HR names have no local
file. Local migration `304b_delivery_legacy_service_rpc_compatibility.sql`
restores the observed service-only RPC required by migration 305 in the clean
replay without modifying or skipping historical migrations. Backup/recovery
remains unverified and the Production ledger upgrade path remains blocked. The
new self-service migration was applied directly to the isolated clone for SQL
verification, then its function and indexes were removed without editing its
502-row migration ledger.
See `docs/hr/HR_RESUME.md` and `docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.

## Prior Admin AI work carried forward

- Reproduced and fixed task-trace loss in the staff conversation save RPC. The
  new forward migration preserves only bounded, allowlisted task metadata; its
  rollback-only SQL contract passes on the loopback PostgreSQL 17.12 clone.
- Added a bilingual task inspector and coalesced concurrent history restores.
  The Admin assistant panel suite passes 34 tests; targeted analyzer is clean.
- Continue durable lifecycle work for the remaining multi-step read/planning
  checkpoints, retention/reconnection, and interactive result recovery. Keep
  task traces labeled as client-reported and keep approval recovery fail-closed.
- Reconcile complete local migration/test coverage and prepare safe real
  integration scenarios. Do not call production ready until authenticated
  Supabase, provider/cost gates, and UI-to-database E2E are observed.

## Prior repository verification notes (not Admin AI acceptance)

- Card preview privacy fix is implemented and its focused test passed 9/9.
- Dashboard refresh affordance is implemented; its focused test passed 30/30.
- Latest full Customer serial suite: 1,921 passed, 44 skipped, 0 failed after
  correcting stale layout, coupon-concurrency, and profile-save test expectations.
- Full Admin suite before the latest HR continuation: 1,831 passed, 5 skipped, 0 failed. The observed delivery
  golden and shared UI golden differences were reviewed; updated baselines and
  the scroll-state harness fix are recorded in the Admin test changes.
- Root and Admin `flutter analyze --no-pub` both pass with no issues. Root
  analysis took 89.4 seconds after excluding `.tmp_flutter_sdk/**` and
  `third_party/moyasar/**`; Admin analysis took 18.0 seconds.
- The current isolated HR verification is **19/19 SQL suites** plus 4/4
  two-session payroll/advance/compensation/attendance cases. Local HR RLS is
  enabled on **27/27** tables, with zero anon-executable Admin HR wrappers. The bundle-view and
  customer-RPC privilege SQL contracts also passed on the same clone. No
  Production database was used for workflow tests.
- HR branch metadata, payroll preview, period eligibility and duplicate advance
  defects were reproduced before local fixes. The new private employee-file
  document flow and scoped payroll CSV export stay within the current 12 pages.
- The preceding Admin snapshot executed 1,893 tests: 1,841 passed, 47 failed,
  and 5 skipped, with zero failing HR paths. It is superseded by the current
  run recorded above; previous analysis/build results are historical.
- The read-only security-definer review confirmed three anonymous-executable
  customer RPC defects. Their local revoke migration and privilege contract
  pass, but the hosted ACLs remain unchanged pending verified recovery.
- The full Customer serial suite exited 0; its JSON log is in ignored `.tmp/`.
- Remote Supabase checks were read-only. No migration or Edge Function was
  deployed, and no AI provider, payment, or notification request was sent.
- Preserve the user's existing uncommitted files and worktree state.
- Customer UI work grouped the Settings page, moved language/theme controls to
  the top, removed the header subtitle, equalized card gaps, and reduced both
  Home banner gaps to 8 dp. The preference-to-shortcut gap is now 12 dp. The app
  was visually inspected on emulator, but the latest Settings refinements were
  not re-rendered. The Profile editor redesign was later reverted at the user's
  request; the prior form layout and account actions are restored. The visual
  inspection and focused analysis below describe the now-reverted version and
  do not verify the restored layout. The restored Profile editor is covered by
  the full passing Customer suite, while Arabic/dark and enlarged-text visual
  checks remain unverified. The earlier
  `flutter run` invocation still had the Gradle APK metadata packaging failure.

### Home banner top gap correction · 2026-12-29

- The gap before the mid-page Home banner was still 4 dp because
  `home_page_body.dart::_gapBetween` explicitly returned `AppSpacing.xs` after
  the popular-products section; the gap below already returned `AppSpacing.sm`
  (8 dp). A previous top-padding tweak targeted an unused single-banner widget
  and could not change this rendered carousel.
- Changed the source gap rule to `AppSpacing.sm`, matching the bottom gap, and
  removed that misplaced per-widget padding. Formatting and diff checks passed;
  no tests were run for this follow-up.

### Admin POS product card polish · 2026-12-29

- The POS product image used `BoxFit.fill`, which distorted source proportions.
  It now uses `BoxFit.cover` in the existing image viewport. The card's add
  action now uses the shared create-button component's circular icon-only mode.
- Admin targeted analysis of `AdminCreateButton` and `PosProductCard` passed;
  tests were not run for this visual change.

## Customer saved-card follow-up (2026-12-21)

The Add Card flow no longer waits indefinitely on `moyasar-save-card`: each
request is bounded to 15 seconds and the verification loop to five minutes.
Timeouts keep the pending token and show a localized instruction to reopen
saved cards before retrying. Returning from the saved-card page or Checkout
reloads the list and retries reconciliation. Targeted analysis of six touched
Dart files passed with no issues in 35.5 seconds. No card or live payment was
used. The isolated HR payroll SQL task now passes; continue the HR backend and
permission audit in `docs/hr/HR_RESUME.md`, and never use production as a test
target.

## Customer coupon follow-up (2026-12-21)

The Checkout coupon flow now blocks duplicate submissions, displays a localized
checking state, times out stalled cart/validation calls, and reports an
ambiguous cart/branch/server failure as a verification problem instead of
calling the code invalid. Checkout initializes its branch from `BranchCubit`.
Read-only production inspection found `WELCOME` active, percentage-based, and
unexpired. Aggregated PostgreSQL logs show the quote RPC failed with SQLSTATE
42P01, `missing FROM-clause entry for table "v"`, when applying a coupon. The
legacy quote function referenced the SELECT alias after its scope ended. The
forward migration uses the PL/pgSQL `v_discount` variable in both checks. Its
regression failed before the fix and passed after it on an isolated local
clone; the test rolled back. The latest rerun also passed on isolated
PostgreSQL 17.12 after adding the clone's missing local prerequisite
`20261215120000_customer_contact_phone_signup.sql`; the regression fixtures
were absent after rollback. Rechecking after the latest screenshot found the
same alias in the production function, the migration absent from the production
ledger, and seven matching PostgreSQL errors in the prior 24 hours (latest
2026-12-21 17:07:20 UTC). After the user explicitly instructed us to bypass
the recovery-evidence gate once, `fix_coupon_checkout_quote` was applied to
production and recorded as ledger version `20261221191235`. Read-only
verification confirmed the live function now uses `v_discount` in both
post-SELECT checks. No live customer checkout was run after the migration.

## Customer Checkout route re-entry retry (2026-12-21)

The user reported that leaving Checkout after a coupon/quote failure and
returning showed the old price-refresh error. Checkout uses an app-scoped
`CheckoutCubit`, which retained the failed quote signature and suppressed the
same request. `CheckoutPageBody` now observes `didPopNext` and retries the quote
on return, forcing a retry while `quoteError` is present. A route-cover/re-entry
widget regression test verifies this behavior. The focused Customer regression
run passed 71 tests. The full serial Customer run passed 1,921 tests, skipped
44, and failed 0. Customer library and touched-test analysis passed in 62.3s.
The hosted quote SQL defect remains separate and unapplied pending verified
recovery safeguards.

## Windows Debug build check (2026-12-21)

`flutter build windows --debug` completed successfully in 123.3s and produced
`build/windows/x64/runner/Debug/new_cofee.exe`. NuGet was absent from PATH, but
Flutter continued with its download/cache fallback. The build emitted missing
PDB linker warnings from Firebase native libraries; no build errors occurred.
The user's `CMP0175` notice comes from `webview_windows`' plugin CMake file and
is a development warning, not a project CMake failure.

## Customer scheduled pickup follow-up (2026-12-21)

Read-only production checks confirm Bathan is active in Asia/Riyadh and has six
enabled weekly pickup windows. Checkout's RPC logs show `column reference
"slot_start" is ambiguous`, which the previous client state mapped to “no
pickup days.” A forward migration uses a local `v_slot_start` for capacity
lookups; Checkout now shows a localized retry state when loading days fails.
Targeted Checkout and localization analysis passed. The later focused Checkout
regression run included pickup Cubit and repository coverage; no production
writes were made.

## Customer Profile editor rollback (2026-12-21)

At the user's request, restored `EditProfileForm` and `AccountDeletionTile` to
their committed versions, removing the added avatar summary, grouped card form,
and destructive action treatment. Kept the separate Settings screen work.
The restored page has not been re-rendered or analyzed in this pass.

## Settings logout spacing (2026-12-21)

Reduced the gap above the Log Out button from 24 dp to 16 dp and the trailing
ListView padding from 32 dp to 24 dp, using existing spacing tokens. The layout
was not re-rendered; no tests were run.

## Customer Categories load failure (2026-12-21)

Read-only production logs showed category requests returning 200 while product
requests used by the Categories page returned 400 with `column
products.archived_at does not exist`. The live `public.products` view omits that
column even though the underlying `catalog.products` table has it; customer
RLS already excludes archived rows. The client repository now omits that
column and its filters from product list/detail reads. Targeted Flutter
analysis passed; no tests or production changes were made.

Favorites uses the same product projection before it can turn on a newly tapped
heart. Recent logs contain ten matching product-query failures, but no favorite
insert; `customer_favorites` reads returned 200. The shared projection fix
therefore also fixes the pre-save lookup used by `FavoritesCubit`.

## Home product strips (2026-12-21)

The published home design still has visible `catalog.featured` and
`catalog.recommendations` strips. Latest read-only checks show Bathan has one
completed paid order in the last 30 days and `public.get_featured` returns Box
French Toast. Abo Sbela has no completed sales in that window and returns no
featured row. Paid orders in `pending` status do not count yet. The app-scoped
HomeCubit cached featured rows for five minutes and checkout did not refresh it
when navigating back to Main; non-demo payment success now forces a Home reload.
The focused payment-success widget suite passed. No production data was written.

## Customer account deletion (2026-12-21)

The Profile editor now prepares immediate account deletion after verified OTP:
the customer creates or reuses their own request, invokes the authenticated
`process-account-deletion` Edge Function, and signs out locally after success.
Local SQL extends the lease claim RPC for a request owner with recent Auth proof;
the existing admin processing path remains. The production project is missing
the local lease and recent-auth migrations, and still runs an older Edge
Function. Do not deploy the customer flow until recovery safeguards are
verified. No production writes were made. Tests and builds were not run.

## Customer Profile save failure (2026-12-21)

Read-only production checks confirm the sample account has a contact phone in
`identity.profiles.contact_phone`, but no verified Supabase Auth phone. Profile
update privileges and the owner update policy are present. `AccountDetailsCubit`
previously compared the form to only the verified Auth phone, so the saved
contact phone looked like a new identity phone and triggered SMS verification;
all errors were shown as “Profile update failed.” The local fix now compares
against the contact phone when there is no verified phone, and refuses a real
phone change with a specific message when phone OTP is disabled; the name is
saved separately and the old phone remains. Targeted Flutter analysis passed.
The full Customer suite later passed after updating the phone-disabled test to
verify the name saves separately while the old unverified phone stays
unchanged. The screenshot alone did not expose the provider's underlying error
code.

## Customer payment and address empty states (2026-12-21)

The Addresses page already matches the supplied empty-state reference with a
centered location message and bottom Enter Your Location action. Saved Cards now uses a
leading plus on Add New Card; if a card read fails with no retained cards, it
shows retry only instead of inviting a potentially duplicate card add. Existing
uncertain-card-save reconciliation remains intact. Flutter analysis passed on
both pages; no tests were run.

## Customer and Admin Toastification (2026-12-21)

Added `toastification 3.2.2` to both Flutter apps and placed each `MaterialApp`
inside `ToastificationWrapper`, so the shared toast APIs can be called without
a `BuildContext`. Migrated 275 notification call sites across 122 customer and
Admin source files, keeping actions such as cart Undo attached to the toast.
Success, info, warning, error, and action toasts close after 3, 4, 5, 6, and 6
seconds. Tests assert those durations and suppress timers only in widget-test
harnesses. Focused suites passed: 127 customer tests and 15 Admin tests.
Targeted analysis of both app roots, toast helpers, and toast tests reported no
issues. Analysis of every migrated call-site file also reported no issues.

## Customer payment success celebration (2026-12-21)

The Customer payment-success page now launches an in-page `flutter_confetti`
celebration after a real order is created, for online payment and payment on
delivery. It respects reduced-motion settings and stays scoped to the page.
The page clears a toast that arrived during navigation, and foreground order
status pushes are suppressed while it is visible so they do not cover the
celebration. Targeted Flutter analysis passed for the success page and push
banner manager. Widget tests and rendered visual QA were not run.

## Customer personal-bundle image cache (2026-12-21)

The `My Bundles` card already uses `DbImage` and the cached network renderer on
mobile. Its private Storage image URL is newly signed when bundle data reloads,
so the query token changes and the default URL-based cache identity misses.
`DbImage` now accepts an optional cache key, and personal bundle images use a
user-scoped key based on the immutable Storage path. This targets repeated
loads; the initial image fetch still needs network access. No before/after
device measurement or widget tests were run.

## Customer checkout stabilization continuation (2026-12-22)

The Checkout flow now guards customer identity changes across checkout reads,
coupon validation, quote creation, order placement, payment drafts, saved-card
operations and verification. Pickup-day/slot and delivery-zone responses use
latest-request ownership. A same-ID address move and changed delivery pricing
inputs invalidate an old quote. Coupon approval is committed before optional
line attribution; stale or failed attribution cannot revoke an approved
discount. Provisional cart totals remain visible as estimates, while a real
order is gated on the current server quote, synchronized cart revision and
confirmed pickup slot.

Network bounds now also live at repository boundaries: 15 seconds for coupon,
delivery-zone, pickup-schedule and payment-method reads; 20 seconds for order
RPCs and Moyasar operations (recovery subrequests are additionally bounded).
Saved-card tokenization and 3DS retain the provider's longer verification
window, with bounded individual requests and identity checks. The checkout,
payment and card regression batch passed 120/120, including delayed slot
responses, optional coupon breakdown failure, cart/address revision changes,
identity switches, payment verification and idempotent retries.

Fresh full Customer verification: `flutter test --no-pub --concurrency=1
--reporter compact test` passed **1,958**, skipped **44**, failed **0**; full
`flutter analyze --no-pub` reported no issues in 185.7 seconds. Android debug
runtime launched on `emulator-5554` with Supabase redirected to an unavailable
local endpoint. The offline UI showed its connection error and Retry action;
it did not hang. Cold debug startup skipped 245 frames on the emulator, which
is not a representative release performance measurement. One Android Release
APK build passed in 93.5 seconds at 82.6 MB; Gradle printed the existing future
Kotlin plugin compatibility warning for `flutter_image_compress_common`.

The route-capture harness refreshed its preview-only manifest: 40 routes were
captured in Arabic and English at phone and wide sizes; 11 matched existing
goldens and 29 differed. Ten routes needing arguments and three map/backend
routes remain outside that capture. The broad 54-route source/cache/permission
trace is still incomplete. Deno, Supabase CLI, psql and Docker are unavailable
in this environment, so provider Edge tests and a fresh SQL contract replay
were not run here. No Production data, schema or function was changed. Live
Moyasar, authenticated backend checkout, webhook recovery and representative
device performance remain unverified.

## Latest: subscription pickup notification delivery · 2026-12-25
Read [SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md](SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md). SUB-1 is completed; its in-app completion notification exists unread and system notifications are enabled. Push preference is off, so all recorded delivery attempts were skipped despite three registered devices. No production writes or resend; customer must enable Push in app Settings → Notifications (and allow the OS permission).

### Customer route after staff collection · 2026-12-25
The pickup page now pops to subscription details only after an observed open→completed status transition for its active ticket; details reload server entitlement/usage and confirm collection. Formatting completed. Flutter analyze stalled with no result and was interrupted; no test suite was run. Details in SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md.

## Latest: subscription pickup requests in Kitchen · 2026-12-25
Root cause and fix details in [SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md](SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md). Requests are in a separate table, not kitchen.tickets. A live Subscription pickups tab was added to Kitchen; branch-scoped kitchen managers can prepare/ready/complete, not cancel. Migration 20261225040000 is prepared, preserving one-time QR validation and deduction. Do not deploy before recovery safeguards are verified. Formatting and diff check completed; targeted Admin Flutter analysis passed; tests not run.

## Zurich migration checkpoint · 2026-12-27
- Approved rehearsal only; Seoul unchanged, Zurich cron 14/14 inactive, pg_net queue empty, trigger mode `origin`. Main archive committed. Snapshot row counts 323/324; the 4,329 historical cron runs are preserved with exact content in private `migration_archive` because the hosted run-ID sequence cannot safely be advanced. FK checks 529/529; Auth users/identities 2/2 exact; Vault 5 decrypted; Storage 18/18 bytes verified; pg_net history 78 exact; Realtime inert channel joined and hosted service created five rolling partitions.
- Application ACL correction: 13 archived schema ACLs, 1,292 object ACL entries, then 1,038 narrow revokes for 1,758 excess grants caused by destination default grants. Effective application ACL parity is 0 differences across 9,429 checks; default ACL parity is 312/312. Managed net grantor differences remain classified separately.
- Three public REST paths (products, categories, active_branches) passed 100 requests per project at concurrency four, zero errors; first response bytes equal. Zurich p50: 215/181/196 ms versus Seoul 501/496/499 ms. Isolated Zurich Customer Android debug APK and Admin Web build passed; active app configs unchanged.
- 17/27 custom Edge values matched source digests and were provisioned/read back in Zurich; 10 remain missing. All 23 source functions remain backed up but undeployed in Zurich because no verified remote inactive deployment method is established. Source Edge secret names/digests remain unchanged. Auth project settings still differ for Google OAuth, email hook and SMTP; destination outbound delivery remains inactive.
- Moyasar dashboard access confirmed: test environment, existing webhook references Seoul; no provider change. Independent off-machine backup custody and final app switch/cutover approval remain pending. Do not claim production readiness. Next: source data drift check, safe Edge staging/deployment, remaining credentials/Auth configuration, full app and integration verification, final synchronization after approval.

### Zurich continuation · 2026-12-27
- All 23 local Edge sources passed the official `bundleOnly=1` Management API preflight across the 18 initial successes and five corrected sibling-import retries; destination still has zero published functions and zero active cron jobs. This checks bundling only, not restored body parity or runtime behavior.
- Source snapshot versus a fresh repeatable-read count showed deltas in `auth.refresh_tokens`, `cron.job_run_details`, `payments.moyasar_worker_runs`, `public.rate_limit_counters`, and `realtime.subscription`. Final content synchronization remains required before switching.
- Operator approved destination-only replacement credentials and Supabase account token rotation; provider login/MFA is pending. A Supabase account token appeared once in a browser tool output and must be replaced; no token was committed. Ten Edge settings remain missing. Google OAuth credentials were attempted in Zurich with its provider disabled; the secret did not match on read-back and must not be enabled until resolved.
- Operator explicitly accepted the residual risk of no independent off-device backup. Keep the verified encrypted D: recovery set and Seoul intact; mark off-device custody as **accepted risk**, not a completed verification. Final application switch still needs explicit approval and all other parity/security/functionality gates.
- Two new Zurich-only email/SMS hook secrets were generated under operator approval, stored in AES-GCM escrow outside Git, provisioned with Edge digest read-back, and staged in Auth while both hooks remain disabled. The Auth API returns opaque values, so signed-hook runtime verification is still required. Edge settings are now 17 exact source matches + 2 destination-only staged + 8 missing. Local scan of 6,574 authorized files found no recoverable source Auth secret matching the archived Google/SMTP/hook digests. Moyasar test dashboard reveals only the secret key ID and offers Regenerate, which would affect the source account; no key was rotated.
- New Zurich-scoped Supabase token was saved by the operator and passed identity/region plus four Management API read checks; old exposed token still awaits operator revocation. Operator declines Infobip. Captured Auth config proves phone sign-in disabled in both projects (`external_phone_enabled=false`, SMS hook disabled), and Customer's phone OTP build flag defaults false; no authorized Taqnyat/4Jawaly credentials were found. Keep phone OTP inactive as in Seoul unless an approved existing alternative is provisioned and end-to-end tested. Email, push and in-app notification paths remain separate.
- Full read-only source content drift audit against the accepted snapshot completed over 328 archived COPY tables. Eleven tables differ, including same-count edits in `auth.users`, `engagement.notification_preferences`, and `payments.moyasar_worker_dispatch`; the other changed tables are `auth.mfa_amr_claims`, `auth.refresh_tokens`, `auth.sessions`, `cron.job_run_details`, `engagement.device_tokens`, `payments.moyasar_worker_runs`, `public.rate_limit_counters`, and `realtime.subscription`. One empty managed Realtime partition was retired by the service. pg_net runtime history also changed. Final synchronization must use content, not counts only.
- Generated a Zurich-only Moyasar webhook token under existing approval, AES-GCM escrowed outside Git and Edge digest verified. No Moyasar endpoint registered. Current Edge setting accounting: 17 exact source matches, three destination-only staged, five provider values unavailable for enabled payment/email/push paths (`MOYASAR_SECRET_KEY`, `BREVO_API_KEY`, `EMAIL_FROM`, `FIREBASE_SERVICE_ACCOUNT`) and optional Groq fallback (`GROQ_API_KEY`); Infobip's two values are intentionally unused while phone OTP remains disabled. Google OAuth remains enabled in Seoul and disabled in Zurich pending usable OAuth secret and redirect verification. No app switch approval.
- Full local Admin Flutter suite completed: `flutter test --no-pub --concurrency=1 --reporter compact test` passed 1,974 tests, skipped five, failed zero (9m51s). Existing Customer suite had 1,958 passed/44 skipped/zero failures, and isolated Zurich Customer APK/Admin Web builds passed earlier. These are local/build results; authenticated Zurich workflows and provider delivery are not yet proven. `provision_zurich_required_provider_values.mjs --check` reports four required operator values absent and Groq optional; no value was printed or destination write performed.

## Zurich rehearsal continuation · 2026-12-27

- Implemented `tools/supabase_migration/sync_changed_tables_atomic.mjs`. It
  reads source catalog metadata and all copied row values through a read-only
  Seoul Management SQL API token; one SELECT supplies a consistent content
  snapshot and casts values to text to avoid JS integer precision loss. One
  Zurich transaction reconciles durable changes and private history archives.
  A failed generated-column write rolled back; the corrected run skips
  generated columns after matching their expressions.
- The latest snapshot reconciled Auth users, device tokens, notification
  preferences, Moyasar worker dispatch/runs and rate limits with zero residual
  differences. It also brought the RLS-only cron archive to 4,592 rows and
  copied 78 pg_net responses to a new RLS-only archive. No historical request
  was replayed. MFA claims, refresh tokens, Auth sessions and Realtime
  subscriptions remain intentionally uncopied because they are project-bound
  runtime state; users authenticate in Zurich.
- The notification timestamp trigger was disabled only within the sync
  transaction, then read back enabled before commit. All 529 foreign keys are
  validated with zero violations; trigger mode is `origin`, Zurich cron jobs
  are inactive, live cron history is empty, and the pg_net queue is empty.
  Both archives have RLS and no application-role grants.
- Deployed all 23 Edge Functions from current Seoul source downloaded with
  `supabase functions download --use-api`, not the stale local function tree.
  Supported CLI downloads of Seoul and Zurich matched all 49 source files
  byte-for-byte; both projects list the same 23 slugs and JWT settings. All
  bundles passed preflight. Only OPTIONS probes ran; no payment, email, push,
  webhook, Auth hook or scheduled action was invoked. Cron and Auth outbound
  hooks were confirmed inactive before deployment.
- A read-only Brevo account check returned HTTP 200. Zurich now has the
  configured Brevo key and sender value, but Brevo has no matching active
  sender, so delivery was not tested. Firebase service-account credentials
  remain missing; the configured Moyasar key is unsafe/invalid and no payment
  call was made. Google OAuth client secret/redirect setup is still unverified;
  Groq remains optional and Infobip excluded.
- Both Flutter apps remain pointed at Seoul. No authenticated Zurich workflows
  or external delivery were tested. Independent backup custody remains the
  operator-accepted risk (not verified). Seoul and the encrypted D: recovery
  set remain intact. Final synchronization is still needed after the source
  write/worker freeze, followed by authenticated app and integration checks;
  no final switch or cutover approval was requested or performed.

### Provider continuation · 2026-12-27
- Rechecked Brevo read-only: API account and sender endpoints return HTTP 200,
  but the configured sender has zero matching/active/verified entries. No mail
  was sent. The currently open Brevo API-key page rendered a credential in a
  computer-use tool result; treat that key as disclosed and replace it before
  further use. Do not revoke it until its Seoul dependency is checked.
- Read Seoul and Zurich Auth config only. Google is enabled in Seoul and
  disabled in Zurich. Their configured Google client ID sets match each other
  and the Customer app's Web/iOS client IDs. Staged the existing Seoul OAuth
  secret in the private Zurich config with read-back; no Supabase setting was
  changed. Google Cloud still needs the Zurich Supabase callback
  `https://rvmrcmxktkfjaknohopv.supabase.co/auth/v1/callback` added to the Web
  client. Existing setup records only the Seoul callback. Google Cloud project
  selection returned an error, so console access/authorization remains
  unresolved.
- Customer OAuth requests `email` and `profile`; Android package is
  `com.example.new_coffee`, iOS bundle is `com.newcoffee.customer`. Customer
  Firebase is project `new-coffee-4d196`, with Android config; the repo lacks
  an iOS Firebase plist/options, and its Web Firebase options are placeholders.
  Admin has no Google Sign-In implementation. Firebase CLI/gcloud are absent;
  existing Firebase console tab did not expose project details. Do not claim
  iOS/Web FCM or Zurich service-account setup verified.
- Operator supplied a password in chat. It was not used or saved; treat it as
  disclosed and change it directly with its provider. Keep all new credentials
  out of chat and tool output.
- Existing Zurich vs Seoul read-only performance benchmarks and app builds
  were not repeated. The missing work is provider access/sender authorization,
  safe Auth/Firebase configuration, final sync, and authenticated workflows.

### Provider verification update · 2026-12-27
- The replacement Brevo REST key is configured in Zurich with transactional
  email scope. The source sender was verified in Brevo and matched to Seoul's
  Auth sender; Zurich `EMAIL_FROM` was corrected to that address. One test
  message was accepted by Brevo and found in the authorized Gmail inbox.
  Templates were not changed. The earlier disclosed REST key remains active
  pending dependency review; it was not revoked.
- The current Brevo SMTP credentials fail AUTH with `535` on both Seoul and
  Zurich; no SMTP message was sent. A REST API key cannot authenticate SMTP.
  Supabase Auth SMTP remains unverified until a distinct Zurich SMTP key is
  provisioned. The replacement REST key is not a substitute.
- The Zurich Moyasar sandbox key passed a read-only API request and is staged
  as `MOYASAR_SECRET_KEY`; the Zurich webhook token is staged. A Zurich test
  webhook was registered and its verification challenge passed while the Seoul
  endpoint remained. No payment/refund/capture was created. Seven DB payment
  methods and their enabled flags match Seoul. Apple Pay still has no domain
  and its certificate is pending upload; Samsung Pay setup is not verified.
- Moyasar/`send-email` Deno tests observed in this continuation: 95 passed,
  0 failed. This is local test evidence, not end-to-end payment evidence.
- The Firebase console for the existing project reports the project is absent
  or the active account lacks permission. Google Cloud is also not accessible
  to this session. No account/client/settings were changed. Zurich OAuth,
  Firebase credentials and authenticated sign-in remain unverified.
- Final source synchronization still requires an explicit source write/worker
  freeze; this turn did not freeze or write Seoul. No final app switch occurred.

### New Firebase project continuation · 2026-12-27
- Operator authorized a new Firebase/Google Cloud project under
  `ahmedshokry8001@gmail.com` and a Zurich-only SMTP key. The existing browser
  session still cannot list the old Firebase project; no project or OAuth
  resource was created. Google login/account authorization is required before
  Google Cloud can create the new project. No sign-in dialog was automated.
- App config check passed for the Customer Google sign-in setup. Customer
  Android package is `com.example.new_coffee`, iOS bundle is
  `com.newcoffee.customer`; Firebase token refresh is already implemented and
  registers a refreshed token only after a signed-in user is present. Targeted
  `flutter test test/push_notifications_test.dart` passed **14/14**. Admin has
  no Firebase/Google SDK references, so do not add Firebase there without a
  feature requirement. No Firebase project options were fabricated.
- Brevo page shows an active SMTP key, but its stored source configuration
  fails SMTP AUTH. A distinct Zurich key is still required. Operator approved
  creation; action-time confirmation is pending before clicking Generate.
- Current official Moyasar docs confirm sandbox calls do not reach banking
  networks; card data must be submitted from the client using the publishable
  key, not sent through a merchant backend. Apple Pay sandbox uses a real
  Wallet card on a physical iOS device, and the existing dashboard has no
  registered domain plus a pending certificate. No additional payment request
  was made this turn. Existing 95/95 local Edge tests remain the latest test
  evidence.
- No changes to Seoul, app URLs, Firebase project, Supabase Auth or payment
  credentials were made in this turn. New Firebase configuration, authenticated
  app workflows, source freeze/synchronization and app switch remain pending.
### Firebase and Auth SMTP continuation · 2026-12-27
- Created Firebase project **New Coffee Zurich** (`new-coffee-zurich`) under the requested Google account, Spark/no-cost plan. Firebase console now visibly lists Customer Android (`com.example.new_coffee`) and Customer iOS (`com.newcoffee.customer`) app registrations. The Admin app has no Firebase SDK feature to configure.
- Downloaded both Firebase client config files to `C:\Users\Ahmed\.supabase-migration-config` (outside Git). Parsed the JSON and plist without displaying keys: each names `new-coffee-zurich`; Android package is `com.example.new_coffee`, iOS bundle is `com.newcoffee.customer`. These configs are not copied into app source because doing so would switch push registration before final app approval. Firebase service-account credentials, FCM delivery, Web registration/VAPID, and Google OAuth clients/callbacks/Zurich Auth settings remain unfinished.
- Zurich Auth SMTP now uses the new Brevo SMTP credential. No-message SMTP TLS/AUTH passed; the Zurich Auth recovery-email request was accepted, and Brevo's read-only event report showed recent delivered events. No password was changed. Existing templates were not modified, and no Brevo credential was revoked.
- Zurich authenticated E2E smoke check remains blocked: four configured candidate fixture accounts do not exist in Zurich (sign-in returned HTTP 400). No business writes occurred. Customer FCM token-refresh test remains 14/14; this is local unit evidence only.
- Moyasar sandbox key and webhook remain configured from prior evidence; no payment/refund transaction has been made. Payment-method rows match the source; Apple Pay still needs domain/certificate and physical iOS Wallet verification. No application config switch occurred.
- Source freeze/differential synchronization and final app switch remain unapproved and were not performed. Seoul and D: encrypted recovery set are intact. Off-device custody remains the operator-accepted risk, not verified custody.
# Latest: Zurich Google OAuth setup and credential incident · 2026-12-27

- In Google Cloud project `new-coffee-zurich`, created the external OAuth
  branding configuration for **غيم وسحب**, with the owner as support/contact.
  The owner completed Google's user-data-policy acknowledgement. No OAuth
  clients or Supabase Google provider settings have been created or changed.
- Prepared the Google web client form with the Zurich Supabase callback.
  Android package/bundle IDs and debug/release signing fingerprints were
  inspected locally. Creating persistent web/Android/iOS OAuth clients is
  waiting for the separate action-time confirmation. Seoul and app configs are
  unchanged.
- A terminal tool result inadvertently included local E2E test credentials.
  The owner approved rotating the four unique test accounts only. No Seoul
  account was changed: an authorized, valid source Admin API credential was
  not found in the inspected project env files, so rotation cannot safely run
  yet. Do not use or repeat the exposed values. Once a valid source Admin
  credential is available, rotate only those four test users and verify each
  password update without printing values.
- Previously measured public REST probes remain the available performance
  evidence (Zurich p50 215/181/196 ms vs Seoul 501/496/499 ms for products,
  categories, and active_branches, 100 requests each); authenticated full-app
  performance/workflows remain unverified because Zurich test accounts are
  absent. No benchmark was repeated here.

### Customer catalog responsiveness · 2026-12-29
- Corrected the stale authorized project reference in root `AGENTS.md` to
  `rvmrcmxktkfjaknohopv` after the owner confirmed the Customer app target.
- Read-only public catalog probes against that target from Jeddah and Riyadh
  (20 requests per city) measured p50/p95 of 166/366 ms and 231/409 ms.
- On the Android 17 emulator, the Customer repository probe measured product
  reads at p50/p95 747/921 ms and categories at 172/239 ms (3 warmups, 20
  samples). These are repository timings on an emulator, not a representative
  release-device or full-screen benchmark.
- Home recommendations now render the persisted names/images while the live
  branch catalog refreshes. Cached cards show a pending price and keep
  navigation, favorites, and cart actions disabled until live pricing arrives.
  This removes the cold-refresh skeleton for returning customers; the product
  request latency itself remains open for optimization.
- No database migration or deployment was attempted. No test or analyzer was
  rerun after the UI change; Dart formatting reported no changes.

### Customer performance and Release delivery · 2026-12-29 continuation
- The Customer catalog now embeds ordered product image metadata and selected
  branch pricing in the product response. Missing embeds retain bounded read
  fallbacks. Identical concurrent product requests share one in-flight read.
  Anonymous reads skip `public.product_reviews`, which Zurich rejects for anon
  with HTTP 401; signed-in review reads remain batched and available.
- Comparable anonymous Android 17 emulator probe (`getProducts(limit: 20)`
  alongside categories, 3 warmups and 20 samples) changed from product
  p50/p95 **747/921 ms** to **251/343 ms**. A selected-branch probe measured
  product p50/p95 **200/443 ms** across 10 samples after 3 warmups. These are
  Debug emulator repository measurements; physical Release performance remains
  for the owner to check.
- Cached Home cards now allow navigation and independent favorite toggles;
  prices and cart actions stay pending until live data arrives. Product detail
  hero remains visible during validation; companion reads no longer delay the
  priced product. Home tab re-entry within the catalog cache TTL avoids a
  forced refresh, while explicit invalidation and resume still refresh.
- All direct Customer `MaterialPageRoute` uses now use the 180 ms shared route.
  All seven phone input hints resolve to Arabic `رقم الهاتف` or English
  `Phone number` through `S.phoneHint`.
- On a clean Android 17 emulator install, the system showed the location sheet,
  then the notification sheet. Granting the latter left
  `POST_NOTIFICATIONS` granted with `USER_SET`. The Android request now comes
  from the Activity even if Firebase startup has not completed.
- Final focused Customer tests: **68 passed**. Targeted Flutter analysis of
  22 Dart files: **no issues**. Release build with
  `.env.production.flutter.json` passed; local Release keystore was present.
  `apksigner verify` confirmed APK Signature Scheme v2. Deliverable:
  `.tmp/customer-speed-release-20261229/customer-zurich-release.apk`,
  85,961,372 bytes, SHA-256
  `FCA7B7D8A03113AC98AD1E9A816E7ADBF628F532A5D87605272563E1D71DB06C`.
- No migration or function deployment was performed. The existing
  `flutter_image_compress_common` KGP warning remains in the build output.

### Customer first-launch notification follow-up · 2026-12-29

- The owner saw the location sheet on a physical phone but no notification
  sheet; its Android version is unknown. An Android 17 clean-install replay of
  the first native sequence reproduced the omission when location was denied.
  Logcat reported overlapping permission requests from automatic branch
  location lookup and first-launch consent.
- Automatic branch lookup now checks existing location permission without
  opening a second sheet. After first-launch consent, an unselected branch is
  re-evaluated if location was granted. Android Activity owns the location →
  notification sequence and waits briefly for the first system sheet to close.
  A v2 local completion marker retries the corrected flow once on existing
  installations. Android 12 and earlier have no notification runtime sheet.
- Exact focused run: 28/28 permission/splash/release-readiness tests passed;
  targeted analysis of three changed Dart files reported no issues. Release
  build passed with `.env.production.flutter.json`. On a clean Android 17
  Release install, denying location opened the notification sheet; granting
  notifications yielded `POST_NOTIFICATIONS: granted=true, USER_SET`. Logcat
  contained zero overlapping-permission warnings in that run.
- Signed v2 Release APK: `.tmp/customer-notification-permission-fix-20261229/customer-zurich-release.apk`,
  85,961,372 bytes, SHA-256
  `9163966FFA26A36B0EE312862E2D5C73CE4BBB589844BB4A8D7E0E608B7A8B9C`.
  `apksigner verify` passed and the signer matches the previous Release APK.
  Physical-phone verification remains for the owner; the phone OS version is
  still unknown. No backend migration or deployment occurred.

### Customer language and theme switch responsiveness · 2026-12-29

- Source inspection found that a language change discarded the shared catalog
  cache after the preference write, even though product/category/banner models
  retain Arabic and English values. This could trigger fresh catalog requests
  across the mounted tab tree after switching languages.
- Removed the language-triggered cache clear and corrected cache lifecycle
  comments. Language persistence and the existing localization refresh remain
  intact. Theme persistence and color-role updates are unchanged.
- No device timing comparison or test run was made for this follow-up. The
  app's global locale/theme rebuild traversal remains a possible source of
  frame jank and needs profile-mode measurement on representative hardware.

### Subscription card and reservation empty state · 2026-12-29

- Subscription plan card image now uses `BoxFit.fill` so its full source frame
  occupies the existing image area without the prior `cover` crop.
- The empty My Reservations tab now uses the same centered `EmptyState` layout
  as Event requests. Removed the extra gradient overview card; reservations
  with entries continue to show their list and section heading.
- Formatted the two changed Dart files and checked their diff for whitespace.
  Tests and analyzer were not run for this follow-up.

### Help and privacy starter content · 2026-12-29

- Customer help and privacy pages previously depended on published FAQ/legal
  rows and showed empty/unavailable states when those tables returned no rows.
  Added bilingual starter FAQs and a privacy copy based on existing Customer
  app features; the repository uses published CMS content whenever present.
- Admin → Content already owns the bilingual FAQ and legal-document CRUD. Its
  create editor now starts with editable sample content for an FAQ and the
  `privacy` legal document, so a manager can publish or customize the customer
  fallback from the existing design-system CMS screen.
- No Supabase migration, production write, test, analyzer, or deployment was
  run for this change. The privacy text is general starter copy and should be
  reviewed/adjusted by the business before publication.

### Settings icon circles · 2026-12-29

- Removed grey fills from settings preference/shortcut icon circles. Added a
  thin primary-color outline and matching primary icon color to both sizes.
- Dart formatting and diff whitespace checks passed; no tests were run.

### Personal bundle editor bottom spacing · 2026-12-29

- The editor's `ListView` added 96 px of bottom padding even though Save has a
  separate `Scaffold.bottomNavigationBar` and does not cover the list. Removed
  that redundant reserve so the last item estimate sits closer to the footer.
- Formatting and diff whitespace check passed; no tests were run.

### Tablet-first Admin POS checkout · 2026-12-29

- Moved tender entry out of the product/cart workspace into a responsive
  checkout surface. Cash, card, and split payment still use the existing
  `PosCubit` checkout path. Cashier entry supports the on-screen/physical
  keypad, quick denominations, exact tender, remaining due, and change. A
  rejected checkout keeps the cart and tender available for correction; the
  receipt shows received/change and can be printed or shared.
- Tablet landscape retains the catalog and a floating cart/confirm bar. The
  standalone payment screen keeps its confirm action visible at 1024×768; a
  layout regression test guards that constraint. Updated RTL desktop/tablet
  golden screenshots are in `app/admin_app/test/goldens/pos_redesign/`.
- Ran all targeted POS and token audit tests (174 passed) and full
  `flutter analyze` (no issues, 95.3 s). `flutter build web --release` passed
  in 94.1 s. Delivery archive:
  `app/admin_app/build/admin_pos_release_web.zip` (20,416,523 bytes),
  SHA-256 `F05D87479DA4A4F822C5CEDD2B59D9CE38CFB03A403074B1EB9146375A481AAE`.
- No schema, production data, or backend deployment changes were made. The
  build is a static web release; no live browser session or payment integration
  was exercised.

## Customer orders, reviews, and coupons · 2026-12-29

- Customer order tracking now reads the order header's current database status
  alongside its status history, so a stale or missing final history event cannot
  leave a ready order at the first timeline step. The existing tracking Realtime
  refresh still reconciles the timeline immediately when status history changes.
- Customer order status tabs support horizontal swipes. A successfully submitted
  review hides its action on the current order card. Review text input explicitly
  uses a transparent, unfilled surface. Scoped coupon details moved from a long
  inline explanation to a small information button and dialog.
- Targeted Flutter analysis of the five affected Dart files passed with no
  issues. No tests or backend changes were run.

### Admin POS visual redesign, second iteration · 2026-12-29

- Reworked the cashier presentation as one workspace: a unified POS toolbar, compact collapsible navigation rail, responsive product grid, independently scrolling catalog/cart, and permanently available checkout actions. Portrait tablets use a full-width catalog with a fixed cart summary and a dedicated cart sheet.
- Rebuilt payment presentation for desktop and portrait tablets while keeping cash, card, mixed tender, validation, shift, tax, discount, and receipt operations on the existing POS state/business paths. The calculator is explicitly left-to-right, includes clear/backspace and cash shortcuts, and keeps all keys and confirmation in view at the tested sizes.
- Captured and reviewed workspace plus payment screenshots at 1920×1080, 1440×900, 1280×800, 1024×768, 800×1280, and 768×1024. The 1024×768 and 1280×800 cart unit prices remain fully visible; the final 768×1024 calculator row stays above confirmation.
- Verified 187 targeted Admin tests passed, `flutter analyze` reported no issues (91.4 s), and `flutter build web --release` succeeded (116.7 s). Delivery archives: `app/admin_app/build/admin_pos_second_iteration_release_web.zip` (20,419,047 bytes; SHA-256 `8CB1B3C2282FA60C4F0F17AE50DCA5ABC0BA1DA015E220534F82B9D33C200CED`) and `app/admin_app/build/admin_pos_second_iteration_screenshots.zip` (720,174 bytes; SHA-256 `7BB7A455E36E83FB353885D7CC15B22544FC8C6301466ADED2510E730D7272C5`).
- Screenshot fixtures contain placeholder product imagery and verify presentation, not live production content or physical-device interaction. No backend migration, production write, or deployment was performed.

- The Customer category product area also supports horizontal swipes between
  categories, while category-specific pages opened directly remain pinned.
  Targeted Flutter analysis of `category_body.dart` passed; no tests were run.

Customer Add Card preview follow-up (2026-12-29): replaced the 3D Y-axis
front/back rotation with a 220 ms fade and subtle vertical slide. The add-card
preview is slightly shorter (compact ratio 1.68, minimum 212 dp); CVV focus
still selects the back face, and reduced-motion behavior remains supported.
Targeted Flutter analysis of the three affected Dart files passed. No tests ran.

Customer text input underline removal (2026-12-29): added
`NoComposingUnderlineController`, whose rendering omits Flutter's composing
underline while retaining the IME composing range. Replaced Customer app text
controller construction sites and gave shared text-field widgets owned fallback
controllers, covering direct, search, form, and multiline inputs. Targeted
analysis of the 28 affected Dart files found only two style infos on the first
pass; these were fixed, and the controller itself now analyzes cleanly. A
physical-device IME check is still needed to observe Arabic and predictive input.

### Admin POS final visual follow-up · 2026-12-29

- Moved the POS label into the shared top app bar and made only the POS workspace full-bleed across the available content canvas. Other Admin page gutters remain unchanged.
- Increased the product image area by removing redundant add controls from enabled cards and letting the whole card handle add/configure. Disabled items retain their unavailable/sold-out badge.
- Tightened portrait checkout padding to remove its remaining 10 px scroll extent at 768×1024. The visual suite now asserts zero payment scroll extent at all six requested viewports.
- Final visual suite captured and reviewed all 12 RTL screenshots. The complete targeted suite passed (188); `flutter analyze` reported no issues (81.2 s); `flutter build web --release` succeeded (103.2 s).
- Final delivery archives: `app/admin_app/build/admin_pos_second_iteration_final_release_web.zip` (20,418,801 bytes; SHA-256 `5666E8C9DD635895FCF3EF70BAE8EA764793FFBB840C604E457128E9000C8A35`) and `app/admin_app/build/admin_pos_second_iteration_final_screenshots.zip` (700,154 bytes; SHA-256 `7515953D487FD06EFCC2D64828C49149E71F7536519803D38313AF775B0B9E73`). The screenshot ZIP contains 12 workspace/payment PNGs plus a README.
- Fixtures use placeholder imagery. No production backend or live service was changed or exercised.

Moyasar 3DS return follow-up (2026-12-29): the saved-card authentication route now
loads Moyasar's HTTPS transaction URL in the existing in-app 3DS WebView. Its
existing exact callback URL detector closes that view and calls authoritative
charge verification, which finishes the payment route on success. Lifecycle
resume verification is suppressed while this in-app challenge is active to
avoid popping the wrong route. Targeted analysis of `card_payment_page.dart`
passed; no tests, browser challenge, production deployment, or live payment ran.

Deployment request follow-up (2026-12-29): the callback function was deployed
to the explicit Zurich target as version 8; see the deployment evidence above.
This supersedes the earlier statement that no function deployment occurred.
The client-side deep-link handling is local and was verified with a synthetic
emulator launch, but no live Moyasar 3DS challenge was run. Production database
recovery remains unverified; no database deployment or migration was attempted.

### Admin POS gutter correction · 2026-12-29

- Clarified the POS canvas spacing: retain the same responsive side gutter used throughout Admin, but remove only the fixed 1600px max-width that left oversized centered margins on wide screens. The gutter is 36px at the 1920px viewport and about 20px at 800px.
- Re-captured all 12 workspace/payment screenshots. Visual review found the margins balanced at desktop and portrait sizes; title, larger images, cart, and payment controls remain visible. The six payment layouts have zero scroll extent.
- Re-ran the complete targeted Admin/POS/token suite: 188 passed. `flutter analyze` reported no issues (107.9 s). `flutter build web --release` succeeded (100.8 s).
- Latest artifacts: `app/admin_app/build/admin_pos_balanced_gutters_release_web.zip` (20,418,845 bytes; SHA-256 `42E716A414A4358BA8B35FE3312E69B50FF19BA342AAB0328A03F7078BA50D34`) and `app/admin_app/build/admin_pos_balanced_gutters_screenshots.zip` (666,224 bytes; SHA-256 `8D9356937E58B49A42F485C22267983885EF7E1FE13F04CF6B84131EF0FBC1E9`). The screenshot archive contains 12 final RTL PNGs and a README.

Owner confirmed `rvmrcmxktkfjaknohopv` as the intended Supabase production
project (2026-12-29). Read-only CLI project inventory in the available account
returned only linked `webzzasosevzymftgszn`; explicit migration-ledger read for
`rvmrc` could not connect because this network lacks IPv6. No deploy/write was
attempted. Production backup/recovery is still unverified, so the AGENTS.md
production gate remains closed. Local `deno check` and `deno fmt --check` passed
for `moyasar-token-callback/index.ts`.

Deployment retry after the owner confirmed the primary project (2026-12-29):
read-only `supabase functions list --remote=rvmrcmxktkfjaknohopv` and
`supabase backups list --remote=rvmrcmxktkfjaknohopv` both returned HTTP 403
(account lacks endpoint privileges). The migration-ledger read still cannot
connect over the available IPv4-only network. No production write/deploy was
attempted; backup/recovery remains unverified.

### Admin POS cashier clarity follow-up · 2026-12-29

- Discounted product cards keep the final price prominent, place the struck original price on the same line, and show the discount percentage. When a percentage is absent but the original price is higher, the card derives the percentage from those prices.
- Added visible breathing room between branch and shift controls. The table chooser now separates its search field from the title and labels its reload action as “Refresh tables” / “تحديث الطاولات”; it re-fetches live table availability. Cash received and remainder/change amounts now share prominent type sizes.
- Added table chooser layout coverage and a 900×800 RTL screenshot, plus tests for discount price alignment and payment metric labels. Final targeted suite: 191 passed. `flutter analyze` reported no issues (83.4 s). `flutter build web --release` succeeded (126.1 s).
- Final artifacts: `app/admin_app/build/admin_pos_cashier_clarity_release_web.zip` (20,418,803 bytes; SHA-256 `EC3B349C2440CD2C8962F37E7410B03BA803908B0A871488C5CC6859A57FB0DC`) and `app/admin_app/build/admin_pos_cashier_clarity_screenshots.zip` (673,016 bytes; SHA-256 `AB87BF03C6E7F06E4586F5963245FDF71327006F1FB3263332973FBEB3F6961E`). The screenshot archive contains 12 workspace/payment PNGs, one table picker PNG, and a README.

Customer subscription payment choice (2026-12-29): plan subscribe, renewal, and pending-payment entry points now load the active online methods and saved cards, show a dedicated amount-aware choice page, and only open the payment form after the customer selects a method or card. Saved-card rows expose brand, masked last four, expiry, and pass the selected vault id to the existing verified charge flow. Regular product checkout already uses its existing payment-method chooser. Scheduled product subscriptions create future orders without an upfront charge in the current RPC/model, so no payment choice was added to that form. Targeted subscription/payment flow tests passed 47/47; focused Flutter analysis reported no issues. No backend writes, deployment, or APK build were run.

Agent retrieval follow-up (2026-12-29): added four explicit English/Egyptian Arabic
paraphrase probes against reviewed stable coffee articles. They exposed missing
English aliases for cocoa coffee and cold extraction; the curated article terms
now cover those phrases. The focused probe passed. Analysis of the two affected
files reports only the pre-existing benchmark `print` info in
`assistant_local_first_test.dart`; after removing that fixture output, analysis
of the focused test and knowledge files found no issues. No broad or held-out
semantic quality claim is made from these four authored probes.

Customer memory retention follow-up (2026-12-29): local migration 317 adds
expiry to consented semantic memory (facts 365 days, preferences/opinions 180,
assumptions 60), refreshes expiry only when an active memory is restated,
excludes expired entries from owner-scoped recall, and adds service-role-only
cleanup. The disposable PGlite contract passed expiry, owner-isolation, and
cleanup-role assertions along with existing 315/316 contracts. This validates
the focused migration contract only; there is no full-schema replay or Zurich
deployment.

Customer memory freshness integration (2026-12-29): each personal/recommendation
model turn now refreshes the consented server memory after the fresh consent
check. That prevents a still-open chat from sending a previously loaded row
after another device deleted it or its server TTL elapsed. The focused
`assistant_memory_store_test.dart` suite passed 29/29; the disposable PGlite
runner passed all six migration/contract files including 317.

Admin private conversation recall (2026-12-29): migration 318 adds a bounded
similarity-ranked RPC over only the authenticated staff member's existing
saved turns and excludes the current conversation already in the request. The
shared agent injects up to four matching user/assistant pairs as explicitly
untrusted historical context, excluding the currently submitted conversation;
they are not written to approved operational learning or verified tool
context. The complete Edge Function suite passed 236/236, including a handler
test for the owner-scope and exclusion arguments, and the PGlite runner passed
the migration and owner/grant contract. This remains a minimal schema fixture,
not hosted verification.

### Admin hosted preview · 2026-12-29

- Built the current Admin Flutter app as a Web Release at the `/admin-preview/` base path (151.1 s on the isolated worktree). Added `.github/workflows/admin-preview-pages.yml` on branch `codex/admin-preview-pages`; pushes to that branch rebuild the Admin preview and preserve the current Pages site.
- GitHub Actions run `52578134662`: build and artifact upload succeeded. The deploy job was rejected by the `github-pages` environment protection rule because `codex/admin-preview-pages` is not an allowed deployment branch. `admin-preview/` returned HTTP 404 at verification time; the existing `/admin/` deployment was not changed.
- To publish, allow `codex/admin-preview-pages` in the `github-pages` environment's deployment branch policy, then rerun the workflow. No production Supabase operation occurred.

### Customer pickup time contrast · 2026-12-29

- Selected pickup-slot chips now paint the time label and checkmark white on the brand-green selected surface; unselected slots keep the existing text color. Formatting and focused analysis of `checkout_page_body.dart` passed. Widget tests were not run.

### Direct e-receipt after checkout · 2026-12-29

- Non-demo successful cash and verified online/card checkout now replace the checkout stack with the e-receipt directly, carrying the same payment-confirmation flag. The isolated demo-completion route remains on its dedicated success screen because it has no real order receipt.
- Added a persistent “Go to main page” action beneath the receipt; it refreshes HomeCubit and resets navigation to MainPage. Updated the receipt goldens and checkout route assertions.
- `flutter test test/checkout_payment_flow_test.dart test/animated_thermal_receipt_test.dart` passed **18/18**. Focused analysis of four changed Dart files reported no issues. No backend operations were run.

### Published Admin login diagnosis · 2026-12-29

- Read-only inspection of the public `/admin/main.dart.js` confirmed it contains the old Supabase project host `webzzasosevzymftgszn.supabase.co` and does not contain the authorized current host `rvmrcmxktkfjaknohopv.supabase.co`. `origin/refactor/code-audit` still has the old public config; the current local Admin source targets `rvmrcmxktkfjaknohopv`.
- This explains why the old Pages login can reject a staff account created in the current project. The generic “Unable to sign in” can also cover an unavailable staff profile, so the account cannot be validated from the browser screenshot alone. No credentials were submitted and no backend data was queried or changed.
- The matching current build was initially on `codex/admin-preview-pages`; its deployment was rejected because that branch was not allowed by the `github-pages` environment. The current app was later published at `/admin/` from the allowed `refactor/code-audit` branch; see “Published Admin project correction” below.

### Published Admin project correction · 2026-12-29

- Published the current Admin app at the existing `/admin/` path with its public Supabase client config targeting `rvmrcmxktkfjaknohopv`. Commits `fbf06074` (config) and `1f76f551` (checkout workaround) were pushed to `refactor/code-audit`; commit `3af58109` removed the broken `.tmp_flutter_sdk` gitlink that blocked Actions checkout. The physical local SDK folder was preserved.
- GitHub Actions run `52583913457` completed successfully: Customer/Admin dependencies, both Web builds, bundle/base-href verification, artifact upload, and GitHub Pages deployment all passed. Public `/admin/` returned HTTP 200. Its `main.dart.js` contains `rvmrcmxktkfjaknohopv.supabase.co` and no longer contains `webzzasosevzymftgszn.supabase.co`.
- No sign-in credentials were submitted and no Supabase data was accessed or changed. Verify login with an active staff account in the primary project when available.

### Zurich dump isolation probe · 2026-12-30

- Added a diagnostic-only `probe-schema` mode to the Zurich-pinned backup tool. It holds one PostgreSQL repeatable-read, read-only exported snapshot and streams a schema-only custom archive directly into `pg_restore --list`; it writes no database archive or dump contents.
- Against the validated Zurich identity, `supabase_migrations` and `auth` schema-only archives completed and passed `pg_restore --list` (about 22 seconds each). The `public` schema probe exceeded its 60-second diagnostic limit. These checks show the pooler and archive pipeline can work for bounded schemas, but do not identify the slow public object or qualify a complete database backup.
- No full DB backup, restore rehearsal, provider call, migration, or deployment is claimed. Recovery remains unverified; keep production read-only.
- A second public diagnostic captured only sanitized progress classification: the last `pg_dump --verbose` phase was `subscriptions`. Repeating with `--no-subscriptions` still timed out at that same phase, so this option did not isolate or resolve the stall. No SQL, object names, or dump bytes were written to disk or emitted. Further probing needs a supported new observation path rather than another broad retry.

### Zurich lock and worker-boundary follow-up · 2026-12-30

- Read-only export diagnosis sampled `pg_stat_activity` and `pg_locks` during the public-schema timeout. Across six samples there were no active SQL backends, lock waits, blockers, or ungranted locks; two sessions were idle in transaction waiting on clients at the last sample. `pg_dump --verbose` stopped at its subscriptions catalog phase. The observation does not prove whether pg_dump is processing a large client-side result or stalled in the local stream, but it rules out a PostgreSQL lock wait during the sampled interval. SQL text and session application names were not available to the mapped pooler role, so object-level attribution remains unresolved.
- Added `admin_ai_agent_task_delegated_authorization` as a local-only migration. Staff grant a short-lived read-only scope to an owned saved run; direct table reads are revoked. A service worker can claim only expired, delegated, non-write runs, receives a fresh ephemeral lease token, and stores only its hash. Per-step authorization checks current staff status, permission, branch, cancellation, task/delegation expiry, and lease generation. No user JWT is stored or synthesized.
- Added a static `get_order_metrics` adapter that calls a purpose-built aggregate SQL RPC; the RPC repeats authorization in the same transaction as its business read. The worker checks the database authority before every step and fails closed for writes, out-of-scope branches, stale grants, or missing adapters.
- Added a POST-only `admin-ai-agent-worker` Edge endpoint with a dedicated 64-hex scheduler secret and fixed RPC registry. Claims include saved step metadata but no request text; the ephemeral lease token is not persisted, only its hash. Focused verification passed 8/8 Deno tests, `deno check`, and all 14 disposable PGlite migration/contracts.
- The endpoint has no configured dispatch secret or cron schedule, so no durable background execution has occurred. Zurich migration/deployment remains blocked by unverified database recovery; no live worker or business workflow is claimed.

### Customer push consent follow-up · 2026-12-30

- Root cause: the OS permission and the account-level `push_enabled` switch were separate. First-launch reconciliation waited for FCM token registration before saving account consent, and iOS can report the APNs token unavailable immediately after permission is granted. Separately, `updated_at` also changes when email/category preferences change, so it cannot reliably distinguish an explicit push opt-out.
- Local fix: save an authorized customer's account choice before attempting token registration; register only once the iOS APNs token/FCM token is ready, while the existing FCM token-refresh listener retries registration later. The explicit push-setting action also persists consent independently of token readiness. Added `push_choice_set` schema/RPC migration so automatic adoption respects a recorded in-app off choice.
- Focused existing notification suites passed 30/30 after the client changes. No analyzer result is claimed; prior analyzer attempts did not finish. No Android/iOS physical-device delivery run was performed.
- Production migration was not applied. The CLI could only list `webzzasosevzymftgszn`, not authorized project `rvmrcmxktkfjaknohopv`; production backup inventory returned 403, and migration-ledger inspection failed because this workstation has no IPv6 route to the direct database endpoint. Exact target identity and ledger therefore remain unverified. This is an access/network preflight blocker, not a request for additional consent.
- Android manifest/runtime permission and iOS push entitlement/config are present locally. This does not verify Firebase APNs key configuration, production signing entitlements, or end-to-end delivery on real devices.

### Customer push production RPC correction · 2026-12-30

- Supabase CLI read-only migration listing succeeded against the exact authorized project with the existing database password. The normal full-repository `db push --dry-run` was stopped because hundreds of legacy remote migration versions are absent or named differently locally; no unrelated migration was pushed.
- Read-only production inspection found `push_choice_set` already present and the intended six-argument preference function already installed, but also found a seven-argument function with defaults on all seven parameters. A no-session REST probe returned `PGRST203`, proving the app's settings write could not select a function.
- Reconciled already-present migration `20261230065100` using the supported Supabase `migration repair` command after verifying its column, backfill state, and function definitions against production.
- Applied `20261230175000_notification_rpc_overload_resolution` in a bounded transaction. It recreates the seven-argument function with all arguments required, preserves authenticated/service-role execution, denies anon, and notifies PostgREST. The exact prior function is in `supabase/rollback/20261230175000_notification_rpc_overload_resolution.sql`.
- Supabase migration repair recorded `20261230175000`. A follow-up REST probe returned 401 permission denied for the intentionally unauthenticated call instead of `PGRST203`, so overload resolution is fixed without changing a user's preference.
- The signed-in settings write and a real push receipt remain unverified. Supabase dashboard shows deployed `send-push` and a configured `FIREBASE_SERVICE_ACCOUNT` secret (value never opened). Production has 12 Android token rows and no iOS token rows; 594 push attempts in the last 30 days were skipped (500 `push_disabled`, 94 `marketing_consent_required`) and zero successful deliveries were recorded. No notification was sent to an existing customer.
- The available Android emulator is not a signed-in test device. iOS/APNs configuration cannot be verified from this Windows host, and the production account has no iOS registration. Physical Android and iPhone end-to-end verification remains open.
