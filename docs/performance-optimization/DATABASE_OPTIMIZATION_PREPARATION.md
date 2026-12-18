# Database Optimization Preparation

Status: local source review plus bounded hosted read-only diagnostics. No hosted database was modified.

## Evidence from the current source

- Admin product catalogue reads already use `public.admin_catalog_snapshot` with server-side search, limit, offset, branch resolution and a separate total. See `app/admin_app/lib/features/catalog/data/repositories/admin_product_repository.dart` and migrations `117`, `118`, `122`, `126`, `156`.
- Admin inventory uses `admin_inventory_directory` with bounded `p_limit` (1–100), offset, branch/category/status filters and total. `admin_inventory_material_options` also accepts a limit. See migration `173_admin_raw_inventory.sql`.
- Admin marketing/notifications reads use `admin_notifications_filtered` with server-side filters and page limit/offset, and the customer picker is capped (default 20). HR schedules, attendance, and payroll runs use bounded date ranges or limits. `admin_hr_employees` still builds an unbounded full list with nested branch/role arrays; measure staffing volume and picker payload before defining an authorized paged contract.
- Report reads reviewed locally use date and optional branch arguments (`admin_invoice_history`, `admin_tax_report`, and `admin_financial_reconciliation`); payment-event history uses a before-cursor. These financial reads were not changed. The new Payment Control Center/refund-allocation files were left to their active owner.
- The dashboard reads a single aggregate RPC (`admin_dashboard_metrics`); customer metrics are also a separate aggregate RPC. This keeps aggregation out of the client.
- `public.admin_customers()` remains an all-rows JSON RPC for compatibility/export before rollout. Normal directory browsing uses local migration `20261215100000_admin_customer_staff_directory_pages.sql`: bounded 1–100 row pages, server search/filter, separate total, stable `created_at/id` order, and page-scoped order aggregates. The Admin repository falls back to the existing permission-checked full-list RPC only when PostgREST reports the directory RPC is missing; authorization and unrelated failures propagate. Once deployed, customer export retrieves all results through 100-row pages and validates the reported total; selected-ID and filtered semantics are preserved. Until deployment, legacy fallback has the original full-response cost. The migration remains unapplied to hosted Supabase.
- The same migration defines `admin_staff_directory`: bounded pages, separate total/global status metrics, search across names/email/status/role names/permission codes, stable ordering, and permission checks matching `admin_staff()`. Before migration deployment, the Admin repository uses existing permission-checked `admin_staff()` and paginates filtered rows in memory. The synthetic SQL contract passed independently on the disposable PostgreSQL 17 replay database after correcting its VIP-search fixture expectation.
- `public.admin_orders()` returns one JSON aggregate for all orders and embeds every order's line items (`144_admin_orders.sql`, later replacements `153`, `158`, `175`, `176`, `186`). The current Admin order worktree contains active refund-allocation changes, so this report does not change the order contract or financial code. Server-side paging and a narrow list projection should be designed with that workstream.
- A local proposal, `supabase/proposals/215_admin_directory_pagination.PROPOSED.sql`, and its SQL behavior test already define pagination envelopes for orders, payments, customers, reviews and abandoned carts. The test notes a live rehearsal on 2026-10-31 inside a rolled-back transaction; no proposal DDL remains deployed according to that note. Do not apply that combined proposal as part of this task because it changes financial directory RPCs and overlaps the active refund-allocation workstream. Coordinate whether its customer-only portion can be adopted without reviving stale order/payment function bodies.
- HR schedule reads accept a date range; HR reference/employee reads currently ask for null filters in `SupabaseHrScheduleRepository`. Confirm staff volume and endpoint limits before changing the employee picker contract.
- Realtime source review found the Admin `PostgresChangesFeed` coalesces event bursts (350 ms default), retries reconnects with a capped exponential delay, removes old channels on reconnect and removes its channel/timers on dispose. Customer notification channels filter by user ID and are removed on sign-out/Cubit close; published-design channel is removed on Cubit close. No unnecessary always-on catalogue subscription was found in these scanned paths.
- Product image, branch-price, review, option-price, and bundle-item lookups now use ID batches capped at 40 IDs and a repository-wide cap of three concurrent filtered reads. The read helper retries one transient safe-read failure after 180 ms; mutations, cart and payment code are not wrapped.
- The Admin branch-pricing UI needs branch identity and discount configuration fields; its repository projection now names those schema-backed columns rather than requesting `*`.
- Local migrations already define indexes for product category/sort, order user/branch/status/time, reviews, campaign execution, and HR schedule/attendance/leave paths. Examples: `007`, `016`, `088`, `169`, `170`, `20261123090003_marketing_campaign_engine.sql`, and `212_hr_workforce.sql`. Presence in migrations does not prove the hosted planner uses them.

