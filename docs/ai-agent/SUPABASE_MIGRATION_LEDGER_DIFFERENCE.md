# Supabase Migration Ledger Difference (Read-only)

Captured: 2026-12-02. Target ref: webzzasosevzymftgszn. CLI: 3.4.0. No migrations were applied.

Project label: production. Merged ledger rows: 529; local entries: 392 (386 unique versions); remote entries: 391 (391 unique versions); common versions: 347; local-only versions: 39; remote-only versions: 44.

## Local-only versions and matching files

| Version | Local SQL file(s) |
| --- | --- |
| 20261123090001 | 20261123090001_marketing_consent_core.sql |
| 20261123090003 | 20261123090003_marketing_campaign_engine.sql |
| 20261126083610 | 20261126083610_customer_order_issues.sql |
| 20261126161000 | 20261126161000_mandatory_verified_customer_phone.sql |
| 20261130120000 | 20261130120000_admin_assistant_product_performance.sql |
| 20261130122000 | 20261130122000_admin_assistant_product_stock.sql |
| 20261130130000 | 20261130130000_admin_assistant_staff_access.sql |
| 20261130140000 | 20261130140000_admin_assistant_conversations.sql |
| 20261130150000 | 20261130150000_admin_assistant_customer_metrics.sql |
| 20261130160000 | 20261130160000_admin_assistant_abandoned_cart_metrics.sql, 20261130160000_marketing_cloud_foundation.sql |
| 20261130170000 | 20261130170000_admin_assistant_subscription_metrics.sql, 20261130170000_admin_moyasar_refund_cancel.sql |
| 20261130180000 | 20261130180000_admin_assistant_marketing_metrics.sql |
| 20261130190000 | 20261130190000_admin_assistant_campaign_drafts.sql |
| 20261130200000 | 20261130200000_admin_assistant_branch_discounts.sql |
| 20261130210000 | 20261130210000_admin_assistant_product_options.sql |
| 20261130220000 | 20261130220000_admin_assistant_option_price_overrides.sql |
| 20261130230000 | 20261130230000_admin_assistant_branch_availability.sql |
| 20261130240000 | 20261130240000_admin_assistant_branch_price.sql |
| 20261130250000 | 20261130250000_admin_assistant_category_directory.sql |
| 20261130260000 | 20261130260000_admin_assistant_category_activation.sql |
| 20261130270000 | 20261130270000_admin_assistant_delivery_zone_directory.sql |
| 20261130280000 | 20261130280000_admin_assistant_delivery_zone_update.sql |
| 20261130290000 | 20261130290000_admin_assistant_financial_reconciliation.sql |
| 20261130300000 | 20261130300000_admin_assistant_banner_directory.sql |
| 20261130310000 | 20261130310000_admin_assistant_banner_state.sql |
| 20261130320000 | 20261130320000_admin_assistant_audience_segment_directory.sql |
| 20261130330000 | 20261130330000_admin_assistant_targeted_campaign_drafts.sql |
| 20261201010000 | 20261201010000_admin_ai_conversation_delete.sql |
| 20261201030000 | 20261201030000_admin_ai_task_trace.sql |
| 20261201040000 | 20261201040000_admin_assistant_pickup_schedule.sql |
| 20261201045000 | 20261201045000_admin_assistant_kitchen_ticket_status.sql |
| 20261201050000 | 20261201050000_admin_ai_execution_receipts.sql |
| 20261201060000 | 20261201060000_admin_ai_provider_latency.sql |
| 20261201070000 | 20261201070000_admin_ai_conversation_task_runs.sql |
| 20261201080000 | 20261201080000_admin_assistant_product_review_performance.sql |
| 20261201090000 | 20261201090000_admin_assistant_managed_branches.sql |
| 297 | 297_delivery_zone_polygons_priority_delete.sql |
| 298 | 298_delivery_zones_for_branch_polygon.sql |
| 299 | 299_admin_pos_search_local_phone.sql |

## Remote-only versions (no matching local version)

