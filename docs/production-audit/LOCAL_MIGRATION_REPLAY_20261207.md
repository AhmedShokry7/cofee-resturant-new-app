# Local migration replay — 2026-12-07

- Runtime: isolated PostgreSQL 17.12 created by `tools/db_replay/replay.ps1`; no Docker or Supabase local stack required.
- Chain: all 446 numbered CLI migrations applied once, with zero duplicate versions and no SQL errors.
- Schema assertions: 35 PASS, 0 FAIL. The harness now fails the run when any printed assertion row is `FAIL`.
- Focused SQL contracts: 5/5 passed — app settings direct-write restriction, `customer_websites.read`, trusted rate limiting, coupon serialization, and rollback-only order cancellation.
- Fixture boundaries: seed data disabled. The Phase 1.3 branch and cancellation test rows are synthetic and exist only in the isolated database; cancellation fixtures are rolled back. The Auth schema and `pg_cron` behavior use local compatibility fixtures.
- Limits: this proves clean-chain syntax/order and these isolated PostgreSQL contracts. It does not prove hosted Supabase RLS semantics, Edge Function behavior, or application/provider end-to-end workflows.
- Production access: no remote query/write was made during this replay; no remote migration or deployment occurred. Existing-project remote migration writes remain blocked until verified restore recovery is established.
- Full transcript: [`LOCAL_MIGRATION_REPLAY_20261207.txt`](LOCAL_MIGRATION_REPLAY_20261207.txt), SHA-256 recorded in the engineering backlog.
