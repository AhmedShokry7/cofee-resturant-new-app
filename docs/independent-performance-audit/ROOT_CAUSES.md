# Root Causes and Findings (Ranked)

Tags: [C] confirmed · [S] suspected · [U] unverified · [E] estimate.

## P0

### P0-1. Visible content appears 5–10 s after the first frame [M, upper bounds]

- **Evidence:** Profile APK on `emulator-5554`, cold start with the process confirmed absent. `TotalTime` (first frame): 1,873 / 1,617 / 1,570 / 4,514 / 1,690 ms (median 1,690 ms). Tab bar at ≤6,894–8,037 ms, first "Add to cart" button at ≤8,037–11,868 ms, from UI-dump polling. Each dump takes about 4.9 s, so these are upper bounds, and the dumping perturbs the device.
- **Responsible code:** startup path from `lib/main.dart` through splash, auth restoration, Cubit constructors, and the initial reads. **Not traced** [S].
- **Affected screens:** Home, and every screen that waits on the same startup data.
- **Expected improvement:** [E] first content at 2–3 s cold.
- **Risk:** medium. Startup ordering changes can break auth or branch selection.
- **Validation:** Profile build, `am start -W -S`, repeated 10× on a physical device, timing to the first Home product via the Dart VM service or integration-test timeline, not UI dumps.

### P0-2. Each request pays a fixed floor of about 0.35 s from the test host [M]

- **Evidence:** `GET /rest/v1/` returned 401 in 0.35–0.37 s (n=5). `GET /auth/v1/health` returned 200 in 0.58–0.72 s (n=5). The TCP connect alone was 0.14–0.18 s (n=3).
- **Affected:** every sequential call on the startup path.
- **Measured caveat:** each `curl` opened a new connection, so these numbers include TCP and TLS setup. The app reuses connections, so in-app latency may be lower. This was not measured [U].
- **Expected improvement:** [E] fewer sequential calls removes one floor per call.
- **Risk:** low for batching; medium for any change to the API contract.

### P0-3. Startup reads are not served from a cache-first path [S]

- **Evidence:** No persistent cache was observed. The catalogue response has `CF-Cache-Status: DYNAMIC` and no `Cache-Control` header [M]. Whether the client caches in memory or on disk was not traced [U].
- **Responsible code:** not traced.
- **Expected improvement:** [E] warm-start content under 1 s.
- **Risk:** stale catalogue data. Use stale-while-revalidate, and never cache payment amounts or financial states.

## P1

### P1-1. Catalogue read TTFB of 0.64–1.37 s [M]

- **Evidence:** `GET /rest/v1/categories?select=id&limit=1` (n=5): 0.64, 0.68, 0.73, 1.30, 1.34 s. `select=*&is_active=eq.true` (n=3): 0.74, 0.80, 1.37 s. The 404 path (`/rest/v1/no_such_table_x`, n=5) was 0.58–0.74 s.
- **Interpretation** [E]: roughly 0.1–0.7 s of the catalogue latency is database or query work, but the sample is small and the variance is high.
- **Payload:** 4,161 bytes for categories [M]. Payload is not the bottleneck.
- **Expected improvement:** [E] batch reads and cache; a database-side fix needs `DATABASE_ANALYSIS.md` first.

### P1-2. Home path may initialize Cart and Checkout [U]

- **Source:** earlier run's report. Not reverified in this audit.
- **Expected improvement:** [E] removes one or more reads and their RLS evaluation from startup.

### P1-3. No edge caching for public catalogue reads [M]

- **Evidence:** `CF-Cache-Status: DYNAMIC`, `Vary: Accept-Encoding` [M].
- **External limitation:** whether the hosted REST gateway can be configured to cache responses was not verified [U].

## P2

### P2-1. Image loading contribution unknown [U]

No image measurement was made. Decoding, sizing, and cache behaviour were not traced.

### P2-2. Frame, rebuild, memory, and GC behaviour unknown [U]

The profile build exposes the Dart VM service (`http://127.0.0.1:43797/...` in logcat) [M], but no frame, rebuild, or memory timeline was captured.

### P2-3. Connection reuse not measured [U]

Expected to remove TCP and TLS setup per in-app request, but not measured.

## P3

- **Dirty working tree:** 26 uncommitted modifications under `lib` and `pubspec.yaml`, and 208 source files newer than the stale profile APK [M]. Measurements must be taken from a clean commit.
- **Secrets file location:** `.env` contains service-role and other secrets. Confirmed it exists at the project root. Whether it is git-ignored and excluded from bundles was not verified [U]. This is outside performance scope.

## Unresolved

- **Cart-conflict statistic:** the earlier report's 57,496 revision conflicts, repeated revision-zero checkouts, SQLSTATE 40001, advisory-lock contention, and PGRST003/HTTP 504 events were not verified. No logs or database statistics were queried in this audit. The discrepancy is documented as unresolved, per instruction.
