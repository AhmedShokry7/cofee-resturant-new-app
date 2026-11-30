# Marketing migration report

Date: 2026-11-30.

## Migration source

`supabase/migrations/20261130160000_marketing_cloud_foundation.sql` adds marketing event, audience, analytics, provider metadata, workflow, recovery, permission, and server-event foundations. Review the migration file itself for the authoritative object list.

## Applied status

**Not applied.** The user stated the database is still under development. In this work, the project reference visible in local configuration was not independently confirmed as the intended development target, the live migration ledger was not inspected, and no restorable backup was verified. No remote schema write was made.

## Local verification

Extracted server-trigger functions for registration, completed orders, and coupon redemption were exercised in an isolated synthetic PostgreSQL 17 cluster. Expected server-authored event rows were created. This validates those snippets against the synthetic fixture only; it is not a full migration test and does not establish Supabase RLS, grants, existing-schema compatibility, or remote application success.

## Required before applying

1. Independently confirm the exact development project identity and migration ledger.
2. Verify a restorable development backup/snapshot and an agreed rollback path.
3. Apply only this additive migration to that development target.
4. Verify created objects, policies, grants, RPC allowlists, triggers, and representative data paths.
5. Record CLI output and remote migration version in this report before proceeding to any production environment.
