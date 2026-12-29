# Seoul reference audit · 2026-12-29

> Historical source inventory. Its statements about active Seoul fallbacks,
> pending app cutover, and pre-cutover dependencies are superseded by the later
> Zurich cutover record in `docs/autonomous/RESUME.md`. Preserve this document
> for migration history and source/rollback references; use the current resume
> for runtime state.

## Scope and method

Searched the repository for the exact Seoul project reference
`webzzasosevzymftgszn`, excluding Git internals, Flutter build output, and
`.dart_tool`. Separately inspected the live Zurich database through read-only
Supabase Management API SQL and the destination inventory. No database write,
function deployment, scheduled-job activation, or app switch occurred.

## Repository classification

| Class | Findings | Disposition |
| --- | --- | --- |
| Active app runtime fallback | Customer and Admin `SupabasePublicConfig.url` defaults still resolve to Seoul if no build-time config is supplied. | Keep source untouched pending the separate final app cutover approval. The checked-in defaults must be switched together with staged Zurich public URL/key, Firebase/OAuth, and release builds. |
| Test-only runtime guard | `phase13-test-checkout` and `phase13-test-payment` plus their tests retain source-host allowlists. | These are fail-closed harnesses (`test_project_only` on Zurich), not Customer/Admin product routing. Do not deploy or broaden them as part of cutover. |
| Historical migration/schema | Older migrations, SQL tests, fixtures, reset/verification scripts, and preserved source snapshots contain the source ref as an origin, assertion, or historical endpoint. | Preserve. These records explain prior behavior and are needed for reproducibility/rollback. |
| Documentation and evidence | Migration reports, operational runbooks, and historical project notes contain the source ref. | Preserve, including the frozen source inventory and backup manifests. |
| Backup/rollback and tooling | Migration tools and `.tmp/supabase-migration` artifacts include source refs to identify the frozen source, compare projects, or guard rollback. | Preserve; do not rewrite source identity in recovery material. |

The exact application/runtime hits are the two Flutter config defaults and the
two phase-13 test harnesses. The broader repository search also found historic
SQL/docs, test fixtures, operational scripts, performance evidence, and
migration artifacts. No other Customer/Admin product source hardcodes the
Seoul project URL.

## Live Zurich database classification

Read-only inventory confirmed project `rvmrcmxktkfjaknohopv` in `eu-central-2`,
23 deployed functions, 594 migration-ledger entries, 18 Storage objects, and
14 scheduled jobs, all inactive. The detailed SQL inventory found these
remaining direct dependencies:

| Location | Seoul reference | Classification | Prepared correction |
| --- | --- | --- | --- |
| `core.app_settings` `email_function_url`, `push_function_url` | `send-email` / `send-push` URLs targeted Seoul | Active service routing | Applied and read-back verified with both URLs targeting Zurich. |
| `payments.moyasar_worker_dispatch` `reconcile`, `settlement-reconcile` | Both rows carried Seoul `project_ref`; both were enabled | Active worker dispatch configuration | Applied and read-back verified with both refs set to Zurich and disabled. Existing worker token hashes/timestamps were preserved. |
| `public.admin_ai_learning_scheduler_set_enabled(boolean,text,text)` | URL validation guard was pinned to Seoul | Dormant function guard / future job activation dependency | Applied and read-back verified with Zurich guard; jobs remain inactive. |
| `core.app_settings` `app_design_draft`, `app_design_published` | Two public image URLs point to a Seoul Storage object | Stored content reference, not a project API dependency | Zurich object metadata does not contain that object key. The screen has a local fallback. Preserve the design JSON until the object can be recovered or a scoped content correction is authorized. |
| `cron.job` | No Seoul URL in commands | Inactive scheduled work | All 14 remain inactive. No changes made. |
| Vault and Edge secrets | Five existing Zurich Vault names contain no direct project endpoint. The Admin AI scheduler's three `admin_ai_learning_*` names are absent before activation. | Provider/configuration values | The Zurich-bound scheduler function creates/updates its URL, publishable key and rotating dispatch-token Vault secrets atomically when explicitly enabled. Jobs remain inactive, so no scheduler secrets were created early. Edge secret values remain masked. |
| Auth, Storage, Realtime, public RPC/function/view definitions | No other direct Seoul URL found by the inspected catalog/config query | Zurich-local or managed config | No change made. Storage object byte parity was already verified 18/18 in the preceding checkpoint. |

The service-routing/scheduler corrections are recorded in
`supabase/migrations/20261229103000_zurich_pre_cutover_service_routing.sql`.
They passed an isolated PostgreSQL forward and rollback rehearsal, then were
applied to Zurich in a guarded transaction after owner approval of the
narrowly scoped exception. Live read-back confirmed both endpoints target
Zurich, both worker rows are disabled and Zurich-bound, the scheduler guard
contains Zurich and no Seoul reference, and all 14 jobs remain inactive. A
rollback statement is stored in the migration ledger.

## Recovery gate and next safe action

Zurich's read-only Management API backup inventory reported PITR disabled and
no managed restorable backup record. Off-device custody/read-back of the
existing detached bundle is still unverified. A fresh encrypted `pg_dump`
checkpoint was attempted with a 15-second bound over verified TLS in an
explicitly read-only transaction; it timed out before `pg_dump` emitted data.
The incomplete encryption output was removed and no plaintext backup was
written. The owner explicitly approved a narrow exception to the
`AGENTS.md` recovery gate for the two configuration migrations only, using the
exact pre-change configuration capture, verified Zurich target/ledger,
isolated forward/rollback tests, and guarded transactions. No general
production protection was weakened; unrelated backup/recovery risks remain
unverified.

The profile-view permission correction is recorded in
`supabase/migrations/20261229104000_customer_profile_view_update_acl.sql`.
Read-only catalog evidence showed the app updates `public.profiles`, whose
security-invoker view lacked authenticated UPDATE grants. The scoped migration
passed in isolation, was applied under the same owner-approved exception, and
read-back confirms the intended profile columns are writable while `branch_id`
and anonymous updates remain denied. An authenticated Flutter repository
profile update passed afterward.

## Other parity disposition

The pg_net count discrepancy is resolved as retention behavior: 78 preserved
source response rows live in the private historical archive; Zurich currently
has 10 unexpired `net._http_response` rows and an empty request queue. The live
response table has a six-hour TTL. No historical requests were replayed.

No cron job was activated. Seoul and all existing backups remain untouched.
The permanent app switch and final cutover approval remain outstanding.
