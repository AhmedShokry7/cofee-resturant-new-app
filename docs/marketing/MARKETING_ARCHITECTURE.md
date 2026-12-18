# Marketing OS architecture

## Runtime shape

- The staff interface is a Flutter admin workspace with eight primary destinations: overview, campaigns, content calendar, audience/customers, automation/recovery, advertising, analytics/reports, and integrations/settings.
- Campaign lifecycle operations continue through the existing marketing repository/cubit. Marketing-specific read and setup operations are grouped in `MarketingWorkspaceRepository` and call Supabase RPCs.
- The customer Flutter app records first-party product, category, cart, checkout, app-open, and notification events through `MarketingEventRecorder`. The recorder skips signed-out sessions and treats telemetry as best-effort.
- Trusted lifecycle events (registration, completed order, coupon redemption) are intended to be authored by PostgreSQL triggers. The completed-order event is tied to the source order and deduplicated by the database uniqueness rule.
- The additive SQL foundation is `supabase/migrations/20261130160000_marketing_cloud_foundation.sql`. It is not applied to a remote database.

## Trust boundaries

The client RPC accepts an allowlist of customer-observable event names and validates identifiers/properties. Server-only lifecycle events are rejected from the client RPC. Provider secrets must be held in server-side secret storage; the current UI stores only account labels and connection metadata. Sending or scheduling messages must additionally enforce consent at execution time.

## Current gaps

Workflow and recovery records have draft/schema foundations but no durable worker. Provider setup has no OAuth callback, secret binding, account discovery, or delivery adapter. Calendar views do not yet represent a complete server-backed month/week/day scheduler. Advertising and marketing AI are not operational. Attribution is only a first-party event foundation and is not a complete multi-touch reporting pipeline.

## Deployment status

The user confirms the database is still under development. No target identity, ledger, restore point, or remote migration application is recorded. Treat this architecture as development work, not a production deployment description.
