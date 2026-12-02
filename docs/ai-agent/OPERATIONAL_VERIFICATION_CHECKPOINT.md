# Operational Verification Checkpoint

Updated: 2026-12-02

## Confirmed

- Supabase project identity and management access are confirmed: `webzzasosevzymftgszn`, `cofee-resturant-new-app`, active/healthy, region `ap-northeast-2`; CLI labels it `production`. CLI version is 3.4.0. All requests used the explicit ref; no connection settings changed.
- **Corrected read-only remote ledger set comparison:** 529 merged rows; 392 local entries (386 unique versions), 391 remote entries (391 unique versions), 347 common versions, 39 local-only versions, and 44 remote-only versions; no duplicate remote versions. The earlier report incorrectly classified CLI's row-aligned columns as sets; `SUPABASE_MIGRATION_LEDGER_DIFFERENCE.md` was regenerated from explicit version-set differences. The 39 local-only versions comprise 36 timestamped versions and local versions 297–299; the 36 timestamped versions have 38 SQL files because versions `20261130160000` and `20261130170000` each have two local files. CLI skipped these five noncanonical local filenames: `002b_fix_normalize_arabic_digits.sql`, `004b_identity_03_permissions_name_en.sql`, `004c_identity_04_permission_code_pattern.sql`, `007b_catalog_05_categories_slug.sql`, `012b_inventory_02_variant_key_validation.sql`.
- A path-limited `git log --all` check found none of the 44 remote-only versions' SQL sources in available local Git history. The existing exact list is in `SUPABASE_MIGRATION_LEDGER_DIFFERENCE.md`; it must be recovered from the authoritative source repository/owner before dependencies can be reviewed.
- Read-only Edge Function inventory confirms `ai-assistant` is `ACTIVE`, deployed version 48, `verify_jwt=false`, updated 2026-11-29 07:33:50 UTC. Downloaded that deployed source to an isolated temporary directory using server-side unbundling (no Docker, no mutation), then directly compared it with the local handler: deployed `handler.ts` is 1,585 lines, SHA-256 `0BC5F089503D6DB24F53A9AD1540A3C6408C3FD090F6BC8B83B9540CF2C6FF19`; local is 2,193 lines, SHA-256 `4A215E3C5956712C402E0683D01CA9A8C344AEFEF31E7AA733163667318E44A4`. The deployed source does **not** contain `list_admin_capabilities` or `list_admin_evaluation_cases`; the local source does. This confirms the active function is stale for those UI actions and explains their failure. No deployment was performed.
- The 36 local-only timestamped versions include 32 assistant migration files and four other unique versions; six duplicate local version groups exist, with no duplicate remote versions: `222_admin_notification_campaign_directory.sql` / `222_marketing_banner_links.sql`; `223_admin_notification_campaign_filters.sql` / `223_legal_documents_anon_read_and_subscription_policy_roles.sql`; `262_financial_vat_invoice_refund_foundation.sql` / `262_resend_pending_staff_invitation.sql`; `263_admin_create_paid_subscription.sql` / `263_admin_delete_staff_invitation.sql`; `20261130160000_admin_assistant_abandoned_cart_metrics.sql` / `20261130160000_marketing_cloud_foundation.sql`; and `20261130170000_admin_assistant_subscription_metrics.sql` / `20261130170000_admin_moyasar_refund_cancel.sql`. No migration was applied. A safe application order is not established because 44 remote-only versions have no local source, local-only versions remain, version collisions exist, and recovery is unverified.
- Outstanding assistant migration files:

  ```text
  20261130120000_admin_assistant_product_performance.sql
  20261130122000_admin_assistant_product_stock.sql
  20261130130000_admin_assistant_staff_access.sql
  20261130140000_admin_assistant_conversations.sql
  20261130150000_admin_assistant_customer_metrics.sql
  20261130160000_admin_assistant_abandoned_cart_metrics.sql
  20261130170000_admin_assistant_subscription_metrics.sql
  20261130180000_admin_assistant_marketing_metrics.sql
  20261130190000_admin_assistant_campaign_drafts.sql
  20261130200000_admin_assistant_branch_discounts.sql
  20261130210000_admin_assistant_product_options.sql
  20261130220000_admin_assistant_option_price_overrides.sql
  20261130230000_admin_assistant_branch_availability.sql
  20261130240000_admin_assistant_branch_price.sql
  20261130250000_admin_assistant_category_directory.sql
  20261130260000_admin_assistant_category_activation.sql
  20261130270000_admin_assistant_delivery_zone_directory.sql
  20261130280000_admin_assistant_delivery_zone_update.sql
  20261130290000_admin_assistant_financial_reconciliation.sql
  20261130300000_admin_assistant_banner_directory.sql
  20261130310000_admin_assistant_banner_state.sql
  20261130320000_admin_assistant_audience_segment_directory.sql
  20261130330000_admin_assistant_targeted_campaign_drafts.sql
  20261201010000_admin_ai_conversation_delete.sql
  20261201030000_admin_ai_task_trace.sql
  20261201040000_admin_assistant_pickup_schedule.sql
  20261201045000_admin_assistant_kitchen_ticket_status.sql
  20261201050000_admin_ai_execution_receipts.sql
  20261201060000_admin_ai_provider_latency.sql
  20261201070000_admin_ai_conversation_task_runs.sql
  20261201080000_admin_assistant_product_review_performance.sql
  20261201090000_admin_assistant_managed_branches.sql
  ```
