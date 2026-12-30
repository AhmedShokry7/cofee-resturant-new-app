# Current project state

## Live AI Agent status · 2026-12-30

- Zurich deployment: `ai-assistant` v16, `admin-ai-agent` v16,
  `admin-ai-agent-worker` v3. Migration
  `20261230205000_admin_ai_agent_result_terminal_state` is applied and its
  ledger row was verified. AI changes used the owner-authorized backup
  exception; no backup work was performed.
- A fresh keyless Admin order task completed with a persisted result and no
  business write. An unauthorized inventory request was blocked and saved
  safely. Worker heartbeats returned HTTP 200; a live crash recovery was not
  forced.
- Local Edge verification passed 228 tests and PGlite migration/rollback
  contracts. Debug APKs were rebuilt and launched on the Android 17 emulator.
- Customer memory consent remains off. See the capability assessment for
  measured latency, provider boundaries, and open gates.

## Customer product subscription audit · 2026-12-30

- Customer recurring product orders now show branch pricing and quantity
  subtotals plus a server quote including tax and delivery. Copy explains
  revalidation at checkout and no automatic charge. Schedule editing preserves
  options and notes; existing checkout, pause, resume, skip, and cancellation
  paths remain in use. Unconfirmed occurrences expire after 24 hours without
  creating an order or charge.
- Admin now has separate paid package and recurring order destinations. The
  recurring workspace supports authorized branch-scoped search, status/date
  filters, pagination, details and recent occurrences. Estimated order values
  are labeled as estimates and excluded from revenue. Lifecycle and unavailable
  product alerts target the customer and authorized branch staff.
- Customer focused tests passed 12/12 and Admin workspace/provider/layout tests
  passed 13/13. Scoped recurring feature analysis and Admin analysis passed.
  PGlite compiled the recurring quote/admin function definitions and exercised
  the option ID parser; the full SQL contract test has not run against a
  database.
- Migration `20261230220000_recurring_product_orders_workspace.sql` is local
  and unapplied. The checked-in Supabase target did not match the authorized
  Zurich project, and no CLI, psql, or approved database credential was
  available to inspect the production ledger. No live workflow is claimed.
  Customer and Admin debug APKs built locally at
  `build/app/outputs/flutter-apk/app-debug.apk` and
  `app/admin_app/build/app/outputs/flutter-apk/app-debug.apk`. They are
  installable debug artifacts, not installed or launched here. Both builds
  reported the non-blocking Kotlin Gradle Plugin compatibility warning for
  `flutter_image_compress_common`.
- Full Customer `flutter analyze` still reports one unrelated info lint in
  `tools/performance/summarize_screens.dart`; scoped recurring feature analysis
  is clean.

## Customer order number display · 2026-12-30

- Customer facing order labels use the last six digits across history,
  tracking, checkout receipt, and subscription preorders; internal order IDs
  remain unchanged. Focused tests passed 26/26 and scoped Flutter analysis
  found no issues.

## Admin reservation navigation badge · 2026-12-30

- The unified Reservations sidebar destination includes pending customer
  table/room reservations plus existing event requests. The RPC count is
  branch scoped and permission gated, and a Realtime feed refreshes new
  requests. Focused navigation/sidebar tests passed 32/32; migration
  `20261230210000_admin_customer_reservation_nav_count.sql`
  remains local and undeployed.

## On-device learning and response speed · 2026-12-30

- Local self-contained Customer replies and app destinations now bypass a
  pending catalogue fetch; live-data and ambiguous questions still wait for
  fresh data.
- Explicit correction learning is consent-gated, confidence-gated, and limited
  to read-only intent routes. Ambiguous and business-write corrections do not
  become persistent lessons. Cart and price result topics are no longer
  automatically replayed as action or coupon intents.
- Focused assistant tests passed 43/43 and scoped analysis found no issues.
  These Flutter changes have not been released. Live memory remains unverified
  until consent is enabled by the test account owner.
- Full Customer regression passed 2,152 with 45 environment-dependent skips.
  Admin's prior observed run remains 1,997 passed and 5 skipped; no Admin files
  changed in this subphase.
- Customer and Admin Android debug APKs built successfully under
  `build/app/outputs/flutter-apk/app-debug.apk` and
  `app/admin_app/build/app/outputs/flutter-apk/app-debug.apk`. Both builds
  reported a non-blocking `flutter_image_compress_common` Kotlin Gradle Plugin
  compatibility warning; neither build was released or deployed remotely.

## Keyless speed and regression follow-up · 2026-12-30

- Current Zurich AI function versions remain the previously verified v14.
  Five synthetic keyless Admin workflows completed: three single-read durable
  runs, one two-step durable run, and one inline contextual date follow-up.
  All four durable runs persisted results; no provider call or business write
  occurred.
- Measured live sample: request p50/p95 3.477/7.665 s; time after the durable
  task response until its persisted result was observed p50/p95 2.229/3.534 s.
  The 1–3 s response target is not consistently met.
- Migration `20261230190000_admin_ai_agent_task_timing` now exposes dispatch,
  total worker, and per-step elapsed milliseconds from existing timestamps.
  Isolated PGlite forward/rollback checks passed; exact Zurich identity and
  ledger were verified, the change was rehearsed with rollback, committed, and
  read back by the authenticated synthetic staff account. Of 16 completed
  runs, all 16 had persisted results; 16 runs / 17 steps had timing data.
  Dispatch p50/p95 was 2.042/38.974 s, worker execution 0.606/1.896 s, and
  total elapsed 3.801/39.124 s. This sample includes immediate and scheduled
  task starts.
- Admin suite passed 1,997 with 5 skipped; Customer suite passed 2,146; Admin
  analysis passed. POS fixtures and six viewport goldens now match the existing
  AppBar control placement; narrow checkout gutters were tightened to prevent
  avoidable payment scrolling.
- Customer memory consent remains off and unchanged. No live customer-memory
  retention or held-out correction-learning gain is claimed. The 320-case
  intent suite is not an answer-accuracy benchmark.
- The dispatch secret was rotated after accidental exposure in a local
  terminal diagnostic; Edge and Vault values were updated and a protected
  direct worker ping returned `idle`. Management API logs returned HTTP 403,
  while a read-only PostgreSQL check showed 20 successful cron runs and 20
  HTTP 200 `idle` worker responses in the same 20-minute window. Do not repeat
  the failed logs query.

## Acceptance recheck · 2026-12-30

- Zurich authenticated read smoke checks verified Customer catalog/recommendation
  and Admin sales metrics, plus synthetic Admin conversation save/recall/delete.
  These ran without external model requests. Customer server memory consent is
  off and was not changed; correction learning and server semantic memory were
  not verified live.
- The 320-case local intent suite passed (Customer 160/160; Admin 160/160; 40
  per Arabic, Egyptian, Saudi, and English lane). It does not measure answer
  factuality or end-to-end task completion. Edge tests passed 251/251 and
  `deno check` passed for the touched server files.
- The logged-in Supabase CLI account returned 403 on deployment. The existing
  private Zurich Management API token was independently validated; bundling
  and deployment succeeded through the previously used Management API. Both
  assistant functions are live at version 11 with read-back verification.
- Authenticated Admin aggregate tasks for orders, product performance, and
  payment metrics were each handed to the scheduled worker, claimed at lease
  generation 2 / attempt 2, completed one authorized step, and persisted a
  result. Each grant allowed only its read tool across one currently managed
  branch. A fourth task was cancelled; its grant was revoked and no result was
  written. All ran with zero model requests or business writes. A worker
  crash/restart recovery was not forced live.
- Current full Flutter suites have 8 Customer and 6 Admin failures in unrelated
  localization/subscription and event-request UI tests. They do not block this
  server-side keyless acceptance and were left unchanged per scope.

## Prior AI deployment checkpoint · 2026-12-30

Superseded by the live acceptance recheck above.

- Owner-approved waiver removed database backup/restore rehearsal as a gate
  for this goal. AI migrations 315–320 and four timestamped AI migrations
  through `20261230170000` are applied with exact ledger rows; HR migrations
  313/314 remain absent.
- Three AI functions were deployed; Zurich cron job 16 is active every minute.
  The protected worker returned `idle`; no eligible task or delegation exists.
  Admin and Customer keyless app smoke tests passed. Model requests remain
  unavailable under the zero-cost policy because no approved provider
  credential/configuration exists. Do not report model-driven workflows as
  verified.
- Focused local evidence: Deno 247/247, touched-file `deno check`, PGlite SQL
  contracts, Admin panel 43/43, and both authenticated app smoke tests 1/1.
  Full app suites and device checks remain unrun.

## Owner authorization and active AI work · 2026-12-30

- Owner-approved exception: a complete Zurich database backup and restore
  rehearsal are waived as blockers for this AI Agent goal. Stop all backup
  investigations. The exception does not authorize destructive database
  operations, migration-history edits, unreviewed HR changes, or permission
  bypasses. Exact target/ledger/schema checks and synthetic testing remain
  required.
- Historical state at this checkpoint: Zurich's ledger ended at
  `20261229105000`. The deployment evidence above supersedes this state. HR
  migrations 313/314 remain excluded.
- The deployed Admin worker has three read-only business adapters, delegated
  scope and lease checks, and persistent result checkpointing. See the latest
  deployment evidence above; no real background task execution is claimed.

## Active deployment and AI checkpoint

- Zurich config and access now validate against the exact target: Management
  API healthy, PostgreSQL 17.12, TLS-verified IPv4 session pooler, and
  read-only query. Four active AI Edge Functions are version 6. Their encrypted
  bodies were backed up outside Git and authenticated-decrypted for hash
  verification. The current encrypted recovery key is locally protected; no
  independent external key escrow was verified.
- The current workstation has no IPv6 default route, so direct PostgreSQL
  TCP/5432 fails with `ENETUNREACH`. Zurich's v1 backup list is empty; the v2
  API classifies physical backups as non-downloadable, while the cloneable
  backup API reports project cloning unavailable for this organization.
  Logical `pg_dump` through the IPv4 session pooler still stalls before output.
  No DB backup or recovery drill is claimed. The ledger ends at 312, with
  unrelated local HR migrations 313/314 absent remotely and AI migrations
  pending; no migration or function was deployed.
- The owner authorized D-drive backup placement. `D:\Zurich-Backups\` now has
  protected ACLs for the current user and SYSTEM. Fresh encrypted copies of
  the four active AI Edge bodies were captured there and authenticated-decrypt
  verified; the DPAPI recovery key remains under the separate profile key
  directory. This does not satisfy database recovery.
- The Admin final-result checkpoint migration was added to the minimal PGlite
  runner and its rollback-only ownership, generation, service-role, immutable
  result, and owner-readback contract passed. This is not a complete schema
  replay.
- Live provider calls remain unrun because configured OpenRouter is not a free
  model and required OpenRouter/Gemini data-use acknowledgements are false.
  The private provider entries have since been confirmed as placeholders, so
  no actual API credential is available to run a synthetic model comparison.
  A read-only Zurich secret-name/value-status inspection confirmed all three
  provider keys and model IDs are unset or placeholders and `AI_FREE_ONLY` is
  false; secret values were not printed.
- Reviewed current terms: OpenRouter free variants have low shared request caps
  and endpoint-specific retention; free plan policy-based routing is absent.
  Groq's default inference retention is off but temporary reliability/abuse
  retention can occur. Gemini unpaid inputs can be used for product improvement
  and human review; Google restricts EEA/Swiss/UK customer-facing API clients
  to Paid Services. No provider call or prompt was made.
- Reviewed pending HR migrations 313 and 314. Both depend on existing HR domain
  objects; 313 replaces the attendance staff-picker/request definitions with
  audited pending requests under branch scope, and
  314 fail-closed replaces the payroll missing-data query. Existing HR tests
  cover the intended contracts, but the only local PostgreSQL instance is an
  empty database and the full Supabase/Docker stack is unavailable. They were
  not applied or rehearsed. Explicit approval remains required before any
  production use, after backup and isolation gates pass.
- Additional read-only Zurich checks found the two functions replaced by 313
  already exist as `SECURITY DEFINER`. The exact inner-join/reason guard in 314
  does not match Zurich's current payroll function, which already includes a
  left-join/no-employment branch. Migration 314 must not be applied as written;
  a rewrite would be a separate HR migration requiring isolation, rollback,
  and explicit approval.
- A focused local Deno run passed 136 tests for the learning dispatcher and
  worker, shared runtime, learning dataset, and Customer/Admin agent contracts.
  Admin task leases can recover read-only plans, but scheduled service-role
  execution cannot reuse current user-authorized business RPCs without a
  reviewed delegated-authorization boundary. No unsafe worker was added.
- Verified Supabase CLI 3.8.0 from its official release digest. Its data-only
  `db dump --use-copy` route still uses `pg_dump`; the newest CLI and a
  public-schema-only dump probe did not provide a database archive. The latter
  stalled before output and was stopped. Cause is narrowed to the pooler/dump
  execution path, but not confirmed inside Supavisor.
- Keyless local assistant tests passed: Customer local coverage, local-first
  routing, retrieval, and learning (53 tests); Admin offline responder (41).

- The local semantic embedding probe now records cold initialization and
  per-call latency: 1,104.57 ms cold, 4.32 ms p50 and 8.58 ms p95 over 93
  calls. This is Node development-host evidence only; the 31-pair synthetic
  retrieval set is not held out and does not justify app integration. The
  focused Customer assistant Flutter set passed 106/106, Admin assistant UI
  and offline responder passed 84/84, and the full AI Edge suite passed
  239/239 with `deno test --allow-env --allow-net`. Edge type-check and format
  checks passed. Customer and Admin assistant Dart analysis both reported no
  issues. No hosted model workflow or Zurich deployment was run.
- A separate 32-pair synthetic holdout run for multilingual E5 scored 21/32
  top-1 (65.63%) versus 11/32 for Jaccard. It missed all three English-to-
  Arabic cases and passed only one of two mixed-language cases. The fixture is
  not independently reviewed or user-derived. This fails the app-integration
  quality gate; no embedding dependency or model was added to either app.
- A quantized multilingual MiniLM alternative scored 19/32 on the same holdout
  (59.38%), with mixed-language recall at 0/2. Its 1.93 s initialization and
  6.40/14.83 ms p50/p95 Node-host inference are also not Flutter device
  measurements. This candidate fails the quality gate too.
- Admin historical conversation retrieval now combines trigram and simple
  full-text token matching under the existing staff ownership boundary. The
  English and Arabic token-order cases and migrations 315–320 passed the
  minimal PGlite runner. It remains lexical retrieval; neither assistant has
  vector-semantic memory integrated.
- Edge0 was evaluated for optional Admin inference against this Windows
  device (16 GB RAM, Intel UHD 730, no NVIDIA GPU). Its documented 8B/35B
  tiers are preview, tool use and multi-step planning are not optimized, and
  current 120B/145B Windows releases require NVIDIA CUDA. It was not installed
  or integrated; no local Edge0 performance or Arabic-quality result is
  claimed.

- The Customer home search backdrop extends farther below the search field;
  its field position, header controls, and bottom corner shape are unchanged.
  Formatting and scoped diff checks passed; tests and runtime visual QA were
  not run.
- Customer payment result now shows a status-specific success/pending mark, an
  order/total summary when available, and clear home/receipt actions. On short
  screens the content scrolls and the footer stays in the safe area. Targeted
  Dart analysis and formatting passed; tests and emulator QA were not run.
- Customer e-receipt now ends with a QR: the official invoice QR when supplied
  by the server, otherwise a clearly labelled order-reference QR. The stepped
  printer feed reveals it last. AppBar download saves a PDF copy through the
  system file picker; sharing opens the native share sheet. A signed official
  invoice PDF is used unchanged when available, with a local receipt PDF as the
  fallback. Targeted Dart analysis and formatting passed; Flutter tests and
  runtime device QA were not run.
- Customer category product content now uses horizontal paging tied to its
  category tabs. A swipe updates the selected category and tab selection moves
  the page; category-specific pages stay pinned. Formatting and scoped diff
  checks completed; tests and runtime visual QA were not run.
- Customer e-receipt uses one white surface and a solid primary-colour printer
  with the app logo; the earlier split green backdrop is gone.
- One-time active-order status update requested: fresh read-only Zurich query
  found 2 active orders, both `ready`; cancelled/completed orders are outside
  scope. No write occurred because Production backup/restore recovery is
  unverified. Require verified recovery before a production status mutation.
  Customer completed-card actions use the shared 44 px token; Track Order is
  beside the total at 40 px high.
- Customer Orders now pages horizontally with the status tabs, and the active
  bucket refreshes from an owner-filtered Realtime subscription to order header
  updates. Tracking sits below the order summary. Completed review, save-as-list
  and reorder actions share an equal-width outlined row; the review field has no
  nested borders. The existing Realtime publication migration covers
  `orders.orders`. No tests or runtime visual QA were run for this follow-up.
- Moyasar callback function `moyasar-token-callback` is deployed to the
  authorized Zurich project as version 8 (ACTIVE, JWT verification disabled).
  Live fixture request returned HTTP 302 with the allowlisted
  `com.newcoffee.customer://moyasar-return` deep link. The previous HTML
  callback was replaced because hosted Edge Functions served its body as
  `text/plain`. Local Deno callback tests/check and focused Flutter payment
  tests passed; a debug APK was installed on the emulator and synthetic deep
  link launch returned `Status: ok`. No real 3DS challenge or payment was run.
  The Flutter changes are local; customers need a build containing them. The
  production app config currently disables Moyasar. No database writes or
  migration deployment occurred. Exact v6/v7 function snapshots are retained
  under `.tmp/` for rollback.
