# Zurich application performance · 2026-12-29

## Matched source/destination catalog request

The existing Seoul Jazan workstation benchmark used 100 sequential fresh
connections to the public `products` REST endpoint, selecting IDs, Arabic and
English names, prices and image URLs for 20 active products. The saved Seoul
payload size is 4,831 bytes. To respect the frozen Seoul source, Zurich was
measured with the same query and method from the same workstation; no new
Seoul requests were sent.

| Project | Samples | P50 | P95 | P99 | Payload | HTTP |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Seoul (existing 2026-12-26 run) | 100 | 1,092.295 ms | 1,700.051 ms | 1,881.741 ms | 4,831 B | 100 × 200 |
| Zurich (2026-12-29 run) | 100 | 381.793 ms | 661.607 ms | 812.657 ms | 4,831 B | 100 × 200 |

For this matched public catalog request, Zurich was 65.0% lower at p50, 61.1%
lower at p95, and 56.8% lower at p99. This is an observed catalog/API
improvement with the same response size, not a claim that every workflow or
carrier meets its latency target. Zurich raw samples are in the ignored local
file `.tmp/supabase-migration/zurich-public-catalog-benchmark-20261229.json`;
Seoul samples are in `.tmp/performance-20261226/jazan-catalog.json`.

## Authenticated Flutter repository workloads

Measured on the Android emulator against Zurich with existing dedicated test
accounts, three warmups, then 30 sequential samples per operation. These use
the apps' real Supabase repositories and server responses; no offline preview
or synthetic transport was used. No comparable authenticated Seoul workload
was collected, because Seoul remains frozen.

| Application workload | P50 | P95 | P99 | Rows |
| --- | ---: | ---: | ---: | ---: |
| Customer `SupabaseProductRepository.getFeatured(limit:20)` | 291.422 ms | 348.692 ms | 379.630 ms | 20 |
| Customer `SupabaseProductRepository.search("latte", limit:20)` | 1,458.043 ms | 3,061.448 ms | 4,106.221 ms | 5 |
| Admin `AdminDashboardRepository.loadMetrics()` | 327.276 ms | 1,034.731 ms | 1,403.946 ms | Dashboard payload |
| Admin `AdminOrderRepository.loadOrders()` | 637.490 ms | 1,609.600 ms | 2,044.797 ms | 10 |

Search calls created one test customer's rate-limit counter. That exact counter
was removed afterward and read-back showed zero remaining rows. Test accounts
were signed out. The measurements show the catalog gain but also show that
search and Admin p95 tails need follow-up before claiming a broad application
SLO pass. Cold native process startup and physical iOS performance were not
measured. Apple Pay remains the separate physical-iOS release gate.
