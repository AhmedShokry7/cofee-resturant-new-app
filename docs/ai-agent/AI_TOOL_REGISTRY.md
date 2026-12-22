# AI Tool Registry — Current and Target

**Current state:** `supabase/functions/ai-assistant/admin-agent.ts` contains a centralized, code-defined registry of 53 model-selectable tools: 36 reads and 17 confirmation-gated write previews. The model receives registered definitions dynamically for the authenticated admin profile. Each write preview calls a server RPC; the RPC rechecks permission, identity/session, record state and expiry before execution. The registry is not database-administered, and this count does not represent complete application coverage. The read-only HR workforce summary reuses `admin_hr_dashboard`, requires `hr.employee.read`, passes no model-selected branch ID, and projects only aggregate employment counts. Some assistant migrations are represented in the hosted ledger under aliases; migration presence does not prove live behavior. See the capability inventory and Phase 3.3 report for individual evidence.

| Capability family | Existing operation | Class | Risk / gate |
|---|---|---|---|
| Business metrics | Order, payment, dining summaries | Read | Server permission and branch checks |
| HR workforce | Aggregate headcount and employment-status counts through `admin_hr_dashboard` | Read | Requires `hr.employee.read`; the RPC applies accessible branch scope and the agent removes employee, attendance, finance and payroll fields |
| Inventory | Inventory snapshot and movement reads | Read | Server permission and branch checks |
| Customer | Directory, order history, loyalty snapshot | Read | Sensitive fields minimized; server permission/scope checks |
| Catalog | Product/category lookup and save | Read/write | Writes require permission, server preview, confirmation, stale-state check |
| Product modifiers | Effective option groups and values for one searched product | Read | Permission-checked RPC uses the same scope resolver as checkout; outputs are bounded and projected |
| Product modifier pricing | Per-product option value price delta override | Write | Confirmation-bound to exact product/value and current default/override state; changes only that product, preserving the shared group default |
| Coupon | Report, save, activate | Read/write | Writes require permission, preview and explicit confirmation |
| Order | Search/details and selected status actions | Read/write | Server branch checks and action-specific approval |
| Branch product pricing | Managed branch lookup and product discount preview | Read/write | Requires catalog write permission and managed-branch scope; omitted discount dates are preserved; stale values reject execution |
| Branch product availability | Managed branch lookup and exact product/branch availability preview | Write | Confirmation-gated; server checks current branch scope, rejects stale pricing rows and featured products that cannot be disabled, and verifies only the selected branch |
| Branch product price | Managed branch lookup and exact product/branch price override preview | Write | Confirmation-gated; can restore base price, rejects stale rows, and verifies the effective branch price while preserving discounts and availability |
| Categories | Bounded category directory and model-selected category updates | Read/write | Uses `catalog.category.write` independently of product permissions; only exact searched records can be updated, and requested fields are read back after confirmation |
| Category activation | Exact category state preview | Write | Uses `catalog.category.write`; actor/session-bound, stale-state checked, replay-safe, audited, and verified after confirmation |
| Delivery zones | Search and confirmation-gated update of fee/name/active metadata | Read/write | Requires `settings.write` and managed branch scope; exact searched zone, actor/session, full-row stale check, preview expiry and replay receipt; geometry is preserved; both migration versions appear in the hosted ledger, but authenticated write/readback verification is outstanding |
| Branch pickup schedule | Managed settings branch directory and weekly windows plus next 31 days of exceptions | Read | Requires `settings.write` and managed branch scope; bounded results omit internal schedule IDs; migration unapplied |
| Branch overview | Managed branch counts, active state and daily open/close times | Read | Dedicated RPC applies the app's global `settings.write` permission and assigned-branch scope before aggregation; omits contact, staff and order fields; migration unapplied |
| Kitchen board | Bounded live ticket statuses, order numbers and item counts | Read | Existing `kitchen.read` RPC checks branch scope; model projection omits customer names, notes, items, ticket and order IDs |
| Kitchen ticket status | Forward queued→preparing→ready→completed transitions for one exact order number | Write | New preview requires `kitchen.read` and `kitchen.manage`, actor/session and branch scope, stale ticket/item/order checks, explicit confirmation, existing kitchen RPC execution and persisted readback; migration unapplied |
| Notifications | Aggregate volume, type split, read state, reachable customers and push delivery health | Read | Reuses `admin_notification_metrics()` guarded by `notifications.read`; projects numeric aggregates only, without message text, customer IDs or device tokens |
| Financial reconciliation | Paid order totals, invoice readiness, mismatch counts, VAT, refunds, adjustments and net sales | Read | New aggregate-only wrapper requires `payments.read`, enforces a maximum 366-day period and checks requested branch scope; source RPC remains unbounded internally, migration unapplied |
| Banners | Search bilingual banners with publication window, target type and linked product/category counts | Read | New bounded directory RPC requires `settings.write` and omits image URLs and linked record IDs; migration unapplied |
| Banner publication | Publish or move one banner to draft | Write | Exact complete-directory resolution; actor/session-bound preview, stale-row rejection, explicit confirmation, idempotent execution receipt and saved-state verification; migration unapplied |
| Customer audience segments | Search active audience segments by name and description | Read | New bounded directory requires `marketing.audience.read` and omits rule values and customer records; migration unapplied |
| Marketing campaign | Metrics, bilingual untargeted draft, and exact-segment targeted draft | Read/write | Draft requires `marketing.create`; targeted draft also requires `marketing.audience.read`; both require explicit confirmation and remain unscheduled |
| POS order | Prepare and create order | Write | Server-side approval token and explicit confirmation |