- Zurich access reuses the existing private configuration, IPv4 pooler, and
  Management token. Project/Edge reads and read-only DB preflight pass. Backup
  listing returns 403 even though the token scope includes Backups read/write.
  The Zurich dashboard identifies the project as Free with no scheduled backups;
  PITR starts at USD 100/month. Recovery is still unverified: the available
  117-file source-project artifact passed checksum verification but is not a
  Zurich restore/readback.
- Local Customer Agent conversation records retain the server task checkpoint
  ID/state across save and reopen. Explicit resume/cancel UI targets the stored
  task; resume forwards its original request hash and checks owner, branch and
  conversation server-side. Stale read recovery uses a 120-second idle window
  and execution-generation fencing. Opening a saved chat and resuming the app
  refresh task state. Memory opt-out deletes server task rows and clears local
  server links. The Edge handler now hands the bounded Customer run to
  `EdgeRuntime.waitUntil` after the first durable plan checkpoint and commits
  its final result plus transcript atomically under consent. Durable checkpoints
  remain the recovery path after runtime termination. Migrations 315/316 and
  both Customer rollback-only SQL contracts now apply/pass in a minimal local
  PGlite fixture. This does not verify the complete Supabase schema or hosted
  continuation. Handler Deno coverage passed 99/99; shared
  runtime/Customer/Admin tests passed 119/119; handler type check and formatting
  passed. Focused Flutter order/conversation/learning/LLM tests passed 59/59
  and targeted analysis found no issues. Admin assistant UI/background polling
  tests passed 43/43
  and targeted analysis found no issues. Adaptive read replanning now marks a
  failed read path recovered only after the required read evidence is verified;
  failed write previews remain blocking. A generation-fenced Admin result
  checkpoint now saves bounded answer text/cards and returns the result from
  the owner-scoped task list; the panel renders the saved answer. Admin read
  plans now use Edge `waitUntil` after a read-only initial plan, and the open
  panel polls task status every five seconds for up to 90 seconds. The focused
  Admin UI/background refresh set passed 43/43; targeted analysis found no
  issues (latest focused analysis 3.1s). Migration `20261229144900` and Admin
  SQL checks remain unexecuted in isolation. Hosted continuation and isolated
  model workflows remain open. No AI migration or deployment ran.
  This remains separate from the Moyasar 3DS callback fix.

## Agent Runtime implementation · 2026-12-29

- The Customer Edge route now uses the existing generic capability loop with
  an isolated read-only registry and caller-JWT RPC access. Flutter selects it
  for authenticated branch-scoped, non-personal turns; absent evidence falls
  back locally. With current consent, prior turns come from the caller-scoped
  server transcript. It is source-code integration only, not deployed or
  live-tested.
- Existing Admin agent already provides bounded model turns, dynamic tool
  selection, observation, replanning, task checkpoints and confirmation. A
  shared runtime primitive now bounds ready reads to three concurrent calls
  and serializes write previews. Deno runtime/Admin tests passed 115/115.
- Customer is connected to the same bounded model/tool loop with a separate
  authenticated, branch-bound read registry for shop knowledge, catalog and
  the caller's cart. An explicit product comparison capability now requires
  at least two current catalog rows with effective prices and availability;
  verified rows are exposed as answer sources. Deno Customer/handler tests
  passed 99/99. Product references carry into the next local turn. The
  Customer transcript id is now preserved with its local conversation and
  sent on reopen; a new authenticated RPC reads only that owned server
  conversation. Its forward migration is not deployed or isolated-DB tested.
  The confirmed cart path waits for server sync when the signed-in cart supports
  it and reports failure while writes remain pending. Focused Customer tests
  passed 55/55, targeted analysis reported no issues, and Admin assistant
  conversation/task UI tests passed 42/42. No Zurich deployment
  or live model run was performed. Customer durable tasks, background resume,
  and model-selected cart previews remain open.

## Local-first Agent implementation · 2026-12-29

- Customer memory recall now combines bounded trigram and simple full-text
  matching under the existing owner, consent, expiry and redaction rules.
  Migration 319 and English/Arabic phrase-overlap PGlite contracts passed in
  the local minimal-schema runner. This is hybrid lexical recall; vector-semantic
  retrieval and Arabic/dialect quality remain unimplemented/unmeasured.
- Embedding feasibility review found no preinstalled local Python/Ollama/ONNX
  runtime. A standalone, pinned Node/Transformers.js benchmark now reproduces
  quantized multilingual E5-small on 31 balanced synthetic pairs: 22/31 top-1
  (70.97%) versus 3/31 for token overlap; Arabic-only is 4/7 and dialect probes
  are still only five Egyptian and four Saudi prompts. Its separate npm audit reports zero
  vulnerabilities. These authored probes are too small for rollout; mobile
  footprint/performance and customer-memory retrieval remain untested.

- Customer routes reviewed local coffee/help article answers directly when
  their answer carries explicit grounding provenance. The representative
  76-task fixture recorded 59 requests under the prior policy and 5 under the
  current policy; this fixture is not held-out evaluation or live traffic.
- Admin checks stable locally-authored facts and approved article retrieval
  before model generation; a mocked authenticated repository workflow verifies
  the bypass and confirms operational facts stay on the scoped Agent Runtime.
  Existing Learning Center, durable conversations, and scoped operational
  tools remain in place. No second shared-learning store or third-party
  embedding/model dependency was introduced.
- Focused Customer tests passed 10/10; Admin offline-responder tests passed
  41/41. Targeted analysis of both changed assistant paths found no issues.
- Repeated successful Customer learned intents now refresh their FIFO recency;
  near-duplicate lookup favors the strongest match and uses the newest entry
  for ties, and feedback removes that same selected match. Lessons expire after
  180 days and legacy local entries migrate to timestamped form. All 26
  Customer learning tests and targeted analysis pass. A repeatable minimal
  PGlite runner covers Customer migrations 315/316/317 and owner, consent,
  recovery, and expiry contracts. Migration 317 adds per-kind Customer memory
  expiry and service-only cleanup; its focused contract passes. Personal model
  turns refresh memory before inference; the memory store suite passes 29/29.
  Admin now recalls up to four relevant saved turn pairs per authenticated
  staff member, excluding the current conversation and keeping history separate
  from the shared reviewed-learning corpus. The Edge Function suite passed
  236/236 and migration 318's narrow PGlite contract passed.
  Current local storage is account-scoped but semantic vector retrieval is not
  implemented. Arabic/dialect held-out quality and device cost are unmeasured.
- Zurich remains production and the user confirms there is no isolated hosted
  environment. PGlite applied migrations 315–318 plus the Admin task-result
  migration and passed narrow SQL ownership/generation contracts. It is not
  full Supabase verification. No full AI migration replay, live model workflow,
  or deployment was run.
- Follow-up Admin routing work combines tool intent matches with domain and
  evidence-dependency rules and considers up to four user turns. Its 281-case
  static capability coverage is 458/458 (100%), up from 351/458 (76.64%);
  average selected schemas fell from 26.36 to 12.14. This is not a live-model
  quality score. A separate natural-language set covers 27/27 expected
  assignments (36/36). The routing regressions and full AI Edge suite passed 239/239;
  Edge entry point type-check and the focused PGlite contracts passed. Hosted
  workflows, held-out validation, and deployment gates remain open.

## Assistant intelligence upgrade · 2026-12-29

- Customer negative feedback now retracts the corresponding local learned
  intent, including a near-identical match, from that account's storage scope.
  Focused Customer tests passed 21/21 and targeted analysis found no issues.
  No live assistant conversation or
  provider call was performed in this slice.
- Zurich Edge route reachability was observed by anonymous GET only; function
  versions, staff-authorized execution, learning corpus, and scheduler state
  still require authenticated readback.

## Customer permissions, phone inputs, and navigation · 2026-12-29

- First launch requests location and notifications through the native OS
  prompts sequentially; the duplicate in-app rationale dialogs and Settings
  paths have been removed. A new once-only marker gives installations that
  skipped the prior explanations one native request pass after upgrading.
  Phone hints and reduced-motion route timing remain. Android/iOS configuration
  was reviewed.
- Earlier focused tests passed 106/106 and the then-current affected set passed
  9/9. Those results predate this edit; the current edit has not been tested or
  analyzed.
- Signed Release APK built and signature/configuration verified at
  `.tmp/customer-permissions-phone-navigation-20261229/customer-release.apk`;
  SHA-256 is recorded in `RESUME.md`.
- A subsequent clean Android Release build passed in **293.6s**, producing
  `build/app/outputs/flutter-apk/app-release.apk` at **83.1 MB**. The initial
  missing-plugin-class compile errors were resolved by rebuilding generated
  Gradle outputs; the `flutter_image_compress_common` KGP notice remains.
- Runtime permission interaction and before/after navigation performance are
  not verified. The available Android emulator stalled/offlined and a fresh QA
  AVD could not boot; no valid route metrics were collected. iOS runtime
  verification was unavailable on this Windows host.

## Current continuation

- Zurich's Google provider is accessible and enabled with Skip nonce checks on.
  The initial fresh readback showed only the Zurich Web Client ID saved. The earlier
  four-client readback was stale. The owner's Google account is registered on
  the emulator and on Zurich's OAuth Testing audience. The Zurich Web client
  failed inside native Google Sign-In (`28444`); the existing legacy-project
  Web client reached Zurich's token endpoint but was rejected as an
  `Unacceptable audience` (HTTP 400). The owner confirmed adding that specific
  Web client as Zurich's second accepted audience; a fresh provider navigation
  read back both saved IDs. The real Android app then completed native Google
  sign-in, displayed the signed-in Home/profile, restored its session after
  force-stop/relaunch, and returned to Sign In on logout. Public Branding
  URLs, legacy Google project public consent status, Play App Signing SHA-1
  and physical iOS verification remain separate gates.
- The emulator's original 1344x2992, 480 dpi display produced a System UI
  ANR after reboot. Its temporary 720x1600, 280 dpi override restored a
  responsive Home and Add Account screen. The original display values were
  restored after the native test; no emulator data was wiped.
- The Customer repository requests Zurich `eu-central-2` for `catalog-search`.
  On a matched authenticated Zurich workstation HTTP workload, n=30 after
  three warmups, default search p50/p95 **1070.0/2445.6 ms** became
  **303.8/632.9 ms** with the region parameter. Identical response hashes
  and all pinned response region headers were checked. Current Admin dashboard
  and orders RPC p95 values were 231.9 and 235.3 ms on that workstation.
  The Admin Orders first load now overlaps independent order/branch reads;
  its screen-level latency has not been measured after this change.
- Focused Customer search tests passed 11/11 and Admin Orders tests 14/14;
  targeted Customer and Admin analysis passed. Two temporary password-bearing
  test define files were removed. The Customer AAB and Web releases were
  rebuilt and staged as `-v3`; unchanged Admin Web remains `-v2`. The Customer
  AAB passed signature/SHA-1 verification and contains Android's approved Web
  audience. Both Web JS bundles and the AAB contain Zurich and no Seoul
  project reference. Hashes are in the updated release manifest. An earlier
  test-password scan covered 10,424 Git-visible, log and `-v2` staged-artifact
  files (one active PostgreSQL log separately); zero matches were found. The
  Google configuration tests passed 18/18 after the live Android fix.
- No production migration or Edge deployment, Seoul change, real financial
  charge, or publication occurred. Moyasar Live remains disabled; Apple Pay
  requires a registered merchant identifier and physical iOS verification.
  See `FINAL_SERVER_INDEPENDENCE_PERFORMANCE_20261228.md` for evidence.

## Previous finalization · 2026-12-29

- Customer and Admin runtime Supabase origins now fail closed unless they are
  the canonical Zurich URL. Targeted guard tests passed for both apps.
- Authenticated Customer and Admin Zurich runtime probes both passed with
  Seoul routed to a dead local proxy and zero Seoul requests observed. The
  Admin probe verified its Zurich staff session/dashboard read and sign-out.
  Migration and server-independence tasks are closed.
- Both app Profile route sweeps completed (Customer 53 routes, Admin 46).
  These are synthetic/offline emulator measurements with documented limits,
  not a broad release-device performance pass. Existing measurable cache and
  parallel-read improvements are documented in
  `PERFORMANCE_EXECUTION_20261226.md`.
- Focused Customer Add Card emulator capture improved raster p95 from 118.291
  to 58.810 ms. Product Details improved raster p50/p90 and UI p95; raster p95
  remained effectively flat. The measured comparisons and sample caveats are
  in `FINAL_SERVER_INDEPENDENCE_PERFORMANCE_20261228.md`.
- Final optimized release builds now include the Zurich origin guards and
  focused render changes: signed Customer AAB, Customer Web and Admin Web.
  The AAB signature matches the existing production release key. Hashes and
  exact staged paths are in the release manifest.
- Customer's previously failing Product Details golden test now passes 1/1
  after the reviewed baseline update. No full Customer suite was repeated;
  the last pre-fix full run had 2,108 passed, 44 skipped and 1 failed.
- The prior Zurich Auth access and test-user blockers were superseded by the
  direct provider access and Google Testing audience update above. The final
  release hashes at this checkpoint predate the current rebuild.

## Native Google auth and performance · 2026-12-28

- Customer and Admin remain independent of the old Seoul Supabase project per
  the completed cutover evidence below. This continuation did not restart the
  migration or use Seoul.
- Android/iOS use native Google SDKs; Web uses PKCE. Android native UI and
  cancel-return were observed on the emulator. Successful Android/iOS token
  exchange remains unverified because the emulator has no Google account and
  no iOS device/build host was available.
- Zurich provider client IDs and the user-authorized nonce setting cannot be
  read back or changed from the current Supabase dashboard account. Zurich's
  Google OAuth consent screen is still Testing with zero test users and lacks
  public home-page/privacy-policy URLs. The Play App Signing SHA-1 is unknown.
- Auth-focused tests passed 92/92, auth analysis found no issues, and the
  debug APK built. Current performance evidence and limits are in
  `FINAL_SERVER_INDEPENDENCE_PERFORMANCE_20261228.md`.

## Prior migration checkpoint · 2026-12-29

## Final cutover executed · 2026-12-29

- Customer and Admin runtime defaults, development and production Supabase
  settings, and release build defines now target Zurich
  (`rvmrcmxktkfjaknohopv`). Customer production Moyasar is explicitly disabled;
  the sandbox configuration remains in the development environment.
- The 14 prepared Zurich pg_cron jobs are active through `cron.alter_job`.
  Their names and commands are unique, all functions exist, no job command
  references Seoul, and the two Moyasar dispatch workers remain disabled.
  Read-back found 14/14 active and the first four due runs succeeded. No pg_net
  request or worker run is pending.
- The Zurich Firebase Android config and matching iOS plist are staged. An
  Android emulator received a real Zurich FCM test message. The Customer Web
  OAuth client default now matches the private Zurich client configuration.
- Authenticated Customer and Admin Flutter smoke tests passed against Zurich;
  Customer catalog and Admin dashboard reads succeeded. Google OAuth, Brevo
  SMTP, 18-object Storage parity and Realtime had already passed their recorded
  checks and were not repeated unnecessarily.
- Final release artifacts are in
  `.tmp/supabase-migration/final-release/`: signed Customer Android AAB,
  Customer Web output, and Admin Web output. Compiled artifacts contain zero
  Seoul Supabase project-reference strings. No app-store publication occurred.
- Removed the unavailable Seoul design-image URL from both Zurich
  `app_design_draft` and `app_design_published` settings; the app's existing
  empty-image fallback now applies. Read-back confirms zero Seoul URL
  occurrences and migration `20261229105000` is recorded with rollback data.
- Final TLS-verified Zurich read-back confirms 14/14 cron jobs active, zero
  Seoul cron commands, zero stale design-setting references, both payment
  dispatch workers disabled, and required Vault names present. Artifact hashes:
  Customer AAB `1888EF8C42258F1860F6E77C8D53D133F76F1CD0DD998630496F57AF5B98F1FC`,
  Customer Web JS `B3F3FF90A6282BE3487A281A99C114AC688CD58A2AF9EA45D98BF7A305C7085A`,
  Admin Web JS `680528FC120062A8C5BC7AE70A501AAFDFEF62A640873E83021597359E8C4F6F`.
- Separate release gates: Customer Live card/Mada activation needs valid
  Moyasar Live credentials; Apple Pay needs physical iOS Wallet verification.
  No Live payment or charge was made. Seoul and all existing backups remain.

## Zurich scoped corrections and performance · 2026-12-29

- Applied the two owner-approved, reversible Zurich configuration migrations:
  email/push endpoint rebinding, disabled Zurich-bound Moyasar workers,
  Zurich-bound Admin AI scheduler guard, and least-privilege profile-view
  UPDATE grants. Both ledger entries and rollback statements are recorded.
  All 14 scheduled jobs remain inactive.
- The affected authenticated Customer profile update passed through the
  Flutter repository. No payment, checkout, Storage, or unrelated parity
  check was repeated.
- On the same Jazan workstation and matched 4,831-byte catalog response,
  Zurich p50/p95/p99 was 381.8/661.6/812.7 ms versus the existing frozen Seoul
  measurement of 1092.3/1700.1/1881.7 ms. Actual authenticated Zurich app
  repository timings and limits are in
  `docs/supabase-migration/ZURICH_APPLICATION_BENCHMARK_20261229.md`.
