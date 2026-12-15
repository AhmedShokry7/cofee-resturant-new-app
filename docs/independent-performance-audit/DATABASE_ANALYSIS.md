# Database Analysis

**Status: not performed.** No database query, `pg_stat_activity` read, `pg_stat_statements` read, or `EXPLAIN` was run in this audit. Per the brief and the owner's instruction to stop, no further diagnostics were executed.

## What the evidence supports

- The gateway floor is about 0.35 s, and a nonexistent-table 404 costs about 0.6 s [M, see `NETWORK_ANALYSIS.md`]. Database execution time is therefore not separable from origin overhead using these numbers. Only a `Server-Timing` header or a database-side measurement can separate them.
- Catalogue reads take 0.64–1.37 s TTFB [M]. This is consistent with query work of 0.1–0.7 s on top of the origin floor [E], but it is not confirmed.
- The app reads from the primary; no read replica is configured in the measured build [C, `app_config.dart:43`].

## Unresolved statistics discrepancy (historical)

The earlier report cites **57,496 cart revision conflicts**, repeated checkout requests with revision zero, SQLSTATE 40001, advisory-lock contention, PGRST003, and HTTP 504. These were **not verified** in this audit. Per the owner's instruction, the cart-conflict investigation was not expanded. The discrepancy is documented here and left open. Do not use the 57,496 figure as a performance baseline.

## Unverified areas

- PostgREST response time and connection-pool acquisition.
- Active, idle, and aborted transactions; advisory locks; blocking sessions.
- Query statistics, sequential scans, index usage.
- Expensive RPCs and RLS policy cost.
- Edge Function latency and Storage latency.
- Database CPU and memory utilization.

## Required before any database change

Read-only `pg_stat_statements` for the top catalogue, Home, and cart queries, plus `EXPLAIN (ANALYZE, BUFFERS)` on the same queries in a non-production copy. Do not run write-capable or expensive diagnostics against the linked database.