## Recommendations requiring plans or production evidence

1. Measure legacy `admin_customers` fallback bytes and `admin_customer_directory` page response bytes, row counts, p50/p95 latency and database execution time. Do the same for Admin orders only after coordinating with the refund-allocation owner.
2. Capture representative `EXPLAIN (ANALYZE, BUFFERS, VERBOSE)` plans for the customer page order aggregate, customer/staff count+page filters, Admin order list, inventory filtered directory, Home/category product page, option-link lookup and published-review totals. Use representative sanitized predicates and bounded date windows.
3. Read `pg_stat_statements` (calls, mean/max execution time, rows, shared blocks) for those query families and compare to request traces. Verify index usage and table statistics before proposing any index.
4. Compare response payload size before reducing projections. Product/option screens still need allergens and current commercial fields; those fields must not be removed from authoritative reads.
5. Inspect active realtime subscription counts and channel teardown in a running session before changing subscription behavior.

## Additional hosted diagnostics

The bounded read-only diagnostics above were authorized and completed. Any further diagnostics requiring `EXPLAIN ANALYZE`, unbounded customer/order scans, broader raw log retrieval, or production data sampling should be separately scoped and time-limited. No DDL, `ANALYZE`, index creation, migration application, configuration change, or data mutation was performed.

## Index policy

No speculative indexes are proposed here. The local source has index definitions, but there is no hosted cardinality, query-plan, or workload evidence yet. Any future index suggestion must cite a slow query plan, estimated/actual row counts, existing index definitions, and write/storage cost.

## Authorized hosted read-only diagnostics (2026-12-15)

Project `webzzasosevzymftgszn` reported PostgreSQL 17.11. All SQL diagnostics used `statement_timeout = 3s`; no DDL, configuration changes, statistics resets or writes were issued. `pg_stat_statements` is available, with statistics reset at `2026-10-14 16:44:25 UTC`. The two new directory RPCs are absent from hosted `pg_proc` and from the migration ledger, so the application uses the missing-RPC compatibility path until its migration is deployed.

### Query statistics

Snapshot from `pg_stat_statements` (shared-project counters since the recorded reset; not a controlled app benchmark):

| Query family | Calls | Mean execution | Recorded max | Shared buffer hits | Shared reads |
|---|---:|---:|---:|---:|---:|
| `admin_dashboard_metrics()` | 1,359 | 100.70 ms | 4,664.62 ms | 3,157,629 | 2 |
| `admin_orders()` | 1,164 | 102.99 ms | 7,594.31 ms | 1,657,271 | 4 |
| `admin_customers()` | 101 | 38.04 ms | 2,776.96 ms | 56,121 | 0 |
| `admin_staff()` | 142 | 8.22 ms | 73.09 ms | 53,409 | 0 |
| `admin_hr_employees()` | 20 | 31.42 ms | 137.95 ms | 6,826 | 0 |

These are server-side statement counters, not end-to-end latency distributions. Dashboard, orders and customer maxima justify flow-specific investigation; the orders work remains coordinated with the payment/refund owner. The dashboard result supports reviewing the aggregate's component queries and chart payload; it does not identify which chart or subquery caused the maximum.

### Cardinality, indexes and plans

- At capture, `pg_stat_user_tables` reported `n_live_tup`: profiles 2, staff 1, orders 1, order items 4, HR employment records 0. `pg_class.reltuples` disagreed slightly (profiles 0, orders 0), so these are small/stale estimates, not audited exact counts. Auto-analyze dates were Dec 9–10 UTC.
- Existing indexes include profile primary key, email and branch; staff status, unique email/user, Arabic-name and email trigram indexes; orders branch/status/placed, user/placed and placed-at indexes; order-item order/product indexes; HR department/status/job-title/employee-number indexes. The complete hosted definitions were inspected; no new index is recommended without representative plans.
- A bounded, non-`ANALYZE` `EXPLAIN (FORMAT JSON)` for the basic profile page estimated 32 profiles and one staff account, then used sequential scans, an anti hash join and a small sort for `created_at DESC, id DESC`. Cost was 3.38–3.41, estimated page rows 9. With this small estimate, an extra sort index is not evidence-based. Search predicates and the new functions were not plan-tested because those functions are not installed.
- `current_setting('pgrst.db_max_rows', true)` returned null, so the API cap is not exposed through that setting. In a 24-hour edge-log window, no Admin directory/orders/dashboard RPC paths were present; available response `content_length` headers were absent for the sampled PostgREST calls. Therefore actual Admin response bytes/request counts could not be derived from logs.

