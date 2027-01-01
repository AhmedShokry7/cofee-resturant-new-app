# Active task backlog

## Admin performance and operations · 2027-01-01

Windows saved-session launch and a seven-page journey now measured. Recheck inventory and More on larger samples. Unmeasured areas include fresh password sign-in, multi-hour retention, checkout devices and other platforms. Keep production verification read-only unless separately authorized.

Windows Profile order aggregation and local tests for stock, catalog, customers, reservations, kitchen, pickup and amounts are recorded in [ADMIN_PERFORMANCE.md](ADMIN_PERFORMANCE.md). Continue with end-to-end measurements on representative store devices.

1. Continue measuring before and after each change. Profile cold launch, navigation, orders, catalog, customers, inventory and checkout on representative devices with synthetic branch data. Record median and p95 including UI and raster times. Initial local tests cover startup scheduling, hidden tickers, digit formatting, POS reads and dashboard refresh.
2. Verify POS durability during network loss, reconciliation without duplicate orders, payment recovery and printing.
3. Validate ingredient costs, waste, actual versus expected inventory, branch transfers and profitability.
4. Validate accounting and delivery integrations, then evaluate Arabic operational summaries, demand forecasting and anomaly alerts against known outcomes.

## HR reference-data branch scope · 2027-01-01

- [x] Restrict the branch reference department list to staff visible through `hr.can_access_staff`; prove a branch manager cannot infer another branch's departments in the rollback-only dashboard SQL fixture.
- [x] Apply all **692** local migrations in captured-hosted isolated PostgreSQL, pass schema assertions, the focused **1/1** behavior test, concurrency and rollback checks (**Failures: 0**); all **40/40** HR Deno contracts also pass. Live preflight confirms the production helper still has the old body; rollout remains gated. Current live ledger: **616 through 320**, **202** local migration versions absent, **69/136** HR RPC names absent.

## HR per-worker obligation and housing dates · 2027-01-01

- [x] Offer the HR dashboard shortcut only to roles with a supported dashboard summary; cost/housing/compensation/settings readers go to their own allowed pages. Shell/sidebar tests **30/30**, Admin **2212 / 7 skipped**, analysis clean (**12.5s**), Web Release **72.9s**. Local only.
- [x] Make each obligation show its localized due date and calendar-day urgency (due today/tomorrow, future days or overdue); do not label paid/verified/cancelled records overdue. Keep the aggregate 30/90-day amount cards.
- [x] Clarify housing monthly rent and recurring due day, show lease end or open-ended, and localize occupancy start. Focused obligations/housing/summary tests **28/28**; goldens visually reviewed.

## Latest HR replay result · 2027-01-01

- Completed the captured-state isolated replay after correcting legacy behavior fixtures. All **691** migrations, schema assertions, **23/23** selected HR/bundle behavior tests, configured concurrency suites and rollback checks passed; report ended `Failures: 0` and process exit was **0**.
- Re-ran local 313 and 314 contracts, all six staff branch-scope cases, and the Article 29 assignment contract; all exited **0**. Refreshed read-only target inventory remains 616 ledger rows through 320, 201 local versions absent, 67/136 HR RPC names present, and 313/314 absent from the ledger despite definition/comment/ACL parity.
- Re-ran Admin Flutter regression: **2208 passed, 7 skipped**. `flutter analyze --no-pub`: **No issues found** in **103.2s**.
- Admin Web Release built in **78.7s**; Wasm dry run succeeded.
- Remaining release gates: reconcile the **201** absent local migration versions and **69** absent HR RPCs against production without bypassing migration history; obtain explicit HR rollout authorization; validate real branch-role assignments and employer-specific policy, bank and WPS acceptance. No production changes were made.

## HR Article 98 schedule-hours baseline · 2027-01-01

- [x] Complete the local 720-hour overtime consent workflow: employee-file consent evidence plus authenticated employee self-consent with append-only accept/revoke events; annual used/remaining view; atomic worker-event/document linking; serialized ceiling revalidation at approval; and visible source in finance. All **39/39** HR PGlite contracts, focused finance/self-service tests **44/44**, full Admin **2203 passed / 7 skipped**, clean analysis (**65.3s**), and Web Release (**77.4s**, Wasm dry run succeeded). Consent proves the authenticated account action and timestamp, not independent identity, free choice, or legal applicability; production deployment remains gated.
- [x] Align scheduled and actual workplace presence with Article 101's 12-hour daily limit. The earlier 11-hour interpretation in migration `20270101150000` was incorrect; forward migration `20270101161000` restores the database trigger, attendance audit and forms to 720 minutes. Corrected boundary/history contracts passed 3/3, schedule UI 20/20, all HR contracts 40/40, and captured-state replay 693/693 plus assertions, selected branch behavior, concurrency and rollback (0 failures).

- [x] Let `hr.settings.manage` record the establishment's daily/weekly work-hour basis, company policy reference and effective date in an audited RPC and bilingual settings panel.
- [x] Block schedule publication until a basis exists; enforce 8 actual scheduled hours/day or 48/week per employee in the configured business timezone, reject shifts across the active day/week/policy boundary, and preflight existing published schedules before a policy change.
- [x] Test SQL setup, effective date, old-schedule review, employee isolation, daily/weekly caps, ACL/permission and concurrent lock logic in PGlite; test settings UI/cubit. HR contracts **31/31**, full Admin **2189 passed / 7 skipped**, final analysis clean (**36.4s**), final Web Release **73.1s** with Wasm dry run.
- [x] Add scoped completed-attendance actual-hours review. Split sessions by local day, subtract all completed actual break intervals, aggregate by employee under the configured daily/weekly basis, check read permission/branch scope, deny anonymous execution, and show expandable bilingual review detail with limitations. New SQL contract and schedule UI passed **19/19**, including compact RTL and desktop expansion.
- [x] Add monthly actual/scheduled attendance hours and open-session warning to payroll preview through an all-branch payroll-manager read-only RPC. Closed actual time subtracts all break intervals and splits by local day. The preview does not convert hours to overtime pay. Contract and payroll UI tests passed; payroll UI **16/16**, Admin suite **2193 passed / 7 skipped**, full analysis clean (**91.0s**), Web Release built (**75.6s**, Wasm dry run succeeded).
- [x] Link the human attendance cross-check to payroll approval. Store append-only reviewer/note/time and a period snapshot fingerprint; invalidate the review on attendance/schedule changes and enforce a current review at the database approval transition. Separate manager review permission from approver inspection. New SQL contract passed; payroll UI **18/18**, all HR contracts **34/34**, full Admin **2195 passed / 7 skipped**, clean analysis and Web Release.
- [x] Build and verify a written/electronic overtime assignment directed to the employee, recording its specific days and hours, before reconciliation of reviewed hour differences to payroll inputs. The manager issues a worker/day/hour/reason order, the worker can view and acknowledge receipt without implying consent, and finance links overtime to the same assignment and caps its hours. HRSD's February 2025 Arabic Implementing Regulations, Article 29, requires that assignment; the distinct Article 22 annual default remains 720 hours with separate worker consent above it. Assignment contracts and full captured-state replay pass. Preserve Article 99 and Article 105/106 eligibility gates.
- [x] Verify the Article 99 source against official material. NCAR's official consolidated Labour Law reproduces Ministerial Decision **1/836** (9/9/1427H) and explicitly lists work in cafes for the 9-hour daily category; the HRSD November 2025 amended-law PDF retains Article 99. This corrects inaccurate third-party decision numbers.
- [ ] Obtain and enter the actual establishment license/activity evidence and each affected worker's current assignment. The software stores HR review inputs but does not independently verify the source or legal conclusion; no company Article 99 mapping has been entered.
- [x] Implement the employee-specific Article 99 review and schedule/actual-hours guard. HR records a 7/8/9-hour daily limit, current job title, establishment activity, source, effective date and explicit confirmations; current-job mismatch stops future schedule use, weekly basis remains 48 hours, and future shifts over a new limit block saving. New contracts cover the exact nine-hour boundary, future-shift preflight and employee scope.

## HR accessibility and production recheck · 2027-01-01

- [x] Fix the wide Admin sidebar's selected-state semantics without regressing compact navigation; assert a single accessible button label and keyboard activation in both layouts. Focused tests passed **12/12**; full Admin passed **2187 with 7 skipped**; analyzer and Web Release passed.
- [x] Repeat the guarded, read-only live RPC inventory: 64/112 names present, 48 missing, 63/63 local signature parity, 54/63 body parity, 616 ledger rows through 320, and 188 local migration versions absent. Script transaction verified read-only and rolled back.
- [ ] Keep the production release gate closed until HR production authorization, complete migration/RPC reconciliation, actual branch-role verification, employer policy/legal approval, and external payroll workflow acceptance are obtained. Latest guarded read-only preflight: 136 HR RPC names, 67 present/69 missing, 0 signature mismatches, 56/66 comparable normalized bodies, ledger 616 through 320, and 313/314 remain unledgered. The current local migration gap is 202 versions, including the unreconciled `admin_hr_reference()` branch-scope correction. Captured-state replay passes locally; no database or function deployment was made.

## HR reconciliation continuation · 2027-01-01

- [x] Fix `admin_hr_save_leave_type` so an omitted annual entitlement preserves the stored default, and audit every policy field before and after. Migration `20270101091000` passed isolated PostgreSQL application; its contract covers preserve/update/create, audit contents and ACL.
- [x] Re-run all **30/30** HR PGlite contracts. Read-only production RPC parity is **54/63** (9 differences), with 64 present/48 absent; every present function is authenticated-only.
- [x] Verify the payroll candidate-source difference with an exact null-hire/pre-period-termination no-statement SQL assertion. The remaining body difference is structurally different but semantically covered locally.
- [x] Add a cost-planning contract for managed/all-branch visibility, SAR salary, shared rent, renewal reserve, non-SAR incomplete totals, permission denial and authenticated-only ACL.
- [x] Fix cost-page currency labeling: salary/allowances use their returned currency, housing/renewals remain SAR, and non-SAR total is shown unavailable. English USD and compact Arabic RTL regressions passed; focused cost tests **11/11**, all HR UI **207/207 across 33 files**, full Admin analysis clean.

- [x] Verify that the dashboard headcount permission gate survives the later break-segment wrapper; an unauthorized staff test gets no aggregate headcount but retains own metrics; an out-of-scope branch is rejected. Correct the page inventory's dashboard permission list. All HR PGlite contracts passed **30/30**.
- [x] Exercise permission-aware HR navigation through the More catalogue: single obligation/cost/housing read permission opens the dashboard and its matching screen, while payroll stays hidden. Shell/sidebar tests passed **28/28**; fresh HR contracts **30/30**, HR Flutter **207/207**, Admin analysis clean (**49.4s**).
- [x] Expand compact RTL HR layout/contrast checks across page suites at 200% and fix observed overflows: attendance, finance and offboarding scroll at large text; dialogs constrain width, expand dropdowns and stack actions; payroll detail content scrolls. Self-service 200% contrast/tap/label checks now pass after the shared section-card header stacks trailing accessories below the title at large text and exposes an explicit semantic heading. HR **209/209**, full Admin **2185/2185 with 7 skipped**, analysis clean (**4.7s**).

## HR obligations Article 40 regression · 2027-01-01

- [x] Add Article 40 employer-cost categories for applicable non-Saudi worker obligations, visible responsibility guidance, backend validation and bilingual user/compliance documentation.
- [x] Fix compact dropdown sizing, review the updated obligations golden, and test the Arabic dialog at 320×640/200%. Run all HR SQL contracts **27/27**, HR Flutter tests **205/205**, full Admin tests **2181/2181 with 7 skipped**, full Admin analysis (clean, **89.3s**) and Web Release (**86.3s**, Wasm dry run passed).
- [x] Re-run 313/314 and staff branch-scope contracts with Deno filesystem access: all three scripts passed, including six branch cases. The exact live 314 comment was read through the guarded preflight and matched locally; both 313/314 remain absent from the production ledger.
- [ ] Keep production no-go: reconcile the complete 196-migration gap and 58 missing RPC names, verify live signature and branch authorization behavior, complete legal/company policy and external bank/Mudad gates, then pursue a separately scoped release. No HR production write or deployment has been authorized/performed.

## HR live RPC reconciliation · 2027-01-01

- [x] Revalidate target/ledger and compare exact identity argument types, postgres owner, SECURITY DEFINER and authenticated/anon execution for all 112 direct HR RPC names in a read-only transaction. 64 exist, 48 are absent, 63/63 available local signatures match, and none of the 64 present names are anon-executable.
- [x] Add a type-checked repeatable preflight and document 11 whitespace-normalized body differences (8 sourced from unledgered local migrations, 3 from ledgered sources) plus one hosted-only RPC without local SQL.
- [x] Semantically review the three differing definitions sourced from ledgered migrations: remote employee nested arrays have two additional branch checks; remote leave-type updates preserve the current default on null; remote payroll prefilters null-hire/pre-period-terminated staff, while local helper logic skips them as not employed. Added the exact no-statement generator assertion. Fixed the 23130000 clean-replay conflict; full captured-state replay now passes it but stops before HR at 20261223172306 on a captured cart-function fingerprint mismatch. Assertion execution remains open. No leak or statement-output discrepancy was demonstrated by source review.
- [ ] Reconcile the nine local/live body differences (including definitions sourced from unledgered migrations) and prove branch scope for each live role; then reconcile all missing RPC dependencies and the 196-entry migration gap. Preserve the no-go and do not manually repair 313/314 ledger entries.

## Admin on-device AI · 2026-12-31

-  x] Complete bounded request-scoped native agent, constrained tool bridge, on-demand loading/disposal, cancellation phases, and safe-read integration.
-  x] Add full integrity/file-read/model-load/prompt/token/tool/disposal/end-to-end metrics and an Android-only repeated lifecycle diagnostic with PSS/native/Java heap, CPU, battery and thermal sampling.
-  x] Evaluate fresh supported held-out Arabic/English workflows (**136/136 exact tool sets**) and separately gate **12 ambiguous + 12 unsupported** fresh requests before model preparation. Preserve unsupported/policy-blocked cases as their own category.
-  x] Build and inspect signed isolated Android ARM64 release APK (**76,967,393 bytes**) and supported-Android universal APK (**142,725,699 bytes**), both with zero bundled GGUF files. Compare the universal package with the preserved original Admin release (**113,069,285 bytes**, same three ABIs): **+26.23%**.
-   ] Run the in-app benchmark on physical Android ARM64 phones and tablets and record per-device idle/peak/post-disposal memory, CPU, thermal, model-load, token, cancellation and full-task timings. Do not treat the x86 emulator timeout as a physical-device result.
-   ] Resolve Flutter's generated test-only integration plugin entry in the standard workspace release build path; the isolated production-dependency release builds currently pass while the workspace test setup remains intact.

## ZATCA buyer fiscal document delivery · 2026-12-31

-  x] Add private, short-lived PDF/A-3/XML access with immutable per-action
  authorization history, retryable safe generation, synthetic-only mock send,
  and buyer access to submitted credit/debit notes for orders and subscriptions.
-  x] Restore subscription ownership in the final invoice and note access
  functions and expose invoice/adjustment history in the Customer subscription
  details workspace.
-  x] Run the ZATCA Node/PGlite suite **44/44**, delivery migration contracts
  **3/3**, focused Edge invoice/webhook tests **10/10**, and the focused
  Customer invoice/order/receipt/subscription suite **36/36**; targeted
  Customer source analysis reported no issues.
-   ] Re-run these migrations and SQL contracts in a full local PostgreSQL or
  Supabase-compatible stack. Docker, Supabase CLI, `psql`, and PostgreSQL server
  binaries are absent here; verify hosted schema/grants only after owner
  authorization, and perform a separately authorized backup/restore rehearsal.
-   ] Configure an approved external delivery provider after business setup;
  only the synthetic `.test` mock path exists. The current audit records a link
  authorization and cannot prove an outside recipient opened or printed it.

-  x] Fix Customer checkout after switching immediate pickup to scheduled pickup. Once the server confirms today's slots, automatically select the first future slot if scheduling remains active and the customer has no selection. Preserve valid selections and block empty or failed schedules. Formatting passed; analyzer was interrupted after more than two minutes and tests were not run.

## ZATCA continuation checkpoint · 2026-12-31

-  x] Add subscription purchase, renewal, upgrade/downgrade, approved price adjustment, and successful refund fiscal event integration with branch/buyer/environment snapshots, idempotency, invoice/credit-note archives, and owner-approved tax policy workflow. ZATCA Node/PGlite passed **41/41**, focused Moyasar payment/refund Deno **28/28**, Customer subscription tests **19/19**, and Admin ZATCA workspace/visual tests **4/4**. Synthetic certificate tests cover missing/valid/expiring/expired states and recorded revocation. After correcting the route audit fixture, full Customer regression passed **2,178 / 45 skipped / 0 failed**, including all 54 routes.
-  x] Correct the customer route audit fixture and render all 54 routes; no render errors. Preserve the observed **60 missing golden comparisons** and **156 pixel differences** for design review without regenerating baselines.
-  x] Correct VAT half-up rounding at the document/category level and reconcile VAT-inclusive totals with the UBL payable rounding amount. Add synthetic PGlite and UBL tests for invoice and credit-note rounding. The official standard requires category VAT to be rounded on document taxable value, not summed from rounded line taxes.
-  x] Validate PDF/A-3b output plus embedded authoritative XML using veraPDF 1.30.4 across six synthetic Arabic/English document samples. Production archive permissions and taxpayer Simulation remain unverified.
-  x] Pin the private worker to its configured EGS unit for job claims and counter/hash updates; add multiple-unit isolation tests. The latest ZATCA Node/PGlite suite passes **41/41**.
-  x] Run the full Supabase Edge Deno suite: **530/530**. An earlier Admin regression checkpoint covered 2,104 passed and 6 skipped across serial shards; the current full Admin result and its JSON rerun are tracked below.
-  x] Complete Admin full serial regression and static analysis. Full suite and JSON-captured rerun both report **2,121 passed / 7 skipped / 1 failed**; isolated rerun confirms the single failure is the unrelated `test/local_ai_test.dart` wording assertion (`Specify` expected, `Clarify` actual). Full Admin analysis and scoped ZATCA tests pass. Preserve the existing AI implementation and leave its test wording untouched.
-  x] Rerun the full Customer suite after fixing its route-audit fixture: **2,178 passed / 45 skipped / 0 failed**, including the full 54-route audit with no render errors. Customer full analysis reports no issues.
-   ] Review the 54-route visual audit's 60 missing golden comparisons and 156 pixel differences before accepting or changing baselines. No baseline was regenerated; current ZATCA widget goldens remain synthetic, not authenticated UI captures.
-   ] Keep local migrations unapplied until the exact six ZATCA migrations and their dependencies are reconciled against authorized project `rvmrcmxktkfjaknohopv`, scoped permission checks are reviewed, and deployment authorization is explicit.

## HR continuation checkpoint · 2026-12-31

-  x] Add and verify Article 91 internal employee appeal/withdrawal, independent finance review, payroll hold while pending, and preview messaging. This is internal grievance handling only; it does not file or decide a Labor Court case.
-  x] Build official-format WPS bank instruction export (`20261231210200`): approved/unpaid full-establishment run only, separate WPS export permission, encrypted immutable retry content, unique reference, tagged TAB/CRLF file, balanced SAR total and locally validated four-letter SARIE codes. Final full regressions passed 18 HR PGlite contracts and 135 Flutter tests; scoped HR analysis and Admin Web release build passed. No live bank/Mudad verification or deployment; the bank must accept its input conventions and return its signed processed file.
-  x] Enforce a weekly non-working day before publishing shifts (`20261231210300`), including recorded attendance when evaluating future schedules. Explain Friday default and notice required to substitute it. Contract/UI tests and complete HR regressions passed: 18 PGlite contracts, 135 Flutter tests, scoped analysis and Web release build. Article 105/106 exceptions and after-the-fact actual-rest monitoring remain open.
-  x] Correct weekly-rest enforcement to calculate real uncovered intervals (`20261231210400`) instead of counting touched dates. A seven-date week with a 24-hour gap is permitted; a week without a 24-hour gap is denied. All 18 HR PGlite contracts, schedule Flutter tests 7/7, and scoped schedule/locale analysis passed.
-  x] Add an on-demand, permission- and branch-scoped audit for completed weeks with no actual 24-hour attendance rest (`20261231210500`). Include open sessions through week end; show localized review guidance without rejecting or rewriting attendance. The audit contract and full HR contracts passed 19/19; schedule UI passed 8/8, all 29 HR Flutter test files passed (six isolated reruns after an initial loop returned nonzero with locked-DLL warnings), and scoped analysis passed.
-  x] Replace aggregate-only scheduled breaks with server-generated, explicit Article 101 intervals (`20261231210600`). Generate multiple breaks for long shifts, require 30 minutes per required rest, backfill existing schedules, expose plans in the schedule RPC/UI and explain Article 102 worker freedom. SQL contracts passed 19/19; schedule UI passed 9/9 and scoped analysis passed. Actual multi-break attendance capture and proof the worker is free during breaks remain open.
-  x] Add a read-only Article 101 actual-attendance audit (`20261231210700`) for missing, short, late/incomplete breaks, continuous work over five hours, and over-12-hour presence. Scope by HR permission, staff access and selected branch; show localized review flags and explicitly avoid treating them as legal findings. Latest HR SQL contracts passed 20/20; schedule UI passed 10/10; scoped schedule/locale analysis passed. Attendance capture remains single-break and cannot prove worker freedom; multi-break capture and evidence remain open.
-  x] Add ordered actual break intervals and worker-reported freedom evidence (`20261231210800`). Backfill legacy single breaks; enforce session containment, order, non-overlap and immutable closed records; include all breaks in attendance, payroll and dashboard minutes; expose each segment to employee and HR screens; keep a no-argument RPC for old clients and flag those records as unverified. Contracts passed 21/21, HR Flutter passed 29/29 files, attendance UI 5/5, self-service 15/15, focused/full Admin analysis and Admin Web release build passed. The worker's answer is evidence of their report, not independent proof of freedom from employer direction.
-  x] Record a durable manager review for each actual weekly-rest audit item (`20261231210900`). Keep one review per employee/week, enforce schedule or attendance manage permission and staff scope, retain a reviewer/time/note audit trail, and surface it in the schedule view. Full HR PGlite contracts passed **22/22**, all **30/30** HR Flutter test files passed, schedule UI passed **11/11**, focused HR analysis passed and Admin Web release build passed. Full Admin analysis reports four style infos in the unrelated ZATCA workspace panel. The review note is operational documentation, not a legal finding. Proactive routed notifications and approved statutory exceptions remain open.
-  x] Add Article 91 court-judgment/refund tracking with document evidence, source-linked paid deduction calculation, seven-calendar-day deadline, partial payment ledger, payroll award ceiling and employee-visible balance.
-  x] Add self-scoped, idempotent Article 91 notice receipt acknowledgement. Arabic and English self-service copy makes clear that receipt does not indicate agreement. Resolve the duplicate `20261231210000` migration version by assigning HR migration `20261231210100`.
-  x] Re-run local HR stages: latest full HR PGlite contracts **22/22**, **30/30** HR Flutter test files, focused HR analysis with no issues and Admin Web release build passed. Migration 313 branch/pending-only and 314 older-definition transform checks passed. Full Admin analysis has four style infos in the unrelated ZATCA workspace panel.
-   ] Continue remaining HR requirements with validated inputs: authentic notice-delivery evidence and official 15-working-day handling, approved statutory exceptions, independent evidence of break freedom, bank-specific acceptance and processed WPS/Mudad workflow, complete visual/accessibility matrix, live identity branch checks, and safe isolated migration reconciliation. Court refund transfers still occur externally and are tracked with employee-file proof. The latest read-only ledger preflight shows 185 local migration files absent; keep production unchanged until isolated reconciliation proves the HR dependency chain. The AST token ratchet also needs parser support for an untracked Admin Assistant file before the whole-tree gate can pass.
-  x] Add local proactive weekly-rest inbox for schedule readers: branch-scoped deduplication, server weekly enqueue, Realtime refresh, mark-read, and attendance-only recipient exclusion when schedules inbox is inaccessible. Production preflight showed no authenticated usage on `hr` schema, so the table uses `public` with RLS rather than broad schema grants. PGlite proves recipient/branch isolation and denies direct writes. Focused schedule tests pass; a full regression is rerunning after this transport correction. No production deployment or live Realtime claim.

