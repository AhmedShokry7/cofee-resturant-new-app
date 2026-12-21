# HR Resume Point

**Updated:** 2026-12-21

## Exact next task

Continue the HR RPC/permission audit, sensitive employee field visibility,
compensation snapshots, two-session payroll/compensation concurrency, leave
balance, and offboarding finalization. Eight rollback-contained HR SQL contract
files now pass on the isolated PostgreSQL 17.12 clone after applying the local
forward corrections. The new nested branch metadata test reproduced the
out-of-scope affiliation before the fix and passed after it. Do not use
production for test work. Preserve the existing modified HR attendance page.

## After test baseline

1. Continue employee sensitive-field and storage review, plus two-session tests for same-period generation, advance approval, and compensation overlap.
2. Admin `flutter analyze --no-pub` passed with no issues in 18.0 seconds. Fresh Customer and Admin web builds passed in 141.5 and 160.5 seconds; mobile/desktop builds were not run. Rerun relevant checks after Dart changes.
3. Implement the next confirmed policy-independent gap inside an existing destination.
4. Update `HR_PROJECT_STATE.md`, this file, and the relevant `docs/autonomous/` records.

## Safety state

- No HR production migration/deployment has been made. The correction was
  applied only on an isolated clone of the local replay cluster.
- Do not treat project notes about the Supabase ledger as current without a new read-only check.
- Do not touch unrelated Customer, Admin, docs, migration or generated-artifact changes.
- Maintain page count 12 and IDs in `HR_PAGE_INVENTORY.md`.
