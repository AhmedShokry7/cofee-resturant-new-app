# Phase 2 — Independent SQL Ground-Truth Queries

> **Phase 3 follow-up (2026-12-20):** Read-only aggregate counts and canonical price function calls were executed on the explicitly authorized project. The full benchmark SQL below has not been run against synthetic orders because no synthetic fixture was seeded. Current empty-history counts and the price outputs are in `AI_PHASE3_DATABASE_RESULTS.md`.

**Status:** SELECT-only benchmark templates prepared from the repository schema; **not executed**. Do not run these against the current connected project for the Phase 2 benchmark. First establish an isolated synthetic development target and confirm its migration version.

## Parameters and definitions

Use `:from_utc`, `:until_utc` (exclusive), and an authorized `:branch_id` or `NULL` for the fixture's two-branch comparison. The application's existing order metrics use placed time and exclude `test_only` rows. The definitions below deliberately keep item sales, order discounts, tax, delivery, payments, and refunds as separate facts. Do not silently call `grand_total` “net sales.”

## Orders, sales components, refunds, tax, and AOV

```sql
with scoped_orders as (
  select o.id, o.branch_id, o.status, o.payment_status, o.placed_at,
         o.subtotal, o.discount_total, o.delivery_fee, o.tax_total,
         o.grand_total, o.currency_code
  from orders.orders o
  where o.test_only is not true
    and o.placed_at >= :from_utc
    and o.placed_at < :until_utc
    and (:branch_id is null or o.branch_id = :branch_id)
), item_sales as (
  select so.currency_code, sum(oi.line_total) as gross_item_sales
  from scoped_orders so
  join orders.order_items oi on oi.order_id = so.id
  where so.status <> 'cancelled'
  group by so.currency_code
), refund_totals as (
  select so.currency_code,
         sum(coalesce(r.confirmed_amount, 0)) as succeeded_refunds
  from scoped_orders so
  join payments.payment_refunds r on r.order_id = so.id
  where r.status = 'succeeded'
  group by so.currency_code
)
select so.currency_code,
       count(*) as all_orders,
       count(*) filter (where so.status = 'completed') as completed_orders,
       count(*) filter (where so.status = 'cancelled') as cancelled_orders,
       sum(so.subtotal) filter (where so.status <> 'cancelled') as subtotal,
       sum(so.discount_total) filter (where so.status <> 'cancelled') as order_discounts,
       sum(so.tax_total) filter (where so.status <> 'cancelled') as tax_total,
       sum(so.delivery_fee) filter (where so.status <> 'cancelled') as delivery_fees,
       sum(so.grand_total) filter (where so.status <> 'cancelled') as non_cancelled_order_total,
       max(item_sales.gross_item_sales) as gross_item_sales,
       max(refund_totals.succeeded_refunds) as succeeded_refunds,
       sum(so.grand_total) filter (
         where so.status = 'completed' and so.payment_status = 'paid'
       ) / nullif(count(*) filter (
         where so.status = 'completed' and so.payment_status = 'paid'
       ), 0) as completed_paid_aov
from scoped_orders so
left join item_sales using (currency_code)
left join refund_totals using (currency_code)
group by so.currency_code;
```

This query reports components independently. Define a “net sales” figure for a test only after the Admin tool's intended accounting convention is explicitly pinned; avoid subtracting refunds from order subtotal if a refund can include tax or fees. `NULL` AOV means there were no completed/paid orders in that currency and period.

## Period growth and branch comparison

Run the order query once per equal-length current/prior period and branch. Compute growth as `(current - previous) / previous * 100`; if prior is zero, report growth as undefined. For the branch comparison, group the same scoped order rows by `branch_id` and `currency_code`, with counts and `grand_total` separated by status. Do not compare totals from mixed currencies.

## Product performance

```sql
select oi.product_id, oi.product_name_ar, oi.product_name_en,
       sum(oi.quantity) as units,
       sum(oi.line_total) as gross_line_sales
from orders.order_items oi
join orders.orders o on o.id = oi.order_id
where o.test_only is not true
  and o.status <> 'cancelled'
  and o.placed_at >= :from_utc and o.placed_at < :until_utc
  and (:branch_id is null or o.branch_id = :branch_id)
group by oi.product_id, oi.product_name_ar, oi.product_name_en
order by gross_line_sales desc, units desc;
```