### Recommendations

1. Deploy the directory migration through the normal reviewed workflow, then compare page response bytes and p50/p95 server/client latency with the legacy fallback. Retain full customer export semantics and measure export memory separately.
2. For `admin_orders`, coordinate a paged list projection with the refund-allocation owner. The current 1,164 calls/102.99 ms mean/7.59 s maximum are notable, but do not change financial paths based on this aggregate alone.
3. For dashboard metrics, split no code yet: capture controlled before/after RPC timings and component-level plans, particularly top-product aggregation. Keep date and branch predicates bounded.
4. Recheck staff/HR volume and payload sizes after the new directory rollout. HR employee references remain full lists for complete pickers; 20 hosted calls averaged 31.42 ms in this shared counter snapshot. Consider a distinct async-search picker only if measured payloads show a real issue.
5. No hosted row sample, production customer data, mutation, or migration was used in this diagnostics section.

## Pending directory migration deployment package

- Migration: `supabase/migrations/20261215100000_admin_customer_staff_directory_pages.sql` (local replayed; not in hosted ledger). It follows the current highest local timestamp `20261215094325`, has no dependency on the concurrent payment migrations, and defines only customer/staff directory read RPCs with existing staff/permission checks.
- App compatibility: current Admin customer/staff repositories fall back only for an absent RPC. Permission-denied and other server errors remain visible. New export requests page through the customer directory in batches of at most 100 and validate the server total; before migration deployment, export uses the existing full-list `admin_customers()` compatibility contract.
- Rollback: `supabase/rollback/20261215100000_admin_customer_staff_directory_pages.sql` removes only those RPCs and asks PostgREST to reload its schema cache. Executed against the disposable PG17 database; both signatures were confirmed absent. The app returns to its compatibility fallback when it sees the missing function.
- Compatibility: no client/server lockstep is required. Old server + new client uses fallback; new server + new client uses bounded RPCs. Re-run the registered rollback-only SQL contract (`supabase/tests/admin_directory_pagination_test.sql`) against a disposable PG17 replay before rollout. This document is a handover package only; no hosted DDL or deployment was executed.

## Confirmed local pagination candidates and index questions (2026-12-15)

- Confirmed in source: `admin_customer_directory` counts/filters identity profiles and calculates orders count/spend/last-order only for the bounded page. Potential useful existing indexes to inspect in plans: `identity.profiles(email)` and order indexes on `user_id`/`placed_at`; phone normalization and substring name/email search are not shown to have supporting expression/trigram indexes. This is a plan-dependent index question, not an index recommendation.
- Confirmed in source: `admin_staff_directory` counts and filters `identity.staff_members` with correlated role/permission existence checks, then builds nested role/permission JSON for the page only. Existing `ix_staff_status`, unique email/user indexes, and staff-role/role-permission keys may support parts of this path; inspect actual plans/cardinality before proposing any new index. Localized role-name search uses `position(lower(name))` and may scan role rows, expected to be a small relation; measure before optimizing.
- Confirmed in source: `admin_hr_employees` returns all authorized matching employees with nested branches/roles and feeds schedules, compensation, HR finance and offboarding. It remains unchanged because those workflows expect complete selection lists. Suspected payload issue only until employee counts and response bytes are measured. A future paged UI must separately preserve picker lookup/completeness semantics.
- Confirmed safeguards: customer and staff UI search is debounced at 300 ms; client request generations suppress obsolete responses; query equality shares in-flight requests; limits are 9 and 8 respectively; server order is stable and totals are returned separately. Customer export walks bounded 100-row pages when the directory RPC is available, checks completeness against the reported total and preserves filtered/selected scope. Compatibility fallback remains full-list until deployment.