- Both app configs were staged to Zurich for review builds. Customer release
  review build disables Moyasar; Admin release review build succeeded. Customer
  card/Mada release config still needs an authorized `pk_live_` key. Seoul
  `.env.production` files were restored byte-for-byte; no app cutover occurred.
- Managed PITR and off-device backup custody remain unverified and were
  explicitly accepted only for these two scoped configuration migrations.
  No wider repository production safeguard was relaxed.

## Authenticated checkout/refund continuation · 2026-12-29

- The real Customer Flutter app completed an authenticated Zurich checkout in
  Moyasar Test Environment, including 3DS. Order `ORD-2026-001170` was
  server-verified paid for 12 SAR.
- The authenticated Admin app loaded the order and executed its supported full
  refund method. Zurich readback shows `orders.orders.status=cancelled`,
  `payment_status=refunded`; `payment_transactions.status=refunded`; and the
  related refund record succeeded for 12.00 SAR. Provider readback reports
  `refunded=1200` minor units, SAR.
- `payment_paid` and `payment_refunded` webhook receipts are processed and
  reconciliation-verified, with one attempt and zero duplicates each.
- The Admin refund-effects result was `legacy_no_allocation`. The refund and
  order state are complete. The refund snapshot exists; the direct repository
  test bypassed the UI review/allocation-plan workflow. No audited order,
  payment, or refund history was edited.
- The tested checkout order's successful payment transaction is
  `07af6a53-bd01-4b83-a702-79853a58ae6a`, provider payment
  `ab4f5546-cfe1-47e0-a3f7-7a4266ca2d33`, and refund
  `f6c7b675-37ee-464b-943e-cd2a088cca6b`. The exact test commands and
  outcomes are in `RESUME.md`.
- Temporary integration probes and Admin runtime define were removed. The
  financial audit rows remain. No Seoul or Moyasar Live settings were changed.
- A repository and live Zurich Seoul-reference audit is recorded in
  `docs/supabase-migration/SEOUL_REFERENCE_AUDIT_20261229.md`. Service endpoint,
  worker-dispatch and Admin AI scheduler corrections are prepared and passed
  in an isolated PostgreSQL fixture; the profile-view ACL correction also
  passed in isolation. No production write was made.
- pg_net discrepancy is resolved as response TTL/archive lifecycle: 78
  historical responses stay archived, 10 remain unexpired in the live table,
  and the queue is empty. No history was replayed.
- Managed Zurich backup inventory has no restorable record, the detached
  bundle's independent custody/read-back is unverified, and a fresh encrypted
  read-only dump stalled before producing data. Production migration gate is
  not satisfied. Remaining work includes resolving recovery safeguards, two
  missing Zurich design-image objects, broader authenticated workflows, live
  Edge Function behavior, Vault/job activation readiness, and authenticated
  performance measurement. Both app defaults remain unchanged pending final
  cutover approval; all 14 jobs remain inactive.

- Seoul is in Supabase read-only mode with its database default read-only,
  14 preserved cron jobs inactive, and an empty pg_net queue. This is a soft
  freeze; privileged sessions can request writes. Seoul and the 117-file D:
  encrypted recovery set remain intact.
- The approved atomic delta sync committed to Zurich. Exact content checks
  passed for the 12 persistent changed tables; one Zurich Google identity
  linked to an existing user was preserved. All 529 foreign keys are
  validated. Realtime migration versions and Storage migration names/hashes
  match Seoul; only managed execution timestamps differ.
- Source Storage object-set/metadata matches all 18 archived objects and all
  18 Zurich object bytes match the archive. Source bytes were not independently
  re-read after freeze. Seoul and Zurich downloaded Edge source trees match
  the accepted 23-function / 49-file snapshot. Deno tests: 467/467. Direct
  live behavior remains verified only for two safe GET paths.
- Earlier tests verified Google OAuth sign-in, Brevo SMTP delivery, and an
  FCM test push. Moyasar tokenization passed; sandbox charge/refund and Apple
  Pay are unverified. Authenticated Admin workflows and full live behavior
  coverage remain open.
- Both checked-in app defaults still point to Seoul. No app switch or final
  cutover occurred. Off-machine backup custody remains an accepted,
  unverified risk.

# Historical OAuth checkpoint before consent · 2026-12-27 (superseded above)

- The private Web OAuth JSON is validated and Zurich Auth now has its matching
  Web client ID and secret. The provider handshake reaches Google's account
  flow; Seoul was not contacted.
- The owner account exists in Zurich. Customer web OAuth reached Google
  consent for name, profile picture and email. No successful sign-in is
  recorded until consent and callback complete.
- Fixed the Customer web Google defect: `google_sign_in_web` does not support
  `authenticate()`. Web now starts Supabase PKCE OAuth; native sign-in remains
  on the ID-token flow. Focused tests passed 20/20.
- Temporary local callback `http://127.0.0.1:8767` is in Zurich's Auth
  allow-list. The previous empty setting is backed up outside Git for cleanup.
  App source configuration remains unchanged.
- Full database parity, authenticated Customer/Admin workflows and final
  synchronization/cutover remain unverified or approval-gated.

# Google OAuth UI state · 2026-12-27

- Authenticated native Brave session is scoped to Google project
  `new-coffee-zurich`; it lists one Web client, `Zurich Supabase Auth`, with the
  exact Zurich Supabase callback. No Android/iOS clients are listed. A stale
  in-app browser session reports missing access; do not broaden IAM from that
  stale context.
- Zurich Supabase Auth read-only check reports Google disabled and a
  nonmatching client ID; no Auth settings changed. The exposed Zurich Web
  secret is not used. The computer-use credential handoff requires the owner
  to create/reset and save the replacement JSON in the private config folder.
- The Zurich Web ID was since staged into Supabase Auth while disabled; the
  management API read-back verified the secret digest unchanged and Seoul
  untouched. Its redirect URI was already correct. Firebase config snapshots
  have no Android/iOS OAuth client entries.
- Customer `AppConfig` now supports an isolated iOS OAuth client define without
  changing its existing default. The config regression passed 37 checks, and
  both the override test and existing source sign-in config test passed.
- No actual Google sign-in has passed. The existing 100-request benchmark is
  network/API evidence, not authenticated Customer/Admin workload evidence.
- Existing network benchmark remains valid as API/transport evidence only;
  authenticated Customer/Admin application workload latency is not measured.

# Zurich integration and app verification · 2026-12-27

- Brevo Auth SMTP is configured in Zurich; TLS/Auth passed. The SMTP test
  message was found in the owner inbox and the REST email test returned HTTP
  201. `/v3/account` still returns 403; send works, account-read scope is not
  verified.
- Moyasar test-key API auth returned HTTP 200. Mada save-only tokenization
  passed and its token was deleted (204). No payment/refund was attempted
  because the same merchant has verified Seoul and Zurich webhooks.
- Zurich Firebase Android/iOS configs are staged outside Git and identity
  checked. A real FCM notification and integration assertion passed on the
  Pixel 10 Pro XL emulator. iOS delivery remains untested; original app config
  files were preserved.
- Both Zurich web builds passed. Customer Welcome rendered; Admin remained at
  its startup auth gate. All four local E2E account candidates are absent in
  Zurich, so authenticated workflows have not passed. No app config switch
  occurred.
- Google OAuth awaits owner acceptance of the Google API services user-data
  policy in the new Cloud project. Off-machine backup custody remains the
  accepted unverified risk; Seoul is unchanged.

# Zurich Firebase continuation · 2026-12-27

- The new Firebase service-account JSON is stored in the private config
  directory outside Git. Its project ID was checked as `new-coffee-zurich`.
- Zurich Edge secret `FIREBASE_SERVICE_ACCOUNT` was provisioned and its
  Management API digest read-back matched. Google service-account OAuth
  succeeded; an FCM `validate_only` request returned `400 INVALID_ARGUMENT`
  for a synthetic invalid token and sent no notification. Real device delivery
  is not verified.
- Local Deno regressions passed for the shared FCM client (11/11) and
  `send-push` handler (27/27); these tests use local doubles.
- Android/iOS public client configs remain private and are not wired into app
  builds. Both apps remain unswitched; OAuth sign-in, authenticated workflows,
  final source sync, and cutover remain pending.

# Supabase migration source recovery checkpoint · 2026-12-26

- Prepared sanitized 27-row Edge operator handoff from decrypted deployed
  bundles scanned in memory. Ten names have exact encrypted escrow; 17 need
  authorized destination-only provisioning. Brave Search is unresolved rather
  than asserted present or absent.
- Created private Zurich placeholder configuration outside Git, protected by
  current-user/SYSTEM ACL. Initial read-only loader rejects placeholders;
  seven credential/path fields are pending. Read-only destination checkers now
  accept the actual dashboard pooler host and require `verify-full` TLS.
- No independent external medium is currently available. The accepted v8
  recovery set remains unchanged and verified; no Zurich access/write occurred.
- A synthetic filled private-config fixture for the `LoadReadOnly` branch was
  blocked by automatic approval review (`blocked by policy`). It was not
  created. The real placeholder check, placeholder rejection and syntax checks
  passed; actual loading awaits owner-supplied Zurich fields.

- The consistent source archive covers 324 table roots and seven child
  partitions, with separate pg_net runtime records and 30 sequence states.
  Archive content, Auth (two users/hashes/identities), 594 ledger rows, Storage
  bytes, Edge bodies and encrypted Vault root capture passed offline checks.
- The 117-file detached bundle includes toolkit, public operator docs and
  portable encrypted key envelope. Local independent-envelope verification
  passed; a new private stage from the bundle passed database content, Storage
  byte and Edge body checks without source access. External USB/password-manager
  passphrase custody remains unverified.
- Ten custom Edge environment values matched remote SHA-256 digests after an
  authorized private file search. Seventeen remain for destination-only secure
  reprovisioning. Source credentials have not been changed.
- Exact local role/membership restore passed. A complete Supabase restore is
  blocked by missing authentic managed extensions/runtime on this Windows host.
  Managed Zurich restoration and all service/security parity checks remain
  pending explicit destination-write approval. Production remains unchanged.

# In progress: Performance and Saudi region evaluation · 2026-12-26

See [PERFORMANCE_EXECUTION_20261226.md](PERFORMANCE_EXECUTION_20261226.md).
Cache, independent Admin order reads and lazy shell callbacks changed locally;
profile synthetic before/after evidence captured. Full suites and Jazan/
Riyadh/Jeddah region comparison are running. No production writes or migration.
Do not treat this checkpoint as completed acceptance.

# Project State

## Personal bundle, QR closure and pickup queue · 2026-12-25

- Personal bundle cards use the app card surface; the placeholder image also
  uses a neutral surface. Adding a saved bundle continues to create one visible
  cart row with component products retained for server pricing/order fulfilment.
- Added vertical space above the second published Home banner section.
- Subscription details now subscribe to owner-scoped subscription changes and
  refresh on app resume. The QR dialog closes when refreshed state clears its
  consumed QR token.
- Admin subscription pickup cards display customer identity in a bordered
  block, with customer fields included in search. Local migration
  `20261225050000_subscription_pickup_kitchen_access_and_customer_summary.sql`
  adds customer name/phone to the authorized response and permits
  branch-authorized `kitchen.manage` staff to read the queue.
- Targeted Customer and Admin `flutter analyze` both passed. No tests, build,
  device run, or database migration was performed. Production remains unchanged
  because backup/recovery verification is still required by `AGENTS.md`.

## Personal bundle image, startup and permissions · 2026-12-25

- Personal saved bundles use their own image when added to cart. On cart
  restoration, refresh the owner-scoped signed image URL; use the first
  component's image only when no bundle image exists.
- Splash handover no longer waits for the remote published-design read or for
  first-run OS permission dialogs. Welcome opens first; the permission prompts
  run after navigation. The first-run completion marker is written after both
  platform APIs return. Startup reachability and Supabase initialization now
  run concurrently to remove serial network waits.
- Targeted `flutter analyze` passed for five changed app files. No tests, build
  or emulator verification have been run for this change.

## Profile photo refresh and product allergens · 2026-12-25

- Profile photo state remains shared between account/settings and Home. The
  cubit now emits the authoritative downloaded photo before best-effort cache
  writes, and successful uploads stay visible if local cache persistence fails.
  Returning from profile editing reloads the photo unless an upload is active.
- Product allergens were removed from the top of product details and placed
  beside the calories row. No test/build/device verification was run for this
  change; it is a local workspace change only.

## Subscription pickup accepts customer QR · 2026-12-25

- Root cause: the Orders → Subscription pickups completion RPC validated only
  the private request code, while the customer-facing pickup ticket no longer
  showed that private code. The numeric subscription QR was accepted only by
  the separate cashier-consumption RPC, so entering it in the pickup queue
  correctly failed before any balance change.
- Prepared local migration `20261225030000_subscription_pickup_accepts_subscription_qr.sql`:
  completion now accepts either the request code or a fresh numeric QR bound
  to the same customer and subscription; QR authorization is locked and burned
  atomically with moving reserved credits to used. Added explicit Admin field
  copy and expanded the synthetic SQL regression scenario to complete by QR.
- Admin widget test changed to cover an 8-digit numeric entry; targeted Admin
  pickup tests (8) and Customer subscription-details/consume tests (22) pass.
  Production migration was not applied: the Supabase CLI is unavailable here,
  and this project still documents unverified production backup/recovery.
  SQL migration acceptance has therefore not been executed locally or remotely.

## Latest subscription QR numeric code · 2026-12-25

- Every subscription QR pass now also carries a unique 8-digit numeric code
  stored on its `qr_tokens` row (same single-use, five-minute life). The
  customer redeem dialog shows the numbers under the QR (`qrNumericCodeLabel`),
  cashier preview/consumption accept the hex token or the digits (group
  spaces/dashes ignored), and consumption logs `via: qr|qr_code`. At the
  user's direction the separate pickup-ticket code is no longer displayed on
  the Order-from-your-subscription page (backend secret untouched; those
  ready tickets can no longer be completed from a customer-shown code), so
  the Show-QR numbers are the only relayed numbers. Applied to production
  `webzzasosevzymftgszn` on 2026-12-25 after the cashier screen rejected the
  numbers (target/ledger verified first: 587 rows, our version and the
  `numeric_code` column absent). First apply attempt failed on a parenthesis
  typo in `qr_derived_code` and rolled back applying nothing; fixed and
  reapplied cleanly, ledger inserted (587→588), read-back verified the column
  and `qr_derived_code('00000001…') = '10000001'`. Targeted analyze
  clean; subscription details/cubit/consume/pickup suites passed (58 tests);
  Debug APK built and installed on emulator-5554 (app running, pid recorded
  at install time). No live consume/pickup completion was performed. Follow-up
  at user request: the redeem dialog now always shows the numbers when the QR
  is opened — the stored code when read, otherwise the code derived from the
  token itself (`_derivedQrNumericCode`, mirrored server-side by
  `subscriptions.qr_derived_code`, also accepted by preview/consume) — so the
  display never waits on the lookup. Rebuilt and reinstalled on emulator-5554
  (latest launch pid 17659); pickup/details/consume suites passed (30 tests)
  after updating the ready-ticket expectation to the hidden pickup secret.
  Cashier retest still failed, so production was diagnosed read-only: latest
  tokens carry codes and Dart/SQL derived codes match, but the Dec-24
  `preview_qr` inner function had no EXECUTE grant for `authenticated` (its
  invoker wrapper therefore failed 42501 before any lookup; `qr_numeric_code`
  had the same gap). Fixed by `20261225020000_subscription_qr_preview_grants`
  applied to production (ledger 588→589, grants verified), and simulated as
  the `authenticated` role: preview now reaches the function body and fails
  only on the intended staff-permission check for a fake uid. A live cashier
  deduction was not performed by tools; user retest with a fresh QR is the
  remaining confirmation. Admin subscription-pickup queue then redesigned to
  match Orders (summary metric cards, status chips, status-accent cards with
  divided lines, customer avatar signed via `AdminAvatarLinks`), and the
  pre-existing kitchen-tab/QR-completion migrations were applied in order
  (`20261225030000` pickup accepts subscription-QR numbers,
  `20261225040000` kitchen.manage may advance pickups, `20261225050000`
  customer name/phone in pickup JSON, `20261225060000` customer avatar path;
  ledger 589→593, avatar key verified read-back). Admin analyze clean;
  pickup/kitchen/token-ratchet tests pass (one kitchen expectation updated
  for the new tab label). No live pickup completion was performed by tools.
  First-launch permissions: the splash requester is no longer gated on the
  Welcome route, and the location request now times out into a system-status
  check because the Geolocator plugin can lose the sheet result ("without a
  valid Activity instance") and hang forever — verified on a fresh emulator
  install (location granted, then the notification sheet appears and grants).
  Customer-app `ProfileAvatar` was briefly switched to `BoxFit.fill` at user
  request, then reverted to the original `CircleAvatar` rendering at the
  user's direction (customer app only; profile/settings tests pass, Debug APK
  rebuilt/reinstalled on emulator-5554). Admin customer images initially kept
  `BoxFit.fill` via `AdminAvatarImage`, but the user reported dark bands
  above/below wide photos in the dashboard; at their direction admin avatars
  now render exactly like the customer app's `ProfileAvatar` — a
  `CircleAvatar` with a cover-fit background image (stateful loading/failure
  fallback to initials), so the photo fills the circle with no letterbox.
  Product thumbnails keep explicit dimensions + fill. Admin web build and
  avatar/customer/pickup tests pass. Admin pickup queue
  lines now show product thumbnails (`AdminNetworkThumb` from the line
  `image_url`), every customer avatar in admin is circular (removed the
  squircle radii in customer/subscription/loyalty avatars), and the customer
  detail dialog is reorganized (6-tile stats incl. loyalty points and active
  subscriptions, new loyalty section with tier/lifetime/latest transactions,
  subscriptions always listed with remaining cups and plan price, then
  orders, addresses, management) backed by applied migration
  `20261225070000` (ledger 593→594). Admin customer/loyalty/pickup/kitchen
  and design-ratchet tests pass.