- 20261121135443
- 20261121140411
- 20261122181848
- 20261122182756
- 20261122183716
- 20261122190535
- 20261124085115
- 20261124085329
- 20261124085601
- 20261124144514
- 20261124153812
- 20261124174706
- 20261125075748
- 20261125080650
- 20261125080948
- 20261125081113
- 20261125092521
- 20261125092614
- 20261125103638
- 20261125105515
- 20261125111602
- 20261125112520
- 20261125130245
- 20261125130255
- 20261125130303
- 20261125130310
- 20261125130317
- 20261125143129
- 20261125143332
- 20261125144747
- 20261125145028
- 20261125145148
- 20261125150038
- 20261125151216
- 20261125152613
- 20261125153422
- 20261125162649
- 20261125164122
- 20261125165543
- 20261125165606
- 20261125170638
- 20261125171510
- 20261125221538
- 20261126083702

## Duplicate versions

Remote duplicate versions: 0.

Local duplicate groups: 6.

- 20261130160000 (2 local rows): 20261130160000_admin_assistant_abandoned_cart_metrics.sql, 20261130160000_marketing_cloud_foundation.sql
- 20261130170000 (2 local rows): 20261130170000_admin_assistant_subscription_metrics.sql, 20261130170000_admin_moyasar_refund_cancel.sql
- 222 (2 local rows): 222_admin_notification_campaign_directory.sql, 222_marketing_banner_links.sql
- 223 (2 local rows): 223_admin_notification_campaign_filters.sql, 223_legal_documents_anon_read_and_subscription_policy_roles.sql
- 262 (2 local rows): 262_financial_vat_invoice_refund_foundation.sql, 262_resend_pending_staff_invitation.sql
- 263 (2 local rows): 263_admin_create_paid_subscription.sql, 263_admin_delete_staff_invitation.sql
## Skipped noncanonical local filenames

- `002b_fix_normalize_arabic_digits.sql`
- `004b_identity_03_permissions_name_en.sql`
- `004c_identity_04_permission_code_pattern.sql`
- `007b_catalog_05_categories_slug.sql`
- `012b_inventory_02_variant_key_validation.sql`

## Application disposition

Do not run `supabase db push` or repair migration history from this listing. A local Git history check found none of the 44 remote-only version sources in any available branch. Before producing an apply sequence: obtain and validate a recoverable backup; resolve the `production` environment label with the owner's development intent; recover source SQL for the 44 remote-only versions from the source repository/owner; review the 39 local-only versions and six duplicate groups; inspect dependencies and effects for both sides; decide how to handle the five CLI-skipped filenames without renaming them blindly; then obtain explicit approval for a reviewed version-by-version plan. Until then, database mutations remain blocked.

## Recovery readiness attempt (2026-12-02)

