# Live Application and Database Verification

**Date:** 2026-12-08 (UTC measurements below)  
**Project:** `webzzasosevzymftgszn`  
**Source revision:** `eab845615d6a0b73af1dd16430bd427f28d599fc` (`codex/security-performance-hardening`)

## Results

- **Hosted database:** Active healthy, PostgreSQL 17.11, database size **48,068,275 bytes**. Read-only diagnostics ran through Supabase's Management API read-only query endpoint. A direct PostgreSQL TLS connection was not used because the available client lacked the project CA chain; TLS verification was not weakened.
- **Connection and host snapshot:** PostgreSQL `max_connections=60`; PgBouncer client cap **200**; **19** PostgreSQL backends at one scrape; live PgBouncer waiting clients/max wait **0** before, during, and after the probe. A 32-second shared-host sample showed **2% non-idle CPU** and **134 MB available of 455 MB**. These are shared-host snapshots, not application-specific utilization or capacity.
- **Public Data API:** After explicit approval, sent 60 sequential anonymous GETs at no more than 1 request/second, alternating `core.branches` and `catalog.categories`, selecting only one `id` per request. **60/60 succeeded**, total response bodies **2,820 bytes**, no abort threshold was reached, and project health stayed `ACTIVE_HEALTHY`. Combined end-to-end latency: **p50 366.9 ms, p95 866.4 ms, p99 1,258.7 ms, max 1,258.7 ms**. The measured window covers this narrow one-user read workload only; it is not a capacity or multi-user claim.
- **Query plans:** `EXPLAIN` without `ANALYZE` showed `LIMIT` over sequential scans for the exact ID-only reads, with estimated table sizes of 2 branch rows and 5 category rows. These are inexpensive plans at current data sizes; no index change is justified. `pg_stat_statements` is not installed, and the bounded one-hour duration-log query returned no duration events, so application query frequency and slow-query attribution remain unavailable.
- **Database statistics:** Cache hit ratio reported 100% (8,744,118,978 hits / 5,131 reads). Temporary-file counters were **540,640,583,223 bytes** over the cumulative statistics window beginning 2026-10-02; this is historical cumulative I/O, not current temp-disk occupancy, and cannot be attributed without statement statistics. Security and performance advisors returned zero findings.
- **RLS and access:** Live catalog checks found RLS enabled on all **147 application tables**, with **181 policies**. `_reset_backup` has no `USAGE` for `anon` or `authenticated` and neither role has table `SELECT`. The live security checks recorded in the project tracker found no confirmed application-role exposure. This does not replace cross-user workflow testing.
- **Edge API:** The deployed `ai-assistant` GET liveness route returned HTTP 200 in **660.8 ms**, **11 bytes**, with only the generic `ok` response and no authorization header. No provider or business operation was invoked.
- **Admin Web:** The actual local Flutter Web release rendered its staff sign-in screen at `http://127.0.0.1:8877/`; 36 assets were observed and no browser console errors were recorded. `main.dart.js` is **11,033,445 bytes** (uncompressed build file). Dashboard, browser memory, and authenticated navigation measurements await the owner's test-staff sign-in.
- **Customer app:** The only attached emulator had pre-existing signed-in app data. The app was stopped and its data preserved; no further customer workflow was opened. Startup may have attempted its normal `app_opened` marketing event; whether that request committed was not checked, to avoid reading customer records. A clean emulator is required before Customer runtime measurements.

## Classification and release boundary

- **Critical:** None confirmed in the work completed here; no source or hosted configuration changes were warranted by the measurements.
- **Non-critical:** The cumulative temporary-file counter is a follow-up signal, not a confirmed defect. Query frequency, slow-query attribution, and representative application workload were not measurable with the available telemetry.
- **External:** Clean Customer emulator and test-staff Admin session are still needed for runtime workflow profiles. Project plan/compute quotas are not exposed in the available metadata. A one-user, one-minute public read probe does not establish capacity for 1,000–100,000 DAU; no such projection is claimed.

No business records were intentionally read or changed. The approved public GET probe and generic Edge liveness GET were the only deliberate live service calls. The Customer startup event caveat is recorded above; its write result is unknown. No themes, payments, refunds, or provider operations were invoked. Production deployment approval remains separate from local release-candidate readiness.
