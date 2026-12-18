# Optimization Plan (Ranked)

No changes have been made. Approval is required before implementation. Impact and savings are **estimates** [E] unless marked [M].

| Rank | Priority | Change | Measured basis | Estimated impact | Risk | Complexity |
|---|---|---|---|---|---|---|
| 1 | P0 | Trace the startup graph from `lib/main.dart`. Defer non-critical work (notifications, location, background requests, cart and checkout init) until after first content. | Gap of 5–10 s from first frame to content [M, upper bound] | First content 2–3 s cold [E] | Medium: init-order changes can break auth and branch selection | Medium |
| 2 | P0 | Render cached catalogue first (cache-first, then refresh). Add persistent storage for categories, products, branches, banners. | No edge cache; no cache-first path observed [M/S] | Warm content under 1 s [E] | Medium: staleness; never cache financial state | Medium |
| 3 | P0 | Batch Home startup reads into one call (an RPC or view returning the home bundle), keeping RLS and authorization intact. | 0.35 s floor and 0.6–1.3 s per read [M] | Saves one floor plus one read per eliminated call (~1 s) [E] | Medium: contract change; RLS must be re-verified | Medium |
| 4 | P1 | Confirm and cap catalogue query cost: read-only `pg_stat_statements`, then `EXPLAIN (ANALYZE, BUFFERS)` on a non-production copy. | Read TTFB 0.64–1.37 s, 0.1–0.7 s above 404 path [E] | Unknown until measured | Low for diagnostics; medium for index changes | Medium |
| 5 | P1 | Enable connection reuse verification and measure in-app request cost. | Connect 0.14–0.18 s per new curl connection [M] | Removes per-request TCP and TLS in-app [E] | Low | Low |
| 6 | P1 | Measure images: dimensions, sizes, and decoding with DevTools; add sized thumbnails if they show in the critical path. | Not measured [U] | Unknown | Low | Medium |
| 7 | P2 | Capture DevTools frame, rebuild, memory, and GC timelines on a physical device with the profile build. | Dart VM service reachable [M]; no frame data [U] | Unknown | None | Low |
| 8 | P3 | Remove or document unused read-replica plumbing (`app_config.dart:43–47`). Commit or clean the working tree before the next measurement. | Unused config [C]; 26 dirty files [M] | Measurement reliability | None | Low |

## Validation method for every change

- Profile build from a clean commit, on a physical device, with `am start -W -S` repeated 10× and timing to first product via the Dart VM service.
- Backend: `Server-Timing` or a database-side measurement, not curl alone.
- Warm and cold runs reported separately.

## Stop conditions

- Do not change payment, order, or cart-revision logic to gain speed.
- Do not run load tests against the hosted project.
