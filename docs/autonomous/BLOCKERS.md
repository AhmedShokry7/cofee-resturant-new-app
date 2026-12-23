# Blockers

## Latest Customer verification (2026-12-22)

- Current full Customer run after subscription summary changes: **1,995 passed
  / 44 skipped / 0 failed**; route
  capture: **54 destinations / 13 fixtures / 216 images**, 0 skipped routes
  and 0 non-golden render exceptions. The latest local PostgreSQL 17.12 replay
  applied 591 versioned migrations and passed 98 SQL contracts plus 12
  multi-session/rollback checks.
- The earlier Customer full analysis and APK build predate the subscription
  summary feed. Targeted analysis after those changes found no issues; no
  post-subscription full analysis or release rebuild was run.
- Production corrections remain undeployed. Backup and restore are
  unverified; isolated Customer Auth and Moyasar sandbox credentials are
  unavailable. Cross-device, live payment and representative-device
  performance acceptance remain open. Golden differences were not approved.
- Local Customer payment/account-deletion Edge coverage passed 60/60 with 26
  related files passing Deno type-check. Whole-tree Deno analysis still has an
  unrelated Admin AI worker import blocker.

## Customer Production and end-to-end blockers (2026-12-22)

- Earlier Customer test, route and APK numbers in this section are historical;
  use the latest checkpoint above for current local evidence. None establishes
  live acceptance.
- Production fixes for `coupon_line_breakdown` SQLSTATE 25006, pickup slot
  SQLSTATE 42702, `public.bundles` security/RLS and anonymous RPC grants are
  prepared locally and passed isolated PostgreSQL contracts; they are not
  deployed. Production backup/restore is not verified. Supabase quoted
  **$0.01344/hour** for a development branch and the user authorized that
  amount, but branch creation returned `Branching is supported only on the Pro
  plan or above`; no branch or charge was created. The only other listed
  project is inactive and is not an authorized development target. The
  attempted schema dump was rejected with HTTP 401, and no database password
  or restore drill is available.
- Customer integration/Auth tests need an isolated Supabase schema and genuine
  test identities. No such test environment or credentials were available;
  Production was not used for sign-in or mutation. No Moyasar sandbox
  credentials were available for card tokenization, 3DS, webhook, cancellation
  or recovery acceptance.
- Full route/source/security tracing, accepted visual differences, dark/large
  text and tablet review, same-identity cross-device consistency, and
  representative-device performance measurements remain open. Do not claim
  production readiness from the local suite or APK.
- Earlier whole-repository Deno checking was blocked by the missing Admin AI
  worker source. That blocker is superseded: the worker is now present and the
  configured Admin AI Deno suite/type check pass; Customer/Moyasar coverage at
  the prior checkpoint remains 459/459.

This Customer section is the current blocker summary. Older Customer test and
deployment statements below are historical; they do not override the current
Production recovery gate or latest local verification counts.

## Admin AI production status update (2026-12-22)

The owner authorized scoped Admin AI Production migrations and Edge deployments
and waived backup/restore verification for these changes. Older Admin AI text
below that blocks all deployment solely for missing backup verification is
superseded. Nine earlier migrations plus the continuous dispatcher, URL-binding
and index-capacity migrations are deployed. The new local post-ingest capacity
fence is not deployed. Current functions are `ai-assistant` v63,
`admin-ai-agent` v41, `admin-ai-learning-worker` v3 (JWT required), and
`admin-ai-learning-dispatcher` v1 (Vault-token authorization). Production
contains zero generated utterances, zero scenarios and zero jobs; no Cron job
or dispatcher secret names exist. The schedule is intentionally disabled.
Database size after the deployed capacity DDL is 46,675,635 bytes. The local
post-ingest fence rolls back an over-cap page and pauses its job/scheduler; its
rollback contract passed. A fresh 591-file replay with captured hosted-state
fixtures passed, including both Admin AI learning SQL contracts and the shared
multi-session suite with 0 failures. The exact hosted-ledger upgrade and
authenticated UI-to-Production job execution remain unverified.

