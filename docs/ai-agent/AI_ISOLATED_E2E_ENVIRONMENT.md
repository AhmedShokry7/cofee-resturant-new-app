# Isolated Admin AI E2E Environment

**State:** specification prepared; genuine GoTrue/Auth-to-Edge E2E has not run.
The authorized Supabase project `webzzasosevzymftgszn` is production and is
not an E2E target.

## Required local services

Use a clean local Supabase stack with Docker Desktop and the repository's
Supabase CLI (`.tools\supabase.exe`, currently v3.4.0): PostgreSQL 17.12,
GoTrue Auth, PostgREST, Supabase Edge Runtime, and local email capture. The
existing Windows environment has the CLI but not Docker, so it cannot start
this stack yet. `supabase start` and `supabase db reset` must target only the
local stack; verify the reported local URL/project and PostgreSQL version
before running the migration chain. A separate PostgreSQL-only clone is useful
for rollback SQL contracts, but does not issue real GoTrue JWTs or run the
Edge Function.

## Identities and fixture

Load the isolated `phase3_2_customer_admin_v1` fixture from the migrations and
read its run ID and Branch A/B IDs from the local database. Never reuse the
mock UUIDs in Deno tests as deployed fixture IDs. Use confirmed, local-only
Auth accounts named `p3-3-<run>-<role>@ai-eval.invalid`; generate fresh random
passwords locally and do not place them in source, logs, or this report.
Provision scopes only through service-role-only
`ai_eval.provision_identity(run_id, auth_user_id, role, branch_ids)`. The
synthetic user must not have an `identity.staff_members` row.

| Role | Fixture scope | Expected access |
|---|---|---|
| `branch_a_employee` | Branch A | All synthetic metric reads for A; deny B |
| `branch_b_employee` | Branch B | All synthetic metric reads for B; deny A |
| `cross_branch_employee` | A and B | Metric reads for both fixture branches |
| `read_only_employee` | Branch A | Sales and product metrics only; deny inventory, payments, coupons, loyalty, subscriptions, and pickup |
| `synthetic_customer` | Branch A | Synthetic catalog and option validation only; deny admin metrics |
| `authenticated_non_staff` | Branch A | No scoped RPC capability |

Add separate disabled and expired identity cases in the disposable database.
Use two local staff test accounts: one with only the permissions needed for
the selected capability test, and an Admin Agent operator for whom
`admin_ai_assistant_can_test_key()` returns true (`settings.write`). The
synthetic evaluation session and operator session must be different users.

## Configuration names

Values stay in local ignored environment files or the local Edge secret store.
Use generated local values and never copy production secrets.

| Component | Required names |
|---|---|
| Admin Flutter app | `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` via the local `.env.flutter.json` / `--dart-define-from-file` configuration |
| Edge runtime | `SUPABASE_URL`, `SUPABASE_ANON_KEY` (or `SUPABASE_PUBLISHABLE_KEY`), `SUPABASE_SERVICE_ROLE_KEY` |
| Synthetic evaluator | `AI_EVAL_ENABLED=true`, `AI_EVAL_RUN_ID`, `AI_EVAL_BRANCH_A_ID`, `AI_EVAL_BRANCH_B_ID` |
| Live synthetic model scoring only | `AI_FREE_ONLY=true`, one server-side provider key for an explicitly approved free route, and the provider's existing data-use acknowledgment. For OpenRouter: `OPENROUTER_FREE_DATA_USE_ACKNOWLEDGED=true`. For Gemini: `GEMINI_FREE_TIER_CONFIRMED=true` and `GEMINI_FREE_DATA_USE_ACKNOWLEDGED=true`. |

Keep `AI_EVAL_ENABLED=false` outside this isolated environment. Provider keys
remain server-side. Do not enable a provider until its effective model, data
terms, free eligibility, and usable account cost/rate controls are checked.
The current route's spend estimate is not a hard billing ceiling. If those
checks are unavailable, run only SQL, Auth, Edge adapter, and UI contract
scenarios that do not send a provider request.

## E2E acceptance sequence

1. Start the clean local stack; confirm its URL, project identity, PostgreSQL
   version, migration ledger, and empty test-identity state.
2. Apply local migrations and run `ai_eval_fixture_isolation_test.sql`,
   `ai_eval_scoped_rpc_isolation_test.sql`, and the Admin conversation task-run
   contract. Preserve the rollback boundaries and confirm no ordinary business
   rows changed.
3. Create the six confirmed synthetic Auth users, provision only the scopes
   above, sign in through local GoTrue, and call each scoped RPC with the
   resulting real JWT. Assert positive results, cross-branch and capability
   denials, disabled/expired denial, direct table denial, and cleanup.
4. Start the Edge Function against this local stack. From the Admin UI, use a
   local authorized operator plus a distinct synthetic JWT. Verify that the
   operator JWT authorizes entry, the synthetic JWT reaches only the scoped
   evaluation adapter, no business registry/fallback is reachable, and the
   conversation/task trace reads back from the same local database.
5. Run provider-backed model scoring only after the free-route and data-use
   gate is evidenced. Record provider/model, request count, bounded outcome,
   and measured cost without recording keys or raw private prompts.
6. Delete synthetic Auth users and scope rows; verify zero matching Auth users,
   identity rows, business rows, and test-only branch/catalog artifacts.

## Current blockers and owner actions

- Install/start Docker Desktop (or provide a disposable non-production
  Supabase project with verified cleanup and restore safeguards) so Auth,
  PostgREST, Edge Runtime, and database can be tested together.
- Bootstrap local Auth test users and the narrowly permitted Admin operator in
  that disposable environment. Do not send passwords or tokens in chat.
- For live provider scoring, choose and authorize one specific provider/model
  and its data-use terms, then configure only its server-side key and guard
  flags in the isolated Edge environment.
- For hosted staging verification, provide an isolated project and its
  project-scoped Auth Admin capability. Do not use production for account
  provisioning, migrations, Edge deployment, or end-to-end mutation tests.

The already observed local PostgreSQL scope test uses simulated request claims.
It verifies the SQL authorization contract, not GoTrue issuance, a real
service-role provision-and-login flow, provider behavior, or Flutter-to-Edge-
to-Postgres operation.
