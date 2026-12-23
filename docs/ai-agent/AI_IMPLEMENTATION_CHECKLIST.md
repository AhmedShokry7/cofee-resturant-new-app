# AI Agent Implementation Checklist

- [x] Inspect existing admin assistant, Edge Function, scoped RPCs, and assistant migrations.
- [x] Confirm local project reference matches the documented shared TEST reference.
- [x] Record the database migration/backup blocker from the existing audit.
- [x] Inventory currently exposed admin assistant capability families.
- [ ] Reconcile all local and remote migration history and obtain/test a restorable backup.
- [x] Implement bounded authenticated server-side model tool loop and schema-driven reviewed registry.
- [x] Add registry-owned context requirements, preconditions, input preparation, and confirmation builders so capabilities can share one execution loop.
- [x] Add model-selected product creation, product patch updates (name, price, category, descriptions, catalog-wide availability), and category creation previews through existing prepare/execute RPCs.
- [x] Add model-selected order status/cancellation previews using searched order references and the existing user/session/branch/state-bound order approval RPC; confirmation executes the scoped RPC and reads back the persisted state.
- [x] Expose existing branch-scoped order search, customer directory search, and coupon reporting RPCs through the model-selected registry with bounded schemas and their own server-side permission checks.
- [x] Add model-selectable customer order history that requires a customer ID returned by the same turn's permission-scoped directory search.
- [x] Add deterministic customer activity and repeat-buyer comparisons for a bounded period and the prior equal-length period, with assigned-branch checks and spend grouped by currency.
- [x] Expose the existing loyalty program aggregate overview as a model-discoverable read capability and project only summary metrics, omitting member data.
- [x] Add model-discoverable coupon directory, duplicate-checked all-products draft previews, and coupon activation/pause previews using existing settings-gated RPCs. Drafts remain inactive; each write requires explicit confirmation and persisted-state verification. Scoped coupons remain unexposed.
- [x] Add branch-scoped abandoned-cart metrics from eligible carts, with bounded stale-age selection and no customer identifiers or cart line contents in the model result.
- [x] Expose aggregate subscription lifecycle/expiry metrics behind `subscriptions.manage`; keep user identities and payment references out of tool results.
- [x] Expose bounded campaign lifecycle and delivery aggregates behind `marketing.read`; omit campaign/segment UUIDs and recipient identities from model results.
- [x] Add bilingual untargeted and exact-active-segment campaign draft previews behind `marketing.create` and `marketing.audience.read` as applicable, using existing campaign/version routines atomically; drafts remain unscheduled and unsent. Migrations, SQL integration coverage, and Flutter confirmation wiring are prepared but not database-verified.
- [x] Add a branch-scoped product discount preview with managed-branch resolution, exact product lookup, stale-state checks, replay-safe execution, confirmation UI, persisted-field verification, and a rollback-only SQL scenario. Its additive migration remains unapplied and unverified.
- [x] Expose product modifier groups, effective selection rules, active values, default choices, and price deltas through a bounded, permission-checked read RPC and structured assistant result; the shared checkout option-scope resolver is authoritative. Its additive migration remains unapplied and unverified.
- [x] Add a confirmation-gated per-product option price delta override that resolves the option from the bounded product option read, binds stale product/value pricing state, preserves the shared group default, and verifies the saved override. Its additive migration remains unapplied and unverified.
- [x] Add a confirmation-gated branch-specific product availability change with managed-branch and exact-product resolution, stale-row rejection, featured-product constraint handling, replay-safe receipts, and persisted-state verification. Its additive migration remains unapplied and unverified.
- [x] Add a confirmation-gated branch-specific price override with an explicit reset-to-base-price option, managed-branch and exact-product resolution, stale-row rejection, replay-safe receipt, and effective-price verification. Its additive migration remains unapplied and unverified.
- [x] Add category-only directory search guarded by `catalog.category.write`, plus model-selected category updates that preserve omitted fields and verify the exact persisted category without requiring product permission. The directory migration remains unapplied and unverified.
- [x] Add exact-category activation/deactivation previews using the category permission, actor/session-bound expiry and replay checks, stale-state rejection, audit events, and persisted-state verification. Its additive migration remains unapplied and unverified.
- [x] Add a bounded delivery-zone directory read behind `settings.write`, scoped to the caller's managed branches and stripped of polygon geometry; its additive migration and rollback-only SQL scenario remain unapplied and unverified.
- [x] Add a confirmation-gated delivery-zone metadata update for an exact searched zone and managed branch; it rechecks actor/session, expiry, permission, complete zone/assignment state, delegates to the existing branch-save RPC, preserves geometry, verifies persisted requested fields, and returns a replay-safe receipt. Its additive migration and rollback-only SQL scenario remain unapplied and unverified.
- [x] Expose existing notification and push-delivery aggregate metrics behind `notifications.read`, normalize to numeric fields only, and render a typed metrics result without message text, customer IDs, or device tokens.
- [x] Expose existing kitchen queue and product-review aggregate RPCs as model-selected read tools, preserving `kitchen.read`/managed-branch and `reviews.moderate` enforcement. Project numeric fields only, including the 1–5 rating distribution; add Arabic/English labels and multilingual fixtures. Deno and Flutter focused suites pass. Operation-level coverage is measured against the corresponding admin repositories; broader app-wide coverage is still incomplete.
- [x] Add `kitchen.read` branch discovery from the existing kitchen filters RPC, and require a branch-specific kitchen metrics call to use an ID from that scoped directory. A mocked multi-turn test covers lookup, model handoff, metric read, and private-field stripping. The later bounded kitchen board read raises this reviewed kitchen/review repository slice to four of ten operations; broader application coverage remains unmeasured.
- [x] Add a repeatable source inventory of literal RPC calls across all admin feature folders and compare exact names with the reviewed agent registry. The generated JSON currently records 194 business feature/RPC pairs, 11 exact name matches, 7 dynamic RPC call sites, and 17 direct table names. This is a gap locator, not a semantic coverage percentage; wrappers, permissions, branch rules, and direct writes still need manual audit.
- [x] Prepare a separate product-review performance RPC that returns bounded per-product rating counts and averages without reviewer identities or review text, plus a model tool and projected result card. The additive migration is unapplied and live results are unverified; branch-level review breakdown is not claimed.
- [x] Add bounded financial reconciliation reporting behind `payments.read`; limit requests to 366 days, check requested branch scope, and project order/invoice mismatch details to aggregate counts only. Migration is prepared but unapplied.
- [x] Add a bounded bilingual banner directory and confirmation-gated publication-state preview/execution with actor/session binding, stale-row checks, idempotent receipts and saved-state verification. Migrations are prepared but unapplied.
- [x] Expose active marketing audience segments through a bounded, permission-checked directory that omits raw condition values and customer records. Migration is prepared but unapplied; targeting a campaign with a selected segment remains a gap.
- [x] Expose inventory headline metrics and bounded raw-material search through the existing inventory permission/branch-scoped RPCs, with an explicit response field allowlist.
- [x] Bind previews to the existing authenticated user/session/expiry checks and verify persisted requested fields through permission-checked catalog readback after confirmation.
- [x] Add parallel independent reads, duplicate detection, sequential tool-result replanning, and partial/blocked task state reporting.
- [x] Add a model-driven discovery call for relevant write-preview schemas, validated against the reviewed registry. Keep read tools available for context and cross-domain analysis; never execute a tool omitted from the model-visible schema, and expand to the full reviewed registry on a later bounded turn if the model requests an omitted known tool. Invalid/unavailable discovery falls back to the full registry. Runtime usage telemetry includes discovery latency/tokens when supplied. Mocked tests pass; live model quality, added latency and billing are unmeasured.
- [x] Suppress model-written final success claims after any tool failure; return a deterministic Arabic or English partial/blocked response while retaining the successful result cards and per-tool trace. Deno engine tests and type checking pass.
- [x] Preserve successful read cards and a deterministic partial/blocked task trace when a provider fails after tools ran, or when the planning/tool-call bound stops a task. An over-limit batch is not executed. The assistant labels the stopping reason in Arabic and English; mocked Deno tests and Flutter panel tests pass. This does not prove the original multi-step objective was fully met.
- [x] Add an RTL typed review card with confirm/cancel controls and expand-to-workspace behavior that preserves in-memory assistant state.
- [x] Add a full-width workspace conversation sidebar with new conversation, search, switching, isolated message context, and shell-lifetime memory; switching is locked during pending approvals.
- [x] Implement staff-owned Supabase conversation persistence with authenticated staff RPCs, per-user row ownership, bounded messages, and workspace restore/save wiring. The base conversation, task-trace, and task-run migrations appear in the hosted ledger under version aliases; live user-specific UI readback remains untested.
- [x] Carry bounded, allowlisted read result cards and per-tool execution traces from the Edge Function to typed task receipts in the assistant UI.
- [x] Add focused tests for schema validation, product patch preservation, duplicate checks, category previews, parallel reads, confirmation cards, and before/after values.
- [x] Block product creation previews when the duplicate search result is truncated; tested with a partial-page fixture.
- [ ] Verify configured OpenRouter model supports native tool calling and run an authorized connection check.
- [x] Add an admin-only, quota-gated native-tool diagnostic to the AI Control Center. It asks for one bounded `diagnostic_ping` call using the agent's automatic tool-selection mode, has no database executor, reports when no native call is returned, and never returns provider text or credentials. The admin can test a saved or one-time key separately from the existing connection test. Edge Function tests (122) and focused Flutter tests (10) pass. No live provider call has been made, so the configured OpenRouter model's actual tool behavior is still unverified.
- [x] Add mocked model-driven tool selection, invalid argument/response, bounds, duplicate, and handler isolation tests; live model behavior remains unverified.
- [x] Add staff-owned conversation deletion RPC and confirmed workspace deletion, clearing local message and entity context. Its migration version appears in the hosted ledger; live authenticated deletion remains unverified.
- [x] Persist a bounded per-message task trace (state, rounds, tool success/failure) and restore it in the conversation UI; raw results, approval tokens, and receipts are excluded. Base task-trace and task-run migration versions appear in the hosted ledger; authenticated live restore remains unverified.
- [x] Show a recoverable history-load error instead of an empty-history claim when the conversation RPC fails; retry merges saved chats without overwriting an active local conversation. Local Flutter tests pass; live recovery is unverified.
- [x] Implement server-authoritative action lifecycle checkpoints for write previews, idempotent start, receipt-driven completion, cancellation, expiry, and safe recovery of consumed previews. Edge writes and local catalog/category/coupon previews are wired. Local PostgreSQL rollback contracts cover recovery, cancellation, receipt linkage and cross-staff denial; Admin UI tests distinguish server state from client traces. Relevant migration versions are in the hosted ledger, but genuine Auth, live UI-to-DB, retention, and authenticated recovery acceptance remain open.
- [x] Add a separate, service-role-only server ledger for multi-step Agent plan/step checkpoints. Record registered tool name, dependency keys, step state, bounded outcome code, and result hash only; do not persist raw arguments or business result payloads. Edge checkpoints are required before tool calls; SQL enforces dependency completion, idempotent replay, failed read retry, and write-preview non-replay. Verified database receipts complete linked write steps. Workspace and Control Center load these server rows separately from client-reported traces. Loopback PostgreSQL contracts and Deno/Flutter focused suites pass; the migration is deployed, but authenticated hosted task/receipt readback is not verified.
- [x] Add owner-scoped cancellation for durable server task runs. Reject cancellation while a recent tool call is active or when a consumed preview needs receipt recovery; cancel unconsumed linked action previews through the existing lifecycle; close stale steps after the bounded Edge call window; record owner, timestamp and bounded reason. Workspace action, Control Center cancellation count, owner isolation, idempotency and stale-step handling are locally verified.
- [x] Resume a fully checkpointed read-only task across Edge invocations. Verify owner and original saved-turn hash, require exact persisted tool/dependency metadata, and rerun registered reads against current data to rebuild dependent context. Persist only bounded attempt status/result hashes. Workspace recovery is locally verified. Plans containing write previews stay on the explicit confirmation and receipt-recovery lifecycle; automatic background queue processing and hosted E2E remain open.
- [x] Fence durable Agent task execution with server-side leases. The Edge owns a random lease token, stores only its hash, heartbeats every 25 seconds against a 90-second lease, and carries a monotonic generation through every step checkpoint. Total lease claims, including initial acquisition, stop at five; read-step starts stop at three. Writes never use read-plan retry. Rollback-only PostgreSQL contracts reject stale worker heartbeats/steps and late cancelled-run checkpoints. Real concurrent local PostgreSQL sessions prove lease contention and both confirmation/cancellation race orders. The action cancellation RPC now locks source previews and fails closed on consumed or missing preview state. This remains local-only; no scheduled background worker exists.
- [x] Automatically resume one stale, incomplete read-only Agent run when its conversation is restored. A 120-second server `updated_at` window is a client-side candidate filter only; the existing database lease and Edge resume path revalidate the active staff owner, saved-turn hash, exact checkpointed plan, and current permissions. All write-preview plans remain excluded. Current focused Admin AI/knowledge tests pass; automatic recovery is locally tested. This resumes when the staff member returns and does not provide a scheduled background worker.
- [x] Prepare server-derived receipt capture/list for all fifteen current preview sources, including product create/update and coupon drafts. Capture binds a consumed result to a staff-owned conversation and operation, is replay safe, and list rechecks current permission and branch scope. Order capture stores only a token digest and verifies the matching order event and saved status; product capture checks all preview payload fields against the saved-row result. Wire capture and saved-receipt history into the workspace; local Flutter tests pass. The receipt migration version appears in the hosted ledger; rollback-only scenarios and authenticated live receipt readback remain unverified.
- [x] Accept the actual saved-row response shape for catalog/product and category writes, while requiring exact server action type and record ID; coupon writes still require `ok=true`. Category creation now verifies by exact ID instead of sampling the first catalog page. Focused Flutter tests pass; live writes are unverified.
- [x] Bind confirmed-write receipts to a server-generated, staff-owned durable task row. Replays reuse the same task ID; a composite foreign key fixes receipt ownership, conversation, and source operation. Server recovery verifies consumed preview results without repeating business actions. The local PostgreSQL order/banner receipt, recovery, cancellation, replay and cross-staff SQL contracts pass. Flutter distinguishes current-session verification from saved server receipts; live Auth/UI-to-DB behavior remains unverified.
- [x] Mark restored pending-confirmation traces as requiring a fresh preview, and intercept standalone confirm/cancel replies for such traces before they reach the model. The old approval reference is never reconstructed from text history. A focused widget test verifies the notice and repeated-confirmation guard; live restore remains unverified.
- [x] Prepare independent server-generated IDs for read-only, partial, blocked, and pending conversation traces. Capture derives bounded state and tool outcomes from the authenticated staff member's saved conversation, marks provenance as client-reported, and invalidates an ordinal ID when the underlying message changes. The workspace restores and displays this ID separately from server-verified write receipts. Flutter panel tests and analysis pass. The additive migration and rollback-only SQL scenario are unrun; live persistence, retention policy, and safe pending-operation recovery remain open. The text-history RPC excludes client-supplied receipt claims.
- [ ] Expand model-driven operations beyond products and categories to the full application capability inventory; other existing deterministic client flows are not yet agent tools.
- [x] Pass bounded page hints and per-conversation order/customer/product references into assistant turns; sanitize them at the edge boundary and reauthorize through scoped tools on every use. Continuation references are in-memory only; task/result compression, pending-operation recovery, and full entity-reference coverage remain open.
- [x] Add Excel, CSV, and PDF export actions to task results using bounded projected cards, omitting identifiers/contact fields and neutralizing spreadsheet-formula cells; exporter and assistant panel tests pass, including real PDF generation. Native file-save behavior still needs app-runtime verification.
- [x] Add interactive product-unit and branch-order-count charts driven by scoped `get_product_performance` and `get_order_metrics` rows; selected monetary details retain their row currency. Flutter chart tests pass. Broader analytics visualization is still pending.
- [x] Add settings-scoped managed branch and pickup-schedule reads with exact branch resolution, bounded weekly windows and 31-day exceptions, and no internal schedule IDs. Migration prepared but unapplied; live database behavior unverified.
- [x] Replace the agent's broad `admin_branches` call with a dedicated managed-branch RPC for branch directory, hours, and deterministic counts. It applies the app's global `settings.write` permission and assigned-branch scope, and the model receives only allowlisted fields. A rollback-only two-branch scope scenario is prepared; migration and SQL scenario remain unapplied/unrun. Deno type checking and mocked Edge Function tests pass.
- [x] Expose the existing scoped kitchen board as a model-selected read capped at 30 tickets, using the kitchen branch directory for named-branch resolution. Server-side projection removes customer names, notes, item details, ticket/order IDs, and unreviewed fields. The reviewed kitchen/review repository slice is now 4 of 10 operations. Deno type checking and 144 mocked Edge Function tests pass; live RPC behavior is unverified.
- [x] Prepare confirmation-gated forward kitchen ticket transitions by exact order number. A new additive RPC preview binds actor/session/branch, snapshots ticket, item and order state, rejects stale changes, delegates execution to the existing `admin_kitchen_set_ticket_status`, verifies persisted ticket and linked order state, and stores a replay-safe result. Flutter confirmation, typed preview and server-derived durable receipt capture are wired. The rollback-only SQL scenario covers session binding, replay, stale rejection and receipt history; migration and scenario remain unapplied/unrun. Deno type checking, 145 mocked Edge Function tests, changed-file Dart analysis, and 33 focused Flutter panel tests pass. Recalls and item-level changes remain open; this makes the reviewed kitchen/review slice 5 of 10 operations in code.
- [x] Render a typed execution receipt only after the existing success checks and saved-state verification for order status, campaign drafts, branch product changes, option price overrides, category and banner changes, delivery-zone updates, coupon actions, and product create/update. Panel tests and static analysis pass; these write paths remain live-unverified.
- [x] Add an AI Control Center monitoring section that aggregates only retained task traces from the current staff user's 30 latest saved conversations and displays actual provider usage. Loading, empty, and unavailable states are distinct; mobile navigation scrolls horizontally; both local and page refresh reload activity. Eight focused Flutter tests and changed-file analysis pass. Base conversation, receipt, and provider-latency migration versions appear in the hosted ledger; live monitoring still needs authenticated UI-to-database verification.
- [x] Measure successful provider-call latency for the admin agent, regular assistant, and customer web-search path; prepare additive daily aggregate latency telemetry, a rollback-only SQL scenario, and sample-backed mean latency in the Control Center. Keep existing token usage recording compatible with databases that lack the new latency RPC. A telemetry failure no longer interrupts a successful admin agent reply. Local Deno and Flutter tests pass; the migration and SQL scenario are unapplied/unrun, so live latency is unverified.
- [x] Render and visually inspect a desktop AI Control Center monitoring screenshot using explicit fixture data at `artifacts/ai-agent-visual-qa/fixture-english-ai-control-monitoring.png`; the image demonstrates layout only, not live telemetry.
- [ ] Complete the full conversation workspace, rich analytics/report components, and functional AI Control Center. Local conversation restore/save/delete, structured previews/results, task inspection, server task checkpoints, cancellation, explicit read-only resume, provider telemetry and capability diagnostics exist. True streamed responses and durable semantic conversation summaries are not implemented. The remaining scope also includes broader operation/domain coverage, broader interactive report components, authenticated UI-to-database verification, and the local migrations' hosted rollout after recovery approval.
- [ ] Separate and verify customer agent capabilities and retrieval visibility.
- [x] Build a 200+ case multilingual fixture corpus and deterministic validation/scoring harness. Live model scoring, permission/injection/numerical/failure measurements, latency, and cost evaluation remain outstanding.
- [x] Prepare a bounded HTTPS first-turn native tool-selection probe with required rate, case, and estimated-spend inputs; no business executor, no raw provider text/key in results, a separate single-step denominator, and mocked Deno tests. It shares the production agent's system instruction and write-schema discovery. It has not been run against a provider, and its estimate cannot guarantee billing. Live authorization and broader execution scoring remain open.
- [x] Extend the live first-turn probe with schema validation for each model-produced tool argument object. Report exact name selection separately from name-plus-schema validity and retain only counts, never raw arguments. Mocked tests pass; semantic argument correctness and live results remain unmeasured.
- [x] Recheck local Supabase target references without a remote query: the ambient process URL points to a different project ref than the repository and readable app configuration. Record the mismatch and keep all database writes/deployment blocked pending explicit target and recovery verification. No credentials or database rows were read in this check.
- [ ] Run controlled database scenarios A–J, actual visual QA and release validation.
- [x] Add a separate Admin Agent database-evaluation path that retains the active staff/test-permission check, forwards a second short-lived synthetic Auth JWT only to the scoped evaluation RPC client, and exposes only metrics/catalog/option-validation read capabilities. Add server-bound run/branch configuration, fixed synthetic prompts, no business-registry fallback, and a one-shot obscured token field in the Admin diagnostics workspace. The local adapter test verifies exact RPC arguments and synthetic-token forwarding; 214 selected Deno tests, Edge type checking, two focused Flutter tests, and changed-file Flutter analysis pass. The PostgreSQL 17.12 scope contract also passes under locally simulated authenticated JWT claims for Branch A/B isolation, read-only capability limits, customer/admin separation, disabled/expired identities, and cleanup. Genuine GoTrue/Auth sessions, hosted Edge-to-RPC calls, live provider scoring, and persisted UI readback remain unverified pending project-scoped Auth Admin access and a verified provider cost gate.
- [x] Extend the existing bounded client-reported task trace with allowlisted planning sources, retry delay, and recovery reason. Add a bilingual task inspector and coalesce overlapping history restores. The complete local migration chain plus the new forward migration passed the rollback-only PostgreSQL 17.12 contract, checking anon denial, no direct table grants, task capture, unknown-field removal, and cross-staff isolation; the Admin assistant panel suite passed 34 tests and targeted analysis is clean. The new supplemental migration is not hosted, this remains trace data rather than durable execution state, and authenticated UI-to-hosted-database acceptance remains open.
- [x] Add one aggregate workforce read through existing `admin_hr_dashboard`, requiring `hr.employee.read`, passing no model-selected branch, and projecting only five employment counts. Local SQL permission contract, Deno workflow suite/type check, bilingual panel tests, and targeted analyzer pass. HR identity, attendance, finance, payroll, and writes remain out of this tool.