- Located the owner-supplied `Connection string` key in `app/admin_app/.env`. Credential values were not printed or copied into the repository. The sanitized endpoint host is `db.webzzasosevzymftgszn.supabase.co`, port 5432, database `postgres`; the endpoint target matches the confirmed project. Then verified effective identity through Supabase's documented [database-read-only Management API endpoint](https://supabase.com/docs/reference/api/v1-read-only-query), which executes SQL as `supabase_read_only_user`: database `postgres`, server address `2406:da12:1f1:f802:e291:b277:f460:96b9/128`, port 5432, server PostgreSQL 17.11.
- The supplied direct host resolves to an AAAA record only. This machine has no non-loopback IPv6 address or default IPv6 route, so a native `psql` identity query did not return and was stopped. The URI also contains a raw `@` within its user-info, so it is not a valid standard PostgreSQL URI without percent-encoding reserved characters. A management-API read-only query remains available for metadata, but it cannot create the native PostgreSQL dump or prove restoreability.
- A limited metadata inventory through that read-only endpoint confirmed all 30 checked base relations exist; `catalog.effective_product_option_groups` was separately verified as a function (not a relation). The required identity/auth/extension helpers checked (`auth.uid`, `identity.is_staff`, `identity.has_permission`, `identity.can_manage_branch`, `extensions.digest`, `extensions.gen_random_uuid`, and the option-group function) exist. Existing order-action preview relations from common assistant migrations `276`/`277` exist, as does `ai.assistant_provider_usage_daily` from the common usage base. Fourteen checked assistant-specific tables do not yet exist: `public.admin_ai_conversations`, `public.admin_ai_tasks`, `public.admin_ai_execution_receipts`, `public.admin_ai_conversation_task_runs`, `_ops.admin_assistant_banner_state_previews`, `_ops.admin_assistant_branch_availability_previews`, `_ops.admin_assistant_branch_discount_previews`, `_ops.admin_assistant_branch_price_previews`, `_ops.admin_assistant_campaign_draft_previews`, `_ops.admin_assistant_category_state_previews`, `_ops.admin_assistant_delivery_zone_previews`, `_ops.admin_assistant_kitchen_ticket_previews`, `_ops.admin_assistant_option_price_previews`, and `_ops.admin_assistant_targeted_campaign_draft_previews`. These absences agree with the local-only conversation, execution-receipt/task-run, and preview migrations; the checks were limited to the named objects, not a full schema diff.
- Local SQL static review (not a runtime permission test): all newly created `_ops` preview tables have RLS enabled and revoke table access from `public`, `anon`, and `authenticated`; their RPCs generally revoke default execution then grant only `authenticated`, with staff/permission guards in the bodies. `admin_ai_conversations` enables RLS and revokes `anon`/`authenticated`, but does not explicitly revoke `public`; verify the effective ACL in the restored rehearsal. `20261201030000_admin_ai_task_trace.sql` replaces `admin_ai_conversation_save` without ACL statements, so it must follow the conversation migration and its restricted ACL. `20261201060000_admin_ai_provider_latency.sql` grants the latency recorder to `service_role`, while `admin_ai_assistant_usage` has no explicit ACL statements in that file and relies on its `settings.write` body check plus inherited/default ACL; verify its effective ACL before application. No SQL was changed.
- An owner-only temporary credential directory was created outside the repository for the native connection probe and removed after it stalled. No backup artifact was created. No `pg_dump`, `pg_restore`, or restore validation has succeeded.
- All required local tools are present and report PostgreSQL **17.12**: `pg_dump`, `pg_dumpall`, `pg_restore`, `psql`, `initdb`, `pg_ctl`, and `postgres`.
- Exact backup unblock: replace the `Connection string` entry in `app/admin_app/.env` with the exact **Session Pooler** URL copied from the confirmed project's Supabase Dashboard → Connect panel (session mode, port 5432; do not construct the pooler hostname from the region), with reserved password characters URI-encoded; alternatively run from an IPv6-capable host using a valid direct-connection URI. Supabase documents direct database connections as IPv6-only by default and the shared session pooler as IPv4-capable. See [Supabase connection options](https://supabase.com/docs/guides/database/connecting-to-postgres).
- After connectivity is available: (1) issue a read-only identity query and require the endpoint and server identity to match the confirmed project; (2) create a custom-format `pg_dump` plus a separate globals/role capture where privileges permit, under an ACL-restricted directory outside this repository; (3) record UTC time, target, sizes, checksums and archive listing; (4) restore only into an isolated loopback-only native PostgreSQL 17.12 cluster; (5) compare schemas, row-count manifests for business tables, functions, constraints, indexes, triggers, RLS flags/policies, extensions and role grants. Do not treat archive listing alone as proof of a successful restore.
- Recovery limitations to check explicitly: database dumps include database schemas/data but not Storage object bytes; `storage` metadata alone cannot restore bucket contents. Auth tables may be in the database dump, but Auth provider configuration, signing secrets, Edge Function source/configuration, project secrets, and other Supabase control-plane state require separate recovery artifacts. Platform-managed roles/extensions may not be recreatable in a vanilla local PostgreSQL cluster. Supabase's backup guide documents Storage object omission and managed backup behavior: [Database Backups](https://supabase.com/docs/guides/platform/backups).

## Reviewed AI-assistant forward-only plan (not executable yet)

This is a dependency-ordered candidate for the 32 assistant migrations currently local-only. It is **not an authorization to apply** and cannot become a final version-by-version schedule until the database is reachable, backup restoration is proven, all 44 missing remote sources are recovered, and version collisions/schema prerequisites are resolved.