Direct blockers are a live Learning Center/job/receipt check (the user reports
authenticated Admin windows but requested no device control), a realistic
throughput/recovery benchmark,
and the 1,200,000 independently validated corpus target. Also open are
semantic summaries/correction memory and measured provider/retrieval quality,
streaming, routing, privacy and spend gates. Latest local evidence is Deno
233/233, successful configured `deno check`, focused Flutter 18/18, clean
targeted analysis, the post-ingest capacity fence contract, and two-session
PostgreSQL lease/concurrency checks. Both
uncredentialed Edge endpoint probes returned HTTP 401. A replay without the
captured hosted-state fixture still stops at the notification-grants preflight;
the fixture-backed 591-file replay passed. Deployment of the new fence is also
blocked by the absent earlier local Delivery migration
`20261222170000_delivery_branch_revision_invalidation.sql`; resolving this must
not bundle unrelated Delivery work. Production advisory
findings including the `public.bundles` security-definer view and anonymous
security-definer grants remain outside this rollout and were not changed.

## External credentials

- **Synthetic Auth provisioning:** prior exact-project Auth Admin/Management API
  request returned HTTP 401. Need valid project-scoped Auth Admin capability to
  create confirmed `@ai-eval.invalid` accounts and genuine sessions. No secrets
  should be sent through chat.
- **Provider verification:** effective hosted provider route and enforceable
  runtime cost ceiling are unverified. No model request was made. Keep live
  scoring disabled until this is evidenced.

## Recovery and database verification

- Production backup/restore remains unverified. The owner waived this gate
  only for the scoped Admin AI migrations and function deployments documented
  above. Do not extend that authorization to unrelated Production work.
- Isolated local PostgreSQL 17.12 replay and contracts pass with the captured
  hosted-state fixture. An upgrade from the exact hosted ledger remains
  unverified because the local replay is a clean install, not a hosted schema
  comparison or recovery rehearsal.
- Admin AI migrations already authorized for this scope, including the
  continuous dispatcher, URL-binding and capacity migrations, are present in
  the hosted ledger. Other unrelated local migrations remain undeployed.

## Admin AI Assistant execution

- The server task ledger now checkpoints planned steps, dependency metadata,
  observed RPC outcomes and write receipt linkage; it is distinct from
  client-reported conversation traces. Local Deno, Flutter and loopback SQL
  contracts pass. The lease layer uses 90-second leases, 25-second heartbeats,
  token hashes and monotonically increasing fencing generations, with a cap of
  five total lease claims (including initial acquisition) and three starts per
  read step. Local real concurrent PostgreSQL sessions
  now verify active lease contention and both confirmation/cancellation race
  orders.
- Explicit cross-invocation resume for fully checkpointed read-only plans is
  implemented locally. The server verifies owner, conversation, saved-turn
  hash and original tool/dependency metadata, then re-runs authorized reads to
  rebuild dependent context while retaining attempt hashes only. Write plans
  remain on the existing confirmation and receipt-recovery path. Owner-scoped
  cancellation refuses active calls and consumed or missing previews needing
  receipt recovery; cancellation locks the source preview before checking and
  deleting it. Workspace restore now requests one automatic resume for a
  server-listed run that is at least 120 seconds stale and whose incomplete
  steps are all read-only. Database leases and current caller authorization
  still decide whether that request proceeds. This local change still needs
  genuine Auth and hosted UI-to-DB verification. There is no scheduled worker
  that dispatches tasks after the Edge request process exits.
- True response streaming and durable semantic conversation summaries are
  still local implementation gaps. The existing bounded context/history path
  and read-plan resume do not satisfy those acceptance criteria. Broad business
  tool coverage also remains local work, including HR write/read operations,
  delivery/content/report operations, additional order/review workflows and
  branch schedule edits; each requires its own permission, risk and audit
  review before being exposed.
- A real UI-to-Edge-to-Supabase integration run needs genuine staff Auth
  credentials for the isolated project, and live model evaluation needs a
  verified provider route/cost gate. Synthetic credentials must not be
  fabricated, and production must not be used as a test target.

## Verification

- Latest Customer verification (2026-12-22): the serial full suite ended at
  1,934 passed, 44 skipped, 0 failed; root analysis reported no issues, and
  the Android Release APK built after release-aware plugin regeneration. Static
  route capture rendered 40 routes but has 29 saved-golden differences; the
  route fixture is offline preview, and remaining visual differences are not
  fully reviewed. The isolated PostgreSQL 17.12 replay applied all 576 files
  and passed its listed behavior/concurrency checks. Production remains
  unchanged and live checkout/payment is still unverified.
