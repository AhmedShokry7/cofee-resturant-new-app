# HR Resume Point

**Updated:** 2026-12-21

## Exact next task

Collect and resolve the three failure events from the in-progress full Admin
Flutter JSON run, rerun the complete Admin suite, and verify the final HR web
build. Then continue the next policy-independent gaps inside the existing 12
destinations: effective-dated employment/contract history, leave accrual and
carryover configuration, performance/disciplinary records, and final
settlement policy workflow. Do not end at this checkpoint; preserve the exact
12 IDs/order and keep using isolated PostgreSQL only.

## Verified in this continuation

- Forward-only isolated migrations now cover payroll-period eligibility,
  effective-date proration, same-period payroll serialization, cross-period
  salary-advance claim serialization, policy RLS, readable maker/checker names,
  and private employee documents.
- Actual two-session PostgreSQL checks pass for same-period generation (one
  shared run and statement), cross-period salary-advance claims (exactly one
  claim), and concurrent compensation effective dates (one version, no
  overlap; competing write rejected).
- Nine rollback-contained HR SQL contracts pass on isolated PostgreSQL 17.12.
  They include real restricted-role branch/document checks and a document
  version/access/archive audit contract.
- Admin analysis passes with no issues. Targeted document/settings tests passed
  13/13; payroll CSV/page tests passed 6/6.
- All 20 HR tables have RLS enabled; no public `admin_hr_*` RPC is executable
  by anon in the local authorization audit. The document bucket is private and
  its metadata tables deny direct authenticated reads.
- Payroll proration remains configurable and versioned. Its new migration does
  not seed or activate an unapproved legal or financial policy.
- The payroll detail offers a branch-scoped, formula-safe CSV export. Employee
  documents appear in the existing employee-file dialog; no destination was
  added or reordered.

## Current blockers and acceptance limits

- The full Admin suite has a fresh JSON rerun in progress. A prior run during
  this continuation ended at 1,839 passed, 5 skipped, and 3 failed; capture and
  fix those exact failures before recording a final result.
- Admin Web build after the latest HR changes is pending.
- Local Supabase clean-stack replay is unavailable because Docker is missing.
  Incremental migration/tests ran against the isolated PostgreSQL clone; this
  does not prove a clean install.
- Real Storage HTTP upload/download is not available in the isolated PostgreSQL
  harness. The SQL storage policies and app unit/UI flow are tested, but the
  actual Supabase Storage service integration is not.
- Employment contracts remain one current row rather than complete effective-
  dated history. Leave accrual/carryover/holiday rules, overtime policies,
  performance/disciplinary records, complete final settlement, broad HR
  reports/alerts, and full visual/accessibility verification remain incomplete.
- Legal/company financial policies need approved sources and effective dates.
  No unsupported statutory formula is enabled.
- Production backup/recovery remains unverified. No production migration or
  deployment was run.

## Safety and preservation

- No production database operation or deployment has occurred.
- Keep the shared dirty worktree intact; do not reset, clean, or overwrite
  unrelated Customer/Admin changes or generated artifacts.
- Maintain the exact 12 destination IDs and navigation order in
  `HR_PAGE_INVENTORY.md`.
- Record exact commands, counts, skips and blockers in `HR_TEST_MATRIX.md` and
  keep `docs/autonomous/RESUME.md`, `PROJECT_STATE.md`, and `TASK_BACKLOG.md`
  current before execution limits.
