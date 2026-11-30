# Abandoned cart operations

## Current implementation
The admin module reads existing `orders.carts`, `orders.cart_items`, and product/branch records through `marketing.list_abandoned_carts()`. It treats active carts older than 24 hours as potentially abandoned, includes existing `abandoned` carts, filters positive catalog-backed cart lines, and applies branch authorization. It does not send recovery messages.

## Current gaps
The source model does not expose all required lifecycle events or an explicit marketing cart snapshot. The present screen does not yet implement detailed recovery drawer, recovery performance trends, channel attempts, or configured recovery journeys. The migration adds attempt storage but not an enqueue/delivery worker or purchase reconciliation. Consent and frequency must be rechecked at execution time.

## Safe operational rule
Do not activate recovery for existing customers. Before any future attempt, verify cart validity, customer eligibility, completed-order absence, current channel/purpose consent, suppression status, and frequency cap; create an idempotent attempt row before enqueueing. WhatsApp requires configured sender and approved templates. Existing cart records are preserved.
