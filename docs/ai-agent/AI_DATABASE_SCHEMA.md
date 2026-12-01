# AI Database Schema

## Existing assistant-related schema

The repository contains scoped admin assistant RPCs (migrations 271–277 and `20261125180000_admin_assistant_operational_reads.sql`), server-side action preview tables, provider usage telemetry (294), AI provider channel configuration (295–296), knowledge/version tables, and rate limiting. These surfaces are not evidence that every local migration has been applied to TEST.

## Prepared, unapplied schema

Additive local migrations now prepare staff-owned conversations/messages, bounded task traces, server-generated task IDs, confirmation previews, server-derived execution receipts, and provider latency aggregates. The kitchen ticket action preview is in `20261201045000_admin_assistant_kitchen_ticket_status.sql`; receipt capture and listing are extended in the subsequent `20261201050000_admin_ai_execution_receipts.sql`. These migrations have not been applied or exercised against a database. Durable approval recovery, retention rules, and evaluation records remain open. Before applying any migration, reconcile the local chain against the remote ledger, obtain a restorable backup, and prove restore in an isolated environment. Do not store provider keys or unnecessary customer data in conversation records.

## Database safeguard status

Read-only queries on 2026-11-30 confirmed project `cofee-resturant-new-app` / reference `webzzasosevzymftgszn`, active/healthy status, and the existing AI channel config row. No secrets were selected. The CLI identifies the database target as `production`; its branches list is empty. This conflicts with the earlier owner-confirmed TEST classification in `docs/production-audit/MIGRATION_RECONCILIATION.md`, so the target must be treated as potentially production until that label is reconciled.

The fresh ledger query returned 396 rows, latest version `296`. The previous audit recorded 329 rows on 2026-11-29. The chain remains divergent, and the earlier backup review found no verified restorable backup/PITR. No migration, ledger change, or database write was made. Do not apply migrations or deploy against this target until project environment and recovery safeguards are verified.

**Local process check (2026-12-01):** the ambient `SUPABASE_URL` in this execution shell resolves to project ref `ldnjeyytwenxrteggjry`, while `supabase/config.toml`, the admin app public configuration, and readable local environment files point to `webzzasosevzymftgszn`. The root `.env` was not readable in this sandbox. No database query was sent to either project during this check, and the ambient URL must not be treated as proof of the intended target. Any later live verification needs an explicit project-ref check and the existing recovery gate.