-  x] Resolve the intended ZATCA Supabase project using repository history and authorized read-only evidence. `rvmrcmxktkfjaknohopv` is the active healthy Zurich target with 616 migrations through `20261230230000`; `webzzasosevzymftgszn` is historical. The inherited Windows User `ldnjeyytwenxrteggjry` `SUPABASE_URL` was not contacted or changed. Exact fail-closed target guards now protect repo build config, ZATCA Edge handlers, and the worker connection preflight.
-  x] Extend and audit the existing ZATCA workspace for multi-EGS/POS isolation, per-unit counters/hash/queues/credentials, credit/debit archives, retries, and production gates. Developer Portal cleared/reported all six invoice and note types; six queue submissions passed. Full Admin serial suite: 2,070 passed, 5 skipped, 1 order-dependent HR finance layout failure (passes alone). Full Customer serial suite: 2,160 passed, 45 skipped, 3 unrelated profile/search/settings failures; settings passes in isolation. Full Admin and Customer static analysis passed. Edge Deno 523/523, Node/PGlite 22/22, config 41/41, Admin shell 15/15. No local Supabase CLI/Docker, so full local Supabase DB suite could not run.
-   ] Run authenticated Admin and POS workflows with synthetic data against the taxpayer's authorized Simulation tenant. No authenticated session, taxpayer Simulation onboarding, real transactions or production submissions were run. Owner must provide establishment facts and explicit Simulation authorization, then complete OTP only inside the approved onboarding UI.
-   ] Review the Windows User `SUPABASE_URL` with its external consumers, then recheck the local `20261231010000_zatca_management_workspace.sql` migration and exact function inventory against the verified RVM ledger/RLS. Obtain explicit authorization for a narrow release and approve the documented forward-recovery plan. The migration and Edge changes remain local.
-   ] Complete commercial tax mapping and subscription invoice treatment with the establishment's qualified tax owner; homogeneous standard 15% SAR support is not sufficient for unmapped, zero, exempt, or mixed-category supplies.
-  x] Implement private bilingual PDF/A-3b generation with authoritative signed/cleared XML embedded and separately archived for invoices and adjustment notes; six synthetic files passed veraPDF 1.30.4.
-   ] Choose and verify the customer-facing standard-document delivery route and deployed archive permissions. No authenticated tenant workflow has been run.

-  x] Reject invalid invoice QR amounts and test signed documents, notes and retry handling in the developer sandbox. Add specification checks.
-  x] Capture Saudi company buyers in POS, gate standard delivery on clearance, test developer-portal sale and credit, verify virtual PDF print and QR.
-  x] Build the reusable Admin ZATCA workspace with branch profile, secure server-side onboarding, multi-EGS/POS relationships, fiscal status history, safe retry, XML access and invoice/adjustment PDF archives. See `services/zatca/README.md`.

-   ] Check a real logo upload and public storage response with an approved image in the running Admin app.

-  x] Replace stretched theme color cards and verify the Arabic identity layout at the supplied viewport.

-   ] Verify Android pin confirmation, logo update, language switch and offline recovery on a supported physical launcher. Verify page color publication against a controlled draft after installing the customer build.

-   ] Review the revised image grid with real catalog artwork and verify staff-specific management controls in the running Admin app.

-   ] Check the Admin banner inspector with live artwork after refreshing the running editor.

-   ] Verify customer startup after restarting the IDE debug build on a slow connection.

-   ] Profile Customer banner taps on a physical device under slow network conditions.

-  x] Redesign Customer Settings and check compact RTL layout with enlarged text.

-  x] Simplify properties across the Admin editor. Show relevant fields
  first, group related settings, support one or four edge values, and move
  the assistant launcher out of the way of the editing surface.
-  x] Rebuild the visual editor and connect the missing Customer design
  bindings. Exercise the registered screens, compact editing, bilingual
  save and page publishing in local Flutter tests.
-   ] Before release, verify both rebuilt clients against an authorized
  test environment. Check live preview selection, image storage permissions,
  page revisions and the subsequent Customer read with a synthetic design.
  The local test repository does not exercise Supabase or the hosted iframe.
  Pages run #40 deployed both web builds, but the signed-in owner editor fails
  during draft initialization and Retry does not recover. A read-only anonymous
  probe confirms `admin_get_app_design` exists and is permission-protected;
  its authenticated failure remains masked by the UI. No draft or published
  design was written, and Customer property propagation is still unverified.

-   ] Apply `20261230230000_catalog_search_typo_tolerance.sql` to Zurich after
  owner authorization. Verify the exact function and ACLs, then run a live
  synthetic typo search through the rate-limited `catalog-search` endpoint.
  Local Customer and Edge search suites pass; no database write has occurred.

## GitHub Pages app preview refresh · 2026-12-30

-  x] Build and publish the current Customer/Admin app source through
  `81830bcd` (`227a04d2` contains the UI updates) via GitHub Actions run #37.
  Confirm Pages responds at `/preview/` and `/admin/` and visually verify the
  Customer home screen. Admin sign-in was not attempted.
-  x] Keep the deployment limited to app source; no Supabase settings or
  production data changed.

-  x] Sync the Customer cart across devices that stay open: owner-filtered
  Realtime invalidation plus a fresh server snapshot. Cross-device and cart
  race/Cubit regression suites passed 43/43. No database write or deployment.

## Recurring product orders directory redesign · 2026-12-30

-  x] Match the paid subscriptions directory structure with summary cards,
  shared search/filter controls, server pagination, a desktop table, and narrow
  schedule cards. Preserve filters and status actions; label summary metrics as
  current-page values. Arabic wide/compact goldens were visually inspected;
  relevant suites and design-token checks passed 36/36. Full Admin analysis
  reported no issues. No production or backend change.

## Admin banner directory recovery · 2026-12-30

-  x] Keep base banners visible when the optional product/category link tables
  are missing or absent from the PostgREST schema cache; preserve failures for
  base reads and permission errors. Repository/Cubit tests passed 7/7, full
  Admin analysis passed, and design-token ratchets passed 17/17. The exact
  hosted failure remains unverified because no production query was run.

## Admin content fallback visibility · 2026-12-30

-  x] Show the Customer app's starter privacy policy and full FAQ set in Admin
  when CMS tables are empty; keep the previews read-only until an explicit
  publish action stores them in the CMS.
-  x] Publish starter FAQs as a single insert and direct empty onboarding to
  Visual Editor, the active Customer source. Content tests passed 4/4, scoped
  analysis passed, and design-token ratchets passed. No production write.

## AI Agent remaining acceptance · 2026-12-30

-  x] Persist denied Admin delegation as a blocked task under the existing
  fenced lease; add regression coverage.
-  x] Keep task completion pending until the server-owned result checkpoint is
  saved; apply and verify migration `20261230205000` on Zurich.
-  x] Deploy shared handler v16 and Admin agent v16; verify a keyless Admin
  order task result and a permission-denied inventory task live.
-  x] Build, install, and launch updated Customer and Admin debug APKs on the
  Android 17 emulator.
-   ] Verify Customer server memory after the test account owner enables
  consent. No consent change was made.
-   ] Measure answer accuracy, hallucinations, and held-out learning gain;
  current local language suite measures intent classification only.
-   ] Reduce the measured 6.0 s single-sample Admin response and repeat
  latency measurements; the 1–3 s target is not met.
-   ] Force a safe live worker restart/recovery test and verify idempotency.
-   ] Finish authenticated UI-level acceptance in both installed apps.

## Customer product subscription audit · 2026-12-30

-  x] Exercise Customer create, list, and due-order review contracts with a
  synthetic branch/product; related tests passed 12/12 and scoped analysis
  passed.
-  x] Add separate Admin paid-package and recurring-order destinations with
  branch authorization, search, status/date filters, pagination, schedule
  details, recent occurrences, and lifecycle controls; Admin tests passed
  13/13 and analysis passed.
-  x] Show current branch prices, quantity subtotals, estimated tax/delivery/
  total, and price/availability revalidation copy. Keep normal checkout and
  explicitly state that no automatic charge occurs.
-  x] Add branch-authorized schedule lifecycle and unavailable-product
  notifications; expire unconfirmed occurrences after 24 hours without an
  order or financial transaction. Add SQL workspace contract coverage and
  isolate-test option ID parsing with PGlite.
-  x] Rehearse the idempotency dependency and workspace migrations together,
  pass the SQL contracts in rollback, and apply both atomically to the
  authorized Zurich project. Verify exact ledger entries, RLS, grants, the
  notification trigger, cron schedule, and the preserved pre-existing schedule.
-  x] Run the full Customer and Admin regression suites (2,154 passed / 45
  skipped; 2,001 passed / 5 skipped), fix the two Customer assertions surfaced
  by the first run, and confirm scoped Dart analysis is clean.
-  x] Build, install, and launch final Customer and Admin debug APKs. Admin
  build reports the non-blocking `flutter_image_compress_common` Kotlin Gradle
  Plugin warning.
-   ] Verify a synthetic live workflow covering visibility, notifications,
  schedule changes, checkout, duplicate prevention, branch isolation, and no
  automatic payment. The local E2E customer and employee accounts were not
  found in Zurich; an authorized Zurich synthetic customer and branch employee
  account is required. No live schedule or payment was created.

## Customer order number display · 2026-12-30

-  x] Show only the final six digits in customer facing order number labels
  across order history, tracking, checkout receipt, and subscription
  preorders. Keep full identifiers for backend operations and QR payloads.
-  x] Verify order, receipt, and payment-success tests (26/26) and scoped
  Flutter analysis; update the affected e-receipt goldens.

## Admin reservation navigation badge · 2026-12-30

-  x] Show pending customer table/room reservations in the unified
  Reservations sidebar count alongside pending event requests, refreshed by
  Realtime; focused nav and sidebar tests passed 32/32.
-   ] Apply and verify the scoped `admin_nav_counts` migration through the
  approved Zurich migration workflow. No production change was made here.

## On-device learning and response speed · 2026-12-30

-  x] Skip catalogue wait for self-contained local Customer replies and static
  app destinations while preserving fresh-data waits for product, order,
  shop-fact, and ambiguous questions.
-  x] Learn an explicit local intent correction only with memory consent and a
  clear read-only classification; reject ambiguous and write-action lessons.
-  x] Remove cart and price topics from automatic intent replay; focused tests
  passed 43/43 and scoped analysis found no issues.
-  x] Run the full Customer suite against the final assistant code: 2,152 passed,
  45 environment-dependent skips.
-  x] Build Customer and Admin Android debug artifacts. Record their
  non-blocking `flutter_image_compress_common` Kotlin Gradle Plugin warning;
  release/deployment remains separate.
-  x] Publish a capability assessment that distinguishes live Zurich evidence,
  local-only implementation, measured latency, and unverified acceptance items.
-   ] Verify Customer memory retention after the test account owner enables
  consent; no live setting was changed by this work.

## Keyless speed and regression follow-up · 2026-12-30

-  x] Re-run full Customer suite: 2,146 passed.
-  x] Re-run full Admin suite: 1,997 passed, 5 skipped; Admin analysis passed.
-  x] Fix stale POS test fixture composition and update the six-viewport golden
  set for the existing AppBar control placement; keep the no-scroll checkout
  assertion and tighten narrow checkout vertical gutters.
-  x] Verify five live synthetic keyless Admin workflows: 4/4 durable tasks
  completed with persisted results (including one two-step task), plus one
  contextual date follow-up answered inline; zero provider calls and writes.
-  x] Record observed latency separately by available boundary: request p50/
  p95 3.477/7.665 s and durable HTTP-response-to-result p50/p95 2.229/3.534 s.
-  x] Add task timing fields from existing timestamps and verify isolated
  forward/rollback contracts plus live authenticated reads: 16/16 completed
  tasks had persisted results; dispatch p50/p95 2.042/38.974 s, worker
  execution 0.606/1.896 s, and total elapsed 3.801/39.124 s across 16 runs.
-  x] Verify the post-rotation scheduled worker by read-only database evidence:
  20 cron successes and 20 HTTP 200 `idle` worker responses in 20 minutes.
-   ] Reduce simple-query response latency to the 1–3 s target consistently;
  current response cold-tail sample is 7.665 s. Worker runtime is within target
  in this small live sample, while the dispatch tail remains 38.974 s.
-   ] Obtain explicit memory consent through the synthetic Customer account's
  own settings before testing long-term recall. Consent remains off.
-   ] Measure correction learning on an independent held-out live set. Current
  local 320-case evidence covers intent classification only; verified learning
  retrieval is advisory and model-path dependent.
-  x] Rotate the worker dispatch secret after its value appeared in a local
  diagnostic terminal result; update and verify the Edge/Vault copies. No value
  is recorded in the repo.

## Live acceptance recheck · 2026-12-30

-  x] Re-run 320 independent local multilingual intent classifications; 160/160
  Customer and 160/160 Admin across Arabic, Egyptian, Saudi, and English.
-  x] Re-run assistant/worker Deno tests (251/251) and touched-file Deno check.
-  x] Verify actual authenticated Customer catalog/recommendation and Admin
  sales/conversation smoke paths already deployed on Zurich; no provider use.
-  x] Resolve deployment identity mismatch: Supabase CLI account deployment
  was denied with 403, while the existing private Zurich Management API token
  passed project and function reads, `bundleOnly`, and deploy permissions.
-  x] Deploy and verify `ai-assistant` and `admin-ai-agent` version 11 through
  the prior Management API route.
-  x] Verify authenticated keyless Admin order, product-performance, and
  payment-metrics tasks are durably created, delegated to one allowed read
  tool and one currently managed branch, claimed by the scheduled worker
  (lease generation 2, attempt 2), and persisted.
-  x] Verify authenticated cancellation revokes its delegation and leaves no
  result or completed step.
-   ] Force a live worker-crash/restart recovery on a controlled task. Local
  lease recovery/security contracts pass; no failure was injected in Zurich.
-   ] Keep unrelated full Flutter suite failures (8 Customer, 6 Admin) tracked;
  they do not block this keyless server acceptance and were not modified here.
-   ] Measure answer factual accuracy, hallucination rate, durable task
  completion/latency, memory retention, and correction-learning effect across
  larger independent scenarios. The 320-case suite measures intent labels
  only; provider-dependent reasoning and learning remain unverified.

## Prior AI Agent deployment state · 2026-12-30

Superseded by the live acceptance recheck above.

-  x] Owner-approved waiver of the database backup/restore rehearsal gate;
  backup investigations stopped.
-  x] Apply the allowlisted AI migrations after exact Zurich ledger checks;
  keep HR migrations 313/314 unapplied.
-  x] Deploy the shared assistant functions, protected Admin worker, and
  one-minute worker schedule. Verify the worker endpoint returns `idle`.
-  x] Verify authenticated keyless Admin response and Customer local greeting
  fallback; verify live rollback-only delegated SQL contract.
-   ] Complete actual provider-backed Customer/Admin model workflows and run
  an eligible synthetic durable task. This needs a valid approved free provider
  configuration and controlled authorized task data; current Edge requests
  fail closed with provider-unavailable/policy errors.

## Shared Agent Runtime priority · 2026-12-29

-  x] Record the owner-approved exception waiving Zurich database backup and
  restore rehearsal for this AI Agent goal. Stop backup investigations; retain
  exact ledger/schema, migration, permission, and synthetic-verification gates.

-  x] Validate Zurich private configuration and read-only access against the
  exact project reference, region, TLS pooler identity, and PostgreSQL version.
-  x] Capture and verify encrypted backups of the four active AI Edge Function
  bodies outside Git.
-  x] Database backup requirement waived by explicit owner authorization for
  this goal. No further backup investigation is permitted or needed here.
-  x] Resolve the AI migration order against Zurich's actual ledger; apply only
  the allowlisted AI migrations and keep HR migrations 313/314 unapplied.
-  x] Extend the isolated minimal PGlite contract to apply the Admin result
  checkpoint migration and verify service-only write authority, staff
  ownership, generation fencing, same-generation immutability, and owner readback.
-   ] Run real model workflows only after the free-provider configuration and
  its data-use acknowledgements are valid. Existing OpenRouter/Gemini
  keys/model IDs are unset or placeholders and acknowledgements are false, so
  no external prompt was sent.
-  x] Implement and deploy the durable Admin Agent worker with three static
  read adapters, current delegation checks, lease fencing, result checkpoint,
  secret-protected endpoint, and one-minute schedule. No eligible real task
  has executed yet.
-   ] Reconcile HR migration 314 before considering it for application: its
  current exact-text guard does not match Zurich's function definition, which
  already contains the missing-employment branch. Migration 313 also replaces
  functions that already exist on Zurich. Keep both unapplied and obtain
  explicit approval after a complete isolation/rollback rehearsal.
-  x] Recovery-key custody and database backup are outside this goal by owner
  exception; do not continue investigating either item.
-   ] Rehearse HR migrations 313/314 on a complete isolated HR schema, prepare
  exact function/permission rollback scripts, and obtain explicit owner
  approval before any eventual production application. The local PG instance
  is blank; no isolated HR replay is claimed.
-   ] Obtain a usable zero-cost provider credential/model configuration and
  complete the synthetic evaluation only under reviewed provider data terms.
  Current private provider values are placeholders; Gemini free terms permit
  product improvement and human review and constrain EEA customer-facing API
  clients. Do not enable billing or use real data.

-  x] Reuse the existing Admin orchestration loop rather than duplicate it.
  Extract bounded batch execution and serialize consequence previews; focused
  Deno runtime/Admin tests passed 115/115.
-  x] Connect a Customer-only authenticated, branch-bound knowledge read tool
  to the shared server capability loop and Flutter's existing fallback path.
-  x] Add caller-owned, branch-bound cart readback to the Customer registry.
-  x] Add branch-bound product search with a verified maximum-price filter.
-  x] Add an explicit Customer product-comparison capability over current
  branch catalog results; require at least two rows with current price and
  availability, and surface the verified rows as answer sources. Deno tests
  cover branch binding, incomplete result rejection, and model observation.
-  x] Carry verified Customer Agent product sources into the next turn and
  turn an explicit “add it” request into the existing confirmation draft.
  Signed-in confirmation waits for the revisioned cart RPC's accepted server
  snapshot before reporting success; focused Flutter coverage passed. A
  separate post-write cart read is unnecessary because the write response
  itself is the authoritative revisioned snapshot.
-  x] Verify adaptive Customer replanning after a transient read failure: the
  model observes the bounded failure, retries from a new plan, and completes
  when the required evidence is later verified. Recovered read steps remain
  visible in execution state without turning the completed answer into a
  partial result. Shared runtime/Customer/Admin tests passed 119/119.
-  x] Keep plan, bounded tool dispatch, observation, evidence verification,
  persistence hooks and replay in the shared `runCapabilityAgent` loop. The
  Customer handler calls it directly and `runAdminAgent` is its alias; each
  retains its own permission-scoped registry and durable task adapter. Existing
  shared runtime/Customer/Admin suites and handler contracts cover the paths.
-  x] Carry the Customer server transcript anchor through local conversation
  persistence and scope transcript retrieval to the owned conversation. The
  additive forward migration and handler/client path are local-only; the
  migration and owner/conversation contract now pass in a minimal PGlite
  fixture, pending complete Supabase schema replay.
-  x] Carry Customer Agent task checkpoint ID/state through local conversation
  save/reopen, expose explicit resume/cancel controls, and forward a one-shot
  resume request bound to original task hash, branch and owned conversation.
  Refresh task state when a chat/app is reopened. Isolated server-backed
  verification remains.
-  x] Add Customer read-only task plan/step checkpoints, ownership and consent
  checks, cancellation, 120-second stale-run recovery with execution-generation
  fencing, and status readback. Memory opt-out clears server task rows. The
  Edge handler now schedules bounded execution with `EdgeRuntime.waitUntil`
  after the first plan checkpoint and atomically checkpoints the final answer
  and transcript under current consent. Migrations 315/316 and the Customer
  rollback-only SQL contracts pass in a minimal local PGlite fixture; complete
  Supabase schema replay and hosted runtime behavior are not verified.
-  x] Preserve a repeatable local PGlite contract runner at
  `tools/testing/assistant_pglite_contracts.ts`. It bootstraps only the
  required Supabase-compatible base objects and runs migrations 315–320 plus
  rollback-only SQL contracts; it is not full schema or hosted evidence.
-  x] Bind Customer recovery to the original owner-scoped transcript turn:
  retrieve recent turns, match the persisted request hash, and fail before
  inference when the original turn is unavailable. Preserve completed step
  identity across plan replay by rejecting tool/dependency changes for a
  completed checkpoint. Handler coverage and type-check pass; the SQL
  contract passes in a minimal local PGlite fixture, pending full Supabase
  schema replay.
-  x] Add permission-safe Customer background execution without delegating the
  caller JWT: after an owner-scoped plan checkpoint, the Edge runtime continues
  bounded read-only execution with the request's caller client, persists the
  final result under memory consent, and exposes it to the app's task refresh.
  Durable plan/step fencing covers worker termination. Local handler/Flutter
  coverage passes; no hosted runtime or isolated SQL execution is claimed.
-  x] Store Admin Agent final answer and bounded result cards in a
  generation-fenced, server-owned result checkpoint, and expose them through
  the owner-scoped run list and assistant task panel. The forward migration
  and narrow role/generation assertions pass in PGlite; complete Supabase
  schema and hosted verification remain.
-  x] Dispatch Admin runs whose initial persisted plan contains only read-only
  steps through Edge `waitUntil`, persist the final result under the task's
  lease generation, and refresh an open panel every five seconds while a run
  remains active (bounded to 90 seconds). Writes stay on their existing
  confirmation-gated lifecycle. Handler and panel coverage pass locally; the
  Admin result migration passes a narrow PGlite contract but not full schema
  or hosted verification.
-   ] Verify both assistants' background and resumed workflows in an isolated
  hosted environment. Customer and Admin Edge continuation remain subject to
  platform hard runtime limits; durable checkpoints remain the recovery path.
-   ] Demonstrate the four requested workflows with genuine Zurich identity,
  provider, scoped data, checkpoint and readback evidence in an isolated setup.

## Advanced Customer/Admin assistant upgrade · 2026-12-29

-  x] Record local multilingual E5 retrieval and inference timing against the
  standalone benchmark. Current host result is 22/31 top-1; cold initialization
  is 1,104.57 ms and p50/p95 inference is 4.32/8.58 ms across 93 calls. This
  is a measurement checkpoint only. Independent held-out recall quality,
  mobile runtime/footprint and app integration remain open.
-  x] Run a separate, previously unused 32-pair synthetic holdout twice against
  the frozen candidate. E5 scored 21/32 (65.63%) versus Jaccard 11/32; it
  scored 0/3 English-to-Arabic and 1/2 mixed-language cases. This fails the
  quality gate and rules out app integration for this candidate. The set is
  hand-authored and not independent user-data validation.
-  x] Compare a quantized multilingual MiniLM candidate against that same
  holdout without changing the fixture: 19/32 top-1 (59.38%) versus E5's
  21/32 and lexical Jaccard's 11/32. Mixed-language recall was 0/2. It fails
  the quality gate; do not integrate it.
-  x] Extend Admin private conversation recall with token-level full-text
  matching alongside trigram similarity. Owner scoping, current-conversation
  exclusion, and separation from shared learning remain intact. English and
  Arabic token-order cases passed in the minimal PGlite runner after migrations
  315–320. This remains lexical hybrid retrieval, not vector semantics.

-  x] Keep reviewed Customer coffee/help article answers on the local route
  when the answer explicitly carries grounding provenance; add a representative
  76-task routing regression fixture (59→5 model requests). This is not a
  held-out quality result and does not establish real-world call reduction.
