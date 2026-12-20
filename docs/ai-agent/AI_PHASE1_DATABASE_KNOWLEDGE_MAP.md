# Phase 1 — Café Database Knowledge Map

**Date:** 2026-12-20
**Method:** Read-only metadata, exact aggregate counts, and public catalog reads against the connected project. No customer record, order row, contact detail, or secret value was selected.

## Project and exposure

- Project: cofee-resturant-new-app, ref webzzasosevzymftgszn, PostgreSQL 17.11, ACTIVE_HEALTHY.
- The repo config identifies the same ref and labels it production. Current platform records also treat main as PRODUCTION; older notes disagree and call it a shared TEST project. No dev branches were listed. I treated it as production.
- PostgREST's configured API schemas are public, graphql_public, identity, core, catalog, orders, inventory, payments, loyalty, marketing, and engagement. The ai, subscriptions, and floor schemas are not in that list; their protected use must go through server functions/RPCs where provided.
- RLS metadata shows no ordinary table/partition with RLS disabled in the listed application API schemas. Counts of policies by schema include catalog 31, core 20, identity 15, inventory 5, loyalty 9, marketing 32, orders 15, payments 10, engagement 16, and public 9. This is metadata evidence, not an authorization penetration test.
- Relevant indexes exist: catalog.products 7, catalog.branch_product_pricing 3, inventory.branch_stock 5, core.branches 4, and core.branch_pickup_windows 2. Search/product alias tables also have indexes. Index presence does not establish query plans or latency.

## Relevant schemas and observed row counts

| Area | Tables/relations found | Current count evidence |
|---|---|---|
| Branch/catalog | core.branches, catalog.products, categories, product_option_groups, option_groups, option_values, branch_product_pricing, bundles, bundle_items, product_search, aliases/images | 2 branches; 150 products, 75 active and non-archived; 6 categories; 2 option groups; 4 option values; 4 bundles and 12 bundle items; 0 branch price overrides. |
| Branch stock | inventory.branch_stock, raw_material_stock, movements and materials | branch_stock has 0 rows. Product availability cannot be equated to physical on-hand inventory from this snapshot. |
| Orders and pickup | orders.orders, order_items, status history/events, pickup_slot_capacity; core.branch_pickup_windows and exceptions; floor.reservations | Orders 0; order items 0; pickup slot capacity 0; branch pickup windows 6; reservations 0. |
| Payments | payments.payment_transactions, attempts/events/refunds, reconciliation and settlement records | payment_transactions 0. No revenue, refund, tax, or outstanding-balance benchmark can be derived from actual transactions. |
| Customer/loyalty | identity.profiles, addresses, loyalty.loyalty_accounts, rewards, transactions, engagement | Loyalty accounts 0. Profile rows were not read. |
| Coupons/marketing | marketing.coupons, coupon-product/category links, redemptions and campaigns | 2 coupons; 0 redemptions. Campaign contents/recipients were not inspected. |
| Subscriptions | subscriptions.subscriptions, plans, plan-product/branch links, usage/consumption/events | 4 plans and 1 subscription by aggregate count. The subscription row and customer identity were not read; no individual balance can be reported. Schema is not in PostgREST's configured schemas. |
| AI knowledge/runtime | ai.product_knowledge, knowledge_articles, assistant_admin_config, provider usage/request-history/policy acknowledgements | Product knowledge 0; knowledge articles 0; admin config 1; provider request history 0; daily provider usage 0; provider policy acknowledgements 0. |

Counts describe the observed state at query time, not historical lifetime behavior. Empty current tables make several features present in schema but unsupported for a meaningful real-data accuracy test.

## Relationships and trusted calculation paths

### Catalog and branches