- At an earlier checkpoint, the full Customer suite passed 1,962 with 44
  skipped and no failures. At that earlier checkpoint, the full Admin serial
  run ended at 1,837 passed, 46
  failed, and 5 skipped (1,888 total); captured failures include missing Toastification wrappers in
  legacy widget tests and POS/visual-editor cases. The 10-file Admin Assistant
  and AI knowledge set passed 114/114 after the current recovery change. The
  Admin analyzer passed with no issues in 47.0s, and the Admin Web build passed
  in 116.9s with the Wasm dry run succeeding at that checkpoint. Customer
  widget tests now follow the scrollable profile layout, target the shared auth skip
  control through its Material button, and assert the duplicate coupon guard.
  Admin delivery/shared golden differences were reviewed and test scroll-state
  leakage was fixed.
- At that earlier pass, root and Admin analyzers passed with no issues. Durations were 89.4s
  (root, excluding `.tmp_flutter_sdk` and `third_party/moyasar`) and 47.0s
  (full Admin).
- GitHub Actions results have not been observed during this pass.
- Live Customer/Admin AI, authenticated branch/customer isolation, provider
  behavior, sandbox payment, and real notification delivery are not verified.
- Exact latest Admin AI local runs: 218/218 Deno tests, full listed Deno type
  check, all 114 Admin assistant/AI knowledge Flutter tests, and current
  targeted analysis of the task Cubit and panel test passed. Four rollback-only
  PostgreSQL contracts and the multi-session psql race harness passed on
  loopback PostgreSQL 17.12. This is local evidence only, not hosted or
  production acceptance. The full Admin suite result above predates the later
  automatic-recovery and accessibility changes. A later pre-fix run was
  1,853 passed, 46 failed, and 5 skipped; those failures were resolved by the
  toast adapter fix documented in the current HR acceptance report.
- Read-only function review confirmed anonymous execution of the customer
  memory recall/write RPCs and `coupon_availability()`. Their local revoke
  migration and contract passed, but hosted grants have not been changed.
- The older `syntheticDiagnostic` route requires a staff operator and uses
  in-memory fixtures. A separate `syntheticEvaluation` route now forwards a
  second synthetic JWT only to scoped read-only `ai_eval` RPCs in local code;
  mock tests pass, but a genuine project-scoped synthetic Auth session and
  positive hosted Edge-to-RPC result are still unavailable.
- The Customer debug build failed during `copyFlutterApksDebug` because Gradle
  reported missing `output-metadata.json`. A generated APK was installed and
  rendered manually. A later `flutter build apk --debug --no-pub` completed and
  the built APK installed successfully. The final Settings subtitle/gap
  changes, including the latest 12 dp row gap, have not been re-rendered or
  analyzed. The Profile editor design previously inspected in English/light,
  Arabic RTL/light, and English/dark was later reverted at the user's request.
  The restored form has not been re-rendered or analyzed; Arabic/dark and
  enlarged text remain unchecked. Prior analysis applies only to the reverted
  version.

No blocker prevents safe local code/documentation work or read-only project
inspection.

## Restored Profile editor

- The user rejected the redesigned account form. `EditProfileForm` and
  `AccountDeletionTile` have been restored to their committed versions; the
  separate Settings screen changes remain. The restored account page has not
  been visually checked in this pass.
- Settings Log Out spacing was tightened by one spacing step above and below;
  the latest spacing adjustment has not been re-rendered.

## HRMS task

- The latest full Admin suite passed **1,941**, skipped **5**, and failed **0**.
  Admin analysis reported no issues in **76.7s**, and the Web release build
  passed in **226.3s** with successful Wasm dry run. Observed run details are in
  `docs/hr/HR_TEST_MATRIX.md`.
- The captured clean isolated PostgreSQL 17.12 replay applied **584/584
  migrations in its 18:44:25 +03 snapshot**, passed schema assertions and
  **88/88 SQL contracts** including **20 HR contracts**, then passed the
  multi-session harness with **0 failures**. The separate HR concurrency test
  passed **5/5** and the self-service RPC/UI batch passed **22/22**. One
  non-HR Admin AI migration appeared later; the current versioned tree has 585
  migrations.
- Replay without the captured hosted ACL fixture still stops at
  `20261208115335_notification_error_redaction_forward.sql` with a notification
  grant mismatch. Upgrade from the current Production ledger remains unverified.
- Read-only connected checks confirmed the target is Production, with a 529-
  row ledger and 22/22 absent exact HR repository RPC signatures. No remote migration,
  Auth, Storage, or employee data was written or used for test fixtures.
- Real Auth and Storage transfer/signed-URL isolation, complete role/action
  coverage, and verified Production backup/recovery remain blocked. No legal or
  company-specific financial policy was activated without an approved source.