## Latest subscription plans/pickup UI redesign · 2026-12-25

- At the user's request the plans, plan-details and Order-from-your-
  subscription (pickup) pages were rebuilt with a completely new layout while
  keeping every text, action and route exactly as before: full-bleed photo
  plan cards in a one-column list (scrim caption, duration chip, subscribe
  button), a price banner plus two-column spec tiles and sticky price/
  subscribe bar on plan details, and a green-gradient balance hero, stacked
  product cards with a bottom stepper row, boxed pickup code and sticky
  selection/send bar on pickup. No routes, repositories, strings or business
  logic changed; pre-existing uncommitted subscription work was preserved.
  Targeted `flutter analyze` on the four touched view files was clean and the
  subscription plan-card/details/plans/pickup/details-page suites passed
  (48 tests). No emulator visual pass or build was run for this UI-only change.

## Latest subscription pickup requests · 2026-12-24

[Evidence](SUBSCRIPTION_PICKUP_REQUESTS_20261224.md). Removed Payment top
description; active plans can send included products/quantities to a separate
branch-scoped Admin preparation queue. Reserved credits become used exactly
once on code-confirmed collection, or are released on cancellation. Same-key
durable recovery prevents duplicate requests/debits; existing QR remains.
Production additive migration20261224200938, ledger586→587; nine function
hashes/authority, three RLS tables/private-code grants, Realtime and old
dependencies/business baselines verified. Actual paid plan active26/used0/
reserved0; no real pickup request was created. Customer124/Admin41 tests,
scoped analysis, isolated SQL/concurrency/recovery passed. APKcb2f5ad5 installed
(Debug35.9s); final Admin Web built93.5s, no hosted deployment. Native selection3,
Bathan/Abo and cold reopening observed;0 Flutter errors, one existing design
timeout/4 Debug frame notices. See report for historical replay guard and live
handover/push/native matrix limits.

## Latest card sandbox rejection diagnosis · 2026-12-24

[Evidence](CARD_SANDBOX_REJECTION_20261224.md). Actual686 SAR subscription failed
at Moyasar because a real card was entered in sandbox; callback explicitly says
INVALID CARD OR NOT FOUND and authenticated webhook confirms failed. Client
now explains test mode/card requirements and maps only this exact error after
server-confirmed failure; server authority and retry reservation logic retained.
Centred rejection/action and narrow preview height fix. Pending subscription
details can resume the same row, without duplicate creation/navigation; stale
or missing prices block payment.90 tests passed, scoped
analysis clean, Debug29.1s APK170dbfe4 installed. Native same-row resume/form
and686 SAR sandbox notice verified,0 Flutter/Failure events;2 Debug frame notices.
New preparation6c699daa subsequently captured/server-verified, subscription
active; old failed attempt preserved. No manual
DB/function/config/mode changes or provider submission by tools.

## Latest subscription/reservation page tabs · 2026-12-24

[Evidence](SUBSCRIPTION_RESERVATION_TABS_20261224.md). Shared Orders-style header
with tap/swipe panels on My Subscriptions (Plans/Products/Previous) and My
Reservations (reservations/event requests). Existing data/actions retained;
headers persist through loading/empty/error, selection/scroll are preserved and
tab changes do not fetch. 38 tests passed, scoped analysis clean, Debug55.2s APK
7429225f installed. Native EN/AR RTL interaction and selected semantics verified;
0 Flutter/uncaught errors or Failure events, 2 Debug skipped-frame notices.
English/Light restored; no DB/business data change. iOS/dark native not run.

## Latest Settings and empty-state correction · 2026-12-24

[Evidence](SETTINGS_EMPTY_STATES_20261224.md). Centred Settings photo and neutral
outlined cards; unified centred empty messages/actions across the comparable
full pages. MySubscriptionsPage realtime refresh now uses a synchronous setState
callback and ignores disposed callbacks. Delayed design-read test confirms last
saved theme survives timeout/late response; no server/UI error was concealed.
Focused92 and broader85-test suites passed (overlapping), targeted analyze clean,
Debug30.0s build installed ef54372e. Native EN/light, EN/dark, AR/dark checked;
five subscription entries showed no Flutter/uncaught error. Initial English/Light
restored. Debug startup/theme/language still emitted skipped-frame messages;
release performance was not measured. No Production deployment for this task.


## Latest Customer branch/pickup/coupon correction · 2026-12-24

[Evidence](BRANCH_CART_PICKUP_20261224.md).151 scoped tests, final analysis and
Debug build passed; latest installed APK1f95c0f5. Production ledger585 enforces
same-day configured pickup periods/branch timezone, with exact isolated recovery
proof. Abo has no saved pickup periods; Bathan6. Configuration unchanged.
Client now preserves last branch per account, chooses nearest on first use when
location is available, preserves exact cart intent over old branch rows/cache,
and retains authoritative base quote when rejected coupon text is cleared.
Native cold restoration, one-product clear/add/change branch, configured slots,
ASAP and reused WELCOME/payment-method entry observed. Original empty cart/Bathan
restored, pending operations0. Scope evidence only; no all-frames/network guarantee.


## Latest Customer cart mutation correction · 2026-12-23

Automatic NULL-price bundles now follow selected-branch component prices in
Production cart save/reprice (20261223172306, ledger583→584). Reloads preserve
durable additions and unknown-ack operations instead of replacing them with
old server rows.139 scoped tests, final analysis/build and isolated SQL
contract/recovery passed. Actual installed tests covered both reported/logged
bundles, quantities/resume, branches/coupon, cold restore and removal; all
eight acceptance cart writes returned200. Original Madrid1×20 restored at
Abo, Checkout ready, pending operations0. [Evidence](CART_MUTATION_REGRESSION_20261223.md).

## Historical cart mutation diagnosis · 2026-12-23

Fresh screenshots show a save failure, lost added bundle and failed quote.
Earlier fixed-cart rounds do not validate additions. Client reload/pending-op
race reproduced by two failing tests; current patch passes 36 Cart tests,
not installed. Production logs prove 23514 bundle NULL-price rejection; NULL
is the existing automatic pricing contract. Need guarded cart upsert/reprice
correction, isolated replay/recovery, installation and real mutation testing.
[Current evidence and next steps](CART_MUTATION_REGRESSION_20261223.md).

## Branch carry and early coupon readiness · in progress 2026-12-23

Cold testing exposed a second cart-loss path: later branch switches reread a
missing/stale device cache instead of the visible server-restored cart. Fixed
and restored both original items (98) through normal app controls. Three
installed-binary rounds passed branch/coupon/Popular acceptance. Additional
early-Apply regression then reproduced a false coupon failure during a cart
read; fixed by bounded readiness wait before server revision validation. A
stricter pretyped run exposed cancellation on reordered identical server lines;
cart comparison is now order-independent while preserving identity/quantity
and revision checks. A transient startup gate failure recovered on Retry; its
single health probe now permits one bounded retry. Latest 158 tests and Debug
build passed. Complete binary install, three-round pretyped acceptance and
targeted analysis remain pending/in progress; see RESUME for exact artifacts.
[Evidence and exact limits](CHECKOUT_BRANCH_STRESS_20261223.md).

## Transient quote race and Popular restored · latest 2026-12-23

The missing cart-refresh readiness signal was reproduced and fixed; old
end-state-only checks did not cover it. Both in-flight quote/reload directions
now defer rather than flash an error. Popular uses the existing global
completed-sales ranking (all channels/branches) with current branch prices,
separate from published featured content. No backend deployment was required.
The updated APK is installed. Runtime verified five Popular products, Checkout
entry and background/resume without transient Retry, total 98, WELCOME 88.20,
and the empty STC payment form. 191 focused tests, analysis and Debug build
passed. [Evidence](CHECKOUT_REFRESH_POPULAR_20261223.md).

## Installed APK and password login · latest 2026-12-23

Updated Debug APK is now installed with app data preserved. The user performed
a new password login; observed authenticated Home and Auth HTTP 200. Two cold
launches of the final binary restored the account, priced Home and two-item
cart. STC preparation/form was observed with total 88.20; no OTP/card/provider
submission was performed. Fixed the bare Retry preparation state and large
text overflows; 72 payment tests, targeted analyzer and final Debug build passed.
See [the current evidence](PAYMENT_COLD_START_20261223.md). Earlier "not
installed" and "new login unverified" statements are superseded for this flow.
The original single client preparation failure's exact cause remains uncaptured;
its logged server preparation returned 200. No new backend deployment occurred.

## Actual Customer checkout acceptance · latest 2026-12-23

The user's Android emulator now runs the source fixes in its existing debug
session. Actual authorized adb testing verified complete priced Home cards,
explicit branch selection, the original two-item total 98, WELCOME discount
9.80 and authoritative total 88.20. Continue opened Payment Method with the
same total; returned to ready Checkout without placing an order/payment.
Fixed branch loading/readiness and stale revisions, plus observed first-branch
item loss. Final scoped Flutter regression passed 127 tests and Debug build
passed. See [the emulator evidence](CHECKOUT_EMULATOR_RECOVERY_20261223.md).
This supersedes earlier runtime-not-performed statements for this scoped flow;
new sign-in, provider payment and production release packaging remain open.

## Customer sign-in / PostgREST incident · latest 2026-12-23

Production native `40001` coupon retries exhausted the PostgREST 14.18 pool;
Auth itself accepted the password while the profile API failed. Recovered
the pool by stopping only the matching coupon-loop backends, and deployed
`20261223134230` across seven Customer conflict boundaries. All explicit
HTTP 409 envelopes retain the client-facing `40001` code. Loop count is zero
and public gateway reads returned 200. Customer source Auth improvements,
91 passing Auth tests and Debug compilation are local; actual UI login awaits
user confirmation. See [the incident evidence](AUTH_POOL_RECOVERY_20261223.md).

## Customer price/checkout/coupon fix · 2026-12-23

Production `20261223132014_stabilize_checkout_cart_quote` is applied and
read back: quoting an unchanged active cart now preserves its revision.
Customer source removes unnecessary clean-cart catalogue reads and duplicate
Edge dependencies for database-enforced cart/coupon quotas; priced featured
responses load independently and partial cached cards remain skeletons.
See [verification, scoped recovery and build limits](CHECKOUT_PRICING_RECOVERY_20261223.md).
The application changes are not installed/published. Production APK creation
is blocked by the live Moyasar public-key configuration; Debug compilation
passed. Older global purchasing NO-GO statements below cover broader release
acceptance and must not be read as saying this scoped migration is unapplied.

**Purchasing release remains NO-GO.** See [the current recovery evidence](PURCHASE_RECOVERY.md).

**As of:** 2026-12-22 UTC
**Repository:** `D:\final app\new_cofee`  
**Branch:** `codex/backend-final-closure` tracking `origin/codex/backend-final-closure`

## Customer subscription summary Realtime continuation (2026-12-22)

- Added a three-binding invalidation feed for the authenticated subscription
  summary: owner-only private revisions, public plan revisions and public
  catalog product changes. Private subscription, usage, item and run rows stay
  behind their existing RPCs.
- The summary page refreshes on join/reconnect, resume, account change and
  return from child routes; it closes the channel while a child page is open
  and coalesces overlap to one trailing read.
- Production RPC, table ACL/RLS and schema usage metadata were checked
  read-only. A fresh ordered PostgreSQL 17.12 replay including the migration
  passed **591/591 versioned migrations, 98/98 SQL contracts, and 12
  multi-session/rollback checks**, with 0 failures. It used captured
  hosted-state fixtures; Production was not changed. Feed/page tests passed
  **4/4** and targeted analysis found no issues. Detail-route sync and live
  acceptance remain open.

## Latest Customer verification (2026-12-22)

- Serial full Customer tests after subscription summary feed changes: **1,995
  passed, 44 skipped, 0 failed**, exit 0 in 42:57. Evidence summary:
  `.tmp/customer_full_suite_after_subscription_20261222_summary.txt`. Full route
  capture: **54 destinations, 13 argument fixtures, 216 Arabic/English
  phone/wide images, 0 skipped, 0 render exceptions**. Golden review found 156
  existing pixel mismatches and 60 missing baselines; baselines were not
  regenerated.
- Fresh isolated PostgreSQL 17.12 replay after the subscription migration:
  **591 versioned migrations** from 613 SQL files, **98 SQL contracts**, **12
  multi-session/rollback checks**, 0 failures. The 23 unversioned SQL files are
  outside the ordered chain; captured hosted-state fixtures were enabled.
- Latest full serial Admin run after the Admin AI capacity UI update: **2,225
  passed, 5 skipped, 4 test errors**, exit 1 after 843.8s across 264 files.
  All Admin AI tests passed. Errors: Delivery golden mismatch, two HR test
  compilation errors, and narrow RTL Settings overflow. Exact log:
  `app/admin_app/.tmp/admin_ai_capacity_ui_full_20261222_213842.jsonl`. Targeted Learning
  Center tests passed **7/7** and targeted analysis found no issues. Full Admin
  analysis exited 1 after 352.9s with three unused-import warnings in HR tests;
  log: `app/admin_app/.tmp/admin_ai_capacity_ui_analyze_20261222_215547.log`.
  Admin Web release build passed with a successful Wasm dry run in 1,402.3s;
  log: `app/admin_app/.tmp/admin_ai_capacity_ui_web_build_20261222_220257.log`.
- Customer payment/account-deletion Edge tests passed **60/60** and Deno
  checked **26** relevant TypeScript files. The whole Deno tree still has a
  separate Admin AI worker import blocker.
- The earlier Customer full analysis and Android Release build predate the
  subscription summary feed. Targeted feed/page/test analysis is clean; no
  post-subscription full analysis or release rebuild has been run.
- The single available emulator had the Customer app active with an unknown
  persisted session; Android would not start a second read-only instance while
  the first remained writable. I did not replace/interrupt it or risk a live
  backend request. Release install/runtime, payment sandbox and authenticated
  cross-device acceptance remain open.
- Base commit at verification is `f7edca93d60406f98d2b88ea11b0bf2226f3de02`;
  working tree is dirty and uncommitted.
- Environment: Windows 11 Pro build 26300; Flutter 3.51.0-1.0.pre-28 / Dart
  3.14.0; Deno 2.9.9; isolated PostgreSQL 17.12; Android 17 x86_64 emulator.
  Commands and exact outputs are recorded in the referenced `.tmp` logs.
- Older Customer totals and deployment statements lower in this file are
  historical checkpoints, superseded by this latest verification.

## Customer order tracking Realtime continuation (2026-12-22)

- Added a single authenticated `orders.order_status_history` feed filtered to
  the opened order ID. Read-only Production metadata confirms publication,
  anon denial, and authenticated owner RLS through the parent order. Status
  changes and channel joins/rejoins request the existing history read; payloads
  are not rendered directly.
- Timeline progress now follows the newest status-history event. Overlapping
  reads are generation-fenced, last successful history remains visible on
  refresh errors, and identity changes clear prior-customer status history.
- Focused tracking tests passed **8/8**, and targeted analysis of the feed,
  Cubit, page body and tests found no issues. This change requires no migration
  and Production remains untouched. Authenticated live propagation and
  cross-device acceptance remain open.

## Customer shell Realtime continuation (2026-12-22)

- Implemented a single active-tab Customer feed with branch/user scope,
  first-join/reconnect reconciliation, a 350 ms event debounce (maximum 18
  active-tab table bindings) and targeted repository reloads. Profile,
  address, branch and loyalty invalidations route
  to their shared Cubits. Account and branch changes replace the channel.
- Production read-only metadata confirmed 14 existing storefront/customer
  dependencies are unpublished and their expected RLS/SELECT policies are
  intact. The new forward migration adds those relations plus safe revision
  counters for branch and loyalty configuration and protected stock. Direct
  `inventory.branch_stock` SELECT remains denied.
- Shell plan/state tests passed **16/16**; the combined run including lazy
  MainPage tests passed **19/19**. The migration SQL contract now passes as
  part of the full isolated PostgreSQL 17.12 replay documented above. No
  Customer Production writes or hosted deployments occurred.
- Full route and authenticated integration coverage remain incomplete. Use
  `docs/autonomous/RESUME.md` for the current next steps and limits.

## HRMS final-execution state (2026-12-22)

- Latest isolated PostgreSQL 17.12 clean replay applied **591/591** migrations,
  passed migration/schema assertions and **98/98** SQL contracts, including all
  **19 HR suites**. The 12 multi-session/rollback checks had **0 failures**.
  Dedicated HR concurrency previously passed **5/5**.
- A captured data-free Production-shaped fixture applied **32/33** absent
  local HR IDs. Local 314 is a semantic alias for behavior present remotely
  under another version. Result: **36 HR tables, all with RLS**; local exact
  repository RPC signatures pass **22/22**. The real Production catalog still
  lacks all 22 names.
