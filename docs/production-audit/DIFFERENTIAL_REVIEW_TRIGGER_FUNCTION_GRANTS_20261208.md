# Differential Review: Trigger-Function Execute Grants (2026-12-08)

## Executive Summary

| Severity | Count |
|---|---:|
| Critical | 0 |
| High | 0 |
| Medium | 0 |
| Low (fixed locally) | 1 |

**Overall risk:** Low for the reviewed ACL change after the local fix. Hosted state remains unverified.
**Recommendation:** Conditional. The migration and runtime contract pass the full isolated chain, but this is not approval to apply remotely; the documented backup/recovery and current-ledger gates remain unmet.

## Scope and Change

Reviewed `supabase/migrations/20261208150000_harden_identity_trigger_function_grants.sql` and its rollback-contained contract `supabase/tests/trigger_function_grants_test.sql`, against migration 081's function-grant invariant, migration 188's explicit identity trigger grants, and the full current migration chain. The candidate migration is untracked in Git, so no commit or blame history exists for it; comparison used the executable chain and catalog evidence instead.

The migration removes `PUBLIC` and `anon` EXECUTE on trigger-returning functions in the application's schemas while preserving direct grants to named roles. Trigger execution continues through attached database triggers. The full current catalog contained 68 application trigger functions.

## Finding (Fixed Locally)

### LOW: Trigger ACL hardening omitted three application functions

**Before fix:** The schema allowlist omitted `floor` and `inventory`. Catalog inspection found `floor.sync_customer_event_cancellation()`, `inventory.validate_movement_variant()`, and `inventory.validate_stock_variant()` still executable by `anon`. The other 65 trigger functions were non-executable by `anon` after the candidate migration.

**Attack surface:** An anonymous caller with direct function execution would still be rejected because PostgreSQL trigger-returning functions cannot be called outside trigger context. Anonymous callers also lack table TRIGGER privileges. Therefore this was a least-privilege/coverage gap, not a demonstrated route to unauthorized data access or writes. Before revocation, direct calls are rejected by trigger-context checks; after revocation, the ACL denies execution first.

**Fix:** Expanded the migration's application-schema coverage and all related runtime assertions to include the six current schemas `ai`, `engagement`, `floor`, `inventory`, `kitchen`, and `subscriptions`. The runtime assertion now searches the complete current application trigger inventory represented in the clean chain. Updated stale test narration so the execution evidence points to version `20261208150000` rather than the unrelated migration number 216.

**Post-fix evidence:** Full isolated PostgreSQL 17.12 replay applied 458 migrations; 35 schema assertions, 41 SQL behavior contracts, and 2 multi-session concurrency checks passed with zero failures. Transcript SHA-256: `5D27A6760FA0351D77C7B3DD2C24E2110D6BDCE3B0D7EC32AEE1648EB285F845`. The trigger contract verifies no anonymous-executable trigger function remains across current application schemas, named grants survive, signup/profile/staff-separation triggers still behave, and direct anonymous calls fail. Focused migration dependency/ACL tests passed 15/15.

## Blast Radius and Coverage

- 68 current application trigger functions enumerated in the isolated PostgreSQL catalog.
- Three previously missed anonymous EXECUTE grants; all three now fall within the migration's loop.
- Full replay executes each migration and registered rollback-only SQL contract; the trigger contract covers catalog ACLs across all listed application schemas and behavioral paths for identity triggers.
- The app schema set remains an explicit list. A future migration that adds a new application schema with trigger functions must extend this migration pattern and its catalog contract; no claim is made that the one-time migration automatically handles future schemas.

## Historical Context and Limitations

- The candidate migration is not in Git history, so blame/revert analysis is unavailable.
- Migration 081 established the earlier function-grant invariant; migration 188 deliberately granted authenticated and `supabase_auth_admin` execution for account-separation triggers. The current contract confirms those explicit grants and trigger behavior remain intact.
- The replay uses synthetic local PostgreSQL. It does not prove current hosted schema, ACLs, migration ledger entries, or behavior in Supabase.
- No remote migration, production-data change, function deployment, or customer workflow was run.

## Decision

Keep the candidate migration in the local forward-only chain. Do not apply it remotely until the existing project's current ledger/schema are refreshed and a verified backup plus tested restore procedure is available. Modern publication state is unaffected.
