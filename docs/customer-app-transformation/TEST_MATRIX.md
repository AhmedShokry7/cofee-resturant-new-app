# Test matrix

Status: suite-level automated coverage rerun; workflow-level coverage remains in progress.

## Current comprehensive evidence (13 Dec 2026)

| Suite | Command/configuration | Passed | Skipped | Failed | Evidence |
|---|---|---:|---:|---:|---|
| Customer Flutter | flutter test --no-pub --exclude-tags=preview_artifact plus sandbox-only Moyasar compile-time settings (USE_MOYASAR=true, sandbox mode, test publishable key, expected configured=true) | 1,674 | 44 | 0 | .tmp/customer-transformation-comprehensive-postaccessibility-20261213.log |
| Admin Flutter | flutter test --no-pub --reporter json | 1,751 | 5 | 0 | .tmp/admin-transformation-current2-20261213.jsonl |

The earlier summary overstated passes by counting hidden JSON testDone events. Recounting visible, non-skipped events gives the totals above (customer: 1,674 passed + 44 skipped; Admin: 1,751 passed + 5 skipped). The customer row is the latest completed comprehensive customer run, but it predates the recent auth/session, address, subscription, permission-flow, and account-deletion changes. The Admin row is a current-tree rerun completed after the account-deletion dialog reliability changes.

Both runs are local fixture/test runs; there were no linked Supabase writes or live payment-provider requests.

Post-format focused reruns: 101 changed Admin tests passed; 36 earlier changed customer tests passed. After analyzer-driven cleanup, two additional focused batches passed 86 tests and 43 tests. No focused failures occurred.

Latest accessibility/card slice: 10 tests passed across the 48dp compact-button size assertion, product-card RTL/LTR captures, modern-card captures, and home section parity. Arabic card baselines were updated only after visual review; before/after captures are preserved in the evidence folders. That customer full run passed 1,674, skipped 44, and failed 0; it is historical relative to current uncompiled changes.

Static analysis: full Admin flutter analyze --no-pub completed with 0 diagnostics (log .tmp/admin-analysis-postfix.txt). Full customer analysis completed with 122 diagnostics on the first pass; 32 project-owned diagnostics were addressed. The follow-up has 90 diagnostics, all in vendored Moyasar or the design-system catalog tool, and 0 in project-owned source/tests (log .tmp/customer-analysis-postfix.txt). Flutter reports exit 1 because those vendor/tool diagnostics remain.

## Skipped-test root causes

- Customer: 43 tests require an isolated Supabase URL/publishable key, credentials and/or exposing project schemas (`SCHEMAS_EXPOSED=true`). They cover catalog/branch/RPC, profile/avatar, address, orders, offers, notifications, favorites and option groups. They remain skipped rather than using the manual-acceptance project or creating accounts/data there.
- Customer: one image-factory test is platform-gated to web (`kIsWeb`); this VM runs the non-web test target. The attempted Chrome iframe verification stalled and is not counted as verified.
- Admin: one invitation lookup requires an explicit `INVITE_TOKEN` from a test invitation.
- Admin: three image/session E2E tests require `E2E_SUPABASE_URL`, `E2E_SUPABASE_KEY`, and isolated staff credentials.
- Admin: one welcome-editor golden is opt-in via `GOLDENS=1` and remains skipped in the comprehensive run. The focused opt-in test now passes 1/1: root cause was a leaked 20-second preview-ack timer because the test never closed its cubit. Added teardown, visually checked the Arabic render against the tofu-text baseline, preserved before/after captures and refreshed the golden; evidence log: `.tmp/admin-welcome-editor-golden-20261213.log`.

No test was removed or weakened to obtain a passing result. The six ordinary Admin golden mismatches were visually compared; only those stale references were refreshed and their earlier images retained under `evidence/before/`.

Historical pre-fix full Admin run: 1,961 passed, 5 skipped, 23 failed. Those 23 are now passing after delivery fixes, route-authorization correction, current-contract test alignment, and selective golden updates. The previous payment milestone evidence is recorded in `docs/moyasar-payment-implementation-tracker.md`; its local DB replay was fixture-assisted, not a fresh-production proof.

The machine-readable per-feature test matrix remains in progress. Full workflow failure injection, auth/RLS against a disposable project, customer runtime and device verification, and startup/performance profiling remain open. No broad completion claim is made.