No production-readiness claim is made. Completed checkboxes indicate repository/audit work, not rollout.

## Learning corpus capacity continuation (2026-12-22)

- [x] Apply the scoped Production migration recorded as
  `20261222165009_admin_ai_learning_index_capacity.sql`. Replace redundant
  generated normalization storage with expression indexes: GiST trigram for
  candidate/near-duplicate search and partial GIN full-text for published
  rows. Production readback confirms 0 corpus rows, no scheduled job and no
  Cron entry; authenticated RPC grants remain and anon execute is false.
- [x] Pass the forward contract on isolated PostgreSQL 17.12: compact index
  definitions, candidate search, exact duplicate search, published retrieval,
  and ACL checks all pass inside a rolled-back transaction.
- [x] Run the 591-file clean migration replay with captured hosted-state
  fixtures. Schema assertions, the continuous-dispatch and capacity-forward
  SQL contracts, the dispatcher two-session lease test, and all shared
  multi-session checks passed with 0 failures. Upgrade from the exact current
  hosted ledger remains a separate, unverified gate.
- [x] Add and locally verify a post-ingest capacity fence that atomically rolls
  back an over-cap page, pauses the job, clears its lease, disables dispatch
  and invalidates the current dispatch lease. Deno worker reports `paused`
  without counting or yielding the page. The local contract passed as part of
  the replay; configured Deno tests passed 233/233 and `deno check` passed. The
  migration is not deployed because the earlier local
  `20261222170000_delivery_branch_revision_invalidation.sql` is absent from the
  hosted ledger; reconcile migration order without including unrelated Delivery
  work before Production application.