## Saved-card validation

- The client-side indefinite wait is bounded locally. End-to-end Moyasar 3DS
  and Edge Function behavior still needs sandbox verification; no card or live
  provider request was used for this change.

## Coupon validation

- Read-only inspection found `WELCOME` active with no date restriction and an
  all-items scope. Production requests returned HTTP 200 at the REST layer, but
  this does not reveal the coupon RPC's domain-level result. The exact
  customer's validation response and server cart subtotal were not obtained.
- The local UI previously used “Invalid coupon code” as its fallback for any
  false result, including missing branch or a cart that changed during the
  request. Production data was not changed and no rate-limited validation RPC
  was called. A checkout/sandbox pass is still needed to verify the exact
  customer account and cart end to end.
- Read-only logs now correlate all seven historical `quote_checkout` 404s
  (2026-12-21 12:17–17:07 UTC) with the old out-of-scope `v.discount` alias;
  PostgreSQL logged `42P01: missing FROM-clause entry for table "v"` at 17:07.
  Production ledger version `20261221191235` records the correction, and the
  available post-fix window contains no quote 404s (four 200s and one
  uncorrelated 400). One later 400 still needs sanitized contract correlation.
- A distinct checkout defect is confirmed: `coupon_line_breakdown` is `STABLE`
  but calls `orders.replace_customer_cart()`, which attempts a write in
  PostgREST's read-only transaction and returns SQLSTATE `25006` / HTTP 405.
  Local migration `20261222073903_customer_coupon_breakdown_read_only.sql`
  resolves the already-synchronized owned cart without mutation; synthetic
  PostgreSQL 17.12 testing passed and verified cart revision is unchanged.
- Pickup scheduling has a separate confirmed Production defect: the
  `available_pickup_slots` body uses unqualified `slot_start` in a comparison
  with `orders.pickup_slot_capacity`, colliding with the PL/pgSQL OUT variable
  (SQLSTATE `42702`). The existing local forward fix is
  `20261221145002_fix_ambiguous_pickup_slot_capacity_lookup.sql`; synthetic
  slot/day regression passed. The migration is absent from the Production
  ledger at inspection.
- Do not apply the local coupon-breakdown, pickup, bundle-view, or RPC-grant
  fixes to Production until the required backup and restore safeguards are
  verified. No Production DDL was issued in this pass.

## Admin AI Learning Center

- The required 1,200,000 unique validated utterances and operational cases
  have not been reached. The local generator produced 1,272 unique seed
  candidates over 53 registered tools and 15 domains; they remain candidates,
  have not been ingested, and are not validated training evidence. The
  independent 281-case evaluation corpus stays separate.
- A normalized corpus/job schema, bounded ingestion, review lifecycle, audit
  history, retry/cancellation fencing, and retrieval RPCs have passed a
  rollback-only contract on loopback PostgreSQL 17.12. The existing Learning
  Center now reads corpus metrics/pages and jobs, reviews utterance/scenario
  pairs atomically, shows audit history and rejection reasons, and controls
  saved jobs. UI tests use fakes; no large-scale ingestion or load test has run.
- The authorized Supabase project is Production. Backup and recovery remain
  unverified, but this gate was explicitly waived for the scoped Admin AI
  rollout. Do not infer successful recovery or broaden the waiver.
- Durable semantic conversation summaries, staff-scoped long-term/entity
  memory, and correction capture/review remain unimplemented. Existing
  conversation history and task checkpoints do not satisfy these gates.
- The normalized UI can control the server scheduler and jobs; worker v3 and
  dispatcher v1 are deployed. The scheduler remains intentionally disabled,
  production has zero jobs/scenarios/utterances, and no live authenticated
  UI-to-database job/receipt check has occurred. The pre-existing version-based
  Learning Center still uses its separate version workflow.
- No model call was made for learned-versus-baseline evaluation. A verified
  zero-cost provider route and budget gate are still unavailable, so learning
  effectiveness and provider cost/latency remain unmeasured.
- The user reports authenticated Admin windows but requested no device control;
  no live job creation or receipt check was performed. Latest focused Learning
  Center/repository tests pass 18/18, targeted analysis is clean, the configured
  Deno suite passes 233/233, the local post-ingest capacity contract passes, and
  independent PostgreSQL sessions prove one dispatcher lease. These do not
  prove hosted authenticated execution.
- HR evidence remains in `docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.