Registered tools cover selected order/payment/dining reads, inventory metrics and material search, customer search/history/activity, notification and push-delivery aggregates, loyalty and subscription aggregates, product sales/stock, catalog search and category directory/update, effective product modifiers and per-product modifier pricing, managed delivery-zone directory and metadata updates, catalog previews, branch-scoped product discount, availability, and price previews, order status actions, coupon reporting/drafts/activation, marketing campaign metrics, and bilingual campaign draft previews. Modifier price overrides affect one product and preserve the shared group default. Branch discount changes preserve branch price and availability; branch availability changes preserve discount and branch price; branch price changes preserve discounts and availability. Delivery-zone updates preserve geometry and change only metadata for the selected managed branch. Campaign drafts have no selected audience and cannot be submitted, scheduled, or sent through this operation. Coupon creation is limited to all-products inactive drafts; other business modules remain gaps. Search the live registry for authoritative names and schemas; coverage limitations are in `BUSINESS_CAPABILITY_INVENTORY.md`.

Tool outputs may be normalized and bounded by the capability before they reach the model or conversation context. The model cannot choose an RPC name, table, SQL, service role, or handler. Runtime authorization is still enforced by the target RPC with the authenticated caller JWT. Existing conversation references are hints only and never replace a fresh scoped read.

## Server execution lifecycle

`admin_ai_conversation_task_runs` remains a client-reported diagnostic trace.
It is not evidence that a tool ran. Edge-owned agent execution is recorded in
`admin_ai_agent_task_runs` and `admin_ai_agent_task_steps` through service-role
checkpoint RPCs. The Edge saves a plan and dependency metadata before each
tool batch, claims each step before invoking its registered handler, and stores
only bounded outcome codes and result hashes. Completed read-step attempts are
audited without persisting arguments or business result payloads.

An interrupted read-only plan can be resumed explicitly from the workspace.
The server verifies the same staff owner, conversation, saved user-message
ordinal/hash, and exact pre-existing tool/dependency metadata, then re-runs
authorized reads to rebuild current context. A recent active invocation blocks
a second claim. Changed or newly proposed steps are rejected. Plans containing
write previews cannot use this route.

Write previews use `admin_ai_tasks`; they remain pending until explicit user
confirmation and a verified database receipt. Consumed writes recover through
receipt verification and never replay the business operation. Owner-scoped run
cancellation revokes unconsumed linked previews, refuses recent active calls
and consumed writes, and records the requesting staff, time and bounded reason.
Each Agent invocation claims a 90-second server lease, heartbeats every
25 seconds, and includes a monotonically increasing generation in all plan and
step writes. Total lease claims are limited to five, including initial
acquisition, and read steps to three starts;
tokens are hashed at rest. A stale worker cannot update a recovered or cancelled
run. The action cancellation RPC locks the source preview before it marks a
task cancelled, and fails closed if the preview is consumed or missing so the
caller must recover the receipt.
These run/step migrations are local evidence only until genuine Auth, isolated
UI-to-Edge-to-database behavior and recovery are verified; production was not
used for the local tests.

## Required registry contract

Each future entry must include stable ID and version, domain, user-facing description, strict input/output schema, handler, permission, role, organization/branch policy, read/write class, risk tier, confirmation rule, idempotency behavior, timeout/retry bound, audit policy, and enablement state. Registration must be reviewed; database tables/RPCs are never auto-discovered. Runtime authorization is always re-evaluated server-side from the authenticated actor. Registry metadata is not itself an access control.