| Logical order | Candidate migration(s) | Required prerequisites / review gates |
| --- | --- | --- |
| 1. Staff and conversation foundation | `20261130130000_admin_assistant_staff_access.sql` → `20261130140000_admin_assistant_conversations.sql` | Verify staff/identity authorization functions, `auth.users`, schema grants, and the conversation table does not already exist with a conflicting definition. |
| 2. Conversation extensions | `20261201010000_admin_ai_conversation_delete.sql` → `20261201030000_admin_ai_task_trace.sql` → `20261201070000_admin_ai_conversation_task_runs.sql` | Depends on the conversation table/RPC from order 1; task-run capture reads task traces written by the updated save RPC. Verify `extensions.digest` and UUID generation support. |
| 3. Read-only analytics functions | `20261130120000_admin_assistant_product_performance.sql`, `20261130122000_admin_assistant_product_stock.sql`, `20261130150000_admin_assistant_customer_metrics.sql`, `20261130160000_admin_assistant_abandoned_cart_metrics.sql`, `20261130170000_admin_assistant_subscription_metrics.sql`, `20261130180000_admin_assistant_marketing_metrics.sql`, `20261130290000_admin_assistant_financial_reconciliation.sql`, `20261201080000_admin_assistant_product_review_performance.sql`, `20261201090000_admin_assistant_managed_branches.sql`, `20261201040000_admin_assistant_pickup_schedule.sql`, `20261201045000_admin_assistant_kitchen_ticket_status.sql` | Verify every referenced base table/schema, permission helper, and function signature on the restored target. Marketing metrics also require campaign tables; financial and kitchen reads require their respective schema versions. |
| 4. Product/branch/category/delivery previews | `20261130200000_admin_assistant_branch_discounts.sql`; `20261130210000_admin_assistant_product_options.sql` → `20261130220000_admin_assistant_option_price_overrides.sql`; `20261130230000_admin_assistant_branch_availability.sql`; `20261130240000_admin_assistant_branch_price.sql`; `20261130250000_admin_assistant_category_directory.sql` → `20261130260000_admin_assistant_category_activation.sql`; `20261130270000_admin_assistant_delivery_zone_directory.sql` → `20261130280000_admin_assistant_delivery_zone_update.sql` | Confirm catalog/core schemas, option views/tables, branch pricing, delivery-zone relations, `_ops` schema privileges, expected-state checks, RLS and execute grants. Keep each execute/cancel path behind its reviewed preview. |
| 5. Marketing previews and directories | `20261130190000_admin_assistant_campaign_drafts.sql`; `20261130300000_admin_assistant_banner_directory.sql` → `20261130310000_admin_assistant_banner_state.sql`; `20261130320000_admin_assistant_audience_segment_directory.sql` → `20261130330000_admin_assistant_targeted_campaign_drafts.sql` | Requires `marketing.campaigns`, `campaign_versions`, `campaign_segments`, banners and related base objects. Local-only `20261123090003_marketing_campaign_engine.sql` is a possible prerequisite and must be reconciled against recovered remote sources first. |
| 6. Usage extension | `20261201060000_admin_ai_provider_latency.sql` | Depends on `ai.assistant_provider_usage_daily` from common migration `294_admin_ai_usage_telemetry.sql`; verify its exact remote definition before adding constraints/columns. |
| 7. Execution receipts | `20261201050000_admin_ai_execution_receipts.sql` | Apply only after order 1 and all referenced assistant preview tables, plus existing order-action preview/event and coupon relations, have been verified. Review all operation allowlists, actor checks, RLS and grants. |

**Hard ordering blockers:** versions `20261130160000` and `20261130170000` each have two local SQL files. The abandoned-cart metrics file collides with `20261130160000_marketing_cloud_foundation.sql`; subscription metrics collides with `20261130170000_admin_moyasar_refund_cancel.sql`. Neither pair can be applied as two migrations under the same version; recover the authoritative source history and assign reviewed, unique forward versions before ordering. The marketing foundation is also a prerequisite for several campaign-related assistant migrations. The 44 remote-only SQL sources are unavailable locally, so unreviewed remote dependencies or same-object changes may invalidate the candidate order. Do not rename, mark applied, skip, or repair versions automatically.

**Forward-only release gates:**

1. Establish the confirmed endpoint and read-only database identity; create the backup and pass isolated restore checks above.
2. Recover all 44 remote-only SQL files; compare SQL contents and dependency chains against the local 39 local-only versions, six duplicate groups, and five skipped filenames. Complete read-only schema drift inventory on the restored copy.
3. Reconcile version collisions in the authoritative source branch, preserving SQL history; produce a single ordered migration manifest with unique versions. Keep common versions (including `238`, `239`, `271`–`277`, `294`, `295`) out of the pending list after confirming their exact remote ledger entries.
4. Review each pending function's effective permissions, RLS behavior, destructive/preview semantics and dependency requirements against the restored copy, including the ACL observations above. Review the SQL diff and expected object list before changes.
5. Present the exact ordered SQL manifest for explicit owner approval. Apply only in a later, separately approved change window; verify each resulting object and ledger entry after each migration batch. No `db push`, ledger repair, migration application, or live business-data mutation is authorized in this readiness milestone.
