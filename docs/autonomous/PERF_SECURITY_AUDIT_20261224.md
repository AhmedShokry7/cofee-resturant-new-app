# Performance, scalability and security audit — 2026-12-24

Scope: Customer Flutter app (repo root) + Admin app where shared, against
Production Supabase project `webzzasosevzymftgszn` (read-only queries only;
no production writes in this audit except the previously recorded
`20261224120000_subscription_qr_preview`). Client evidence is from source
inspection of the current tree; database evidence is live read-back.

## Verdict in one line

The code is built like a serious product (bounded queries, batched reads,
RLS everywhere, secure session storage), but the **hosting plan is the
ceiling**: the project is on Supabase Free, which cannot carry millions of
users regardless of code quality, and the per-user Realtime connection is
the first wall it hits.

## Performance / scalability evidence

### Client (measured in code, not guessed)

- Catalogue reads are bounded and batched: explicit column lists (no
  `select('*')` on hot paths), id batches of 40 with at most 3 concurrent
  requests (`SupabaseProductRepository._readIdBatches`), one bounded retry
  on transient errors only, limits everywhere (`CatalogLimits`: products
  100, featured 10, best sellers 10; categories load `limit: 60`; orders
  list `.limit(safeLimit)`).
- Home/catalog loads run their independent reads under one `Future.wait`
  (products + bundles + categories resolve together before `isLoading`
  drops), SDK-level personal-bundle image signing runs in parallel, and
  the startup gate renders immediately with a 15s bounded bootstrap and
  background services started `unawaited` after readiness
  (`lib/main.dart`, `StartupGate`).
- Images decode at display size: `DbImage` computes a decode width from
  the target size and passes `cacheWidth`/`memCacheWidth`; profile photos
  use `ResizeImage` at physical-pixel size (`ProfileAvatar`).
- Grids/lists are virtualized (`SliverGrid` in `ProductsGridView`,
  builders elsewhere); the categories/products payloads are capped, so
  frame count does not grow with catalogue size on the customer side.
- Category cache stores labels only (never prices/availability), so a
  cold start paints tabs instantly without a commercial-data risk.

### Database (live read-back)

- Size today: 46 MB, ~28 connections, users=2, orders=10 — i.e. all
  current numbers are pre-scale and say nothing about load behaviour.
- Hot tables are indexed and index-driven: `orders` 284k index scans vs
  321k seq scans, `order_items` 277k vs 20k, `products` 160k vs 100k.
- `orders.carts` shows 122M seq scans vs 4k index scans at only 10 rows:
  on a 10-row table the planner always seq-scans, so the ratio is not by
  itself a defect; the signal to watch is query *frequency* (cart reads
  on shell refresh). `pg_stat_statements` is not installed, so per-query
  call counts could not be read back. Indexes exist for the lookups that
  matter (`uq_carts_one_active_per_branch (user_id, branch_id)`,
  `ix_cart_items_cart`, partial `ix_carts_expires`).

### The hard ceilings (Supabase plan limits, checked 2026-12-24)

| Resource | Free (current) | Pro | Millions of users |
|---|---|---|---|
| Monthly active users | 50,000 | 100,000 incl., then $0.00325/MAU | 1M MAU ≈ $2,925/mo overage alone |
| Realtime peak connections | **200** | 500 incl. (+$10/1,000) per billing page; limits page states 10,000 concurrent | The app opens one always-on Realtime channel per signed-in app instance — simultaneous users are capped by this first |
| Egress | 5 GB + 5 GB cached | 250 GB incl., then $0.09/GB | Catalogue images dominate; public `product-images` bucket serves full-size originals |
| Database | 500 MB, shared CPU, 0.5 GB RAM, no backups, pauses after inactivity | 8 GB included, hourly compute scaling | Nano compute cannot absorb millions-user query rates; needs compute scaling + PgBouncer tuning + read replicas/CDN |
| Edge invocations | 500k/mo | 2M incl. | Payment/AI edges become a cost line, not a wall, on Pro |