- [ ] Rework the 1.2M corpus capacity plan. The local 10,000-row candidate
  benchmark used 11,583,488 bytes; the linear 1.2M projection is about 1.39
  GB before published full-text overhead, well beyond the 450 MiB dispatcher
  guard. Do not start Production ingestion under the current cap.

## Operational learning continuation (2026-12-22)

- [x] Extend the existing Admin knowledge version flow with a tagged
  operational-example schema, database validation, bounded published-only
  lexical retrieval, and a GIN search index. The additive migration is local.
- [x] Feed selected published examples into the existing Edge Agent only after
  current tool filtering. Validate expected arguments against live registered
  schemas, and validate tool prerequisites against earlier context-producing
  tools. Examples remain advisory and cannot grant permission, branch access,
  confirmation, or execution success.
- [x] Add a Learning Center to the existing AI Knowledge Control Center with
  draft editing, review/approval/publication transitions and database-backed
  lifecycle, intent and dialect counts.
- [x] Add deterministic provider-independent capability seeds, normalized
  scenario/utterance/job/audit storage, exact deduplication, bounded ingestion,
  leases/fencing, retry/cancel, independent review, and published-only
  retrieval. The local JSONL has 1,272 candidates across 53 tools and 15
  domains; none are validated, approved, published, or ingested.
