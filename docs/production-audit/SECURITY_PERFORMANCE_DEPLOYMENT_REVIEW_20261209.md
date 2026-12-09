# Security and Performance Deployment Review

**Status:** prepared for owner review; nothing in this package has been applied to hosted Supabase.

## Deployment package

- Database migrations: `supabase/migrations/20261209071012_cart_revision_idempotency.sql` and `supabase/migrations/20261209100000_catalog_search_normalize_input.sql`.
- Edge Functions: `catalog-search`, `moyasar-prepare-payment`, and `moyasar-charge-saved-card`.
- Customer client: durable cart operation journal, conflict rebase, versioned checkout quote/order submission, and profile-mode suppression of cart and marketing-event writes.
- Admin client: avoid redundant navigation refreshes and poll requests when the user cannot see those counters.

**Proposed deployment order after hosted-schema validation and explicit owner approval:** apply the two migrations in timestamp order, deploy the three listed Edge Functions, then release the Customer client that uses the versioned RPCs. This order is prepared but not authorized or executed.

## Contract and security changes

Cart reads return the caller's active cart, its server revision, and its lines from one RPC. Writes use an expected revision and operation UUID. The server serializes mutations by authenticated customer, performs compare-and-swap, and records a private idempotency receipt. Explicit revision conflicts rebase semantic line deltas; transport-unknown outcomes retry the same pinned payload and operation UUID. Row triggers increment revisions for item and option mutations, including server and checkout paths.

The versioned snapshot/CAS/idempotency contract is the only application cart mutation contract. The public unversioned `replace_cart`, item-level mutation, cart creation, and cart-scoped coupon-validation endpoints are removed; unversioned quote/order entry points have no client execution grants. Coupon validation checks the locked revision and reads server-priced rows without rewriting the cart. Quote, scheduled checkout, payment preparation, and finalization carry the expected cart revision. RLS, owner checks, server pricing, option validation, and rate limits remain in force.

Search still identifies authenticated callers through Auth and enforces the existing guest/user limits. Requests with the public key skip the unnecessary Auth lookup and use the existing trusted-ingress guest identity. The SQL change uses normalized Arabic input for both matching and ranking. Per-request phase timing is logged only inside the Edge Function; these changes require Edge deployment before live before/after timing is available.

## Operational effects

- This is the first production release; legacy Customer compatibility is not supported. Publish the Customer client and SQL migration as one release unit.
- The migration emits a PostgREST schema-cache reload after changing the RPC signatures.
- The `orders.cart_mutation_receipts` table is private and not granted to application roles. It grows with successful cart operations; retention policy is a post-release operational decision and is not added here because deleting receipts too early weakens idempotent retry guarantees.
- No migration or Edge Function has been applied to hosted Supabase. Approval to deploy remains separate.

## Verification evidence

- Supplied PostgreSQL tools: PostgreSQL **17.12**; Supabase CLI **3.4.0**. The catalog normalization migration applied successfully. The cart migration was applied to the isolated replay database; after subsequent contract corrections, its changed SQL functions and retired-RPC drops were applied and exercised individually. Arabic normalization, cart CAS/idempotency/stale-revision, coupon read-only revision, trusted rate-limit/ACL, and Moyasar finalization SQL regressions passed.
- Flutter cart/checkout/payment regression command (`cart_sync_race_test`, `checkout_cubit_test`, `checkout_payment_flow_test`, `cart_cubit_test`, `supabase_order_repository_atomic_test`, and `migration_chain_dependency_test`): **74 passed** after adding an awaitable local-cart persistence barrier and synchronizing the persistence assertions. The initial run of those same six files exposed three tests reading SharedPreferences before queued writes finished. The earlier 61 and 63 totals were not captured with a reproducible identical command; this is the current comparable result.
- `flutter analyze --no-pub --no-plugins` completed in 310.9 seconds with **189 analyzer diagnostics** and exit 1. The cart/checkout/payment paths showed style warnings (initializing-formals and unnecessary `!`); this is not a clean analyzer pass. The attempted narrower `dart analyze lib/features/cart` did not complete within its bounded run and was stopped.
- Moyasar prepare-payment and saved-card Edge tests: **3 passed** with mocked transport and `--allow-env`.
- The full historical migration replay stopped before these target migrations at unrelated migration `305_delivery_status_security_completion.sql`, whose postflight expects a legacy delivery-status RPC absent from the replay schema. The target migrations were then applied and exercised directly in the disposable database. The Moyasar SQL test used the local `phone_verified_at` column shim because replay stopped before its historical prerequisite. This is not a clean end-to-end replay of the full historical chain.
- Supabase local status cannot start because Docker/Podman is unavailable. No hosted migration, Edge deployment, provider transaction, or business write was performed.
- The approved 10-user diagnostic run is prior evidence only. Its image route succeeded 10/10; the run aborted on a Node HTTPS socket-queue timeout in `catalog-search`, which occurred before evidence of an HTTP response. This does not establish a passing 10-user stage and was not repeated.
- No higher concurrency run, real provider transaction, or hosted business write was performed.

## Recovery plan

If a post-apply defect appears, pause rollout and use a forward corrective migration. Do not remove revision checks, receipts, or grants as a rollback shortcut: that would re-enable stale-cart overwrites or duplicate mutations. The first Customer release and the migration must be deployed together; there is no supported legacy-client path.

## Owner approval boundary

This is one review package, not deployment authorization. Applying either migration or deploying any listed Edge Function requires separate explicit approval. A repeat live 10-user stage also requires a fresh safety preflight and separate approval after deployment and local validation. Production deployment approval remains separate from local source/test readiness.

## Remaining blockers

- **External:** hosted schema and migration-history reads for `webzzasosevzymftgszn` fail with CLI `401 Invalid access token`. Therefore current RPC dependencies, permissions, triggers, pending payment state, and recovery artifacts could not be verified against production. No deployment approval is requested until read-only access is restored and the exact files are validated against that schema.
- **External:** the complete historical migration chain is blocked by the unrelated migration 305 replay postflight; the cart migration was initially applied to a disposable replay database, then later corrections were exercised individually, and the search migration applied fully. This is not a full application of the final cart migration file against the authoritative hosted baseline. Docker-backed Supabase `db reset` remains unavailable.
- **External:** clean Customer emulator is not attached in this worktree (only the existing `emulator-5554` is visible; it will not be cleared). Sustained Flutter VM Service measurements remain uncollected.
- **External:** authenticated Admin browser performance instrumentation is still not available; previous dashboard rendering verification is not a performance measurement.
- **Non-critical:** the earlier ten-user run remains aborted and search remains unverified after local optimization. No scaling claim above the completed five-user stage is made.
