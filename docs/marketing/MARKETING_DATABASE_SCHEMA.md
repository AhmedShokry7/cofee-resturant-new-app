# Marketing database schema

Updated 2026-11-30. Proposed forward migration: `supabase/migrations/20261130160000_marketing_cloud_foundation.sql` (not confirmed applied).

## Existing entities reused
- `marketing.campaigns`, `marketing.campaign_versions`, `marketing.campaign_segments`, consent events/states, campaign execution RPCs.
- `orders.carts`, `orders.cart_items`, `orders.orders`, `orders.order_items` remain the source of truth for carts and completed purchases.
- `identity.profiles`, `core.branches`, and existing loyalty/subscription schemas remain authoritative.

## Additive entities
- `marketing.events`: first-party event ledger; event UUID primary key; order link unique for completed-purchase dedupe; branch/user/campaign/time indexes.
- `marketing.provider_connections`: non-secret provider/account state and capabilities. Secrets are intentionally excluded.
- `marketing.workflows`, `marketing.workflow_runs`: versioned definitions and durable run state.
- `marketing.jobs`: idempotent queue rows with availability, lock, attempt, and dead-letter metadata.
- `marketing.cart_recovery_attempts`: channel attempt and dedupe records.
- `marketing.audit_logs`: actor/action/target/details history.

## Extension
`marketing.campaign_segments` receives description, dynamic/static type, and soft-archive timestamp. Existing rows are not deleted.

`marketing.preview_audience_segment` evaluates rule definitions from profile/order/catalog/loyalty/subscription/cart/consent data and applies branch checks. It currently provides a count on demand; it does not persist memberships. The Flutter editor currently accepts one condition at a time, while the RPC format can combine condition arrays with AND/OR.

## Security model
RLS is enabled for new tables. Client table writes are revoked; server role performs trusted writes. Authenticated access is through permission-gated RPCs and read policies. Events are branch filtered. Cart reads require a managed branch. Client event API refuses `purchase_completed`; a service-only RPC verifies a completed order and enforces one event per order.

## Important limitations
The proposed migration currently does not include provider token Vault records, granular ads/publication/asset tables, workflow worker functions, complete cart event snapshots, RFM materialization, or retention jobs. These are still implementation work. Review all referenced column names against the selected development database before applying.
