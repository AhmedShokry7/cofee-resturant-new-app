# Differential Review — Database Replay Contracts

**Scope:** `supabase/tests/app_design_test.sql`, `supabase/tests/theme_version_restore_runtime_test.sql`, and `tools/db_replay/replay.ps1`, plus their verification record updates. Production migrations and application runtime code were not changed in this review.

## Executive Summary

| Severity | Findings |
| --- | ---: |
| Critical / High / Medium | 0 |
| Low | 1, fixed |

**Overall risk:** Low. **Recommendation:** Accept the reviewed local test-harness changes. No claim is made about current hosted Supabase behavior.

## Review Findings

### LOW — Missing registered SQL tests were silently skipped — fixed

`tools/db_replay/replay.ps1:230-234` previously continued when a registered SQL behavior-test file did not exist. A rename or accidental deletion could therefore reduce contract coverage while leaving a successful replay summary. The harness now increments the failure count and emits `FAIL missing behavior test` for that condition. All 28 registered test files exist and execute in the latest replay.

## Test-Fixture Review

- `app_design_test.sql` now scopes its temporary manager-permission deletion to the joined `design.publish` permission, restores that grant before later publish calls, and uses the explicit three-argument RPC overload. Invalid-document checks remain under authenticated role; privileged fixture setup is performed as the local database owner. All fixture changes are rolled back.
- Schema-version rejection now tests v4 because the current validator supports v3. The version-restore contract derives expectations from sequence values because PostgreSQL sequence increments are not rolled back; both changes were exercised in the replay.
- `theme_version_restore_runtime_test.sql` publishes synthetic Classic documents, checks that restore appends a version after the source sequence value, confirms earlier history remains intact, verifies the published document/audit trail, and rolls back the fixture.
- Git history confirms the original permission-deletion fixture dates to 2026-11-04; no production authorization code was removed or weakened in this diff.

## Verification and Limits

- Isolated PostgreSQL 17.12 clean replay: 456 migrations applied, 35/35 schema assertions, 28/28 SQL behavior contracts, 2/2 concurrency checks, zero failures.
- Transcript: `.tmp/db-replay-theme-runtime-20261208h/replay-report.txt`.
- SHA-256: `7D4CA57F590A6779B715A72BD1DCA90DF02B7A8E3B958C6DD17ACEC005A1A7C6`.
- `git diff --check` passed for the reviewed files.
- The absent-file branch is verified by code-path inspection and by confirming all registered fixtures exist; no destructive test was performed by removing a real contract file.
- This replay uses a disposable local database and synthetic identities. It does not verify the current hosted migration ledger, backup recoverability, remote grants/RLS, deployed RPCs, or Edge Functions.
