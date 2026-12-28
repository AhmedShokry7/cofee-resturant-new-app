# Future cutover runbook — not authorized

Acceptance criterion: one authoritative writable project and zero missing acknowledged business writes. Assign a commander, DBA, release owner and payment reconciliation owner. Record explicit legal, security and operational approval, a tested destination rehearsal, a verified complete source backup and restore timing.

1. Stage tested releases and maintenance experience. Record the source and destination refs, regions, extension/config digests, backup manifests and queue watermarks.
2. Establish a **server-side** write fence across database REST/RPC, Auth, Storage, Edge, admin/import and scheduled paths, including old clients. A banner alone is insufficient. Disable source cron/workers deliberately. Wait for in-flight writes/uploads and record transaction completion.
3. Establish durable webhook intake before provider callback changes. Acknowledge only after durable recording; preserve event IDs, retry/idempotency state and reconciliation ownership. Drain pending payments and orders.
4. Take the final consistent source database snapshot while the fence holds. Capture Auth, sequence and ledger state, final Storage object delta and tombstones, and function/config revisions. Encrypt and verify complete artifacts.
5. Restore into the inert destination using the rehearsed supported procedure. Restore Storage bytes, managed-schema customizations and ledger separately. Verify every row/hash, security policy, Auth relationship, object checksum, business total and secret resolution. Block on any unexplained difference.
6. Switch staged client and server configuration, OAuth/provider callbacks and asset origins. Keep the old source write fence active for old app versions. Test read paths and sign-in before opening destination writes.
7. Run `node tools/supabase_migration/transition_gate.mjs cutover <private-evidence.json>` after every real checker has supplied evidence. This tool only refuses or records the decision; it does not perform a fence, restore, switch or approval. Commander reviews the actual evidence and signs acceptance; enable destination writes once. Resume each intended worker/job once, then replay durable webhook intake idempotently and reconcile payment/order outcomes.
8. Monitor failed callbacks, duplicate events, financial/stock/order invariants, Auth errors and p50/p95/p99 latency through at least a full job cycle. Preserve the old project and evidence.

If the webhook intake or reverse reconciliation cannot guarantee acknowledged writes, do not cut over.
