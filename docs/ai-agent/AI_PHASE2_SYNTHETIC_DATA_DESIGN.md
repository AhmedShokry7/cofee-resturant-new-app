# Phase 2 — Synthetic Evaluation Data Design

> **Phase 3 follow-up (2026-12-20):** The target is now explicitly authorized for development work, but this fixture remains unseeded. The live target has two existing branches, 150 products, one subscription, and no order/payment/stock history. Migration IDs differ between checkout and remote history, and an authenticated synthetic staff session plus an approved provider budget are not available. No existing business records were edited. See `AI_PHASE3_DATABASE_RESULTS.md` for the observed schema and counts.

**Status:** designed for an isolated development target; **not seeded**. The connected Supabase project was not verified as development, so no fixture SQL or migration was run.

## Fixture goals

Build a repeatable business dataset that exercises both assistants while using no copied customer, staff, payment-provider, or conversation data. Use deterministic fixture IDs and clearly marked `SYNTHETIC` labels. Use `.invalid` email domains and reserved fake phone values. Keep the dataset small enough to inspect and broad enough to distinguish empty, zero, missing, unavailable, and permission-denied results.

## Proposed records

| Area | Synthetic coverage |
|---|---|
| Branches | Two managed branches with distinct names, opening hours, pickup windows, and branch scopes |
| Catalog | At least 12 active products across 4 categories, one inactive and one archived row, bilingual names/descriptions, listed allergens, and a product with no ingredient/allergen facts |
| Pricing/options | Base prices, one branch override, one unavailable branch row, optional and required modifiers, and per-product option price overrides |
| Inventory | One healthy row, one at reorder threshold, one below threshold after reservations, one zero row, one unknown product with no stock row, and movement ledger records |
| Customers | Three synthetic identities: repeat customer, new customer, and customer with no business history |
| Orders | Completed/paid, completed with a refund, pending/unpaid, cancelled, and multi-branch completed orders; preserve price/name snapshots on lines |
| Payments/refunds | Captured, failed, and pending transactions; succeeded and pending refund rows; no provider references that resemble real ones |
| Coupons | Active and expired coupon rows, multiple redemptions, one unused coupon, and discount amounts that can be independently summed |
| Loyalty | Two account balances and earn/redeem/refund ledger rows whose balances reconcile |
| Subscriptions | Active, expired, and near-entitlement synthetic subscriptions; use/remaining values reconcile to usage history |
| Pickup/reservations | Weekly branch windows, a dated closure/override, one occupied slot, one unoccupied slot, and one synthetic reservation |

## Reset and preservation rules

- Seed inside a transaction and use fixed fixture UUIDs or a dedicated fixture registry that identifies only fixture-owned rows.
- Before cleanup, assert that each targeted row is marked synthetic and that all referenced IDs belong to the fixture set.
- Delete fixture children before parents, or use explicitly reviewed fixture-only cascades. Never use broad `TRUNCATE`, unscoped deletes, or `ON CONFLICT` updates against ordinary business rows.
- A rerun must produce the same rows and ground-truth values. A reset must remove only rows created by this fixture.
- If any target row is not positively identified as synthetic, abort the reset and preserve it.
- Create synthetic auth/staff identities only in the isolated target; do not grant real staff access to fixture records.

## Validation cases

The fixture should produce a hand-calculated expected result for every report query in `AI_PHASE2_GROUND_TRUTH_QUERIES.md`. Include zero-denominator periods, missing stock, no redemptions, partial refund, and a branch with no orders. AI output must say unavailable or zero according to the query result; it must not convert missing relations into zero.

## Execution status

No fixture rows exist from this phase. No claim is made that any Admin RPC, pricing function, RLS policy, or live provider has been exercised against these proposed values.