-  x] Keep Admin's no-model route grounded: stable authored facts and approved
  article retrieval can bypass model generation, while operational data stays
  permission-scoped and product/customer state/actions stay on server flows.
  Repository integration is covered with a mocked authenticated session;
  offline-responder tests passed 41/41.
-  x] Refresh recency when an already-correct Customer learned intent is
  confirmed again, so active lessons survive the 300-entry FIFO bound. A
  storage-order regression verifies the refreshed lesson is retained and the
  next oldest entry is evicted. Near-duplicate lookup now chooses the strongest
  whole-sentence match and resolves ties in favor of the newest correction.
  Lessons expire after 180 days without confirmation, and legacy local rows
  migrate to timestamps. Customer learning tests passed 26/26 and targeted
  analysis found no issues.
-  x] Add four bilingual paraphrase probes for approved local coffee articles;
  fill two missing English cocoa/cold-extraction aliases exposed by the probes.
  Focused probes, the local-first suite (11/11), and analysis passed. This is a
  narrow regression check, not held-out semantic quality evidence.
-  x] Bound governed Customer memory retention: explicit facts expire after
  365 days, preferences/opinions after 180 days, and assumptions after 60 days;
  expired rows cannot be recalled and a service-only cleanup removes them.
  Personal model turns refresh the consented memory before using it, so an
  already-open screen cannot feed expired/deleted cached rows to inference.
  Flutter tests passed 29/29. The rollback-only PGlite contract verifies expiry,
  owner isolation, and cleanup authorization. Local-only, not full schema replay.
-  x] Add private Admin conversation recall from the current staff member's own
  saved turns. Keep it outside approved shared learning and verified tool
  context; label snippets as stale, untrusted history, exclude the current
  conversation, and cap recall at four turn pairs. The Edge Function suite
  passed 239/239, including the authenticated handler's exclusion argument,
  the 281-case Admin routing regression (458/458; 12.14 mean schemas), and a
  separate 27-prompt natural-language set (36/36 expected assignments). A rollback-only PGlite
  contract verified owner isolation and the RPC grant. Routing coverage is a
  static tool-selection measure, not live model accuracy.
-  x] Add Customer memory full-text plus trigram recall as a first hybrid
  retrieval increment. Migration 319 preserves owner/consent/expiry/secret
  controls; English and Arabic phrase-overlap PGlite cases and all four SQL contracts pass.
  This is lexical hybrid retrieval only, not embedding-based semantic memory.
-  x] Add a standalone, pinned ONNX embedding benchmark tool outside the app
  dependency graph. Its 31 position-balanced synthetic probes score 22/31
  top-1 versus 3/31 for token overlap; Arabic-only prompts score 4/7.
  `npm audit` is clean. This is a smoke benchmark, not
  held-out evidence or mobile performance evidence.
-   ] Integrate governed vector-semantic memory across Customer and Admin
  without mixing personal and approved shared knowledge. The current E5
  candidate failed the separate synthetic holdout; select and benchmark another
  Arabic-capable adapter on held-out cases before enabling downloads.
-  x] Evaluate Edge0 as an optional Admin inference provider against published
  platform/model capabilities and the current Windows device. The available
  8B/35B tiers are preview and multi-step tool use is not optimized; latest
  120B/145B Windows models require NVIDIA CUDA. No dependency or model was
  added. A local inference benchmark remains out of scope until compatible
  hardware/runtime and tool-use quality evidence are available.
-   ] Measure correctness, call rate, latency, storage and device cost on
  held-out Arabic/Egyptian/Saudi/English cases; only then assess the 70% target.

-  x] Inventory existing Customer/Admin assistant architecture, memory,
  learning, tools, and prior evidence; confirm Zurich as both apps' source
  default and anonymously check four Zurich Edge routes.
-  x] Retract a Customer's local learned intent after negative feedback,
  including near-identical replay; verify account isolation and Cubit flow
  with 21 focused tests.
-   ] Establish reviewed baseline cases and comparable p50/p95 response times
  before broad orchestration/model changes.
-   ] Obtain authenticated, read-only Zurich function/ledger/corpus/scheduler
  state; anonymous reachability cannot prove execution or learning status.
-   ] Extend bounded planning, tool verification, and resumable task execution
  using existing server task infrastructure; evaluate each new business tool
  against its real RPC, permission, preview, receipt, and audit contract.
-   ] Add governed conversation summaries and semantic memory with deletion,
  expiry, provenance, and account/branch isolation.
-  x] Run a local structural check of the 1,272 candidate file: all rows parse,
  meet the candidate/fixture contract, have non-empty expected steps, and have
  unique candidate keys and exact utterances. The 53 canonical scenarios have
  four generated variants across each of six dialect labels.
-   ] Semantically review candidate meaning and tool/argument correctness,
  then measure any published-example effectiveness against held-out cases
  before ingestion. Structural checks do not establish language quality.
-   ] Complete authorized background workflows, UI integration, performance
  comparison, security checks, isolated E2E verification, and release artifacts.

## Customer permissions, phone inputs, and navigation · 2026-12-29

-  x] Remove the duplicate first-launch location and push rationale dialogs;
  keep sequential native OS permission requests and use a new once-only marker
  so installations that skipped the previous explanations reach the native
  requests after upgrading. Keep standardized phone hints and reduced-motion
  route transitions.
-  x] Run focused permission, phone, navigation, and Google Sign-In regression
  coverage (106 tests); rerun the directly affected set after the last change
  (9 tests). Targeted analysis completed with no issues before the current
  rationale removal; the current edit has not been tested or analyzed.
-  x] Build and verify one signed Release APK at
  `.tmp/customer-permissions-phone-navigation-20261229/customer-release.apk`.
-  x] Recover the local release build from stale Gradle plugin compile jars
  with `flutter clean`, lockfile-enforced offline dependency resolution, and a
  clean `flutter build apk --release` (**293.6s**, **83.1 MB**). The future KGP
  compatibility warning for `flutter_image_compress_common` remains.
-   ] Verify first-launch grant, deny, and Settings-return behavior on an
  operational Android 13+ device. The existing emulator stalled and went
  offline; the fresh QA AVD also failed to boot.
-   ] Capture comparable Profile and Release route performance before/after
  metrics on a responsive device. The stalled emulator produced no valid
  baseline, so no performance improvement is claimed from measurements.
-   ] Verify the flow at runtime on iOS using an available iOS build host and
  device. Configuration was reviewed but could not be exercised on Windows.

## Current closeout

-  x] Open Zurich Supabase Auth provider and Zurich Google Cloud Branding,
  Audience and Clients in the existing native browser session. The old
  access-control deep link returns 404, but project/provider access works.
-  x] Add the signed-in owner Google account to Zurich's OAuth Testing
  audience; read back 1 listed test user.
-  x] Register the Google account on the Android emulator through Android's
  own UI; verify AccountManager reports one Google account. Credentials were
  not read or handled.
-  x] Diagnose the real native failure: Zurich Web server client causes Google
  Credential Manager `28444`; the legacy-project Web client reaches Zurich
  Auth and is rejected as an `Unacceptable audience` (HTTP 400). A fresh
  provider readback shows only Zurich Web saved; the earlier four-client
  readback was stale.
-  x] With the owner's action-time confirmation, save the legacy-project Web
  client as Zurich's second accepted audience and read back both IDs after a
  fresh navigation. Use it as Android's native server audience. Real emulator
  sign-in, signed-in Home/profile, session restoration after force-stop and
  logout passed. Play publication, public consent publication and iOS were
  not needed for this Android test.
-  x] Restore emulator display to its original 1344x2992, 480 dpi after the
  real native test. The temporary 720x1600, 280 dpi override relieved a
  System UI ANR and preserved emulator data.
-  x] Measure authenticated Zurich default and pinned-region search on the
  same workstation workload (three warmups, n=30); p95 improved
  **2445.6 → 632.9 ms** with identical response bodies. Ship the supported
  `forceFunctionRegion=eu-central-2` query parameter in the Customer app.
-  x] Measure current authenticated Admin dashboard/orders RPC p95 at 231.9/
  235.3 ms on workstation; overlap independent first-load order/branch reads.
  Do not infer a screen-level or physical-device before/after from RPCs.
-  x] Run focused Customer search tests (11/11), Admin Orders tests (14/14),
  and targeted analysis (no issues).
-  x] Remove the two temporary password-bearing Zurich test define files;
  preserve legitimate private configuration and backups.
-  x] Complete current Customer Web build, restage all three release outputs,
  verify AAB signature and Zurich-only configuration, and update manifest
  hashes. After the native Android fix, Customer AAB and Web were rebuilt and
  staged as `-v3` with new manifest values; unchanged Admin Web remains `-v2`.
-  x] Scan 10,424 Git-visible, log and staged-artifact files for the two
  temporary test passwords (including one PostgreSQL log read separately and
  AAB entries); zero matches. Record the result in the manifest.
-  x] Update the Google configuration record to the observed one-user Testing
  audience and the native Android result; focused configuration tests passed
  18/18.
-   ] For later public availability, obtain genuine homepage/privacy-policy
  URLs and Play App Signing SHA-1 after an app listing exists. Verify the
  legacy Google project's consent publishing/test-user status for Android's
  now-active Web client before serving users beyond the owner test account.
  Native iOS
  success needs the Zurich iOS client added to the provider's accepted IDs,
  a physical iOS build host/device, and Apple Pay registration.

## Previous final delivery closeout · 2026-12-29

-  x] Keep Android and iOS on native Google SDK flows, preserve package and
  signing keys, and keep Web on its supported PKCE flow.
-  x] Record existing Android OAuth client IDs that match the current local
  debug/release package and SHA-1 pairs; use the supported accepted-client-ID
  reuse path instead of requiring legacy-project edits.
-  x] Build the Android debug APK, observe Google's native sign-in UI, and
  verify cancellation returns to the app without creating a session.
-  x] Run the focused auth/platform/session regression set (92/92) and analyze
  the changed auth/configuration files (no issues).
-  x] Reject non-Zurich Supabase build overrides in Customer and Admin before
  any HTTP client is created; both targeted guard tests passed.
-  x] Run authenticated Customer Zurich sign-in/catalog read with Seoul
  blocked by the test proxy; zero Seoul host attempts were observed.
-  x] Run authenticated Admin Zurich staff/dashboard read with Seoul blocked
  by a dead local proxy; zero Seoul host attempts were observed, then sign out.
  Migration and server-independence work is closed.
-  x] Complete offline Profile route sweeps (Customer 53 routes, Admin 46)
  and record limitations and the measured optimization evidence. Customer
  Add Card raster p95 improved 118.291 to 58.810 ms; Product Details p50/p90
  improved with raster p95 flat.
-  x] Resolve the last Customer Product Details golden failure; its targeted
  Classic/Modern test passes 1/1. Admin full suite passed 1,977 tests with 5
  skips. Customer's single full run was 2,108 passed, 44 skipped, 1 failed
  before that targeted correction; no full suite was rerun.
-  x] Inspect the delivery golden differences and update only the reviewed
  product-detail and Admin delivery baselines; focused post-update tests pass.
-  x] Build the final signed Customer Android AAB and both Customer/Admin Web
  release bundles. Verify the AAB signature and production-key SHA-1, scan Web
  bundles for the Seoul project reference, and update the manifest.
-  x] The prior project-access/test-audience blocker was resolved through the
  existing native browser sessions. Current remaining steps are listed above.

Details and exact observed gates: `FINAL_SERVER_INDEPENDENCE_PERFORMANCE_20261228.md`.

## Historical migration backlog · superseded 2026-12-29

The dated entries below are retained as history. Their former cutover,
server-independence, and runtime-verification blockers are closed by the
completed delivery checkpoint above; they are not active work.

## Final application cutover · 2026-12-29

-  x] Permanently switch Customer and Admin application defaults and prepared
  production configuration to Zurich; keep Customer Live card/Mada disabled
  and development Moyasar sandbox configuration intact.
-  x] Activate the exact 14 prepared Zurich scheduled jobs after callable,
  Vault, endpoint, uniqueness, queue and disabled-payment-worker checks. Verify
  14/14 active, zero Seoul job commands, zero pending dispatch, and successful
  first due runs.
-  x] Verify authenticated Customer and Admin post-cutover smoke workflows,
  Zurich Firebase Android FCM delivery, Google Web OAuth client identity, and
  final build configuration.
-  x] Build signed Customer Android AAB, Customer Web release and Admin Web
  release. Record sizes and hashes in
  `.tmp/supabase-migration/final-release/manifest.json`. Do not publish.
-  x] Remove the unavailable Seoul design-image URL from both active Zurich
  design settings using the existing empty-image fallback; verify both values
  and record the guarded migration/rollback in the Zurich ledger.
-   ] Enable Moyasar Live card/Mada only after a valid authorized `pk_live_`
  key and Live provider configuration are supplied.
-   ] Complete Apple Pay verification on a physical iOS device with the
  registered merchant configuration. This does not block the Android/Web
  cutover completed above.

## Latest verified continuation · 2026-12-29

-  x] Applied `20261229103000_zurich_pre_cutover_service_routing` and
  `20261229104000_customer_profile_view_update_acl` to Zurich under the
  narrowly scoped owner-approved exception. The target, 594-entry ledger,
  captured affected configuration, inactive-job count, isolated forward and
  rollback rehearsal, and transactional postconditions were verified. The
  migrations and rollback arrays are recorded in the Zurich ledger.
-  x] Verify the changed Customer profile ACL through the authenticated
  Flutter repository on Zurich; update passed, branch/anonymous writes remain
  denied, and the session was signed out.
-  x] Compare the same public 20-product catalog request against existing
  frozen Seoul samples and a new Zurich run (100 each). Zurich p50/p95/p99:
  381.8/661.6/812.7 ms vs Seoul 1092.3/1700.1/1881.7 ms; payload is 4,831 B
  in both runs. Authenticated Customer and Admin repository timings are
  recorded in `docs/supabase-migration/ZURICH_APPLICATION_BENCHMARK_20261229.md`.
-  x] Stage Zurich Admin production build config and build the Admin web
  review bundle. Build the Customer web review bundle with Zurich and
  Moyasar disabled; preserve the Seoul `.env.production` files byte-for-byte.
-   ] Customer release config with online card/Mada requires an authorized
  `pk_live_` publishable key. The existing ignored Customer production env
  contains no valid `pk_live_` value. No Live provider setting or charge was
  touched; the safe review bundle keeps online Moyasar disabled.

-  x] Audit exact Seoul project-reference literals across application,
  database, functions, tests, tooling, documentation, and migration evidence;
  classify remaining live Zurich catalog references while preserving history
  and rollback material. Details:
  `docs/supabase-migration/SEOUL_REFERENCE_AUDIT_20261229.md`.
-  x] Resolve pg_net parity disposition without replay: 78 historical response
  rows are preserved in the archive, 10 Zurich responses remain within the
  six-hour live retention window, and the request queue is empty.
-  x] Diagnose `legacy_no_allocation` without changing financial history; the
  completed direct repository refund has its snapshot and financial rows but
  bypassed the UI refund-review/allocation-plan path.
-  x] Prepare, rollback-test, and apply in guarded transactions the
  service-routing correction (email/push endpoints, disabled Zurich-bound
  Moyasar worker dispatch, and Admin AI scheduler URL guard). Worker token
  hashes/timestamps were preserved. All 14 cron jobs remain inactive.
-  x] Identify the profile permission failure as missing authenticated column
  UPDATE grants on `public.profiles`; prepare and test the scoped ACL fix in
  isolation, apply it under the same owner-approved exception, and verify the
  authenticated Flutter repository write.
-  x] Apply the two scoped routing/profile corrections under the owner-approved
  exception and rerun affected live checks. Managed PITR/off-device recovery
  remains unverified, as explicitly accepted for these two changes only.
-  x] Re-read the Zurich migration ledger and compare both stored rollback
  statements with the exact captured pre-change settings, worker values,
  scheduler definition, and profile ACL state; all comparisons passed.
-  x] Resolve the two missing Zurich design-image object references. The
  source object was unavailable; remove its stale URL from active draft and
  published design settings so the app's existing empty-image fallback is
  used. The migration and exact rollback values are recorded.
-   ] Complete remaining authenticated Customer/Admin workflows and safely
  test the provider-backed behavior of the remaining Edge Functions. Do not
  repeat verified checkout/refund, profile, or isolated Deno checks. Actual
  Zurich Customer/Admin repository performance is measured; equivalent
  authenticated Seoul comparisons are unavailable under the source freeze.
-  x] After owner approval, switch both app defaults and production settings
  to Zurich, validate Firebase/OAuth configuration, activate the prepared
  14-job schedule, and build the final artifacts. See the final cutover
  section above.

-  x] Complete the authenticated Customer checkout against Zurich with the
  actual Flutter app and Moyasar Test Environment, including 3DS. The 12 SAR
  order was created and server-verified as paid.
-  x] Verify paid order visibility through the authenticated Admin app and
  complete its supported full-refund workflow. Zurich records now show the
  order cancelled/refunded, a captured transaction moved to refunded, and a
  succeeded 12 SAR refund. Moyasar Test Environment reports 1,200 minor units
  refunded. Payment/refund webhook receipts are processed and reconciliation
  verified with no duplicate attempts.
-  x] Diagnose `legacy_no_allocation` without changing audited financial rows;
  see the findings above.
-  x] Identify the `contact_phone` failure as missing authenticated column
  UPDATE grants on the security-invoker public view; prepare and test the
  scoped correction in isolation.
-   ] Continue remaining authenticated Customer/Admin workflows, live Edge
  Function behavior coverage, inactive 14-job/Vault activation readiness,
  provider configuration and actual Zurich-backed performance measurement.
  Keep provider/physical-device gates separate.
-  x] Remove temporary checkout/refund integration probes and the Admin
  runtime define file. Keep the paid/refunded order and associated financial
  rows as immutable audit evidence.

The latest successful checkout/refund must not be repeated unless a subsequent
fix changes the affected checkout or refund path. See `RESUME.md` for observed
IDs and command evidence.

## Verified continuation · 2026-12-28

-  x] Independently download and SHA-256 compare every frozen Seoul Storage
  object against Zurich: 18/18 exact, 3,918,077 bytes.
-  x] Create Zurich-only Customer/Admin test users, run authenticated
  Customer read and Admin staff-role checks, sign out, and remove all test
  users and test-generated rows.
-  x] Capture a fresh repeatable-read source snapshot and classify the
  observed project-bound Auth/runtime and managed timestamp differences;
  details are in `docs/supabase-migration/ZURICH_REMAINING_ACCEPTANCE_20261228.md`.
-  x] Run safe live Edge guards and complete Android profile route sweeps
  (Admin 46 routes; Customer 53). Provider-backed function workflows and
  physical iOS Apple Pay remain open.
-   ] Inspect Moyasar webhook settings after owner sign-in at the open account
  page. Do not register a Zurich endpoint until provider routing isolation is
  established; Seoul's verified endpoint must stay intact.

-  x] Owner approval for the final source freeze and Zurich data sync; Seoul
  database read-only default verified, all 14 pg_cron jobs inactive and
  preserved, pg_net queue empty, and source rows untouched.
-  x] Commit the consistent 12-table persistent delta to Zurich atomically;
  exact table-content verification passed, the existing Zurich Google link
  was retained, and all 529 foreign keys passed a read-only integrity check.
-  x] Classify project-bound Auth and Realtime runtime differences and managed
  migration timestamps; directly reread every frozen Seoul Storage object and
  compare its bytes to Zurich by SHA-256. See the continuation evidence.
-  x] Complete a fresh Google sign-in in the Zurich Customer web test app;
  verify the existing Google identity, profile, home/catalog and product
  search; restore the exact prior Auth redirect allow-list. Session refresh
  and logout remain untested.
-   ] Expand authenticated Customer/Admin testing beyond Zurich API/RPC smoke
  checks to complete app workflows. The temporary users were removed after
  the safe checks; no order or payment workflow was run.
-   ] Close the remaining database/runtime parity gate: the fresh snapshot
  covers 328 COPY tables / 11,327 rows and the 11 differences are classified,
  but pg_net content did not compare equal and needs a scoped disposition.
  Existing 12-table content and 529-FK evidence remains valid.
-   ] Exercise all safely testable Edge Function behaviors; 467 isolated unit
  tests, deployment status and two live GET probes do not prove 23/23 live
  functional parity. Keep external side effects disabled during rehearsal.
-   ] Complete safe Moyasar sandbox charge/refund and Apple Pay evidence;
  tokenization alone is insufficient. Keep Brevo sender-list REST 403
  documented; SMTP delivery passed.
-   ] Obtain separate approval for final application cutover after every
  parity and workflow gate passes. Preserve Seoul/backups; off-machine
  custody remains accepted risk, not a passed verification.

# Historical execution state · 2026-12-27 (superseded by blockers above)

-  x] Provision the Zurich Google Web client ID/secret from the private owner
  JSON; the provider handshake reaches Google's account flow.
-  x] Fix Customer web Google login to use Supabase PKCE while retaining
  native ID-token sign-in. Focused tests passed 20/20.
-   ] Owner completes Google consent. Verify callback, existing account
  linking, session restore and logout; remove the temporary local redirect and
  restore the previous Auth allow-list.
-   ] Complete all-table deterministic parity, Storage workflows, all 23
  Edge Function functional checks, authenticated Customer/Admin workflows and
  authenticated performance comparison; reuse unaffected prior evidence.
-   ] After separately approved source freeze/sync and final app switch,
  verify complete parity and smoke tests. Seoul and backups stay protected;
  off-machine backup custody remains an accepted risk.

# Zurich OAuth continuation · 2026-12-27

-   ] Owner performs the final OAuth client credential reset/creation in the
  authenticated Google Cloud UI (computer-use policy handoff); save the
  replacement JSON under `%USERPROFILE%/.supabase-migration-config/`. Use the
  existing `Zurich Supabase Auth` Web client; its callback is already correct.
-   ] Create/verify Zurich Android and iOS OAuth registrations for the recorded
  package, bundle, and signing fingerprints; then configure Zurich Supabase
  Google Auth and run an actual sign-in. Keep Seoul unchanged.
-   ] Complete authenticated Customer/Admin application workflows and
  workload performance comparison. Existing 100-sample network benchmark is
  already recorded and should not be repeated without a changed condition.
-   ] Preserve separate final-sync and app-switch approvals; off-machine
  backup custody remains an accepted, unverified risk.

# Zurich integration and switch gates · 2026-12-27

-  x] Configure Zurich Brevo Auth SMTP, verify SMTP TLS/Auth, find the real
  test email in the owner inbox, and confirm REST send accepted (HTTP 201).
-  x] Validate the Moyasar test key and perform/delete Mada save-only
  tokenization. Do not create payment/refund while the verified Seoul webhook
  is registered.
-  x] Fetch/verify/stage Zurich Firebase Android/iOS configs outside Git and
  deliver a real FCM notification to the Pixel 10 Pro XL emulator.
-  x] Compile both Flutter web apps with staged Zurich settings. Customer
  reached Welcome; Admin remains at its startup auth gate.
-   ] Owner accepts Google API services user-data policy and creates Auth
  branding; then create clients, register the Zurich callback, configure
  Supabase Google Auth, and test actual sign-in.
-   ] Restore valid Zurich E2E customer/admin access (four local candidates
  are absent), then test authenticated workflows.
-   ] Verify payment/refund/webhook flows without delivering sandbox events to
  Seoul; verify authenticated app performance and business workflows.
-   ] After separately approved source freeze, sync the final Seoul delta and
  verify parity, then request separate app-switch approval.
-   ] Off-machine recovery custody remains an explicitly accepted risk, not a
  completed verification.

# Zurich Firebase and switch gates · 2026-12-27

-  x] Save and project-validate a new Firebase service-account key outside Git.
-  x] Provision Zurich `FIREBASE_SERVICE_ACCOUNT` and verify secret digest
  read-back; mint a Google service-account OAuth token.
-  x] Run FCM `validate_only` with a synthetic invalid token; verify no message
  was delivered. This is not a device delivery test.
-  x] Run local Deno FCM and `send-push` suites (11/11 and 27/27).
-   ] Wire the downloaded Firebase client configs only after the separate app
  switch approval, then test token refresh and authenticated device delivery.
