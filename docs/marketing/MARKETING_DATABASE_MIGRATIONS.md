# Marketing migration and deployment notes

The additive file is `supabase/migrations/20261130160000_marketing_cloud_foundation.sql`. It extends marketing objects only and does not reset data or rewrite migration history.

## Deployment state
The file is present in the workspace. The Supabase CLI migration ledger was read-only checked. The active link resolves to a **production** environment, and this migration is absent from its remote ledger. It was not applied. The request identifies the target as development, so the mismatch must be resolved before deployment; no backup/restore verification was done.

## Pre-deployment review
1. Point the existing Supabase CLI link at the intended development project; verify its environment without printing connection secrets.
2. Compare local versions against that development project’s remote migration ledger.
3. Inspect the target schema for the referenced columns/functions, especially `orders.orders.completed_at`, `grand_total`, `currency_code`, the current cart shape, `identity.can_manage_branch`, and `identity.has_permission`.
4. Take/verify the authorized development backup and restore path.
5. Apply this unique forward-only migration; capture CLI output and recheck the ledger.
6. Run database/RLS/branch-isolation tests and smoke-test authenticated RPCs.

## Recovery
A forward correction migration is preferred. The migration is additive; if it fails transactionally, inspect the exact failed statement and database state before retrying. Do not drop marketing tables or roll back by deleting data. If rollback is required, disable new RPC entry points in a reviewed forward migration and preserve records for investigation.

No destructive operation or live customer send is authorized by this file.
