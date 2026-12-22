# Phase 3.3 — Security and Evaluation Closure Report

**Status: BLOCKED — Phase 3.3 is not ready for acceptance**  
**Supabase project:** `webzzasosevzymftgszn` (`cofee-resturant-new-app`)  
**Recorded:** 2026-12-20 UTC

The Phase 3.2 fixture defects were repaired in a new migration and the rollback-only SQL contract test now passes against the authorized project. Local Customer AI and Admin AI regressions pass. The complete authenticated end-to-end evaluation is still blocked: no project-scoped Auth Admin capability or genuine synthetic Auth sessions were available, and the hosted provider route and cost controls could not be verified. No Edge Function was deployed and no provider request was sent.

## Requirement status

| Requirement | Status | Evidence and limit |
| --- | --- | --- |
| Exact project and deployment state | PASS | Confirmed project `webzzasosevzymftgszn`; `ai-assistant` remains deployed at the previously recorded version 62. No function deployment occurred. |
| Phase 3.2 fixture audit and repair | PASS | Applied new migration `20261220172125_ai_eval_fixture_integrity`; the existing applied migration was not edited. SQL test independently checks totals, prices, options, inventory, subscriptions, references, availability and isolation. |
| Dedicated evaluation scopes and scoped RPCs | PASS (static and negative checks) | Applied `20261220175012_ai_eval_identity_scopes`. It adds service-role-only provisioning/cleanup, RLS-protected identity/scope tables and scoped read-only RPCs. SQL tests verify grants, RLS, no-JWT denial and removal of write/management-permission requirements. |
| Synthetic Auth identities and real sessions | BLOCKED | Management API credential returned HTTP 401 for the authorized project. No user was created, no JWT was fabricated and no employee account was reused. |
| Scope and permission attack tests with real identities | NOT VERIFIED | Positive branch A/B/cross-branch, restricted employee, customer, non-staff and expired/disabled-run tests need genuine sessions. Anonymous and unauthenticated RPC denial are covered by SQL tests. |
| Explicit Customer/Admin server evaluation mode | NOT VERIFIED | Scoped SQL RPCs now enforce evaluation identities, but the current fixed synthetic diagnostic path and regular Admin Agent are not wired to these RPCs. No unverified Edge changes were deployed. |
| Customer AI against Phase 3.2 facts | NOT VERIFIED | 235 existing Customer AI Flutter tests passed. No live or authenticated model answer was generated using the isolated SQL fixture. |
| Admin AI against Phase 3.2 facts | NOT VERIFIED | 102 Admin AI Flutter tests passed and 207 Edge tests passed. No authenticated tool call was made against the SQL fixture. |
| Hosted provider and actual request cost | BLOCKED | Effective hosted secrets/config were not inspected; no live provider request was made. The configured route, model, acknowledgement and effective rate/cost controls are unverified. |
| Full repeatable E2E runner (JSON/Markdown, Auth, RPC comparison and both assistants) | BLOCKED | Existing Deno evaluation fixtures and the optional Admin first-turn live harness cover deterministic/mock and tool-selection paths. The unified authenticated runner and factual-response reports require the unblocked synthetic Auth sessions and server evaluation wiring. |
| Deterministic tests in GitHub Actions | PASS (local evidence) | Existing Deno CI includes mock-provider evaluation tests. Workflow now also has targeted Customer/Admin Flutter test and analysis jobs. GitHub Actions itself was not dispatched or observed in this turn. |
| Full repository regression | FAIL | Full root Customer tests ended with 1,891 passed, 27 failed and 44 skipped; full Admin tests ended with 1,821 passed, 9 failed and 5 skipped. Full root `flutter analyze` exited nonzero with 91 findings. The targeted AI suites and targeted Customer analysis passed. |
| Customer and Admin web builds | PASS | Both `flutter build web --no-pub` commands completed successfully. |
| Cleanup and production-data isolation | PASS | Rollback-only SQL test reverted its test mutations. Follow-up query showed one ready fixture run, two synthetic branches, 70 records, zero matching business orders and zero `TEST-P3-%` catalog products. No Auth users were provisioned. |

## Fixture repair

The applied Phase 3.2 builder had inconsistent item lines, order snapshots, capture amounts, subscription usage balances, and incomplete price/option evidence. Migration `20261220172125_ai_eval_fixture_integrity` wraps the existing builder, repairs the fixed synthetic run, records option choices and inventory opening balances, and adds missing item lines. Migration `20261220175012_ai_eval_identity_scopes` adds a separate authorization plane and replaces the authenticated evaluation access paths with scope-checked read-only RPCs. Neither migration writes fixture rows into the ordinary order or catalog tables.