Latest focused auth/session and notification-preference regression run: **89 passed, 0 failed** across six suites. Evidence: `.tmp/customer-auth-push-regressions-20261213.log`. The test runner emits expected diagnostic logs from negative-path tests (for example refused Firebase/permission operations); the suite exit was successful.

Account-deletion Edge handler: **7 passed, 0 failed** in Deno; the entry point also passed `deno check`. The rollback-only SQL lease lifecycle contract, pre-lease grace-window backfill contract, and two-session contention test passed on PostgreSQL 17.12 using a copy of the previous fixture-assisted replay. Evidence: `.tmp/account-deletion-edge-20261213.log` and `.tmp/account-deletion-sql-and-concurrency-20261213.log`. This is not a pristine replay or hosted-state verification.


## Latest focused verification (13 Dec 2026)

| Area | Result | Evidence / limitation |
|---|---:|---|
| Address repository | 12 passed | `test/address_repository_test.dart`, including a MockClient assertion that `archived_at=is.null` is sent on update and a first-default unique conflict retries as non-default; log `.tmp/customer-address-repository-20261213.log`. |
| Subscription cubit | 28 passed | `test/subscription_cubit_test.dart`; includes mocked repository RPC-ID lookup and older active selection with a newer pending row. Log `.tmp/customer-subscription-cubit-20261213.log`. |
| Subscription detail page | 14 passed | `test/subscription_details_page_test.dart`; includes hidden renewal while pending payment. |
| Public bundle view security SQL | Passed | `supabase/tests/public_bundle_view_security_test.sql` on PostgreSQL 17.12 fixture-assisted replay after local migration. |
| Customer bundle atomic mutation SQL | Passed | `supabase/tests/customer_bundle_atomic_mutations_test.sql` on the same replay. |
| Recurring schedule idempotency SQL | Passed | `supabase/tests/customer_product_subscription_idempotency_test.sql` after applying the forward migration to the fixture replay. |
| Product subscriptions cubit | 4 passed | `test/product_subscriptions_cubit_test.dart`; log `.tmp/customer-product-subscriptions-cubit-20261213.log`. |
| Targeted Dart analysis | Clean | Seven address/subscription/repository/test files; log `.tmp/customer-address-subscription-analysis-20261213.log`. |
| Migration replay | 483 migrations; 7 concurrency suites passed | `.tmp/db-replay-transform-final2-20261213/replay-report.txt`; fixture-assisted hosted-state replay, not pristine clean install. The two initial contract failures were fixed and rerun individually. |

The comprehensive customer result of 1,674 passed/44 skipped/0 failed predates the auth/session, address, subscription and recurring-schedule changes in this latest slice. A fresh comprehensive rerun is pending safe form recovery; repository-local temp storage has been verified and the address test has passed. The Admin package was rerun after the account-deletion repository/dialog changes: 1,751 passed/5 skipped/0 failed.

Targeted Dart analysis for the address repository and request tests completed with no issues; a separate seven-file address/subscription analysis also completed cleanly. The address request test used repository-local D: temp storage after confirming the Dart process honors the override.








## Design catalog follow-up — 13 Dec 2026

The focused catalog suite initially passed 22 tests and failed five current-side Arabic route goldens (Cart, Checkout, Login, Product details, Subscriptions). Visual comparison of all five stored and rendered pairs found the only difference was the primary CTA: the stored images showed an older gradient while the current customer widget rendered its existing solid disabled state. The shared button source confirmed that the current state is intentional. The five old images were retained under `evidence/before/design-system-catalog/`; rendered captures are under `evidence/after/design-system-catalog/`. Only those five current-side goldens were refreshed. The rerun passed **27/27**, including all current/proposed Arabic route goldens and the responsive customer-journey test (`.tmp/design-catalog-v3-focused-20261213.log`).

Replaced deprecated `Color.red/green/blue` reads with `toARGB32()` channel extraction and moved the catalog radio controls under `RadioGroup`. Targeted analysis of both changed files reports no issues (`.tmp/design-catalog-analysis-20261213.log`). The 77 analyzer informational notices in the vendored Moyasar SDK were left untouched.
The full `tools/design_system_catalog` package suite subsequently passed **29/29** after refreshing the five route goldens and the two shared-widget screenshots. The shared-button test now asserts eight buttons, both destructive controls, and no widget exception before comparing the image. Evidence: `.tmp/design-catalog-package-final-20261213.log`.
## Contextual permission flow — 13 Dec 2026

