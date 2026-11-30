# AI Tool Registry — Current and Target

**Current state:** `supabase/functions/ai-assistant/admin-agent.ts` now contains a centralized model-facing allowlist for four read-only tools. The model receives those definitions per request and may select them through OpenRouter function calling. Writes continue through existing Flutter preview/confirm flows and are not model-invokable. The registry is code-defined, not yet database-administered or dynamically enableable.

| Capability family | Existing operation | Class | Risk / gate |
|---|---|---|---|
| Business metrics | Order, payment, dining summaries | Read | Server permission and branch checks |
| Inventory | Inventory snapshot and movement reads | Read | Server permission and branch checks |
| Customer | Directory, order history, loyalty snapshot | Read | Sensitive fields minimized; server permission/scope checks |
| Catalog | Product/category lookup and save | Read/write | Writes require permission, server preview, confirmation, stale-state check |
| Coupon | Report, save, activate | Read/write | Writes require permission, preview and explicit confirmation |
| Order | Search/details and selected status actions | Read/write | Server branch checks and action-specific approval |
| POS order | Prepare and create order | Write | Server-side approval token and explicit confirmation |

Registered native tools today: `get_order_metrics`, `get_payment_metrics`, `get_dining_summary`, and `get_inventory_movement_metrics`. Each has JSON parameter metadata, required permission metadata, read-only risk classification, and a fixed RPC handler. Runtime authorization is enforced by the target RPC with the authenticated caller JWT. The LLM cannot choose an RPC name, table, SQL, service role, or handler.

## Required registry contract

Each future entry must include stable ID and version, domain, user-facing description, strict input/output schema, handler, permission, role, organization/branch policy, read/write class, risk tier, confirmation rule, idempotency behavior, timeout/retry bound, audit policy, and enablement state. Registration must be reviewed; database tables/RPCs are never auto-discovered. Runtime authorization is always re-evaluated server-side from the authenticated actor. Registry metadata is not itself an access control.