- [x] Connect the existing Learning Center to normalized corpus pages, metrics,
  generation job creation/start, retry/resume, paired scenario/utterance
  review, rejection reasons, audit history, and stored job controls. The
  JWT-protected worker validates staff permission and ingests leased bounded
  batches. Focused Flutter/repository tests now pass 18/18; targeted Admin
  analysis and the rollback-only PostgreSQL contract pass. Tests use fakes
  for the UI path; hosted authenticated job execution is still open.
- [ ] Generate, independently validate, review, and store at least 1,200,000
  unique high-quality utterances and operational cases. Do not inflate counts
  with shallow template variants or use the independent 281-case evaluation
  corpus as learning data.
- [x] Add durable scheduled dispatch that continues after the invoking Edge
  request exits. PostgreSQL Cron/Net dispatches through a separately deployed
  token-authenticated Edge dispatcher; server-side RPC leases allow one active
  dispatcher and one job. The schedule is deliberately disabled until an
  authorized staff member enables it from the Learning Center. Local SQL,
  real two-session PostgreSQL concurrency, Deno, and unauthenticated gateway
  checks pass. Large-corpus throughput and recovery benchmarks remain open.
- [ ] Add staff-scoped correction capture/review, persistent semantic
  summaries and contextual memory. Existing conversation persistence and
  server task checkpoints do not meet those criteria.