The test independently asserts:

- 70 records, including 9 orders and 14 item lines; repeated create, reset and recreate remain deterministic.
- For each completed order, item lines equal subtotal; `total = subtotal - discount + tax`; successful captured payments equal completed order totals; refunds do not exceed captures; coupon redemption equals the order discount.
- Every order timestamp falls inside its declared reporting period.
- Every item unit price equals its branch price plus selected modifier deltas. Required size selection and optional milk cardinality are checked. No item references a branch-unavailable product.
- Tracked stock reconciles to explicit opening quantity plus movements. Untracked stock stays unknown. Subscription `used` equals its usage rows.
- Ingredient and allergen information remains explicitly unknown. Branch and record references remain within the synthetic fixture.
- The ordinary `orders.orders` and `catalog.products` tables contain no fixture rows.

Independent SQL ground truth observed after repair:

| Branch | Period | Completed orders | Sales | Average order |
| --- | --- | ---: | ---: | ---: |
| A | Previous | 2 | SAR 70 | SAR 35.00 |
| A | Current | 2 | SAR 61 | SAR 30.50 |
| B | Previous | 2 | SAR 67 | SAR 33.50 |
| B | Current | 2 | SAR 80 | SAR 40.00 |

Product line sales across the fixture are espresso SAR 89 (7 units), latte SAR 176 (9 units), and croissant SAR 18 (2 units). Branch A has a SAR 5 refund and SAR 5 coupon redemption; the current order total reflects the discount. Branch A espresso reconciles as opening 0 + 20 received - 8 sold = 12 on hand. The untracked Branch B espresso stock remains null.

The rollback-only SQL test passed after the final scope checks were added. It invokes fixture create twice, checks the contract, resets and recreates the run, and rolls back. It also checks RLS on run and identity tables, denies direct table access, denies anonymous and unauthenticated scoped RPC calls, verifies service-role-only provisioning, and asserts metrics no longer ask for `subscriptions.manage` or `settings.write`. The post-test read confirmed the stored fixture remained at 70 rows. No identity or scope rows were provisioned.

## Test results

| Command or check | Result | Actual result |
| --- | --- | --- |
| `deno test --config supabase/functions/deno.json --allow-env` with all AI Edge and Admin request test files | PASS | 216 passed, 0 failed. No network permission was granted. |
| Workflow `deno check` file list | PASS | All listed Edge sources and tests type-checked. |
| `supabase/tests/ai_eval_fixture_isolation_test.sql` on the target project | PASS | Transaction completed and rolled back; all assertions passed. |
| `flutter test test/assistant*_test.dart` | PASS | 235 passed. |
| Targeted Customer AI `flutter analyze` | PASS | No issues found in `lib/features/assistant` and the 28 assistant test files. |
| Targeted Admin AI Flutter tests | PASS | 102 passed across Admin assistant, AI knowledge and launcher tests. |
| Admin app `flutter analyze` | PASS | No issues found. |
| Full root `flutter test test` | FAIL | 1,891 passed, 27 failed, 44 skipped. Failures include login/navigation, session-marker and category-cache tests; Flutter also reported snapshot comparison failures. No unrelated repair was attempted. |
| Full Admin `flutter test test` | FAIL | 1,821 passed, 9 failed, 5 skipped. The final summary includes 4 `admin_shell_test.dart` failures and 5 additional failures. The targeted Admin AI tests passed; no unrelated UI repair was attempted. |
| Full root `flutter analyze` | FAIL | Exit code 1 with 91 analyzer findings. The targeted Customer AI analysis passed. |
| Customer web build | PASS | `flutter build web --no-pub`. |
| Admin web build | PASS | `flutter build web --no-pub`. |
| GitHub Actions | NOT VERIFIED | Workflow source was updated locally; no remote Actions run was started or inspected. |
| Live Customer/Admin AI and provider scoring | BLOCKED | No synthetic Auth sessions and no verified provider/cost gate. |

## Security and provider limits

`ai_eval.records`, `ai_eval.identities` and `ai_eval.identity_scopes` have RLS enabled and direct authenticated table selection remains denied. The old public evaluation RPCs were revoked from authenticated callers; new `*_scoped` RPCs require the matching `auth.uid()` identity, active unexpired run, scoped branch and read-only capability. The service-role-only provisioning routine accepts only a confirmed account in `@ai-eval.invalid` that is not present in `identity.staff_members`. It creates no production role or business permissions. Those static and no-session checks do not prove positive or negative branch authorization for genuine synthetic users.

