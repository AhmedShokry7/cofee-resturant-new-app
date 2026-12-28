# New Coffee: Saudi network and Supabase region review

Measured 26 December 2026. Production `webzzasosevzymftgszn` remains in Seoul. No production mutation, new cloud resource, data migration or deletion was performed.

## Recommendation

**Shortlist Zurich (`eu-central-2`) as the preferred migration destination, subject to a matched Supabase API rehearsal and Saudi transfer review. Do not authorize cutover from this evidence alone.** It had the best Jazan p95/p99 and the lowest equal-city average p95 in this experiment. Mumbai is the median-latency alternative and the clear Jeddah winner. Frankfurt is the Riyadh winner. There is no single fastest region for every Saudi network or percentile.

The decision prioritizes tail latency because the application target is API p95, and the confirmed customer-side connection is in Jazan. Equal-city averages of each city's p95 are: Zurich 524.5 ms, Mumbai 613.1 ms, Frankfurt 642.8 ms, Singapore 724.9 ms, Seoul 905.3 ms. These are **decision scores, not pooled p95s**; real user distribution is unknown. On equal-city median averages Mumbai leads (336.7 ms), followed by Zurich (369.9 ms). Choose Mumbai instead if Jeddah-heavy median performance is the business priority; repeat on real carrier networks before making that tradeoff.

