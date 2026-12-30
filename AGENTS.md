<!-- MOMENTIC SKILLS START (mo) -->
## Momentic agent skills (`qa skills`)

This project has Momentic agent skills installed in `.agents\skills/`. Before you run Mo sessions with the `qa` CLI, load the most relevant skill: `mo-qa`.
<!-- MOMENTIC SKILLS END (mo) -->

## Persistent engineering ownership

- Keep `docs/autonomous/` current. Read `RESUME.md`, `PROJECT_STATE.md`, and
  `TASK_BACKLOG.md` before resuming a multi-session project task.
- Preserve all pre-existing tracked and untracked work. Inspect `git status`
  and the relevant diff before editing; never use destructive Git commands to
  clear unrelated changes.
- The repository contains the Customer Flutter app at the root, the Admin
  Flutter app at `app/admin_app`, and Supabase migrations/functions/tests under
  `supabase/`. Keep changes incremental and follow scoped `AGENTS.md` files.
- Never print or commit secrets. Read environment variable names and redacted
  configuration only; provider and privileged credentials stay server-side.
- The primary and authorized Supabase project is `rvmrcmxktkfjaknohopv`. Treat
  its database as production. Before applying migrations or deploying
  functions, verify target identity, current ledger, operation scope, and
  authorization. Normally, recovery safeguards are also required.
- Owner-approved exception for the AI Agent delivery goal (2026-12-30): the
  owner explicitly authorized AI Agent development, scoped database migrations,
  deployment, and controlled live verification on `rvmrcmxktkfjaknohopv`
  without a complete database backup or restore rehearsal, and directed that
  backup investigations stop. Do not treat a database backup as a blocker for
  this goal. This exception does not authorize resetting the database, deleting
  existing business data, bypassing migration history, applying unreconciled
  unrelated HR changes, weakening access control, or enabling paid providers.
  Keep every production change narrowly scoped, preserve existing policies and
  permissions, verify the ledger and live schema first, and use synthetic test
  data for live verification.
- Do not report tests, builds, remote CI, live integrations, or deployments as
  passing unless the exact run was observed. Record skips and blockers.
- When working on a Flutter screen, read the relevant feature/state/navigation,
  shared widgets, theme, and tests; retain the established design tokens and
  Arabic RTL behavior.