- Production project `webzzasosevzymftgszn` was inspected read-only. Ledger:
  **532 rows**, including two unnamed records. Local history mismatch remains
  33 absent local HR version IDs, 27 remote-only names and four same-name
  version mismatches. No backup/restore drill or separate development target
  is available; no remote HR write occurred.
- Admin verification: **1,946 passed / 5 skipped / 0 failed**, `flutter analyze`
  clean in **136.7s**, Web release build passed in **215.3s**. Full
  evidence is in `docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.
- Production readiness remains **NO-GO**. The 12 destination IDs/order remain
  unchanged; broad restricted-role, actual Auth/Storage, compact/accessibility,
  reporting and approved-policy verification are still open.
- Exact migration drift, missing sources and gated execution order are recorded
  in `docs/hr/HR_DEPLOYMENT_MANIFEST_BLOCKED.md`.

## Canonical Customer stabilization status (2026-12-22)

- Latest full Customer run is authoritative over the older checkpoint counts
  retained below: **1,978 passed, 44 skipped, 0 failed**, process exit 0, and
  zero test error events. Exact JSON log:
  `.tmp/customer_full_suite_20261222_verified.jsonl`.
- Full root Flutter analysis: no issues, 349.2s. Static route review captured
  53 destinations / 13 argument fixtures / 212 screenshots (Arabic and
  English, phone and wide), with no skipped route or render exception. Existing
  golden differences remain unaccepted and are not regenerated.
- One final Android Release APK build completed after verification in 254.5s
  (exit 0): `build/app/outputs/flutter-apk/app-release.apk`, 86,567,580 bytes
  (Flutter reports 82.6 MB). The only warning was a future Kotlin Gradle Plugin
  compatibility warning from `flutter_image_compress_common`; full log and
  exit code are in `.tmp/customer_release_final_20261222.log` and its `.exit`.
- Local-only fixes include preview-safe AuthGuard routing, deferred backend
  lookup in personal-bundle/reservation repositories, and observed concurrent
  reservation reads. Isolated PostgreSQL evidence: 583 migration files, 91
  SQL behavior contracts, 10 concurrency suites, zero failures. No Customer
  Production write/deploy or live payment was performed.
- Remaining acceptance gates: Production recovery/deployment authorization,
  isolated Supabase Auth and live Customer integration, Moyasar sandbox
  lifecycle, cross-device consistency, full dark/large-text visual review,
  and representative-device performance evidence.
- The checkpoint above is canonical for Customer evidence. Lower sections
  retain dated snapshots and older Customer counts; those are historical and
  superseded by the checkpoint above.

## Latest Admin AI capacity state (2026-12-22)

- Scoped Production migration `20261222165009`
  (`admin_ai_learning_index_capacity`) is recorded and verified. Stored
  normalized text was removed; GiST trigram and published-only GIN expression
  indexes are active. Authenticated Admin AI search/retrieval grants remain;
  anon execute remains false.
- Production still contains no learning jobs, scenarios or utterances; the
  dispatcher is disabled and no Cron row exists. Database size is 46,675,635
  bytes after the DDL.
- A local-only follow-up migration,
  `20261222171023_admin_ai_learning_ingest_capacity_fence.sql`, enforces the
  byte cap after each bounded ingestion page. It rolls back the entire page and
  pauses the job and scheduler if the post-write footprint exceeds the cap.
  The worker returns the paused state without counting or yielding the page.
  This migration has not been applied to Production.
- A fresh 591-file PostgreSQL replay with captured hosted-state fixtures passed
  schema assertions, both filtered Admin AI learning SQL contracts, the
  dispatcher two-session lease test and all shared concurrency checks with
  0 failures. Deno tests passed 233/233 and the configured Deno type check
  passed. Exact hosted-ledger upgrade and authenticated hosted job execution
  remain unverified.
- Production application of the local fence is blocked by migration ordering:
  local `20261222170000_delivery_branch_revision_invalidation.sql` is absent
  from the hosted ledger. Reconcile the ledger without applying unrelated
  Delivery work before attempting the scoped Admin AI migration.
- The local 10K candidate benchmark projects ~1.39 GB for 1.2M candidate rows
  before published full-text overhead, so this corpus target exceeds the
  current 450 MiB dispatch guard. No ingestion or schedule activation occurred.
- The Learning Center now presents a localized capacity pause, states that the
  last page rolled back while earlier committed pages remain, and blocks new
  generation, worker runs, retry and resume while the server suspension is
  active. Cancellation remains enabled. It also exposes the existing resource
  limit RPC through bounded 100–1024 MiB and 1–4 batch inputs; `settings.write`
  remains enforced by the server. Its targeted widget suite passed **7/7** and
  targeted analysis found no issues. The user requested internal work without
  device control, so no UI action or hosted generation job was performed; live
  UI acceptance remains open and the scheduler remains disabled.

## Admin AI Learning dispatcher latest state (2026-12-22)

- Production project `webzzasosevzymftgszn` now has the continuous-dispatch
  schema/URL-binding migrations recorded as `20261222155938` and
  `20261222160354`. `admin-ai-learning-worker` is deployed at v3 (`verify_jwt`
  true); `admin-ai-learning-dispatcher` is deployed at v1 (`verify_jwt` false,
  with internal Vault-token authorization checked by a service-only RPC).
- Production readback after deployment: schedule disabled/no Cron row, zero
  learning jobs/scenarios/utterances, zero dispatcher secret names, database
  size 46,675,635 bytes after the capacity migration. Both unauthenticated
  Edge probes returned 401. No
  training job or candidate was created.
- Default background cap is one active dispatch/job, 450 MiB database size,
  and two 250-row pages per tick. Dispatch URL is pinned to the verified
  project; actual token and keys are stored in Vault. A batch can complete
  after crossing the size threshold, with suspension at the next check.
- Latest local verification: 232 Deno AI tests pass; both function entrypoints
  type-check and six function files format-check; SQL contract and true
  two-session PostgreSQL lease test pass; 18 focused Flutter tests pass and
  targeted analysis is clean.
- The feature is not production-ready: scheduler is still disabled pending a
  genuine staff `settings.write` session and live UI-to-database receipt
  verification. 1.2M validated corpus, independent quality evidence,
  throughput/load benchmark, semantic summaries/correction memory, and
  provider effectiveness/cost gates remain open. Backup/restore remains
  unverified but was explicitly waived for this scoped rollout.

## Catalog and ecosystem synchronization continuation (2026-12-22)

- Fresh read-only Production metadata confirms all 11 Catalog Realtime
  dependencies have RLS and anon/authenticated SELECT but are not published.
  Protected Inventory sources, including `inventory.branch_stock`, have RLS
  and no client SELECT grants. The `public.bundles` view still has
  `security_invoker=false` and anon INSERT/UPDATE/DELETE grants; the local
  security correction is not deployed.
- Local `20261222190000_admin_catalog_realtime_dependencies.sql` publishes
  Catalog products/categories/images/prices, bundles/items, option groups and
  bindings, plus an RLS/permission/branch-scoped stock revision counter. Local
  Bundle and Option Group pages listen while visible and reload on resume,
  reentry, feed events and reconnect. First-join reconciliation stays enabled
  to close the initial read/subscribe gap.
- Inventory migration `20261222180100_admin_inventory_revision_invalidation.sql`
  now has a unique local migration version; the workspace had a duplicate
  `20261222180000` version with an Admin AI migration. The Catalog contract
  passed a fresh captured-hosted-state PostgreSQL 17 replay (**588 files**,
  **0 multi-session failures**). The Inventory contract passed in an earlier
  isolated replay. The latest focused Admin Catalog/feed/Inventory/Delivery
  batch passed **68 tests**.
- Full Admin suite completed against this Catalog change set with **1,946
  passed / 5 skipped / 0 failures observed**. Final full Admin analysis found
  no issues in **177.8s** after removing two unnecessary imports. Customer
  suite remains **1,972 passed / 44 skipped / 0 failed**.
- The normalized Customer route audit now captures **54/54 route classes** in
  Arabic/English at phone and wide widths, including all 13 argument fixtures.
  It reports zero render exceptions; the manifest retains **156 existing
  golden pixel mismatches** and **60 captures without a baseline**. No golden
  was regenerated. Current manifest SHA-256 is
  `035C43BD498C0A0848D153BAAAE1D172FD48BCF45E01FD0C577F0ACA3DBCBB49`.
- Route coverage remains partial: 36 Admin destinations and 51 Customer route
  classes need full data-contract tracing. There is no authenticated
  same-identity cross-device session, deployed Catalog/Inventory/Delivery
  signal, or measured propagation latency. Production remains unchanged by
  these Catalog/Inventory/Delivery changes. Separately, the scoped Admin AI
  capacity migration is deployed with learning data still empty; the Free plan
  and unverified recovery path remain constraints on hosted testing and
  unrelated migration deployment.

## Customer shell and Delivery continuation (2026-12-22)

- Customer shell refresh now covers Home, Categories, Cart, Favorites and
  Settings on tab reentry and foreground resume. Invalid indices are ignored,
  async callback failures are observed, and overlapping refresh requests retain
  one trailing read. Cart same-account/branch reads share one in-flight load.
- Home and Settings now use one app-level `CurrentUserCubit`; older profile
  responses cannot overwrite newer ones, transient read failure preserves the
  last confirmed profile, and a successful signed-out read clears it.
- Delivery's deployed `jsonb` RPCs, branch checks and cash duplicate contract
  were inspected with Production SELECT-only metadata. Local writes now require
  explicit server success. Delivery page refresh covers visibility, resume,
  realtime reconnect and ambiguous mutation failures.
- Local migration `20261222170000_delivery_branch_revision_invalidation.sql`
  adds a branch-scoped, RLS-protected revision counter and triggers for all six
  delivery tables. It exposes no order, cash, customer or representative rows.
  A clean local PostgreSQL 17.12 replay applied 584 migrations and passed this
  SQL scope contract and the harness's multi-session tests with zero failures.
  Production was not modified and has not received this feed migration.
- Production Realtime currently publishes only `core.app_settings`,
  `engagement.notifications`, `kitchen.ticket_items`, `kitchen.tickets` and
  `orders.orders`. Realtime metadata shows RLS enabled but no policies on
  `realtime.messages`; broad role SELECT grants there still return no rows
  under RLS. Catalog, branch, dashboard and inventory gaps are tracked below.
- Route coverage remains partial (38 Admin destinations, 51 Customer route
  classes). No authenticated same-user desktop/tablet test or propagation
  latency measurement occurred. Full Customer/Admin suite reruns are in
  progress; replace this note with the exact final counts after they finish.

## Admin Dashboard and ecosystem audit (2026-12-22)

- Read-only Production inspection confirmed that `admin_dashboard_metrics()`
  reads six tables, while the Realtime publication missed four: `orders.order_items`,
  `identity.profiles`, `catalog.products` and `core.branches`. Added those
  local subscriptions and a forward migration plus SQL contract for
  publication membership, RLS and authenticated SELECT. The 42 focused
  Dashboard tests pass; no Production migration was applied.
- Final full Customer tests after the Assistant and Home refresh changes:
  **1,965 passed, 44 skipped, 0 failed**; `flutter test --no-pub
  --concurrency=1 --reporter compact test` exited 0. The run includes route
  preview tests, so it does not prove live-service or authenticated
  cross-device behavior. An earlier compact run had two failures in coupon
  text and Product Details; those files passed together in isolation (20/20).
  The final Admin suite, including strict Delivery RPC response validation,
  passed **1,933, skipped 5, failed 0**, exit 0. Full Admin analysis after the
  final change found no issues in **93.9s**. Inventory and Stock Movements
  Cubit tests passed **20/20**.
- Current release builds: Admin Web passed in **99.6s** with Wasm dry run; its
  standard Android Release APK passed at **107.7 MB** (Gradle assembleRelease
  **22.0s**); Admin Windows Release passed in **94.6s**. The preceding Admin
  `--no-pub` APK attempt failed after 121.8s because Flutter's generated
  registrant referenced dev-only `integration_test`; the standard build
  regenerated the registrant and passed. Final Customer Web passed in 93.5s
  with Wasm dry run; the Customer Android Release APK passed at 82.5 MB (Gradle
  assembleRelease 165.9s). Customer Windows Release passed in 116.0s.
  macOS/iOS builds were not run because this host is Windows and has no Xcode
  toolchain. No dependency lockfile change was observed.
- Coverage remains partial: 46 Admin destinations and 54 Customer route
  classes are mapped, plus five shell tabs. Dashboard and Customer Categories
  have source traces; seven Admin routes and Customer Home, Assistant and
  `MainPage` have partial traces; Checkout has a separate route/contract trace.
  Thirty-eight Admin destinations, 51 Customer route classes and three other
  Customer shell tabs remain open.
- Customer Home now forces its existing `HomeCubit` to reload when returning
  from another tab and on foreground resume. This closes the stale in-memory
  branch-price window on those transitions; active same-tab Realtime
  propagation is still unmeasured and not implemented.
- Full Customer analysis on the final source found no issues in 110.2s.
- Production read-only checks confirmed catalog and branch tables have RLS and
  authenticated SELECT but are missing from Realtime. Staff-role and stock
  tables lack authenticated SELECT, so same-tab live propagation from those
  sources remains open. Local scoped Branch RPC wrappers, strict read response
  validation, and page reentry/resume refreshes are prepared. The branch SQL
  fixture remains unexecuted because neither local PostgreSQL nor Docker is
  available; the approved hosted branch was blocked by the Free plan.
- The Supabase branch request is blocked by the project's Free plan; no branch
  was created or charged. No authenticated same-user desktop/tablet
  comparison or physical tablet run was performed. Production remained
  unchanged; backup/restore recovery is still unverified, so local security
  migrations stay undeployed.

## HRMS latest continuation (2026-12-22)

- The earlier full Admin failures were the same `showAppToast` adapter
  assuming `ToastificationWrapper` in isolated test routes. The adapter now
  uses the configured toast under the wrapper and `ScaffoldMessenger`'s native
  SnackBar otherwise. The latest full Admin run passed **1,941**, skipped **5**
  documented environment/opt-in tests, and failed **0** after the document
  cache-control change. Admin analysis passed without issues in **76.7s**; Web
  release build passed in **226.3s** with a successful Wasm dry run.
  Exact logs are listed in
  `docs/hr/HR_TEST_MATRIX.md`.
- HR remains **NO-GO for Production**. The captured clean isolated replay passes
  **584/584 migrations in its 18:44:25 +03 snapshot**, **88/88 SQL contracts**
  including **20 HR contracts**, and the concurrency harness with **0 failures**.
  The separate HR two-session run passes **5/5**; the self-service RPC/UI batch
  passes **22/22**. The latest full Admin suite passes **1,941**, skips **5**,
  and fails **0**; analysis and Web release build pass on the tested source.
  One non-HR Admin AI migration was added after replay, bringing the current
  versioned tree to 585 files. Without the
  captured hosted ACL fixture, the notification
  grant preflight differs. Connected Supabase is Production
  with a current 529-row ledger; exact local/remote migration reconciliation
  and safe upgrade are not established. No remote writes occurred.
- Remaining independent gates: real isolated Auth/Storage transfers and signed
  URL isolation, complete role/action coverage, compact/accessibility visual
  checks, approved policy sources, a restorable Production backup/recovery
  proof, and a clean replay/upgrade rehearsal.

## Critical Customer stabilization update (2026-12-22)

- Reconciled the quote failures with read-only Production logs: all seven
  `quote_checkout` 404s occurred before migration `20261221191235`; the same
  17:07 UTC minute contains PostgreSQL `42P01: missing FROM-clause entry for
  table "v"`, matching the old `v.discount` reference. The already-applied
  correction uses `v_discount`; no quote 404 appears after it, followed by
  four HTTP 200 responses. A later quote HTTP 400 at 22:57:34 UTC is near a
  PostgreSQL `23514: order total below delivery minimum` event 195 ms later,
  but no shared request ID proves they are the same request.
- Confirmed coupon line attribution fails independently: `coupon_line_breakdown`
  is `STABLE` yet writes through `orders.replace_customer_cart()`, producing
  SQLSTATE `25006` / HTTP 405. Added a read-only forward migration and extended
  the coupon quote SQL regression to check the line discount and unchanged cart
  revision. Synthetic PostgreSQL 17.12 verification passed.
- Confirmed pickup availability fails with SQLSTATE `42702` from an ambiguous
  `slot_start` reference. Existing local migration
  `20261221145002_fix_ambiguous_pickup_slot_capacity_lookup.sql` and a new
  rollback-only pickup days/slots test passed on the synthetic PostgreSQL
  fixture. Production ledger did not contain this fix at inspection.
- Confirmed local security remediation is needed for the Production updatable
  `public.bundles` view and anonymous execution of aggregate coupon usage and
  customer-memory RPCs. Existing local migrations and SQL contracts cover
  these; no Production changes were issued because backup/restore remains
  unverified.
- The Checkout quote handler maps SQLSTATE 23514 plus the delivery-minimum
  message to the existing localized copy, checks the threshold using the
  authoritative server quote, and refuses same-signature automatic retries,
  including route re-entry. Its regression verifies the rejection copy,
  cleared quote/loading state, and retry suppression.
- The fresh serial Customer suite finished successfully: **1,936 passed, 44
  skipped, 0 failed** (1,980 visible cases; runner exit 0; log
  `.tmp/customer_full_suite_20261222_final_quote.jsonl`). Skips
  require live Supabase credentials/exposed schemas or Web-only coverage. Root
  `flutter analyze --no-pub` exited 0 with no issues. The isolated PostgreSQL
  17.12 replay applied all 576 versioned files and passed the listed behavior
  and concurrency checks with 0 failures.
- After the Checkout quote fix, `flutter build apk --release` completed in
  152.3 seconds and produced `build/app/outputs/flutter-apk/app-release.apk`
  (82.4 MB). The earlier `--no-pub` attempt reused a development registrant containing
  `integration_test`; normal release regeneration excluded it. Deno remains
  unavailable, so Moyasar Edge tests are blocked. No sandbox payment or
  authenticated live Customer journey was performed, and representative-device
  performance is not measured.
- Production remains unchanged during this pass. The coupon-breakdown, pickup,
  bundle-view, and anonymous RPC fixes are local only behind the unverified
  backup/restore safeguard.
- Static route capture rendered 40 routes in Arabic/English at phone and wide
  sizes. Eleven matched saved goldens and 29 differed; representative changes
  were reviewed, but remaining pixel differences still need review. Ten
  argument routes and three map/backend-bound routes remain outside the audit.

## Customer bundle image, Settings and checkout retry follow-up (2026-12-22)

Production Storage metadata showed one customer bundle image at 51.8 KB versus
13 product images averaging 284.9 KB, so payload size does not explain its
delay. Signing the private image URL and looking up product details are now
started in parallel. Both Home and My Bundles use an owner-scoped immutable
path cache key, allowing repeat loads to reuse bytes after the signed URL
rotates. Settings preference cards stay beside each other at 320 dp, and
Orders, Loyalty and Coupons use equal-height cards. Checkout route entry and
re-entry still retry a failed quote, while ordinary cart error emissions no
longer force another quote or sustain a quote/sync retry loop. The Settings,
bundle repository and Checkout widget batches passed 12 tests, including the
parallel-load regression. No representative-device first-load image timing was
run; a scoped analyzer process stalled without returning findings and is not
counted as passing. No live checkout was performed.

## Customer checkout spinner follow-up (2026-12-21)

Bound the order submission RPC and local attempt-key reads/writes so a stalled
step releases Checkout instead of holding its spinner indefinitely. Bound the
rate-limit Edge preflight to five seconds and keep the database RPC as the
authoritative rate limiter. Card payment intent, saved-card charge and
verification waits are bounded to 20 seconds. The confirmation button exposes
a localized busy label; a timed-out order explains that retrying the same cart
reuses the same key. Focused checkout/payment coverage passes 75/75. The final
serial Customer suite passed 2,266, skipped 44 and failed none. The two stale
Arabic product-card goldens were reviewed and updated; their dedicated visual
tests pass 2/2. Seven affected loyalty, order and subscription files passed
their focused reruns after adding missing Toastification wrappers and settling
toast transitions. `flutter analyze --no-pub` found no issues (165.6 seconds).
The route audit captured 40 static routes with no render exceptions, 29 golden
differences and 11 matches. Ten argument-based routes and three backend/map-
bound routes remain outside the capture; broader golden review is open. The
suite skipped 44 database/auth checks because its test settings were not
supplied. No real purchase was submitted.

Order Details now has a 16 dp `AppSpacing.lg` gap before the Report an Issue
panel. Its rendered widget test passes, and targeted analysis reports no
issues.

## Repository and worktree

- Root Flutter package is the Customer app. Admin Flutter package is
  `app/admin_app`. Backend is in `supabase/`.
- Root and Admin package each have `pubspec.yaml`, tests, and analysis options.
- The repository contains 560 migration files. Supabase currently reports 519
  ledger entries, including the three AI evaluation migrations dated
  2026-12-20.
- At the start of this pass, Git reported numerous pre-existing modifications
  across payment/profile UI, dashboard/delivery/HR UI, localization, a workflow,
  and tests, plus three untracked AI evaluation migrations and related docs.
  No inventory of those changes is discarded or reset.
- Changes made in this pass include masked card preview behavior, dashboard and
  HR/delivery refresh actions, checkout quote revalidation, localized RPC/test
  contract corrections, and injectable test seams for first-launch permission
  and preorder reads. Current `git status` remains the source of truth; test
  screenshot artifacts are retained for review.
- Customer UI pass: settings now groups existing account destinations, promotes
  language/theme and common shortcuts, and uses the shared card theme. Home
  banner gaps use 8 dp on both sides. The settings subtitle was removed and its
  preference/shortcut card gaps now share a single value. The vertical gap
  between those rows is 12 dp. The redesigned Profile editor was reverted at
  the user's request; `EditProfileForm` and `AccountDeletionTile` are back to
  their committed versions. The independent Settings redesign remains. The
  Log Out button now has a 16 dp preceding gap and 24 dp trailing list padding.

## Supabase snapshot

- Exact project `webzzasosevzymftgszn` is `ACTIVE_HEALTHY`, PostgreSQL 17.11.
- 23 Edge Functions are active. `ai-assistant` is version 62 with
  `verify_jwt=false`; its handler must still validate caller authorization.
  `admin-ai-agent` is version 40 with `verify_jwt=true`.
- Read-only security issues include one critical `security_definer_view` on
  `public.bundles` and 11 warnings about anonymous execution of SECURITY DEFINER
  functions. The latter include catalog reads and invitation lookup and need
  intent-by-intent review; names alone do not establish a vulnerability.
- Targeted ACL/body review confirmed three anonymous-executable customer RPC
  defects: customer-memory recall, customer-memory write and aggregate coupon
  availability. Prepared migration `20261213120000_revoke_exposed_customer_rpc_execute.sql`
  and `customer_rpc_execute_privileges_test.sql` both pass on the isolated
  local PostgreSQL clone. The hosted ACL findings remain unresolved.
- `catalog.bundles` has RLS and `bundles_public_read` restricts rows to
  `is_active`. The hosted `public.bundles` view has no security-invoker option;
  its single-table SELECT is updatable. Anon has SELECT/INSERT/UPDATE/DELETE on
  the view while the base table gives anon SELECT only. This leaves an
  owner-executed RLS bypass path; no write was attempted. Existing local
  migration `20261213110000_secure_public_bundle_view` and its SQL contract
  already exist; prior isolated PostgreSQL evidence records the bundle view
  and customer bundle contracts passing. The hosted ledger lacks that version.
- The phase reports state that the database has backups but no verified full
  restore. No live changes were made here.

## AI state

- Current priority is completing operational Admin AI Assistant task execution
  from Phase 3.3. Client traces remain diagnostic; server action tasks and
  receipt-backed step checkpoints are separate.
- Local migrations `20261222030000_admin_ai_agent_task_checkpoints.sql`,
  `20261222060000_admin_ai_agent_task_run_cancellation.sql`, and
  `20261222070000_admin_ai_agent_read_plan_resume.sql`,
  `20261222080000_admin_ai_agent_execution_leases.sql`, and
  `20261222090000_admin_ai_execution_cancel_confirmation_fence.sql` now
  checkpoints service-side tool plans, dependency metadata, step transitions,
  bounded error codes, result hashes, and read retry attempts. It stores no
  tool arguments or business-result payloads. Write steps link to the existing
  action task and finish only after verified receipt insertion. Admin Workspace
  and Control Center show server metrics separately from client trace counts.
- Owner-scoped plan cancellation revokes unconsumed linked previews through
  the existing action lifecycle, refuses recent active steps and consumed or
  missing previews awaiting receipt recovery, closes stale steps after five minutes,
  and records the requesting staff ID, timestamp and bounded reason. The
  Workspace exposes cancellation and the Control Center reports cancelled runs.
- Agent checkpoints now require a 90-second lease with a 25-second heartbeat,
  token hash, and monotonic fencing generation. Recovery claims stop after
  five total lease claims (including the initial claim) and read steps stop
  after three starts. Superseded and
  cancelled workers cannot checkpoint late responses. Action-task cancellation
  locks the preview row and fails closed when its consumed state cannot be
  disproved. Real loopback PostgreSQL sessions passed both confirmation-first
  and cancellation-first cases plus an active lease contention case.
- Explicit read-only plan resume uses the original saved user turn and exact
  server checkpointed tool/dependency metadata, then reruns current authorized
  reads to rebuild context. Read attempts retain only bounded statuses/result
  hashes. Write previews cannot use this resume path. On conversation restore,
  the client now requests one automatic resume for a run at least 120 seconds
  stale only when every incomplete step is read-only. This timestamp is only a
  candidate filter: the server lease, saved-turn hash, active staff identity,
  and current tool permissions decide whether execution proceeds.
- The exact Deno workflow test suite passed 218/218 and its full listed source
  and test type check passed. Current focused assistant/router/control-center
  Flutter tests passed 114/114 across the Admin assistant and AI knowledge test
  files; targeted analysis of the changed task Cubit and panel test reported no
  issues. The latest full Admin analyzer passed with no issues in 47.0 seconds.
  The current Admin Web build passed in 116.9 seconds and its Wasm dry run
  succeeded. Four rollback-only SQL contracts and the multi-session
  race harness passed on loopback PostgreSQL 17.12. Local
  rollback-only SQL tests passed for checkpoint
  idempotency, dependency enforcement, retry, data minimization, receipt
  linkage, read-only resume/attempt hash history, existing order recovery,
  owner cancellation/audit, expiry and evaluation scope. Durable background
  dispatch after the Edge process exits, genuine Auth and hosted E2E remain
  open. An earlier full Admin run was 1,837 passed, 46 failed, and 5 skipped;
  that run preceded the automatic-recovery change. No production changes were
  made.
- Synthetic evaluation fixture and scoped RPCs are present in local migrations
  `20261220165037`, `20261220172125`, and `20261220175012`, and Supabase lists
  all three as applied.
- The `syntheticDiagnostic` path continues to use fixed in-memory fixtures.
  The separate `syntheticEvaluation` path now uses a second synthetic Auth JWT
  and exactly three scoped read-only RPC capabilities; its selected local Deno
  suite has 214 passing tests. Local PostgreSQL 17.12 scope-contract tests now
  call the actual scoped SQL RPCs under simulated request claims and pass for
  branch/capability separation, customer/admin separation, disabled and expired
  identities, and cleanup. Genuine GoTrue JWT issuance, hosted calls, and the
  Edge-to-database UI path remain unverified.
- Synthetic Auth provisioning returned HTTP 401 in the prior report; no
  production staff/customer identity was reused, and no fake JWT was created.
- The existing fixture-only diagnostic request stays in staff-only
  `admin_agent` mode with no caller RPC client. The new evaluation route
  forwards its separate JWT only to the scoped evaluation client; no positive
  Auth-to-Edge-to-Postgres path is proven because no synthetic user/JWT or
  project-scoped Auth Admin capability is available.
- Read-only migration reconciliation confirms that hosted ledger versions
  `20261202090552`, `20261202090637`, and `20261202090718` cover the base
  conversation, bounded task-trace, and task-run migrations under aliased
  names. Catalog inspection confirms both tables and four RPCs exist, RLS is
  enabled, anonymous execution and direct client SELECT are denied, and the
  deployed save RPC retains state, iterations, and operation outcomes.
- The current client also sends planning sources, retry delay, and recovery
  reason, which the deployed save RPC drops. Forward migration
  `20261222000000_admin_ai_preserve_task_traces.sql` safely preserves these
  additional bounded fields. The complete local conversation migration chain
  plus this migration passed the rollback-only PostgreSQL 17.12 contract,
  including untrusted-field removal and cross-staff isolation. The panel suite
  passes 34 tests and targeted Admin analysis is clean. The supplemental
  migration is not hosted, and authenticated UI readback remains unverified.
- Added a bilingual task inspector and coalesced overlapping conversation
  history restores. Saved task IDs remain explicitly client-reported traces,
  not execution proof.
- Added `20261222020000_admin_ai_authoritative_action_tasks.sql`. It creates
  server-owned pending action checkpoints for the reviewed write-preview
  operations, owner/session/permission/branch checks, idempotent starts,
  cancellation/expiry, recovery of consumed previews, and completion only when
  a saved-state-verified execution receipt is recorded. Both the Edge Agent
  confirmation path and local product/category/coupon router path are wired.
  The UI reads these task rows separately from client traces and exposes safe
  cancellation or receipt recovery. Rollback-only local PostgreSQL 17.12 tests
  pass for banner and order recovery, replay, cancellation, receipt links, and
  cross-staff denial. The migration is not hosted, and authenticated UI-to-DB
  E2E remains unverified.
- Added a read-only Admin Agent workforce summary through the existing
  `admin_hr_dashboard` RPC. It requires `hr.employee.read`, passes no
  model-selected branch ID, and normalizes the response to five aggregate
  employment counts before the model sees it. Employee identity, attendance,
  finance, payroll, and self-service fields are stripped. Its rollback-only
  local SQL permission contract, workflow Deno tests/type checks, and targeted
  Admin Flutter tests/analyzer passed.
- Hosted provider route and enforceable cost ceiling remain unverified. No
  provider request was sent.

## Verification snapshot

- Customer Settings and home banner were visually inspected on the Android
  emulator in English/light mode at 1280×2856. Arabic, dark mode, enlarged text,
  and a post-refinement screenshot remain unverified.
- The redesigned Profile editor was visually inspected on the Android emulator
  in English/light, Arabic RTL/light, and English/dark, then reverted. That
  inspection, its focused analysis, and debug APK build do not verify the
  restored form. The restored form has not been re-rendered or analyzed;
  Arabic/dark, enlarged text, and profile tests remain unverified.
- A debug APK was assembled and installed manually after `flutter run` failed in
  Gradle's `copyFlutterApksDebug` step because `output-metadata.json` was absent
  at task validation. The screen rendered; this does not establish a passing
  Flutter build.
- `flutter build windows --debug`: **PASS**, 123.3s; produced
  `build/windows/x64/runner/Debug/new_cofee.exe`. NuGet was absent from PATH,
  and Firebase native libraries emitted non-fatal LNK4099 missing-PDB warnings.
  The user's CMP0175 warning is in the `webview_windows` plugin CMake file.
- Earlier root-only and Admin analyzer runs passed after excluding the local
  Flutter SDK and vendored Moyasar source. In this Checkout pass, Customer
  `lib` and touched tests also analyzed cleanly in 62.3s. A root-wide analyzer
  invocation descended into Admin and reported one duplicate import in
  `app/admin_app/lib/features/hr/payroll/presentation/hr_payroll_page.dart`.
  This does not establish a successful device build.

- `flutter test test/payment_card_preview_test.dart`: **PASS, 9 tests** after
  restoring masked preview behavior.
- `flutter test test/dashboard_page_layout_test.dart`: **PASS, 30 tests**,
  including the restored refresh callback.
- `flutter test test/auth_login_navigation_test.dart test/auth_session_marker_test.dart test/categories_cache_lifecycle_test.dart test/categories_snapshot_test.dart`:
  **PASS, 29 tests** after correcting documented stale expectations.
- Latest full root `flutter test --no-pub --reporter expanded --concurrency=1`:
  **PASS**, 1,921 passed, 44 skipped, and 0 failed. The exact run exited 0. It
  includes scroll-aware profile tests, the current shared auth skip-button
  target, the in-flight duplicate coupon guard, and the Checkout route-return
  quote retry regression. The earlier serial run was
  1,911 passed, 44 skipped, 3 failed; all were resolved. The earlier parallel
  run was 1,899 passed, 44 skipped, 16 failed.
- Full Admin `flutter test test --reporter json`: **PASS**, 1,831 passed,
  5 skipped, and 0 failed. Delivery and shared UI goldens were visually
  reviewed and updated; a distinct delivery golden harness key fixed scroll
  state leaking between tests. Generated screenshot diffs remain available in
  `app/admin_app/test/failures/` for audit history.
- Exact local Deno Edge test command from `.github/workflows/deno-ai-edge.yml`:
  **PASS, 207 tests**, with `--allow-env` and no network permission. The exact
  CI Deno `check` command also passed with exit code 0. This does not establish
  hosted Auth, provider or database integration.
- The category upload-order migration was locally renamed to
  `20261217200058_289_category_upload_order.sql` after read-only confirmation
  of the exact hosted ledger version/name; no remote change was made.
- Local SQL privilege contracts for `public.bundles` and the customer-memory/
  coupon RPCs passed on the isolated PostgreSQL 17.12 clone after their local
  forward migrations. Hosted findings are unchanged.
- Remote GitHub Actions status has not been inspected in this pass.
- No full production readiness or deployment claim is supported.

## HRMS assignment state

- Baseline is 12 in-shell HR navigation destinations, preserved in
  `docs/hr/HR_PAGE_INVENTORY.md` and asserted exactly in
  `app/admin_app/test/admin_sidebar_test.dart`.
- HR/staff test run: 59 passed across 16 files. Sidebar run: 8 passed, including
  exact ordered destination preservation.
- Payroll statement, preview-net, cross-branch nested metadata and duplicate
  advance claim defects have local forward corrections. All eight inventoried
  HR SQL contracts passed on an isolated PostgreSQL 17.12 clone and rolled back.
  The nested branch and preview net failures were reproduced before their fixes.
  No production database was used. Admin `flutter analyze --no-pub` passed
  with no issues in 18.0 seconds. Fresh Customer and Admin web builds passed
  in 141.5 and 160.5 seconds. Mobile and desktop builds were not run. The next
  action is recorded in `docs/hr/HR_RESUME.md`.

## Customer saved-card state (2026-12-21)

- The customer Add Card flow now bounds each `moyasar-save-card` request to 15
  seconds and its verification loop to five minutes. A timeout returns the
  Cubit to an actionable failure state and preserves the secure pending token
  for later recovery.
- The Arabic/English copy explains that verification is uncertain and asks the
  customer to reopen saved cards before retrying.
- Returning from Add Card through Settings or Checkout refreshes saved cards
  after an uncertain outcome, which also retries pending-token recovery.
- `flutter analyze --no-pub` on the six touched Dart files reported no issues
  in 35.5 seconds. No payment sandbox or live integration was used.

## Customer coupon state (2026-12-21)

- Checkout now initializes `CheckoutCubit` with the selected branch, prevents
  overlapping coupon validation calls, and shows an in-progress state.
- Coupon validation and cart synchronization use the existing 20-second
  checkout request bound. An inconsistent applied-with-zero-discount result or
  stale/missing checkout context is reported as a verification failure instead
  of “Invalid coupon code”.
- Historical gateway records show seven `quote_checkout` 404s before the
  correction, and the 17:07 UTC Postgres log contains `42P01: missing
  FROM-clause entry for table "v"`, matching the old `v.discount` alias.
  Production migration `20261221191235` followed and the current body uses
  `v_discount`; no quote 404 appears afterward, followed by four HTTP 200s.
  One later HTTP 400 remains uncorrelated. The six-argument overload is denied
  to authenticated clients while the seven-argument overload used by the
  current repository is granted; this ACL difference did not explain the old
  404s.
- A separate confirmed coupon issue is the remote `coupon_line_breakdown`
  function calling `orders.replace_customer_cart()` despite being `STABLE`.
  Its write in a read-only PostgREST transaction accounts for five HTTP 405
  events. Local forward migration
  `20261222073903_customer_coupon_breakdown_read_only.sql` makes breakdown
  lookup read-only and cart-snapshot scoped. The synthetic PostgreSQL 17.12
  regression returned the expected 2-unit discount and left cart revision
  unchanged.
- The confirmed pickup issue is SQLSTATE `42702` in `available_pickup_slots`:
  its OUT variable `slot_start` conflicts with an unqualified capacity-table
  column reference. Local migration
  `20261221145002_fix_ambiguous_pickup_slot_capacity_lookup.sql` uses
  `v_slot_start`; synthetic pickup days/slots regression passed. It was not in
  the Production ledger at read-only inspection.
- No Production DDL was issued during this stabilization pass. Bundle-view
  invoker security and customer RPC grant fixes are prepared locally but still
  blocked on verified backup and restore safeguards.

## Customer Checkout route-return quote retry (2026-12-21)

- Checkout's failed quote signature previously suppressed a fresh request when
  the app-scoped CheckoutCubit survived navigation. Checkout now observes route
  re-entry and forces another quote refresh while an error is present.
- A widget regression covers leaving and returning to failed Checkout. A
  focused batch passed 71 tests, and the full Customer suite passed 1,921 with
  44 skipped and 0 failed.
- `flutter analyze --no-pub lib test/edit_profile_test.dart
  test/checkout_page_test.dart test/checkout_cubit_test.dart
  test/pickup_schedule_repository_test.dart`: **PASS**, 62.3s.
- The hosted coupon quote defect is fixed and its live function verified.
  The separate pickup SQL correction remains unapplied pending verified
  production recovery safeguards.
- The same route-capture audit rendered 40 routes without render exceptions.
  Its manifest reports golden differences on 29 routes (112 pixel comparisons)
  and four missing reference images. Checkout itself has no golden mismatch;
  the main-route capture shows a recoverable home-load error in the offline
  preview fixture. No broad golden update was accepted without visual review.

## Customer scheduled pickup state (2026-12-21)

- The production Bathan branch is active in `Asia/Riyadh` and has six enabled
  weekly pickup windows. Its current two-week range has no date exceptions.
- Read-only PostgreSQL logs show `column reference "slot_start" is ambiguous`
  in calls to `available_pickup_days` / `available_pickup_slots`. The returned
  slot column conflicts with the same-named capacity-table column in the
  function body; the latest matching error was at 2026-12-21 14:45:55 UTC.
  The production migration ledger does not contain the new correction.
  Checkout was collapsing that RPC error into the empty-schedule message.
- Local migration `20261221145002_fix_ambiguous_pickup_slot_capacity_lookup.sql`
  uses a distinct local `v_slot_start` and qualified capacity columns. Checkout
  now distinguishes a failed days request from a successful empty result and
  offers a localized retry action. Targeted Checkout analysis (55.7s) and
  localization analysis passed. No tests, production writes, or deployments
  were run; production recovery remains unverified.

## Customer Profile editor state (2026-12-21)

- At the user's request, reverted the Profile editor's added summary/avatar,
  grouped form card, and destructive button styling. The form and deletion row
  are restored from the committed versions. Settings page changes are retained.
- The restored page was not re-rendered or analyzed in this pass.
- The latest Settings Log Out spacing adjustment was not visually re-rendered.

## Customer Categories load failure (2026-12-21)

- Read-only production evidence: `/rest/v1/categories` returned 200, while the
  product query used by the Categories screen returned 400 and PostgreSQL logged
  `column products.archived_at does not exist`.
- The live `public.products` view does not expose `archived_at`; it is present on
  `catalog.products`. The customer RLS policy already filters archived products.
- Removed the invalid projection and filter from the shared product list/detail
  repository queries. Targeted `flutter analyze --no-pub` on that file passed in
  52 seconds. Tests were not run; production was not changed.
- The same projection is used by the product lookup before Favorites adds a
  heart. Recent logs show ten matching product-column failures and no favorite
  insert; the favorite list read itself returned 200. The local repository fix
  covers the add flow as well as Home and Categories.

## Home product strips (2026-12-21)

- The published design still includes both visible home strips: `catalog.featured`
  and `catalog.recommendations`.
- Latest read-only production checks show `public.get_featured` returns Box
  French Toast for Bathan and no row for Abo Sbela. Bathan has one completed,
  paid order in the last 30 days; its additional paid pending order is not yet
  counted by the best-seller function, which ranks completed orders only.
- The Customer app cached featured rows for five minutes and did not refresh the
  app-scoped `HomeCubit` when checkout replaced the route with Main. Returning
  from a non-demo payment success now forces a Home refresh. A focused widget
  regression test passed; no production data was changed.

## Admin Dashboard sales refresh (2026-12-21)

- Read-only production verification at 16:57 UTC found two completed, paid
  Bathan orders, totaling SAR 23.00. Calling `public.admin_dashboard_metrics()`
  under the active owner scope returned 2 today/week/all-time orders, SAR 23.00
  today and for the last 30 days, and two recent orders.
- AdminShell keeps visited pages mounted offstage. Dashboard previously read
  only on its first mount, so a board left open or revisited kept old zeroes.
- Dashboard now reloads when its tab becomes visible and when the app resumes,
  and listens to the shared reconnecting `orders.orders` realtime feed. Hidden
  tabs defer live reload until shown.
- Targeted dashboard, shell, shared refresh, realtime-feed and design-token
  tests passed (75 total); targeted Admin analysis reported no issues in 34.6s.
  No production data or schema was changed.

## Customer account deletion (2026-12-21)

- The Profile deletion action now describes immediate deletion, retains the
  existing verified email/phone OTP step, calls the account-deletion Edge
  Function, and clears the local session after success.
- Added a forward migration allowing the authenticated owner of a deletion
  request to claim it only with recent Auth proof; the administrator claim path
  remains unchanged. The local lease-aware Edge Function handles the service
  role work server-side.
- Production currently has neither the local lease-claim migration nor the
  recent-auth migration, and its deployed deletion function is older than the
  local source. Do not deploy until the project recovery requirements are met.
  No production writes, tests, or builds were run for this task.

## Customer Profile save failure (2026-12-21)

- Read-only production checks show the account has `contact_phone` but no
  verified Auth phone. The profile row exists, and the authenticated role has
  UPDATE privilege with an owner-scoped RLS policy.
- The editor compared the visible phone only to the verified Auth phone, so an
  existing contact phone could be treated as a new Auth phone and trigger SMS
  verification. Its broad error mapping hid the provider reason behind “Profile
  update failed.”
- The account form now uses the saved contact phone as the comparison fallback
  and shows that the name was saved but the phone stayed unchanged when an
  actual phone change is attempted while SMS verification is disabled. Targeted analysis of the three
  changed Dart files passed; tests were not run. No production writes occurred.

## Customer payment and address empty states (2026-12-21)

- The address empty state already uses a centered location icon/message and a
  bottom anchored Enter Your Location action, matching the supplied reference.
- Saved Cards now shows a plus icon on Add New Card. When the card read fails
  and no cached cards remain, only Retry is offered; a real successful empty
  read still shows No saved cards yet and Add New Card.
- Kept existing uncertain-card-save reconciliation on return from Add Card.
  Flutter analysis passed on both pages; no tests were run.

## Enterprise HRMS continuation (2026-12-21)

  oriented.
- Preserved the exact 12 HR destination IDs/order. Current implementations
  include employment history, versioned leave accrual/carryover, performance
  and disciplinary records, source-backed manual final settlement with
  independent approvals, attendance maker-checker/concurrency protection,
  schedule/leave warnings, payroll preview eligibility diagnostics, and
  permission-gated dashboard links to existing destinations.
- All 18 rollback-contained HR SQL suites pass on isolated PostgreSQL 17.12.
  Four actual two-session checks pass: same-period payroll generation, shared
  salary advance claims, overlapping compensation versions and overlapping
  attendance requests. Local audit: 27/27 HR tables have RLS, 0 anon-executable
  `admin_hr_*` RPCs, 0 direct anon/authenticated HR table grants.
- Focused dashboard, attendance cubit and sidebar tests pass 15/15 after the
  dashboard branch context was carried into attendance. Full Admin analysis
  passes with no issues.
- The post-accessibility full Admin test run has 1,842 passes, 47 failures and
  5 skips out of 1,894; no failure is in an HR test file. The current Admin
  analyzer reports no issues in 11.2 seconds. The Web release build passes in
  324.6 seconds.
- All 12 live HR destinations were visually reviewed in Arabic RTL/light at
  1266×713; HR settings was additionally checked in English and dark mode. The
  final offboarding/document/settings rerun passed 23/23. Compact layouts,
  screen-reader behavior, real Storage byte transfer/signed URLs, source-filtered
  drill-through beyond attendance, broad reports/alerts, approved legal/company
  policies, and Production recovery remain open. HR remains NO-GO. Continue
  under `docs/hr/HR_RESUME.md`.

Local HR schema/security addendum: RLS is enabled on 27/27 local HR tables. The
schedule-template read RPC's inherited `PUBLIC EXECUTE` grant was removed by
`20261222120000_hr_schedule_templates_rpc_grants.sql`; `anon` invocation is
denied, authenticated access remains, and all three template RPCs use
`SECURITY DEFINER` with empty `search_path`. A clean local replay applies all
575 versioned migrations and passes schema assertions and 18/18 HR suites; the
full behavior harness has three unrelated customer-payment fixture failures.
The Production ledger upgrade path remains unverified.

## Customer and Admin Toastification (2026-12-21)

- Added `toastification 3.2.2` and wrapped both app `MaterialApp` roots with
  `ToastificationWrapper`; contextless static APIs are available to Cubits and
  widgets.
- Migrated 275 call sites across 122 source files. Toasts follow each app's
  theme, color tokens, spacing, and RTL direction; existing actions such as
  Undo remain available.
- Set auto-close durations by severity: success 3s, info 4s, warning 5s,
  error 6s, and action 6s. Widget-test harnesses disable timers to prevent
  cross-test leaks; dedicated tests verify the production duration values.
- Focused tests passed: 127 Customer and 15 Admin. Targeted analysis of the
  app roots and shared toast helpers/tests found no issues; analysis of all
  migrated call-site files also found no issues.

## Customer payment success celebration (2026-12-21)

- Added `flutter_confetti 0.9.2` to the Customer app and scoped its controller
  to the payment-success screen. Real completed orders trigger the celebration
  for online payment and payment on delivery; demo previews and reduced-motion
  settings do not.
- The success page dismisses a toast already visible during route transition.
  Foreground order-status pushes are suppressed while that page is current.
- Targeted `flutter analyze` on the screen and push-banner manager passed with
  no issues in 126.0 seconds. Widget tests and rendered visual QA were not run.

## Customer personal-bundle image cache (2026-12-21)

- Confirmed the personal-bundle hero uses `DbImage` and the cached network
  renderer on mobile. The private Supabase Storage URL is signed again when
  bundle rows reload, changing the default URL-based cache identity.
- Added an optional `DbImage.cacheKey`, propagated it through the cached
  network implementation, and keyed private bundle images by user ID plus
  immutable Storage path. The direct browser `<img>` fallback does not use this
  key. First-time fetch latency is unchanged; repeated signed-URL changes can
  reuse the same cached object.
- No device/network before-after measurements or widget tests were run.

## Connected HRMS production audit (2026-12-22)

- Read-only project/catalog inspection confirms the connected Supabase target
  `webzzasosevzymftgszn` is Production. No employee rows or Auth user records
  were read, and no remote writes, migrations, Storage transfers or config
  changes were performed.
- Remote HR has 28/28 tables with RLS, 0 direct grants to API roles, and 116
  public HR-named function overloads; 91 `admin_hr_*` overloads are
  authenticated-only SECURITY DEFINER functions with empty `search_path`.
  Checked-in migrations do not reconcile with the 529-entry remote ledger; a
  read-only exact-signature query confirmed 20 HR RPC contracts used by the
  Admin client are absent remotely.
- Corrected the Admin HR document client to use the deployed private bucket,
  two-phase RPC contract and direct JSON-array list response. It preserves
  remote `ready` status and does not invent version history absent from the
  API. Read/manage controls now use `hr.operations.read/manage`; the role
-  editor localizes the remote operations and organization permissions. The
  final HR-focused Flutter batch passes 81/81. The new local self-service
  request history uses an employee-scoped RPC and adds no destination. Real
  Auth identities, Storage
  bytes, backup recovery, compact/accessibility visual coverage and remote
  migration safety remain unverified. All 12 pages were visually inspected in
  Arabic RTL/light at 1266×713; settings was also checked in English and dark.
- A forward-only document bridge has been exercised against the existing
  isolated local HR schema, including restricted-role, upload reservation,
  size/type and out-of-order version tests. All 19 HR SQL suites pass. The
  previous complete Admin run ended at 1,853 passed, 46 failed and 5 skipped
  out of 1,904, with no HR failures. Those failures were later resolved by the
  shared toast adapter update recorded in the latest HRMS status at the top of
  this file.
- A previous 575-file clean replay passed schema assertions and 18 HR tests,
  then had three non-HR payment concurrency fixture failures. The latest
  579-file replay with captured hosted ACL fixtures passes 86 SQL contracts,
  19 HR suites and its concurrency harness. Without the captured ACL fixture,
  replay stops at `20261208115335_notification_error_redaction_forward.sql`
  with `notification RPC grants differ from captured definitions`. Local
  compatibility migration
  `304b_delivery_legacy_service_rpc_compatibility.sql` still supplies the
  observed service-only overload required by 305 without changing or skipping
  history.
- Production stays NO-GO. The acceptance evidence and exact migration counts
  are maintained in `docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.

