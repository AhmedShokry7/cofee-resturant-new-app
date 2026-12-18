# Network Analysis

## Method

`curl` from the Windows test host to the hosted Supabase project (project reference omitted). Each request is a new connection, one request per call, bounded to 5 (or 3) samples. The publishable key was read from `.env` into a shell variable and never printed.

Two earlier batches were discarded. One used a malformed URL (all 400s). The first request returned 401 because the key variable was empty.

## Measured results (TTFB, seconds)

| Endpoint | Status | n | Min | Median | Max |
|---|---|---|---|---|---|
| `/rest/v1/` | 401 | 5 | 0.349 | 0.366 | 0.372 |
| `/rest/v1/no_such_table_x` | 404 | 5 | 0.579 | 0.599 | 0.738 |
| `/rest/v1/categories?select=id&limit=1` | 200 | 5 | 0.640 | 0.734 | 1.336 |
| `/rest/v1/categories?select=*&is_active=eq.true` | 200 | 3 | 0.739 | 0.799 | 1.373 |
| `/auth/v1/health` | 200 | 5 | 0.583 | 0.657 | 0.724 |

TCP connect: 0.136–0.185 s (n=3) [M].

Response size: 4,161 bytes for the categories list [M].

Headers: `CF-Cache-Status: DYNAMIC`, `Vary: Accept-Encoding`, no `Cache-Control`, no `Server-Timing`. Responses carry `sb-request-id` and `sb-gateway-version` [M].

## Interpretation

- **Gateway and network floor:** about 0.35 s for a request rejected before any database work [M, includes connect and TLS].
- **Origin overhead:** a 404 for a nonexistent table costs about 0.25 s more than the 401 [M]. The reason is not confirmed. It may be PostgREST schema handling or cold connections [U].
- **Catalogue reads:** 0.1–0.7 s above the 404 path [E]. The spread (0.64 to 1.37 s) is wide and not explained.
- **Payload:** not the bottleneck at 4 KB.
- **Caching:** the response is not cacheable at the edge as delivered [M]. Every catalogue read goes to origin.

## Confirmed issues

1. No edge caching of catalogue responses [M].
2. Each sequential call pays the 0.35 s floor [M].

## Unverified

- DNS resolution time, TLS handshake time separately, and HTTP/2 use.
- In-app connection reuse (Dart keeps connections alive; the app's real per-request cost was not measured).
- Retry behaviour, timeouts, cancellation, and request deduplication. Not traced.
- Realtime subscription count and payload.