- Contextual-consent contract: **3 passed**. Confirms no entry-screen request, cached geolocation checks remain silent, explicit current-location action requests permission, and push prompting stays under the settings action. `.tmp/location-permission-context-final-20261213.log`.
- Location picker, address-form body, and address repository focused batch: **33 passed**. `.tmp/location-address-flow-tests-20261213.log`. Flutter test's default fake HTTP client logged blocked 400 tile requests; no actual map tiles were downloaded.
- An additional mixed auth/push run could not load three test files because the separately modified `product_subscription_form_page.dart` is empty and route references fail to compile. This is an unrelated compile blocker; do not count those suites as passed.
- Targeted Dart analysis for six affected Dart files passed with no issues: `.tmp/contextual-permission-analysis-20261213.log`.
Current-state SQL recheck: public_bundle_view_security_test.sql and customer_bundle_atomic_mutations_test.sql both passed against the isolated PostgreSQL 17.12 replay database (ports 55456; no linked project access), evidence .tmp/customer-bundle-security-contract-rerun-20261213.log. The earlier db-replay-transform-final2 full replay is retained with its two historical failures: the now-corrected public-bundle loop-variable error and the initial bundle test assertion run. These test files were rerun independently after correction; the report is not edited to erase history.

Account-deletion tile lifecycle tests: **3 passed**. They verify status refresh after app resume, that a late older request cannot replace a newer result, and that a temporary read failure retains the last known status. Log: .tmp/account-deletion-tile-tests-20261213.log. Targeted analysis was stopped after more than 90 seconds with no diagnostics or completion; no analysis pass is claimed. The full customer suite remains stale relative to recent changes and cannot currently compile because product_subscription_form_page.dart is empty pending explicit restoration approval.


Admin comprehensive rerun against the current package completed with exit 0: **1,751 passed, 5 skipped, 0 failed**. The five skips were inspected from JSON metadata: one needs INVITE_TOKEN; three need isolated E2E_SUPABASE_URL, key and staff credentials; one is the opt-in GOLDENS=1 welcome-editor screenshot, whose focused test passes separately. Evidence: .tmp/admin-transformation-current2-20261213.jsonl. This is fixture-based Admin coverage, not production integration proof.

Admin account-deletion workflow: **5 focused tests passed** across the dialog and repository. Tests cover reject/process duplicate protection, loading after an action, closing during an unresolved status load, existing RPC arguments, Edge Function path/body, and non-success propagation. Targeted analysis of all four changed Admin Dart files reports no issues. Evidence .tmp/admin-account-deletion-focused-20261213.log and .tmp/admin-account-deletion-analysis-20261213.log. The rejection note remains generic; no customer-facing reason was invented.

- 13 Dec targeted Dart analyzer retry for `account_deletion_tile.dart` and its widget test emitted no diagnostics or completion for approximately 55 seconds and was interrupted. The log is empty; analyzer status remains pending. The focused Flutter widget tests (3/3) remain the available verification evidence.

AI assistant memory RPC overload disambiguation: `deno check` passed for the handler and test; focused AI-assistant Edge suite **78 passed, 0 failed**. A request-capturing regression verifies `p_customer: null` selects the customer-aware recall overload. The shared-memory write call also now supplies `p_scope: 'shared'` and `p_customer: null`; its default adapter is source-reviewed but not end-to-end driven in this test. Logs: `.tmp/ai-assistant-memory-overload-check-20261213.log`, `.tmp/ai-assistant-memory-overload-tests-20261213.log`.

Saved-card 3DS launch recovery: **2 widget tests passed** for the extracted notice, including reuse of the original Moyasar transaction URL and rejection of attacker-controlled URLs. `.tmp/customer-saved-card-payment-notice-20261213.log`. Attempting a page-level test was blocked at compilation by references to the one-byte subscription form (`.tmp/customer-payment-redirect-recovery-20261213.log`); a bounded analyzer retry for the extracted widget/test stalled without output and was interrupted (`.tmp/customer-saved-card-payment-notice-analysis-20261213.log`). No transaction was initiated.

Payment redirect recovery batch: **4 passed** with sandbox-only compile-time configuration and all provider/browser calls mocked. The two recovery-banner tests verify allowlisted challenge URLs and visible feedback while preserving the same retry action after a false browser launch; two saved-card notice tests verify reuse of the existing transaction URL and rejection of untrusted URLs. `.tmp/customer-payment-redirect-recovery-final-20261213.log`. No charge or live provider request occurred.