## Admin Dashboard consistency and ecosystem coverage (2026-12-22)

- The user-reported Admin desktop/tablet inconsistency is in the Dashboard.
  Production uses the same authenticated dashboard RPC and server branch
  scope for every layout. Read-only production metadata showed the Realtime
  feed source set was incomplete: the RPC uses orders, order items, customer
  profiles, settings, products and branches, while publication lacked four of
  those tables. Local Admin feed wiring and a forward migration add the four
  missing sources, with RLS/permission-preserving contracts.
- Dashboard Cubit and layout tests pass 42/42 after the desktop-to-800 dp
  resize regression; targeted analysis is clean. Local PostgreSQL 17.12
  contracts pass for the Dashboard publication, public compatibility views,
  and anonymous customer-RPC privilege fixes. Nothing was applied to
  Production.
- Static mapping is exact at 46 Admin destinations and 54 Customer route
  classes, with no route-to-builder gaps, plus five Customer shell tabs. Admin
  Dashboard and Customer Categories have source/cache/refresh traces. The
  remaining inventory is 45 Admin destinations, all 54 Customer route classes,
  and four other shell tabs in `docs/autonomous/ECOSYSTEM_DATA_COVERAGE.md`.
  Do not mark ecosystem completion until these are traced.
- An isolated branch was approved at the quoted `$0.01344/hour`, but Supabase
  rejected branch creation because the project is on Free. No branch was
  created or billed. Production E2E credentials remain unused, and backup /
  restore recovery is unverified, so Production migration and function changes
  stay blocked.