-   ] Finish Google OAuth, authenticated workflows, final source sync/parity,
  and request separate final application-switch approval.

# Supabase migration recovery gates · 2026-12-26

## Current Zurich rehearsal status · 2026-12-27

-  x] Atomic source-snapshot reconciliation for six durable tables; exact
  content dry-run reported zero residual differences.
-  x] Archive 4,592 current cron history rows and 78 current pg_net response
  rows in RLS-only destination archives; no scheduled or outbound work ran.
-  x] Restore normal trigger enforcement and verify 529/529 destination FKs.
-  x] Deploy all 23 Edge Functions from current Seoul CLI-downloaded source;
  confirm 49/49 source files and all 23 JWT settings match.
-  x] Configure the replacement Brevo REST key and verified source sender in
  Zurich; a test email was accepted and found in the authorized inbox. Existing
  templates remain unchanged.
-  x] Retrieve the existing Seoul Google OAuth client secret through the
  authorized read-only API and stage it in the private Zurich config; no remote
  Auth setting changed. Source and destination client ID sets match.
-   ] Add the Zurich callback to the existing Google Web OAuth client and
  enable/test Zurich Google Auth after account access is verified. Customer
  OAuth scopes are email/profile; Admin does not implement Google Sign-In.
-   ] Complete Firebase project access/service-account provisioning and the
  missing iOS Firebase registration/options; Web options remain placeholders.
-   ] Operator must sign in/authorize `ahmedshokry8001@gmail.com` in Google
  Cloud before the newly approved Firebase project can be created. Do not
  attempt old-project access again. Customer Android/iOS IDs are recorded in
  RESUME.md; token refresh is implemented/tested. Admin has no Firebase SDK.
-   ] Check old Brevo key dependencies before revocation. Configure a separate
  Zurich SMTP key for Supabase Auth; current SMTP AUTH fails 535 on both source
  and destination. The REST key cannot be used for SMTP.
-   ] Create Zurich-only Brevo SMTP key after action-time confirmation, stage
  in Zurich Auth and verify a real auth email through that route.
-  x] Validate/stage the Zurich Moyasar sandbox key and create/verify a
  destination test webhook; no payment or refund was created.
-   ] Verify payment/refund/wallet flows without simulating success. DB methods
  match Seoul; Apple Pay domain is absent and certificate is pending upload;
  Samsung Pay remains unverified.
-   ] Obtain Google Cloud/Firebase project access for the authorized account;
  current session reports no project access. Add callback, configure Firebase,
  then test real Zurich sign-in/notifications.
-   ] After an operator-approved Seoul write/worker freeze, rerun the atomic
  sync and full final parity, then run authenticated Zurich workflows and
  request separate application-switch approval.
-   ] Independent off-device backup custody remains an explicitly accepted
  risk; no verification has been completed.

-  x] Produce names-only 27-row Edge handoff with provider ownership, exact
  missing-value steps, deployed Function references and Brave Search ambiguity.
-  x] Prepare private outside-Git Zurich placeholders and a fail-closed
  read-only loader; require actual Connect host and verified TLS certificate.
-   ] Owner obtains an encrypted external backup medium and an independent
  passphrase vault/medium, then proves detached read-back of both. Neither is
  available yet.
-   ] Owner privately fills the seven initial Zurich fields; run read-only
  identity, extension and empty-project inventory checks only.

-  x] Verify complete shared-snapshot database/pg_net coverage and exact
  source archive contents; keep the source operational and unchanged.
-  x] Verify 18 Storage bytes, 23 Edge bodies, encrypted Vault root and project
  config; restore 32 roles/25 memberships exactly in an isolated fixture.
-  x] Build and verify the 117-file detached encrypted recovery set and
  portable key envelope using its copied toolkit.
-  x] Search authorized local private files for Edge values; escrow 10 exact
  digest matches and prepare the 17-value provider reprovision plan.
-  x] Prepare read-only Zurich extension, role, content, Storage and Edge
  comparators, app configuration staging and Arabic operator guide.
-   ] Operator exports the independent passphrase to encrypted external USB or
  a trusted password manager, reads it back and verifies the detached bundle.
-   ] Owner supplies an empty Zurich project and explicit permission before
  any destination write/data transfer; run full managed restore with all
  outbound effects disabled and prove component/security parity.
-   ] Capture a fresh final snapshot under a server-side source write fence,
  reconcile all post-snapshot changes/deletes, rehearse cutover and reverse
  rollback, then obtain separate cutover approval.

# In progress: Performance and Saudi region evaluation · 2026-12-26

See  PERFORMANCE_EXECUTION_20261226.md](PERFORMANCE_EXECUTION_20261226.md).
Cache, independent Admin order reads and lazy shell callbacks changed locally;
profile synthetic before/after evidence captured. Full suites and Jazan/
Riyadh/Jeddah region comparison are running. No production writes or migration.
Do not treat this checkpoint as completed acceptance.

# Task Backlog

## Personal bundle, QR closure and pickup queue · 2026-12-25

-  x] Remove green tint from saved bundle card and image placeholder.
-  x] Keep saved bundle as one visible cart row and preserve its bundle image.
-  x] Add spacing above the second published Home banner section.
-  x] Refresh subscription after pickup changes and close a consumed QR dialog.
-  x] Show pickup customer identity in Admin queue and include it in search.
-  x] Prepare kitchen queue read access in local migration.
-  x] Targeted Customer and Admin Flutter analysis passed.
-   ] Verify live QR closure, queue customer details, and kitchen visibility on a
  rebuilt customer/Admin session.
-   ] Verify Production recovery safeguards before any migration deployment.

## Personal bundle image, startup and permissions · 2026-12-25

-  x] Keep saved bundle art on cart addition and refresh its private URL when
  resolving a restored cart.
-  x] Remove remote design and permission-prompt waits from splash handover.
-  x] Run startup health and Supabase initialization concurrently; mark first
  permission requests complete only after both system calls return.
-   ] Verify first cold launch, Android permission acceptance, and personal
  bundle add/reopen on a customer Android build; no device check run.

## Profile photo refresh and product allergens · 2026-12-25

-  x] Make server-confirmed photo bytes visible independently of local cache writes.
-  x] Refresh profile photo after returning from edit profile without cancelling
  an active upload.
-  x] Place product allergens beside calories in product details.
-   ] Verify customer app on Android after rebuilding; no build/device check run.

## Subscription pickup accepts customer QR · 2026-12-25

-  x] Trace Admin Orders → Subscription pickups completion and customer QR.
-  x] Prepare atomic same-subscription QR verification/consumption migration.
-  x] Clarify the Admin code field; Admin pickup tests and customer QR tests pass.
-   ] Run the isolated SQL acceptance test; local Supabase/PostgreSQL tooling is
  unavailable in this workspace.
-   ] Verify Production target, ledger, backup, and recovery, then deploy only
  when recovery is proven. Current policy blocks applying the migration.

## Subscription pickup fulfilment · completed scope 2026-12-24

-  x] Remove top Payment description; preserve payment verification/recovery.
-  x] Read back686 SAR attempt captured/verified and subscription active.
-  x] Active-plan entry, eligible branch/products, quantities/notes, today from DB.
-  x] Durable submission/restart recovery; branch-race and partial-read protection.
-  x] Admin live Orders tab, independent open-count badge, scoped staff actions.
-  x] Private customer code; atomic reserve/use/release shared with existing QR.
-  x] Isolated malformed/authorization/financial-invariant and concurrency tests.
-  x] Exact empty recovery/reapply and populated recovery refusal proof.
-  x] Production target/ledger/backup/collision/dependency preflight and deployment.
-  x] Ledger586→587; exact new hashes/RLS/grants and unchanged old business rows.
-  x] Customer124/Admin41 tests, scoped analysis, Debug + Admin Web builds.
-  x] APKcb2f5ad5 installed; real selection3/branch change/cold reopen, no submission.
- Limits: actual handover/credit debit and push delivery not exercised on real
  customer data. Admin Web built locally, no public host changed. Existing design
  read timeout/Debug frame notices remain; historical full replay guard documented.

## Card sandbox rejection · 2026-12-24

-  x] Correlate exact686 SAR subscription, callback, webhook and transaction.
-  x] Confirm root cause: real card in sandbox, provider INVALID CARD OR NOT FOUND.
-  x] Explain sandbox before entry and localize the exact known rejection safely.
-  x] Keep canonical server status; centre explanation/retry and retain fresh intent.
-  x] Resume the existing unpaid subscription after leaving its declined payment.
-  x] Block duplicate navigation and stale/unpriced pending-subscription payment.
-  x] Fix test-exposed320px preview overflow;90 scoped tests and final analysis pass.
-  x] Final Debug29.1s build installed170dbfe4; old APK backed up.
-  x] Native installed same-row resume/form, correct686 SAR and sandbox notice.
-  x] Read back6c699daa captured/server-verified and subscription active during
  the subsequent pickup-request task. Old failed attempt preserved.

## Subscription/reservation top tabs · completed scope 2026-12-24

-  x] Match Orders header style through a shared token-based component.
-  x] Subscription Plans/Products/Previous and reservation/event-request panels.
-  x] Synchronize press/swipe, Arabic RTL, large text and kept scroll positions.
-  x] Preserve requests/actions; no reads on tab change or duplicate listeners.
-  x] Keep tab selection during subscription refresh and prior crash protection.
-  x] 38 tests, scoped analysis, Debug build/install and native EN/AR light checks.
-  x] Restore English/Light; preserve session and existing business records.
- Limit: live account has empty history/products/reservations/events; populated
  subscription fixtures tested locally. No iOS/dark native or release profiling.

## Settings, consistent empty pages and realtime crash · completed scope 2026-12-24

-  x] Centre Settings avatar/name metadata, retain photo actions/profile-edit form.
-  x] Neutral bordered preferences/shortcuts and neutral menu/section decorations.
-  x] Centre full empty message/action group for saved cards and comparable pages.
-  x] Small/expanded widths, RTL/dark and enlarged-text scrolling layout checks.
-  x] Fix Future-returning setState realtime refresh; test update/disposal/late callback.
-  x] Verify design timeout retains the last saved document after a late response.
-  x] Focused/broader tests, analysis/build/install and native5 subscription reentries.
-  x] Restore English/Light, leave Settings; no business/card/profile data edits.
- Observed limit:3 Debug skipped-frame messages remain. Do not label this task
  as a measured performance or hot-restart-speed fix; Profile tracing is separate.

## Customer branch/cart/pickup/coupon · scoped verification completed 2026-12-24

-  x] Reproduce ghost products after branchless clear/add and clear/reopen.
-  x] Exact cart intent, preparation-race and immediate startup-clear protection.
-  x] Nearest first use, saved/manual priority and account-scoped upgrade tests.
-  x] Reused coupon rejection/clear keeps authoritative quote/payment readiness.
-  x] Trace Admin pickup page/live tables; only configured periods, branch timezone.
-  x] Isolated SQL/capacity/date regression and exact restore/reapply; Production584→585.
-  x] 151 Flutter tests, final analysis/build/install and native cold/branch/slot checks.
-  x] Restore actual initial baseline: empty cart/Bathan, pending operations0.
- Configuration result: Abo has no saved pickup periods. Configure desired periods
  through Admin→Branches→Pickup schedule; do not invent/copy general hours.
- Limit: physical first-use GPS and fresh password entry were not repeated; use
  the report's exact observed acceptance scope.

## Customer cart mutation regression · completed scoped checks 2026-12-23

-  x] Reproduce loss of an unsent addition and an edit during server read.
-  x] Patch pending replay/restore ownership/local-edit fencing; 36 Cart tests.
-  x] Match screenshot time to Production 23514 unpriced-bundle failures.
-  x] Align cart upsert/inner reprice with existing automatic NULL bundle price
  contract; scoped backup, isolated tests and restore/reapply proof first.
-  x] Verify save-failure recovery and unknown-ack idempotency during reload.
-  x] Analyze/build/install preserving newer unrelated work and current cart.
-  x] Test actual additions/removals/quantity, reload/cold restore, branches,
  coupons and Popular; no order/payment. Do not claim complete stability early.
-   ] Separately inspect two nonblocking record_customer_event400 telemetry
  responses observed during removals; cart/quote/coupon calls succeeded.

See  current incident](CART_MUTATION_REGRESSION_20261223.md).

## Cold-start branch/coupon stress · in progress 2026-12-23

-  x] Reproduce/fix branch switch losing server-restored lines with missing or
  stale device cache; restore the original two-item cart through the app.
-  x] Complete three installed-binary cold rounds, six WELCOME applications,
  and Popular five-product/price checks; zero observed Retry/quote failure.
-  x] Reproduce/fix early Apply during snapshot/branch refresh; preserve strict
  revision checks, request ownership and bounded waiting; pass 151 tests.
-  x] Reproduce/fix cancellation when identical server lines reorder during
  an active coupon; retain real edit and revision fences.
-  x] Add one bounded startup probe retry after observed transient startup
  failure; retain persistent-failure/timeout UI; pass 158 scoped tests/build.
-   ] Install the complete Debug APK preserving session/data after analysis.
-   ] Finish three cold rounds with actual pretyped Apply/read overlap asserted
  in every round, reverse branch coupon, and Popular/prices.
-   ] Collect complete targeted analyzer outcome and document sampling limits.

See  the current stress evidence](CHECKOUT_BRANCH_STRESS_20261223.md).

## Checkout refresh / Popular · latest 2026-12-23

-  x] Reproduce the temporary failed quote during a real CartCubit reload.
-  x] Fence snapshot readiness before/during quote and preserve genuine retries.
-  x] Keep selected branch text during list refresh; show loading during cart read.
-  x] Separate global sales Popular from published featured content and hydrate
  complete products with the selected branch's prices.
-  x] Verify live all-channel ranking and five branch-priced products read-only.
-  x] Pass 191 scoped regressions, targeted analysis and Debug compilation.
-  x] Install preserving data and inspect Home/View more, Checkout entry and
  foreground resume during refresh, coupon and STC preparation without purchase.

See  exact reproduction and runtime evidence](CHECKOUT_REFRESH_POPULAR_20261223.md).

## Installed binary and payment preparation · latest 2026-12-23

-  x] Back up the prior APK; install updated Debug APK preserving app data.
-  x] Test new password login with direct user entry, authenticated Home and
  Auth HTTP 200; keep credentials out of tools/logs.
-  x] Cold launch the final installed binary twice and verify account, Home
  price 23 and retained two-item cart.
-  x] Verify branch picker, authoritative total 98 and WELCOME total 88.20.
-  x] Open the actual STC Pay form without sending OTP or payment requests.
-  x] Explain preparation failures and retain safe draft retry/diagnostics.
-  x] Correct payment text/preview overflows; pass 72 scoped tests, analysis
  and Debug build.
-   ] Complete isolated provider authorization, OTP/3DS and payment lifecycle;
  retain the authorized live-key configuration gate for production releases.

See  cold-start and payment evidence](PAYMENT_COLD_START_20261223.md).

## Actual Customer emulator recovery · latest 2026-12-23

-  x] Locate the user's Android emulator and load fixes into its existing app.
-  x] Separate missing branch/cart readiness from real quote failures.
-  x] Recover unavailable branch lists and fence stale branch loads/revisions.
-  x] Preserve branchless cart items when adopting the first server cart.
-  x] Verify Arabic/English branch actions and pass 127 scoped regressions.
-  x] Verify actual two-item total 98, WELCOME discount 9.80, total 88.20,
  enabled Continue and navigation to Payment Method; return without purchase.
-  x] Complete a Debug APK build; preserve the existing development session.
-   ] Configure the live Moyasar public key through the authorized process
  before production release packaging; do not substitute payment credentials.
-   ] Verify a new password login and isolated payment/provider lifecycle.

See  runtime findings and proof](CHECKOUT_EMULATOR_RECOVERY_20261223.md).

## Customer sign-in / PostgREST recovery · 2026-12-23

-  x] Correlate successful Auth with profile HTTP 503/504 and `PGRST003`.
-  x] Identify the exact looping native `40001` coupon backends and recover
  the API pool without restarting the project or touching financial records.
-  x] Verify scoped seven-function restore/reapply; deploy explicit conflict
  HTTP 409 envelopes while preserving installed-client error codes and ACLs.
-  x] Pass isolated conflict/checkout/financial/quota SQL suites and concurrency.
-  x] Use one bounded owner-scoped profile response; pass Auth tests and Debug build.
-   ] Confirm the user's actual login retry. Runtime window capture was blocked;
  no password was read or changed and no replacement app was installed.
-   ] Audit separate Admin native `40001` paths or plan a verified PostgREST
  upgrade; do not expand this Customer incident into an untested platform change.

See  the current incident report](AUTH_POOL_RECOVERY_20261223.md).

## Price-card, checkout and coupon recovery · 2026-12-23

-  x] Reproduce the live quote's artificial revision advance in isolation.
-  x] Preserve unchanged cart revisions, retain genuine conflict rejection,
  prove function recovery, and deploy/read back scoped migration `20261223132014`.
-  x] Remove redundant clean-cart hydration and cart/coupon Edge preflights;
  retain trusted database quotas and stale approval rejection.
-  x] Load complete featured cards independently; verify RTL/light/dark and
  enlarged-text skeleton states for strips and published grids.
-  x] Pass scoped Flutter/SQL/concurrency checks and Debug APK compilation.
-   ] Configure the authorized live Moyasar public key through the existing
  production configuration process, then build/run the new Customer version.
-   ] Verify authenticated customer/provider journeys on isolated staging;
  no real financial order was created in this task.

Evidence and remaining full-chain replay limitation:
 scoped recovery report](CHECKOUT_PRICING_RECOVERY_20261223.md).

Purchasing P0 work takes priority. Follow  the recovery checklist](PURCHASE_RECOVERY.md).

## Customer subscription summary Realtime continuation (2026-12-22)

-  x] Trace deployed plan/product subscription RPCs, source tables, grants,
  RLS policies and schema access. Private source tables include staff-facing
  policies, so publish owner-only revision signals instead of private rows.
-  x] Prepare a private owner revision table and public plan revision signal;
  add triggers for plan subscriptions, usage, recurring subscriptions, items
  and scheduled runs. Add only revision signals and catalog products to the
  publication.
-  x] Refresh the summary after channel join/reconnect, app resume, account
  changes and child-route return; pause the feed while a child page is open.
  Feed-plan and timeout tests passed **4/4**.
-  x] Targeted analysis found no issues. The migration passed in a fresh full
  ordered PostgreSQL 17.12 replay: **98/98 SQL contracts** and 12
  multi-session/rollback checks, with 0 failures.
-   ] Add live refresh to plan-detail and recurring-product subscription
  routes; test authenticated independent sessions and measure latency.

## Latest Customer stabilization verification (2026-12-22)

-  x] Rerun the full Customer suite after subscription summary feed changes:
  **1,995 passed, 44 skipped, 0 failed**, exit 0 in 42:57. Evidence summary:
  `.tmp/customer_full_suite_after_subscription_20261222_summary.txt`.
-  x] Recapture 54 routes, all 13 argument fixtures, in Arabic/English at phone
  and wide viewports: 216 images, 0 skipped, 0 render exceptions; 156 existing
  pixel mismatches and 60 missing baselines remain for review. Do not regenerate
  baselines automatically.
-  x] Replay current ordered migration chain on isolated PostgreSQL 17.12:
  591 versioned migrations, 98 SQL contracts, 12 concurrency/rollback checks,
  0 failures (captured hosted-state fixture enabled). 23 unversioned files are
  not in the CLI migration chain.
-  x] Run complete Admin suite: **2,226 passed, 5 skipped, 0 failed** and full
  Admin analysis clean. A separately enabled optional golden passed; four live
  Admin cases require isolated credentials/token.
-  x] Rerun the full Admin suite after the Admin AI capacity UI update: **2,225
  passed, 5 skipped, 4 test errors**, exit 1 after 843.8s. All Admin AI tests
  passed. Errors: one Delivery golden mismatch, two HR test compilation
  failures, and one compact RTL Settings overflow. Exact log:
  `app/admin_app/.tmp/admin_ai_capacity_ui_full_20261222_213842.jsonl`.
-  x] Run full Admin `flutter analyze --no-pub` after the same edits. It exited
  1 after 352.9s with 3 unused-import warnings in HR attendance/offboarding/
  payroll test files; targeted Admin AI analysis remains clean. Log:
  `app/admin_app/.tmp/admin_ai_capacity_ui_analyze_20261222_215547.log`.
-  x] Build Admin Web release after the AI Learning Center edits. Exit 0 after
  1,402.3s; Wasm dry run succeeded; no deployment. Log:
  `app/admin_app/.tmp/admin_ai_capacity_ui_web_build_20261222_220257.log`.
-  x] Run relevant Customer payment and account-deletion Edge tests (**60/60**)
  and `deno check` on **26** related files. The whole Deno tree remains blocked
  by a missing Admin AI worker module.
-  x] Finish Customer full analysis: no issues in 522.0s. Build one final
  Android Release APK in 179.8s, exit 0, size 86,649,500 bytes. KGP warning
  remains for `flutter_image_compress_common`.
-   ] Run final APK in an isolated emulator / sandbox. The only current
  emulator contains an active Customer app session, and a second read-only
  instance could not start while the original was writable.
-   ] Complete live Auth/Moyasar integration, Production recovery gate,
  route-to-data/security audit, visual theme/accessibility matrix, and
  representative-device performance measurements.

All older Customer counts and deployment statements below are historical and
superseded by this latest checkpoint.

## Customer order tracking Realtime continuation (2026-12-22)

-  x] Add one authenticated, order-ID filtered
  `orders.order_status_history` subscription; use existing owner RLS and
  authoritative history re-reads on changes,
  joins and reconnects. No SQL change or Production mutation was needed.
-  x] Fence overlapping history reads, retain prior successful history during
  refresh, clear it on account change, and dispose the feed with the tracking
  Cubit. Focused tracking tests passed **8/8**.
-  x] Targeted analysis of the feed, Cubit, page body and focused tests found
  no issues; see the verification matrix.
-   ] Verify an authenticated order status change and reconnect on an isolated
  environment; finish subscription/address route coverage, the remaining
  Customer/Admin destination data audit, and same-account cross-device checks.

## Customer shell Realtime continuation (2026-12-22)

-  x] Add targeted Customer shell feeds for Home, Categories, Cart, Favorites
  and Settings. Reconcile after Realtime joins/rejoins and selected branch or
  account changes; reload authoritative Cubit repositories after a debounced
  event burst.
-  x] Prepare RLS-checked publication membership for storefront/loyalty data,
  owner-scoped customer tables and branch/storefront/loyalty revision counters. Keep
  raw product stock inaccessible. Production was inspected read-only and not
  modified.
-  x] Pass focused feed/MainCubit tests **16/16** and lazy MainPage tests
  **3/3** (**19/19 combined**). Targeted analysis is recorded in the
  verification matrix.
-  x] Run the customer SQL scope contract in the full fresh local PostgreSQL
  17.12 replay. The current versioned migration chain and its SQL contracts
  pass; evidence is recorded in the latest Customer checkpoint above.
-  x] Add order tracking row invalidation and focused refresh/lifecycle tests;
  live integration remains open (see the latest section above).
-   ] Continue route-specific Realtime for subscription and address routes;
  finish the complete 46 Admin destination / 54 Customer route
  data audit and authenticated same-identity cross-device acceptance.
-   ] Measure live event-to-render latency, subscription count, request count,
  and reconnect recovery against an isolated backend. No live propagation
  measurement was made in this pass.

## HRMS final-execution checkpoint (2026-12-22)

-  x] Refresh the read-only Production ledger comparison: **532 rows**, two
  unnamed versions; **33** absent local HR version IDs, **27** remote-only HR
  migration names, and **4** same-name version mismatches. Fetch and search
  reachable `origin` history; the 27 missing migration sources were not found.
-  x] Replay the current local migration chain in isolated PostgreSQL 17.12:
  **591/591 migrations**, schema assertions passed, **98/98** SQL test files
  passed including **19/19 HR suites**. The latest captured-fixture replay's
  12 shared multi-session/rollback checks had 0 failures; HR concurrency
  previously passed **5/5**.
