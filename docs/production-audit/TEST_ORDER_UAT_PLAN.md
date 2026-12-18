# Proposed one-order UAT on shared TEST

**Target and result:** owner-confirmed shared TEST project `webzzasosevzymftgszn`. The user approved exactly this one-order plan. One marked product and one pickup order were created by the dedicated Phase 3 accounts. The product is inactive and the order is cancelled/unpaid; its UUID, order number and idempotency key are in ignored `.tmp/phase3-order-uat-manifest.json`. Existing orders were untouched.

The first script stopped **after** the order was saved because its PowerShell array-count check was ambiguous for an empty REST result. It was never rerun. A separate verification script used raw JSON array lengths: Customer A saw one order, Customer B saw zero. The owner `admin_orders` RPC included the order, the status transition to `cancelled` succeeded, and the database created one order notification. Read-only follow-up found one order item, an inactive product, subtotal/grand total SAR 1.00, VAT amount SAR 0.13 included in the price, no extra tax, no discount, and payment status `unpaid`.

**Classification limitation:** ordinary checkout created this order with `test_only=false` and `test_run_id=NULL`; its note clearly says TEST, but it can affect shared TEST metrics. An exact-ID attempt to set those dedicated marker columns was rejected by the database trigger: `test order classification is immutable`. No marker changed. The separate Phase 1.3 isolated checkout requires dedicated `.invalid` identities and inactive branch fixtures, which these four `.example.com` accounts do not meet. Do not create another order merely to correct this classification.

## Exact proposed write set

1. As the dedicated Phase 3 owner, create one new product with an explicit `phase3-order-uat-<unique>` slug in the existing active branch/category and a low TEST price. Read it back anonymously and as Customer A; check that the customer release catalogue exposes it and that the server price matches.
2. As Customer A, request a read-only checkout quote, then place **one pickup order** containing one unit of that marked product, with a unique idempotency key and order note `PHASE3 TEST — DO NOT FULFIL`. Use the app's public RPC and publishable key. No delivery address, coupon, subscription or stored payment method. Repeating the exact idempotency key is a read/duplicate check, not a second intended order.
3. Read the order as Customer A and via owner dashboard. Attempt a read as Customer B and verify denial. As the owner, move only that order through one allowed status transition, then verify Customer A's order state and generated in-app notification. If cancellation is allowed, cancel the same order through the normal RPC; otherwise leave it in the least actionable state supported by the workflow. Do not modify any pre-existing order.
4. Confirm the marked product is removed from sale using `admin_delete_product` (soft delete). Retain the order, its items, stock/audit/loyalty/payment ledger entries and notification history as TEST evidence. Record all created UUIDs in an ignored local manifest. Do not DELETE/TRUNCATE financial or audit rows and do not “clean” them via direct SQL.

## Expected side effects and limits

- The shared TEST branch's order count, sales metrics, stock and possibly loyalty balance change. Existing TEST staff may see the test order in the dashboard. Database triggers may generate an in-app notification to Customer A. The order is labelled clearly as test data, but cannot be safely erased from immutable ledgers.
- No Moyasar call, card authorization/capture, refund, POS receipt, subscription, invitation, SMS/email or AI provider call. The current `.env` does not establish that the Moyasar publishable key is a TEST key, so payment needs separate verification and approval.
- Verify project ref and the four test identities again immediately before the write. Stop if product/branch/quote/permissions differ from expectations. Report created IDs and any residual state locally; never alter another user's rows.

**Approval boundary fulfilled:** one marked product and exactly one new pickup order plus its cancellation/notification effects. No Moyasar, email, SMS, paid AI or other order was invoked.
