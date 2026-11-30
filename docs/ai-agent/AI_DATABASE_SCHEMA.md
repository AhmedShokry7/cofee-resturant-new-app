# AI Database Schema

## Existing assistant-related schema

The repository contains scoped admin assistant RPCs (migrations 271–277 and `20261125180000_admin_assistant_operational_reads.sql`), server-side action preview tables, provider usage telemetry (294), AI provider channel configuration (295–296), knowledge/version tables, and rate limiting. These surfaces are not evidence that every local migration has been applied to TEST.

## Proposed schema

Persistent admin conversations, messages, structured tasks, tool executions, confirmations, and evaluation records are **not added in this pass**. Before designing/applying them, reconcile the local chain against the remote ledger, take a restorable backup, and prove restore in an isolated environment. Then use additive tables with owner/organization isolation, strict RLS, minimal retention, and forward-only migrations. Never store provider keys or unredacted unnecessary customer data in conversation records.

## Database safeguard status

Read-only queries on 2026-11-30 confirmed project `cofee-resturant-new-app` / reference `webzzasosevzymftgszn`, active/healthy status, and the existing AI channel config row. No secrets were selected. The CLI identifies the database target as `production`; its branches list is empty. This conflicts with the earlier owner-confirmed TEST classification in `docs/production-audit/MIGRATION_RECONCILIATION.md`, so the target must be treated as potentially production until that label is reconciled.

The fresh ledger query returned 396 rows, latest version `296`. The previous audit recorded 329 rows on 2026-11-29. The chain remains divergent, and the earlier backup review found no verified restorable backup/PITR. No migration, ledger change, or database write was made. Do not apply migrations or deploy against this target until project environment and recovery safeguards are verified.