- catalog.products.category_id → catalog.categories.id.
- catalog.product_option_groups.product_id → catalog.products.id; group_id → catalog.option_groups.id; catalog.option_values.group_id → catalog.option_groups.id.
- catalog.branch_product_pricing.product_id → catalog.products.id; branch_id → core.branches.id.
- inventory.branch_stock.product_id → catalog.products.id; branch_id → core.branches.id.
- Bundles connect through catalog.bundle_items.bundle_id → catalog.bundles.id and product_id → catalog.products.id.
- catalog.resolve_effective_price(p_branch_id, p_product_id, p_option_value_ids) is a STABLE SECURITY DEFINER function. It returns unit price, currency, availability, modifier delta, regular price, and discount percentage after option validation. catalog.search_products is also STABLE SECURITY DEFINER and accepts query, branch, category, price bounds, sort, page, and page-size.
- A read-only sample at one active branch returned these current effective prices (no selected modifiers): Al Baha Colombian Tolima 250g — SAR 45.00; Al Baha Ethiopian Shalshali 250g — SAR 59.00; Al Baha Guatemala Lucia 250g — SAR 69.00; Alfredo Espresso Ethiopian — SAR 12.00; Almond Croissant — SAR 13.00. Each was marked catalog-available with 0% discount by the function. This does not prove inventory is physically in stock or that every branch has the same status.

### Orders, payment, and customer joins

- orders.orders.branch_id → core.branches.id; user_id → identity.profiles.id; delivery zone, table, and reservation references connect to their corresponding core/floor records.
- orders.order_items.order_id → orders.orders.id; product_id → catalog.products.id. Product name, price, and discount snapshots exist on order lines so historical lines should be evaluated from stored snapshots rather than today's product price.
- marketing.coupon_redemptions links to coupons, orders, and user profiles.
- loyalty.loyalty_accounts and loyalty_transactions are profile-linked.
- Payments have transaction, attempt, event, refund, and reconciliation tables; no transaction rows are currently available. Do not infer paid revenue from order totals alone.

### Admin analytics and controls

The Admin Agent source maps business questions to RPC-backed tools, including get_order_metrics (admin_assistant_order_metrics), get_product_performance, get_product_stock, get_payment_metrics, get_coupon_report, get_loyalty_overview, get_subscription_metrics, and get_branch_pickup_schedule. These are caller-token, permission-scoped server calls. Several action tools are named prepare_* and are preview/confirmation gated. They were not invoked.

Useful formulas for a future independent benchmark must be pinned before comparing answers:

- **Gross item sales:** sum order_items.line_total for the defined eligible order statuses and placed-time window.
- **Net sales:** gross item sales minus item/order discounts and refunds, with tax and delivery fees reported separately unless the chosen business definition explicitly includes them.
- **AOV:** net or gross sales (choose and label) divided by the matching completed/paid order count; do not divide by all created orders silently.
- **Growth:** (current_period - prior_equal_period) / prior_equal_period × 100; if the prior period is zero, report undefined rather than an infinite percentage.
- **Low stock:** compare on-hand minus reserved quantity against the configured reorder level, scoped to one authorized branch. Current branch_stock is empty.

These are benchmark definitions, not assertions that the current RPCs use identical formulas; future test fixtures must compare each RPC's documented formula with an independent SQL calculation.

## Data quality and capability gaps relevant to AI

1. Product price and catalog status can be grounded today. Branch stock, branch price overrides, and pickup slot capacities are empty, so inventory and real-time pickup capacity questions cannot be validated from current rows.
2. Orders, order lines, payment transactions, reservations, loyalty accounts, and coupon redemptions are empty. Revenue, retention, cancellation, refund, coupon performance, and customer-order reasoning have no meaningful ground truth.
3. Four subscription plans exist and one subscription exists, but the individual row was deliberately not read. Customer-specific remaining cups/usage requires an authenticated synthetic account and permission-safe test environment.
4. The Customer knowledge tables are empty. The app has local FAQ/product knowledge and a server retrieval path, but there are no live server knowledge records to evaluate for relevance or freshness.
5. base_price is a reference field; use catalog.resolve_effective_price with exact branch and option IDs for charged-price ground truth.
6. There are two branches, but no branch override/stock rows. Branch-specific differences are not evidenced by the current catalog counts.

## What was not inspected

No identity.profiles or address rows, order details, payment payloads, staff identities, customer conversations, subscription identities, marketing recipients, API key values, or unminimized logs were read. No data, schemas, indexes, functions, policies, or credentials were changed.