-  x] Build and replay the data-free Production-shaped HR schema fixture;
  apply 32 of 33 absent local HR IDs, preserving the semantic alias at local
  `314`. Verify 36 HR tables with RLS and exact **22/22** local repository RPC
  signatures. The connected Production catalog still has none of the 22 names.
-  x] Record the blocked deployment manifest at
  `docs/hr/HR_DEPLOYMENT_MANIFEST_BLOCKED.md`, including migration drift,
  prerequisite gates and safe execution order. No Production deployment was
  authorized or attempted.
-  x] Run complete Admin verification: **1,946 passed, 5 skipped, 0 failed**;
  analysis clean in **136.7s**; Web release build passed in **215.3s**.
-   ] Reconcile original source for **27** remote-only HR migration names and
  **4** same-name version mismatches before any hosted migration; Production
  ledger has **531** rows including two unnamed versions.
-   ] Obtain an independent Supabase development target and verify backup
  recovery before Production writes. Keep the current Production project
  read-only until explicit scoped authorization is provided.
-   ] Complete the remaining locally verifiable HR action-to-repository/RPC/
  permission map and compact/accessibility review across the existing 12
  destinations. Do not count external Auth, Storage, policy or recovery gates
  as complete based on local tests.
-   ] Complete real restricted Auth and private Storage HTTP/signed URL tests,
  exhaustive role/branch authorization, responsive/accessibility review,
  sourced reporting/alerts, and approved company/legal policy decisions.
-   ] Production readiness remains **NO-GO**; see
  `docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md` for the complete 12-destination and
  32-requirement disposition.

## Customer final stabilization checkpoint (2026-12-22)

-  x] Run the final serial Customer suite: **1,978 passed, 44 skipped, 0
  failed**, exit 0, zero error events. The 44 skips are isolated-backend/Auth
  integration cases without test credentials/schema plus one web-only image
  test on VM. Full report: `.tmp/customer_full_suite_20261222_verified.jsonl`.
-  x] Run root `flutter analyze --no-pub`: no issues, 349.2s.
-  x] Build one Android Release APK after the final Customer verification:
  exit 0 in 254.5s, 86,567,580 bytes at
  `build/app/outputs/flutter-apk/app-release.apk`. A non-fatal future KGP
  compatibility warning remains for `flutter_image_compress_common`.
-  x] Capture all 53 customer destinations (13 argument fixtures) at Arabic /
  English and phone / wide sizes: 212 captures, zero skipped routes, zero
  render exceptions. Preserve existing golden files; differences need visual
  acceptance and should not be auto-blessed.
-  x] Fix preview route access, repository construction before Supabase
  initialization, and reservation concurrent-read error observation. Focused
  startup/repository/reservation checks pass 13/13; preview/auth, subscription,
  map and tab checks pass 24/24.
-   ] Complete authenticated Customer integration, Moyasar sandbox and webhook
  recovery; credentials and isolated Auth environment are unavailable. Keep
  Production read-only until the backup/restore safeguards in AGENTS.md are
  met. No Customer production migration/deployment occurred.
-   ] Finish full route-to-data/security trace, dark and enlarged-text visual
  matrix, golden difference decisions, representative-device performance
  measurement and same-identity cross-device check.
-  x] Local SQL replay evidence: PostgreSQL 17.12, 583 migration files, 91
  behavior contracts, 10 concurrency suites, zero failures. This is not a
  Production deployment or full current 609-file chain rehearsal.
-  x] Customer/Moyasar and related Deno tests observed: 459/459. Whole-tree
  Deno test/type-check remains blocked by unrelated Admin AI worker imports of
  missing `worker.ts`; record this as a separate blocker.

The Customer checkpoint above supersedes older Customer test, route-capture,
SQL replay and APK measurements retained in dated entries below.

## Admin AI capacity continuation (2026-12-22)

-  x] Apply and verify `20261222165009_admin_ai_learning_index_capacity` in
  the authorized Production project. The stored normalized text column is
  removed; candidate/duplicate search uses GiST trigram and published retrieval
  uses a partial full-text GIN index. The hosted ledger and RPC ACLs were
  rechecked.
-  x] Pass the rollback-only forward contract on the local PostgreSQL 17.12
  clone for index shape, candidate search, duplicate lookup, published
  retrieval, and authenticated/anonymous RPC access.
-  x] Recheck Production after DDL: 0 jobs, 0 scenarios, 0 utterances, scheduler
  disabled, no dispatcher Cron row, and database size 46,675,635 bytes.
-  x] Add a local post-ingest database-size fence. A page that exceeds the cap
  rolls back atomically, pauses its job, clears its lease, disables dispatch
  and invalidates the current dispatcher lease. The worker returns the paused
  result without counting or yielding the rolled-back page.
-  x] Run a fresh 591-file migration replay with captured hosted-state
  fixtures; schema assertions, both Admin AI learning SQL behavior contracts,
  dispatcher two-session lease test and shared concurrency checks passed with
  0 failures. Deno passed 233/233 and configured `deno check` passed.
-   ] Reconcile the hosted migration ledger before deploying the local fence:
  local `20261222170000_delivery_branch_revision_invalidation.sql` is earlier
  and absent from the hosted ledger. Do not bundle this unrelated Delivery
  migration into the scoped Admin AI deployment.
-   ] Revise the 1.2M ingestion/capacity design. The measured 10K candidate
  fixture used 11,583,488 bytes; 1.2M projects to ~1.39 GB before published
  full-text overhead, above the current 450 MiB dispatch guard. Do not start
  Production ingestion until a capacity-safe design and measured throughput
  are established.
-  x] Make the Learning Center show the server-reported capacity pause, explain
  that only the final page rolled back, block creation/run/retry/resume while
  preserving cancellation, and provide a bounded editor for the existing
  resource-limit RPC. Targeted widget suite: **7/7 passed**; targeted analysis
  found no issues.
-   ] Complete authenticated Learning Center/job/receipt verification through
  the UI. The user requested no device control; do not claim the UI-to-database
  path is verified or create a Production generation job in this pass.

## Admin AI Learning dispatcher continuation (2026-12-22)

-  x] Add durable Cron/Net dispatch, single-flight global lease, per-job
  fenced lease, heartbeat, bounded page count, retry classification, safe
  yield/recovery, scheduler toggles/limits/status, and database-size guard.
-  x] Pin scheduled requests to the verified Supabase project; keep the URL,
  public API key, and random internal dispatch credential in Vault. Verify
  dispatcher credential via service-role-only RPC before claiming work.
-  x] Deploy worker v3 with JWT verification and dispatcher v1 with
  application-level Vault-token authentication. Verify both endpoints reject
  unauthenticated probes with 401.
-  x] Preserve Production at zero jobs/scenarios/utterances, disabled schedule,
  no Cron entry and no dispatcher secret names. Latest readback: database size
  46,683,827 bytes.
-   ] Verify Learning Center live status, schedule enable/disable, one test job,
  server receipts and stored candidate readback. The user reports authenticated
  Admin windows but has requested no device control, so no UI test was run.
-   ] Measure dispatch throughput, capacity behavior and retry/recovery under
  a representative corpus. The local SQL fence contract passed; Production
  still has only the pre-dispatch guard until migration history is reconciled.
-   ] Reach 1.2M quality-reviewed unique examples and complete held-out
  baseline-versus-learning evaluation. Current 1,272 rows are local synthetic
  candidates only and are not Production learning evidence.
-   ] Implement semantic conversation summaries, persistent entity context,
  correction capture/review, and user-controlled expiry/deletion; separately
  complete provider streaming/routing, privacy and spend acceptance.

Current evidence and exact production state are recorded in
`docs/ai-agent/AI_LEARNING_CENTER_STATUS.md` and
`docs/autonomous/VERIFICATION_MATRIX.md`.

## Latest ecosystem audit continuation (2026-12-22)

-  x] Trace the Admin Dashboard and Customer Categories tab; add partial
  source/scope/freshness traces for Products, Categories, Branches, Delivery
  Zones, Delivery Management, Inventory and Stock Movements.
-  x] Add local Catalog/Branch Realtime dependencies and retained-page refresh
  on reentry/resume. Inventory and Stock Movements now surface summary-read
  failures and hide summary cards until the first successful read.
-  x] Reject malformed Catalog, Branch and Inventory RPC envelopes/rows rather
  than converting missing data into empty lists or zero metrics. The focused
  RPC shape suite passed 6/6 after the final nested-row checks.
-  x] Remove the production Customer Assistant's hardcoded product recipes
  and canned answers for changing shop policies. Use current catalogue rows
  for product claims and require a typed server article for policy answers.
-  x] Refresh Customer Home's existing `HomeCubit` when returning to that tab
  or resuming the app while Home is visible. Shell lifecycle tests passed
  10/10; final Customer suite passed 1,965, skipped 44, failed 0.
-  x] Extend refresh to all five Customer shell tabs; guard invalid indices,
  report callback errors and coalesce overlap to one trailing read. Share
  CurrentUser state between Home and Settings and share Cart startup/shell reads
  for the same account/branch. Focused shell/profile/cart race tests pass; the
  latest full Customer run passed 1,972, skipped 44, failed 0.
-  x] Reject missing or malformed Delivery Center and staff-candidate RPC
  sections, rows, financial values and representative workload fields instead
  of silently rendering empty queues or zero totals. The final full Admin
  suite passed 1,933, skipped 5, failed 0; analysis found no issues in 93.9s.
-  x] Add Delivery Center visibility, resume and reconnect reloads; validate
  successful write envelopes and authoritative cash receipt values, accept the
  cash RPC's exact duplicate receipt result, and re-read after ambiguous errors.
-  x] Prepare a branch-only Delivery Realtime revision table with RLS and
  triggers for all six delivery mutation tables. The SQL scope contract passed
  in a clean PostgreSQL 17.12 replay. Production is unchanged; the local feed
  migration has not been deployed.
-  x] Prepare a permission-scoped Inventory Realtime revision table for global
  material/category edits and branch stock/movement edits. Inventory pages
  listen only while visible, and reconnect recovery uses a debounced
  authoritative read. Its SQL contract passed in an isolated replay.
-  x] Add Catalog Realtime invalidation for products, categories, images,
  branch prices, bundles and option-group dependencies. Keep raw branch stock
  private and publish only an RLS/permission/branch-scoped revision counter.
  The Catalog SQL contract passed in a fresh 588-migration captured-state
  replay; no Production migration was applied.
-  x] Keep first-join reconciliation enabled so a mutation between the page's
  initial read and Realtime subscription cannot be missed. The shared feed
  unit test still covers opt-out behavior for callers that guarantee a read
  after join.
-  x] Normalize nondeterministic RenderObject IDs in route-capture audit
  output so preview errors can be compared across runs.
-  x] Rerun the route capture after normalization: **54/54 route classes**,
  all 13 argument fixtures, 0 skipped and 0 render exceptions. Raw
  `Render...#<id>` values are absent. Existing visual baselines still have 156
  pixel differences, and 60 captured images have no baseline; do not bless
  these automatically.
-  x] Run final Customer suite, analysis and supported local release builds:
  1,965 passed / 44 skipped; analysis clean in 110.2s; Web Release 93.5s;
  Android APK 82.5 MB (165.9s); Windows Release 116.0s. Final Admin Windows
  Release passed in 94.6s. macOS/iOS native builds need a macOS/Xcode host.
-  x] Prepare scoped server wrappers for the Production Branch RPCs and retain
  the deployed delivery-zone UUID/text return types; hide global branch create
  from branch-scoped managers. The branch SQL fixture is written but unrun.
-  x] Re-run final Admin analysis and release builds after Delivery validation:
  analysis found no issues in 93.9s; Web Release passed in 99.6s with Wasm dry
  run, standard Android Release APK passed at 107.7 MB (Gradle assembleRelease
  22.0s), and Windows Release passed in 94.6s. The earlier `--no-pub` APK
  attempt failed on generated `integration_test` registration; the standard
  build regenerated the plugin registrant and passed.
-   ] Continue tracing the 36 untouched Admin destinations and 51 pending
  Customer route classes. Cart, Favorites and Settings now have partial shell
  refresh/ownership traces but still need complete screen and server contract
  audits.
-   ] Repeat authenticated, same-user desktop/tablet checks in an isolated
  backend.
-   ] Add a safe live signal for remaining staff/permission sources that cannot
  currently be subscribed to under authenticated table grants. Inventory
  revision invalidation is prepared locally but still needs isolated replay.
-  x] Finish the full Admin suite and analyzer after the Catalog feed change:
  **1,946 passed / 5 skipped / 0 failures observed**; analysis found no issues
  in 177.8s. The latest focused Admin batch passed 68 tests. Customer is
  complete at 1,972 passed / 44 skipped / 0 failed.

## Admin Dashboard and ecosystem consistency (2026-12-22)

-  x] Trace the Admin Dashboard server RPC, repository, state, branch/role
  checks, responsive shell path, resume behavior, and live dependencies. The
  same Dashboard widget/Cubit/Repository path is used at desktop and compact
  widths.
-  x] Compare the deployed RPC inputs with the Production Realtime
  publication. The feed missed `orders.order_items`, `identity.profiles`,
  `catalog.products` and `core.branches`, so those metrics could remain stale
  on an open device.
-  x] Add those four tables to the local forward migration and list all six
  dashboard dependencies in the feed. The local PostgreSQL 17.12 contract
  passes; no Production migration was applied.
-  x] Add a desktop-to-800 dp widget resize regression. Dashboard Cubit/layout
  tests pass **42/42**; targeted analysis reports no issues.
-  x] Re-run full workspace checks in this continuation: Customer suite
  **1,958 passed / 44 skipped / 0 failed** on the final serial JSON run; Admin
  suite **1,929 passed / 5 skipped / 0 failed** after Inventory and Stock
  Movements updates. Full Customer/Admin analysis
  passed before the final Customer refresh wiring; targeted analysis of the
  four changed Customer files passed afterward. Customer and Admin Web release
  builds passed with Wasm dry runs; Customer Android APK passed after normal
  release plugin regeneration (82.6 MB).
-  x] Record exact route discovery: **46 Admin destinations** and **54
  Customer route classes**, all mapped to a builder/router reference. Start
  the full per-screen data/cache/permission matrix in
  `docs/autonomous/ECOSYSTEM_DATA_COVERAGE.md`. Dashboard and Categories are
  traced; seven other Admin destinations now have partial traces, with 38
  untouched Admin destinations, 54 Customer route classes, and four other
  shell tabs remaining.
-  x] Recheck Production public views, exposed RPCs, table grants/RLS, Storage
  policies, and the Data API schema list read-only. Security Advisor reports
  the `public.bundles` view, 11 anonymous-executable exposed SECURITY DEFINER
  RPCs, disabled leaked-password protection, and five mutable-search-path
  functions. Eight RPCs have reviewed public intent; three confirmed defects
  have local privilege fixes and contracts.
-   ] Run two isolated authenticated Admin sessions with identical identity,
  permissions, branch and filters, then record actual Dashboard values and
  propagation timing. Branch creation was approved but blocked because the
  authorized project is Free; Pro or a separate isolated Supabase project with
  synthetic Auth identities is required.
-   ] Complete the source/cache/invalidation/Realtime/permission/branch/platform
  trace for 38 untouched Admin destinations, seven partially traced Admin routes,
  and 54 Customer routes.
-  x] Resolve the 46 full Admin suite failures caused by `showAppToast`
  assuming a globally installed `ToastificationWrapper` in isolated widget
  harnesses. The adapter now uses a route overlay when the wrapper exists and
  falls back to the native SnackBar when it does not. The toast-fix checkpoint
  passed 1,905, skipped 5 and failed 0; the later self-service follow-up passed
  1,913, skipped 5 and failed 0.
-   ] Complete cross-account, cross-branch, reconnect and concurrency
  acceptance on a genuinely isolated authenticated backend; measure actual
  device performance. Hosted branch creation is blocked by the project's
  Free plan, and Production backup/restore recovery is unverified.
-   ] Keep hosted security and Realtime migrations blocked until verified
  Production backup and restore recovery evidence exists.

## Customer stabilization follow-up (2026-12-22)

-  x] Reconcile the old coupon quote diagnosis with the current remote
  function body. The prior `v.discount` SQL-scope fix is recorded in project
  history; read-only logs now correlate the seven pre-fix 404s with PostgreSQL
  `42P01: missing FROM-clause entry for table "v"` at 17:07 UTC. After the
  already-recorded Production correction, available logs show no quote 404s.
-  x] Replace the mutating `STABLE` coupon breakdown with an owner-scoped,
  read-only cart snapshot lookup; extend the rollback-only SQL regression.
  Synthetic PostgreSQL 17.12 verification returned the line discount without
  changing cart revision.
-  x] Add a rollback-only pickup day/slot regression for the `slot_start`
  ambiguity; synthetic PostgreSQL 17.12 verification passed with the existing
  local fix.
-  x] Fix the missing shared-button import found by the first Customer suite
  attempt in `CategoriesStaleNotice`; wire a fresh read on Categories tab
  activation/reselection and selected-tab app resume. The final full Customer
  suite passed 1,958, skipped 44 and failed 0. Root analysis passed before this
  last wiring; targeted analysis of the four changed Customer files passed
  afterward.
-  x] Stop the Categories cache from serving product prices, discounts, bundle
  prices, or availability from disk. Legacy cache envelopes are scrubbed to
  category labels, live commercial data is shown only after Supabase returns,
  and stale/error state has Arabic and English retry UI.
-  x] Finish the isolated 576-file migration replay: all listed behavior and
  concurrency checks passed with 0 failures. This remains local evidence, not
  Production compatibility proof.
-  x] Re-run the full Customer suite after the category and tab-refresh fixes:
  **1,958 passed, 44 skipped, 0 failed** on the final serial JSON run. The
  earlier compact run had two failures that did not reproduce in the final
  full JSON run; both affected files also passed together (20/20). Root full
  analysis passed before the last tab-refresh wiring, and targeted analysis of
  the four changed Customer files passed afterward.
-  x] Build Android Release after lockfile-enforced package resolution:
  current `flutter build apk --release` succeeded in 182.5s and produced an
  82.6 MB APK. The initial `--no-pub` attempt reused a development plugin
  registrant; the normal release build regenerated it without
  `integration_test`. Current Customer and Admin Web release builds also
  passed with Wasm dry runs.
-   ] Review the remaining Customer route screenshot differences: 40 static
  routes rendered at Arabic/English and phone/wide sizes; 11 matched existing
  baselines, 29 differ. Ten argument-based routes and three map/backend-bound
  routes remain outside this offline preview audit.
-   ] Correlate the single post-fix quote HTTP 400 with its sanitized request
  contract and SQL/domain result. The seven historical 404s are now attributed
  to the old `v.discount` alias and were followed by the Production correction.
-  x] Run the local `public.bundles` and customer RPC privilege contracts on
  isolated PostgreSQL 17.12; both passed. Production remediation remains
  blocked behind verified backup and restore safeguards.
-   ] Run Moyasar Edge tests/type checks after a supported Deno runtime is
  available; then use sandbox credentials for payment and webhook scenarios.
-   ] Capture representative-device cold/warm startup, first screen, bundle
  image, quote latency, request counts, and frame/memory traces before claiming
  a performance improvement. Complete an authenticated isolated customer
  journey and non-Web release builds; current Customer and Admin Web release
  builds passed with Wasm dry runs.

## P0 — Security and data integrity

-  x] Prepare the forward-only local migration making `public.bundles` a
  `security_invoker` view and restricting anon to SELECT; its SQL contract and
  prior isolated PostgreSQL pass already exist. The hosted migration is absent.
-   ] Verify restore/recovery and migration provenance, then evaluate the
  already-prepared view fix for a separately scoped hosted application.
-   ] Finish review of the 11 anonymous SECURITY DEFINER function advisories
  against intended public contracts; verify each return shape and permission
  boundary. Three confirmed defects are customer-memory recall, customer-memory
  write, and aggregate coupon availability; their local revoke migration and
  privilege contract passed, but hosted ACLs remain exposed.
-   ] Reconcile RLS, storage, RPC grants, Edge authentication and branch/customer
  isolation using current evidence.

## P1 — Release blockers

-  x] Reproduce and resolve the Admin suite failures. Full run passed 1,831
  tests, skipped 5, and failed 0. Reviewed delivery/shared golden changes and
  fixed the delivery golden scroll-state leak with a distinct harness key.
-  x] Rerun the full Customer suite serially after the final test fixes. The
  latest run passed 1,921, skipped 44 and failed 0. Profile-form tests now scroll
  to actions below the fold, the shared auth skip target is located through its
  Material button, and coupon tests match the in-flight duplicate guard.
  Checkout quote refresh, bundle RPC contracts, screen audit handling, image
  fallback, locale direction, preview registration, loyalty snapshots and
  splash isolation have focused coverage.
-  x] Customer library and touched Customer test files analyze with no issues
  in 62.3s. A later root-wide analyzer invocation reported one duplicate import
  in the Admin payroll page, outside the Customer scope.
-  x] Re-run the full Customer suite after the Toastification test harness
  fixes and reviewed Arabic product-card goldens. The final serial run passed
  2,266, skipped 44 and failed none. Full Customer analysis found no issues.
  The 40-route capture had no render exceptions, with 29 golden differences;
  keep the broader route baselines open for review instead of updating them in
  bulk.
-  x] Implement a separately gated AI evaluation route using a second
  short-lived synthetic non-staff Auth JWT for scoped RPCs while retaining
  operator authorization; 214 selected Deno tests and Edge type checking pass.
  Actual scoped SQL RPCs also pass a local PostgreSQL 17.12 contract under
  simulated request claims for branch/capability, customer/admin, expiry,
  disabled-identity, and cleanup cases. Genuine GoTrue sessions, hosted Edge
  calls, and provider acceptance remain blocked.
-   ] Prepare a repeatable Auth provisioning and cleanup runner; live identity
  checks remain blocked by missing project-scoped Auth Admin access.
-   ] Verify provider/model/cost control without exposing credentials or making
  a paid request; remain blocked until the effective hosted gate is evidenced.
-  x] Preserve bounded task metadata through the staff conversation-save RPC,
  expose the detailed bilingual task inspector, and serialize overlapping
  history restores. The rollback-only local PostgreSQL 17.12 contract checks
  grants, cross-staff isolation, task capture, and unknown-field removal; the
  focused Admin assistant panel suite passes 34 tests. Hosted persistence and
  end-to-end hosted verification remain open.
-  x] Add server-authoritative lifecycle rows for confirmation-gated write
  previews. Start is staff/conversation/session/permission/branch scoped and
  idempotent; verified receipts complete the task; cancellation revokes an
  unconsumed preview; stale previews expire; consumed actions can recover a
  receipt without re-running the business operation. Wire the Edge write tools
  and local catalog/category/coupon route. Local PostgreSQL 17.12 rollback
  contracts pass for order and banner recovery, replay, cancellation and
  cross-staff isolation. The saved server task list and safe recovery/cancel
  actions are surfaced separately from client-reported conversation traces.
  The migration remains local; genuine Auth and UI-to-hosted-DB acceptance are
  blocked.
-  x] Add service-role-only checkpoints for each Edge Agent plan batch and
  tool step. Persist only tool names, dependencies, state, bounded error codes,
  and result hashes; the Edge must save the start checkpoint before a tool
  call. SQL rejects early dependency execution, conflicting replays, and
  replay of completed steps/write previews. A verified action receipt
  completes its linked write step. Admin Workspace and AI Control Center read
  these rows separately from client-reported traces. Loopback PostgreSQL
  checkpoint/receipt-link contracts, workflow Deno tests/type check, and 60
  focused Flutter tests pass. The migration is local only.
-  x] Add owner-scoped cancellation for durable Agent task runs. It refuses
  cancellation while a recent tool call is active or when a consumed/missing
  preview needs receipt recovery, revokes unconsumed linked action previews through
  the existing lifecycle, closes stale steps after the bounded Edge deadline,
  and records staff ID/time/reason. The workspace action, Control Center
  cancellation count, owner denial, stale-step handling and repeated cancel
  are covered by local Flutter and rollback-only SQL contracts. The migration
  remains local only.