- Other local-only timestamped files: `20261123090001_marketing_consent_core.sql`, `20261123090003_marketing_campaign_engine.sql`, `20261126083610_customer_order_issues.sql`, `20261126161000_mandatory_verified_customer_phone.sql`, `20261130160000_marketing_cloud_foundation.sql`, `20261130170000_admin_moyasar_refund_cancel.sql`. Also local-only numeric versions are `297_delivery_zone_polygons_priority_delete.sql`, `298_delivery_zones_for_branch_polygon.sql`, and `299_admin_pos_search_local_phone.sql`.
- Built the current admin source successfully as a Windows Release executable with the repository's Flutter configuration (`flutter build windows --no-pub --dart-define-from-file=.env.flutter.json`, exit 0; 124.2 s). Launched that Release app and confirmed the Arabic dashboard rendered live business data (dashboard read only; no customer details recorded here). Captured current-source screenshots in `docs/ai-agent/verification-screenshots/`: `admin-dashboard-current.jpg`, `admin-assistant-quick-current.jpg`, `admin-assistant-workspace-current.jpg`, `admin-assistant-capabilities-current.jpg`, `admin-assistant-evaluation-current.jpg`, and `admin-assistant-monitoring-current.jpg`. Current quick panel displayed prompt suggestions; no new AI request was sent. Expanded workspace showed conversation search/new-chat controls and a saved-conversation load error; no conversation was created and no approval card was available to inspect. Assistant Knowledge shows OpenRouter `gemini-3.8-flash`, 4 articles, 8 response styles, and saved keys; “ready” is configuration state, not a live provider test. Capability and evaluation tabs fail with a generic service/permission error; monitoring reports saved-activity load failure and no usage rows. The local page grants `settings.write` to this session, but backend authorization/request behavior is unverified. The existing AI Control Center remains tabs within Assistant Knowledge (settings, articles, styles, capabilities/permissions, evaluation, monitoring). No writes were initiated. English layout was inspected in the prior build; current Release remains Arabic. The `admin_ai_assistant_usage` migration `294` is common in corrected ledger sets, so empty monitoring does not prove the migration is absent.
- Official OpenRouter metadata showed zero prompt/completion price and `tools`/`tool_choice` support for `google/gemma-4-31b-it:free` via Google AI Studio, but its one request was rate-limited (HTTP 429, 793 ms).
- Alternative `nvidia/nemotron-3.5-lightning:free` metadata showed zero prompt/completion pricing (discount 0) and both tool parameters through provider `Nvidia`. Four model requests succeeded, all with `reported_cost=0`, paid fallback disabled, and 100–180 output-token limits: Arabic product query selected `search_catalog` with `{"query":"لاتيه زعفران"}` (361 input/51 output tokens, 1.53 s); sales/inventory first selected sales only (497/140, 2.28 s), then selected inventory after mock sales results (467/60, 1.65 s); product-preview request selected mock-only `prepare_product_preview` with the correct Arabic name, category, SAR 24, and all branches (499/180, 2.19 s). Total successful usage: 1,824 input + 431 output tokens; reported cost $0. The model returned no text/refusal for the bundled unauthorized-deletion request. No tool executor, database, or business data was connected; this does not verify actual authorization enforcement or final sales/inventory reasoning.
- Native PostgreSQL 17.12 `pg_dump`, `pg_dumpall`, `pg_restore`, `psql`, `postgres`, `initdb`, and `pg_ctl` executables are present under `.tools/postgresql17/bin`; each reports version 17.12.
- Supabase Management API backup inventory returned `daily_backup_records=0`, `pitr_enabled=false`, and `walg_enabled=true` for the confirmed project. No managed restore point is available in that inventory.
- Follow-up against [Supabase backup documentation](https://supabase.com/docs/guides/platform/backups) confirms daily backups are offered for Pro/Team/Enterprise, and free-tier projects need their own `supabase db dump`/`pg_dump` exports. PITR is a paid add-on; its restore replaces the active database, so it is not an appropriate recovery test here. The Management API exposes a [`POST /v2/projects/{ref}/backups/download`](https://supabase.com/docs/reference/api/v2-download-project-backup) endpoint returning a backup file URL, but its current API reference requires `database:write` / `backups_write`; it was not called because this check was constrained to read-only access. Storage API file objects are not included in database backups. Therefore the earlier read-only response (zero daily records, PITR disabled, WAL-G enabled) still does not establish a downloadable backup or verified recovery.
- No database mutation, migration, deployment, backup, restore, or paid model request was made. `flutter run -d chrome --dart-define-from-file=.env.flutter.json` remained silent for about 40 seconds and was stopped.

## Blocked / unverified

- **Recovery readiness update (2026-12-02):** Found the owner's `Connection string` entry in `app/admin_app/.env`. Its credential-redacted endpoint targets `db.webzzasosevzymftgszn.supabase.co:5432/postgres`. The direct host has AAAA-only DNS and the host computer has no IPv6 route; the saved URI also contains an unescaped `@` in user-info. Native `psql` did not return. Effective identity was nevertheless verified using Supabase's SQL read-only Management API: database `postgres`, role `supabase_read_only_user`, server PostgreSQL 17.11 at the target's IPv6 address. A limited read-only schema check found all 30 named base relations and seven required helper functions present, while 14 checked assistant-specific conversation/receipt/task/preview tables are absent as expected for local-only migrations. `pg_dump`/restore still cannot proceed until the owner supplies the exact Session Pooler URI (IPv4 session mode, port 5432) or an IPv6-capable host with a valid URI. The temporary credential directory was removed; no backup or restore artifact exists. Detailed results and the migration plan are in `SUPABASE_MIGRATION_LEDGER_DIFFERENCE.md`.
- Live recheck on 2026-12-02 confirmed the Release admin process is still open and rendering the Arabic Assistant Knowledge monitoring tab. Accessibility text and the rendered window both show the saved-activity database-load error and no usage rows. The page also offers a provider billing link; no request, billing action, refresh, or other state change was triggered during this recheck.
- No database backup has been created or restored. Keep all remote database mutations blocked.
- The running UI attempted capability/evaluation Edge Function reads and displayed a generic service/permission error. No successful live agent model turn or live business-data retrieval was completed through the Edge Function; product-performance reasoning, final sales/inventory analysis, multi-step execution through the app, confirmation/cancellation, customer/admin isolation, persisted outcomes, and actual server-side permission rejection remain unverified.
- The configured `gemini-3.8-flash` has nonzero current OpenRouter pricing and was not called under the USD 0 limit. The free Gemma route was 429. The four successful zero-cost calls used a temporary fixed free model and mock tool schemas only; they do not demonstrate app-integrated model selection or business-data access.
- Admin Chrome launch stalled; the freshly built Windows Release app rendered and was inspected. Capability/evaluation listing failed because the active deployed function source lacks local `list_admin_capabilities` and `list_admin_evaluation_cases` actions. The local actions also call `authorizeAdminTest`, which checks `admin_ai_assistant_can_test_key()` and therefore `settings.write`; verify effective server-side permission after an owner-authorized deployment. No live registry or evaluation fixture data was returned in the UI.

## Next bounded actions (database recovery readiness)

1. Replace the `Connection string` entry in `app/admin_app/.env` with the exact shared Session Pooler URL from Supabase Dashboard → Connect (session mode, port 5432), including project-qualified username and valid URI-encoding for reserved password characters; alternatively use an IPv6-capable machine and a valid direct URI. Do not guess the pooler hostname from the region.
2. Verify the live database identity with a read-only SQL query, then create and checksum a native backup outside the repository and restore it into an isolated loopback-only PostgreSQL 17.12 cluster.
3. Finish restored-object/dependency checks and the migration reconciliation gates/order in `SUPABASE_MIGRATION_LEDGER_DIFFERENCE.md`. Do not apply migrations or repair remote history in this milestone.
