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
| `zurich_ai_backup.mjs` | Project-pinned Zurich AI backup for the current Postgres archive and four AI Edge Functions; accepts only the exact Zurich direct endpoint or session pooler identity from private config, with verified TLS and a protected recovery key | `capture-edge`/`verify-edge` authenticate-decrypt every function body; `capture`/`verify` additionally require a readable `pg_dump` archive and fail closed after 120 seconds. Output may be stored in the private profile backup directory or the explicitly approved `D:\Zurich-Backups\` subtree; recovery key stays under the separate profile key directory. |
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
- `zurich_ai_backup.mjs probe-schema <schema>` is diagnostic only: holds one exported read-only snapshot, streams a schema-only archive to `pg_restore --list`, and stores no output. Small Zurich `supabase_migrations` and `auth` schemas passed; `public` exceeded 60 seconds. This is not a backup or restore test.
- Dec 30 network recheck: direct Zurich AAAA resolves but TCP/5432 returns `ENETUNREACH`; this host has no IPv6 default route. Management API lists no downloadable v1 backups; the v2 endpoint says physical backups are non-downloadable and the cloneable-backups endpoint says cloning is unavailable for this organization. Supported next path is this pinned `pg_dump` tool from an IPv6-enabled host using the exact direct endpoint (or after enabling direct IPv4); neither path was available here.
- A verbose diagnostic records only an allowlisted catalog phase and stderr digest. Zurich `public` timed out at `subscriptions`; a no-subscriptions diagnostic flag did not change it. This is not enough to claim a root cause or accept a backup.
- `admin_ai_agent_task_delegated_authorization` is local-only. Authenticated staff issue a short-lived scope limited to saved read-only tools and current branches. Worker claims return task metadata and saved step metadata, but not the request text; the ephemeral lease token is returned only to the worker and only its hash is stored. Each step rechecks active staff, current permission, branch scope, task/delegation expiry, cancellation, and lease fencing.
- Current AI Agent deployment checkpoint (2026-12-30): the delegated worker has fixed order, product-performance, and payment-metrics read adapters. Each read RPC rechecks current staff status, permission, branch scope, delegation/task expiry, cancellation, and lease fencing before persisting a bounded result. Zurich AI migrations 315–320, `20261229144900`, `20261229193029`, `20261230150000`, and `20261230170000` have exact verified ledger rows; HR 313/314 remain unapplied. The protected `admin-ai-agent-worker` endpoint and one-minute cron job 16 are deployed/configured; direct invocation returned `idle`, and read-only inspection found no eligible tasks or delegations. Local Deno/PGlite contracts and a live rollback-only synthetic SQL contract passed. This does not verify a real business task. The account's `functions list` request returns 403, so deployment versions cannot be independently listed through that endpoint. Owner explicitly waived the database backup/rehearsal gate for this AI goal; stop backup investigations.
- Authenticated Customer and Admin app smoke tests demonstrate keyless local responses. Direct Edge model requests fail closed because there is no approved free provider credential/configuration. Actual provider-backed workflows, model accuracy/latency measurement, and a live eligible background task remain unverified.

### AI Agent rollback boundaries

- Before any rollback, disable only the verified `admin-ai-agent-worker` cron
  row (`jobname` and expected job id must match) and confirm it is inactive.
  Revoke/rotate the worker dispatch secret through the private Supabase
  configuration and Vault workflow; never place it in SQL history or logs.
- Edge rollback is a redeploy of the last verified function bodies from the
  encrypted function artifacts, followed by authenticated health checks. The
  current CLI account cannot list function versions (403), so do not assume a
  remote version number is a recoverable rollback artifact.
- The AI migrations are additive or replace security-definer functions and
  create durable task/delegation state. There is no safe blanket down migration:
  retain rows and ledger history. If a function defect is found, deploy a
  forward correction; only revoke/drop a specific new function after checking
  its exact signature, dependents, grants, and live task state. Do not drop
  task tables or edit migration history as rollback.
