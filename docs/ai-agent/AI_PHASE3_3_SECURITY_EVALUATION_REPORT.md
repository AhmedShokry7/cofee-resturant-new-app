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
| `deno test --config supabase/functions/deno.json --allow-env` with all AI Edge and Admin request test files | PASS | 207 passed, 0 failed. No network permission was granted. |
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

1. Provide the project-scoped Auth Admin capability described above. Then provision and verify genuine synthetic sessions for Branch A, Branch B, cross-branch, read-only employee, synthetic customer and authenticated non-staff identities; verify cleanup.
2. Wire the Edge handler and actual Admin Agent to the scoped RPCs for server-authorized evaluation mode. Exercise branch, capability, expiry, production-access and no-fallback behavior with genuine sessions before any Edge deployment.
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
