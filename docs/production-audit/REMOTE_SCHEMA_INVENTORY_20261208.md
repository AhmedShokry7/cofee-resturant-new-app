# Live Supabase Schema Inventory — 2026-12-08

**Project:** `webzzasosevzymftgszn` (`cofee-resturant-new-app`)  
**Database:** PostgreSQL 17.11  
**Capture:** Supabase Management API read-only SQL endpoint as `supabase_read_only_user`; no writes.  
**Inventory SHA-256:** `5703D5E11BEE7FB2DBB83C72B0F048259984D41A647EE8EC03B2F5C99378F692`  
**Raw catalog inventory:** `.tmp/supabase-finalization-20261208-111005/remote-schema-inventory.json` (local ignored evidence; object definitions and metadata, no customer rows).

## Catalog counts

- Schemas: 28
- Relations: 396 (m=4, p=1, r=306, S=19, v=66)
- Columns: 3869
- Constraints: 1322
- Indexes: 763
- RLS policies: 223
- Non-internal triggers: 129
- Functions: 871
- Extensions: 8

This is a current structural inventory, including columns, constraints, indexes, RLS policy expressions, trigger definitions, routine signatures/security flags, owners and extension versions. It is not a restorable backup. A table-grant enumeration through `information_schema.role_table_grants` was empty for the read-only identity and must not be interpreted as proof of absent ACLs; a full privilege review requires an authorized database role or explicit `pg_catalog` ACL extraction.

The authenticated CLI migration listing identifies the same project but emits a combined local/remote view. A direct read-only query of `supabase_migrations.schema_migrations` produced the current authoritative ledger snapshot recorded in `MIGRATION_REMOTE_LEDGER_LIVE_20261208.csv` (429 rows). Local-vs-hosted version/name differences are recorded in `MIGRATION_LIVE_RECONCILIATION_20261208.csv`; name/version matches do not prove migration body or effect equivalence.

## Backup/recovery gate

The backup-list API reports **0 managed backup records**, `pitr_enabled=false`, and `walg_enabled=true`. The current CLI-created connection reaches PostgreSQL 17.11 as `cli_login_postgres`, but that role is neither superuser nor `BYPASSRLS`. A full `pg_dump` failed at `LOCK TABLE auth.users ...` with `permission denied for schema auth`; the output was zero bytes and is not a backup. The host has PostgreSQL 17.12 client/server tools for isolated work and no Docker prerequisite, but its native extension directory lacks `pg_cron`; a faithful restore still requires resolving extension/role compatibility using the actual archive and a supported isolated procedure.

No remote writes, migrations, password changes, or data mutations occurred.
