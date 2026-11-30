# Business Capability Inventory — Assistant Baseline

Status labels: **Implemented** means code is present in this repository; it does not imply live verification against TEST. **Blocked** means the requested safe integration cannot currently be performed under documented safeguards.

| Domain | Existing assistant path | Permission/scope and risk | Status / gaps |
|---|---|---|---|
| Sales, order, payment and dining aggregates | `AdminAssistantLiveDataRepository`; `admin_assistant_order_metrics`, `admin_assistant_payment_metrics`, dining summary RPCs | RPC checks staff, relevant read permission and assigned branch; read-only aggregates | Implemented; deterministic natural-language routing, no model-selected tools or verified report export |
| Inventory and movements | Live data repository and existing inventory repositories/RPCs | Existing staff permissions and branch checks | Implemented for recognized read requests; no general planning or replenishment execution |
| Product/category catalog | Scoped catalog reads; catalog action router/service and preview/execute RPCs | Catalog write permission; inventory permission and branch scope for stock; preview and confirmation for writes | Product/category create/update implemented; no model tool loop, no comprehensive UI context binding |
| Coupons | Coupon reports and catalog action service | Read/write permission checks; activation has a separate preview/confirmation | Implemented for selected operations; no campaign lifecycle coverage |
| Orders | Scoped search/details and preview/execute actions; POS creation preview | Orders permissions and branch scope; explicit confirmation | Implemented for selected search/status operations; not all order operations exposed |
| Customer directory/history/loyalty | Scoped reads in live data repository and RPCs | Customer/loyalty permissions and server-side branch controls | Implemented for recognized queries; sensitive output minimization requires continued review |
| Marketing campaigns, segments, delivery | Marketing modules exist in app; assistant campaign draft service is absent in current working tree | Existing marketing permissions/consent and approvals | Not currently exposed as verified assistant tools |
| Employees/permissions | HR and identity modules/RPCs exist | Highly restricted employee and role permissions | Not exposed; must remain unavailable until separately reviewed |
| Subscriptions, delivery, content, reports | Existing application modules/services | Domain-specific permissions and branch/org rules | Not comprehensively exposed; inventory these before tool registration |
| Customer agent | Separate customer assistant mode/provider configuration and customer product knowledge exist | Customer identity only; no admin tool access | Separate mode exists; full isolation and feature coverage not comprehensively verified in this pass |
| Conversations, task history, approvals, evaluations | No persistent admin conversation/task registry found in current admin assistant path | Must be user-isolated and audit-safe | Not implemented in admin assistant; DB work blocked pending backup and migration reconciliation |

Detailed operation-level permission, schema, side-effect, and branch mapping is still required before expanding the registry.