All five are currently supported Supabase regions; changing region requires a new project. The managed region list does not currently include Saudi Arabia. [Supabase regions](https://supabase.com/docs/guides/platform/regions).

## Actual measurements

Fresh-connection HTTP total, milliseconds, **p50 / p95 / p99**:

| Region | Jazan, n=100 | Riyadh, n=20 | Jeddah, n=20 |
|---|---:|---:|---:|
| Seoul | 875 / 1,214 / 2,059 | 552 / 789 / 792 | 542 / 713 / 781 |
| Mumbai | 517 / 1,024 / 1,305 | 323 / 395 / 437 | 170 / 420 / 422 |
| Frankfurt | 597 / 1,077 / 1,553 | 261 / 294 / 383 | 328 / 557 / 597 |
| Zurich | 526 / 808 / 1,084 | 275 / 322 / 472 | 309 / 444 / 668 |
| Singapore | 685 / 1,045 / 1,451 | 357 / 533 / 576 | 348 / 597 / 664 |

These 700 requests were HTTPS HEADs to `ec2.<region>.amazonaws.com`, returning the expected unauthenticated HTTP 400. They measure routes and connection setup to regional AWS endpoints, **not successful Supabase database operations**. Endpoint locations are documented by [AWS](https://docs.aws.amazon.com/general/latest/gr/ec2-service.html). Responses have no business payload. TLS termination, routing, services and caching differ from Supabase.

Actual production anonymous catalog GET, successful HTTP 200, 20-product limit selecting only public product IDs, names, prices and image URLs:

| Current Seoul API | n | p50 ms | p95 ms | p99 ms |
|---|---:|---:|---:|---:|
| Jazan | 100 | 1,092 | 1,700 | 1,882 |
| Riyadh | 20 | 625 | 1,396 | 1,474 |
| Jeddah | 20 | 222 | 331 | 770 |

Jeddah's production API is faster than its AWS Seoul proxy endpoint. This is direct evidence that regional proxy timings must **not** be substituted for realistic target-project API latency. No target Supabase project exists in the other four regions, so a five-way equivalent API comparison cannot honestly be reported. The existing Seoul API passes the 500 ms p95 target in this Jeddah sample, but fails it from Jazan/Riyadh.

[All DNS, TCP, TLS, first-byte wait, download, TTFB and total percentiles](NETWORK_MEASUREMENTS.md). [Raw per-request observations](evidence/network-samples.json). [Machine-readable summary](evidence/network-summary.json). Reproduce with `tool/performance/jazan_region_probe.ps1`, `region_probe.ps1`, `saudi_catalog_probe.ps1`, `public_read_probe.ps1` and `summarize_network.dart`; review request budgets before another run.

### Conditions and limits

- Jazan: user-confirmed Windows host physically in Saudi Arabia, no VPN or proxy. Curl uses a new process/connection for each sample. DNS caches remain naturally warm; this is not guaranteed cold DNS. Host ISP, access type and radio conditions were not independently verified. Concurrent local builds/tests may influence scheduling; rerun on an otherwise idle host at several times of day before procurement.
- Riyadh: fixed Globalping Wafai Net AS202105 probe. Jeddah: fixed Globalping Oracle AS31898 probe. Both are datacenter networks, **not mobile or residential users**. Same probes reused by measurement ID; regional order rotated across 20 rounds. Jazan order rotated across 100 rounds. No parallel traffic generator or production load test was used.
- Nearest-rank percentiles: Jazan p99 is the 99th order statistic; n=20 p99 is the maximum and has substantial uncertainty. These are exploratory tails, not robust SLO certification. No confidence interval or repeat-day stability established. Do not merge n=100 and n=20 observations into an implicitly population-weighted national result.
- Curl phase durations are calculated separately inside each sample: DNS; connect minus DNS; TLS-complete minus connect; TTFB minus TLS-complete; total minus TTFB. Globalping supplies incremental phases. TCP is handshake elapsed, not ICMP ping. TTFB is cumulative; first-byte wait is network transit plus service processing, not pure server or SQL time.
- Network samples do not include Flutter parsing, rendering, images, Auth refresh or Realtime. Database execution was inspected separately; no distributed trace exists to assign a specific SQL span to each HTTP request. DNS/TCP/TLS alone cannot establish a complete end-to-end screen budget.
- Globalping requests/results are public. Only anonymous catalog fields and the safe-to-ship publishable client key were used there. No privileged key, PAT, session, customer data, SQL or payment action was submitted. Evidence files exclude headers and response bodies.

### Expected improvement: measured proxy versus forecast

Zurich versus Seoul regional proxy: Jazan median **39.95%**, p95 **33.48%**, p99 **47.35%** lower; Riyadh p95 **59.19%** lower; Jeddah p95 **37.73%** lower. This is a measured network-proxy improvement, **not a measured migrated application improvement**.

Jazan median first-byte wait fell from 274.8 to 156.6 ms in the proxy (about 118 ms). A warm connection with three genuinely sequential requests could save roughly 354 ms if the same routing difference applied. This is an illustrative sum of medians, not a measured three-request transaction percentile. A real migration gain remains unquantified until the same dataset, indexes, compute, RLS, query, response bytes, connection reuse and authentication are tested on both projects. Edge Functions near the caller may still make long database round trips; benchmark DB-heavy functions in the database's region. [Regional function invocation](https://supabase.com/docs/guides/functions/regional-invocation).

## Read-only production inventory

Snapshot observed at 17:34 UTC, not a backup: PostgreSQL approximately **48.9 MB**; Auth **2 users**; migration ledger **594 entries** (latest timestamp-style version `20261225070000`); **23 Edge Functions**; **18 Storage objects**, approximately **3.92 MB** across `invoice-documents`, `customer-bundle-images`, `product-images`, `avatars`; **14 scheduled jobs, 9 active**. Refresh this inventory at rehearsal and cutover. Do not assume small byte counts imply simple application migration.

Installed extensions observed: `plpgsql`, `pg_stat_statements`, `uuid-ossp`, `pgcrypto`, `supabase_vault`, `pg_trgm`, `pg_cron`, `pg_net`. There were 27 connections and no waiting locks at the snapshot. No index was added. Anonymous categories EXPLAIN estimated only six rows; its sequential scan is not evidence for an index.

Realtime `realtime.list_changes` increased by 219 calls over 126.131 seconds, about **1.74 calls/s**, and 2,202.315 ms of aggregate execution, about **10.06 ms/call**. This is database function work, not process CPU, memory, message delivery or a count of app subscriptions. It does not establish a client leak. Region migration does not automatically eliminate background polling.

## Zero-data-loss migration runbook — prepared, not executed

Objective: RPO 0 for **acknowledged business writes**, with one authoritative writable project. Zero data loss is an acceptance criterion to demonstrate during rehearsal; it is not a guarantee established by this evaluation. A maintenance window is safer here than unvalidated dual writes. Work below that creates resources, copies production data, changes providers or changes production requires explicit approval.

### 1. Preconditions and rehearsal

1. Obtain approval for destination, billable resources, maintenance window, personal-data transfer basis and recovery plan. Assign cutover commander, database operator, app/release owner and payment reconciliation owner. Confirm actual plan, compute, PostgreSQL/extension versions and quotas with Supabase; choose an exact region, not a broad general region.
2. Verify a restorable source backup, retention and encryption; rehearse restoring into an isolated environment. Record restoration time, schema digest, row counts, sequences, business balances, Auth mapping and Storage checksum manifest. Retain source snapshots plus independent encrypted exports with restricted access; do not commit dumps or secrets.
3. Reconcile the live migration ledger with local migrations. Current local clean replay stops at `20261223130000_restore_role_permission_grant_guard_live_definition.sql` because its hosted-definition precondition differs from the already hardened replay definition. **Do not blindly replay local migrations, remove the guard, or treat the current local replay as verified recovery.** Resolve this as a separate reviewed fixture/history issue.
4. Prepare a destination with the same compute/version/settings and no external side effects. Begin with synthetic data; test denied as well as allowed RLS/RPC operations, two roles/branches, sign-in/password reset, uploads, order idempotency, coupon limits, stock/finance invariants, pickup/delivery, payment timeouts, duplicate/reordered webhooks and AI timeout handling. Use payment sandbox and fake AI/provider responses only.
5. Benchmark equivalent source/destination read endpoints, fresh and reused connections, at least 1,000 observations per important endpoint/representative carrier across multiple windows if a safe approved budget permits. Capture error rates and p50/p95/p99; include authenticated RPCs, search, image delivery and DB-heavy functions. Rehearse cutover and reverse-delta rollback with synthetic writes. No migration approval until correctness and recovery pass.

### 2. Component transfer and validation checklist

| Component | Transfer requirement | Acceptance evidence |
|---|---|---|
| PostgreSQL | Consistent logical export of application schemas/data, roles/grants, sequence values, types, views/materialized views, triggers, constraints, indexes and extension configuration. Preserve primary keys and timestamps; account for managed-schema version differences. Suppress restore-time external side effects. | Schema diff, counts per table, deterministic chunk hashes, FK/constraint validation, sequence next values, balances/stock/order totals and app contracts match. |
| RPCs and RLS | Preserve exact signatures, ownership, EXECUTE privileges, `SECURITY DEFINER` settings/search paths, policies, FORCE RLS, exposed schemas and API grants. | Anonymous/customer/staff/branch denial matrix and legitimate-operation tests; no widened access. |
| Auth users | Transfer supported Auth schema records including user UUIDs, password hashes and identities using supported restore procedure. Include session/MFA/refresh-token dependencies only where supported and validated. Preserve all application user references. | Same synthetic account password works; OAuth linking, email/phone confirmation, reset, MFA, disabled users and role claims tested. No passwords reset merely to simplify migration. |
| Auth configuration | Separately recreate providers, Site URL/redirect allowlist, SMTP/SMS, templates, CAPTCHA, hooks, rate limits and session settings. Update external OAuth callbacks for the new project. | Real callback/deep-link tests with authorized test identities; no customer email/SMS during rehearsal. |
| Storage | Inventory bucket privacy, limits/MIME restrictions and RLS. Copy actual bytes through supported tooling separately from metadata; preserve paths, content types, cache controls, owner references and content checksums. Include deletes during final reconciliation. | All 18 current objects and subsequent deltas match size/checksum; private reads denied to other users; public paths resolve. Regenerate signed URLs; rewrite stored source-project URLs deliberately. |
| Edge Functions | Export/deploy the exact reviewed source/version for all 23 functions, shared modules/import maps, JWT verification flags, regional invocation and dependency configuration. | Source digest/config comparison, synthetic smoke tests, auth denial tests; no production provider call during rehearsal. |
| Secrets/Vault | Inventory names/references only in reports; securely provision values through the secret channel. Logical dumps do not by themselves establish Vault decryption compatibility. Use Supabase-supported Vault/key transfer or re-provision with verified reference remapping. | Each function/job can resolve the intended secret without printing it. Target credentials and endpoint references validated; backups encrypted. |
| Realtime | Recreate publications, table membership, replica identity, Broadcast/Presence authorization and service limits. Reconnect clients to new URL/key. | Subscribe/unsubscribe/reconnect tests, cross-user denial, background/resume reconciliation; no duplicate subscriptions or missed business-state recovery. |
| Cron, workers, webhooks | Preserve all 14 job definitions and their current active states, schedules/time zones and ownership. Inventory `pg_net`/queue jobs, retry state, payment reconciliation, webhook endpoints and idempotency stores. Restore **disabled**, then enable each intended job once after cutover. | Source workers stopped; target workers single-active; durable queues drained/reconciled; duplicate/reordered deliveries harmless. |
| Migration history | Preserve `supabase_migrations` ledger independently and reconcile with repository history. | Versions/counts match approved manifest; future deploy uses target ref explicitly. |
| Project/environment | Recreate API exposure, pool settings, network restrictions, SSL, CORS, custom domains, logging/alerts, backup policy and integrations. Update server env, CI secrets, Supabase CLI link, public URL/key and Storage origins. | Redacted config diff; secret scan; old project not accidentally referenced. |
| Customer/Admin apps | Build both with destination URL/publishable key; update deep links, OAuth, image origins, Edge URLs and any service-worker caches. Prepare signed Android/iOS releases and web deployment. | Safe rollout, login/session restore, refresh, offline recovery and every critical flow on staged binaries. Old mobile versions fenced from writes; mandatory update path available before cutover. |

Supabase's logical migration guide covers separate database, history, Storage and function handling; do not assume a database dump is a whole-project backup. [Backup/restore guide](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore). The dashboard physical clone is same-region and may immediately start cron/extension side effects, so it is not the cross-region migration mechanism proposed here. [Clone limitations](https://supabase.com/docs/guides/platform/clone-project).

### 3. Freeze, final copy and cutover

1. Pre-stage tested app releases and destination configuration. Pause new purchases and show maintenance with truthful status. Block mutations server-side across **all** REST/RPC/Edge/admin/import/worker paths, including old app versions; a UI banner alone is insufficient. Freeze Auth changes and Storage writes as well as business tables.
2. Disable source schedules and workers deliberately, wait for in-flight transactions/uploads to complete and reconcile pending payments. Put provider webhooks into a durable approved queue, or verify provider retry guarantees and retention; never acknowledge a webhook unless durably recorded. Preserve provider event IDs and idempotency records. If a lossless webhook intake path is unavailable, do not begin cutover.
3. Record a freeze marker, source counts/digests and queue watermarks. Take the final consistent export while the write fence remains in place; copy remaining Storage deltas and tombstones. Restore target with jobs disabled, validate every manifest and financial invariant, and verify Vault resolution. No test transactions against real payment providers.
4. Switch web/app environment and provider callbacks to the target using prepared releases/configuration. New project ref means a new service URL; DNS alone cannot update hard-coded URLs in old binaries. Keep source mutation fence active indefinitely for old clients. Disable old payment actions and direct users to update.
5. Run read-only live smoke checks and synthetic checks permitted by the approved cutover scope. Verify Auth, RLS denials, assets, API latency and error rates. Commander signs the acceptance manifest before enabling target writes.
6. Open target writes once; resume workers/jobs one by one; replay the durable webhook queue idempotently and reconcile every in-flight payment/order. Do not show payment/order success before server confirmation. Monitor balances, stock, duplicate events, failed callbacks, SQL errors and p95/p99 for 24–72 hours and a full scheduled-job cycle.

### 4. Rollback without discarding writes

Before target writes open: keep target fenced, restore source configuration/callbacks, remove source fence only after verifying the freeze snapshot and queues; replay queued events once on source. This rollback can be quick after rehearsal.

After any target write is acknowledged: **never simply point clients back to the old snapshot.** Fence both projects, durably queue new external events, export/reconcile every target-side delta including Auth, Storage, deletes, orders, finance and idempotency records, apply the rehearsed reverse transfer to source, verify hashes/business invariants, then reopen one writer. If reverse transfer is not validated, forward repair on target is the safe default. Record recovery time separately; post-write rollback may take longer than original cutover.

Keep the old project and verified backups through an agreed rollback/retention period (planning assumption 7–14 days, subject to legal retention). Restrict access and keep jobs/writes off. Deletion is a separate explicit approval after reconciliation and recovery sign-off.

## Downtime, cost and sessions

- **Downtime planning estimate: 30–60 minutes of write maintenance**, not measured. The dataset is small, but verification, Auth, Storage, callbacks and payment reconciliation dominate. Use measured rehearsal time plus contingency to set the final window. App-store rollout/mandatory updates may require days of preparation; old versions can remain unable to write after the window. Zero downtime has not been established.
- **Cost planning:** current published Pro starts at $25/month with the first project included and additional projects from $10/month. Two Micro projects in one Pro organization imply roughly $35/month during overlap, returning to roughly $25/month after separately approved retirement, assuming included quotas and no other add-ons. This is not a verified bill or the project's confirmed current plan. Egress beyond Pro's 250 GB allowance is $0.09/GB; the observed roughly 53 MB DB+objects is small but exports/retries, logs and usage still count. PITR starts around $100/month and may have compute prerequisites; confirm before buying. Taxes, FX, labor, custom domains, IPv4 and providers are excluded. No resource or paid add-on was purchased. [Pricing](https://supabase.com/pricing).
- **Session compatibility:** user UUID/password preservation does not establish session continuity. New project signing keys, API keys, issuer/audience expectations, Auth configuration, refresh records and project-scoped client storage must agree. Current Flutter storage uses a project-ref-derived session key, so new config does not automatically find the old session. Plan a controlled re-login unless supported key/session migration and refresh rotation are explicitly validated. Do not copy session tokens into logs or weaken JWT checks to retain sessions. Test email/OAuth/MFA, deep links, expired tokens, revoked users and offline resume. Signed Storage URLs also need regeneration. [Signing keys](https://supabase.com/docs/guides/auth/signing-keys), [Auth sessions](https://supabase.com/docs/guides/auth/sessions).

## Saudi personal-data and cross-border review

All five choices store data outside Saudi Arabia. Moving from Korea to Switzerland, Germany, India or Singapore changes the recipient jurisdiction; proximity or GDPR alignment alone does not establish Saudi compliance. Review the PDPL, its Implementing Regulation and the current transfer regulation against the actual data map and contracts before copying personal data. This is a migration checklist, not a legal compliance opinion.

The Saudi transfer regulation addresses permitted purposes, appropriate protection/safeguards and assessment of transfers. A controller must select and document an applicable transfer route, including any required safeguards and risk assessment; do not assume a foreign region is automatically approved. Verify applicable adequacy determinations with the Saudi authority rather than substituting EU adequacy lists. [SDAIA transfer regulation](https://dgp.sdaia.gov.sa/wps/portal/pdp/knowledgecenter/details/RegulationonPersonalDataTransferOutsidetheKingdom).

Before approval, the controller and qualified Saudi counsel should record: customer/staff/payment/location/AI data categories; lawful processing/transfer purpose; minimization and retention; destination and onward recipients; Supabase DPA/subprocessors; support/remote access; backup/log/telemetry/CDN/AI locations; breach handling; data-subject rights; deletion/return and audit obligations. Confirm whether SDAIA standard contractual clauses or another permitted safeguard applies and complete the required transfer risk assessment. Region selection does not alone constrain globally deployed Edge/CDN/support processing. [SDAIA standard contractual clauses](https://dgp.sdaia.gov.sa/wps/portal/pdp/knowledgecenter/details/StandardContractualClauses), [Supabase region scope](https://supabase.com/regions).

Check sector-specific obligations separately: payment-provider arrangements, any SAMA-regulated activity, employment data, sensitive data and any contractual localization requirement. Do not assume an ordinary coffee merchant is a regulated financial institution, or that all Saudi personal data must remain local. If the applicable assessment requires Saudi residency, **none of these five managed regions satisfies it**; that would change the architecture decision.

## Decision gates still open

Equivalent target Supabase APIs, Saudi mobile/consumer carriers, repeat-day tails, physical devices, production restore rehearsal, complete legal/contract review, current billing confirmation and rollback rehearsal remain unverified. Zurich is the measured-network recommendation; migration remains blocked on these gates and explicit authorization. Continue local performance improvements independently.
