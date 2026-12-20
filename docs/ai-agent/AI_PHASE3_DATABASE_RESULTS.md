# Phase 3 — Database Results

**Target:** `cofee-resturant-new-app` / `webzzasosevzymftgszn` (explicitly authorized by the user as the under-construction project). All SQL below was read-only. No migration or data write was applied.

## Migration and schema reconciliation

- Supabase reports **516 applied migration records**; the checkout contains **557 SQL files**, including legacy duplicates and forward/reconciliation variants.
- Exact version comparison does not reconcile cleanly: local and remote use different version/name combinations. The remote tail reaches version `306`, while the checkout also contains later and currently untracked migration files. These counts are not a safe “pending migrations” list.
- AI/Admin schema objects are present: `catalog.resolve_effective_price` and **65** `admin_assistant_*` RPCs were found in the database. The existing Admin tools therefore do not need a wholesale schema replay based on this review.
- No migrations were applied because the migration histories are not aligned and no missing Phase 3 schema requirement was established.

## Existing business row counts

| Domain | Rows |
|---|---:|
| Core branches | 2 |
| Catalog products / active products | 150 / 75 |
| Branch product price overrides | 0 |
| Branch stock / stock movements | 0 / 0 |
| Orders / order items | 0 / 0 |
| Payment transactions / refunds | 0 / 0 |
| Coupons / redemptions | 2 / 0 |
| Loyalty accounts / transactions | 0 / 0 |
| Subscriptions / subscription usage | 1 / 0 |
| Pickup windows / slot capacity | 6 / 0 |
| Floor reservations | 0 |
| Product knowledge / active products without knowledge | 0 / 75 |

Only row counts and public catalog labels/prices were inspected. No customer PII or real order records were read.

## Ground truth run against current rows

The direct `catalog.resolve_effective_price` calls returned the values recorded in `AI_PHASE3_CUSTOMER_IMPLEMENTATION.md`. The no-auth `admin_assistant_order_metrics` check was denied with `missing permission: orders.read`. No independent benchmark queries were run over orders because there are no order rows and no synthetic fixture was created.

## Database changes

**None.** No schema, RLS, function, or business row was changed. Synthetic branches, products, orders, payments, customers, and staff were not inserted. The existing catalog and branch rows remain unchanged.
