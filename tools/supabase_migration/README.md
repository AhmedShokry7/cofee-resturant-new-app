# Supabase migration preparation tools

Source capture tools target `webzzasosevzymftgszn` explicitly. Prepared Zurich checks require a different verified ref and perform reads only; they do not write to either project. Private evidence lives under ignored `.tmp/supabase-migration/` with an ACL limited to the current Windows user and SYSTEM. The placeholder Zurich config is outside Git in `%USERPROFILE%/.supabase-migration-config/`. Do not commit or print their contents.

| Tool | Purpose | Verification |
|---|---|---|
| `source_inventory.ps1` | Read-only Management API catalog, exact table counts, Storage metadata, jobs, ledger, function metadata and secret names | `summarize_inventory.ps1` writes a redacted repository summary |
| `preflight.ps1` | Validate refs, URLs and local tools without remote mutation | Wrong ref/URL exits nonzero |
| `backup_key.ps1`, `portable_key.ps1` | Protect original key with local DPAPI, wrap a portable encrypted envelope with an independent random recovery passphrase | Envelope round trip, wrong key and corruption rejection tested; external passphrase escrow/read-back still required |
| `database_backup.mjs` | Stream `pg_dump` custom archive and explicit read-only role catalog export into AES-256-GCM files | Decrypt, SHA-256 and `pg_restore --list`; full restore separate |
| `storage_export.mjs` | Download each inventoried object using the existing source service credential into AES-256-GCM files; preserve metadata and hashes | `--verify` decrypts every byte and checks size/SHA-256; resume skips verified objects |
| `edge_backup.mjs` | Encrypt deployed function body responses from the read-only Management API | `verify` decrypts and hashes each body |
| `vault_key_backup.mjs` | Encrypt the source Vault root key from the documented API | `verify` decrypts and checks format without revealing it |
| `verify_backup.ps1` | Verify manifest members and hashes | Synthetic tamper test exits nonzero |
| `prepare_app_switch.ps1` | Stage Customer/Admin public target defines in a private directory | Dry-run and source-ref rejection tested |
| `url_remap.mjs` | Pure decision helper for exact source Storage URLs | `node --test tools/supabase_migration/url_remap.test.mjs` |
| `backup_set.mjs` | Build/verify a detached source recovery set with component manifests, toolkit and operator documentation | Offline decryption and mandatory-member checks passed; no source contact |
| `stage_recovery_set.mjs` | Verify the detached set, then stage its encrypted components and private inventory in a fresh recovery workspace | Tested against the accepted set; staged database archive passed independent verification without source contact |
| `transition_gate.mjs` | Fail closed on missing rehearsal/cutover/rollback evidence; performs no writes or switches | Four synthetic refusal/acceptance scenarios passed; real destination evidence remains pending |
| `edge_dependency_inventory.mjs` | Scan encrypted deployed bodies in memory and report configuration **names** and provider markers only | 23 deployed bodies scanned; 27-name handoff validated (10 escrowed / 17 missing) |
| `load_destination_config.ps1` | Check/load only the private Zurich read-only connection fields; reject placeholders/source ref, require actual pooler host and verified TLS | Placeholder rejection and syntax passed; no destination credentials supplied yet |
| `verify_destination_extensions.mjs`, `verify_destination_roles.mjs`, `verify_restored_counts.mjs`, `archive_content_audit.mjs`, `compare_catalog_inventory.mjs`, `verify_destination_storage.mjs`, `verify_destination_edge.mjs` | Read-only Zurich compatibility and exact parity checks after approved restore | Prepared; no Zurich project/access yet |

## Operational constraints

- PostgreSQL 17.12 client binaries are in `.tmp/postgresql-17.12-portable/pgsql/bin`; source reports 17.11. The Supabase CLI 3.4.0 is in `.tmp/supabase-cli/supabase.exe`. Neither is a substitute for a compatible Supabase restore environment.
- The source direct IPv6 database endpoint is unreachable here. The Management API reported the session pooler host; `psql` authenticated through port 5432 as `postgres.<source-ref>`. Do not use port 6543 transaction pooling for dumps.
- PostgreSQL 17 `pg_dump` starts a consistent `SERIALIZABLE, READ ONLY, DEFERRABLE` transaction with the chosen flag. The role export uses `BEGIN READ ONLY`. Pooler startup `PGOPTIONS` did **not** enforce `default_transaction_read_only` in an observed check; the toolkit does not rely on it.
- The original DPAPI key file cannot be opened after losing this Windows user profile/machine. `portable_key.ps1` creates a separately encrypted key envelope; its random passphrase remains in a separate DPAPI file until the owner exports it to encrypted external USB or a trusted password manager and verifies read-back. Independent custody is still a hard acceptance gate. Never copy the raw key into Git, chat or a log.
- A `pg_restore --list` result proves archive readability, not restoration. Full Supabase restoration requires compatible `pg_cron`, `pg_net`, Vault and managed-service behavior; they are absent from the native Windows PostgreSQL installation.
- Database, Storage and Edge exports occur at different times while source writes continue. The preparation backup is not the final cutover snapshot. Final frozen data and Storage delta reconciliation are mandatory.

The official [Supabase backup and restore guide](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore) describes separately handling roles, managed schemas, migration history, Storage bytes, functions, settings and Vault root key. Do not blindly restore platform-managed objects into a new hosted project.

## Current Zurich rehearsal tools · 2026-12-27

- `sync_changed_tables_atomic.mjs --dry-run|--apply` reads the Seoul source
  through the Management SQL API using SELECT-only statements. Its content
  query returns all reconciled tables under one statement snapshot. Apply
  requires the explicit Zurich rehearsal environment marker, validates target
  columns/generated expressions/primary keys, and commits or rolls back as one
  transaction. It archives `cron.job_run_details` and `net._http_response`
  under RLS-only `migration_archive` tables; it does not import source Auth
  sessions, refresh tokens, MFA claims, or live Realtime subscriptions.
- `deploy_zurich_edge_isolated.mjs` requires the Zurich rehearsal marker and
  checks inactive cron, empty pg_net queue and disabled Auth hooks before
  bundle preflight/deployment. `EDGE_SOURCE_ROOT` can select the ignored
  current-Seoul CLI download workspace. Runtime checks send OPTIONS only.
- `verify_edge_download_parity.mjs` compares source files from the read-only
  Seoul and Zurich Supabase CLI downloads without printing file contents or
  hashes.
- `verify_brevo_read_only.mjs` validates the configured credential and sender
  with GET calls only; it never sends mail or prints configuration values.