The local Management API credential returned HTTP 401 against `webzzasosevzymftgszn`. A locally available privileged-looking key was identified as belonging to another project and was not used. No synthetic identities or sessions exist in the target project. The required external capability is a valid project-scoped Auth Admin credential for this exact project, or a valid Management API token authorized to retrieve/use its project-scoped Auth Admin key. This is needed to create and clean up confirmed `@ai-eval.invalid` accounts.

No hosted provider request was made. Local environment files lacked an acknowledged provider route and the documented evaluation rate inputs; hosted secrets were not read. The existing live harness labels its budget as an estimate, not a hard cap. OpenRouter’s published free-model prices and plan limits do not prove this project’s active route or guarantee a spend ceiling; see [free models](https://openrouter.ai/collections/free-models), [pricing](https://openrouter.ai/pricing), and [API key limits](https://learn.openrouter.ai/courses/first-request/create-an-api-key).

## Remaining acceptance work

1. Provision and verify genuine synthetic sessions for Branch A, Branch B, cross-branch, read-only employee, synthetic customer and authenticated non-staff identities in an isolated local or staging Supabase environment; verify cleanup. Do not use the production database for account provisioning.
2. Exercise branch, capability, expiry and no-fallback behavior against real scoped RPCs in that isolated environment, then verify the deployed Admin Agent only after a separately approved non-production target is established.
3. Verify the effective hosted provider/model and approved data-use and cost controls without exposing keys. Keep live tests disabled until that evidence exists; use deterministic mocked providers for regression.
4. Resolve or separately disposition the 27 full Customer test failures and 91 root analyzer findings; rerun the full suites and inspect the new GitHub Actions run.

**Acceptance decision:** do not accept Phase 3.3 or start live model evaluation yet. No approval or deployment is requested by this report.

## 2026-12-21 follow-up — route integration review

The Admin diagnostics workspace sends `syntheticDiagnostic: true` to
`admin-ai-agent`. Its wrapper forces `assistantMode: "admin_agent"`; the shared
handler then requires both an authenticated active staff operator and the
diagnostic test permission. In synthetic mode the handler sets its caller
Supabase client to `null` and selects `executeSyntheticDiagnosticTool` with an
in-memory registry. It does not call any `admin_assistant_eval_*_scoped` RPC.

The evaluation RPC design requires the data caller to be a confirmed,
short-lived `@ai-eval.invalid` Auth user that is not a business staff member.
Therefore the staff JWT cannot safely be passed to the scoped RPCs. The
independent implementation requirement is a separately gated evaluation path
that preserves the staff operator check while obtaining a genuine synthetic
Auth session for only the scoped RPC adapter. It must fail closed on missing,
expired, disabled, wrong-branch or wrong-capability scope and never fall back to
business RPCs.

Current local baseline: the workflow's exact Deno Edge unit-test command passed
207 tests, and its exact Deno type-check command completed with exit code 0.
These mock/unit results do not prove an Auth-to-Edge-to-RPC session. No real
provider, hosted Auth provisioning, live database query, deployment or
production mutation was performed in this follow-up.

## 2026-12-21 follow-up — isolated evaluation route implemented

The local Admin Agent now has a separate `syntheticEvaluation` mode. It still
requires the authenticated Admin operator and the existing diagnostic/test
permission. A second JWT arrives only in `x-ai-evaluation-authorization`; the
handler validates that it resolves to a different Auth user, then supplies
that token to a Supabase client dedicated to the evaluation RPC adapter. The
operator token remains the authority for entering the diagnostic workspace.

The evaluation registry contains exactly three read-only capabilities:

- `read_synthetic_evaluation_metrics` →
  `admin_assistant_eval_metrics_scoped`
- `read_synthetic_evaluation_catalog` →
  `admin_assistant_eval_customer_catalog_scoped`
- `validate_synthetic_evaluation_options` →
  `admin_assistant_eval_validate_options_scoped`

The run ID and Branch A/B UUIDs are server configuration. The model can select
only A or B; it cannot supply arbitrary IDs, a run ID, an RPC name, or a
business capability. The prompt and context are server-controlled. The
evaluation path has no business-registry fallback. Branch and capability
authorization is still enforced by the SQL RPCs against the synthetic user's
`auth.uid()`.

The Admin diagnostics workspace now has an explicit isolated database mode.
It accepts an obscured, temporary synthetic-session JWT, sends it in the
dedicated header, clears the input after the request, and does not include it
in saved conversation messages. The endpoint's CORS allowlist includes that
header.

### Verification

| Check | Result | Evidence and limit |
| --- | --- | --- |
| Admin Agent + request-boundary Deno tests | PASS | 214 passed, 0 failed. Includes fail-closed config/auth tests, same-user rejection, exact scoped RPC mapping, isolated JWT forwarding, no business tool registry, and CORS header coverage. No network permission was granted. |
| Deno Edge source/test type check | PASS | The workflow's listed files type-checked with the project config. |
| Admin diagnostics workspace Flutter test | PASS | 2 tests passed, including the obscured one-shot token field and the no-access state. |
| Targeted Admin Flutter analysis | PASS | No issues in the repository, workspace, or workspace test files. |
| Handler-to-RPC adapter exercise | PASS (mocked) | A fixed synthetic model reply reached a stubbed PostgREST endpoint; the captured RPC name/arguments used Branch A and its Authorization header contained only the synthetic JWT. Auth resolution and database were stubbed. |
| Real Auth provisioning, SQL RPC calls, branch denial, expiry and cleanup | BLOCKED | No project-scoped Auth Admin capability or real synthetic JWT was available for the Edge workflow. A separate local PostgreSQL 17.12 SQL contract now calls the scoped RPCs under simulated request claims; that verifies SQL scope behavior but not GoTrue, Auth provisioning, or hosted RPC calls. |
| Live provider or UI-to-database evaluation | BLOCKED | Provider/model and hard cost controls remain unverified. The local test used a mocked model and mocked database transport. |
| Database migration or Edge deployment | NOT RUN | No database or hosted Edge operation was performed. |

The test suite uses Deno's frozen project configuration and completed with the
same selected file set as `.github/workflows/deno-ai-edge.yml`. The Admin
Flutter verification was limited to the changed diagnostics workspace; no
full app regression result is claimed.

### Local configuration names

The Edge function must be configured with `AI_EVAL_ENABLED=true`,
`AI_EVAL_RUN_ID`, `AI_EVAL_BRANCH_A_ID`, and `AI_EVAL_BRANCH_B_ID`. The usual
function configuration also needs `SUPABASE_URL`, `SUPABASE_ANON_KEY` (or
`SUPABASE_PUBLISHABLE_KEY`), and `SUPABASE_SERVICE_ROLE_KEY` for the existing
quota service. A verified zero-cost route still requires `AI_FREE_ONLY=true`
and that provider's explicit synthetic-data acknowledgment; for the current
OpenRouter route this is `OPENROUTER_FREE_DATA_USE_ACKNOWLEDGED=true` plus a
verified provider/model configuration. No credential values are included here.

Before any real route exercise, an operator needs the existing active Admin
session with the test permission, and a separately confirmed,
unexpired `@ai-eval.invalid` Auth session provisioned by the service-role-only
`ai_eval.provision_identity` path. The second session must remain absent from
`identity.staff_members`. The UI field does not create the user; without the
project-scoped Auth Admin capability, test accounts still cannot be provisioned
and the persisted auth/branch isolation acceptance tests cannot run.

**Acceptance remains blocked.** The code path is now present and locally
tested at the adapter boundary. Local SQL scope tests now verify cross-branch
denial, capability separation, disabled/expired identity denial, and cleanup
under simulated request claims. Real Auth-to-Edge-to-Postgres results,
provider behavior, and conversation readback from a real evaluation remain
outstanding.

The workspace identifies `webzzasosevzymftgszn` as production. After the user
asked to execute directly, only read-only project metadata, migration ledger,
function versions and two aggregate test-identity counts were queried. The
project reports `ACTIVE_HEALTHY`; the ledger contains the three Phase 3.2/3.3
AI evaluation migrations; the project has no development branches; and the
remote `admin-ai-agent` / `ai-assistant` versions remain 40 / 62. The queried
counts were zero active evaluation identities and zero confirmed
`p3-3-*@ai-eval.invalid` Auth users. No evaluation RPC, migration, account
provisioning, provider request, or deployment was performed.

Read-only reconciliation corrected an earlier migration-status statement:
the hosted ledger includes the base conversation, task-trace, and task-run
migration versions `20261202090552`, `20261202090637`, and `20261202090718`
under different migration names, along with the later 2026-12-02 AI assistant
migrations. Catalog inspection confirms both conversation tables and four
staff RPCs exist; RLS is enabled, anonymous execution is denied, and direct
`SELECT` is denied to `anon` and `authenticated`. The live
`admin_ai_conversation_save` definition retains a bounded task state, iteration
count, and operation outcomes. It does not retain the additional planning
source, retry-delay, and recovery-reason fields sent by the current Flutter
client. Those fields are the purpose of the new local forward migration below.
Authenticated UI readback and task isolation with genuine test users remain
unverified.

The available Supabase connector did not expose backup or recovery status, and
there is no project-scoped Auth Admin operation available in this session.
Supabase CLI v3.4.0 is available under `.tools`; Docker is unavailable locally.
With production recovery unverified and no genuine test identity, the direct
project cannot safely be used as the E2E test target.

## 2026-12-21 follow-up — conversation task trace persistence and workspace

An initial ad hoc local replay omitted the existing
`20261202090637_admin_ai_task_trace.sql` migration and failed task capture with
`task trace not found`. That failure came from an incomplete replay sequence;
the deployed function and complete local migration chain already preserve
bounded task state, iterations, and operation outcomes. Reviewing the full
chain exposed a narrower gap: supplemental planning, retry, and recovery
metadata from the current client were stripped before conversation restore.

Forward migration `20261222000000_admin_ai_preserve_task_traces.sql` replaces
the save RPC to retain only bounded task state, iteration count, at most eight
well-formed operation outcomes, three allowlisted planning sources, a bounded
retry delay, and an allowlisted recovery reason. Unknown task fields and
unknown per-operation fields are discarded. Existing authenticated-staff and
owner scoping is retained, anonymous execution is revoked, and direct client
table grants remain absent. The UI now exposes a bilingual task inspector for
state, planning, retry/recovery metadata, outcomes, results, and trace
provenance. Overlapping conversation restore requests are coalesced and the
workspace shows loading state.

| Check | Result | Evidence and limit |
| --- | --- | --- |
| Full local conversation migration chain and task contract | PASS (isolated local) | Applied `20261202090552`, `20261202090637`, `20261202120003`, and the new `20261222000000` migration inside an outer transaction on loopback PostgreSQL 17.12; `admin_ai_conversation_task_runs_test.sql` passed privilege, direct-table denial, safe metadata, task capture/list, stale ordinal, replay, and cross-staff checks. The outer transaction rolled back. |
| Admin assistant workspace | PASS (local) | `flutter test test/admin_assistant_panel_test.dart --no-pub`: 34 passed, 0 failed. Includes saved-history retry/coalescing and task-inspector assertions. |
| Targeted Admin analyzer | PASS (local) | `flutter analyze --no-pub` on the Cubit, panel, and test file: no issues (52.6 seconds). |
| Persistent execution truth and approval recovery | OPEN | Stored task IDs still identify client-reported traces. They do not prove business operations ran. Pending approvals are deliberately not restored as executable; users must request a fresh preview. Durable server execution state and approval recovery need a separate signed server lifecycle. |
| Hosted conversation persistence | PARTIAL / live UI readback blocked | Base schema/RPC versions are present and catalog ACL/RLS checks pass. No authenticated test identity is available for UI-to-Postgres readback, and the supplemental `20261222000000` metadata migration was not applied because production recovery remains unverified. |

The synthetic database-evaluation route and this conversation fix remain local
code/schema evidence. Neither establishes live provider behavior, hosted Auth
isolation, or UI-to-hosted-database acceptance.

## 2026-12-21 follow-up — local scoped SQL contract

Added `supabase/tests/ai_eval_scoped_rpc_isolation_test.sql`. Against the
isolated loopback PostgreSQL 17.12 clone, a rollback-contained runner applied
the three evaluation migrations, inserted only test-only core branch fixtures
because the clone lacked branch codes 1/2, and ran the SQL contract. The test
used PostgreSQL request-claim settings to exercise the real scoped RPC bodies;
it did not create GoTrue users or signed JWTs.

| Scenario | Result | Limit |
|---|---|---|
| Branch A/B metric ground truth and cross-branch denial | PASS | Simulated claims; not a genuine Auth session |
| Read-only employee capability boundary | PASS | Sales/product allowed; inventory denied |
| Synthetic customer catalog access and admin metric denial | PASS | Simulated claims |
| Disabled and expired synthetic identity denial | PASS | Simulated claims |
| Fixture identity cleanup and outer transaction rollback | PASS | Follow-up query found no synthetic identity or test-only branch rows |
| GoTrue, signed JWT, Edge-to-Postgres, hosted test | NOT RUN | Docker and project-scoped Auth Admin capability are unavailable |

The local test transaction cleans all synthetic evaluation identities and
scopes. The loopback clone retains two explicit TEST ONLY `core.branches` rows
and the fixture installed by the migrations, so the repeatable test can resolve
its required branch codes 1/2. These rows are not in the hosted project. The
exact local setup and ownership actions required for real E2E are in
[`AI_ISOLATED_E2E_ENVIRONMENT.md`](AI_ISOLATED_E2E_ENVIRONMENT.md).

## 2026-12-21 follow-up — aggregate workforce read

The local Admin Agent registry now includes `get_hr_workforce_summary`. It
calls the existing `admin_hr_dashboard` RPC with no model-selected branch
argument and requires `hr.employee.read`. The normalizer rejects a missing or
permission-redacted headcount and returns only total, active, probation,
on-leave, and terminated counts. Attendance, finance, payroll, employee IDs,
and the RPC's self-service section do not reach the model or result card.

This is a read-only aggregate capability; it does not expose employee search,
employee-case/document details, payroll, compensation, permissions, or HR
mutation tools. The workflow Deno suite/type check, focused bilingual Admin
tests/analyzer, and local SQL permission contract passed. No hosted execution
or real authenticated UI call was performed.

## 2026-12-22 follow-up — authoritative write lifecycle and recovery

Migration `20261222020000_admin_ai_authoritative_action_tasks.sql` extends the
existing task/receipt tables rather than creating a second business-operation
ledger. It records a server-validated pending task for each reviewed
confirmation-gated write preview. The create RPC checks the authenticated
staff owner, saved conversation, active Auth session, current permission,
branch scope, preview ownership, consumption and expiry; replay returns the
same task ID. Existing receipt capture remains the only completion evidence:
an insert trigger completes a task only after the server verifies the consumed
preview and persisted business row.

The migration adds owner-scoped list and cancellation RPCs, marks stale
unconsumed previews expired, and recovers a consumed preview by re-running only
the read/verification and receipt-capture path. Order recovery uses the stored
token digest to verify the consumed action, saved order state and matching
order event; the raw approval token is not stored or reconstructed. Flutter
loads these server lifecycle rows separately from client-reported traces and
offers cancel only for unconsumed previews or retry-verification for consumed
actions. The Edge Agent and the existing local catalog/category/coupon
confirmation route both create the server checkpoint before approval.

| Check | Result | Evidence and limit |
|---|---|---|
| Authoritative task begin, replay and receipt completion | PASS (local) | `admin_ai_execution_receipt_test.sql` on loopback PostgreSQL 17.12 proves idempotent begin, no receipt before consumption, receipt-only recovery after banner execution, task completion, and receipt linkage. |
| Safe cancellation and cross-staff denial | PASS (local) | Same rollback-only receipt test confirms a cancelled task cannot execute its preview and another staff identity cannot list it. |
| Order recovery | PASS (local) | `admin_assistant_order_action_test.sql` starts a task, rejects a different Auth session, executes once, recovers a verified order receipt without replaying the action, and checks the original single event/audit and receipt replay. |
| Conversation trace and evaluation scope regressions | PASS (local) | `admin_ai_conversation_task_runs_test.sql` and `ai_eval_scoped_rpc_isolation_test.sql` pass against loopback PostgreSQL 17.12. The latter uses simulated PostgreSQL claims, not GoTrue. The local clone now retains two explicit TEST ONLY branch rows and the synthetic fixture installed by the evaluation migrations for repeatable runs. |
| Admin AI Flutter implementation | PASS (local focused) | `flutter test test/admin_assistant_panel_test.dart test/admin_assistant_catalog_action_router_test.dart`: 47 passed, 0 failed. Covers separate server task state, client trace labeling, cancellation, consumed-action recovery, and source-operation mapping. |
| Hosted migration, GoTrue, Edge-to-database UI and provider | NOT RUN | The migration remains unapplied. Genuine Auth accounts, live UI-to-database integration, provider/model routing and hard cost evidence remain unavailable; production was not used. |

This implementation establishes durable checkpoints for confirmation-gated
business writes. It does not persist and resume every read-only multi-step
planning run across Edge invocations. Client-reported tool traces remain
diagnostic history only and do not establish server execution.

## 2026-12-21 follow-up — server-authoritative plan and step checkpoints

Migration `20261222030000_admin_ai_agent_task_checkpoints.sql` adds a distinct
server-owned task-run/step ledger because the existing conversation task-run
table is explicitly provenance-labeled as client-reported. Only the Edge
service role can create plans or change step state. The start RPC binds the
run to an active staff member, owned conversation, saved latest user message
hash and message ordinal. It stores tool names, dependency keys and risk
class, but no model arguments or business result payloads. Each successful
server tool result is represented by a hash. Step failure codes are bounded.

The Edge checkpoints a plan before execution and a step before invoking its
registered tool. SQL prevents a dependent step from starting before all
prerequisites are complete, permits retry only for failed read-only steps,
keeps completed results immutable, and prevents replay of a started write
preview. The existing write action task ID is linked to its plan step. A
database receipt trigger completes that step only when the original
receipt-capture path has verified the consumed preview and persisted business
row. Client conversation traces continue to be displayed as assistant-reported
progress with an explicit statement that they do not prove saved work.

The Admin Assistant workspace shows server plan/step checkpoints in their own
section. The AI Control Center reports server task counts separately from
client-reported conversation trace counts and labels the exact source.

| Check | Result | Evidence and limit |
|---|---|---|
| Full Deno workflow tests | PASS (local) | Exact `.github/workflows/deno-ai-edge.yml` command: 216 passed, 0 failed. |
| Full Deno workflow type check | PASS (local) | Exact listed Edge source/test files type-checked successfully. |
| Flutter workspace, router and Control Center | PASS (local focused) | `flutter test --no-pub test/admin_assistant_panel_test.dart test/admin_assistant_catalog_action_router_test.dart test/ai_knowledge_page_test.dart`: 58 passed, 0 failed. |
| Plan/step SQL contract | PASS (loopback PostgreSQL 17.12) | `admin_ai_agent_task_checkpoint_test.sql` verifies service-role-only writes, message binding, idempotent creation, dependency ordering, safe read retry, immutable completed result hashes, payload minimization, staff isolation, and scoped aggregate counts. |
| Write receipt linkage | PASS (loopback PostgreSQL 17.12) | `admin_ai_agent_task_receipt_link_test.sql` executes one banner action inside a rollback transaction and confirms only receipt capture marks its linked plan step completed. Existing order/receipt and conversation/evaluation SQL contracts also pass. |
| Hosted Auth, database migration and provider | NOT RUN | Migration remains local. No production DDL or provider request occurred. Genuine GoTrue Auth, actual Flutter-to-Edge-to-Supabase execution, cross-invocation task recovery/cancellation, hosted provider route/cost, and verified production recovery remain unverified. |

This adds durable evidence for tool steps performed by the authenticated Edge
agent during an invocation. It does not yet resume a partially executed plan
after an Edge invocation is lost: model arguments and business results are not
persisted, and no server-side queue/worker or resume API is wired. A client
trace remains diagnostic and never substitutes for these server checkpoints
or a verified business receipt.

## 2026-12-21 follow-up — owner-scoped run cancellation

Migration `20261222060000_admin_ai_agent_task_run_cancellation.sql` adds an
authenticated owner-scoped cancellation RPC for server agent runs. It checks
the caller owns the run, refuses cancellation while a tool call has a recent
checkpoint, and refuses after a linked write preview has been consumed because
that action must use receipt recovery. It cancels unconsumed linked previews
through the existing action lifecycle, closes remaining planned/failed work,
and can close a stale step older than five minutes (beyond the Edge Agent's
bounded call window). Staff ID, cancellation time and a bounded reason are
recorded on the run.

The Admin Assistant workspace exposes cancellation for running or
confirmation-waiting plans. The AI Control Center now includes server-cancelled
run counts separately from client trace metrics. Cancellation is not presented
as interruption of a recent in-flight call: the server returns an explicit
active-step reason and the UI reports that cancellation did not happen.

| Check | Result | Evidence and limit |
|---|---|---|
| Active step refusal, stale step closure and repeat cancellation | PASS (loopback PostgreSQL 17.12) | `admin_ai_agent_task_checkpoint_test.sql` verifies recent running work remains running, a six-minute stale read step can be closed, the row records owner/time/reason, and repeat cancellation is idempotent. |
| Owner and function permissions | PASS (loopback PostgreSQL 17.12) | Authenticated user can invoke cancellation; `service_role` cannot; a second staff user cannot read or cancel the owner's run; direct table access remains denied. |
| Existing verified write receipt path | PASS (loopback PostgreSQL 17.12) | `admin_ai_agent_task_receipt_link_test.sql` still passes after applying the cancellation migration; the linked write step completes only after its saved database receipt. |
| Admin Assistant workspace and AI Control Center | PASS (local focused) | The focused panel/router/control-center Flutter suite passes 59 tests, including server-run cancellation and cancelled-run metrics. Targeted analysis is recorded in the autonomous verification matrix. |
| Hosted Auth, migration and UI-to-database operation | NOT RUN | No hosted migration or provider request occurred. Genuine staff Auth, Edge-to-Supabase UI execution and verified recovery remain unavailable. |

At that stage, owner-scoped cancellation was complete, but cross-invocation
resume had not yet been added. The following section supersedes that specific
limitation; worker/queue processing, genuine Auth E2E and provider route/cost
verification remain open.

## 2026-12-21 follow-up — read-only plan resume

Migration `20261222070000_admin_ai_agent_read_plan_resume.sql` wires an
explicit Workspace resume action for fully checkpointed read-only plans. The
Edge first asks the service-only resume-preparation RPC to verify the active
staff owner, conversation, original saved user-message ordinal/hash, run state,
absence of write-preview steps, and absence of a recent active call. It then
replays only the already checkpointed tool/dependency metadata. The resumed
model cannot add a new tool or change the saved dependencies. SQL stores no
arguments or business result payloads.

The Agent reruns completed reads through their existing permission-checked
handlers so dependencies and current business context are rebuilt. Step
attempt history stores only bounded states, outcome codes and result hashes.
An old completed read may be retried; a write-preview step cannot enter this
resume route. The original user turn is rechecked in the saved conversation on
both preparation and resumed plan checkpoint.

| Check | Result | Evidence and limit |
|---|---|---|
| Resumed task provenance and replayed read dependencies | PASS (loopback PostgreSQL 17.12) | `admin_ai_agent_task_checkpoint_test.sql` resumes a failed two-read plan under the same run ID, reruns the completed prerequisite, completes the failed dependent read, and verifies both attempt counts and old/new result hashes. |
| Resume isolation and permissions | PASS (loopback PostgreSQL 17.12) | Authenticated clients cannot execute service-only prepare/plan RPCs or read attempt tables; a different staff user cannot access the original run. The Edge handler rejects a resume whose user-message hash does not match before making any provider call. |
| Edge workflow and type check | PASS (local) | Exact workflow suite: 218 passed, 0 failed; exact listed 19-file Deno type check passed. |
| Workspace and Control Center | PASS (local test-file set) | All 112 discovered Admin assistant and AI knowledge Flutter tests pass, covering saved-plan resume, run cancellation, report exports/charts, and Control Center diagnostics. Focused analysis reports no issues; details are recorded in `docs/autonomous/VERIFICATION_MATRIX.md`. |
| Hosted resume, genuine Auth and model re-planning | NOT RUN | The migration is local only. No provider request, hosted Supabase operation or genuine GoTrue session was used; the saved model plan must be reproduced exactly for resume to continue. |

Explicit user-triggered resume now supports interrupted pre-checkpointed read
plans across Edge invocations. Automatic background job/queue execution is
still absent. Write previews use explicit confirmation and database-receipt
recovery, and hosted UI-to-database and provider verification remain blocked.

## 2026-12-21 follow-up — lease fencing and confirmation race

Two local migrations now protect request-bound Agent runs with server leases
and serialize confirmation against task cancellation. The Agent obtains a
90-second lease, heartbeats every 25 seconds, stores only a token hash and
passes the monotonic generation to every plan/step checkpoint. Recovery claims
are bounded to five, and read-step starts to three. A recovered or cancelled
run rejects late worker checkpoints. Read-only resume remains explicit; no
automatic background worker or scheduler was added.

The local two-session test reproduced a real failure in which a confirmation
could consume a banner preview while a concurrent cancellation saw its
pre-confirmation statement snapshot and marked the action task cancelled. The
new cancellation RPC first locks and rereads the authoritative preview row.
It cancels only when that row is present and unconsumed; a consumed or missing
row requires receipt recovery and fails closed. Both winner orders now pass.

| Check | Result | Evidence and limit |
|---|---|---|
| Lease claim contention | PASS (local PostgreSQL 17.12, two sessions) | A second worker waits for the first transaction and then receives the active-lease refusal; current owner is unchanged. |
| Confirmation-first race | PASS (local PostgreSQL 17.12, two sessions) | Banner write persists, concurrent cancellation is rejected, and subsequent receipt capture marks the server action task completed. |
| Cancellation-first race | PASS (local PostgreSQL 17.12, two sessions) | Task cancellation removes the unconsumed preview; the blocked late banner confirmation fails and the banner remains unchanged. |
| Lease/recovery rollback contract | PASS (local PostgreSQL 17.12) | `admin_ai_agent_task_checkpoint_test.sql` checks active-lease refusal, generation advance, superseded heartbeat/step refusal, five-total-claim bound including initial acquisition, three-start retry bound and rejection of a late checkpoint after cancellation. |
| Receipt regression | PASS (local PostgreSQL 17.12) | `admin_ai_execution_receipt_test.sql` now verifies a consumed write cannot be falsely cancelled before receipt recovery. |
| Deno and Admin AI regression | PASS (local) | Exact workflow Deno suite: 218 passed and listed type check passed; Admin assistant/AI knowledge Flutter set: 112 passed; targeted analyzer found no issues. Fresh full Admin analyzer passed in 301.2s and Admin Web build passed in 297.3s. |
| Hosted migrations, UI-to-Edge execution and genuine Auth | NOT RUN | Both new migrations are local only. No hosted or production database mutation, deployment or provider request occurred. |

Phase 3.3 remains blocked from acceptance. Request-bound lease fencing and the
confirmation/cancellation race now have local evidence, while background
dispatch, true response streaming, persistent semantic summaries, broad
business-domain coverage, genuine Auth/UI-to-database verification and
verified production recovery remain unfinished.