- [ ] Add correction-derived scenarios and a reviewed return-to-candidate
  workflow for the existing versioned example flow. The normalized corpus
  already records reason-bearing rejection events.
- [ ] Measure retrieval and baseline-versus-learning accuracy on the
  independent evaluation corpus. No provider evaluation or effectiveness
  result has been observed.
- [ ] Complete authenticated UI-to-database acceptance with a genuine staff
  session and run large-corpus performance tests. Scoped Production rollout
  was explicitly authorized with backup/restore verification waived; the
  current blocker is unavailable test credentials/session.

Detailed evidence and exact counts: `docs/ai-agent/AI_LEARNING_CENTER_STATUS.md`.

## Continuous dispatcher verification (2026-12-22)

- [x] Add database-size guardrails and bounded scheduler controls: 450 MiB
  default database cap, one concurrent job, two 250-row pages per dispatch
  by default, and staff-configurable limits within the SQL caps. A dispatch
  checks size before claiming work; crossing the cap during a page can add at
  most that already-started bounded page before the following check suspends.
- [x] Keep scheduled project URL, publishable key, and random dispatcher token
  in Vault; pin the URL to the verified Supabase project and keep the cron
  command limited to Vault secret names. The public dispatcher verifies the
  token through a service-role-only RPC before claiming work.
- [x] Deploy the current worker as `admin-ai-learning-worker` v3 with JWT
  verification enabled and the dispatcher as `admin-ai-learning-dispatcher`
  v1 with JWT verification disabled only because it performs its own
  Vault-token authorization. Both no-credential HTTP probes returned 401.
- [x] Preserve production state at zero jobs/scenarios/utterances and leave
  the scheduler disabled. Production readback after deployment: database
  46,683,827 bytes; no dispatcher Cron entry; no learning Vault secret names.
- [ ] Obtain a genuine Admin staff session with `settings.write`, enable the
  schedule through the Learning Center, create a reviewed test job, and
  verify server receipts and UI-to-database results. No session is available.