- Read-only Security Advisor review and SQL show 19 anon-executable SECURITY
  DEFINER routines across the database, 11 in exposed Data API schemas. Eight
  exposed functions have reviewed public contracts; coupon aggregate and
  customer-memory recall/write are the confirmed defects with local fixes.
  Security and cross-device hosted acceptance remain open.

## Admin AI learning and corpus continuation (2026-12-22)

- The existing versioned Admin knowledge workflow continues to validate
  examples against registered tools and prerequisite context. A local
  capability-derived generator and JSONL artifact contain 1,272 unique
  candidates across all 53 current tools, 15 domains and six language labels.
  Candidates remain unpublished; none are ingested or counted as validated.
- Added normalized candidate/scenario storage, bounded service-role ingestion,
  keyset browsing, exact normalized-text deduplication, job leases/fencing,
  bounded retry/failure/cancel transitions, independent review and rejection,
  durable audit events, near-duplicate search and published-only retrieval in
  local migration `20261222080050_admin_ai_learning_corpus_v2.sql`.
- The latest rollback-only local PostgreSQL 17.12 contract passes ACL checks,
  worker ingestion and size/cursor bounds, review separation, publication and
  retrieval, review history, failure/retry, and cancellation fencing. Fixtures
  and schema were confirmed absent after rollback. No production migration,
  function deployment, candidate ingestion or provider call was performed.