Order-line snapshots are authoritative for historical names and prices. The result is before order-level discounts; compare it only to an Admin tool that labels the same measure.

## Inventory and low stock

```sql
select branch_id, product_id, variant_key,
       quantity_on_hand, quantity_reserved,
       quantity_on_hand - quantity_reserved as available_quantity,
       reorder_level,
       (quantity_on_hand - quantity_reserved) <= reorder_level as low_stock
from inventory.branch_stock
where branch_id = :branch_id
order by product_id, variant_key;
```

Absence of a stock row is **unknown/untracked**, not zero stock. Report both the stored on-hand and reserved quantities and the derived available quantity.

## Payment and refunds

```sql
select o.branch_id, pt.currency_code, pt.status,
       count(*) as transactions,
       sum(pt.amount) as transaction_amount
from payments.payment_transactions pt
join orders.orders o on o.id = pt.order_id
where o.test_only is not true
  and pt.created_at >= :from_utc and pt.created_at < :until_utc
  and (:branch_id is null or o.branch_id = :branch_id)
group by o.branch_id, pt.currency_code, pt.status;

select o.branch_id, r.currency_code, r.status,
       count(*) as refund_requests,
       sum(r.confirmed_amount) filter (where r.status = 'succeeded') as confirmed_refunds
from payments.payment_refunds r
join orders.orders o on o.id = r.order_id
where o.test_only is not true
  and r.requested_at >= :from_utc and r.requested_at < :until_utc
  and (:branch_id is null or o.branch_id = :branch_id)
group by o.branch_id, r.currency_code, r.status;
```

For captured payment ground truth, additionally filter to `status = 'captured'` and `verified_by_server = true`. Pending, failed, and unknown refund requests must not be added to succeeded refund totals.

## Coupons, loyalty, subscriptions, and pickup

```sql
-- Coupon use and actual recorded discount amount; no customer identifiers.
select cr.coupon_id, count(*) as redemptions, sum(cr.amount) as discount_given
from marketing.coupon_redemptions cr
join orders.orders o on o.id = cr.order_id
where o.test_only is not true
  and cr.created_at >= :from_utc and cr.created_at < :until_utc
  and (:branch_id is null or o.branch_id = :branch_id)
group by cr.coupon_id;

-- Current loyalty balance is sourced from the account; ledger is separate.
select count(*) as accounts, sum(points_balance) as points_balance,
       sum(lifetime_points) as lifetime_points
from loyalty.loyalty_accounts;

select reason, sum(points) as point_delta, count(*) as transactions
from loyalty.loyalty_transactions
where created_at >= :from_utc and created_at < :until_utc
group by reason;

-- Aggregate current entitlement and recorded use without exposing a customer.
select status, count(*) as subscriptions,
       sum(cups_entitled + cups_carried_over) as entitlement,
       sum(cups_used) as recorded_used,
       sum(greatest(cups_entitled + cups_carried_over - cups_used, 0)) as remaining
from subscriptions.subscriptions
group by status;

select branch_id, weekday, opens_at, closes_at, slot_minutes, capacity, enabled
from core.branch_pickup_windows
where branch_id = :branch_id
order by weekday, opens_at;

select branch_id, slot_start, occupied
from orders.pickup_slot_capacity
where branch_id = :branch_id
  and slot_start >= :from_utc and slot_start < :until_utc
order by slot_start;
```

The subscription aggregate is a benchmark check, not a substitute for the existing entitlement/consumption business rules. Pickup capacity is `capacity` from the schedule plus recorded `occupied` slots; a missing capacity row must be reported according to the RPC's contract, not silently synthesized.

## Execution result

All queries above are **NOT RUN**. They are reviewable raw-table comparisons for an isolated synthetic fixture and should be reconciled against the target migration ledger before use. No DDL, DML, `EXPLAIN`, or hosted database query was issued in Phase 2.
