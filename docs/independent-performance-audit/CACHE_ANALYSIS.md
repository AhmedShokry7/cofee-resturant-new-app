# Cache Analysis

## Measured

- **Edge cache:** catalogue responses are `CF-Cache-Status: DYNAMIC` with no `Cache-Control` [M]. No edge caching occurs for the measured endpoint.

## Not verified

The client-side cache layers were not traced in this run [U]. For each data type the following remain open: products, categories, branches, banners, offers, published design, images, application settings, and customer information. Memory caching, persistent caching, shared repositories, invalidation, and stale-while-revalidate behaviour all need source confirmation.

## Why content may not appear immediately [S]

Visible content appears only after the network read returns, and no cached copy is rendered first. This is suspected from the 5–10 s gap [M, upper bound], not yet confirmed in code.

## Recommended direction (safe)

- Cache-first rendering of catalogue data (categories, products, branches, banners) with background refresh.
- Stale-while-revalidate with a bounded TTL and an explicit invalidation on catalogue change.
- Do not cache payment amounts, order totals, cart revisions, or any financial state. These must always come from the authoritative source.