-  x] Resume fully checkpointed read-only plans across Edge invocations from
  the original saved user turn. The server revalidates owner, message
  ordinal/hash and exact registered tool/dependency metadata, then reruns
  authorized reads to rebuild current context. Result payloads and arguments
  remain omitted; attempt history records only status/hash metadata. The UI
  surfaces resume separately from run cancellation. Local PostgreSQL resume
  and attempt-history contracts, 218 Deno tests/type check, and 114 Admin
  assistant/AI knowledge Flutter tests plus targeted analysis pass. Write
  plans remain on explicit confirmation and receipt recovery;
  automatic background queue execution is not implemented.
-  x] Add run leases and fencing for Edge Agent checkpoints. Service-side
  leases last 90 seconds, renew every 25 seconds, store token hashes only,
  increment a fencing generation on read-only recovery, cap total lease claims
  (including the initial claim) at five, and cap each read step at three starts. Lease release is best effort;
  cancellation clears the active lease. A real loopback PostgreSQL multi-session
  contract passes lease contention and both confirmation/cancellation race
  orders. A consumed or missing preview now fails closed and requires receipt
  recovery. Rollback-only SQL contracts also reject late checkpoints from a
  cancelled or superseded worker. Hosted behavior remains unverified.
-  x] Automatically recover one stale read-only run when a staff member
  restores its conversation. The UI requires a 120-second server-reported
  inactivity window and rejects any plan with an incomplete write-preview
  step; the database still validates the lease, owner, saved-turn hash and
  current permissions. Current focused Admin AI/knowledge tests pass 114/114.
-   ] Implement durable background dispatch and worker recovery for safe
  read-only plans. Current execution is still request-bound to an Edge call;
  automatic resume begins only when the user restores the workspace, and no
  queue/scheduler starts work after the request process exits.
-  x] Add the read-only aggregate HR workforce tool through the existing
  `admin_hr_dashboard` RPC. It requires `hr.employee.read`, sends no model-
  selected branch ID, and strips every non-headcount field. Workflow Deno
  checks, targeted Flutter tests/analyzer, and the local SQL permission
  contract passed. Hosted use is not verified.
-   ] Use `docs/ai-agent/AI_ISOLATED_E2E_ENVIRONMENT.md` to bring up an isolated
  Supabase Auth/Postgres/Edge environment and run genuine JWT-to-RPC scenarios.
  Docker and project-scoped Auth Admin access are missing here; this does not
  block unrelated local assistant work.

## Admin Dashboard sales refresh (2026-12-21)

-  x] Verify production read-only: two completed paid Bathan orders total SAR
  23.00; the owner-scoped dashboard RPC returns both orders and the same sales.
-  x] Refresh the mounted dashboard when its tab is shown and when the app
  resumes; subscribe to order changes through the shared reconnecting feed.
-  x] Targeted Dashboard, shell, refresh-action, realtime-feed, and design-token
  checks passed (75 tests); targeted Admin analysis reported no issues.
-   ] Release the Admin client change through the normal release process. No
  production data or schema was changed for this fix.

## P2 — Integration and product verification

-   ] Add genuine response streaming and durable semantic conversation
  summaries; keep streamed client progress separate from server checkpoint
  state and business receipts.
-   ] Verify Customer and Admin workflows end to end, including authorization
  and database lifecycle behavior.
-   ] Verify Edge Functions and external integrations using sandbox/synthetic
  data only.
-   ] Verify Arabic/English, RTL/LTR, themes, responsive layouts, accessibility,
  error states, and reduced-motion behavior.
-   ] Review the Customer route-capture differences before updating goldens:
  29 of 40 routes differ (112 pixel comparisons) and four references are
  missing. The current Checkout capture is clean; the offline main-route
  fixture shows a recoverable home-load error. The capture test itself passed.
-   ] Verify CI runs, supported builds, release configuration, backup/restore,
  and rollback procedures. Local Windows Debug build passed in 123.3s; release,
  installer, and CI build evidence remain pending.

## HRMS assignment progress (2026-12-21)

-  x] Preserve and assert the exact ordered 12 destination IDs; no destination
  page was introduced.
-  x] Implement employment history, employee relations records, versioned
  leave accrual/carryover policies, and independently reviewed source-backed
  manual settlement inside existing destinations.
-  x] Add attendance maker-checker enforcement, correction-to-session linkage,
  overlapping-request serialization, and active employees-without-employment
  payroll preview diagnostics.
-  x] Keep schedule/leave conflicts visible as localized diagnostics without
  silently applying an unapproved payroll or attendance rule.
-  x] Add permission-gated dashboard links to existing destinations and carry
  selected branch context into attendance; post-change focused tests pass 15/15.
-  x] Change nullable HR SQL assertions to `IS DISTINCT FROM` and rerun all 18
  HR SQL suites on isolated PostgreSQL 17.12: 18/18 passed.
-  x] Run four real two-session database cases: duplicate payroll generation,
  cross-period advance claims, overlapping compensation effective dates, and
  overlapping attendance entries. Each passed with exact resulting counts.
-  x] Local authorization audit: 27/27 HR tables have RLS, 0 anon-executable
  `admin_hr_*` RPCs, and 0 direct anon/authenticated grants on HR tables.
-  x] Resolve duplicate versions `20261222020000` and `20261222030000` by
  assigning unique versions to new HR migrations; the numbered-file scan has
  no remaining duplicates.
-  x] Post-accessibility Admin `flutter analyze --no-pub`: no issues found in
  11.2s; Web release build passed in 324.6s and the Wasm dry run succeeded.
-  x] Full Admin suite failure cluster was resolved in the shared toast
  adapter. The toast-fix run passed 1,905, skipped 5 documented
  environment/opt-in tests, and failed 0. The final later Admin run passed
  1,913, skipped 5, and failed 0. The earlier 1,847/46/5 run remains recorded
  as pre-fix history.
-  x] Final post-accessibility Admin Web release build passes
  (`flutter build web --release --no-pub`, 324.6s; Wasm dry run succeeded).
-  x] Replay the full migration chain cleanly on isolated PostgreSQL 17.12:
  all 575 versioned migrations and schema assertions pass. Production-ledger
  upgrade remains blocked by remote/local ledger divergence and missing
  recovery evidence.
-   ] Exercise real private Storage upload/download and signed URLs. A running
  local Supabase Storage service is unavailable.
-   ] Complete the 12-page manual visual matrix, full role × RPC action matrix,
  source-filtered drill-through beyond attendance, broad reporting and alerts.
-   ] Obtain approved company/legal policy sources, payment/government sandbox
  evidence, and verified Production recovery safeguards before any Production
  deployment. No unsupported financial rule is activated.
-  x] Keep the HR audit, architecture, policy, permission, database, payroll,
  compliance, test, user and acceptance records under `docs/hr/` current with
  exact evidence and open blockers.

## Completed in this pass

-  x] Captured initial branch and dirty-worktree state without resetting changes.
-  x] Reinstated payment preview masking and the Add Card last-four privacy gate.
-  x] Reinstated the Admin dashboard refresh action using shared UI.
-  x] Restored refresh actions on delivery and nine HR pages using their
  existing busy states and load callbacks.
-  x] Read-only checked the hosted Supabase project, migration ledger, deployed
  Edge Function versions, and security issues.
-  x] Reconciled root auth/category test expectations with documented provider,
  sorting, cache-version, and skip-action behavior.
-  x] Polished Customer Settings using shared card, typography, spacing, and
  button components; retained account routes and updated the locale-order
  expectation in `test/settings_page_test.dart`.
-  x] Reduced the Customer Home banner's adjacent gaps to the shared 8 dp
  spacing token.
-  x] Removed the Settings header subtitle and unified preference/shortcut card
  spacing.
-  x] Reduced the vertical gap between Settings preferences and shortcuts to
  12 dp.
-  x] Prototyped a Customer Profile editor redesign and inspected it in three
  locale/theme combinations; the user later rejected it and requested rollback.
  `EditProfileForm` and `AccountDeletionTile` are restored to their committed
  versions. The prior visual and analysis results apply only to the reverted
  version.
-   ] Re-render the latest Settings refinements and verify Arabic/dark and
  enlarged text. The restored Profile editor has not been re-rendered or
  analyzed; an earlier `flutter run` invocation hit Gradle's APK metadata
  packaging error.
-  x] Bound the Customer saved-card verification wait, retain pending tokens for
  recovery, refresh saved cards on return from an uncertain result, and add
  localized guidance before retry.
-   ] Verify card tokenization, 3DS return, and saved-card recovery with Moyasar
  sandbox data; no live payment was used for the local fix.

## Customer checkout coupon follow-up (2026-12-21)

-  x] Prevent duplicate coupon requests and show localized in-progress state;
  bound cart sync and validation waits and distinguish ambiguous failures from
  actual coupon rejections.
-  x] Initialize Checkout with the selected branch and handle a contradictory
  applied-with-zero-discount validation response as a check failure.
-  x] Targeted analysis of seven touched Dart files passed with no issues in
  42.3 seconds. The latest full Customer suite also passed, with 1,921 passing,
  44 skipped and 0 failed; no production writes were made.
-  x] Trace the quote failure from production logs to the out-of-scope `v`
  alias in `quote_checkout_legacy`; prepare a forward migration that uses
  `v_discount` in both post-SELECT expressions.
-  x] Add and run `supabase/tests/checkout_coupon_quote_test.sql` on an isolated
  PostgreSQL 17.12 clone. The current rerun first exposed a clone-only missing
  prerequisite, `identity.normalize_customer_contact_phone(text)`; after
  applying local migration `20261215120000_customer_contact_phone_signup.sql`,
  the quote returned subtotal 20 and coupon discount 2. The test transaction
  rolled back and left zero fixture rows.
-  x] Apply the production correction after the user explicitly instructed us
  to bypass the recovery-evidence gate once. Supabase recorded
  `fix_coupon_checkout_quote` as migration version `20261221191235`; read-only
  verification confirmed both post-SELECT checks use `v_discount`. No live
  customer checkout was run after application.

## Customer Checkout route re-entry retry (2026-12-21)

-  x] Retry the authoritative quote when an app-scoped CheckoutCubit route
  becomes current after a cover, including forcing a retry when quoteError is
  present.
-  x] Add a widget regression test for leaving and returning to failed Checkout.
-  x] Focused batch passed 71 tests; full Customer suite passed 1,921, skipped
  44, and failed 0. Customer library and touched-test analysis passed in 62.3s.
-  x] Apply the hosted coupon quote correction and verify the live function.
-   ] Apply the separate pickup SQL correction only after verified production
  recovery safeguards.

## Customer scheduled pickup follow-up (2026-12-21)

-  x] Confirm Bathan's six weekly pickup windows are saved and enabled.
-  x] Trace the empty-days message to a PostgreSQL ambiguous `slot_start`
  reference in `public.available_pickup_slots`.
-  x] Prepare migration `20261221145002_fix_ambiguous_pickup_slot_capacity_lookup.sql`
  with a separate local slot timestamp and qualified capacity columns.
-  x] Show a localized retry state in Checkout when loading available days
  fails instead of reporting an empty schedule. Flutter analysis passed for
  Checkout and localization; the later focused Checkout batch passed pickup
  Cubit and repository coverage.
-   ] Apply the production migration only after backup and recovery safeguards
  are verified; production remains unchanged.

## Customer Profile editor rollback (2026-12-21)

-  x] Restore the previous account form and deletion row after the user rejected
  the redesign. Settings page redesign is retained.
-   ] Re-render the restored account page; no tests or visual verification were
  run for the rollback.

## Settings logout spacing (2026-12-21)

-  x] Reduced vertical space around Log Out to 16 dp above and 24 dp below
  through existing spacing tokens.
-   ] Re-render the Settings page to verify the latest spacing. No tests were
  run for this small layout adjustment.

## Customer Categories load failure (2026-12-21)

-  x] Remove `archived_at` from product reads through `public.products`, which
  does not expose that base-table column. RLS continues to filter archived rows.
-  x] Confirm the production response/log evidence with read-only tools and
  analyze the changed Dart file; no tests were run.
-   ] Release the client fix through the normal app release process.

## Customer Home best-seller refresh (2026-12-21)

-  x] Force the app-scoped HomeCubit to refresh after a non-demo purchase and
  cover the route return with a widget regression test (6 tests passed).
-  x] Recheck production sales read-only: Bathan has a Box French Toast
  best-seller from one completed paid order; Abo Sbela has no completed sales
  in the 30-day ranking window. Pending paid orders are not ranked.
-   ] Add curated featured products for branches with no completed sales if the
  product owner wants the strip populated before real sales accrue.

## Customer account deletion (2026-12-21)

-  x] Prepare the Profile flow for immediate deletion after verified email/phone
  reauthentication, including local sign-out after the server confirms success.
-  x] Prepare an owner-scoped, recent-auth lease claim migration and keep Auth
  service-role deletion inside the Edge Function.
-  x] Analyze the nine touched Flutter files and recheck the account editor
  callback after fixing its async context lints. No tests were run.
-   ] Run focused Edge and SQL checks before release.
-   ] Deploy the ordered missing database migrations and matching Edge Function
  only after verified production recovery safeguards. Production remains
  unchanged.

## Customer Profile save failure (2026-12-21)

-  x] Confirm the production account has a contact phone but no verified Auth
  phone, and confirm the profile owner UPDATE policy and grants exist.
-  x] Compare the profile form against the stored contact phone when no verified
  Auth phone exists; save the name and report that the phone stays unchanged on
  actual phone changes when OTP is disabled.
-  x] Analyze the three changed Dart files; no tests or production writes were
  made.

## Customer payment and address empty states (2026-12-21)

-  x] Keep the address empty state centered with its add action at the bottom.
-  x] Add a plus affordance to Add New Card and hide that action after an empty
  failed card read so Retry remains the single recovery action.
-  x] Analyze Saved Cards and Addresses pages. No tests were run.

## Customer and Admin Toastification migration (2026-12-21)

-  x] Add `toastification 3.2.2` and wrap each `MaterialApp` with
  `ToastificationWrapper` for contextless toast calls.
-  x] Migrate 275 message call sites across 122 Customer and Admin files;
  preserve actions such as Undo and use the existing design tokens and RTL.
-  x] Set and test auto-close durations: success 3s, info 4s, warning 5s,
  error 6s, and action 6s.
-  x] Pass focused widget suites: 127 Customer tests and 15 Admin tests.
-  x] Pass targeted analysis of both app roots, toast helpers, and duration
  tests and all migrated call-site files with no issues found.

## Customer payment success celebration (2026-12-21)

-  x] Add `flutter_confetti` and launch an in-page celebration after a real
  order is created, for online payment and payment on delivery.
-  x] Respect reduced motion and exclude isolated demo previews.
-  x] Dismiss a toast retained during route transition and suppress foreground
  order-status pushes while the success page is visible.
-  x] Run targeted analysis on the success page and push-banner manager; no
  issues found. Widget tests and rendered visual QA were not run.

## Customer payment result layout (2026-12-29)

-  x] Add a responsive order/total summary, status-specific success and pending
  marks, scrollable content, and balanced home/receipt actions. Preserve reduced
  motion and demo behavior. Targeted Dart analysis and formatting passed; tests
  and emulator visual QA were not run.

## Customer personal-bundle image cache (2026-12-21)

-  x] Trace the delayed `My Bundles` image to its private Storage signed URL;
  the URL-based cache identity rotated when bundle data was refreshed.
-  x] Add an optional `DbImage.cacheKey` and pass a user-scoped immutable-path
  key for personal bundle photos.
-   ] Measure first-load latency and repeated loads on a representative device.
  No widget tests were run.

## Customer bundle image, Settings layout and checkout retry loop (2026-12-22)

-  x] Use one owner-scoped immutable-path cache key for personal bundle images
  on Home and My Bundles so a new Storage signature can hit the same cache.
-  x] Keep language/theme cards beside each other on the 320 dp Arabic Settings
  fixture, and give all three shortcut cards equal rendered heights.
-  x] Limit automatic Checkout quote retries to opening or returning to the
  route; leave cart-sync failures to the visible Retry action.
-  x] Start the signed image URL and product lookup concurrently, with a
  repository regression test confirming both requests begin before either
  completes. Focused Settings, repository and Checkout suites pass 12/12;
  scoped `git diff --check` passes.
-   ] Measure personal-bundle first-load and repeated-load latency on a real
  phone. No device trace was captured.
-   ] Run targeted analysis. The attempted `dart analyze` process stalled
  without output and was stopped; no analyzer pass is claimed.

## Customer checkout spinner and full-app verification (2026-12-22)

-  x] Trace the Checkout button's busy state through final order submission;
  add 20-second limits to order/attempt storage and card payment requests, and
  a five-second limit to the non-authoritative rate-limit preflight.
-  x] Show a localized confirmation label and a timed-out response message;
  preserve idempotency so a same-cart retry reuses the original attempt.
-  x] Pass 75 Checkout/payment tests and 27 tests for the corrected
  Toastification widget harnesses. Final targeted analysis passes for 14 Dart
  files; the earlier full Customer analysis also passed with no issues.
-  x] Re-run the complete Customer suite after test-wrapper fixes and reviewed
  product-card goldens. Final serial result: 2,266 passed, 44 skipped, zero
  failed. The two dedicated Arabic product-card visual tests pass after their
  references were updated.
-   ] Review the 29 route-capture golden differences out of 40 static routes
  in Arabic and English at phone and wide sizes. Ten argument-based routes and
  three backend/map-bound routes remain outside the capture; no render
  exceptions occurred. Keep broad references until differences are reviewed.

## Customer order details issue spacing (2026-12-22)

-  x] Add the design-system `AppSpacing.lg` gap (16 dp) between the order item
  card and Report an Issue. The rendered spacing test passes, and targeted
  Flutter analysis reports no issues.

## HRMS connected-backend continuation (2026-12-22)

-  x] Verify the connected Supabase project identity and inspect the remote
  migration ledger, HR schema/RLS/grants, RPC ACLs, Storage bucket and Storage
  policy metadata read-only.
-  x] Correct the employee document repository to the live private bucket and
  deployed begin/upload/complete/cancel, path/signed URL, expiry and archive
  RPC contracts, direct-array list response and deployed read/manage
  permissions; add local repository contract tests and permission labels.
-  x] Add forward-only document contract bridge
  `20261222110000_hr_employee_documents_deployed_contract_bridge.sql`. It keeps
  legacy paths, mirrors observed manager/branch-manager document permission
  grants, scopes Storage inserts to reserved upload metadata, checks object
  type/size, repairs out-of-order version links, and revokes direct execution
  on the trigger helper. Its deployed-contract test and the prior document SQL
  test pass on isolated PostgreSQL 17.12.
-  x] Run all HR-focused Flutter tests and role catalog coverage (**83/83**);
  post-accessibility Admin Flutter analysis reports no issues (**11.2s**), and
  the Web release build passes (**324.6s**).
-  x] Run all **18/18 HR SQL suites** and four two-session payroll, advance,
  compensation and attendance concurrency cases on isolated PostgreSQL 17.12.
  The PowerShell SQL session launcher applies Windows-safe argument quoting.
-  x] Complete clean local migration replay: **575 versioned migrations**
  applied, schema assertions passed, and all 18 HR behavior suites passed. No
  historical migration was skipped or edited.
-   ] Reconcile **31** local HR versions absent from the remote ledger, **27**
  remote HR migration names absent locally, **4** same-name version conflicts,
  and **20** absent remote RPC signatures. Connected Production has a current
  529-row ledger and differs from local files.
  Recovery evidence for the Production database is unavailable.
-  x] Reconcile the local employee-document schema/bucket mismatch with the
  deployed `hr-private-documents` 20 MiB shape on the existing isolated schema.
  Preserve prior migrations and test with synthetic restricted-role rows. No
  remote-shaped fixture, Storage HTTP transfer or Production migration has
  been performed.
-   ] Obtain/verify backup and recovery evidence and explicit Production
  approval before any remote write. Provider tooling currently exposes no
  backup export or restore drill.
-  x] Run full Admin analysis and Web release build after the dashboard
  accessibility correction: analysis has no issues (**11.2s**) and Web build
  passed (**324.6s**, Wasm dry run passed).
-  x] Complete the fresh full Admin regression. Current observed run:
  **1,842 passed, 47 failed and 5 skipped** out of **1,894**. Failures include
  uninitialized Toastification wrappers and shell, delivery, POS, loyalty,
  subscription, and visual-editor widget tests; no claim of a clean suite.
-  x] Add local forward correction `20261222120000_hr_schedule_templates_rpc_grants.sql`
  after detecting inherited `PUBLIC EXECUTE` on the read template RPC. Real
  `SET ROLE anon` execution is denied; all three RPCs are authenticated-only,
  `SECURITY DEFINER`, and configured with empty `search_path`. HR SQL stays
  18/18 passing.
-  x] Give dashboard metric cards and chart rows localized screen-reader
  labels, button roles and tap actions; set chart row minimum hit height to
  44 dp. The semantics-enabled regression and all **83 HR-focused Flutter
  tests** passed after this change.
-  x] Restore the observed service-role-only
  `admin_delivery_set_status(uuid,text)` overload in the isolated chain before
  historical migration 305. Full clean local replay now applies 575 versioned
  migrations; no historical migration was changed or skipped. Three unrelated
  full behavior concurrency tests fail because their synthetic customers lack
  valid contact phones.
-  x] Visually inspect all 12 live HR destinations in Arabic RTL/light at
  1266×713; inspect settings additionally in English and dark mode without
  activating write controls. Re-run the offboarding/document/settings tests
  (23/23 passed).
-   ] Complete real restricted-role Auth tests, Storage transfer and signed URL
  isolation, compact-width and screen-reader review, and exhaustive page ×
  language × theme visual coverage without using employee records as fixtures.
-   ] Establish a verified backup/restore path before any Production writes.
  The connected project is Production and current provider tooling did not
  provide a verified backup export or restore drill.

### Latest HR continuation verification (2026-12-22)

-  x] Add a self-scoped `hr_my_requests()` RPC and a request-history tab inside
  the existing `hrSelfService` destination. It shows leave/correction status,
  dates/times, review notes, loading/empty/error states, and retry; no route or
  destination was added.
-  x] Run the isolated HR SQL and self-service contracts. The earlier clone
  suite passed **19/19**; the latest clean replay passed **20 HR contracts**
  within **88/88 SQL contracts**. The synthetic self-service contracts cover
  exact duplicate counts, reviewed request metadata, employee/branch scope,
  cross-employee denial and anon RPC denial.
-  x] Run the HR-focused Admin Flutter batches: the broader run passed
  **81/81** across 23 files; the latest RPC and branch-picker batch passed
  **22/22**, including Arabic/English history and failure/empty states.
-  x] Fix the shared toast adapter's missing-wrapper failure in widget test
  routes. After the private document upload cache-control change, the latest
  full Admin suite passed **1,941**, skipped **5** documented environment/opt-in
  cases, and failed **0**.
-  x] Rerun Admin analysis: no issues in **76.7s**, exit 0. The Web release
  build passed in **226.3s**, exit 0, with a Wasm dry run. Observed result:
  `.tmp/hrms-admin-cache-control-verification-20261222.txt`.
-  x] Recheck the Production catalog read-only: all **22/22** current local HR
  RPC signatures, including `hr_my_requests()`, are absent remotely. No remote
  migration, Storage operation, Auth record, or employee row was changed.
-  x] Apply the new migration to the isolated working clone for SQL testing,
  then remove only its function and two indexes without editing the 502-row
  migration ledger.
-  x] Run the 584-file isolated replay with captured hosted ACLs: schema
  assertions and all 88 SQL contracts passed, including 20 HR contracts, followed
  by the multi-session harness with 0 failures. A later non-HR Admin AI
  migration brought the current tree to 585 files; it was outside this HR replay
  snapshot. The replay without that fixture
  still reaches the notification grant preflight; do not edit the remote-ledger
  migration to bypass its checks.
