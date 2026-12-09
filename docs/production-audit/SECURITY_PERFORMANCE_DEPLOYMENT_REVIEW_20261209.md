# Security and Performance Deployment Review

**Status:** prepared for owner review; nothing in this package has been applied to hosted Supabase.

## Deployment package

- Database migrations: `supabase/migrations/20261209071012_cart_revision_idempotency.sql` and `supabase/migrations/20261209100000_catalog_search_normalize_input.sql`.
- Edge Functions: `catalog-search`, `moyasar-prepare-payment`, and `moyasar-charge-saved-card`.
- Customer client: durable cart operation journal, conflict rebase, versioned checkout quote/order submission, and profile-mode suppression of cart and marketing-event writes.
- Admin client: avoid redundant navigation refreshes and poll requests when the user cannot see those counters.

## Contract and security changes

Cart reads return the caller's active cart, its server revision, and its lines from one RPC. Writes use an expected revision and operation UUID. The server serializes mutations by authenticated customer, performs compare-and-swap, and records a private idempotency receipt. Explicit revision conflicts rebase semantic line deltas; transport-unknown outcomes retry the same pinned payload and operation UUID. Row triggers increment revisions for item and option mutations, including server and checkout paths.

Legacy `replace_cart` remains available for initialization and exact-safe empty carts. It rejects unversioned replacement of a populated cart. Legacy checkout entry points remain callable only when submitted lines exactly match the current server cart; the new client carries the quote revision through synchronous and scheduled checkout and Moyasar finalization. Direct client item mutation RPC grants are revoked. RLS and server-side price/option validation remain in force.

Search still identifies authenticated callers through Auth and enforces the existing guest/user limits. Requests with the public key skip the unnecessary Auth lookup and use the existing trusted-ingress guest identity. The SQL change uses normalized Arabic input for both matching and ranking. Per-request phase timing is logged only inside the Edge Function; these changes require Edge deployment before live before/after timing is available.

## Compatibility and operational effects

- Old Customer versions can read populated carts but cannot write whole-cart replacements until upgraded; they receive a clear revision-required error instead of silently overwriting another device. This is a deliberate fail-closed compatibility boundary and should be included in release notes and staged rollout.
- In-flight legacy checkout/payment requests can complete only if their lines still match the cart; a changed cart blocks finalization rather than charging for stale contents.
- New and old `quote_checkout`/order overloads require a PostgREST schema-cache refresh, included in the migration. Validate RPC overload selection with the deployed PostgREST version before rollout.
- The `orders.cart_mutation_receipts` table is private and not granted to application roles. It grows with successful cart operations; retention policy is a post-release operational decision and is not added here because deleting receipts too early weakens idempotent retry guarantees.
- The new cart SQL has not been replayed against a local PostgreSQL fixture because Docker/Podman and `psql` are unavailable in this environment. Hosted apply must wait for supported isolated migration and regression replay.

## Verification evidence

- Flutter cart sync, race, checkout, payment-flow, marketing-event, and load-harness tests: **78 passed** on the final source state.
- Dart HTTP harness local fast/concurrent and slow-timeout tests: **2 passed**. It uses the same Dart `HttpClient` stack, a global pacing schedule, explicit caps, pooled connections, and no retries. Dart IO does not expose DNS/TCP/TLS subphase timings through this API; it reports scheduling, combined connection/request, response-header, and body timing.
- Deno `catalog-search` and `moyasar-prepare-payment` tests: **13 passed**. `deno check` passed for all three modified Edge Functions.
- Catalog SQL normalization regression test and cart migration were not executed: local Supabase startup requires Docker/Podman, which is unavailable. No hosted migration or Edge function was deployed.
- The approved 10-user diagnostic run is prior evidence only. Its image route succeeded 10/10; the run aborted on a Node HTTPS socket-queue timeout in `catalog-search`, which occurred before evidence of an HTTP response. This does not establish a passing 10-user stage and was not repeated.
- No higher concurrency run, real provider transaction, or hosted business write was performed.

## Recovery plan

Do not apply these changes until the migration and SQL tests pass in the supported isolated Supabase/PostgreSQL stack. If a post-apply defect appears, pause rollout and use a forward corrective migration. Do not remove revision checks, receipts, or grants as a rollback shortcut: that would re-enable stale-cart overwrites or duplicate mutations. Keep the previous Customer binary available for reads, but require the revision-aware build for cart mutation. Revert Edge source only together with a database-compatible forward fix; preserve new RPC signatures until active payment intents and clients have drained.

## Owner approval boundary

This is one review package, not deployment authorization. Applying either migration or deploying any listed Edge Function requires separate explicit approval. A repeat live 10-user stage also requires a fresh safety preflight and separate approval after deployment and local validation. Production deployment approval remains separate from local source/test readiness.

## Remaining blockers

- **External:** supported local Postgres/Supabase runtime is unavailable, so the two SQL regression paths and migration replay remain unverified.
- **External:** clean Customer emulator is not attached in this worktree (only the existing `emulator-5554` is visible; it will not be cleared). Sustained Flutter VM Service measurements remain uncollected.
- **External:** authenticated Admin browser performance instrumentation is still not available; previous dashboard rendering verification is not a performance measurement.
- **Non-critical:** the earlier ten-user run remains aborted and search remains unverified after local optimization. No scaling claim above the completed five-user stage is made.
