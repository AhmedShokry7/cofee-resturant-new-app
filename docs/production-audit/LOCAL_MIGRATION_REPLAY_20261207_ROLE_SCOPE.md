# Local Migration Replay — Role Scope — 2026-12-07

- Runtime: disposable PostgreSQL 17.12 using `tools/db_replay/replay.ps1`; no Docker or Supabase local stack.
- Chain: **449** numbered CLI migrations applied once, including subscription grants, subscription branch scope, and shared role branch scope migrations. No migration SQL errors or duplicate versions.
- Schema assertions: **35 PASS, 0 FAIL**.
- Focused SQL contracts: **9/9 passed** — app-settings direct-write restriction, customer websites read permission, revenue-target direct-write restriction, HR headcount authorization, Admin dashboard branch-scoped reporting and write protection, trusted rate limiting, coupon serialization, customer product-subscription authorization, and rollback-only cancellation.
- Synthetic role assertions verify global Owner and Manager retain all-branch scope; branch managers stay assigned-branch only; legacy unscoped branch-manager/cashier roles fail closed in shared helpers; and new unscoped non-global role assignments are rejected. Subscription and customer fixtures are transaction-scoped and rolled back.
- Migration `20261207192700_enforce_role_branch_scope.sql` hardens `identity.can_manage_branch()` and `identity.manages_all_branches()` and installs a shared trigger enforcing the Owner/Manager-only all-branch policy. The clean replay harness now defaults to no demo seed because its clean-install assertions require empty catalog and stock tables; demo seeding remains opt-in.
- Full replay output: [`LOCAL_MIGRATION_REPLAY_20261207_ROLE_SCOPE.txt`](LOCAL_MIGRATION_REPLAY_20261207_ROLE_SCOPE.txt), SHA-256 `23E6B063110227687BE844A42CE0DFC951ED3CF90BB36C612DADEE9570938C7B`.
- Limits: disposable vanilla PostgreSQL with repository Auth fixtures is not proof of hosted Supabase authorization, gateway behavior, Edge Function compatibility, customer/Admin end-to-end behavior, or migration provenance on the existing project.
- Remote access and recovery remain blocked as described in the engineering backlog: linked CLI authentication returned HTTP 401 before reading current ledger state; no verified backup/restore recovery point exists. No remote schema/data query or write occurred.