-   ] Complete the Production ledger upgrade rehearsal, restricted real Auth
  and Storage byte-transfer/signed-URL tests, and verified backup recovery.

### HR self-service attendance correction continuation (2026-12-22)

-  x] Add an existing-session correction form and a missing-attendance request
  inside the existing `hrSelfService` destination. The form requires a reason,
  previews saved and proposed values, and sends only changed timestamps to the
  already-authorized correction RPC. No destination or migration was added.
-  x] Pass the configured HR IANA zone in the `timestamptz` input so PostgreSQL
  interprets wall-clock time with its own timezone data. A synthetic local
  PostgreSQL query verified `08:00 Asia/Riyadh` resolves to `05:00 UTC`; the
  client avoids a stale embedded timezone database.
-  x] Verify the form, missing-record path, Cubit submission and repository
  payload with **15 focused tests**; targeted Admin analysis reports no issues
  in **52.0 seconds**.
-  x] The earlier full Admin verification passed **1,913 passed, 5 skipped,
  0 failed**. It is superseded by the **1,941 / 5 / 0** run, analysis
  (**76.7s**) and Web release build (**226.3s**) recorded above.
-  x] Implement explicit missing-attendance branch selection locally in
  `20261222140000_hr_self_service_missing_attendance_branch.sql`. The RPC
  derives the employee from Auth and verifies the selected assigned branch;
  SQL covers cross-employee and anonymous denial. The clean 584-migration
  replay passed the contract. Production still has the legacy RPC and remains
  gated on migration reconciliation and verified recovery.
-   ] Complete genuine isolated Auth/RPC/Storage access testing, Production
  backup/recovery, and the deployed-ledger upgrade rehearsal.

## Admin AI Learning Center (2026-12-22)

Latest continuation note: the owner authorized this scoped Production rollout
and waived backup/restore verification. Nine migrations and three functions
are deployed. Earlier lines below saying the migration is local-only, job
creation is unavailable, or backup recovery blocks the rollout are superseded
by `docs/ai-agent/AI_LEARNING_CENTER_STATUS.md`.

-  x] Extend the existing Admin knowledge version table and review lifecycle
  with schema-validated operational examples and bounded published-only
  retrieval. Keep example text advisory and validate expected tools, JSON
  arguments and context dependencies against the current capability registry.
-  x] Add the Learning Center to the existing Control Center and display
  stored lifecycle, distinct-intent and dialect metrics from a guarded RPC.
-  x] Verify 232 Deno AI Edge tests and the listed type check, 18 focused
  AI Knowledge/Learning Center/repository Flutter tests, and the local
  rollback-only normalized corpus PostgreSQL contract. GitHub Actions itself
  was not observed.
-  x] Add deterministic provider-independent candidate seeds from all 53
  registered tools. The local JSONL contains 1,272 exact-unique candidates
  across 15 domains and six language labels; all remain unapproved. Keep the
  independent 281-case evaluation corpus out of learning retrieval.
-  x] Add normalized scenario/utterance storage, service-role-only 250-row
  ingestion, cursor fencing, leases, failure/retry/pause/cancel, exact text
  deduplication, near-duplicate search, and keyset corpus browsing.
-  x] Add author submission, independent reviewer approval/rejection,
  canonical-scenario publication gating, and durable review history. The
  rollback-only PostgreSQL 17.12 contract passes lifecycle, retrieval, access,
  size/cursor, retry, and cancellation-fencing cases; schema and fixtures roll
  back.
-   ] Generate, independently validate, review and store at least 1,200,000
  unique high-quality learning utterances and operational cases. Current
  evidence is 1,272 local candidates; zero validated/persisted records. Do not
  inflate the corpus with duplicate or semantically shallow template noise.
-  x] Connect normalized corpus pages/metrics, job creation/start/retry/resume,
  and saved job controls to the existing Learning Center; add atomic paired
  scenario/utterance review, rejection reasons, audit history, and explicit
  unavailable-RPC handling. The deployed JWT-protected worker rechecks staff
  settings permission and ingests fenced 250-row batches. Focused
  Flutter/repository tests pass 18/18; UI tests use fakes.
-  x] Add scheduled dispatch that continues after the invoking Edge request
  exits. Worker v3 and the separately authenticated dispatcher v1 are deployed;
  the schedule remains disabled until a genuine staff session checks the UI.
-   ] Benchmark large-corpus throughput, threshold suspension and recovery.
  Defaults are two 250-row pages per dispatch with a 450 MiB database guard;
  no 1.2M-scale run has occurred.
-   ] Add correction capture/review and durable staff-scoped semantic
  summaries, preferences and entity memory with edit/delete/expiry controls.
-   ] Add correction-derived scenarios, clarification examples and
  multi-domain/multi-step capabilities, then verify labels and arguments
  against held-out evaluation cases.
-   ] Run paired baseline/learned retrieval evaluations and establish measured
  intent, tool, argument, dependency and clarification effectiveness. There
  are no active examples or observed live-provider results yet.
-   ] Verify authenticated UI-to-database behavior with a genuine Admin
  session and perform an ingestion/performance benchmark. The scoped
  Production rollout is authorized with backup/restore verification waived;
  the missing staff session is the remaining integration blocker.
-  x] Earlier complete Admin suite after Learning Center changes:
  `flutter test --no-pub test --concurrency=1 --reporter compact`: **1,905
  passed, 0 failed, 5 skipped**, process exit 0. Full Admin analysis reports no
  issues (104.1s); the previously observed Toastification failures no longer
  reproduce. The prior Admin Web release build passed in 79.3s after the
  Learning Center changes, including the Wasm dry run. The latest rerun in
  this continuation stopped after 439 passes at 3:30 and is incomplete.

## Customer Checkout delivery-minimum quote recovery (2026-12-22)

-  x] Map PostgreSQL SQLSTATE `23514` plus the delivery-minimum message to the
  existing localized minimum-order copy; unrelated quote/network failures keep
  the generic recoverable path.
-  x] Check the threshold using the authoritative returned quote and prevent
  automatic or forced same-signature retries for a known business rejection.
-  x] Verify localized error state, cleared quote/loading state, and retry
  suppression. Focused Checkout Cubit/page tests pass **56/56**; analysis of
  five changed Dart files reports no issues; the fresh full Customer suite
  passes **1,936**, skips **44**, and fails **0**.
-  x] Rebuild Android Release after the client change; APK build succeeded in
  **152.3s** at 82.4 MB. Gradle printed a future Kotlin plugin compatibility
  warning for `flutter_image_compress_common`, but the build completed.
-   ] Correlate future quote HTTP errors to PostgreSQL events with request IDs;
  the 22:57:34 UTC HTTP 400 and 23514 event are close in time but not proven to
  share a request. No Production changes were made.

## Customer checkout stabilization continuation (2026-12-22)

-  x] Bound checkout repository network reads/writes for delivery zones, pickup
  schedules, payment methods, coupons, order RPCs and Moyasar operations; keep
  generation/identity guards so timed-out or late answers cannot replace newer
  state.
-  x] Preserve customer selections while refreshing branch zones, invalidate
  quotes when address coordinates or delivery pricing change, and keep the
  local cart snapshot visible as a clearly provisional estimate.
-  x] Keep coupon approval separate from optional line breakdown; guard
  remove/replace/cart-change races and verify the final discount against the
  authoritative quote.
-  x] Require a current quote, revision and confirmed schedule before order or
  payment; retain idempotency after ambiguous timeouts and clear the cart only
  after verified order/payment completion.
-  x] Verify focused Checkout/payment/card behavior (**120/120**) and full
  Customer suite (**1,958 passed, 44 skipped, 0 failed**). Full analyzer reports
  no issues (**185.7s**).
-  x] Launch the debug app on Android 17 emulator with a local unavailable
  Supabase endpoint; confirm the retryable offline screen. Build one Android
  Release APK (**93.5s, 82.6 MB**). Do not treat the debug cold-start 245-frame
  skip as a representative performance metric.
-   ] Run isolated SQL contracts and Moyasar Edge checks in an environment with
  PostgreSQL/Supabase/Deno tooling. Current host lacks `psql`, Supabase CLI,
  Docker and Deno. No Production write was attempted.
-   ] Capture authenticated sandbox checkout, provider redirect, webhook and
  recovery evidence; no sandbox credentials are available in this pass.
-   ] Complete the 54-route source/cache/permission trace and visually review
  the 29 golden differences from 40 preview captures. Ten argument routes and
  three map/backend-bound routes remain outside the capture.
-   ] Measure release performance on representative Android/iOS devices and
  validate memory/frame behavior. No baseline or representative hardware
  measurement is available; iOS cannot be built on this Windows host.

-  x] Diagnose missing pickup completion notice for SUB-1: in-app row exists unread; Push is skipped while customer push_enabled=false. See  SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md](SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md). Customer opt-in and OS permission are required for future Push alerts; do not mutate Production before recovery safeguards are verified.

-   ] Deploy and verify live subscription pickup queue in Kitchen after production recovery safeguards are verified; local UI and migration are prepared. Production rollout remains blocked until backup/recovery verification; migration 20261225040000_kitchen_subscription_pickup_queue.sql is local only. See SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md.

-   ] Zurich migration: complete remaining 10 Edge credentials, safe deployment of 23 functions, Auth/integration configuration, source delta sync, application acceptance, independent backup custody, and explicitly approved final app switch. See RESUME.md checkpoint dated 2026-12-27.
-  x] Retrieve and parse Firebase Android/iOS client configs for the new Customer registrations into the private config directory; keep both outside app source until final switch approval.
-   ] Configure service-account/FCM, Web, Google OAuth clients and Zurich callbacks/Auth, then test actual token delivery/sign-in. Keep Seoul app configuration unchanged before final switch approval.
-   ] Restore valid Zurich test-user access (candidate accounts absent; sign-in HTTP 400) to run authenticated Customer/Admin workflow tests. Existing local suites are not authenticated Zurich parity evidence.
-   ] Run authorized Moyasar sandbox payment/refund tests through the client UI; do not simulate success. Apple Pay still requires domain/certificate and physical iOS Wallet verification.

## Customer responsiveness · 2026-12-29
-  x] Confirm the Customer target with the owner and update the stale root
  `AGENTS.md` project reference to `rvmrcmxktkfjaknohopv`.
-  x] Measure read-only catalog response from Jeddah/Riyadh and the Customer
  product/category repository reads on Android 17 emulator.
-  x] Render persisted, non-financial home product cards while live pricing
  refreshes; block price-dependent actions until the response is current.
-   ] Measure cold and warm release startup and catalog flows on representative
  Android/iOS devices; profile the remaining product repository latency and
  screen-level waits. Do not use production writes as a benchmark.
-  x] Consolidate product images and branch pricing into the first catalog
  response, skip inaccessible anonymous review reads, and coalesce concurrent
  identical requests. Measure the anonymous repository path before and after.
-  x] Permit safe details/favorite actions on presentation-only cached cards;
  keep current pricing and cart actions gated.
-  x] Observe both Android first-launch system permission sheets and verify
  the notification grant on the Android 17 emulator.
-  x] Standardize Customer phone hints and route transitions; keep explicit
  catalog invalidation while avoiding rapid Home tab refreshes.
-  x] Run focused tests and analysis, build and verify the signed Customer
  Release APK for physical device testing. See RESUME.md delivery path/hash.
-  x] Correct the physical-phone first-launch notification omission caused by
  competing location requests; replay location denial → notification consent
  on a clean Android 17 Release install. Deliver a newly signed APK.
-   ] Confirm the new APK's permission flow and Release performance on the
  owner's physical phone; record its Android version if the sheet is still absent.
-   ] Profile locale/theme switching in Release profile mode on a representative
  device; global rebuild traversal remains a possible jank source.
-  x] Show the full subscription plan image in its card and align the empty
  My Reservations tab with the Event requests empty state.
-  x] Add bilingual starter FAQ/privacy content and prefill the existing Admin
  Content editor so a manager can publish and customize both pages.
-   ] Review the starter privacy text with the business before publishing it.
-  x] Replace filled settings icon circles with primary outlined circles.
-  x] Remove redundant bottom padding below the personal bundle estimate.
-  x] Fix the rendered mid-page banner gap at the page spacing rule and match
  its top and bottom gaps at 8 dp.
-  x] Make Admin POS product add actions circular and prevent product image
  distortion in the card viewport.
-  x] Move tender entry into a responsive tablet-first POS checkout with cash,
  card, split tender, keypad, visible confirmation, and receipt sharing. Verify
  targeted POS/token tests and full analysis; build the Admin web release.

-  x] Reconcile Customer order tracking with the current order status and retain
  immediate Realtime timeline refresh; add horizontal swipe between order tabs.
-  x] Hide the completed-order review action after successful submission, remove
  the review field's grey fill, and move coupon scope explanation into an info
  dialog.
-  x] Complete the second visual iteration of the Admin POS workspace and payment interface. Review workspace/payment screenshots at all six requested viewport sizes; verify 187 targeted tests, full Admin analysis, and a successful web release build. Delivery archives and hashes are in `docs/autonomous/RESUME.md`.

-  x] Add horizontal category switching to the Customer category product area;
  category-specific pages remain pinned to the requested category. The follow-
  up uses a PageView synchronized with the category tabs.

-  x] Refine Add Card preview motion from 3D rotation to a quick fade and subtle
  slide; shorten only this form's card preview slightly. Targeted analysis passed.

-  x] Remove the visual composing underline from Customer text fields through a
  shared controller override, preserving IME composition and suggestions.
  Targeted analysis completed; physical-device keyboard behavior remains to be
  observed.
-  x] Complete the Admin POS visual follow-up: top app-bar title, edge-to-edge POS canvas, taller product photos with card-tap add/configure, and payment content with zero scroll extent at all six target viewport sizes. Final 188-test run, analysis, release build, and delivery archives are recorded in `docs/autonomous/RESUME.md`.

-  x] Keep saved-card Moyasar 3DS authentication in the app's WebView, detect
  the callback, verify the charge, and return to checkout on success. Targeted
  payment tests passed. Zurich callback function v8 now returns an HTTP 302
  app deep link; a synthetic emulator launch passed. A live 3DS transaction
  and customer release build remain unverified/not published.
-  x] Refresh customer order buckets when owned order headers change, make the
  order status pages horizontally swipeable, place tracking below the order
  summary, align completed review/save/reorder actions in one row, and remove
  nested review-field borders. Code formatted and diff whitespace checked;
  tests and runtime visual QA skipped.
-   ] Apply the one-time active-only `completed` status correction only after a
  current Zurich backup and isolated restore/readback are verified. Read-only
  query found two active `ready` orders; cancelled/completed rows are out of
  scope. No write occurred.
-  x] Unify the Customer e-receipt and invoice on a white surface, recolour only
  the printer housing with the brand primary, and use the app logo on the
  printer. Add an end-of-receipt QR, native PDF sharing, and a save-file flow;
  use the official invoice PDF when available and label local receipt copies
  clearly. Targeted analysis and formatting passed; tests and runtime visual QA
  were not run.
-  x] Keep normal responsive side gutters on Admin POS while removing its oversized desktop max-width margins. Re-review all six workspace/payment sizes, keep payment scroll-free, re-run 188 targeted tests and analysis, and rebuild the web release. Latest artifacts and hashes are recorded in `docs/autonomous/RESUME.md`.
-  x] Finish the POS cashier-clarity pass: align discounted and final prices, space branch/shift controls, add table-search breathing room and clarify live table refresh, and emphasize paid/change amounts. Verify 191 targeted tests, analysis, release build, and final screenshots; delivery paths and hashes are in `docs/autonomous/RESUME.md`.

-  x] Add an explicit online-payment or saved-card choice to Customer plan subscription, renewal, and pending-payment entry points. Keep normal product checkout's existing choice flow, and keep scheduled product subscriptions free of a fictitious upfront charge. Focused analysis passed; 47 subscription/payment tests passed. No backend writes or APK build.

-  x] Publish the Admin app at the existing `/admin/` path against `rvmrcmxktkfjaknohopv`. GitHub Actions run `52583913457` passed both builds and Pages deployment; the public bundle host was verified. No sign-in test or Supabase data operation was performed. See `docs/autonomous/RESUME.md`.

-  x] Set selected Customer pickup-time chip text and checkmark to white on the green surface; preserve unselected colors. Focused analysis passed; widget tests not run.

-  x] Open the electronic receipt directly after successful non-demo order checkout, pass through the verified payment state, and add a home-return action. Keep the no-order demo completion separate. Update receipt goldens and checkout routing coverage; 18 focused tests and analysis passed.

-  x] Resolve Admin Pages source mismatch: published `/admin/` now targets `rvmrcmxktkfjaknohopv`, and its public bundle was verified after deployment. Staff sign-in still needs a separate check with an authorized active account; no credentials were used during diagnosis.
-   ] Diagnose the public-schema pg_dump timeout using safe per-object/schema progress evidence, then produce and rehearse a complete encrypted Zurich database export. Small `supabase_migrations` and `auth` schema archives pass; public schema exceeds 60 seconds. No database backup accepted.
-  x] Add local scoped Admin Agent delegation records, short-lived task expiry, a service-only expired-run claim, and per-step current owner/permission/branch/cancellation/lease checks. No user JWT is stored or synthesized; worker lease tokens are hash-only in the database.
-  x] Add a static `get_order_metrics` delegated read adapter, same-transaction SQL reauthorization, a POST-only Edge worker endpoint with a dedicated scheduler secret, and no raw request text in worker claims. Eight isolated Deno tests and the rollback-only PGlite SQL contract pass.
-   ] Configure the random dispatch secret and scheduler through the approved Zurich Vault/cron path, then run authenticated synthetic task recovery tests. No secret is configured and Zurich remains untouched; deployment and live execution are not verified.
-  x] Reconcile the live Customer push preference schema and remove the ambiguous PostgREST overload in migrations `20261230065100` and `20261230175000`. The live RPC no longer returns `PGRST203`; `send-push` and its Firebase service-account secret are configured.
-   ] Confirm a successful FCM delivery on an authorized signed-in Android device, then register and verify an iPhone with APNs configured. The live delivery log currently has no successful sends, and production has no iOS device token.

-  x] Show immediate local bilingual product matches during customer search and refresh with server-ranked results. Scoped Flutter analyze passed; no tests or release build run.

HR payroll CSV now requires explicit hr.payroll.export plus read through admin_hr_payroll_export. Local only. 26 Flutter checks passed. Verify role assignment and real branch scope before release. 313/314 unresolved. Remaining HR plan pending.

-   ] Complete HR obligations rollout and subsequent Saudi HR phases. Local migration 20261231180000 and Admin obligations page exist. Focused SQL and Flutter tests pass. Remote ledger/schema, production deployment, document verification, housing and employee-cost integration, payroll policy review, live branch checks, and full visual QA remain pending. See docs/autonomous/HR_RELEASE_REVIEW.md.

-   ] Complete remaining HR stages. Local housing/obligation/cost, encrypted WPS profiles and bank instruction export, Ramadan schedule limits, 50% total/10% advance deduction, generated Article 101 scheduled break intervals, employee-linked written-consent and Article 91 cashier damage workflows are implemented. Weekly-rest planning and the completed-week audit exist, but proactive routing and Article 105/106 exceptions remain. WPS needs bank acceptance and the bank-processed signed Mudad step. Payroll court-order exceptions, worker-fault/notice evidence, consent-file signature review, actual break-segment attendance capture and proof of break freedom remain. The latest read-only preflight baseline had 170 pending local versions before later HR migrations; no HR changes are deployed. Complete isolated ledger reconciliation, remaining visual/accessibility QA, authorized live synthetic branch tests and approved scoped rollout.

-   ] Finish Saudi payroll and working-time compliance. Annual leave 21/30-day floor and tenure accrual, effective-compensation overtime basis, explicit Ramadan daily/weekly limits, scheduled Article 101 break timing, 12-hour presence cap and 24-hour weekly-rest planning/audit are implemented and locally tested. Bank-specific WPS format/Mudad integration, Ramadan applicability and lunar-date policy, Articles 99/100/106/108 exception handling, actual break-segment capture, proactive weekly-rest alert routing, employee interaction-level overtime visual QA, live branch tests and safe migration reconciliation remain pending.

-  x] Calculate Saudi 21/30-day annual leave entitlement by service tenure in HR accrual. Tested transition anniversary, partial year, termination and upfront policy locally. Existing balances remain idempotently skipped. Deployment remains blocked by global ledger reconciliation.

## Admin device inference · 2026-12-31

Local-only work is in docs/autonomous/LOCAL_AI.md. Windows native Qwen3 Q4_K_M classification and disposal probes completed, with per-turn raw results in LOCAL_AI_BENCHMARK.csv. Qwen3-0.6B reached 19/22 and Qwen3-1.7B 18/22 on a short synthetic bilingual label set, so both remain experimental. Final scoped Dart analysis reported no issues and all 115 selected Flutter tests passed, including Windows native 0.6B GGUF inference. The final x86_64 Android emulator instrumentation run passed settings-without-model and Arabic/English synthetic inference plus cancellation; first/subsequent model loads took 6.82/2.60 seconds and cancellation released in 0.75 seconds. Android test process exited before a final adb memory snapshot; prior process-wide measurements are documented separately in LOCAL_AI.md. The final `flutter build web --release --no-pub` succeeded in 371.5 seconds. Physical devices, iOS, macOS and Linux are unverified. No Supabase deploy, migration or production write occurred. No Edge or migration deployment is needed for this local-only slice.

-   ] HR release follow-up: SQL contracts passed **22/22**, Flutter HR suite
  **31/31**, full Admin analysis and Web Release build passed in an isolated
  validation copy. Dashboard surfaces in-scope, unreviewed weekly-rest audits
  and links to schedule review. Still close the Article 91 delivery/calendar,
  statutory exception, proactive
  alerts, independent break evidence, bank/Mudad, visual/accessibility, live
  branch, and safe migration-reconciliation gates listed in
  `docs/autonomous/HR_RELEASE_REVIEW.md`.

  Latest continuation: full HR Flutter tests passed **158/158** after adding
  compact RTL contrast/touch-target/labeled-control checks for payroll,
  obligations and schedules. Fixed low-contrast subtitles in payroll and
  obligations. Full Admin analysis passed; Admin Web Release built in 107.6s
  with Wasm dry run successful. The broader HR visual matrix and external
  release gates remain open.

  Follow-up: added a permission-gated dashboard summary for overdue and
  30-day employee obligations, with branch scope and navigation to the
  obligations page. All **22/22** SQL contracts and **160/160** HR Flutter
  tests passed; the three dashboard goldens were inspected. Full Admin
  analysis and Web Release passed (123.5s, Wasm dry run successful). This is
  an in-app dashboard reminder on load/refresh; background delivery, broader
  visual coverage, production migration reconciliation and live checks remain
  open.

  Accessibility follow-up: added guideline checks to attendance and finance.
  Fixed contrast defects and raised their HR touch targets to 48 dp through
  opt-in shared controls. **162/162** HR tests and **15/15** shared component
  goldens pass; full Admin analysis and Web Release pass (232.0s, Wasm dry run
  successful). Other HR pages and real-device accessibility are still open.

-  x] Inspect and improve the HR dashboard visual/accessibility baseline at
  desktop English and compact Arabic RTL with 150% text. Fix chart-center text
  overflow and dashboard action target sizes; verify light/dark contrast, touch
  targets, all 155 HR tests, 21 shared-component tests, full Admin analysis and
  Web Release build. Remaining HR screens/theme states/device checks stay open.

-  x] Clarify the Article 91 notice screen: deadline calculation remains off
  until an approved working-day/holiday calendar and governing date policy are
  available; the case review date is not notice proof. Focused finance tests
  passed 11/11 and targeted analysis passed. See `HR_RELEASE_REVIEW.md`.

- HR migration reconciliation checkpoint: a new read-only preflight compared
  migration 313's permission description, table/function comments, both bodies,
  owners and ACLs; all match the live target. Migration 314 has the expected
  live function body hash and missing-employment guard, but its live function
  comment differs from the local migration. Versions 313/314 are absent from
  the ledger and 181 local migrations are pending, so no production write is
  authorized or safe from a broad push.

