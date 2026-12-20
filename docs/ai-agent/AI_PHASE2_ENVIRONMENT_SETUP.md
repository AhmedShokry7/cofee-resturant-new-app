# Phase 2 — Environment Setup and Safety Gate

> **Phase 3 follow-up (2026-12-20):** The user's explicit project clarification supersedes the Phase 2 “not conclusively development” conclusion for the exact ref shown below. Deno is still absent from the current Windows execution environment, so `.github/workflows/deno-ai-edge.yml` was added for a credential-free Deno runner. That workflow has not run yet. No migration or deployment was performed.

**Date:** 2026-12-20
**Decision:** local implementation and test-harness work only. No database write or hosted request was made.

## Target identification

| Check | Observed result |
|---|---|
| `supabase/config.toml` project ref | `webzzasosevzymftgszn` |
| Supabase project metadata | `cofee-resturant-new-app`, ref `webzzasosevzymftgszn`, `ACTIVE_HEALTHY`, PostgreSQL 17.11 |
| Development branches | None returned by the Supabase branches listing |
| Local project label | `supabase/config.toml` says existing production project; Phase 1 metadata/reporting also treats it as production |
| Environment conclusion | **Not conclusively development**; database writes and deployments remain blocked |

The project is not treated as development merely because the Phase 2 request describes an unfinished development environment. The only connected project matches the known ref and has no isolated development branch.

## Actions taken

- Read the Phase 2 requirements, inspected Git status and relevant diffs, and preserved existing local changes.
- Made only local Dart/test changes listed in `AI_PHASE2_CUSTOMER_INTEGRATION.md`.
- No migration was applied, no SQL was executed, no Edge Function was deployed, no provider setting was changed, no provider request was sent, and no customer rows were read.
- No new Supabase project or branch was created, so no external cost was incurred.

## Deno and CI

The current execution host is Windows PowerShell 7.7. `Get-Command deno` and `where.exe deno` found no executable. Two Deno-named directories are on `PATH`, but neither contains `deno.exe`; common per-user, Program Files, and tools locations checked were also absent. The repository has no `.github/workflows` job for the `ai-assistant` Edge tests. Deno was not installed and no CI job was triggered.

To unblock hosted testing, provide either an identified isolated development project/branch with an explicit ref and synthetic-only data, or a development/CI runner that already has Deno and no production credentials. Reconcile migrations and permissions in that environment before seeding or deploying.

## Required setup before database-backed Phase 2 work

1. Establish and document the exact development project ref, with an isolated branch or project that cannot reach production data.
2. Confirm migrations are reconciled and the synthetic fixture can be reset by exact fixture IDs without removing other development rows.
3. Configure an approved low-cost provider route and synthetic staff/customer identities in that isolated target.
4. Add CI coverage for `deno test` and `deno check` with fixture-only environment variables and network denial or mocked fetches.

These are blockers, not actions performed in this phase.