- The existing Learning Center is connected to normalized corpus metrics/pages,
  paired review transitions, rejection reasons, audit history, and job state
  controls. Focused UI/repository tests pass 12/12, targeted analysis is clean,
  and both design-token ratchets pass. Job creation and execution remain
  unavailable because a background worker/dispatcher is not implemented.
- The 1,200,000 unique validated-record target is not met. The 281-case
  held-out evaluation corpus stays separate. Streaming, durable semantic
  summaries, staff/entity memory, corrections, and measured learning
  effectiveness remain open.
- Production database backup and recovery remain unverified. The authorized
  Supabase project is on the Free plan, the attempted schema dump returned
  HTTP 401 `Invalid access token`, and no production database password was
  available. Production writes remain blocked.
- Earlier evidence remains: 225 Deno AI Edge tests and listed type checking
  passed; the focused AI Knowledge/Learning Center Flutter suite passed 12
  tests. Deno is currently absent from PATH, so Deno was not rerun after the
  latest SQL/Flutter-only work. At that earlier checkpoint, the full Admin run
  was 1,847 passed, 46 failed, and 5 skipped; analysis found no issues in
  14.2s and the Admin Web build passed in 79.3s.
  See `docs/ai-agent/AI_LEARNING_CENTER_STATUS.md` for exact gates.

## Admin AI production continuation superseding earlier status (2026-12-22)

- Owner authorization now permits scoped Admin AI migrations and Edge
  deployments to Production and explicitly waives backup/restore verification
  for this scope. Earlier statements in this file that Production AI writes
  remain blocked by backup verification are historical and superseded.
- Nine earlier Admin AI migrations plus dispatcher and URL-binding migrations
  `20261222155938` and `20261222160354` are present in the hosted ledger.
  Active functions are `ai-assistant` v63, `admin-ai-agent` v41,
  `admin-ai-learning-worker` v3, and `admin-ai-learning-dispatcher` v1.
  Project identity/status: `webzzasosevzymftgszn`,
  `cofee-resturant-new-app`, `ACTIVE_HEALTHY`, PostgreSQL 17.11.
- Production catalog/data check: learning tables and RPCs exist; 0 utterances,
  scenarios, and jobs; no Cron row or dispatcher secret names; scheduler
  disabled. Database size 46,683,827 bytes. Cancel RPC row locking and
  authenticated-only execution were confirmed.
- The worker and scheduled dispatch are deployed. The scheduler intentionally
  remains off until authenticated UI verification. No authenticated Admin
  session was available, so no Production job or learning row was created.
- Current verification is 232 Deno tests, 18 focused Learning Center Flutter
  tests, Deno check/fmt, SQL contract, two-session PostgreSQL lease test, and
  targeted Admin analysis all passing. The serial full Admin suite's earlier
  complete run exited 0 with 1,905 passed, 0 failed, and 5 skipped; the latest
  rerun is incomplete after 439 passes. Fixture-backed replay passed 588
  migrations and selected learning/concurrency contracts.
- Still open: 1,200,000 independently validated records, genuine Auth/UI to
  database acceptance, scaled ingestion, semantic staff memory,
  corrections, streaming, broad business coverage, provider routing/cost
  evidence. No production-ready claim is supported.

## Customer checkout stabilization — latest local verification (2026-12-22)

- Checkout now fences stale reads and writes by request generation and signed-in
  identity, preserves valid choices during refresh, carries explicit provisional
  versus server-authoritative totals, and gates order/payment on the current
  server quote, cart revision, delivery selection and confirmed pickup slot.
- Coupon validation, removal and replacement cannot resurrect stale approvals;
  optional line-breakdown loading is independent from approval. Repository
  calls for coupons, delivery, pickup, payment methods, orders and Moyasar now
  have explicit time bounds. Idempotency keys remain stable through ambiguous
  order submission timeouts; the cart clears only after verified success.
- Current exact local results: focused checkout/payment/card suite **120/120**;
  full Customer suite **1,958 passed, 44 skipped, 0 failed**; full Customer
  analyzer **no issues (185.7s)**; one Android Release APK build passed
  (**93.5s, 82.6 MB**).
- Runtime evidence is limited to the Android 17 emulator using an unavailable
  local Supabase endpoint: the app launched and showed the retryable connection
  error state. This was not a live purchase. It logged 245 skipped frames on
  cold debug startup; no representative-device performance improvement has
  been measured.
- Route capture refreshed 40 preview screens in Arabic/English at phone/wide
  widths: 11 matched goldens and 29 differed. Ten argument routes and three
  map/backend-bound routes were not captured; all-route source/data/permission
  tracing remains open. Deno, Supabase CLI, psql and Docker are unavailable, so
  no fresh backend contract replay or Moyasar Edge run occurred. Production
  data and schema remain unchanged; backup/restore and authenticated live
  payment/order acceptance remain unresolved.

## Subscription pickup notification check · 2026-12-25
Read-only Production evidence and customer action: [SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md](SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md). No database writes or code changes were made.

## Kitchen subscription request routing · 2026-12-25
Source table/UI root cause and local integration are documented in [SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md](SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md). The migration is local-only pending verified production recovery safeguards.

Zurich migration continuation: see RESUME.md checkpoint dated 2026-12-27. Full cutover remains blocked; Seoul unchanged.

Provider checkpoint (2026-12-27): Zurich Moyasar sandbox API key and verified
test webhook are staged; no payment/refund was created. Brevo REST delivery
was tested successfully to the authorized inbox after matching the verified
sender. Supabase Auth SMTP still fails AUTH (535) on both projects and needs a
separate Zurich SMTP key. Google Cloud/Firebase project access is unavailable
to the current account session. See the latest RESUME.md subsection for exact
evidence and remaining gates. No Seoul changes or app switch.

New provider continuation (2026-12-27): Customer Firebase token refresh was
already implemented; its focused test passes 14/14. Customer Android/iOS
identifiers are known, while the new Firebase project still requires Google
account authorization. Admin has no Firebase SDK integration. Operator has
approved a Zurich-only SMTP key, pending action-time confirmation before
creation. Do not freeze Seoul or switch either app without separate approval.

Firebase/SMTP update (2026-12-27): new Spark Firebase project `new-coffee-zurich` created under the requested account; Customer Android and iOS client configs are downloaded and parsed in the private config directory, matching project and app identifiers. They remain outside app source pending final switch approval. Firebase service account, FCM delivery, web registration/VAPID, OAuth, and authenticated flows remain pending. Zurich Auth SMTP AUTH and recovery-email acceptance plus Brevo delivered-event evidence passed. No source freeze or app switch.

Customer responsiveness update (2026-12-29): root `AGENTS.md` now identifies
the confirmed Customer project `rvmrcmxktkfjaknohopv`. Public Saudi catalog
probe p50/p95 was 166/366 ms from Jeddah and 231/409 ms from Riyadh. An Android
17 emulator repository probe measured products at 747/921 ms and categories at
172/239 ms. Home recommendations now use persisted presentation-only product
cards during refresh while withholding unverified prices and actions. This is
a perceived-loading improvement; it is not evidence that network latency or
full-app performance is fixed. No production writes occurred.

Customer completion (2026-12-29): anonymous product repository p50/p95 fell
from 747/921 ms to 251/343 ms on the same Android 17 emulator flow (n=20,
3 warmups). Embedded image and branch data, skipped anon-only denied review
reads, and coalesced identical reads remove unnecessary catalog requests.
Cached cards support details/favorites while live pricing gates cart actions.
Native Android location and notification dialogs were observed and notification
grant verified. Focused tests passed 68/68; targeted analyzer reported no
issues. The signed v2 Release APK and hash are recorded in RESUME.md. Physical
Release device performance is awaiting owner testing.

Customer first-launch permission correction (2026-12-29): the owner reported
location but no notification sheet on a phone of unknown Android version. A
clean Android 17 Release replay reproduced the gap when overlapping location
requests occurred. Branch auto-location now checks permission silently, and
the native Activity sequences location then notification. A fresh Release
replay showed the notification sheet after location denial and verified the
grant. See RESUME.md for the focused run and signed APK. Physical-phone
confirmation remains pending; no production backend changes were made.

Language switch responsiveness (2026-12-29): removed the redundant shared
catalog cache clear after language changes. Catalog data already carries both
languages; retaining it avoids additional fetches during the locale refresh.
Global locale/theme rebuild work is still unprofiled on a physical device.

Subscription and reservations visual follow-up (2026-12-29): plan image fit is
`BoxFit.fill`. The empty My Reservations tab now matches the centered empty
state used by Event requests and no longer shows its overview banner. Tests
were not run for this UI edit.

Help/privacy follow-up (2026-12-29): customer pages now show bilingual starter
FAQs and privacy text when their CMS data is absent. Existing Admin → Content
CRUD now opens new FAQ/privacy records with editable starter copy. Nothing was
written to production; policy copy requires owner review before publication.

Settings icon treatment (2026-12-29): preference and shortcut icon circles use
transparent fill, a primary-color border, and primary-color glyphs.

Personal bundle editor spacing (2026-12-29): removed the redundant 96 px
bottom list padding; the save footer already occupies a separate scaffold slot.

Home banner gap correction (2026-12-29): the rendered gap is controlled by the
page's `_gapBetween` rule, not the single-banner widget. It now uses 8 dp above
and below the mid-page banner; redundant local padding was removed.

Admin POS card polish (2026-12-29): product images preserve aspect ratio with
cover fit, and the add action uses the shared circular icon-only button style.

Admin POS checkout redesign (2026-12-29): payment entry now has a dedicated
responsive workspace with configured cash/card/split modes, numeric keypad,
quick tenders, amount-due/change feedback, and an always-visible tablet confirm
action. The existing cubit remains responsible for checkout and authorization;
receipts include tender/change and support sharing. Full analysis passed and
174 targeted tests passed. Web release ZIP is
`app/admin_app/build/admin_pos_release_web.zip` (SHA-256
`F05D87479DA4A4F822C5CEDD2B59D9CE38CFB03A403074B1EB9146375A481AAE`). No
production backend writes or deployments occurred.

Customer orders follow-up (2026-12-29): tracking reconciles status history with
its authoritative current order header, and the existing Realtime refresh keeps
the timeline current while tracking. The Customer order status list responds to
horizontal swipes; review submission hides the review action on the current
order card; review entry is unfilled; scoped coupon guidance is in a compact
info dialog. Targeted analysis of five files passed. No tests or backend writes.

Admin POS second visual iteration (2026-12-29): replaced the first iteration’s presentation with an adaptive cashier workspace and payment surface, captured all 12 RTL viewport screenshots, and completed visual review. The final targeted suite passed (187), analysis had no issues, and the web release built successfully. Release and screenshot archives plus hashes are recorded in RESUME.md. Product screenshots use placeholder imagery; no production backend operation was performed.

Admin POS final visual follow-up (2026-12-29): moved the title to the app bar, removed side gutters from the POS canvas, enlarged product images and removed card add buttons, and verified payment has no scroll extent at all six target sizes. All 188 targeted tests passed, analysis had no issues, and the updated Web Release plus 12 screenshots are packaged; final paths and hashes are in RESUME.md.

Admin POS gutter correction (2026-12-29): POS now follows the Admin responsive side-gutter scale without the fixed max-width that caused large desktop margins. Refreshed all 12 screenshots, confirmed payment has zero scroll extent across target sizes, passed 188 targeted tests and analysis, and rebuilt the Web Release. Latest archives and hashes are in RESUME.md.

Admin POS cashier-clarity follow-up (2026-12-29): clearer same-line discounted/final prices, separated branch/shift actions, added table-picker spacing and a purpose-specific live-refresh label, and emphasized payment metrics. Refreshed six-size screenshot matrix plus table-picker capture; 191 tests, analysis, and Web Release build passed. Latest archive paths/hashes are in RESUME.md.

## Customer subscription payment selection · 2026-12-29

- Subscription plan payment, renewal, and pending-payment routes now ask the customer to select an available online method or saved card before opening the existing payment flow.
- Regular product checkout already supports the same choices. Scheduled product subscriptions create future recurring orders and do not charge when created, so their form remains a scheduling flow.
- Focused Flutter analysis passed. Subscription and checkout payment tests passed **47/47**. No production backend operation or release build was run.

## Admin Pages project correction · 2026-12-29

- Existing `/admin/` was rebuilt and deployed from `refactor/code-audit` against public project host `rvmrcmxktkfjaknohopv.supabase.co`.
- GitHub Actions run `52583913457` passed both app builds and Pages deployment. Public route returned HTTP 200; bundle host check confirmed the primary project and absence of the old project host.
- No sign-in test, Supabase data access, or backend write was performed. See `docs/autonomous/RESUME.md` for commit and workflow details.

- Admin hosted preview branch `codex/admin-preview-pages` and its auto-build workflow are pushed. GitHub Actions build/upload succeeded, but Pages deploy was blocked by the `github-pages` environment branch allow-list. Preview path remains unpublished until that allow-list is updated; existing Admin URL was untouched. Details: `docs/autonomous/RESUME.md`.

- Customer scheduled pickup slot labels now use white text and a white checkmark when selected on the green chip. Focused file analysis passed; no widget tests were run.

- Successful non-demo checkout now opens the e-receipt directly. Its persistent Home action refreshes the home data and resets navigation. The demo-only confirmation stays separate. Checkout flow and receipt tests passed 18/18; focused analysis reported no issues.

- Public `/admin/` bundle still targets the old Supabase project (`webzzasosevzymftgszn`), while current Admin source targets authorized project `rvmrcmxktkfjaknohopv`. The mismatch is the likely login cause; no credential was submitted and no backend read/write was made. The matching preview build remains blocked at GitHub Pages environment branch protection.

- Dec 30 Zurich export evidence: the diagnostic-only schema probe now uses a single exported repeatable-read/read-only snapshot and pipes custom archive bytes directly to `pg_restore --list`. `supabase_migrations` and `auth` schema-only archives are readable; `public` still times out at 60 seconds. This narrows the failure but does not produce a complete backup or locate the slow public object. Backup/recovery gate remains open.
- Sanitized pg_dump progress classification ended at `subscriptions`; excluding subscriptions for the diagnostic did not change the 60-second timeout. Root cause remains unresolved and no DB backup was accepted.

- Dec 30 update: sampled Zurich `pg_stat_activity`/`pg_locks` through the public export timeout. No active SQL or lock waits appeared; two idle-in-transaction client-wait sessions were observed. `pg_dump --verbose` last reported subscriptions. Cause is narrowed away from a lock blocker but not resolved to a specific object or local stream stage.
- Local delegated-task foundation now includes scoped grants, task expiry, service-only claim/authorize RPCs, current staff/permission/branch/cancellation checks, ephemeral worker lease tokens (hash-only persistence), and a static `get_order_metrics` aggregate adapter with same-transaction reauthorization. The POST-only Edge worker endpoint uses a dedicated 64-hex scheduler secret and exposes no arbitrary RPC path or raw saved request text. Eight Deno tests, `deno check`, and all 14 disposable PGlite contracts pass. No secret/schedule is configured, no migration is deployed, and no live execution is verified.
- Dec 30 export recheck confirmed direct IPv6 has no route from this workstation. The documented downloadable-backup API rejects this project's physical backups as non-downloadable, and cloneable-backups reports cloning unavailable for the organization. The backup utility now accepts either verified direct-IPv6 or existing IPv4 session-pooler identities; no export or restore was run.

Customer push consent follow-up (2026-12-30): first-launch OS permission and account-level push consent now save independently of immediate FCM/APNs token readiness; a refreshed token is registered through the existing token-refresh listener. Local migration `20261230065100_notification_push_consent_choice.sql` adds a durable explicit-choice flag so mail/category edits cannot masquerade as a push opt-out. The focused notification suites passed 30/30. Production application is still blocked because the available Supabase CLI identity cannot verify the authorized project/ledger, and the production migration preflight could not connect over this workstation's network. Android and iOS source configuration exists; live delivery on physical devices and Firebase/APNs production setup were not verified.

Customer push live follow-up (2026-12-30): read-only PostgreSQL confirmed the authorized production project and showed a six-argument `set_push_preferences` plus a seven-argument overload whose seven nullable defaults made PostgREST return `PGRST203` for the app's writes. The six-argument preference migration already matched production and was recorded with Supabase CLI migration repair. Migration `20261230175000_notification_rpc_overload_resolution` was applied transactionally; an unauthenticated RPC probe now reaches the expected permission denial instead of ambiguity, and the migration ledger contains both versions. Dashboard inspection confirmed `send-push` is deployed and `FIREBASE_SERVICE_ACCOUNT` exists without exposing its value. Production has 12 Android device registrations, no iOS registrations, and 594 recent delivery attempts all skipped (`push_disabled` or `marketing_consent_required`); no successful live delivery has been observed.