- HR latest local checkpoint: 167/167 HR Flutter tests, 15/15 shared goldens, and 22/22 HR PGlite contracts passed; full Admin analysis reported no issues. Admin Web Release build was still running. Dashboard obligation summary is permission/branch scoped and refresh-time only. Production rollout, 313/314 ledger reconciliation, live identity checks, legal calendar/notice workflow, bank/Mudad, proactive alerts and full-device accessibility remain open in docs/autonomous/HR_RELEASE_REVIEW.md.

- Verified Admin Web Release after the latest HR checkpoint: build succeeded in 155.8 seconds and Wasm dry run succeeded. Remaining HR blockers are documented in docs/autonomous/HR_RELEASE_REVIEW.md.

- Added compact Arabic contrast/touch/labeled-target checks for compensation and HR settings; fixed discovered contrast and 48 dp action issues. Full HR tests passed 169/169 and Admin analysis passed. Final post-change Web Release rebuild passed in 96.0 seconds with Wasm dry run.

- HR Article 91 continuation: added local date/method/private delivery-file proof before deduction, with a server-side legacy-RPC guard and employee-visible method/receipt. 23/23 SQL contracts, 170/170 HR tests, full Admin analyze and Web Release passed. Latest read-only production preflight: 616 rows through 320, 183 local versions absent; 313 bodies/comments/permission/ACL match but ledger absent; 314 body/ACL match but comment differs. No production write. Remaining gates are listed in HR_RELEASE_REVIEW.md.

-  x] Finish this Article 91 delivery-evidence local stage: finance repository RPC tests; HR Flutter **172/172**; HR PGlite contracts **23/23**; full Admin analysis clean; Admin Web Release built in **109.3s** with Wasm dry run. git diff --check passed for the reviewed HR scope. Production unchanged; external/legal/migration gates remain open in HR_RELEASE_REVIEW.md.

-  x] Add compact Arabic RTL 200% accessibility coverage for employee documents, cases, history and file dialog; fix narrow header overflow and raise shared dialog close target to 48×48. Intentional shared-dialog and POS table-picker goldens updated. HR tests **176/176**, Admin full regression **2148/2148 with 7 skipped**, analyze clean, Web Release successful in 96.2s with Wasm dry run. Remaining live/legal gates are unchanged.

- HR weekly-rest alert inbox local stage: added private idempotent branch-scoped staff alerts, service-only scheduler, recipient read-state RPCs, Supabase Realtime refresh, and bilingual Admin inbox. PGlite contract and 13/13 schedule tests passed; Admin analysis clean. Full Admin test suite is still running; update from observed process output. Production migration unapplied; current migration-ledger reconciliation gates remain open.

- Full Admin regression for weekly-rest alert inbox completed: **2149/2149 passed**, **7 skipped**, zero failures. This supersedes the running/pending status above.

- HR inbox access refinement: recipients are schedule readers/managers only because the accessible inbox is on the schedules page. PGlite explicitly excludes attendance-only roles; alert contract passed. Full Admin test passed **2149/2149**, 7 skipped; analysis clean; Web Release passed in **95.8s** with Wasm dry run.

- Inbox Realtime security correction: use `public.hr_staff_alerts` with RLS because production `authenticated` lacks `USAGE` on `hr`; no broad schema grant. Direct authenticated table read is tested for recipient/branch scope and direct writes are denied. Alert contract and 24/24 HR contracts pass; full Admin test passes **2149/2149**, 7 skipped; analyzer clean. Web Release build completed successfully with exit code 0. Hosted deployment remains open.

-  x] Complete local public-schema Realtime inbox correction: HR contracts 24/24, schedules/attendance 19/19, full Admin 2149/2149 (7 skipped), analyze clean, Web Release build exit 0.   ] Continue legal exception/notice modeling and visual/accessibility acceptance;   ] reconcile the full migration chain and 313/314 before any production deployment;   ] verify authorized live identities, hosted Realtime, and WPS/Mudad/bank flow.

-  x] Add local Article 104 Friday-substitution evidence workflow with scoped private notice attachment, pre-effective notice date/reference, active branch/employee guard, non-overlap, religious-duty confirmation and Arabic/English schedules UI. HR SQL contracts 25/25, schedules tests 14/14 and full Admin tests 2150/2150 (7 skipped).   ] Record the current Web Release and post-fix analyzer results.   ] Article 105/106 approved exception workflows remain open.

- [x] Add local Article 105 approval evidence capture: remote locality, active same-worker signed agreement and Ministry approval files/reference, continuous-work confirmation, <=56-day effective interval, no overlap and <=8 aggregate weeks per employee. Permission/branch scoped, audited, bilingual UI. All 26 HR contract scripts exited 0; schedules 15/15; full Admin 2151/2151 (7 skipped); analyze clean; Web Release 94.3s with Wasm dry run.
- [ ] Article 105/106 records remain evidence-only: the schedule guard does not automatically waive weekly-rest or hour rules based on stored evidence. Keep this conservative behavior until establishment-specific eligibility, Ministry/worker approvals, the Article 106 work-order/overtime records, and the exact schedule enforcement policy are reviewed and accepted. HRSD's current Labor Law text states Article 105's remote-location/continuous-work, worker-agreement, Ministry-approval, eight-week and travel-boundary requirements; Article 106's four cases, 30-day annual-inventory limit, 10-hour/day and 60-hour/week caps. The updated February 2025 Arabic Implementing Regulations set the Article 22 annual overtime default at 720 hours (consent permits exceeding it) and require a written/electronic employee-directed assignment that specifies overtime days/hours under Article 29. Sources: [HRSD Labor Law, Articles 104–107](https://www.hrsd.gov.sa/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87), [updated HRSD Implementing Regulations, Articles 22 and 29](https://www.hrsd.gov.sa/sites/default/files/2025-02/%D8%A7%D9%84%D9%84%D8%A7%D8%A6%D8%AD%D8%A9%20%D8%A7%D9%84%D8%AA%D9%86%D9%81%D9%8A%D8%B0%D9%8A%D8%A9%20%D9%84%D9%86%D8%B8%D8%A7%D9%85%20%D8%A7%D9%84%D8%B9%D9%85%D9%84%20%D9%88%D9%85%D9%84%D8%AD%D9%82%D8%A7%D8%AA%D9%87%D8%A7.pdf). Article 105 arrival/return boundaries are captured and locally bounded. Reconcile the full production ledger/313/314, then verify live branch identities, bank/Mudad, hosted integrations and device UI before release.
- [x] Add local Article 106 evidence for all four cases, employee-linked active case proof, reason/reference, annual-operations <=30 aggregate days per employee/calendar year, scoped permissions and audit. UI and RPC preserve 10h/day, 60h/week and 24-hour weekly rest; no automatic schedule bypass. HR contracts 27/27; schedules 17/17; full Admin 2153/2153 (7 skipped); analysis clean; Web Release 94.9s.

## HR destination permissions · 2026-12-31

- [x] Document the current 15-entry HR inventory and preserve the original 12 IDs; add separate dashboard entry OR permissions for obligation, cost and housing readers.
- [x] Verify the sidebar destination and permission contract: `flutter test --no-pub test/admin_sidebar_test.dart` passed **10/10**.
- [x] Automated compact responsive/RTL checks for obligations, employee costs and housing at 320×640 and 200% text in dark mode; contrast, Android target-size and labeled-control guidelines pass. Full regression and Web Release verified below.
- [ ] Manually verify TalkBack/VoiceOver and keyboard/switch navigation on supported devices; verify broad LTR desktop breakpoints and record actual device results.
- [x] Verify follow-up: obligations/costs/housing/dashboard **23/23**, sidebar **10/10**, `flutter analyze --no-pub` clean in 91.1s, Admin full test suite **2154/2154** with 7 skipped, `git diff --check` clean except line-ending normalization notices.
- [x] Responsive/accessibility follow-up: the initial 200% run exposed a vertical overflow in obligation and cost pages. Replaced fixed-height column/list composition with scrollable slivers; improved cost-date button naming and dark-theme contrast. Focused obligations/cost/housing suite passed **21/21** after adding 200% RTL dark semantics, contrast, target-size and label checks plus 1440×900 English LTR coverage; analyze clean in **14.7s**; Admin full suite **2160/2160**, **7 skipped**; Web Release built in **94.0s** with Wasm dry run. `git diff --check` passes for tracked changes; new local page/test files are still untracked in the preserved worktree.
- [x] Extend obligations/cost/housing responsive verification to wide English LTR at 1440×900. Final focused suite **21/21** and full Admin suite **2160/2160**, with 7 skipped.
- [ ] Screen-reader, keyboard/switch and physical-device verification remains open; do not mark the entire HR accessibility matrix accepted from widget tests alone.
- [ ] Article 91 countdown remains open until the establishment's governing calendar, Hijri/Gregorian override and working-day/holiday interpretation are verified and the date engine is tested.

- [x] Strengthen 313/314 local contracts: verify active/inactive/out-of-scope branches, authenticated-only ACL, pending-only attendance requests, payroll preview reason distinctions and function comment. Full HR PGlite contracts **27/27**.
- [x] Verify read-only entry routes for `hr.obligation.read`, `hr.cost.read`, and `hr.housing.read` through the shared More catalogue. A shell test exposed and fixed missing catalogue-gate permissions; each role opens only its destination while payroll and applicable write actions stay hidden. Full Admin tests **2163/2163**, **7 skipped**; Admin analyze clean.
- [x] Add and inspect English/light desktop layout baselines at 1280×900 for obligations, costs and housing. The test renderer still substitutes squares for HugeIcons glyphs; record icon rendering as unverified until checked in a real Flutter runtime. Full Admin tests **2166/2166**, 7 skipped; analysis clean in **86.6s**.
- [x] Cover empty data and recoverable load errors/retry for obligations, costs and housing. Fixed the `SliverFillRemaining`/`LayoutBuilder` intrinsic-dimension failure found by empty-state tests; added 320×640 Arabic RTL/dark 200% empty-state checks. Focused suites **30/30**; Admin full **2175/2175**, 7 skipped; analysis clean in **57.6s**; Web Release **89.4s**, Wasm dry run passed.
- [ ] Reconcile 313/314 ledger entries and the current 201-version gap using an approved scoped migration process. Latest read-only preflight confirms exact 313/314 body/comment/ACL parity, but neither ledger row exists. No manual ledger changes or production write.

- [x] Capture Article 105 travel boundaries required by HRSD: nearest transport city arrival and return instants, ordered and capped at 56 days, inside the effective window. Evidence-only; existing schedule guard stays in force. Article 105 contract passed; all HR contracts 27/27, HR Flutter 199/199, schedule UI 17/17, Admin full 2175/2175 (7 skipped), analyzer clean (45.5s), Web Release 95.4s with Wasm dry run. No production writes. Next release blockers remain in `docs/autonomous/HR_RELEASE_REVIEW.md`.

- [x] Correct Article 105's eight-week boundary to apply per non-overlapping approval period, not as a lifetime sum across the worker's history. Contract proves a later period after an earlier eight-week approval is accepted while overlap and per-period bounds remain enforced. HR contracts **27/27**, HR Flutter **199/199**. Production unchanged; legal approval eligibility and exception application remain open.

- [x] Harden Article 105 period boundaries: use establishment-local wall times resolved in the configured business time zone, store absolute instants, enforce order/56-day elapsed bound/effective local date range server-side, and apply the 8-week limit per approval instead of as a lifetime sum. HR contracts **27/27**, HR Flutter **199/199**, schedule page **17/17**, Admin full **2175/2175** (7 skipped), analyzer clean **98.1s**, Web Release **91.4s** with Wasm dry run, diff check clean except line-ending notice. Production unchanged.

- [x] Add compact 390×844 Arabic RTL 200% employee-file dialog geometry baseline and verify the final detail is reachable by scrolling. Employee-file, cases, documents and employment-history tests **14/14**; full HR Flutter batch **199/199**; changed test analysis clean and format unchanged. Arabic glyphs remain unverified in the test renderer; use runtime visual verification for typography.

- [x] Freshly rerun guarded HR production preflight and local migration contracts. Ledger is 616 through 320; 313/314 absent; 188 local versions absent. Live 313 bodies/comments/ACL match; 314 body/ACL match but comment differs. Local 313, 314 and staff branch-scope contracts pass (**6/6** scope cases). No remote write.
- [ ] Reconcile the migration ledger and version gap under an approved, narrowly scoped release. Do not repair the ledger manually or apply unreconciled HR migrations.

- [x] Extend compact RTL 200% dark accessibility checks across employee file, cases, documents and employment history. Fix low contrast in the shared dark theme; inspect and update the affected ZATCA mobile dark golden. HR Flutter **203/203**, Admin full **2179/2179** with **7 skipped**, Admin analysis clean (**193.6s**), Web Release **91.8s** with Wasm dry run. Runtime Arabic font and device assistive-tech checks remain open.

## HR desktop runtime follow-up · 2027-01-01

- [x] Observe the existing Admin Debug app without writing HR data. The grouped More catalogue and dashboard render in Arabic RTL. Dashboard showed one active employee and no run for the selected period.
- [x] Open payroll preview only; no payroll run was created. Preview returned zero eligible employees and a missing-employment reason.
- [ ] Diagnose the obligations read failure seen after retry only after verifying the Debug app's backend identity. Do not attribute this observation to production yet.
- [ ] Keep production migration/ledger reconciliation and physical assistive-technology/device gates open.

## HR RPC deployment reconciliation · 2027-01-01

- [x] Guarded, read-only check on `rvmrcmxktkfjaknohopv`: current inventory is 616 ledger rows through 320 and 201 local migration versions absent. Obligations, obligation-dashboard, employee-cost and housing RPCs called by the current app are absent from the target. This explains the class of runtime load failure but does not prove the running Debug binary's compiled target.
- [x] Confirm payroll preview RPC is present with authenticated-only ACL and expected body; 314 remains absent from ledger and has a differing function comment. No data or schema was written.
- [ ] Reconcile and approve the complete required migration dependency chain before any HR deployment. Do not manually repair ledger versions or apply the missing page migrations alone.

## HR full RPC surface inventory · 2027-01-01

- [x] Initial scan at this checkpoint compared 112 literal HR repository RPC names: 64 present and 48 absent. The refreshed scanner captures conditional `.rpc()` first arguments and now finds 136 names: 67 present, 69 absent, zero signature mismatches, and all returned functions authenticated-only/anon-denied.
- [x] Map the missing RPC names to local migration files in `docs/hr/HR_PRODUCTION_RPC_RECONCILIATION.md`.
- [ ] Reconcile all missing RPC dependencies, verify exact signatures and branch RLS per role, and prepare an explicitly scoped release. No production HR changes have been made.

## HR scoped migration prerequisite review · 2027-01-01

- [x] Read-only checked base relation, permission-helper, audit and role prerequisites for obligations/housing/cost migrations. Existing base objects are present; new HR tables/permissions are absent.
- [ ] Complete dependency and SQL/ACL reconciliation for the refreshed set of 69 missing RPCs, then execute only through an explicitly authorized and reviewed release process.

## HR payroll migration continuation · 2027-01-01

- [x] Adapt local payroll migrations 1950/2010/2020/2040 to the post-314 legacy preview function shape; focused cap, consent and appeal contracts pass.
- [x] Align payroll workflow SQL fixtures with Article 101 break duration, written-consent evidence and the aggregate 50% deduction cap; isolated PostgreSQL 17.12 workflow passed and rolled back.
- [x] Re-run all 28 HR PGlite contracts, including effective employee directory/file nested branch metadata scope: 28/28 passed.
- [x] Correct `tools/testing/hr_rpc_surface_preflight.ts` to apply exact dynamic migration replacements; body parity changed from the false-positive 52/63 to 53/63, and the employee directory now maps to effective local migration 211500.
- [x] Complete captured-state replay applied 679 migrations and passed schema assertions, 20/20 selected behavior SQL tests and all concurrency/rollback checks. This replay predates the Article 29 migrations.
- [x] Re-run the full captured-state replay after migrations `20270101153000` and `20270101154000`. Isolated PostgreSQL 17.12 applied all **691** migrations; schema assertions, **23/23** selected HR/bundle behavior tests, configured concurrency suites and rollback checks passed. Report: `Failures: 0`, exit **0**.

## HR complete local replay checkpoint · 2027-01-01

- [x] Make the product-tax snapshot patch recognize both the base `snapshot_order_tax()` body and the explicit Phase 1.3 test-isolation body, while rejecting unknown shapes. The immutable product-tax breakdown guard now runs before either body can replace snapshots.
- [x] Keep Zurich hosted-state modeling confined to disposable replay fixtures. Validate the ten migration-created cron rows, make the 14-row set inert, add the known disabled worker routes and missing settings, then remove only the synthetic design settings after their migration precondition is exercised.
- [x] Keep SQL behavior fixtures valid under the current HR rules: 30-minute breaks for eight-hour shifts, active signed deduction consent, Article 91 incident/notice evidence, date-relative attendance correction, and no direct API execution on four internal HR trigger helpers.
- [x] Update replay cleanup for synthetic products that receive immutable tax assignments; cleanup removes only synthetic assignment/audit rows while explicitly disabling the immutability trigger in the disposable test database.
- [x] Fresh captured-state replay applied **679** candidate migrations, passed all schema assertions, ran **20/20** selected HR and automatic bundle pricing SQL behavior tests, passed the full multi-session concurrency and rollback section, and ended with **Failures: 0**. All **39/39** HR PGlite contract scripts also completed with Deno exit 0.
- [ ] Production remains unchanged and NO-GO: latest guarded inventory reports 201 local migration versions absent, 69/136 statically named HR RPCs absent, 313/314 unledgered, production `hr` schema usage and alert publication missing, and live roles/policies/WPS/device verification remain open. No HR production migration/deployment authorization is available.

## HR keyboard navigation audit · 2027-01-01

- [x] Verify compact and wide HR sidebar items announce one label and selected state and activate via Tab/Enter. Corrected wide-item duplicate text and missing selected semantics.
- [x] Verify focused sidebar test **12/12**, full Admin **2187/2187 with 7 skipped**, `flutter analyze --no-pub` clean (**4.3s**), Dart formatting, and Web Release (**79.3s**, Wasm dry run succeeded).
- [ ] Physical TalkBack/VoiceOver and mobile switch navigation remain open; current device inventory contains Windows, Chrome and Edge only.
- [x] Enforce the annual overtime default (720 hours per worker) across pending and approved adjustments, serialize concurrent reservations, and persist overtime quantity as numeric hours from the finance UI. PGlite contract, all **35/35** HR contracts at that stage, focused finance UI/repository tests **15/15**, full Admin **2195 passed / 7 skipped** before the final focused assertion, and Admin analysis passed. The subsequent consent workflow is recorded above.
- [x] Add employee-specific written overtime consent evidence and expose annual used/remaining hours before enabling above-720 adjustments. Active worker-linked evidence is mandatory on create and revalidated at approval; signature authenticity remains a human/legal check.

## HR Article 29 assignment and payroll linkage · 2027-01-01

- [x] Add a scoped manager workflow to issue each worker an electronic overtime assignment stating date, days/hours and reason; add worker-only listing and an idempotent receipt acknowledgement that is not consent.
- [x] Require new overtime payroll adjustments to link a matching assignment and cap payable hours to assigned hours; keep worker consent and the 720-hour default as independent gates.
- [x] Verify the assignment/finance/self-service/schedule UI (**68/68**), all HR Flutter tests (**230/230 across 34 files**), all HR Deno contracts (**40/40**), full Admin (**2208 passed / 7 skipped**), clean `flutter analyze --no-pub`, and Web Release (**79.5s**, Wasm dry run passed).
- [ ] Production deployment, live identity/branch checks, employer eligibility/legal-policy approval, WPS/bank reconciliation, and physical mobile accessibility remain release gates. Do not deploy these new migrations under the existing authorization.

## HR talent and organization · 2027-01-01

- [x] Add branch-scoped requisitions, private candidate records, append-only candidate stage events, separate approval grant and onboarding task lifecycle.
- [x] Add organization unit/position tables, planned headcount, dated assignments, branch/user checks, overlap prevention, audits and authenticated-only RPCs; keep hosted-only schemas separate.
- [x] Add permission-gated Arabic/English Admin talent workspace; focused Flutter page/sidebar suite **16/16**, feature analyzer clean; Deno/PGlite contract passed with pipeline and organization assertions.
- [ ] Finish isolated PostgreSQL 17 replay of all **695** migrations and verify the new full SQL behavior test plus schema, concurrency and rollback report.
- [ ] Refine assignment employee/position selectors and review the new page visually at mobile/tablet/desktop and all locales/themes/scales. The new destination is represented by 36 uncaptured CSV combinations.
- [ ] Complete original 29 requirements/15 phases; the matrix is authoritative and makes no phase-4 complete claim.

- [x] Fresh captured-state PostgreSQL 17 replay of the 695-file chain; schema assertions; 21/21 focused HR SQL behavior tests including `hr_talent_workflows_test.sql`; concurrency/rollback suites, `Failures: 0`.
- [x] Re-run all HR Deno scripts after recruitment/organization changes: **41/41** passed.
- [x] Re-run talent page and Admin sidebar tests after branch/position selector refinement and goldens: **18/18** passed; inspect mobile RTL/dark/200% and desktop LTR/light screenshots; fixed the initial 17px branch filter overflow.
- [ ] Record full Admin regression result currently running; then complete static analysis/release build after subsequent phases.

## HR employee 360 and Phase 6 asset cost · 2027-01-01

- [x] Extend employee 360 with permission-sliced contract/asset operations, optional document linkage, separate contract approval, branch checks, active-contract overlap denial, private tables and custody history.
- [x] Verify captured-state PostgreSQL 17 replay: 696/696 migrations, schema assertions, 21/21 HR behavior SQL tests, concurrency/rollback suites and `Failures: 0`; all HR Deno contracts 41/41; employee operations/file tests 6/6; analyzer clean.
- [x] Add effective-life-filtered monthly assigned-asset depreciation to employee cost planning with an explicit planning-only boundary; update cost UX and targeted golden after visual inspection. Cost PGlite contract and focused cost tests 11/11 passed.
- [ ] Fresh full captured-state PostgreSQL 17 replay of migration 697 plus SQL behavior assertion for asset depreciation is running at `.tools/hr_phase6_costs_replay_20270101`, port 55462. Collect the final report before advancing.
- [ ] Finish all remaining 29 requirements, 15 phases and 576 UI/UX acceptance combinations; current state remains partial.

HR rollout checkpoint. Local 698 replay stopped at user request. Read-only catalog on rvmrcmxktkfjaknohopv showed 616 versions, 72/152 RPC names present and three signature conflicts (assign_org_position, save_org_position, save_employee_asset). Supabase CLI 3.4.0 dry run scoped to 20261231180000, 20261231183000 and 20261231270000 failed DbPushMissingLocalError for 002b, 004b, 004c, 007b, 012b even with 103 missing historical sources restored to temporary preview. No production writes. Use compatible migration tooling without ledger repair. Review 20270101201000 before rollout as the denied actor was branch_manager and the test did not establish owner denial.

HR housing/obligation rollout. tools/testing/hr_housing_obligation_preflight.ts passed deno check and pinned read-only catalog run. All three versions absent, zero collisions for ten RPC names, three tables and four permissions, seven helper signatures present. No deployment. tools/apply_migration.ps1 wraps the original file before ledger insert, so embedded COMMIT would split the transaction. Preserve historical ledger rows and use an atomic migration path.

HR release rehearsal. Pinned Management API GET confirmed project and 616 migration records. Backups endpoint returned no listed backups and PITR false. Local tools/testing/hr_local_batch_check.ps1 passed against the disposable 696-file cluster on loopback 55472 and server was stopped. Verified three table ACLs, ten function ACLs and savepoint rollback of table creation. Existing role grants and functions predated the savepoint. This does not establish clean role creation or disaster recovery. Official migration POST accepts name/query/rollback without explicit version. Map generated version to local sources before future pushes. No hosted write.