**Conclusion:** "millions of simultaneous users" is not reachable on the
current plan at any code quality. The realistic ladder is: Pro (100k MAU,
background backups, scalable compute) → egress engineering (image
transforms/CDN cache headers on `product-images`, cached egress) →
Realtime diet (the shell feed already binds only the active tab, ≤18
tables, 350ms debounce; at very large scale the push model should move to
FCM/APNs + pull-on-foreground) → load testing against a staging project
with production-shaped data before any such claim is made. No load test
was run against production in this audit, correctly.

## Security evidence

### Verified good (live read-back + code)

- **RLS is enabled on every application table.** Zero tables without RLS
  in `public/core/catalog/orders/subscriptions/identity/engagement/
  kitchen/inventory`. The only RLS-off tables project-wide are system
  schemas (`realtime.*`, `vault.secrets`, `net.*`, `postgrest.config`,
  `supabase_migrations.*`, `_ops.migration_log`) which are not exposed
  through the Data API.
- **Sessions** persist through `FlutterSecureStorage`
  (`supabase_auth_storage.dart`: keychain/keystore), `persistSession` +
  `autoRefreshToken` on.
- **No secrets in git:** no commit in any ref contains a real `.env`
  (verified across `git log --all`); only `.env*.example` templates are
  tracked. The `service_role` key is never referenced by client code
  (documented invariant in `app_config.dart` and by construction in the
  repositories, which use the anon/publishable key + RLS).
- **Storage:** `avatars`, `customer-bundle-images`,
  `hr-private-documents`, `invoice-documents` are private with
  owner-folder policies (`avatars_select_own_folder`:
  first path segment = `auth.uid()`); only `product-images` is public,
  with staff-write policies on its subfolders.
- **Anonymous SECURITY DEFINER surface is minimal:** exactly three
  public functions are anon-executable — `product_review_list`,
  `product_review_summary` (public catalogue reviews, intended) and
  `admin_invitation_lookup`, whose body was read back: it returns data
  only for a valid, unexpired, pending invitation token (UUID, unguessable)
  and discloses email/name/role/branch for that invite — by design for
  the invite acceptance screen. All customer RPCs (including the new
  `preview_subscription_qr`) deny anon.
- Rate limiting exists on the client edge boundary (`rate_limit_client`)
  and the payment/auth flows run through quota-enforcing Edge Functions;
  order/cart mutations are idempotency-keyed server-side.

### Residual risks / actions (ranked)

1. **No backups on Free + production data.** RESUME already records this;
   it is the single largest operational risk. Move to Pro (daily backups,
   7-day retention) before real user volume, and rehearse a restore.
2. **Auth password policy could not be read back via SQL**
   (`auth.config` is not a SQL table on this project). Verify in the
   dashboard: minimum password length ≥ 8 (Supabase default is 6),
   leaked-password protection on, email confirmation policy as intended.
3. **Realtime `messages_*` partitions** show daily tables — confirm the
   retention/partition-drop job exists so the 500 MB Free database quota
   is not consumed by realtime WAL history (currently 46 MB total, so
   not yet an issue).
4. **Egress cost centre:** `product-images` is a public bucket serving
   originals; at scale add Supabase image transforms or a CDN with long
   cache headers (cached egress is 1/3 the price) before MAU grows.
5. **Load-test gap:** no staging load test exists. Any "millions of
   users" claim needs k6/JMeter against a staging project with seeded
   production-shaped data, watching PostgREST p95, Realtime joins/sec and
   pool saturation — production must not be the test target.

## What was not done

- No pentest, no authenticated penetration attempt, no production load
  test (by design — shared production with real financial records).
- No code changes in this audit except the Your Profile avatar revert
  that preceded it; findings above are recommendations, not applied
  fixes, except where already recorded in earlier migrations.
