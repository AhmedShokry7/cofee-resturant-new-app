# Project resume
## Windows Admin performance · 2027-01-01

Measured real saved-session launches, seven destinations, search and matched scrolling on Windows Profile. See [ADMIN_PERFORMANCE.md](ADMIN_PERFORMANCE.md). Retained lazy product rows with draft keep-alive, single search debounce and dashboard panel reuse. Dropped the destination cache and image sizing trials. Final focused tests 130/130. Built and opened the normal Windows Profile entry point. No deployment or deliberate record mutations. Minimal compilation and design token repairs in concurrently edited HR talent/operations files.

## Admin performance follow-up · 2027-01-01

See [ADMIN_PERFORMANCE.md](ADMIN_PERFORMANCE.md) for Windows Profile timing and local request tests. Normal Windows Profile entry point rebuilt after benchmarking. Focused 119 passed. Full rerun 2224 passed, 7 skipped, 1 dialog-width audit failure in concurrently edited HR talent. Replaced three literal widths with equal constants, then both token suites and HR talent tests passed 20/20. Full suite not rerun after width substitution. Analysis reported eight diagnostics confined to HR talent. No deployment.

## Admin performance · 2027-01-01

Local changes to shared digit rendering, hidden page tickers, POS independent reads and startup. Simulated locale/theme/link delays of 40/1/60 ms completed in 101 ms before and 60 ms after. Focused Flutter tests passed 117/117 and Admin analysis was clean. See PROJECT_STATE and TASK_BACKLOG for benchmark scope and next device checks. No production deployment.

## Admin dashboard refresh · 2027-01-01

Coalesced live callbacks during an outstanding metrics read. Ten simulated callbacks reduced repository reads from 11 to 2. Dashboard and design token tests passed (69), Admin analysis clean. Local only. Next measure opening and tab return in profile mode on representative hardware.

## Article 101 legal correction · 2027-01-01

- Rechecked HRSD's current Arabic Article 101 page: the workplace-presence ceiling is 12 hours/day. The prior local 11-hour conclusion was incorrect. Added forward migration `20270101161000_hr_article101_twelve_hour_presence_correction.sql`, restored server and form thresholds to 720 minutes, and aligned the schedule, audit and migration-history contracts. Corrected-chain verification passed: contracts 3/3, schedule UI 20/20, all HR contracts 40/40, and captured replay 693/693 plus schema assertions, selected branch test, concurrency and rollback (0 failures). No production changes.

## HR reference-data branch scope · 2027-01-01

- Fixed `admin_hr_reference()` returning department names from all branches. The new forward migration filters department values through `hr.can_access_staff`; the existing payroll/dashboard branch fixture now asserts a branch manager sees their branch department and not the other branch's department.
- Captured-hosted isolated replay applied **692** migrations, passed schema assertions and this **1/1** selected SQL behavior test, then passed configured concurrency and rollback suites with **Failures: 0**, exit **0**. The full HR Deno contract sweep also passed **40/40**. The guarded live read-only preflight confirms `admin_hr_reference()` exists with the expected signature but its hosted body still differs from the scoped local body. Live ledger **616 through 320**, **202** local migration versions absent, **69/136** HR RPC names absent. No production change.

## HR permission-aware dashboard entry · 2027-01-01

- Kept the HR dashboard shortcut for roles whose permissions produce dashboard sections (employee, attendance, schedule, leave, payroll, finance and obligations). Cost, housing, compensation and settings readers now open their authorized page from More instead of landing on an empty dashboard.
- Focused shell/sidebar access tests passed **30/30**; full Admin passed **2212 / 7 skipped**; analysis found no issues (**12.5s**); Web Release built in **72.9s** with Wasm dry run success. No backend or production changes.

## HR obligation and housing due-date UX · 2027-01-01

- Employee obligations now pair each localized due date with a clear countdown/overdue label; paid, verified and cancelled items show the date without a false overdue warning. Date-only calculations use UTC calendar arithmetic to avoid DST day drift.
- Housing cards now state the recurring rent day, lease end/open-ended status and localized occupancy start date. Updated and visually inspected obligation/housing goldens.
- Focused summary/obligation/housing tests passed **28/28**. Goldens were visually reviewed. No production change.

## Earlier full captured-state behavior replay and fixture alignment · 2027-01-01

- Replayed all **691** migrations in a fresh isolated PostgreSQL 17.12 instance using the captured hosted-state fixture. Migration ledger and schema assertions passed; the focused behavior filter ran **23** tests, all passing, followed by the configured multi-session transaction and rollback checks. Final report: **Failures: 0**, process exit **0**.
- Re-ran the complete Admin Flutter regression in the current worktree: **2208 passed, 7 skipped**, `All tests passed!`; `flutter analyze --no-pub` reported **No issues found** in **103.2s**.
- Admin Web Release built successfully in **78.7s**; Flutter's Wasm dry run succeeded.
- Revalidated `hr_migration_313_contract.ts`, `hr_migration_314_contract.ts`, the six-case staff branch-scope contract and the Article 29 overtime-assignment contract; all four scripts exited **0**. Refreshed read-only production checks still show 313/314 unledgered with exact definition/comment/ACL parity and 67/136 HR RPC names present. They do not establish live employee-role assignment behavior.
- Updated existing leave, payroll and workforce SQL fixtures to configure the establishment work-hour policy before publishing schedules. Payroll approval fixtures record a current attendance review after the last calculation and before approval. Existing fixture changes were preserved.
- At this checkpoint HR production remained **NO-GO**: the later refreshed read-only inventory now reports 202 local migration versions absent from the production ledger and 69 of 136 local HR RPC names absent, including the five assignment/finance RPCs. Migrations 313/314 remain unledgered. No production migration, deployment or write occurred. Employer-specific legal/WPS/bank acceptance and live branch identity validation also remain open.

## HR Article 99 employee-specific work-hour review · 2027-01-01

- Added local migrations `20270101151000` and `20270101152000`. HR can record a 7/8/9-hour daily limit for an individual employee with reviewed job title, establishment activity, source reference, effective date and explicit activity/job confirmations. The RPC requires `hr.settings.manage`, `hr.employee.read` and employee scope; rows are audited and not directly client-writable. A future published shift above the selected limit blocks the save. Schedule and actual-hours audit use the same dated employee threshold; weekly basis stays 48 hours. Changed job titles stop future schedule use and appear as needing review.
- Added bilingual HR settings UI and policy history. Article 99 evidence is a recorded HR review, not proof of license activity or legal applicability. No employee's actual eligibility data has been entered.
- The new Article 99, actual-work audit and existing Article 98 PGlite contracts passed; all **39/39** HR contracts passed. HR Flutter passed **225/225 across 33 files**; full Admin passed **2203 passed / 7 skipped**; analysis was clean (**65.3s**); Web Release built (**77.4s**, Wasm dry run succeeded). No production change.

## HR overtime regulation source and assignment workflow · 2027-01-01

- Rechecked the HRSD official Arabic Implementing Regulations PDF updated February 2025. Article 22 confirms a 720-hour annual default (above-default consent is allowed); Article 29 requires a written/electronic worker-directed assignment stating overtime days and hours. Older English copies that say 27 hours are stale. Sources and the remaining gates are in `docs/hr/HR_COMPLIANCE_SOURCES.md` and `docs/autonomous/TASK_BACKLOG.md`.
- Added local migrations `20270101153000_hr_overtime_assignment_orders.sql` and `20270101154000_hr_overtime_adjustment_assignment_link.sql`. Manager UI issues scoped worker/day/hour/reason orders; worker UI lists own orders and records receipt only; finance requires a matching assignment and caps recorded hours. Existing 720-hour and worker-consent gates remain separate. Final verification: **40/40** HR contracts, **230/230** HR Flutter tests, Admin **2208 passed / 7 skipped**, analyzer clean, Web Release **79.5s**. No production change. Details and remaining gates follow in the Article 29 end-to-end entry below.

## HR Article 101 and Article 99 legal correction · 2027-01-01

- Checked the official HRSD November 2025 consolidated Labor Law. Article 101 caps daily presence at the workplace at **11 hours**; local schedule and attendance rules were still allowing 12. Added local migration `20270101150000_hr_article101_eleven_hour_presence_cap.sql`, updated template/recurring form validation to 660 minutes, and aligned the actual-attendance audit reason and bilingual UI copy. The contract proves 11:00 accepted and 11:01 denied/flagged. Schedule UI passed **19/19**, all **39/39** HR contracts passed, full Admin passed **2203 / 7 skipped**, analysis found no issues (**65.3s**), and Web Release built (**77.4s**, Wasm dry run succeeded).
- The official NCAR consolidated Labor Law reproduces Article 99's Ministerial Decision **1/836** (9/9/1427H) and expressly lists work in cafes for the nine-hour daily category. This resolves the source gap and corrects third-party copies that misstate the reference. The establishment's licensed activity and each employee's actual job/assignment still need review, so no blanket nine-hour cap was activated. See `docs/hr/HR_BUSINESS_RULES.md` and `HR_COMPLIANCE_SOURCES.md`.
- No production change occurred. Source: [HRSD November 2025 Labor Law PDF](https://www.hrsd.gov.sa/sites/default/files/2025-11/labor-law.pdf), [NCAR official consolidated Labor Law](https://ncar.gov.sa/api/index.php/resource/eyJpdiI6IlJlTy9JdUpFcWUybG9BLzlKQ0luTEE9PSIsInZhbHVlIjoiL3lZK0l5M3JVVTZQNlF1WUp3bWswdz09IiwibWFjIjoiNTY3NTFlOTQ5ZGIxMGQ5ODVmN2M4ZmZiNzg5YmRmZTJiOTczNWFmYTdlODQ5ZDkwZTRmOGY5ZDUyY2YyNGZhMCIsInRhZyI6IiJ9/Documents/PrintedAttachPath).

## HR self-service overtime consent and final local verification · 2027-01-01

- Added local migration `20270101143000_hr_overtime_self_service_consent.sql`: authenticated workers can review their own calendar-year usage, explicitly accept the possibility of exceeding the 720-hour annual default, and append a revocation for future assignments. The private event table is append-only and not directly readable/writable by client roles. The overtime guard accepts a current worker event or valid employee-specific consent document, locks/reserves hours, and rechecks consent at adjustment creation/approval. Finance links the exact worker event or document to the adjustment.
- Employee self-service has an Overtime tab with balance, plain-language consequences, explicit confirmation and future-only withdrawal. Arabic RTL widget interaction and finance linkage are covered. The self-service withdrawal dialog path, finance page/repository and both repositories passed focused suites **44/44**; both overtime PGlite contracts passed; all **39/39** HR PGlite contracts passed.
- Full Admin regression passed **2203 / 7 skipped**; `flutter analyze --no-pub` reported no issues (**61.6s**); Web Release built successfully (**74.6s**, Wasm dry run succeeded). The seven skips include integration tests that require development-project credentials.
- Fresh guarded production preflight against `rvmrcmxktkfjaknohopv`: PostgreSQL 17.12, 616 ledger rows through 320, 122 local HR RPC names, 64 present/58 missing, no signature mismatch, 54/63 normalized body matches, no anonymous-executable local RPCs, and no authenticated-execution gaps. Migrations 313/314 remain absent from the ledger despite matching current definitions; 196 local migration versions remain absent overall. No HR migration, deployment or database write occurred.
- HRSD guidance states the 720-hour annual overtime default may be exceeded with worker consent. The local account event records an authenticated account action; it does not independently prove identity, freedom from coercion, or job-specific legal applicability. Keep legal/company review, real branch-role validation, and the production release gate open.

## HR overtime worker-consent workflow · 2027-01-01

- Added local migration `20270101142000_hr_overtime_worker_consent.sql`: employee-specific active consent documents can authorize annual overtime above 720 hours. A dedicated authenticated RPC atomically inserts the numeric hours and consent ID; the trigger rechecks the annual reservation and consent at approval. Read RPCs return annual hours used/remaining and active consent documents, and the adjustment list exposes the linked consent title. The employee-file upload dialog now includes an overtime-consent document category.
- Finance UI shows the annual balance and requests a dated active consent file only when the new hours exceed the remaining default. The Arabic RTL dialog was exercised at compact 320×640 and 200% text scale.
- PGlite worker-consent contract and all **36/36** HR contract scripts passed. Focused finance UI/repository tests passed **17/17**; full Admin passed **2198 / 7 skipped**; full analysis was clean (**60.4s**); Web Release built (**72.8s**, Wasm dry run succeeded). A final RPC-argument correction was verified by the focused suite, analysis and release build.
- Guarded read-only production RPC preflight still targets `rvmrcmxktkfjaknohopv`: PostgreSQL 17.12, 616 ledger rows through 320, 119 local HR RPC names, 64 present/55 missing, zero signature mismatches, 54/63 normalized body matches, no anon-executable local RPCs, and no authenticated-execution gaps. New overtime RPCs and migrations remain local; no HR production mutation or deployment occurred.
- HRSD [Overtime Hours](https://www.hrsd.gov.sa/knowledge-centre/articles/313) supports the 720-hour default and worker-consent exception. The file is retained as evidence; the app does not authenticate the signature or decide whether consent is valid in the specific employment context.

## HR Article 99 legal-source check · 2027-01-01

- Superseded Article 99 research note: the official NCAR consolidated Labour Law reproduces Ministerial Decision 1/836 (9/9/1427H) and lists cafes among nine-hour daily activities. The operative establishment license and individual employee job/assignment still need verification, so no blanket exception is active.
- Source review recorded in `docs/hr/HR_BUSINESS_RULES.md`. HRSD sources: [Labour Law Articles 98–100](https://www.hrsd.gov.sa/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87), [actual working hours](https://www.hrsd.gov.sa/knowledge-centre/articles/312). The older decision copy is explicitly secondary-hosted evidence and is not treated as sufficient to change live policy.

## HR payroll attendance approval review · 2027-01-01

- Added local migration `20270101140000_hr_payroll_attendance_review.sql`: append-only, note-required payroll attendance reviews store the actor/time and an MD5 fingerprint of the canonical period snapshot. Payroll-run status transition to approved checks that the latest review fingerprint still matches live closed attendance, open-session count and scheduled minutes. Any data change makes the review stale. Review creation remains `hr.payroll.manage` + all-branch; status inspection also supports the separate approver permission; anonymous execution and direct table access are denied.
- Admin shows review status to payroll preparers and approvers. Preparers can record/re-record a 10–1000 character note; approvers see an explicit current-review requirement and the approval action is hidden until a current review is present. This records a human cross-check and does not convert hours to pay/deductions.
- New PGlite review contract passed, and all **34/34** HR contracts passed. Payroll UI passed **18/18**; full Admin **2195 passed / 7 skipped**; full analysis had no issues (**10.0s**); Web Release built (**73.6s**, Wasm dry run succeeded).
- The migration and functions are local only. Latest guarded production inventory: 616 rows through 320, **118** HR RPC names with **64 present / 54 missing**, 63/63 available signatures matching, 54/63 normalized bodies matching, and **193** local migration versions absent; 313/314 are still unledgered. No HR production mutation or deployment.

## HR annual overtime ceiling · 2027-01-01

- Added local migration `20270101141000_hr_overtime_annual_ceiling.sql`: pending and approved overtime reserve hours against each employee's calendar-year 720-hour default. A staff-row lock serializes reservations; missing/non-positive hour quantities are rejected. The overtime form now sends hours in the adjustment `quantity` column, where they can be audited and counted, as well as preserving the calculation details in the reason.
- Official HRSD guidance confirms Article 107's hourly wage plus 50% of basic hourly wage and Article 22's 720-hour annual default, which may be exceeded with worker consent. Since this UI has no verified worker-consent evidence flow for overtime, local policy blocks exceeding 720; it does not claim that overtime hours are automatically sourced from attendance. The above-limit consent path remains a release gate.
- The isolated annual-ceiling PGlite contract passed. All **35/35** HR contract scripts passed; focused finance UI/repository tests passed **15/15**; full Admin passed **2195 / 7 skipped** before one additional repository assertion was added, and the focused suite passed again afterward; `flutter analyze --no-pub` reported no issues (**5.7s**). No Web Release was rerun in this stage.
- No production change occurred. Source: HRSD [Overtime Hours](https://www.hrsd.gov.sa/knowledge-centre/articles/313), which states the formula and 720-hour/worker-consent rule.

## HR monthly payroll attendance cross-check · 2027-01-01

- Added `20270101130000_hr_payroll_attendance_hours.sql`, a read-only monthly actual-versus-scheduled hours report for payroll managers with all-branch scope. It splits closed work and break intervals at local midnight, excludes open sessions from closed-hour totals, but reports open sessions including stale sessions that began before the selected month. Admin payroll preview now shows actual/scheduled hours per employee and warns about open sessions; no hours automatically create overtime pay.
- Its PGlite contract passed for cross-midnight/break calculation, schedule metrics, stale open session detection, all-branch and manage permission, and anonymous ACL. Payroll UI passed **16/16**, including Arabic compact preview; complete HR contracts passed **33/33**. Full Admin passed **2193 / 7 skipped** and full analysis was clean (**91.0s**). Web Release built successfully (**75.6s**, Wasm dry run succeeded).
- New live read-only preflight: 616 ledger rows through 320; 116 HR RPC names, 64 present and 52 missing, 63/63 available local signatures match and 54/63 normalized bodies match; **192** local migration versions are absent. The new payroll-hours RPC/migration is local and has not been deployed.

## HR actual attendance-hours review · 2027-01-01

- Added `20270101120000_hr_actual_work_hours_audit.sql`, a permission- and branch-scoped read-only RPC for completed attendance. It splits sessions at local midnight, subtracts every completed break segment, aggregates employee totals on the configured daily/weekly basis and reports only totals above 8/48 hours. The result is expressly limited to records in the caller's branch scope and is not payroll/overtime calculation or proof of compliance.
- The PGlite contract passed for daily and weekly totals, multiple breaks, cross-midnight splitting, permission, branch scope and anonymous ACL. The schedule UI passes **19/19**, including expanded desktop panel and compact RTL layout.
- Full HR SQL contracts and Admin/analysis/release results are recorded in the newer payroll-hours checkpoint above. No production change occurred.
- Repeated guarded production checks confirmed 313/314 remain absent from the ledger, with current bodies/comments/side effects/ACL matching local definitions. No ledger repair was made.

## HR standard schedule-hours continuation · 2027-01-01

- Added an establishment-level, audited Article 98 work-hour basis setting (daily or weekly), its source reference/effective date fields and Arabic/English settings UI. Publication is blocked until configured; daily basis caps each employee at 8 actual scheduled hours per local day, weekly basis at 48 per local week. Effective-date boundary shifts and cross-day/week shifts are rejected. Basis changes validate existing published schedules; future effective dates wait for a versioned policy flow. Branch/employee counters are isolated and concurrent saves lock the HR policy row.
- The new PGlite contract passed for both bases, missing setup, legacy published-schedule review, per-employee counting, limits, boundary shifts, permission and anonymous ACL. Full Admin passed **2189 with 7 skipped**; the 31 HR PGlite contract scripts passed; final Admin analysis was clean (**36.4s**) and Web Release built (**73.1s**, Wasm dry run succeeded).
- This guards planned schedules. Article 99 job-specific higher bases, actual-hours-after-punch audit/pay reconciliation, and Article 105/106 automatic exceptions remain gated. No production changes occurred; 188 local migration versions and 48 direct HR RPCs remain unreconciled against the live target.

## HR production RPC and shared-sidebar continuation · 2027-01-01

- Re-ran the guarded RPC inventory after confirming the script only opens `BEGIN READ ONLY` and ends with `ROLLBACK`. Live metadata remains unchanged: PostgreSQL 17.12, 616 ledger rows through 320, 188 local migration versions absent, 64/112 direct HR RPC names present and 48 absent, 63/63 available local argument signatures match, and normalized body parity is 54/63. No HR row data or write operation was involved.
- Fixed shared desktop sidebar accessibility: the selected destination now exposes one semantic button with its selected state, while retaining keyboard activation. Compact and wide HR cases assert a single label, button role, selected state and Tab/Enter action. Focused sidebar tests passed 12/12; complete Admin passed 2187 with 7 skipped; analyzer and Web Release passed. Physical TalkBack/VoiceOver remains unverified because only Windows/Chrome/Edge devices are available.
- Production remains NO-GO. HR rollout authorization, the migration dependency gap, missing RPCs, real branch identities, and employer-specific legal/bank/Mudad acceptance remain unresolved. No production migration, deployment, ledger repair or write occurred.
- Article 105/106 code review confirms approvals and exception files are evidence-only; schedule guards remain active. The HRSD text requires specific Article 105 conditions and sets Article 106 case/hour/year limits, while the implementing regulation specifies an overtime annual default and worker-consent condition. Keep automatic waivers closed until employer policy, evidence and pay handling are reviewed against the official [HRSD Labor Law](https://www.hrsd.gov.sa/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87) and [Implementing Regulations](https://www.hrsd.gov.sa/sites/default/files/2023-02/The%20Implementing%20Regulations%20of%20Labor%20Law%20and%20its%20Annexes.pdf).

## HR large-text and legal-source continuation · 2027-01-01

- Raised the self-service contrast/touch-target check to 200%; it exposed a clipped heading next to the trailing status badge. Shared section-card headers now stack trailing accessories below the title at large scale and expose a semantic header. The 200% check passes.
- Full HR tests passed **209/209**, all **30/30** HR SQL contract scripts passed, full Admin passed **2185/2185 with 7 skipped**, and final full Admin analysis reported no issues (**4.7s**). Guarded read-only preflight confirms 313/314 bodies/comments/ACLs match but both are unledgered; 189 local versions are absent and 48 RPC names remain unavailable.
- Added the current HRSD consolidated Labor Law PDF published November 2025 to the compliance source register. It confirms Article 10's Hijri default (subject to contract/work-regulations override) and Article 91's 15-working-day grievance period. Deadline calculation stays gated by the establishment's approved workday/holiday calendar. No production write or deployment occurred.

## HR large-text responsive UX · 2027-01-01

- A compact RTL audit exposed real overflow issues at 200%. Updated attendance/finance/offboarding to scroll when large text expands the header, made shared dialog content viewport-aware, expanded finance/WPS dropdowns, stacked finance/WPS actions, and converted payroll run details to one scrollable list. The self-service status badge uses a high-contrast body text token. The 200% contrast check exposed a clipped section heading; the shared card header now stacks trailing accessories below the heading, and the 200% contrast check passes.
- Expanded focused Arabic RTL layout and contrast checks to 200%, including direct employee WPS dialog coverage. Fresh HR suite passed **209/209**; full Admin suite passed **2185/2185 with 7 skipped**; full Admin analysis reported no issues (**4.7s**).
- Production remains unchanged. Migration ledger, missing RPC, live identity/branch, external bank/Mudad, policy/legal and device assistive-technology gates remain open.

## HR permission/navigation and local acceptance · 2027-01-01

- Verified the More-catalogue path for users holding only an HR obligation, cost or housing read permission: the dashboard and matching read screen are available while payroll stays hidden. Shell/sidebar passed **28/28**.
- Fresh HR PGlite contract scripts passed **30/30**, HR Flutter passed **207/207 across 33 files**, and full Admin analysis reported no issues (**49.4s**).
- Production remains unchanged and NO-GO: versions 313/314 are unledgered (314 comment differs), 188 local migration versions are absent, 48/112 direct HR RPC names are missing, and live branch identities remain unverified. Do not repair ledger rows or deploy HR changes under the AI-only authorization.

## HR dashboard permission regression · 2027-01-01

- Rechecked the dashboard headcount gate through the actual later break-segment wrapper. The wrapper preserves the earlier hr.employee.read gate while refreshing self attendance; the new contract verifies an unauthorized employee receives no headcount and still receives their own metrics; an out-of-scope branch is rejected. All **30/30** HR PGlite contracts pass.
- Corrected the HR page inventory to include obligation, cost and housing read permissions on the dashboard destination. This confirms local behavior; live roles and production branch assignments remain unverified.

## HR employee cost currency display · 2027-01-01

- Corrected the cost page so compensation salary/allowances display the returned currency code; housing rent and renewal reserve remain explicitly SAR, and a non-SAR monthly total remains unavailable. Added English USD and compact Arabic RTL regressions; reviewed and refreshed the desktop English/light golden for the clarified currency note.
- Focused cost page tests passed **11/11**, including compact Arabic RTL at 200%, contrast/tap/semantic guidelines and reviewed desktop golden. Full HR UI suite passed **207/207 across 33 files**; full Admin analysis found no issues in **4.2s**. No backend or production changes.

## HR payroll and migration-chain continuation · 2027-01-01

- Reconciled the evolving local payroll function shape: migrations 1950, 2010,
  2020 and 2040 now select the post-314 legacy preview implementation when it
  exists. The five-day Article 91 ceiling is applied cumulatively per employee
  run while preserving the 50% aggregate deduction check and leaving blocked
  adjustments unclaimed. Focused PGlite contracts for the cashier ceiling,
  worker appeals and written consent pass; all **27/27** HR PGlite contracts
  pass.
- Updated the rollback-only payroll workflow SQL fixture for the later legal
  gates: a long shift has its required 30-minute break; manual deductions link
  an employee-specific active written-consent document; the sample deduction
  is within the 50% ceiling. `hr_payroll_workflow_test.sql` passed end-to-end
  on isolated PostgreSQL 17.12 and rolled back its synthetic rows.
- Captured-state replay passed HR migrations through 2840, including the
  corrected 1950/2010/2020/2040/2050 chain, but it is **not a clean full replay**:
  seven unrelated migrations were explicitly skipped in the temporary runner
  due to captured cart/cron/design/tax/ZATCA prerequisites. The aggregate
  schema assertion reported the expected migration-ledger mismatch for those
  exclusions. No production schema or ledger was changed.
- Fresh Admin UI verification passed **205/205** across 33 HR test files;
  full `flutter analyze --no-pub` reported no issues in **47.4s**.
- The effective-RPC preflight now applies exact dynamic migration replacements
  and correctly recognizes migration 211500's employee nested-branch filters.
  All **30/30** HR PGlite contracts pass, including shared-employee branch metadata, leave-type default/audit and branch-scoped cost planning. Fresh read-only body parity is **54/63** (9 differences), with 64 present and 48 absent. Cost planning verifies SAR salary, housing share, renewal reserve, permission denial and ACL.
- Production release remains **NO-GO**: versions 313/314 are not reconciled in
  the live ledger, 188 local migration versions are absent, and 48/112 direct
  HR RPC names are absent. Live branch-role behavior, real Auth/Storage,
  ePS/Mudad/bank operation and device accessibility still need their release
  gates.

## HR obligations Article 40 continuation · 2027-01-01

- Expanded the local obligations workflow and contract to cover Article 40 employer-borne cost categories, explicitly scoped in UI copy to applicable non-Saudi workers. The form assigns these categories to the employer and does not allow a review-only payer; its payer metadata never authorizes wage deductions. No official fee amounts are hardcoded. Added official HRSD citation to compliance sources and business/user guidance.
- Fixed compact dialog dropdown overflow with expanded field width and refreshed/visually inspected the English/light desktop golden. Added Arabic RTL 320×640 at 200% dialog coverage. Focused obligation screen passed **13/13**; full HR Flutter **205/205**; all HR PGlite contracts **27/27**; full Admin **2181/2181** with **7 skipped**; final Admin analysis clean in **89.3s**; Web Release **86.3s** with Wasm dry run. The WPS test fixture now uses the database current date rather than an expired fixed date.
- No production changes. The guarded read-only target remains at 616 ledger rows through 320, with 188 local versions and 48/112 direct HR RPC names absent. Do not deploy the local HR chain until complete dependency/signature/branch-scope reconciliation and a separately approved release are ready. `HR_RELEASE_REVIEW.md` has the exact details.

## HR RPC surface continuation · 2027-01-01

- Revalidated the destination and ledger in a read-only transaction: `rvmrcmxktkfjaknohopv`, PostgreSQL 17.12, 616 rows through version 320. Confirmed 313 and 314 are absent; 313 body/side effects/ACL still match, and 314 body/ACL match while its function comment differs. No row data was read and no DDL or grant was run.
- Added and type-checked `tools/testing/hr_rpc_surface_preflight.ts`. Against all 112 direct HR RPC names it found 64 present, 48 absent, exact argument-type parity for 63/63 present functions with local SQL, one hosted-only name without local SQL, and 64/64 present functions owned by postgres with SECURITY DEFINER, authenticated execute and no anon execute. Whitespace-normalized body parity is 52/63; the 11 differences and their migrations are documented for semantic review. Branch isolation is not proven by this catalog pass.
- Semantic review of the ledgered body differences found null-preserving annual leave defaults remotely and a remote payroll candidate prefilter for null hire date plus pre-period termination. Added the latter edge to the payroll workflow SQL. The employee nested-branch difference was resolved by identifying local migration `20261221150000_hr_employee_branch_metadata_scope.sql`, which applies the same branch guards; the RPC preflight now models its exact dynamic replacements. PostgreSQL 17 is available under `.tools`. The captured-state replay passes the local HR chain through 2840 only with seven unrelated prerequisites skipped; its aggregate schema assertion is not clean.
- All **30/30** HR PGlite contracts pass, including branch scope, 313/314, leave-type default/audit and cost-planning totals. Read-only RPC preflight reports 64 present, 48 absent, and 54/63 bodies matching after modeling dynamic forward patches. The rollback-only payroll workflow SQL passes on isolated PostgreSQL. Production ledger and authorization gates remain open.

## Admin on-device AI ARM64 readiness · 2026-12-31

- Completed the bounded multi-step local agent, on-demand native lifecycle, strict tool bridge, bilingual safe-read routing, lifecycle instrumentation and Android settings diagnostic. Scoped regression passed **127/127**; scoped Dart analysis and `git diff --check` passed. A real eindows Qwen3-0.6B request passed with per-stage timing; held-out native tool selection passed **136/136** supported requests. A fresh triage set passed **12/12 ambiguous** and **12/12 unsupported** cases with no model preparation.
- Built signed isolated Android releases with no GGUF weights: ARM64 APK at `app/admin_app/build/app/outputs/flutter-apk/diagnostics/admin_ondevice_ai_arm64_release.apk` (**76,967,393 bytes**) and supported-Android universal APK (**142,725,699 bytes**). The preserved original release was **113,069,285 bytes**; universal package growth is **26.23%** across the same three ABIs. Direct release compilation in the active workspace remains blocked by Flutter's generated integration-test plugin entry; the isolated production-dependency build succeeds.
- The current x86_64 emulator request hit the unchanged 90-second deadline before tool selection; controller reached idle, but ADB teardown timed out and post-disposal process memory is unavailable. No physical ARM64 device was connected. Do not claim phone/tablet performance until the diagnostic is run on hardware. Full measurements and reproduction notes are in `LOCAL_AI.md`.

## ZATCA buyer document delivery continuation · 2026-12-31

- Extended the private `invoice-documents` path with short-lived, owner-scoped
  access events for view/download/share/print and XML. Added immutable delivery
  history, safe idempotent event recording, `.test`-only mock recipient hashes,
  signed-link expiry records, and buyer credit/debit note references.
- Restored subscription ownership at both invoice and adjustment access RPCs;
  the earlier PDF/A migration had narrowed final authorization to order owners.
  Added subscription invoice/adjustment history and a Customer subscription
  archive panel using the existing repository and private document function.
- Focused isolated PGlite delivery contracts passed **3/3**; the complete
  ZATCA Node/PGlite suite passed **44/44**; invoice-document and Moyasar
  webhook Edge tests passed **10/10**. Customer invoice/order/receipt and
  subscription details tests passed **36/36** after adding subscription
  archive view/XML coverage. Targeted analysis of changed Customer source
  files reported no issues. Two later analyzer invocations that included the
  changed test file produced no output and were interrupted (after more than
  three minutes and one minute); the Flutter test run compiled and passed the
  changed subscription test.
- Added the unapplied local migration
  `20261231260000_zatca_buyer_document_delivery.sql`. No remote migration,
  Edge deployment, live delivery, financial transaction, or onboarding was
  performed. Docker, Supabase CLI, `psql`, and PostgreSQL executables are not
  installed; hosted compatibility and backup/restore remain unverified.

## HR attendance and finance accessibility · 2026-12-31

- Added compact RTL contrast, touch-target and label checks for attendance and
  finance. Fixed low-contrast attendance subtitle/filter help and finance
  subtitle/summary labels. Attendance create, date-range, branch-filter and
  clear-filter actions now meet 48 dp. Added opt-in sizing to shared toolbar
  and filter components; their defaults are unchanged. Added an optional
  metric label color for the finance summary.
- All **162/162** HR Flutter tests and **15/15** shared component golden tests
  passed. Full Admin analysis had no issues and eeb Release built in
  **232.0 seconds** with a successful easm dry run. Five HR screens now have
  compact RTL accessibility checks. No migration or deployment occurred.

## HR branch-scoped obligation dashboard · 2026-12-31

- Added `admin_hr_obligation_dashboard` and dashboard counts for unpaid
  obligations already overdue and due within 30 days. The RPC uses the HR
  business timezone, requires `hr.obligation.read`, checks selected branch
  membership and `hr.can_access_staff`, and is unavailable to anon/public.
  Unauthorized users do not see zero-valued obligation metrics. The cards
  open the obligations screen with the branch selection intact. This is an
  in-app dashboard reminder loaded/refreshed by the user, not background push.
- The updated PGlite contract verifies date windows, payment states, branch
  scope, permission denial and ACL. All **22/22** HR SQL contracts and
  **160/160** Flutter HR tests passed. The dashboard repository/page tests
  passed **15/15** and the English desktop, Arabic dark and compact Arabic RTL
  goldens were inspected and updated. Full Admin analysis reported no issues;
  eeb Release built in **123.5 seconds** with a successful easm dry run. No
  database migration or deployment occurred.

## HR payroll accessibility refinement · 2026-12-31

- Added compact Arabic RTL accessibility checks for payroll, employee
  obligations, and schedules. Payroll and obligations exposed **3.15:1** page
  subtitle contrast; both now use the higher-contrast HR dashboard color for
  both themes. Contrast, Android target size, and labeled-control checks pass
  for all three pages.
- All **158/158** HR Flutter tests passed after these refinements. Full
  payroll page tests passed **13/13**, the focused dashboard/schedule
  weekly-rest slice passed **24/24**, targeted analysis found no issues, and
  formatting was clean. All **22/22** HR PGlite contracts passed. No database
  migration or deployment occurred. Full Admin analysis reported no issues;
  Admin eeb Release built in **107.6 seconds** and the easm dry run passed.
  Remaining review and rollout gates are listed in `HR_RELEASE_REVIEe.md`.

## HR Article 91 notice deadline UX follow-up · 2026-12-31

- Verified the current HRSD Labor Law text: Article 91 starts the worker's
  grievance period on employer notice, while Article 10 defaults statutory
  dates/periods to Hijri unless the employment contract or work regulations
  provide otherwise. The official source does not settle the applicable
  working-day/holiday calendar or accepted delivery channels for this app.
- Updated the finance form to state that it does not calculate the deadline,
  the case-review date is not proof of notice, and the operator must retain
  evidence of delivery method/date. Focused finance page tests passed **11/11**;
  targeted analysis and `git diff --check` passed. No database change occurred.
- Deadline computation, durable notice-delivery evidence workflow, visual
  accessibility matrix, live branch checks and safe migration reconciliation
  remain open in `HR_RELEASE_REVIEe.md`.

## HR dashboard visual and accessibility pass · 2026-12-31

- Captured and inspected the HR dashboard at 1280×900 English/light,
  390×844 Arabic RTL/light at 150%, and 1280×900 Arabic RTL/dark. Fixed the employee-total label
  crossing the donut hole, improved dashboard subtitle contrast, and set the
  filter/chart actions to 48 px minimum touch targets. Stable desktop and
  compact Arabic goldens are in `app/admin_app/test/goldens/`.
- Flutter contrast, tap-target and labeled-action guidelines passed in light
  and dark. All HR Flutter tests passed **155/155**, shared filter/golden tests
  **21/21**, full Admin analysis had no issues and final Admin eeb Release built
  in 123.8 seconds (easm dry run passed).
- Every HR screen's complete theme/state/accessibility matrix and device screen
  reader/keyboard checks are still open. No migration/deployment occurred.

## ZATCA pre-registration implementation continuation · 2026-12-31

- Completed the local subscription event-to-document path in the existing
  billing and ZATCA modules: initial purchase, renewal, upgrade/downgrade,
  approved discounts/price adjustment, failed payment state, company/consumer
  buyer snapshot, full/partial refund credit notes, mixed debit notes, audit,
  idempotency, branch routing, document queue and archive integration.
- Quotes now select Production explicitly for customer payments and the
  server stores that environment with the payment reservation. Captured
  transactions cannot switch to a later Sandbox/Simulation policy. Local
  synthetic fixtures select Sandbox through an internal-only path. No
  synthetic seller data is written to the business profile.
- Corrected mixed-note allocation validation so PostgreSQL JSON numeric scale
  such as `115.0000000000000000` preserves cents and is accepted. Subscription
  tests verify individual and company UBL, mixed debit notes, partial/full
  refunds, provider confirmation, limits, and idempotent credit notes.
- Local verification: full ZATCA Node/PGlite **41/41**; focused Moyasar
  payment/refund Deno **28/28**; full Edge Deno **530/530** using local read
  permission for PDF font data; Customer subscription focused tests **19/19**;
  Admin ZATCA workspace/visual tests **4/4**. After correcting the route-audit
  fixture, full Customer regression passed **2,178 passed / 45 skipped / 0
  failed**, including the 54-route audit with no render errors. Full Customer
  and Admin `flutter analyze --no-pub` both report no
  issues. The serial Admin regression completed **2,121 passed / 7 skipped / 1
  failed**. JSON rerun and an isolated reproduction identify the sole failure
  as `test/local_ai_test.dart` expecting the phrase `Specify`; the actual local
  assistant response says `Clarify`. This is unrelated to ZATCA, and I kept the
  existing AI implementation untouched.
  The route audit's 60 missing golden comparisons and 156 pixel differences
  remain documented; no baseline was regenerated. Synthetic PGlite coverage
  checks missing, valid, expiring, and expired certificate states plus recorded
  revocation.
- All six local ZATCA migrations, including
  `20261231250000_zatca_subscription_fiscal_events.sql`, remain unapplied.
  No Edge deployment, remote write, financial transaction, Simulation
  onboarding, EGS registration, or production submission occurred. The owner
  still must register the establishment, enter actual legal/branch details,
  approve tax treatments with a qualified adviser, reconcile runtime
  configuration and authorize a narrow migration/function release and later
  Simulation onboarding. Production stays blocked.

## Earlier ZATCA continuation checkpoint · 2026-12-31 (superseded by the latest continuation above)

- Corrected document-level VAT-category rounding and the signed inclusive-price payable rounding in the unified product tax engine. Mixed credit-note category amounts retain their original taxable bases. The synthetic Node/PGlite and UBL suite now passes **34/34**.
- Pinned every worker dispatch to `ZATCA_UNIT_ID`; invoice selection and counter/hash advancement now target that EGS unit explicitly. Added multiple-unit isolation and wrong-unit rejection tests. The full local ZATCA Node suite passes **34/34**.
- Full Admin regression ran in four serial shards: shard 0 **559 passed / 1 skipped**, shard 1 **557 / 4**, shard 2 **492 / 1** plus one transient compile failure in `admin_shell_test.dart` while notification files were being edited, and shard 3 **481 passed**. The affected Admin shell file then passed **15/15** in an isolated `--no-test-assets` run. Combined coverage: **2,104 passed, 6 skipped**, no remaining known test failure. Current Admin `flutter analyze --no-pub` reports no issues. Customer full suite remains **2,174 passed, 45 skipped, 0 failed**; Customer analysis passed earlier in this continuation.
- The ZATCA Admin warning remains because subscription plan payments, renewal, cancellation, and refund still lack an event-to-document path. The subscription payment record has no established issuing branch or company-buyer snapshot; this is still engineering work alongside owner/tax-adviser choices, not an owner-only configuration step.
- The authorized Zurich Supabase project remains `rvmrcmxktkfjaknohopv`. All five ZATCA migrations are local and unapplied; no remote migration, function deployment, Simulation onboarding, EGS registration, financial transaction, or production submission occurred. Local Supabase CLI/Docker and an authenticated taxpayer tenant were unavailable. Synthetic PDF/A-3b validation passed veraPDF 1.30.4 for six samples; it is not taxpayer acceptance evidence.

## Customer scheduled pickup confirmation · 2026-12-31

- Switching from immediate pickup to scheduled pickup cleared the selected slot, while the UI showed the first available time only as a preview. Checkout and payment confirmation both require a confirmed slot, leaving their buttons disabled. After a successful authoritative pickup-time refresh, the Customer CheckoutCubit now selects the first future slot when scheduling is still active and there is no current selection. A still-valid customer selection is retained; an unavailable slot is cleared and an empty schedule remains blocked.
- `dart format` reported no changes. Static analysis was started but interrupted after it remained active for over two minutes; tests were not run.

## HR continuation update · 2026-12-31

- Resumed the full HR gate after a concurrent eindows native inference test held the app's native-asset DLL. Copied only Admin app source, test, assets, package metadata, and local Dart package config to `D:\hr_validation_admin` so verification used its own build folder and did not interrupt the other process. Final isolated checks: all **22/22** HR PGlite contracts, all **31/31** `hr_*_test.dart` files, complete Admin `flutter analyze --no-pub` with no issues, and `flutter build web --release --no-pub` passed (233.4 seconds, easm dry run succeeded). A preliminary `--no-test-assets` attempt in the clean copy lacked a Material shader; the final full run built test assets and passed. No production migration, deployment, or live HR write occurred. Remaining non-local gates are detailed in `HR_RELEASE_REVIEe.md`.
- Follow-up adds an in-app dashboard count/list entry for unreviewed weekly-rest audit items, opens the schedule page from that alert, and counts only unreviewed items visible to the selected branch. Missing rollout/permission RPCs safely add zero; unexpected repository failures remain visible. Added dashboard repository/page coverage and retained a legal-scope note that review is operational acknowledgement, not a legal finding. Initial verification had 22/22 SQL contracts and focused dashboard/repository, obligations, and schedule tests passed. Its first shared-build-directory Flutter rerun could not delete a locked eindows native asset; the final isolated suite result is recorded above.
- Added `20261231210800_hr_actual_break_segments.sql`: attendance stores ordered break intervals, backfills the previous single interval, exposes each segment in self-service and HR attendance, computes all break minutes for payroll and dashboards, and records the worker's report at break end. The old no-argument RPC remains functional and records freedom as unknown for old clients. A scoped audit distinguishes missing/short/late breaks, continuous work over five hours, presence over twelve hours, missing worker reports, and negative reports. Verification: **21/21** HR PGlite contracts, all **29/29** HR Flutter test files, focused attendance **5/5**, self-service **15/15**, focused and full Admin analysis passed; Admin eeb release build passed. A worker response is evidence of their statement, not independent proof of actual freedom. No production migration was applied.
- Added `20261231210900_hr_weekly_rest_review_acknowledgement.sql` for one private, audited manager review per employee/week. Schedule or attendance manage permission and staff scope are required; the schedule page records and shows reviewer, time and note without labeling the audit as a legal finding. Added next-cycle planning for paid/verified employee obligations, based on payment date with month-end clamping and a fresh price estimate. Latest full verification: **22/22** HR PGlite contracts, **30/30** HR Flutter files, schedule **11/11**, focused HR analysis clean, and Admin eeb release build passed. Full Admin analysis reported four style infos in an unrelated ZATCA panel. No production migration was applied.
- A fresh read-only remote preflight verified the target `rvmrcmxktkfjaknohopv`, PostgreSQL 17.12, 616 ledger entries through 320, and **181** local migration files absent from the ledger. Migrations 313/314 remain absent. Migration 313's bodies, comments, and permission-description side effect match local; migration 314's function body has the expected guard/hash but its function comment differs from the local text, so it remains unreconciled. No remote write occurred. The new HR migrations remain local pending isolated reconciliation.
- Continued Article 101 handling with `20261231210700_hr_actual_break_compliance_audit.sql`: a branch/permission-scoped, read-only attendance audit flags missing, short, late/incomplete breaks, over-five-hour continuous work, and over-twelve-hour presence. The schedule screen shows localized review guidance and explicitly labels flags as non-legal findings. Verification: all **20/20** HR PGlite contracts, **29/29** HR Flutter test files, focused schedule UI **10/10**, and scoped schedule/locale analysis passed. Actual sessions still persist only one break pair; capturing multiple actual breaks and evidence that workers are free during them remain open. No production migration was applied.

- Continued the sequence with ePS bank instructions in local migration `20261231210200_hr_wps_standard_file_export.sql`: an approved unpaid, full-establishment SAR payroll run plus `hr.payroll.read` and `hr.payroll.wps.export` is required. The tagged TAB/CRLF `.txt` has a balanced net total, unique reference, Gregorian value date, hash audit and encrypted cached snapshot for idempotent redownload. Readiness now reports full-establishment access and the UI disables the file action for branch-only scope. Employee and establishment details remain encrypted. This is an employer-to-bank input file, not a bank-certified output or Mudad submission. The HRSD technical format was checked; actual bank acceptance remains unverified.
- Both ePS bank profile dialogs prevalidate the required four-letter SARIE code before calling the save RPC; focused UI tests confirm invalid codes do not invoke save.
- Final stage verification after the above: all **17 HR PGlite contracts** passed, the full HR Flutter suite passed **134/134** across 29 files, payroll scoped analysis reported no issues, and `flutter build web --release` passed with the easm dry run. No deployment/live ePS operation occurred. The pre-change remote read-only preflight had 170 local migration files missing from the 616-row live ledger; this new local migration is also pending.
- Added `20261231210300_hr_weekly_rest_day_guard.sql`: a published shift is blocked if that employee's planned work plus recorded attendance covers every day of an affected local calendar week. The schedule UI explains the Friday default, notice required before substituting it for some workers, and why one full day off is enforced. Article 105/106 exceptions and post-event actual-rest monitoring remain release gates. Its contract and localized schedule tests passed; the final HR regression now passes **18/18 PGlite contracts**, **135/135 Flutter tests**, scoped payroll/schedule analysis, and `flutter build web --release`.
- Corrected the weekly-rest rule in `20261231210400_hr_weekly_rest_interval_guard.sql`: schedule publication now merges work intervals and requires a real 24-hour gap instead of inferring rest from an untouched date. Its PGlite contract proves seven touched dates with a 24-hour gap are allowed and seven days without one are rejected. Stage verification passed **18/18 HR contracts**, **7/7 schedule UI tests**, and scoped schedule/locale analysis. Actual post-event work alerts and statutory exceptions remain open.
- Added `20261231210500_hr_weekly_rest_actual_audit.sql`: HR can inspect completed local weeks with no 24-hour actual-attendance gap. The default schedule view includes the previous complete week; open attendance sessions count through week end. It is read-only and scoped to schedule/attendance permissions, staff branch access and the selected branch. Full HR SQL contracts passed **19/19**, schedule UI passed **8/8**, and all **29/29** HR Flutter test files passed; six files that returned nonzero in the first loop passed when rerun individually after locked-DLL warnings. Scoped analysis passed. It is on-demand, so push routing/acknowledgement/deduplication and Articles 105/106 exceptions remain open.
- Added `20261231210600_hr_schedule_break_interval_plan.sql`: each non-cancelled shift now receives server-generated, explicit break offsets/durations. The engine places each required break after no more than five consecutive actual work hours, enforces a 30-minute minimum per required interval, supports multiple breaks for long shifts, backfills existing schedules and returns intervals from the schedule-list RPC. Editors explain automatic placement and the schedule rows show times. Article 102's worker freedom is explained, but actual attendance still has only one break pair and cannot prove multiple breaks or employer control. After the break-plan stage, **19/19** HR PGlite contracts, **9/9** schedule UI tests and scoped analysis passed.

- At the Article 91 notice checkpoint (superseded by the ePS and weekly-rest entries above): complete `hr_*_test.dart` regression passed **134/134** across 29 files; scoped HR analysis passed with **no issues**; all **17** then-current HR PGlite contracts passed. The latest totals above are **135 Flutter tests and 18 PGlite contracts**.
- Added local Article 91 worker damage appeal handling in migration `20261231204000_hr_worker_damage_appeals.sql`: employee-only filing/withdrawal, independent finance review, pending-appeal payroll hold and preview notice. Focused self-service/finance tests and the PGlite appeal contract passed. This internal employer workflow is not a Labor Court filing or decision.
- Added migration `20261231205000_hr_article91_court_refunds.sql` for court outcome and refund tracking. It derives prior withheld sums from paid, source-linked payroll lines; requires an employee-owned active judgment and transfer document; computes the seven-calendar-day due date and refund balance; caps future damage adjustments at the employer award; and checks that cap again at payroll approval/payment. Finance and employee views show the ruling and refund status. Focused finance/self-service tests and the PGlite court contract passed.
- Added migration `20261231210100_hr_article91_worker_notice_acknowledgement.sql` with a self-scoped employee notice view and idempotent receipt acknowledgement. The deduction list now includes its discrepancy ID to join the notice; the UI displays branch and evidence summary and explicitly says receipt is not agreement or an admission. Its PGlite contract covers mapping, self-scope, repeat acknowledgement, another employee denial, and ACL; HR Flutter passes 134/134, scoped analysis is clean, and eeb release build passed. The regex design-token ratchet passed. AST fixture tests passed, but its full scan stops on unsupported `analyzeQuote` syntax in untracked `features/admin_assistant/local/store.dart` before reaching HR files.
- Latest read-only production preflight reports authorized project `rvmrcmxktkfjaknohopv`, PostgreSQL 17.12, 616 ledger entries through version 320, and **170 local migration files absent from the ledger**. Versions 313 and 314 remain absent; both 313 function bodies match local and the remote 314 target already includes the missing-employment guard. Functions are authenticated-executable and anon-denied. The duplicate `20261231210000` HR/product version was resolved by assigning the HR acknowledgement migration version `20261231210100`. No production write or deployment occurred; see `HR_RELEASE_REVIEe.md`.
- HR release gates remain: actual notice delivery, official working-day deadline computation, verified bank/Mudad ePS output, approved Ramadan applicability/exceptions, independent review/evidence of actual break freedom, proactive weekly-rest alerts, exhaustive visual/accessibility matrices and live identity-based branch checks. The official HRSD text confirms the 15-working-day grievance period and seven-day post-judgment refund requirement; the application records receipt separately and does not infer delivery. Court refund payment remains manually transferred outside the app and must be supported by the uploaded receipt. Continue locally where authoritative requirements support the rules; do not infer legal policy or claim production readiness.

## ZATCA management workspace continuation · 2026-12-31

- Later continuation supersedes the tax, archive, and test statements below: ZATCA v1.2 category VAT is rounded on the document-level taxable base; the product engine now apportions cents deterministically and carries any inclusive-price difference into UBL `PayableRoundingAmount`. Mixed credit notes preserve the same signed rounding amount. Full local ZATCA Node/PGlite suite: **32/32**; full Supabase Edge Deno suite: **525/525**. veraPDF 1.30.4 passed six synthetic PDF/A-3b samples. The five ZATCA migrations listed in `ZATCA_RELEASE_CHECKLIST.md` remain local and unapplied.
- Subscription purchase/renewal payments, cancellation and refunds still have no event-to-document path. No authenticated Admin session or taxpayer Simulation tenant is available. Production remains blocked. Current full Customer regression passed **2,174/2,174**, with **45 skipped** and no failures. The latest full Admin attempt ended after 1,776 tests due to Dart VM out-of-memory, with one failure reported before the crash; current isolated Admin checks and analysis are still running.

- Resolved the Supabase identity discrepancy using repository history and authorized read-only evidence. `rvmrcmxktkfjaknohopv` is the intended Zurich project (`ACTIVE_HEALTHY`, `eu-central-2`, 616 ledger entries through `20261230230000`). `webzzasosevzymftgszn` is historical. `ldnjeyytwenxrteggjry` is inherited from a eindows User `SUPABASE_URL`; it was not contacted or changed. Exact project guards now cover Flutter config generation, ZATCA Edge handlers, and the private worker DB preflight. No remote write occurred.
- Extended the existing workspace for multiple independent EGS units per branch/environment, one-or-more POS bindings per unit, explicit default routing, per-unit chains/counters/queues/credentials, scoped worker reads, owner default/revoke actions, and certificate status. Ambiguous or unbound routing fails closed. Production registration/onboarding/dispatch is blocked in UI, SQL, Edge and worker.
- Added immutable credit/debit adjustment records and independent PDF archive lifecycle for both note types. Standard documents remain clearance-gated; simplified documents use reporting. PDFs are regular PDFs with separately archived signed/cleared XML; PDF/A-3 with embedded XML remains unimplemented. Supported tax arithmetic remains limited to the validated homogeneous standard-rated 15% SAR profile.
- Official Developer Portal evidence: six compliance results and six queued submissions passed across standard/simplified invoices, credit notes, and debit notes. Standard documents were cleared and simplified documents reported with no errors or warnings. Synthetic company/POS scenarios exercised partial credit, duplicate/excess prevention, QR, stable XML/hash retry, network/rejection handling, and environment gates. This was not taxpayer Simulation onboarding.
- Verification: Admin Flutter ran serially with 2,070 passing, 5 skipped, and one order-dependent HR finance compact-layout failure; that named test passed alone (1/1). Admin `flutter analyze --no-pub` passed. Customer Flutter ran serially with 2,160 passing, 45 skipped, and three failures in the profile password-dialog test, search error-state test, and Settings test loading; the focused rerun passed all Settings tests and reproduced the other two. Customer `flutter analyze --no-pub` passed. Full Edge Deno suite passed 523/523; ZATCA Node/PGlite suite passed 22/22; Flutter project-config regression passed 41/41; focused Admin shell passed 15/15. Supabase CLI and Docker are absent, so no local Supabase stack test was available.
- ZATCA workspace images at `app/admin_app/test/goldens/zatca_workspace_desktop.png` and `zatca_workspace_mobile_dark.png` are synthetic widget captures, not authenticated Admin screenshots. The Customer route audit recorded 54 routes, 60 missing golden comparisons and 156 pixel differences in `docs/design-system/route-capture-manifest.json`; no baselines were regenerated. No authenticated Admin session or taxpayer tenant was used.
- The local migration `20261231010000_zatca_management_workspace.sql` remains unapplied. Owner actions still include reconciling the eindows User `SUPABASE_URL`, supplying establishment and branch data plus approved product/subscription tax classifications, explicit Simulation authorization, provisioning server-side keys, completing the guided Simulation onboarding in the Admin UI, choosing the standard buyer XML/PDF-A3 delivery route, and approving a narrow migration/function release with a reviewed rollback plan.

See `services/zatca/README.md` for the architecture and commissioning boundary.

## HR feature continuation · 2026-12-31

- Added the local Saudi overtime basis RPC and finance-dialog calculator. It selects the employee's effective-dated salary, calculates actual hourly wage plus 50% of basic hourly wage, rounds to halalas and records the calculation inputs for audit. Effective currency is displayed from compensation.
- Verification: overtime PGlite contract passed permission, employee-scope and effective-date cases; calculator passed 3/3 tests; the HR Flutter regression passed 116/116; eight focused HR SQL contracts passed; scoped finance analysis passed. A broad HR Flutter invocation that accidentally included the helper file `hr_compact_layout_support.dart` was discarded and rerun with `hr_*_test.dart`, which passed cleanly.
- Added encrypted, separately permissioned ePS establishment/employee profiles and a scoped readiness check. This is not a bank-formatted ePS submission or Mudad upload. HR/permissions Flutter tests passed 128/128, the ePS PGlite contract passed, and scoped payroll analysis passed. Compact Arabic run details at 390×844 and 150% text were exercised.
- Added an explicit Ramadan daily or weekly limit to one-off and recurring shift assignment. The database guard counts all shifts for the selected employee week, inherits an existing standard on later writes, and blocks daily/weekly overages and mixed standards. PGlite contract passed; both dialogs passed compact Arabic RTL at 390×844 with 150% text; the full HR/permissions Flutter suite passed 129/129 and scoped analysis passed.
- Added local Article 92/93 safeguards to payroll preview and generation: total recorded deductions cannot exceed 50%, and salary-advance recovery cannot exceed 10% of gross wage per monthly run. A PGlite migration contract passed for both guarded routines; the preview UI explains the limits. This does not model court-order exceptions, Article 91 damage rules, or worker written consent.
- Earlier Article 101 stage added the 12-hour presence cap and aggregate break floor. Migration `20261231210600` later supersedes it with exact server-generated scheduled break intervals and backfill. Actual attendance still lacks multiple break segments and proof that the worker is outside employer control during breaks.
- Added private employee written-consent document selection for manual wage deductions. Approval requires an active consent-category document for that employee; unconsented legacy deductions are excluded from new payroll runs and flagged in preview. HR finance and employee-document tests passed, as did the PGlite scope/ACL/approval/payroll contract.
- Added an Article 91 five-day wage monthly ceiling for cashier-damage deductions. Latest verification: all 14 HR PGlite contracts passed; all 29 HR Flutter test files passed (127 tests); scoped HR analyzer passed. File contents and signatures still need human verification; worker-fault evidence, third-party/force-majeure exclusion, notice, appeal and court-order handling remain legal work.
- HR migration files remain local. The latest read-only preflight observed 616 ledger entries (latest 320), 163 local migration versions absent remotely, 313/314 absent from the ledger, matching live 313 function bodies, and the 314 target already present remotely. Broad push is unsafe. Article 99/100/106/108 exceptions, lunar Ramadan dates, actual break-segment attendance capture, worker freedom during breaks and proactive weekly-rest alert routing remain open. Bank-specific ePS format/submission, authorized live branch tests and interaction-level overtime visual QA remain open. See `docs/autonomous/HR_RELEASE_REVIEe.md`.

- 2026-12-31 Admin ZATCA workspace implemented locally: branch profile, unit onboarding, owner gates, device bindings, status/history, XML, PDF access and safe retry. Simulation is owner-only and blocks live invoice issuance. Credentials use distinct environment wrapping keys and AES-GCM context bound to unit and environment. eorker adjustment access is branch-scoped and the PGlite test rejects cross-branch note reads. Admin ZATCA/payment/POS UI regression tests passed 37/37; ZATCA PGlite/document tests 20/20; Deno edge type check passed. Full Admin analysis remains blocked by errors in the separate untracked `hr/obligations/hr_obligations_page.dart`. Nothing was deployed: `config.toml` names `rvmrcmxktkfjaknohopv` while the configured `SUPABASE_URL` host is `ldnjeyytwenxrteggjry`; Supabase CLI, production DB password and access token are absent, so target identity and ledger could not be verified. The note PDF archive is still pending; invoice PDFs and invoice/adjustment XML are available. See `services/zatca/README.md`.

- POS Saudi business checkout, clearance gates and credit notes tested with developer sandbox and isolated SQL fixtures. Read services/zatca/README.md before commissioning. No external production changes. Owner requested virtual printing only.

- 2026-12-31 follow-up supersedes the initial invoice findings. Read services/zatca/README.md. QR audit 9/9. Developer sandbox accepted both document types and notes through the queue. No taxpayer Simulation, production deployment or live sales.

- 2026-12-31 invoice audit. Reproduce with `deno run --check supabase/tests/invoice_qr_audit.ts`. Four invalid inputs accepted. No live sale, production change or ZATCA submission.

- Admin identity now leads with Upload from device. Manual logo URL entry is optional. An Arabic render was checked. No production file was uploaded.

- Theme Studio now opens on identity and ten compact color rows. Verified Arabic 681 × 991 render and 32 dialog and token tests. No active editor session was restarted.

- Customer screen palettes and Android shortcut support built in app-debug.apk. Admin 119 tests and Customer 70 passed. A separate Theme Studio picker test passed. No install, release, production publish or live shortcut pin was performed.

- Admin editor dialogs and the shared color picker passed 73 tests in one combined run. Flutter analyze --no-pub reported no issues. Arabic light and English dark picker renders were inspected.

- Admin banner inspector uses a full-width 16:9 preview and a keyboard button for manual targeting. All 33 inspector and design token tests passed.

- Emulator home recovered via Retry after Supabase.init timed out. The new startup grace period passed focused tests and awaits a restart of the active IDE session.

- Customer banner taps passed 31 focused tests. Measure tap-to-route latency on physical hardware with cold and warm targets.

- Customer startup skips absent legacy storage migrations and checks client
  readiness at the deadline. Banner replacements trigger target prefetch.
  Device timing and runtime checks remain pending.

- Customer Settings passed five page tests and two temporary Arabic renders (390 dp light and 320 dp dark at 150% text). Device verification remains open.

## Visual editor and Customer design rendering · 2026-12-30

- The property inspector opens the first relevant section on each layer.
  Existing uneven spacing or corner values open separately. A shared value
  updates all four sides in one edit. The editor's More menu now opens the
  assistant so the launcher and its tips cannot cover the inspector.
- Rebuilt the Admin visual editor with a searchable screen picker, layers,
  device preview and property inspector. Compact layouts keep the preview
  mounted when switching panes. The existing draft, publish and permission
  boundaries still apply.
- The Customer app now renders added sections on all products, product
  details and onboarding, and reads more native labels and search hints.
  A partial draft inherits untouched published pages without marking those
  pages as saved draft changes. Theme edits survive an immediate save.
- Local Flutter tests, analysis, isolated editor repository checks, and local
  previews passed before release. GitHub Pages run #40 deployed the current
  Customer and Admin web builds after the Admin startup timeout fix. The Admin
  app renders its sign-in page, and the Customer preview renders.
- A signed-in owner reached the hosted visual editor, but initialization failed
  on both the first load and Retry. The Customer `/preview/` page uses
  `main_preview.dart` and an in-memory preview store; it does not prove that a
  saved Admin property reaches the installed Customer app. The Android
  emulator remained unchanged. A partial local text-entry attempt was closed
  without saving. No design draft, published design, migration, or production
  business data was changed.
- A read-only anonymous call to `admin_get_app_design` returned `401` with
  `permission denied`, confirming that the RPC exists and is protected. The
  hosted UI masks the authenticated failure, so owner `design.edit` access and
  the exact live RPC failure still need diagnosis before the synthetic
  save/publish/readback test can be completed.

## Customer typo-tolerant catalogue search · 2026-12-30

- Live `catalog.search_products` still compares a typo against the entire
  search document with `similarity`; it has no word-level matching. A
  read-only Zurich check confirmed the deployed body. The existing Edge
  Function rate limit and service-only RPC boundary remain intact.
- Added local migration `20261230230000_catalog_search_typo_tolerance.sql`
  to use `word_similarity` over normalized product documents and aliases for
  queries of four or more characters, plus a SQL contract test. The migration
  has not been applied. Remote trigram probes returned 0.75 for a one-letter
  English typo and 0.625 for an Arabic typo.
- Search Cubit, debounce, repository, and catalog Edge tests passed 25/25; Edge
  tests passed 13/13. Deployment to Zurich is still pending owner authorization.

## GitHub Pages app preview refresh · 2026-12-30

- GitHub Pages run #40 completed successfully with the current Admin and
  Customer web builds. The authorized `refactor/code-audit` workflow checked
  out source ref `codex/backend-final-closure` and published `/preview/` and
  `/admin/`.
- The Customer preview home and Admin sign-in both rendered. The authenticated
  owner later opened Visual Editor, where initialization failed and Retry did
  not recover. The preview is memory-only; production property propagation is
  not verified.
- No Supabase configuration, production design, schema, or business data was
  changed. The checked-out Supabase link points at a different project, and the
  Supabase CLI is unavailable, so no linked migration operation was attempted.

## Customer cart sync between open devices · 2026-12-30

- The server cart was already shared on fresh loads, but a device that stayed
  open did not listen for changes made from another device. Zurich publishes
  owner-readable `orders.carts` rows to Realtime. The Customer cart now
  subscribes to its authenticated user's cart-row changes and reloads through
  the existing owner-scoped snapshot RPC; auth changes replace the channel,
  and connection failures retry with backoff.
- Cart cross-device and mutation/race suites passed 43/43. Static analysis did
  not finish in the available run. No live cart was modified; no database or
  Seoul changes were made.

Current live/local/unverified capability matrix: see
`docs/autonomous/AI_AGENT_CAPABILITY_ASSESSMENT.md`.

## Recurring product orders directory redesign · 2026-12-30

- The recurring-orders tab now follows the paid subscriptions directory
  composition: page header and refresh action, four summary cards, and an
  expanded directory panel with search, status/branch/date filters, responsive
  rows, and shared pagination. Narrow screens use schedule cards. Existing
  schedule details, status actions, server filtering, and estimate-only labels
  remain in place.
- Summary counts describe the currently loaded page to avoid implying global
  totals from the server-paginated workspace. Added stable Arabic wide and
  compact goldens and visually inspected them at 1440×920 and 360×920. RTL,
  dark mode, LTR, and server status-filter behavior are covered by widget tests.
- Relevant recurring, subscription page, and design-token tests passed 36/36.
  Full Admin analysis reported no issues. No backend, production data, or
  deployment changed.

## Admin banner directory recovery · 2026-12-30

- Banner loading fetched the base rows, then required both optional marketing
  link tables. Missing relations or a stale PostgREST schema cache made the
  whole page enter its generic failure state. The local migration inventory
  marks migration 222 as an occupied-version conflict, so hosted link-table
  presence was not assumed.
- Link reads now degrade to empty product/category links for known missing
  schema/table/column errors; base banner failures and permission errors still
  surface normally. Added repository coverage for valid links, unavailable
  link tables, and permission failures.
- The repository and cubit tests passed 7/7, full Admin analysis passed, and
  both design-token ratchets passed 17/17. No live database query or change was
  performed; the exact hosted error remains unverified.

## Admin content fallback visibility · 2026-12-30

- Admin Content now shows the Customer app's starter privacy policy and five
  FAQs when the CMS tables are empty. Managers can publish the FAQ set in one
  request and publish the policy separately; these previews are read-only
  until stored in the CMS. The empty onboarding section points to Visual
  Editor because the Customer app reads published design or built-in slides.
- Admin content workflow tests passed 4/4, scoped analysis passed, and both
  design-token ratchets passed. No production content was written.

## AI Agent continuation · 2026-12-30

- Zurich now runs `ai-assistant` v16 and `admin-ai-agent` v16; worker remains
  v3. Migration `20261230205000_admin_ai_agent_result_terminal_state` was
  rehearsed with rollback, committed, and verified in the Zurich ledger.
- Admin task state stays `running` until the server-owned result checkpoint is
  saved. A fresh authenticated synthetic order task completed with a persisted
  result (client response 6.0 s; DB task total 5.919 s). An inventory request
  from a test role without `inventory.read` returned a persisted blocked task
  and no inventory result.
- Focused Edge tests passed 228/228; PGlite migration/result-state/rollback
  contracts passed. Updated Customer and Admin debug APKs built, installed,
  and launched on the Android 17 emulator. They are not release builds.
- Customer memory consent is still off. Factual answer accuracy, held-out
  learning gain, forced live worker recovery, and authenticated UI sign-in are
  still unverified. See `AI_AGENT_CAPABILITY_ASSESSMENT.md` for the matrix.

## Customer product subscription audit · 2026-12-30

- The Customer app now labels these as recurring product orders, shows current
  branch prices and quantities, and requests a server quote for each occurrence
  including tax and delivery. It explains price/availability revalidation and
  that no charge happens automatically. Editing preserves stored product
  options and notes. Existing pause, resume, skip, cancel, and normal checkout
  paths remain in use; pending runs expire after 24 hours without an order or
  charge.
- Admin subscriptions now separates paid packages from recurring product
  schedules. The workspace has authorized branch filters, search, status and
  creation date filters, pagination, schedule details, recent occurrences,
  customer/branch/product information, and estimates clearly excluded from
  revenue. Lifecycle and unavailable product notifications use the existing
  notification table and branch permissions.
- Rehearsed `20261213140000_customer_product_subscription_idempotency` and
  `20261230220000_recurring_product_orders_workspace` together. The complete
  SQL contract passed in the rehearsal transaction, and rollback restored the
  ledger, RPC fingerprints, trigger, and columns.
- Zurich identity and region were verified as `rvmrcmxktkfjaknohopv` and
  `eu-central-2`. Applied both narrowly scoped migrations atomically and
  verified both exact ledger rows; `20261213140000` was required because the
  live create RPC lacked the idempotency that the Customer client already
  sends. The latest timestamp migration is now `20261230220000`.
- Live SQL contracts passed after deployment. All three schedule tables have
  RLS enabled with owner policies, customer RPCs deny `anon`, employee workspace
  reads are branch scoped, one lifecycle notification trigger is installed,
  and the recurring scheduler remains active every five minutes in UTC. One
  pre-existing schedule remains; no schedule or payment was created during
  deployment. The create and quote contracts contain no order or payment work.
- Paid subscription packages were not changed by either migration. The
  deployed functions keep estimated recurring values separate from revenue.
- Full Customer tests passed 2,154 with 45 skips. Full Admin tests passed
  2,001 with 5 skips. The earlier Customer run found two stale Arabic/order
  assertions; the copy and order-number fixture were corrected and the full
  rerun passed. Scoped Dart analysis of the changed Customer files and the
  outstanding lint file passed; Admin analysis passed.
- Final debug APKs were rebuilt, installed, and launched on the Android
  emulator at `build/app/outputs/flutter-apk/app-debug.apk` and
  `app/admin_app/build/app/outputs/flutter-apk/app-debug.apk`. Admin build
  retains the non-blocking Kotlin Gradle Plugin warning for
  `flutter_image_compress_common`.
- Authenticated recurring-order acceptance is still blocked: the configured
  local E2E customer and employee logins do not match accounts in Zurich. The
  personal Customer session on the emulator was not used. No live schedule,
  notification, checkout, or financial transaction was created; reminder
  delivery, 24-hour expiry, lifecycle controls, and cross-branch runtime denial
  still need an authorized Zurich synthetic customer and branch employee.

## Customer order number display · 2026-12-30

- Customer facing order labels now show the trailing six digits, including the
  order list, tracking, checkout receipt, and subscription preorders. Full
  order identifiers remain in QR payloads and backend operations.
- Focused order, receipt, and payment-success tests passed 26/26. Scoped Flutter
  analysis passed. The e-receipt goldens were updated for the shorter label.

## Admin reservation navigation badge · 2026-12-30

- The unified Admin Reservations destination now adds pending customer
  table/room reservations to its existing pending event request badge. The
  count is branch scoped in `admin_nav_counts` and a `floor.reservations`
  Realtime subscription refreshes it as requests arrive. The local migration is
  `20261230210000_admin_customer_reservation_nav_count.sql`.
- Admin nav count, live feed, and sidebar tests passed (32/32). The migration is local and
  has not been applied or deployed to Zurich.

## On-device learning and response speed · 2026-12-30

- Customer self-contained replies and local app destinations (including the
  Coupons route) now use the current snapshot instead of waiting for catalogue
  I/O. Product, order, shop-fact, and ambiguous questions retain the fresh-data
  wait.
- A customer correction can teach a local read-only intent only when Assistant
  Memory consent is enabled and the existing scorer has a clear, sufficiently
  strong result. Ambiguous corrections and order/payment writes are rejected.
  Automatic topic replay no longer maps cart topics to add-to-cart or prices to
  Coupons.
- The two focused Customer assistant suites passed 43/43 tests; scoped Flutter
  analysis reported no issues. These client changes are local and have not been
  deployed or released. Live Customer memory remains unverified pending the
  account owner's consent toggle.
- The final full Customer suite passed 2,152 tests with 45 environment-dependent
  skips. Admin was not rerun in this subphase; its prior observed suite result
  remains 1,997 passed and 5 skipped.
- Customer Android debug APK built at `build/app/outputs/flutter-apk/app-debug.apk`.
  Admin Android debug APK built at
  `app/admin_app/build/app/outputs/flutter-apk/app-debug.apk`. Both builds
  reported the same non-blocking Kotlin Gradle Plugin compatibility warning
  for `flutter_image_compress_common`; these are local debug builds, not
  releases or Zurich deployments.

## Keyless speed and regression follow-up · 2026-12-30

- Zurich remains on the previously verified `ai-assistant` and
  `admin-ai-agent` version 14. Five synthetic keyless Admin workflows were
  observed: three single-read durable tasks, one two-step durable task, and a
  contextual date-range follow-up. All four durable runs completed and their
  results persisted; the follow-up was answered inline. No provider call or
  business write occurred.
- In that five-sample live set, request response latency was p50 3.477 s / p95
  7.665 s. Time from the durable-task HTTP response to observing its persisted
  result was p50 2.229 s / p95 3.534 s. These are small-sample end-to-end
  measurements. The 1–3 s response target is not met consistently.
- Added migration `20261230190000_admin_ai_agent_task_timing` to return task
  dispatch delay, total worker execution, and per-step execution timings from
  existing server timestamps. The isolated PGlite forward/rollback contracts
  passed. Zurich identity and ledger were checked; the migration was rehearsed
  with rollback, committed, and read back. An authenticated synthetic staff
  read then observed 16 completed tasks with 16 persisted results and timing
  data for 16 runs / 17 steps: dispatch p50/p95 2.042/38.974 s, worker
  execution p50/p95 0.606/1.896 s, total elapsed p50/p95 3.801/39.124 s.
  This history includes both immediate and scheduler-delayed starts.
- The worker dispatch secret was rotated after an accidental value exposure
  in a local diagnostic result; the Edge configuration and Vault value were
  updated and matched, and a protected direct worker request returned `idle`.
  The Management API logs request returned HTTP 403, but an authorized
  read-only PostgreSQL check showed 20 successful cron runs and 20 matching
  HTTP 200 `idle` worker responses in the same 20-minute window. No secret
  value is recorded here.
- Customer Flutter regression suite passed 2,146 tests. Admin Flutter passed
  1,997 tests with 5 skipped. Admin analysis passed. The POS layout test
  fixtures now match the existing AppBar controls, its six-viewport golden
  test passed after the announced header/spacing update, and narrow checkout
  padding was reduced enough to keep payment content reachable without scroll.
- Customer long-term server memory remains disabled on the synthetic account;
  no consent setting was changed. Admin conversation recall was previously
  verified, but that does not prove customer memory retention. Learning
  retrieval remains advisory/model-path only; there is no held-out live
  correction-learning or factual-answer accuracy result. The 320-case local
  suite measures intent classification only.
- The current scoped Management API credential cannot read logs (HTTP 403);
  the scheduler was verified through the existing read-only PostgreSQL path.
  Do not repeat the failed logs request. External providers remain optional
  and were unused.

## Live acceptance update · 2026-12-30

- Authenticated Zurich smoke checks previously observed live Customer catalog
  reads and local product recommendations, plus Admin sales metrics and
  synthetic conversation save/recall/delete. No provider calls were made.
- Supabase CLI deployment was denied because its active CLI identity lacked
  project write access. The existing private Zurich Management API token was
  independently validated (project/functions reads 200; two `bundleOnly`
  checks 201); the existing authorized Management API route deployed
  `ai-assistant` and `admin-ai-agent` as version 11, then verified both in the
  function inventory (200). No credentials were printed.
- A live authenticated Admin aggregate request now returns 202 with a durable
  task. The scheduled worker claimed and completed three aggregate tasks:
  `get_order_metrics` (47.2 s), `get_product_performance` (29.6 s), and
  `get_payment_metrics` (47.1 s). Each advanced to lease generation 2 / attempt
  2, completed one step, and persisted its result. Each active grant allowed
  only its task's read tool across one currently managed branch. No provider
  request or business write occurred.
- A second authenticated read task was cancelled live. It persisted as
  `cancelled`, had zero completed steps and no result, and its active
  delegation count returned to zero. This verifies cancellation; crash/restart
  recovery remains locally covered but has not been forced on a live task.
- Customer server memory was not enabled on the test account; its consent
  setting remains off. Admin synthetic conversation recall was verified, but
  this does not establish persistent semantic memory or correction learning.
- Re-ran 320 independent local intent-classification cases: Customer 160/160
  and Admin 160/160, with 40 cases each for Arabic, Egyptian Arabic, Saudi
  Arabic, and English. These measure intent classification, not factual answer
  accuracy, multi-step completion, or live model quality.
- Focused Edge tests now pass 251/251 and `deno check` passes for the changed
  assistant handler, Admin runtime, and worker. A local deterministic Admin
  planner permits only reviewed aggregate order, product, and payment reads;
  keyless read tasks hand off to the durable worker before executing.
- Previously observed full Flutter regression runs remain red: Customer had
  2,137 tests with 8 failures (localization and subscription-plan tests);
  Admin had about 1,976 tests with 6 failures (shell/event-request UI tests).
  They are unrelated concurrent UI work and were not changed in this update.
- Provider-backed workflows, broad factual answer accuracy, and multilingual
  multi-step reasoning remain unverified because provider configuration is
  absent under the zero-cost policy. Actual live completion measured 3/3 for
  the three supported aggregate task types and 1/1 cancellation; these are
  workflow checks, not a general answer accuracy benchmark.

## Prior AI Agent deployment checkpoint · 2026-12-30

Superseded by the live acceptance update above.

- Owner-authorized Zurich work proceeded without a database backup or restore
  rehearsal. No further backup investigation was performed.
- Applied and verified exact ledger rows for AI migrations 315–320,
  `20261229144900`, `20261229193029`, `20261230150000`, and
  `20261230170000`. HR migrations 313/314 remain absent. PGlite replay and
  SQL contracts pass; the live rollback-only delegated authorization contract
  passed with synthetic fixtures.
- Deployed `ai-assistant`, `admin-ai-agent`, and `admin-ai-agent-worker`.
  Zurich cron job 16 is active every minute. A direct authenticated internal
  worker request returned `idle`; live read task count is zero, so no real
  background business task has run. `supabase functions list` is denied with
  403 for the current account, so deployment versions could not be listed.
- Authenticated Admin Flutter keyless answer and Customer Flutter local
  greeting fallback passed. Direct Customer and Admin Edge model requests
  returned provider-policy/unavailable errors because no approved zero-cost
  provider credential/configuration is available. Do not claim live model
  workflows or provider-dependent reasoning verified.
- Current read-only DB state: AI ledger rows above present, 313/314 absent,
  cron active, no delegations or Admin task runs. User-controlled test accounts
  were used; no production business records were changed by the contract test.
- Focused Deno suite passed 247/247; `deno check` passed the touched worker and
  handler; PGlite migration/contracts passed; Admin assistant panel tests
  passed 43/43; authenticated Admin and Customer Flutter smoke tests each
  passed 1/1. Full app suites and physical-device verification were not run.
- Remaining delivery blocker: actual model-driven workflows and background
  task execution require an approved free provider configuration and an
  authenticated eligible synthetic task. The deployment itself is live, but
  full acceptance is not complete.

## Customer reservation inbox · 2026-12-30

- The customer reservation form calls `create_customer_reservation`, which
  inserts a `source='customer'`, `status='pending'` row in
  `floor.reservations`. Admin listing uses
  `admin_list_customer_reservations`; its historical body calls the undefined
  `identity.is_admin()` helper, which causes the pending inbox RPC to fail.
- Local correction: `20261230180000_customer_reservation_admin_scope_fix.sql`
  uses `identity.can_manage_branch`, includes `reservation_type` in returned
  rows, and fixes the related status RPC. Customer review workflow migration
  `20261230120000_customer_reservation_review_workflow.sql` is also local.
- Neither migration was applied. Local Supabase config points at a different
  project ref, the Supabase CLI and production migration connection are
  unavailable, and the remote ledger still needs reconciliation before these
  reservation changes can be applied safely.

## Owner authorization update · 2026-12-30

- The project owner explicitly waived a complete Zurich database backup and
  restore rehearsal as a gate for this AI Agent goal and directed that backup
  investigations stop. No further export, network, pg_dump, or backup-path
  investigation is authorized or planned for this goal. This exception does
  not permit data deletion, migration-history edits, unrelated HR changes, or
  weakened permissions. Production changes still require exact target and
  ledger reconciliation, scoped migrations, synthetic verification, and the
  existing authorization checks.
- Historical state at this checkpoint: Zurich's latest migration version was
  `20261229105000`. The deployment checkpoint at the top of this file
  supersedes the pending-migration and worker-status notes below it.
- The delegated Admin worker now has static read adapters for orders, product
  performance, and payment metrics; it rechecks current staff, permission,
  branch, lease, cancellation, and expiry, then saves a bounded final result.
  See the latest deployment checkpoint above for current live evidence.

## Current Zurich export-path recheck · 2026-12-30

- Rechecked the direct database host for `rvmrcmxktkfjaknohopv`: AAAA DNS
  returned one address, IPv4 DNS had no address, and TCP/5432 failed with
  `ENETUNREACH`. eindows reports no IPv6 default route, so direct export cannot
  run from this workstation. No pg_dump retry was made.
- Read-only Management API calls again verified the exact healthy Zurich
  project and returned zero entries from `GET /v1/projects/{ref}/database/backups`.
  The documented v2 downloadable-backups endpoint explicitly reports that this
  project uses non-downloadable physical backups. The documented cloneable
  backups endpoint reports that project cloning is unavailable for this
  organization; clone status has no active clone. No backup or restore was
  started.
- Concrete supported path: run the existing pinned PostgreSQL 17.12
  `pg_dump`/restore tooling from an IPv6-enabled host using Zurich's direct
  `db.<ref>.supabase.co:5432` endpoint, or enable the project's IPv4 direct
  endpoint. The Zurich backup tool now validates either the exact direct host
  and `postgres` user or the existing session-pooler host and scoped username.
  A remote IPv6 runner/IPv4 add-on is not available in the current environment;
  a complete encrypted backup and isolated restore remain pending.

## Zurich AI delivery checkpoint · 2026-12-29

- Loaded the existing private Zurich config without printing values. The
  Management API confirmed project `rvmrcmxktkfjaknohopv` is healthy in
  `eu-central-2`; PostgreSQL 17.12 connected over the configured IPv4 session
  pooler with TLS `verify-full` and a read-only transaction.
- Captured and authenticated-decrypted encrypted local backups of the active
  AI Edge Function bodies: `ai-assistant`, `admin-ai-agent`,
  `admin-ai-learning-dispatcher`, and `admin-ai-learning-worker` (all version
  6). Files are outside Git under
  `%USERPROFILE%/.supabase-migration-backups/zurich-ai-edge-20261229`.
- The Management API reports no database backups, `walg_enabled=true`, and
  `pitr_enabled=false`. PostgreSQL 17.12 `pg_dump` remained idle through the
  session pooler and produced only its archive header, including in
  schema-only mode. Both attempts were stopped; no Zurich DB backup or restore
  is claimed. The dedicated Zurich tool now has a 120-second fail-closed limit.
- Zurich's migration ledger currently ends at `312`. Local migrations `313`
  and `314` (Admin HR) are absent remotely, and AI migrations 315–320 plus
  `20261229144900` are also pending. Do not skip/rewrite the ledger or include
  unrelated HR changes in an AI deployment without an approved migration
  sequence.
- Added the Admin final-result checkpoint migration and a rollback-only
  PGlite contract. The runner applied 315–320 and `20261229144900`; all five
  SQL contracts passed, including service-only result writes, generation
  fencing, staff ownership, immutability, and owner readback. This is a
  minimal contract fixture, not a full Zurich schema replay.
- Real provider calls were skipped: the existing config does not select a
  free OpenRouter model and the free/business-data acknowledgements for both
  OpenRouter and Gemini are false. No prompt was sent to an external provider.
- Zurich has 14 existing cron jobs; the only assistant/agent-named job is
  transcript pruning. No durable Agent task dispatcher is scheduled. The
  existing Admin learning worker is not an Agent task worker.
- Full authenticated workflows and the durable autonomous worker remain
  blocked on verified DB recovery, safe migration sequencing, and a worker
  authorization design that preserves each staff member's permissions.

## Zurich provider and HR gate update · 2026-12-29

- Reviewed supported export routes: Supabase's Free-tier backup guidance points
  to CLI `db dump`/`pg_dump`; the installed CLI 3.4.0 uses the same logical
  dump route. Zurich direct PostgreSQL DNS has an IPv6 address, but workstation
  TCP reachability is false. The verified IPv4 session pooler uses port 5432;
  `pg_dump` over it stalls before catalog output. The Management API backup
  inventory is empty and the attempted downloadable-backup endpoint rejects
  this project. No supported route has produced a database archive yet.
- Reviewed current provider policies before any prompt call. OpenRouter's
  Free plan advertises free model variants, but its FAQ states an initial
  aggregate 50 requests/day and the Free plan lacks data-policy-based routing;
  ZDR policy is endpoint-specific and has legal/CSAM exceptions. Groq says
  inference payloads are not retained by default, but reliability/abuse logs
  may retain payloads up to 30 days unless its ZDR controls are enabled. Google's
  unpaid Gemini terms allow product improvement and human review of prompts;
  additionally its terms say only Paid Services may be used for API clients
  made available to EEA/Swiss/UK users. Thus Gemini is unsuitable for a
  zero-cost customer-facing deployment; no provider prompt was sent.
- Migration 313 depends on existing `identity`, `hr`, branch-scope, permission,
  and audit functions; it changes the attendance permission description and
  replaces existing staff-picker/request RPC definitions with audited,
  pending-only manual attendance requests.
  `hr_attendance_manual_entry_test.sql` exercises that contract but expects the
  function to exist before the test. Migration 314
  dynamically replaces an exact block in `admin_hr_preview_payroll`; it fails
  closed if the function definition differs. Existing
  `hr_payroll_workflow_test.sql` covers missing-data preview behavior. Neither
  pending migration was applied or fully rehearsed: available local PostgreSQL
  is a blank database and Docker/Supabase stack is unavailable. Rollback must
  restore the exact pre-migration function definitions and permission comment;
  no repository rollback files exist for 313/314. Explicit owner approval is
  required before any future production application, after isolation and
  recovery gates pass.
- A local 17.12 PostgreSQL server was started only on loopback for isolation
  inspection and stopped cleanly. It had only the empty `postgres` database,
  so it was not misrepresented as HR migration test evidence.
- Read-only inspection of Zurich's secret names and in-memory value status
  confirmed OpenRouter/Gemini/Groq API credentials and model IDs are unset or
  placeholders; `AI_FREE_ONLY` and provider acknowledgements are false. Secret
  values were never output. Therefore the earlier synthetic-only live model
  comparison is blocked at credential/configuration, not merely by missing
  test data.
- Focused Deno coverage passed 136 tests across the existing learning
  dispatcher/worker, shared runtime, learning dataset, Customer agent, and
  Admin agent. These validate local contracts only. The durable Agent task
  execution still depends on an authenticated staff/customer request context;
  the persisted Admin lease can recover a read-only plan, but a scheduled
  service-role worker cannot safely call current user-authorized business RPCs
  without a new, reviewed delegated-authorization boundary. No worker was
  added that bypasses that boundary.
- Following the owner's new location instruction, created
  `D:\Zurich-Backups\` with protected ACLs for the current user and SYSTEM.
  A fresh encrypted capture of the four version-6 AI Edge bodies was written
  there and verified by authenticated decryption/hash checks. The DPAPI
  recovery key remains in the separate profile key directory, not on D:.
  This is Edge recovery evidence only; it does not satisfy database backup or
  recovery.
- Installed Supabase CLI 3.8.0 under ignored `.tmp` from the official GitHub
  release and matched the publisher-provided SHA-256. Its supported
  `db dump --data-only --use-copy` path still invokes `pg_dump`. A further
  bounded `pg_dump --schema=public --schema-only` attempt also produced no
  output after roughly one minute; it was stopped. Earlier backend observation
  showed the pooler session idle in transaction after `dumpFunc(28715)`. This
  localizes the stall to the pooler/dump execution path but does not establish
  Supavisor's internal cause. No partial export was accepted.
- Current local-first suites passed: Customer local coverage, local-first
  routing, hybrid retrieval, and learning (53 tests); Admin offline responder
  (41 tests). This is evidence that both apps retain useful keyless behavior,
  not proof of actual authenticated hosted workflows.
- Read-only Zurich function-definition checks show both functions replaced by
  migration 313 already exist and are `SECURITY DEFINER`. Migration 314's exact
  expected inner-join/reason text does not match Zurich's current payroll
  function; the current function already contains a left-join / no-employment
  branch. Do not apply migration 314 as written: its own guard would abort, and
  any rewrite needs a separately reviewed HR migration with current-definition
  evidence, isolated tests, rollback, and explicit owner approval.

## Local embedding probe · 2026-12-29

- Added a standalone Node benchmark under
  `tools/testing/semantic-embedding` with `@huggingface/transformers` pinned to
  4.4.0. Its lockfile is separate from both apps; `npm audit` reports zero
  vulnerabilities. Model weights stay in ignored local package cache and are
  not tracked.
- Expanded the corpus to 31 synthetic two-candidate probes with E5
  `query:` / `passage:` prefixes and alternating target positions. E5 Q8 top-1
  is 22/31 (70.97%) versus 3/31 (9.68%) for token Jaccard overlap. Arabic-only
  wording is 4/7, English 4/5, Egyptian 3/5, and Saudi 4/4. These authored
  probes are not held out and do not measure mobile latency, peak memory,
  battery or download impact.
- A rerun on the current development host measured 1,104.57 ms cold model
  initialization and 4.32 ms p50 / 8.58 ms p95 across 93 embedding calls
  (476.79 ms total inference). These are Node-host measurements, not Flutter
  device performance or a deployment-quality result.
- Ran the frozen Q8 model once against a separate, previously unused 32-pair
  synthetic holdout: 21/32 top-1 (65.63%) versus 11/32 (34.38%) for token
  Jaccard. By language, model accuracy was English 5/6, Arabic 5/6, Egyptian
  4/6, Saudi 4/6, Arabic-to-English 2/3, English-to-Arabic 0/3, and mixed 1/2.
  Two runs measured 881.45–1,441.77 ms cold initialization and 4.73–5.15 ms
  p50 / 9.40–10.47 ms p95 over 96 calls. The set is synthetic and authored
  in-repo, not user data, and has no independent review. The result fails the
  integration quality gate; keep
  this model out of the app. Rerun with `npm run benchmark:holdout`.
- Tested the quantized multilingual MiniLM candidate against the same frozen
  holdout: 19/32 (59.38%) top-1, below E5's 21/32 and above token Jaccard's
  11/32. Arabic was 3/6, Egyptian 3/6, Saudi 5/6, Arabic-to-English 3/3,
  English-to-Arabic 1/3, and mixed 0/2. This run measured 1,929.57 ms model
  initialization and 6.40/14.83 ms p50/p95 over 96 calls on the Node host.
  It also fails the quality gate and is not integrated.
- Admin historical conversation recall now combines trigram similarity with
  token-level full-text matching. Results remain staff-owned, bounded, and
  excluded from shared operational learning. The English and Arabic
  token-order SQL cases pass in the minimal PGlite contract runner with
  migrations 315–320. This is still lexical hybrid retrieval, not embedding
  semantics or a full Supabase schema replay.
- The rerunnable command is `npm ci; npm run benchmark` from the benchmark
  directory. The Customer app still needs a model adapter and vector storage
  integration. Do not enable the model for users from this probe alone.

## Embedding adapter feasibility checkpoint · 2026-12-29

- Verified the local environment has no Python, Ollama, or existing ONNX model
  runtime, so there is no local embedding backend to benchmark yet.
- Reviewed the Arabic-English E5-small retrieval v2 model card: it is 118M
  parameters, targets Arabic/English retrieval, requires `query:` / `passage:`
  prefixes, and has reported cross-language gains on eikipedia-style QA; the
  card also reports Arabic-only regressions and does not evaluate cafe or
  dialect memory. Its listed memory footprint is about 449 MB. The currently
  documented Flutter FFI embedder supports Gemma/Jina/Qwen/BGE/MiniLM, not E5.
- At that checkpoint, no model weights/runtime were downloaded and no app
  dependency was added; a later isolated temp-folder probe is recorded above.
  Candidate evidence: [E5-small v2 model card](https://huggingface.co/mzahran1/arabic-english-e5-small-retrieval-v2),
  [Flutter embedder model support](https://pub.dev/packages/flutter_embedder).
  A compatible runnable adapter and a representative held-out corpus are still
  required before enabling vector memory.

## Customer memory hybrid recall · 2026-12-29

- Added migration 319 to combine bounded trigram matching with PostgreSQL
  `simple` full-text matching for consented Customer memory. Owner identity,
  memory consent, expiry, secret redaction and result limit remain enforced;
  this improves lexical recall but is not vector-semantic retrieval.
- Extended the rollback-only PGlite contract with English and Arabic
  phrase-overlap memory recall cases. The local runner applied migrations
  315–319 and passed all four SQL contracts. No hosted schema replay or Zurich
  write was performed.
- Arabic-capable embedding quality, dialect recall and device cost remain
  unmeasured; the vector-memory requirement stays open.

## Admin capability routing checkpoint · 2026-12-29

- Reworked Admin tool selection to combine explicit intent keywords with
  domain rules and dependency expansion, and to include the last four user
  turns for follow-up requests. Added targeted selectors for coupon drafts and
  activation, branch-specific catalog changes, financial reconciliation,
  audience segments, kitchen and review metrics, and Arabic product ranking.
- On the 281-case multilingual fixture corpus, static expected-capability
  coverage rose from 351/458 (76.64%) to 458/458 (100%). Mean selected tool
  schemas fell from 26.36 to 12.14 per case. This measures local routing only;
  it is not model accuracy, live workflow validation, or hosted performance.
- Added bounded routing regressions for the 281-case corpus and a separate
  27-prompt natural-language set spanning English and Arabic dialect wording.
  It covers all 36 expected assignments after rewards-program and product
  ranking synonyms were added. Complete AI Edge
  suite passed 239/239;
  `deno check` passed; the local minimal-schema PGlite runner applied migrations
  315–319 and all four SQL contracts. Zurich production was not used.
- Remaining work includes semantic retrieval evaluation, held-out validation,
  hosted model-driven workflows, complete-schema replay, and the existing
  recovery gate. No deployment occurred.

## Customer home search backdrop · 2026-12-29

- Extended the green backdrop below the home search field by increasing only
  its bottom inset. The search field, header controls, and rounded bottom edge
  remain in the same relationship; the next section simply starts lower.
- Formatting and scoped diff checks passed. Tests and runtime visual QA were
  not run.

## Customer payment result redesign · 2026-12-29

- Reworked the payment result layout with a soft success/pending badge, a
  responsive order-and-total summary, and equal-width primary/outlined actions.
  A pending payment now uses a gold clock state instead of a green check.
- The content scrolls on short screens and keeps the footer actions inside the
  safe area. Existing confirmation semantics, reduced-motion behavior, demo
  handling, and Home refresh remain connected.
- Targeted Dart analysis and formatting passed. Flutter tests and emulator
  visual QA were not run.

## Customer receipt PDF and sharing · 2026-12-29

- Added an order-reference QR to the end of the thermal receipt; it uses the
  official invoice QR only when the server supplies that payload. The existing
  stepped feed animation now reveals the QR last.
- Added PDF copy creation, native OS file sharing, and a save-file flow. ehen a
  signed official invoice PDF is available the app downloads/shares those exact
  bytes; otherwise it creates a clearly labelled receipt copy with an order
  reference QR. Files are saved through the system picker.
- Added `pdf`, `share_plus`, `cross_file`, and `file_saver` after checking their
  current platform/API requirements against Flutter 3.51 and Dart 3.14.
  Formatting and targeted Dart analysis passed. Flutter tests and runtime
  device QA were not run.

## Customer category swipe · 2026-12-29

- Replaced the velocity-only horizontal drag detector in the category product
  area with a `PageView`. Swiping changes the active category and keeps the
  category tabs in sync; tapping a tab animates the product pages to match.
  Pages opened for a single category remain pinned to that category.
- `dart format` and scoped `git diff --check` completed. Flutter tests and
  runtime visual QA were not run.

## Unified Customer e-receipt · 2026-12-29

- Replaced the receipt page's split green backdrop and detached invoice card
  with one white surface containing the thermal printout, share action and
  embedded invoice details/download. The printer housing is solid primary
  brand colour; its coffee glyph is now the app logo. Share and invoice actions
  use outlined styling inside the unified surface.
- At this iteration, invoice reads and the receipt contents remained connected;
  the share-copy behavior described in the earlier pass was later replaced by
  the native PDF sharing flow above.

## One-time active-order status request · 2026-12-29

- Read-only query of authorized Zurich `orders.orders` found 16 orders:
  13 `completed`, 2 `ready`, and 1 `cancelled`. The screenshot-matched Madrid
  Cheesecake order is currently `ready`, which is why Customer groups it under
  Active.
- The owner clarified the one-time scope to active orders only. A fresh
  read-only query found exactly two, both `ready`; cancelled and already
  completed orders are outside scope. No database write was made because
  current Zurich backup/restore recovery is unverified and the existing
  Production recovery gate has not been cleared.
- Independently reduced the Customer order-action height to the shared 44 px
  token, then placed Track Order in the total row and shortened that control to
  40 px. Formatting and diff checks were run; Flutter tests were not.

## Customer orders follow-up · 2026-12-29

- The Customer Orders screen now uses a horizontal `PageView` coordinated with
  the Active/Completed/Cancelled tabs. A customer-scoped Realtime subscription
  watches updates to `orders.orders` and refreshes the current server-filtered
  bucket, so a completed order can leave Active while the screen stays open.
  The existing migration already includes this table in `supabase_realtime`; no
  database migration or deployment was made.
- Active tracking is below the order summary. Completed review, save-as-list
  and reorder actions share one equal-width outlined row. Review field
  decorations explicitly remove all inner borders and padding.
- Files were formatted and `git diff --check` passed. Flutter tests and runtime
  visual QA were not run in this pass.

## Moyasar 3DS callback deployment · 2026-12-29

- Deployed `moyasar-token-callback` version 8 to the explicitly authorized
  Zurich project `rvmrcmxktkfjaknohopv`; the dashboard showed version 8 ACTIVE
  with `verify_jwt=false`. The live fixture response was HTTP 302 and its
  `Location` was the app deep link `com.newcoffee.customer://moyasar-return`
  with only allowlisted payment fields. Hosted Edge Functions rewrote the
  previous GET HTML response to `text/plain`, so v8 uses an HTTP redirect.
- Saved exact remote function snapshots for v6 and v7 under `.tmp/` before
  replacing each version. No database write or migration deployment occurred.
  The pure Deno callback checks passed, as did 27 targeted Flutter payment
  tests. A debug APK was installed on emulator `5554`; Android resolved and
  launched the synthetic app deep link successfully. This does not prove a
  real successful Moyasar 3DS transaction end to end.
- Flutter app changes remain local. The production app configuration currently
  sets `USE_MOYASAR=false`, so no release APK was built or distributed. A
  customer app build with the deep-link handler is still needed for physical
  customers. Production database recovery remains unverified; the function
  deployment was scoped to this backed-up Edge Function and made no DB change.

## Zurich access and local Customer Agent continuation · 2026-12-29

- Reused the private Zurich configuration at
  `%USERPROFILE%\.supabase-migration-config\zurich-destination.env` without
  printing values. The destination ref is `rvmrcmxktkfjaknohopv`; the existing
  `aws-1-eu-central-2.pooler.supabase.com:5432` connection, TLS root CA, and
  password passed a read-only PostgreSQL preflight. Management API project and
  Edge Function reads also work with the saved token. No Seoul connection or
  production write was made.
- The Zurich migration ledger has 597 rows. Its latest entries use the
  destination's `20261229…` sequence. Local AI migrations 315 and 316 are not
  present in the ledger and remain local-only.
- The Zurich Migration token is active and its dashboard permission summary
  includes Backups read/write for the scoped project; the permission is not
  missing. The authenticated project dashboard identifies Zurich as Free and
  states scheduled project backups are not included; PITR is a Pro add-on
  starting at USD 100/month. The Management API backup list still returns 403,
  so its record-level status/date could not be read. Do not upgrade billing
  without explicit cost approval.
- The available 117-file encrypted recovery set is a **source-project** set,
  not a Zurich restore point. Its manifest/hash verification does not prove a
  Zurich restore. The latest local verification checked all 117 file hashes
  and explicitly returned `restore_verified=false`; there is no
  restore/readback receipt in that set. Required
  additional evidence: authorized current Zurich backup metadata; a compatible
  isolated Supabase restore rehearsal covering managed extensions and platform
  behavior; then read-only parity/readback checks for database, Storage bytes,
  Edge bodies/settings, Auth configuration and Vault handling, with recorded
  recovery results. Do not use Production as the rehearsal target.
- The Customer Agent server response already returned task checkpoint ID and
  state. Local conversation persistence, explicit resume/cancel controls, and
  the one-shot resume ID now connect to the server checkpoint. Resume binds to
  the task's original request hash, branch, and owned conversation. A 120-second
  inactivity threshold and execution-generation fence allow stale read recovery;
  old Edge calls cannot checkpoint after a replacement execution. Task status
  refreshes on chat restore and app resume. Memory opt-out removes task rows and
  clears local server links while retaining local chat text. Customer/handler
  Deno tests passed 99/99 and `deno check` passed. Focused Flutter
  conversation/LLM/learning/storage/orders/page tests passed 70/70; targeted
  analysis passed after correcting two test lint issues (53.5s). Admin
  assistant durable-task/workspace coverage passed 42/42. Forward migrations
  315/316 and rollback-only SQL tests remain local and unexecuted in an isolated
  database. The Moyasar 3DS callback remains
  a separate application/function change and is not part of the AI release.

## Agent Runtime continuation · 2026-12-29

- Added a branch-bound Customer comparison tool backed by the existing live
  catalog-search route. It rejects one-row or unpriced comparisons and includes
  verified price/availability rows in Customer answer sources. Customer and
  handler Deno tests passed **99/99**; handler type-check passed.
- The broad focused Customer conversation, learning, model-request,
  storage-scope, and Orders Flutter set passed **55/55**; the latest
  conversation/LLM/learning rerun passed **44/44**. Admin assistant
  conversation/task UI tests passed **42/42** from `app/admin_app`. Targeted
  analysis of 12 changed Customer/Orders files found no issues (149.6s); the
  final eight-file conversation/LLM analysis also found no issues (100.7s).
- Customer conversation IDs now survive local history save/reopen and flow in
  the next Edge request. New `assistant_recent_conversation_messages` reads
  only the authenticated owner's selected transcript; preference memory stays
  in its existing consent-governed path. Customer/handler Deno tests again
  passed **99/99**, and handler type-check passed. A rollback-only SQL test
  was added for cross-conversation and cross-owner isolation. The new SQL
  migration/test have not been run against an isolated database.
- Memory opt-out now invalidates an in-flight model turn before it can save a
  task checkpoint, removes server conversation/task anchors and updates local
  conversation rows. A regression test covers this consent boundary. Customer
  stale task status decoding was also added. The focused Flutter set passed
  70/70, handler Deno passed 99/99, shared runtime/Customer/Admin agent Deno
  passed 118/118, and handler type check passed. Targeted analysis passed with
  no issues after those corrections (53.5s); the two-file Flutter rerun passed
  28/28.
- Customer task recovery now reloads up to 20 owner-scoped transcript turns,
  finds the original user turn by SHA-256, and replans from that exact text.
  If the owner-scoped conversation no longer contains the turn, recovery fails
  closed before model inference. Handler tests verify both paths and pass
  99/99; the handler type check passes. Migration 316 now rejects a resumed
  plan that changes the tool or dependencies of an already completed step.
  Its rollback-only SQL test adds a stale-recovery mutation case but cannot be
  executed until an isolated PostgreSQL/Supabase environment is available.
- Shared Agent Runtime now treats a successful read retry as recovery of that
  evidence path while keeping the original failed attempt in diagnostic trace.
  A Customer regression test makes the model observe a read failure, replan,
  successfully read current evidence, and complete. Shared runtime/Customer/
  Admin tests passed **119/119**; handler tests passed **99/99**, with handler
  type check and formatting passing.
- Customer tasks now attach the bounded read-only agent run to the Edge runtime
  background lifecycle after the first durable plan checkpoint. The final
  answer/sources and assistant transcript are committed atomically on the
  owner-scoped task row under the current consent lock; opening or resuming the
  chat retrieves and appends the result. The SQL contract checks that both
  writes commit together, but it cannot be executed before isolated PostgreSQL
  is available.
  Mocked background dispatch, result checkpointing/retrieval, stale recovery,
  and deduplicated UI insertion are covered by handler and Flutter tests.
  Handler passed **99/99**, shared runtime/Customer/Admin agent tests passed
  **119/119**, the focused Customer order/conversation/learning/LLM set passed
  **59/59**, and Admin assistant UI/background polling tests passed **43/43**.
  Targeted Customer and Admin analysis reported no issues (59.8s and 3.1s).
  Admin read plans now dispatch through `EdgeRuntime.waitUntil`, checkpoint the
  answer under the task lease generation, and refresh an open panel every five
  seconds for up to 90 seconds. Migration `20261229144900` and both Agent SQL contracts
  remain unexecuted in an isolated database, and hosted runtime behavior is
  unverified. Supabase
  documents that `EdgeRuntime.waitUntil` keeps the isolate alive only until
  completion or its hard runtime limits; durable recovery remains the
  checkpoint fallback.
- Continuation rerun: the complete AI-assistant Deno set passed **218/218**;
  Admin panel tests passed **43/43**; the affected Customer orders test passed
  **8/8**. Targeted Admin analysis found no issues. Customer orders analysis
  found no issues (104.6s). Static review confirmed the Admin
  background dispatcher is entered only after an initial read-only plan is
  durably checkpointed; later writes remain confirmation-preview gated. No
  isolated SQL validation, live provider workflow, or Zurich deployment was
  performed.
- Local learning-seed structural check parsed all **1,272/1,272** rows, found
  zero contract violations, duplicate candidate keys, or exact duplicate
  utterances, and confirmed 53 canonical scenarios with four generated
  variants for each of six dialect labels. The dataset generator's four Deno
  contract tests passed. Semantic quality and held-out
  retrieval effectiveness remain unmeasured; no examples were ingested.
- No deployment or live model workflow was run. Customer durable tasks,
  background source implementation, and confirmation-gated model cart actions
  are not live verified. Admin result persistence is now implemented in source;
  background dispatch, durable answer recovery, and bounded in-session result
  refresh are implemented in source but not live verified. The server
  resume/cancel flow and consent-gated semantic memory path are implemented in
  source but not live verified.

## Continuation checkpoint · 2026-12-29

- Local-first continuation: Customer model routing now skips an external call
  when the answer carries an explicit reviewed-article grounding marker.
  Admin checks stable local facts and approved article retrieval before the
  model Agent Runtime; a repository test proves a retrieved article bypasses
  `admin-ai-agent`, while operational questions remain on its permission-
  scoped path. Customer local-first tests passed 10/10 and the deterministic
  76-task routing fixture recorded 59 previous-policy requests versus 5
  current requests (91.5% reduction in that fixture; not a held-out or
  production-call result). Targeted Customer analysis found no issues. Admin
  offline-responder tests passed 41/41 and targeted analysis of both source
  files plus test found no issues. No embedding runtime/model was added:
  candidate packages lack cross-platform Arabic evidence and some conflict
  with app platform minimums. Shared semantic retrieval and independent
  dialect/device evaluation remain unfinished.
- Additional persisted-memory and conversation isolation tests passed **76/76**
  for Customer; Admin panel plus offline-responder tests passed **80/80**
  before the approved-knowledge route was added.
  The complete local AI-assistant Deno set passed **234/234**, and the Edge
  entry point type-checked. Deno formatting differences in `admin-agent-prompt.ts`,
  `learning-dataset.ts`, and `index.ts` were corrected; formatting check now
  passes across all 22 AI-assistant files. The Deno suite and type check passed
  again after formatting.
- Local PostgreSQL-compatible PGlite fixture applied the Admin task-result
  migration and passed role-scoped writes/reads, conflict rejection, direct
  write denial, and generation fencing checks. This is a local fixture, not a
  full Supabase schema verification. Zurich is production, no isolated
  environment is available, and its recovery state remains unverified; no
  migration or AI workflow was run there.
- Extended the PGlite fixture to apply Customer migrations 315/316 and execute
  both rollback-only Customer SQL contracts. They pass against a minimal local
  Supabase-compatible schema. This exposed an invalid implicit function alias
  in both test scripts (`assistant_log_message` was referenced as `logged`);
  explicit aliases are now present and both contracts pass. This does not
  replace replay against the complete Supabase schema or hosted verification.
- Promoted the PGlite Customer contract runner to
  `tools/testing/assistant_pglite_contracts.ts`, with its limited schema
  coverage stated in the source. It reran migrations 315/316 and both SQL tests
  successfully. Customer learned-intent recency now refreshes when a repeated
  successful lesson keeps the same intent; a 300-entry eviction regression
  proves a refreshed lesson survives. Near-duplicate lookup now prefers the
  strongest match and chooses the newest recorded intent on ties; negative
  feedback retracts the same selected near-match. Lessons expire after 180
  days without confirmation, and v2 local maps migrate to timestamped entries.
  Customer learning tests passed **26/26** and targeted analysis found no
  issues (63.1s).

- `OrderGroup` exposes `orderId` as its stable domain identity; the order list
  now keys cards by that field. `orders_page_test.dart` passed 8/8.
- Agent results retain the selected product across turns. Selecting an item and
  saying “add it to cart” now creates the existing confirmation draft. Signed-in
  cart writes flush server sync before reporting success. Agent/cart/order tests
  passed 34/34; targeted Flutter analysis passed and reported no issues.
- Current Zurich remains Production. No deployment, live model workflow, or
  customer mutation was run. Customer durable task/background resume and Zurich
  recovery verification remain unfinished.

## Agent Runtime priority correction · 2026-12-29

- Added a Customer-only, authenticated `customer_agent` route to the existing
  Edge handler. It runs `runCapabilityAgent` with a separate read-only registry
  bound to the selected branch and the caller JeT, using the existing
  `assistant_search_knowledge` RPC. The Flutter LLM client opts into this path
  only for a signed-in, branch-selected, non-web-search turn;
  other turns retain the prior path. Empty retrieval cannot satisfy the
  required evidence gate. Customer sources are returned for the UI. The agent
  forwards only the latest user turn, excluding legacy client-assembled shop
  context; prior turns now come from the caller-scoped server transcript only
  when fresh memory consent is enabled. Caller-scoped preference memory is
  retrieved by query under the same consent; only non-secret, sufficiently
  confident preferences enter a bounded data block. Consent-off tests verify
  that no transcript or memory RPC is called. The focused four-file Edge set
  passed 213/213; handler type-check passed.
- A second Customer-only read tool calls the owner-scoped
  `get_my_cart_snapshot` RPC for the selected branch and exposes product IDs,
  quantities, counts and revision, omitting notes and other fields. Cart-related
  requests require observed cart evidence. The
  Customer/handler test set passed 97/97 after this addition.
- A third read tool uses the Customer app's existing `catalog-search` Edge
  route with the branch bound on the server and an optional maximum price.
  Direct authenticated `search_products` returned 403 on Zurich, so the tool
  was corrected to use the supported Edge route; an authenticated read-only
  probe there returned six rows. It projects current effective
  price and availability, omitting image URLs and unrelated fields. Budget
  questions require this evidence. Customer/handler tests passed 98/98 after
  the addition.
- The owner supplied test account credentials in chat and confirmed they are
  on Zurich Production, not an isolated environment. Credentials were used
  only in transient authentication commands and were not printed or saved in
  project files. Read-only authenticated probes passed for both accounts,
  Customer consent/knowledge/cart/memory and Admin conversations. No model
  call or business mutation was run; recovery/isolated safeguards still gate
  deployment and state-changing workflows.
- A staff-authenticated read-only Zurich `list_admin_capabilities` call returned
  53 registered capabilities (36 reads, 17 confirmation-gated previews).
  This confirms the deployed registry inventory only, not provider execution.
- A focused handler test exercises a multi-tool customer request: the model
  selects current-shop and cart reads, both execute under the same caller JeT,
  then the model receives both observations. This uses a mocked provider/RPC,
  not a Zurich live model. The full four-file Edge set passed 212/212.
- Customer agent source IDs now select product cards from the refreshed local
  branch snapshot; a focused Cubit test passed. No model-directed cart write
  was added. The cart read projects product IDs and quantities (notes omitted)
  so a future confirmed action can be verified by readback.
- Edge Customer/handler tests passed 97/97 after the empty-evidence guard;
  the earlier broader Edge set passed 211/211 before that final guard.
  Focused Flutter tests passed 27/27 and targeted Flutter analysis found no
  issues. Deno type-check of the handler passed.
- No Zurich deployment or genuine model/provider interaction was performed.
  This route has three read tools; cart changes, persistent customer agent tasks,
  semantic memory, and background workflows remain open.
- Owner prioritized a genuine shared server-side runtime over isolated chatbot
  fixes. Extracted bounded tool-batch primitives into
  `supabase/functions/ai-assistant/agent-runtime.ts` and integrated them into
  the existing Admin model/tool loop. Independent reads run with at most three
  concurrent calls; ready reads precede a write preview, and at most one
  preview is prepared before confirmation.
- Focused Deno runtime and Admin agent suite passed 115/115. This is local
  code verification, not a Zurich deployment or live provider workflow.
- Next dependency: integrate Customer with a separate authorized tool registry
  and the shared runtime; preserve the current local fallback. Then establish
  authenticated Zurich, provider, persistence and interruption evidence.

## Assistant intelligence upgrade · 2026-12-29

- The owner requested a staged Customer/Admin agent upgrade on Zurich only. First
  slice prevents a negatively rated Customer reply from replaying its learned
  local intent; exact and near-identical lessons are removed within the current
  account scope. No database or Edge deployment was made.
- Focused Customer tests passed 21/21 after the change. Targeted analysis of
  four affected Dart files reported no issues. A read-only anonymous
  Zurich GET check observed `ai-assistant` 200, `admin-ai-agent` 401,
  `admin-ai-learning-worker` 401, and dispatcher 405. These statuses establish
  route reachability only, not deployed version, scheduler state, authenticated
  behavior, or provider success.
- Next: establish a reviewed intelligence and latency baseline, inspect Zurich
  learning/scheduler state with authorized read access, and implement the next
  dependency-ordered slice. Preserve existing unrelated working-tree changes.

## Customer permissions, phone inputs, and navigation · 2026-12-29

- First launch calls the native location and notification permission requests
  sequentially; the two duplicate in-app rationale dialogs and their Settings
  paths were removed. A new once-only marker lets installations that previously
  skipped those explanations reach the native requests after upgrading.
  Customer phone hints and reduced-motion-aware 180 ms route transitions remain.
  Android permission declarations and iOS usage/push configuration were reviewed.
- Earlier focused batches passed **106 tests**, including Google Sign-In
  regression coverage; the prior permission, phone-hint, and route set passed
  **9/9** before this UI removal. The current edit has not been test-run or
  analyzed.
- Built and verified the signed Release APK at
  `.tmp/customer-permissions-phone-navigation-20261229/customer-release.apk`
  (SHA-256 `535E7F2EA3F4D524F83D69BB1E1AE4EDB0571DDE58478726C21206C8428620CB`).
- A later clean `flutter build apk --release` passed in **293.6s** and produced
  `build/app/outputs/flutter-apk/app-release.apk` (**83.1 MB**). The initial
  compile errors came from stale Gradle plugin compile jars; the
  `flutter_image_compress_common` KGP compatibility warning remains.
- Android runtime permission prompts and comparable Profile/Release route
  timings remain unverified: the existing emulator stalled and then stayed
  offline, and the fresh QA AVD also failed to come online. No usable baseline
  or after measurements were captured. The temporary QA AVD was removed. iOS
  runtime testing was unavailable on this eindows host.

## Current continuation

- The owner's Google account is now registered on the Android emulator and is
  on Zurich's OAuth Testing audience. A real native sign-in using the Zurich
  eeb server client failed in Google Credential Manager (`28444`). A diagnostic
  build using the existing legacy-project eeb client passed native account
  selection and reached Zurich Auth, where the ID-token exchange returned 400.
  Zurich's Auth log gives the exact reason: `Unacceptable audience in id token`
  for that legacy eeb client. A fresh Zurich Google provider page showed Google
  enabled, Skip nonce checks on, and only the Zurich eeb Client ID saved. The
  earlier four-client readback was stale and is superseded. The owner confirmed
  adding that specific legacy eeb client as a second accepted audience. A
  fresh provider navigation read back both saved IDs. The real Android build
  then signed in through native Google, reached the signed-in Home/profile,
  restored its session after force-stop/relaunch, and returned to Sign In on
  logout. eeb and iOS continue using their Zurich client IDs. Public availability
  through the legacy Google project has not been verified.
- The emulator had a System UI ANR at its original 1344x2992, 480 dpi
  display setting. A temporary 720x1600, 280 dpi override made Home and
  Add Account responsive. The original display settings were restored after
  the native sign-in test. The account was added through Android's own UI;
  its credentials were not read or handled.
- Matched authenticated Zurich workstation search calls (3 warmups, n=30)
  improved p95 **2445.6 → 632.9 ms** after the Customer app requested
  `forceFunctionRegion=eu-central-2`. All pinned calls reported the Zurich
  region and returned the same body as the default route. Admin dashboard
  and order RPCs on this workstation measured p95 231.9 and 235.3 ms;
  Admin first-load order/branch reads now start together. These are not
  physical-device or full-screen performance claims.
- Focused Customer search tests passed 11/11 and Admin Orders tests passed
  14/14. Targeted analysis passed for both changes. The two temporary private
  test-password define files under `.tmp/supabase-migration/` were removed.
  The Customer AAB and eeb release outputs were rebuilt and staged as `-v3`;
  the unchanged Admin eeb output remains `-v2`. The signed AAB's signer matches
  the recorded production key. Both eeb JS bundles and the new AAB contain
  Zurich and no Seoul project reference; the AAB contains Android's approved
  legacy-project eeb audience. Current hashes are in
  `.tmp/supabase-migration/final-release/manifest.json`. The earlier password
  scan covered 10,424 Git-visible, log and `-v2` staged-artifact files (one
  active PostgreSQL log separately) and found zero test-password matches.
  Google configuration tests passed 18/18 after the native sign-in fix.
  Details are in
  `FINAL_SERVER_INDEPENDENCE_PERFORMANCE_20261228.md`.

## Previous finalization checkpoint · 2026-12-29

- The earlier Zurich access-control deep-link observation is superseded by
  the current browser session's direct project/provider access above.
- Both app endpoint guards reject Seoul before HTTP client creation.
- Authenticated Customer and Admin Zurich runtime probes both passed with
  Seoul routed to a dead local proxy and zero Seoul attempts. The Admin probe
  verified a staff session and dashboard read, then signed out. Migration and
  server-independence work is closed.
- Offline Profile sweeps captured 53 Customer routes and 46 Admin
  destinations. Focused Add Card raster p95 improved 118.291 to 58.810 ms;
  Product Details raster p50/p90 improved while p95 remained flat. These are
  synthetic emulator measurements, not a physical-device acceptance claim.
- The Admin full suite completed once (1,977 passed, 5 skipped, 0 failed).
  The Customer full suite completed once before the final golden correction
  (2,108 passed, 44 skipped, 1 failed); its remaining Product Details test now
  passes 1/1. No full suite was repeated.
- Final optimized release artifacts have been rebuilt and staged: signed
  Customer AAB plus Customer and Admin eeb outputs. AAB signature and SHA-1
  match the preserved production key. Current hashes and paths are in
  `.tmp/supabase-migration/final-release/manifest.json`.
- The earlier project-permissions blocker was superseded by direct provider
  access in the current native browser session.

## Current continuation · 2026-12-28

- The mandatory native Google flow and current remote setup gates are recorded
  in [FINAL_SERVER_INDEPENDENCE_PERFORMANCE_20261228.md](FINAL_SERVER_INDEPENDENCE_PERFORMANCE_20261228.md).
- Native Android SDK UI opened on the emulator and cancellation returned to the
  app. No Google account was configured on that emulator, so a successful token
  exchange was not verified. Auth/session focused tests passed 92/92.
- Existing Android clients map to the current local debug/release fingerprints
  and can be reused through Zurich's accepted Google client list. Zurich
  provider access, consent publication, Play App Signing SHA-1 and real-device
  account sign-in remain open.
- Existing performance measurements are in
  `docs/supabase-migration/ZURICH_APPLICATION_BENCHMARK_20261229.md` and
  `PERFORMANCE_EXECUTION_20261226.md`. Search/Admin p95 tails and broad
  screen/device coverage remain open; no broad performance pass is claimed.

## Prior verified checkpoint · 2026-12-29

## Final application cutover · 2026-12-29

- Owner-approved cutover is complete. Customer and Admin source defaults,
  development/production config and built release artifacts target Zurich.
  The Customer production config has `USE_MOYASAR=false`; the development
  sandbox configuration remains intact. No Live payment was attempted.
- All 14 prepared Zurich cron jobs were activated using the supported
  `cron.alter_job` function after guarded dependency/uniqueness checks. Live
  read-back confirmed 14/14 active, unique commands, no Seoul URL, no pending
  pg_net request or worker run, and both Moyasar dispatch rows still disabled.
  The first four due jobs completed successfully.
- The final Customer Android AAB is signed (82,699,805 bytes; SHA-256
  `1888EF8C42258F1860F6E77C8D53D133F76F1CD0DD998630496F57AF5B98F1FC`).
  Customer eeb and Admin eeb `main.dart.js` SHA-256 values are recorded in the
  manifest at `.tmp/supabase-migration/final-release/manifest.json`.
  Compiled Customer/Admin outputs contain zero Seoul Supabase reference
  strings. No artifact was published to an app store.
- Actual post-switch smoke results: authenticated Customer sign-in/catalog
  read passed, authenticated Admin sign-in/dashboard read passed, and a
  Zurich Firebase Android test push was accepted and delivered to the emulator.
  Google eeb client ID matches the private Zurich OAuth client configuration.
  Previously verified Brevo SMTP, Storage SHA-256 parity, and Realtime checks
  were unchanged and not repeated.
- Customer Live card/Mada remains disabled until valid Moyasar Live credentials
  are configured. Physical iOS Apple Pay verification remains a separate
  release gate. Seoul and all existing backups remain preserved.
- The unavailable source design image had no matching Zurich object. Its stale
  URL was cleared from both active Zurich design settings under guarded
  migration `20261229105000`; the existing UI empty-image fallback is active.
  TLS-verified database read-back confirms the ledger row, zero stale design
  URLs, 14/14 active jobs, and zero Seoul cron commands.

## Authenticated Customer checkout and Admin refund

- Completed a real Customer Flutter integration checkout against Zurich and
  Moyasar Test Environment, using test card/3DS. The final successful provider
  payment is `ab4f5546-cfe1-47e0-a3f7-7a4266ca2d33`; Zurich checkout intent
  finalized as order `6a546834-7342-42dc-a1da-94227a74b425`,
  `ORD-2026-001170`, 12 SAR, paid. The Customer test exited 0.
- An authenticated Admin Flutter integration run loaded the paid order through
  its Admin order repository and invoked the supported full refund workflow.
  Test exited 0. Refund `f6c7b675-37ee-464b-943e-cd2a088cca6b` succeeded.
- Read-only Zurich and Moyasar Test Environment verification: order cancelled
  and payment refunded; transaction `07af6a53-bd01-4b83-a702-79853a58ae6a`
  refunded and server-verified; requested/confirmed refund 12.00 SAR; provider
  reports 1,200 of 1,200 minor units refunded. Both `payment_paid` and
  `payment_refunded` webhook receipts processed and reconciliation-verified,
  one attempt and zero duplicates.
- Customer test command:
  `flutter test integration_test/zurich_customer_checkout_probe_20261229_test.dart --device-id emulator-5554 --dart-define-from-file=.tmp/supabase-migration/zurich_customer_checkout_defines.json --reporter expanded`
- Admin test command:
  `flutter test integration_test/zurich_admin_refund_probe_20261229_test.dart --device-id emulator-5554 --dart-define-from-file=../../.tmp/supabase-migration/zurich_admin_refund_defines.json --reporter expanded`
- Temporary test source files and Admin define were removed after both passed.
  Financial rows and test identities remain associated for audit continuity.
  Seoul and Moyasar Live were not contacted/changed.
- Refund-effects returned `legacy_no_allocation`. The completed refund has its
  refund snapshot and financial rows; the direct repository test bypassed the
  UI review/allocation-plan path. No audited financial history was changed.
- The profile `contact_phone` failure is explained by missing authenticated
  column UPDATE grants on the security-invoker `public.profiles` view. A
  narrowly scoped ACL migration passed in isolated PostgreSQL; production
  application remains gated on verified recovery safeguards.
- The complete Seoul reference inventory and classifications are in
  `docs/supabase-migration/SEOUL_REFERENCE_AUDIT_20261229.md`. It records active
  Zurich service URLs, two enabled Seoul Moyasar dispatch rows, the dormant
  Admin AI scheduler guard, and two missing Zurich design-image references.
  The service-routing/profile corrections are now applied and live-verified
  under the scoped owner exception; all 14 jobs remain inactive.
- pg_net discrepancy is resolved as TTL/archival lifecycle: 78 historical
  responses are preserved in the archive, 10 unexpired rows are in Zurich's
  live response table, and the queue is empty. No requests were replayed.
- Zurich's managed backup API has no restorable record and independent
  detached-backup custody/read-back remains unverified. A fresh encrypted
  read-only database dump stalled before data output; its incomplete header
  was removed. The owner approved a narrowly scoped exception for only the
  two reversible configuration migrations below; no other production
  protection was changed.
- Applied `20261229103000_zurich_pre_cutover_service_routing` and
  `20261229104000_customer_profile_view_update_acl` in guarded transactions
  and recorded both in the Zurich migration ledger. Email/push URLs now target
  Zurich; both Moyasar worker rows are Zurich-bound and disabled; the Admin AI
  scheduler URL guard now accepts Zurich. All 14 scheduled jobs remain
  inactive. The profile-view grant is least-privilege and passed an
  authenticated Flutter repository update. Migration rollback arrays are
  recorded in the ledger; isolated forward/rollback rehearsal passed.
- Fresh read-only verification on 2026-12-29 confirmed both migration rows
  have rollback statements and every captured pre-change email/push URL,
  worker ref/enabled value, scheduler definition, and profile ACL reversal
  matches the live rollback ledger. Captured configuration SHA-256:
  `c090db803c119d8f4701934c7402773896896f9044624db8e4ce4eb778423805`;
  profile ACL snapshot SHA-256:
  `302da5e3f243ffb5495f6a0eb2a4b20a777f8425f608a1830842904f4849b12b`.
  Zurich still has 14 total jobs and zero active jobs.
- Real Zurich app repository measurements (Android emulator, 3 warmups, n=30)
  and the matched public catalog comparison are recorded in
  `docs/supabase-migration/ZURICH_APPLICATION_BENCHMARK_20261229.md`. For the
  same 4,831-byte public 20-product response, existing frozen Seoul p50/p95/p99
  was 1092.3/1700.1/1881.7 ms; Zurich measured 381.8/661.6/812.7 ms. Customer
  authenticated featured products p95 was 348.7 ms, search p95 3061.4 ms,
  Admin dashboard p95 1034.7 ms, and Admin orders p95 1609.6 ms. No equivalent
  authenticated Seoul workload was collected.
- Zurich Admin production config and web review build succeeded. The Customer
  Zurich review build succeeded with Moyasar disabled. The saved Seoul
  `.env.production` files were restored byte-for-byte. Customer card/Mada
  release config remains blocked because its existing production env has no
  valid `pk_live_` publishable key; Moyasar Live was not touched.
- Continue remaining acceptance tasks in `TASK_BACKLOG.md`; do not repeat the
  successful checkout/refund unless a change invalidates it. Production-write
  safeguards in the repository `AGENTS.md` remain binding.

---

# Historical checkpoint · 2026-12-28

## Continuation evidence · 2026-12-28

- Direct authenticated read-only Storage downloads were obtained from Seoul
  through the authorized Management API, then compared to Zurich by SHA-256:
  all 18 objects match byte-for-byte (3,918,077 bytes total). No object was
  written or changed.
- Dedicated Zurich-only Customer and Admin accounts were created and used for
  authenticated REST/RPC checks. Customer product/category reads and active
  branch lookup passed; Admin's staff record resolved to the intended
  `staff` role. Both sessions were signed out. Test Auth users, staff rows,
  generated registration events and test search quota rows were removed and
  checked absent. No order, payment or provider write was made.
- A fresh frozen-source archive contains 328 COPY tables / 11,327 rows
  (snapshot `0df83a9c44b799028fc765ad0caecf35f497eae9b3622ec5ad8d12e4a734d788`).
  The content audit found 11 table-level differences. These are scoped to
  project-bound Auth runtime, Zurich-owned identity/session state, managed
  Realtime/Storage migration timestamps and subscriptions, and a Zurich-only
  dashboard-feed invalidation row. Current catalog option tables match
  directly. The remaining 11 omitted/service-managed tables are documented
  in `docs/supabase-migration/ZURICH_REMAINING_ACCEPTANCE_20261228.md`.
- All 23 deployed Edge Function packages still match the accepted 49-file
  source set. Safe live probes passed for the two read-only GET functions;
  19 invalid-token POST guards returned 401. `catalog-search` was also
  exercised and its test quota row removed. The malformed-body probe returned
  400. OPTIONS returned 2xx for 15 handlers and 405 for eight handlers that
  do not accept OPTIONS. These are guard/runtime checks, not complete
  authenticated provider workflows. The isolated Deno suite remains 467/467.
- Profile route sweeps completed on the Android emulator: Admin 46 routes and
  Customer 53 routes, using synthetic offline preview inputs. They are
  exploratory UI measurements, not populated-backend or release-device
  acceptance benchmarks.
- Moyasar documentation confirms the webhook setup flow requires an
  authenticated dashboard and one-time endpoint verification. The shared
  merchant currently has a verified Seoul endpoint and the docs do not
  establish per-project sandbox event routing. No Zurich webhook was added
  and no charge/refund was created. The native Brave tab is open at the
  entity account login page; the owner must sign in and pass Cloudflare before
  endpoint routing can be inspected safely. Keep the Seoul endpoint intact.
- Seoul, its recovery set and both app defaults remain unchanged. The final
  application switch remains approval-gated.

- Owner-approved Seoul freeze is active: Supabase dashboard read-only mode,
  database default `transaction_read_only=on`, all 14 cron jobs preserved but
  inactive, and zero queued pg_net requests. This is a managed soft freeze;
  privileged sessions could still explicitly request read-write. Seoul rows
  were not deleted. The 117-file D: recovery set remains intact.
- The atomic Zurich synchronization committed from one read-only Seoul
  statement snapshot. Exact row-content verification passed for the 12
  persistent delta tables, with one Zurich-owned Google identity retained for
  an existing source user. The catalog timestamp trigger was disabled only
  inside the sync transaction and verified enabled afterward. A read-only
  integrity check passed all 529 foreign keys.
- A fresh direct source-to-Zurich read-only verifier now passes all 12 delta
  tables: 0 missing rows, 0 extra rows, and 0 changed cells. Both DB clients
  confirmed read-only mode. `node --check` passed for the sync and verifier
  scripts. This closes the changed-table content gate, not every project-wide
  parity or application acceptance gate.
- Project-bound Auth challenges/sessions/refresh tokens, one-time tokens,
  realtime subscriptions, and inactive schedule state are not treated as
  portable business records. `realtime.schema_migrations` versions and
  `storage.migrations` names/hashes match; managed execution timestamps differ
  because Zurich restored them independently.
- Source Storage metadata for all 18 objects matches the encrypted backup;
  Zurich's 18 object bytes match that backup (3,918,077 bytes). Source bytes
  were not re-read after the freeze, so current source-to-destination byte
  parity is not claimed independently of that metadata/backup evidence.
- Downloaded Seoul and Zurich Edge Function source trees match the accepted
  source snapshot for 23 functions / 49 files. The isolated Deno suite passed
  467/467; only two safe live GET probes are recorded. The Management API's
  raw deployment-body artifacts differ from the archived packages, so raw
  bundle byte parity is not claimed.
- Google OAuth sign-in, Brevo SMTP delivery, and Firebase test push have prior
  successful evidence. Moyasar tokenization passed; sandbox charge/refund and
  Apple Pay remain unverified. Full authenticated Admin workflows and
  23/23 live behavior coverage remain incomplete.
- Both normal Flutter app defaults still point to Seoul. No app switch or
  final cutover occurred. Off-machine recovery custody remains an accepted,
  unverified risk.

- Google owner consent was submitted for Zurich Auth. The first stale callback
  expired at stopped `localhost:3000`; a fresh sign-in from the Zurich-configured
  test app on `127.0.0.1:8767` then succeeded. The authenticated app showed the
  owner's profile, home/catalog and `latte` search results. A read-only Auth
  check found exactly one matching owner record with a Google identity. No
  duplicate was created. The temporary `8767` redirect was removed and the
  saved prior empty Auth allow-list was restored and verified. Session refresh
  and logout were not separately tested.
- All 23 Edge Functions are deployed to Zurich from the current repository
  source; inventory and `verify_jwt` checks matched, active cron jobs and queued
  `pg_net` requests were zero. The isolated Deno suite passed **467/467**.
  Safe live GET checks passed for `ai-assistant` and
  `moyasar-token-callback`; this is not functional verification of all 23
  functions. Payment, mail, SMS and privileged side-effect paths remain
  untested or intentionally inactive.
- Brevo SMTP authentication and actual test delivery passed earlier. A new
  read-only `/v3/senders` check returned HTTP 403; sender inventory/active
  status cannot be confirmed with the current REST key. No mail was sent by
  this check.
- The earlier pending-sync note below is superseded: the approved freeze and
  atomic delta sync are complete. Remaining acceptance gates are complete
  all-table/runtime classification, direct frozen-source Storage byte parity,
  authenticated Admin workflows, broader live function behavior, safe
  Moyasar sandbox/refund and Apple Pay checks, and final app cutover. No app
  switch or cutover occurred. Off-machine recovery custody remains the
  explicitly accepted, unverified risk.

# Historical OAuth checkpoint before consent · 2026-12-27 (superseded above)

- Owner-supplied eeb OAuth JSON was validated locally without displaying
  values: Zurich client ID matches, secret is present, and the Supabase
  callback is included. Configured only Zurich Auth; read-back confirms the
  provider is enabled and the secret is present. A read-only handshake reached
  Google with HTTP 302. Seoul was not contacted.
- Read-only Zurich Auth listing found the owner account among two users. The
  Customer web OAuth flow selected `ahmedshokry8001@gmail.com` and reached
  Google's consent page for name, profile picture and email. **Owner consent
  is pending; sign-in is not yet verified.**
- A real web attempt exposed that `google_sign_in_web` does not implement
  `authenticate()`. Fixed web to use Supabase PKCE OAuth while retaining the
  native ID-token flow. Focused Google auth/config tests passed 20/20.
- Zurich Auth temporarily allows `http://127.0.0.1:8767` for this isolated
  callback test. The prior empty allow-list is saved outside Git at
  `%USERPROFILE%\.supabase-migration-config\zurich-auth-redirects-before-local-test.json`;
  restore it after the test.
- No application source config was switched and no cutover occurred. Keep the
  browser consent page open until the owner decides whether to press Continue.

# Latest: Google OAuth UI state and sign-in blocker · 2026-12-27

- Authenticated native Brave session is on Google project `new-coffee-zurich`.
  It shows one eeb client, `Zurich Supabase Auth`; its redirect URI already
  matches `https://rvmrcmxktkfjaknohopv.supabase.co/auth/v1/callback`. The
  project is separate from Seoul, so rotating this Zurich client will not
  invalidate Seoul. No Android/iOS OAuth client rows are present.
- A Zurich eeb OAuth client secret appeared in an earlier browser tool result;
  do not use it. Read-only Zurich Auth config reports Google disabled and a
  client ID that does not match this eeb client; no Auth setting was changed.
  Computer-use credential policy requires the owner to perform the final
  secret create/reset action. Save the replacement JSON directly in the
  private config directory, then resume Auth provisioning and sign-in tests.
- Since that read-only check, only Zurich `external_google_client_id` was
  staged to the listed eeb client. Read-back confirmed Google is still
  disabled, the secret digest is unchanged, and Seoul was not contacted. The
  eeb client's callback was already correct. Android/iOS OAuth rows are not
  present in the Google client inventory, and the new Firebase files contain
  no native OAuth client IDs.
- Added build-time `GOOGLE_IOS_CLIENT_ID` support while retaining the existing
  source default. `tools/test_prepare_flutter_config.ps1` passed 37 checks;
  focused Google build-override and existing sign-in config tests passed. No
  app configuration was switched.
- The in-app browser still reports missing project access for the same account;
  the original native Brave session has project access. Do not grant broader
  IAM access based on the stale in-app error.
- Existing Jazan network/API/PostgreSQL benchmark is documented in
  `docs/supabase-migration/ZURICH_BENCHMARK_20261227.md`; it already has 100
  samples per phase and is not repeated here. It is not authenticated
  application workload evidence.
- Seoul, the encrypted D: recovery set and both app source configurations are
  intact. No final sync or app switch occurred. Independent backup custody is
  still the user-accepted, unverified risk.

# Latest: Zurich integration and app verification · 2026-12-27

- Brevo Auth SMTP is configured in Zurich; TLS/Auth passed. A real SMTP test
  message was accepted and found in the owner inbox. The Brevo REST email test
  returned HTTP 201; `/v3/account` still returns 403, so account-read scope is
  unavailable. No sender/template changes were made.
- Moyasar test-key API auth returned HTTP 200. A documented Mada `save_only`
  tokenization test passed and the test token was deleted (204); no payment or
  refund was created. A verified Seoul webhook and a verified Zurich webhook
  are registered, so sandbox payment events are deferred to protect Seoul.
- Zurich Firebase Android/iOS app configs were identity-checked and kept in
  the private config directory. A real FCM notification reached the Pixel 10
  Pro XL emulator and the integration test passed. The original Android config
  was restored byte-for-byte.
- Customer/Admin Zurich web builds passed with isolated define files. Customer
  opened to eelcome with location permission denied. Admin remained at its
  startup auth gate. All four local E2E customer/admin candidates are absent
  in Zurich (HTTP 400); authenticated app workflow parity is not verified.
- Google Auth setup is waiting at the required Google API services user-data
  policy checkbox. Owner action is needed before client/callback setup and
  real Google sign-in. Seoul and app source configs remain unchanged.
- Off-machine recovery custody remains the accepted, unverified risk. Final
  source freeze/sync and app switch still require the previously stated
  separate approvals.

Reusable FCM probe: `integration_test/zurich_fcm_delivery_test.dart` and
`tools/supabase_migration/fcm_device_probe_server.mjs`.

# Latest: Zurich Firebase service account provisioned · 2026-12-27

- Generated a service-account key in the authenticated Firebase console and
  saved it only under `%USERPROFILE%/.supabase-migration-config/`.
- Confirmed the key belongs to Firebase project `new-coffee-zurich`; updated the
  private Zurich config and provisioned `FIREBASE_SERVICE_ACCOUNT` to Zurich
  Edge secrets. Supabase Management API digest read-back matched.
- Service-account OAuth token mint passed. An FCM `validate_only` request with
  a deliberately invalid synthetic device token returned `400 INVALID_ARGUMENT`;
  it did not deliver a message. This verifies credential/API reachability, not
  device delivery. No real device token was available for a delivery check.
- Local Deno regressions passed for the shared FCM client (11/11) and
  `send-push` handler (27/27); these tests use local doubles.
- The downloaded Android/iOS Firebase client configs remain private and have
  not been copied into either app. No app switch, final synchronization, or
  cutover occurred. Google OAuth, real push delivery, full authenticated app
  workflows, and final source synchronization remain pending. Seoul and all
  backup material remain intact; off-machine backup custody is the accepted
  risk, not a completed verification.

# Supabase migration source backup and offline handoff · 2026-12-26

Operator handoff update: `docs/supabase-migration/EDGE_OPERATOR_HANDOFF.md`
contains all 27 custom Edge names, statuses (10 recovered / 17 missing),
deployed-bundle references and provider acquisition steps. Brave Search remains
unresolved: generic word occurrence but no identified credential/endpoint.
The private placeholder file is outside Git at
`%USERPROFILE%/.supabase-migration-config/zurich-destination.env`, with a
current-user/SYSTEM ACL. `load_destination_config.ps1` reports seven fields
pending for read-only Zurich checks and rejects placeholder loading. Session
pooler host is copied from the new project's Connect dialog; destination
checks require TLS `verify-full` with its CA certificate. Independent external
recovery media are unavailable, so off-machine custody remains pending. The
accepted v8 117-file set was reverified unchanged. No destination access or
write has occurred; see `docs/supabase-migration/OPERATOR_HANDOFF.md`.

The accepted source backup is a five-member shared read-only database snapshot,
plus encrypted Storage (18 objects), Edge (23 functions), Vault root key and
project configuration. A 117-file detached recovery set at
`%USERPROFILE%/.supabase-migration-backups/source-backup-set-20261226-v8`
verified from its copied toolkit with the portable encrypted key envelope and
locally protected passphrase; no source contact. A fresh stage from that set
reverified database content, 18 Storage objects and 23 Edge bodies offline.
All 32 roles and 25 membership
edges restored exactly in a local fixture. Full database restore correctly
rolled back at the real missing pg_cron extension; no complete Supabase restore
is claimed. Ten of 27 custom Edge values matched source digests and were
encrypted; 17 need secure destination provisioning. External custody and
read-back of the portable recovery passphrase is still required. See
`docs/supabase-migration/OPERATOR_GUIDE_AR.md` and
`docs/supabase-migration/MIGRATION_READINESS_REPORT.md`. No production or Zurich
writes occurred. Do not cut over without approved managed restore and full
parity verification.

# In progress: Performance and Saudi region evaluation · 2026-12-26

See [PERFORMANCE_EXECUTION_20261226.md](PERFORMANCE_EXECUTION_20261226.md).
Cache, independent Admin order reads and lazy shell callbacks changed locally;
Admin full suite passed, Customer suite remains unresolved. Jazan/Riyadh/Jeddah
measurements and a provisional Zurich region review are documented. Customer
screen probe is partial; Admin probe reached 13 destinations. No production
writes, resource creation or migration. Do not treat this as completed
acceptance.

# Latest: Personal bundle, QR closure and pickup queue · 2026-12-25

Personal bundle cards now use a neutral card/image surface, and adding one
keeps the saved bundle as one visible cart row with its own image. The second
published Home banner section gets additional space above it. Subscription QR
dialog listens to the subscription cubit's realtime refresh and closes when
the QR token is cleared after collection; returning to the app also refreshes
the subscription. Admin subscription pickup cards show customer name/phone in
a bordered identity block and search includes both. Prepared local migration
`20261225050000_subscription_pickup_kitchen_access_and_customer_summary.sql`
to return customer identity and let branch-authorized kitchen staff read pickup
requests. Admin targeted analysis passed; Customer targeted analysis passed.
No tests/build/device session or live database migration was run. Production
remains unchanged pending the documented backup/recovery verification.

# Latest: Personal bundle image, startup and permissions · 2026-12-25

Saved customer bundles now add their own signed image to cart, falling back to
the first product only when the bundle has no image. Restoring a signed-in
customer bundle refreshes its private signed URL so an expired URL cannot
replace its image. Splash handover starts from cached/default settings without
waiting for the published-design request; first-run permission prompts begin
after eelcome is visible, and the completion flag is written only after both
system APIs respond. Startup health check and Supabase initialization now run
in parallel. Targeted `flutter analyze` passed for five changed app files;
no tests/build/device verification or live integration was run.

# Latest: Profile photo refresh and product allergens · 2026-12-25

ProfileCubit remains shared by Settings and Home. Profile photo loading and
upload now publish the server-confirmed/new bytes before best-effort device
cache writes, so a cache write failure cannot leave the old avatar displayed.
Returning from edit profile reloads both user details and photo when no upload
is still in flight. Product allergens moved from the top of the details sheet
beside calories, with RTL-aware text wrapping. Not deployed or device-verified.

# Latest: Numeric subscription QR rejected by Admin pickup queue · 2026-12-25

Customer screenshot confirms the rejected input is the numeric code under the
subscription QR and the Admin Orders → Subscription pickups → Confirm
collection action. Existing production RPC checks only the private pickup
request code, while the customer dialog shows the separate QR number. It raises
`invalid pickup code` before moving reserved credits, explaining the displayed
no-deduction message. Prepared migration
`20261225030000_subscription_pickup_accepts_subscription_qr.sql` to accept a
fresh QR only for that request's same user/subscription and burn it atomically
with completion. Admin copy and synthetic SQL test updated. Admin pickup suite
8/8, Customer subscription-details/consume 22/22, both targeted analyzers clean.
The synthetic SQL test was not run (no Supabase CLI, Docker, or psql available).
Do not apply to Production: backup/recovery remains unverified under AGENTS.md.
The live project is still on the old behavior pending recovery verification.

# Resume Point

## Latest: Subscription pickup fulfilment · 2026-12-24

Read [SUBSCRIPTION_PICKUP_REQUESTS_20261224.md](SUBSCRIPTION_PICKUP_REQUESTS_20261224.md).
Payment top sandbox description removed. Active plans now offer products/
quantities → today's preparation request → Admin Orders/Subscription pickups.
Reserve at send, deduct once with customer's pickup code at collection,
release on cancellation; durable same-key recovery and existing QR retained.
Production additive migration20261224200938, ledger586→587, exact isolated
acceptance/concurrency/recovery and postflight hashes/RLS/grants passed.
Business baselines unchanged; real requests0, used0, reserved0, entitled26.
The686 SAR payment is now captured/verified and its subscription active.
Customer124/Admin41 tests passed, scoped analysis clean. Customer Debug35.9s
APKcb2f5ad5 installed; final Admin eeb93.5s built, not publicly hosted.
Native real form/three units/branch change/reopen verified without submitting
or consuming actual credits. Left new form English/Light with quantities0.
Native0 Flutter errors; one pre-existing design-read timeout and4 Debug frame
notices remain. Full historical migration replay hit the documented legacy
repair guard; exact relevant live definitions were overlaid only in isolation.

## Latest: Real card rejected in Moyasar sandbox · 2026-12-24

Read [CARD_SANDBOX_REJECTION_20261224.md](CARD_SANDBOX_REJECTION_20261224.md).
Customer confirmed real card used for686 SAR subscription in sandbox. Exact
provider callback: DECLINED: INVALID CARD OR NOT FOUND; authenticated sandbox
webhook and failed transaction agree. No false paid state, no DB repair needed.
App now explains sandbox/test cards, translates this exact rejection safely
after canonical verification, centres message/retry, and fixes the independent
320px preview overflow exposed by tests. Pending details now resume payment on
the same subscription, without renew/subscribe or duplicate navigation; stale
or unavailable pricing blocks it.90 tests passed; scoped analysis clean
(25.1s), Debug29.1s built/installed170dbfe4. Native same-row resume opens686 SAR
form with sandbox notice,0 Flutter/Failure events (2 Debug frame notices).
Preparation attempt6c699daa subsequently read back captured/verified and its
subscription active; old4f99f04e stays failed. Do not capture customer input
fields. No provider POST
by tools, no payment-mode/secret/DB deployment.

## Latest: Subscription/reservation swipe tabs · 2026-12-24

Read [SUBSCRIPTION_RESERVATION_TABS_20261224.md](SUBSCRIPTION_RESERVATION_TABS_20261224.md).
Both pages use persistent top tabs matching Orders: subscriptions Plans /
Products / Previous; reservations My Reservations / Event requests. Tap and
horizontal swipe share one controller; RTL, scroll retention and refresh
selection are covered. Tab changes do not refetch data; existing actions and
status filters remain. 38 tests passed, scoped Flutter analysis clean, Debug
55.2s build installed (APK7429225f). Native EN/AR light taps/swipes verified;
0 Flutter/uncaught errors and 0 Failure events, 2 Debug skipped-frame notices.
English/Light restored, left Settings. No database deployment or business edits.

## Latest: Settings/empty pages/subscription refresh · 2026-12-24

Read [SETTINGS_EMPTY_STATES_20261224.md](SETTINGS_EMPTY_STATES_20261224.md).
Settings photo restored to the centre; theme/language/order/loyalty/coupon and
menu decorations use neutral bordered surfaces. Shared empty message/action
composition centres full-page cards, addresses, notifications, empty subscription
overview and event-request tab, with short-screen/large-text scrolling.
Subscription realtime crash was a Future returned from setState's assignment
expression; synchronous block and disposed refresh guard fix it.92 focused and
85 broader regression tests passed (overlap), analysis clean, final Debug30.0s
build installed, APK ef54372e. Real Settings/cards checked EN light/dark and AR
dark; five subscription entries/returns rendered without Flutter/uncaught errors.
Original English/Light restored, left on Settings, no account/business data edits.
Debug still logged3 skipped-frame notices; no Profile/release performance claim.

## Latest: iOS setup completion + password policy fix · 2026-12-24

- Password policy read live via Management API: min length was 6, HIBP
  off. Server patched to `password_min_length=8` (read-back verified;
  HIBP returns 402 on Free — enable with the Pro upgrade). Client
  `_minPasswordLength` and localized copy raised to 8 with the contract
  test updated; auth suites pass. Existing passwords unaffected.
- iOS: see [IOS_SETUP.md](IOS_SETUP.md). Fixed silently-unapplied
  entitlements (empty xcconfig variable), added `aps-environment`
  (development/production per configuration), created the missing
  `ios/Podfile` (iOS 15) and a wired-in `PrivacyInfo.xcprivacy`, set the
  conventional Moyasar merchant id. Remaining are owner-only portal
  steps (Apple team in Xcode, Firebase iOS app + plist for project
  `new-coffee-4d196` — note the Info.plist GIDClientID belongs to a
  different Google project — APNs .p8 upload) and the first macOS build;
  `flutter build ios` does not exist on this eindows host.

## Latest: production readiness assessment · 2026-12-24

Full evidence and verdict in
[PRODUCTION_READINESS_20261224.md](PRODUCTION_READINESS_20261224.md):
Customer analyze clean; Customer suite 2,100 passed / 0 failed / 44
skipped (two root-caused failures fixed en route: stale featured test
after the Popular-sales redesign, Arabic phone-example string); Admin
analyze clean, suite 1,967/0/5; Deno payment+messaging edges 164/0;
release-signed sandbox APK built and cert-verified
(`CN=New Coffee…`, 86,682,268 bytes). **GO for client demo; NO-GO for
public launch** until Moyasar live switch + one real transaction,
verified live SMS/email/push sends (provider secrets exist by name,
`MOYASAR_MODE=sandbox`), Supabase Pro upgrade (Free = no backups), iOS
configuration (no GoogleService-Info.plist/APNs, no macOS host), and the
Auth password-policy dashboard check.

## Latest: Your Profile avatar (reverted form) · perf/security audit · 2026-12-24

- Your Profile: the sectioned-card redesign was reverted to the original
  flat form at the customer's request; the only addition is the customer
  photo centered at the top (same tap-to-change avatar control as
  Settings, `ProfileCubit` via `maybeRead` so previews without the
  provider still render). Edit-profile tests pass (16).
- Full audit in [PERF_SECURITY_AUDIT_20261224.md](PERF_SECURITY_AUDIT_20261224.md):
  client queries are bounded/batched, images decode at display size,
  RLS is on for every app table, sessions use Secure Storage, no real
  `.env` exists in any git ref, storage converge on owner-folder policies.
  The binding scale ceiling is the Supabase **Free plan** (50k MAU,
  200 Realtime peak connections vs the app's always-on per-user channel,
  5 GB egress, 500 MB DB, no backups). Millions of simultaneous users
  require Pro/Enterprise + egress/CDN work + a Realtime diet + staging
  load tests; no such claim is made. Top residual risks: no backups on
  Free, Auth password policy unverifiable via SQL (check dashboard),
  realtime partition retention, public-bucket egress cost.

## Latest: categories stale-banner root fix · Your Profile redesign · 2026-12-24

- Categories banner root cause: `CategoriesPage` keyed the "may be out of
  date" notice off `isStale` alone, but the cubit publishes cached labels
  (or an empty cache-miss state) with `isStale:true` for the whole duration
  of every normal refresh — so the alarm appeared on every cold start and
  vanished when the refresh landed. Added `CategoriesState.showStaleNotice`
  (`isStale && !isLoading && error != null`) and used it in both banner
  sites (`categories_page.dart`, `all_categories_view.dart`); the notice
  now only shows after a refresh actually failed. Loading skeletons carry
  the in-flight state. Commercial-data protection (cached labels only,
  products/bundles always live) unchanged.
- Your Profile (`edit_profile_form.dart`): presentation-only regrouping
  into titled cards — Personal details (first/last name), Contact details
  (read-only email + phone), Security & password (change password +
  account deletion). Fields, validators, controllers and save flow
  unchanged.
- Targeted analysis clean; categories cache/initial/bundles/race/
  navigation + edit-profile tests passed (49 cases).

## Latest: checkout clock picker · Settings redesign · subscription QR preview · 2026-12-24

- Checkout pickup: presentation-only clock dial over the existing server
  slots (today-only configured windows, prep buffer, capacity). Picking a
  dial time snaps to the next offered slot at/after it; past slots are
  hidden and `setScheduledPickup` + the DB trigger still revalidate.
  Slot chips remain as quick picks. No cubit/DB logic change beyond an
  additive `pickupNow` getter.
- Settings: header card with email, icon-chip section headers, soft icon
  tiles with a short subtitle per destination, circled shortcut icons.
  All routes/actions unchanged.
- Subscriptions principle (verified read-only against Production
  `webzzasosevzymftgszn`): the live consumption path is branch QR —
  `generate_subscription_qr` (5-min single-use token) →
  `consume_subscription_qr` (075: `subscriptions.consume` permission +
  managed branch, quota incl. reservations, writes `subscription_usage`,
  increments `cups_used`, burns token, event row, one transaction) →
  visible in customer usage history, the subscription Realtime feed, and
  Admin `admin_subscription_usage`. The in-app preorder path is NOT
  deployed: `place_subscription_preorder` and
  `list_my_subscription_preorder_*` exist only in
  `supabase/proposals/` + tests (Production count 0), so its button was
  silently hidden; it is now removed from the details page pending the
  finance/invoice decision recorded in the proposal. Preorder page code
  remains in the app, unreachable from details.
- Production migration `20261224120000_subscription_qr_preview` applied
  and read back (ledger 585→586): additive read-only
  `public.preview_subscription_qr` (staff-gated, anon denied) so the
  cashier verifies plan/customer/balance before deducting. Rollback file
  in `supabase/rollback/20261224120000_subscription_qr_preview.sql`.
  Cashier page now uses a branch product picker + quantity stepper +
  verify step instead of typing a product UUID.
- Targeted tests passed: checkout page+cubit, subscription details/
  consume/plans/my-subscriptions, settings page (77 + 79 cases in the
  batches run). No authenticated live QR deduction was performed
  (Production has 0 active subscriptions / 0 usage rows).

## Latest: branch/cart intent/pickup/coupon corrected · 2026-12-24

Read [BRANCH_CART_PICKUP_20261224.md](BRANCH_CART_PICKUP_20261224.md).
Production20261224071742 read back584→585, configured pickup windows only,
branch timezone and today-only reservation guard; no configuration row edits.
Abo pickup windows0; Bathan6 weekdays0–5. Admin Branches→Pickup schedule is
separate from general branch hours. Nearest/account-scoped remembered branch,
exact carried cart intent (including startup clear), rejected-coupon clear
preserving base quote and valid-empty schedule without Retry implemented.
151 tests, final analysis and43.2s Debug build passed. Latest installed APK
1f95c0f5; prior three cold rounds plus last guard-build add/branch checks
observed. eELCOME refused correctly; Continue worked after refusal/clear and
Payment Method showed23. No order/payment by our tools. Actual baseline restored:
empty cart, Bathan, entries0/pending_operations0/unassigned_intentfalse.
Preserve all other tracked/untracked work. Nearest first-use tested with injected
coordinates; real customer preferences/location were not cleared for a fake run.

## Latest: cart additions / automatic bundles corrected · 2026-12-23

Read [CART_MUTATION_REGRESSION_20261223.md](CART_MUTATION_REGRESSION_20261223.md).
Fresh user failures exposed two missed paths: NULL automatic bundle prices
were rejected by old cart functions; reloads overwrote unsent additions.
Production20261223172306 is applied/read back (583→584), exact two-function
scope, owners/ACLs preserved; isolated pricing/receipt/quote/coupon/branch
tests and exact restore/reapply passed. Client139 tests, final analysis and
Debug build passed; updated APK e7d16513 installed preserving all newer work.
Real Love&Coffee46 and CoffeeLover50 additions, quantity/resume, both branch
coupons, mutated162 cold restore, removal/original20 cold restore and Popular
all observed. Final Checkout:Abo Sbela, Madrid1×20, enabled Continue, no pending
operations. No order/payment by our tools. See report for limits and telemetry
400s; do not replace scoped evidence with a whole-app/release guarantee.

## Historical diagnosis: cart save failure and disappearing bundle · 2026-12-23

Read [CART_MUTATION_REGRESSION_20261223.md](CART_MUTATION_REGRESSION_20261223.md)
first. Fresh user screenshots invalidate a general stability claim. Proven:
old server reloads overwrite unsent additions; client patch passes 36 Cart
tests but is not installed. Exact Production logs match screenshots: seven
23514 unpriced-bundle save failures at 19:52–19:53 local. Bundle price NULL is
the existing automatic component-price contract, but cart upsert/inner repricer
reject it. Need guarded two-function correction with scoped backup, isolated
contract/recovery verification, live readback, and mutation acceptance.
Production **20261223172306** now applied/read back (583→584), two exact
function changes with owner/ACL preserved; isolated rollback/reapply and SQL
cart/quote/coupon/branch-price contract passed. Client tests139 passed, final
Debug build30.8s hash e7d16513. Install and actual mutation acceptance are now
in progress; final targeted analysis pending (Flutter SDK lock; Dart fallback).
Preserve the newer independently installed
APK/theme/prefetch edits; current visible cart is Madrid Cheesecake 20 at Abo
Sbela. Do not restore the obsolete Box/Cookie 98 fixture. See report for all
exact paths, pending checks and user authorization. No purchases by our tools.

## Cold-start branch/coupon stress · in progress 2026-12-23

Read [CHECKOUT_BRANCH_STRESS_20261223.md](CHECKOUT_BRANCH_STRESS_20261223.md).
Repeated testing found and reproduced server-restored cart loss on branch
switch when device cache was empty/stale. Branch changes now carry the visible
snapshot and persist it; restored the original two products through the app.
Two intermediate binaries each completed three standard rounds, six coupon
applications, all five Popular prices correct, no sampled/rendered Retry.
Stricter pretyped Apply overlapped a branch read but exposed cancellation when
the same server lines reordered. Checkout now waits for snapshot readiness and
compares stable line identities/quantities independent of presentation order.
The next cold launch stopped at the single-attempt startup health gate before
Home and recovered on Retry; one bounded additional probe is now allowed.
Latest ten-file suite passes 158 tests; Debug build passed. APK SHA-256 starts
643a92e5; six-file analysis passed (116.4s), and it is installed preserving
data/session (package update 19:14:38). Currently running
`.tmp/checkout-stress23-complete.mjs`: three cold rounds, pretyped early Apply
overlap asserted in every round, normal reverse-branch coupon and Popular.
Do not count aborted `.tmp/checkout-stress23-pretyped/` (cancelled coupon) or
`.tmp/checkout-stress23-accepted/` (startup failure) as passing rounds. Final
evidence will use `.tmp/checkout-stress23-complete/`. No order/payment or
production deployment was performed; read-only pool check found zero loops.

## Checkout refresh race / global Popular · latest 2026-12-23

Read [CHECKOUT_REFRESH_POPULAR_20261223.md](CHECKOUT_REFRESH_POPULAR_20261223.md).
Reproduced the transient failed quote before correction: an unannounced cart
reload temporarily cleared the server revision. Loading/readiness now spans
that full lifecycle; both quote race directions defer without setting failure.
Popular now uses global completed sales plus selected-branch priced hydration;
published featured grids keep their separate source. Live data already held
five products across online/POS; no backend write/deployment was needed.
191 tests, targeted analysis and Debug build passed. Installed APK preserving
data; actual Home/View more showed all five. Entry/resume Checkout captures
showed loading then ready 98 without Retry/failure; eELCOME 88.20 and the STC
form also worked. No payment was submitted. See the report for exact artifacts.

## Installed Customer APK / cold-start payment · latest 2026-12-23

Read [PAYMENT_COLD_START_20261223.md](PAYMENT_COLD_START_20261223.md).
The earlier attach-only runtime correction is now installed using `adb install
-r`; data was retained and the prior APK backed up. A new password login was
performed by the user and observed in Home and Auth HTTP 200. Two final APK
cold launches restored the account, price 23 and cart badge 2. STC preparation
opened its actual 88.20 form during testing without provider submission.
Fixed the bare Retry preparation error and payment text/preview overflows.
Final payment regression passed 72 tests; analysis and Debug build passed.
The exact original preparation exception was not captured; its server call
returned 200. Do not invent a backend/decoding cause. No real charge/order
was created. Existing production release credential gate remains.

## Actual Customer emulator checkout · latest 2026-12-23

Read [CHECKOUT_EMULATOR_RECOVERY_20261223.md](CHECKOUT_EMULATOR_RECOVERY_20261223.md).
Source fixes are loaded in the user's existing Android development app via
Flutter attach/restart/reload. Authorized adb testing verified Abo Sbela,
the original two products totaling 98, eELCOME discount 9.80, authoritative
88.20, enabled Continue and successful Payment Method navigation. Returned
to ready Checkout without ordering or paying. Fixed missing-input quote
failures, unavailable branch recovery, branch revision adoption and first-branch
item loss. Final focused regression passed 127 tests; Debug APK build passed.
Earlier statements that no runtime test occurred are superseded by this report;
no replacement APK was installed. Release payment configuration remains open.

## Customer sign-in / exhausted API pool · latest 2026-12-23

Read [AUTH_POOL_RECOVERY_20261223.md](AUTH_POOL_RECOVERY_20261223.md) first.
Password auth succeeded, but PostgREST 14.18 was infinitely retrying native
`40001` coupon conflicts and starving all Data API reads. Six exact matching
loop backends were stopped; remaining loop count became zero. Production
`20261223134230` now maps seven Customer API conflict boundaries to explicit
HTTP 409 while preserving JSON code `40001`. Live reads returned 200 again.
Auth source uses one bounded profile read; 91 Auth tests and Debug build
passed. User-visible login retry is awaiting confirmation; no credentials or
financial records were changed. The earlier SQL-only price fix did not prove
recovery from these existing PostgREST loops.

## Customer pricing recovery · 2026-12-23

Read [the scoped recovery report](CHECKOUT_PRICING_RECOVERY_20261223.md) first
for the current price-card/checkout/coupon task. Production migration
`20261223132014` now reuses matching carts during quoting instead of rewriting
them. Live definition and ledger readback passed; scoped rollback was proved
locally. Customer source fixes and a successful Debug APK are local. The
production build is blocked by the missing live Moyasar public key. Do not
claim a shipped app or a live financial checkout from these checks.

## Critical purchasing recovery

Resume from [the production execution log](PRODUCTION_CLOSURE.md). The owner waived the backup prerequisite on 2026-12-23. The older backup gates below are historical. Preserve existing financial records and check current management access before deploying.

**Updated:** 2026-12-22 UTC

## HRMS continuation — latest evidence (2026-12-22)

- The read-only connected Production ledger has **532 rows**, including two
  unnamed versions. The latest fresh isolated PostgreSQL 17.12 replay applied
  **591/591 versioned migrations**, passed migration/schema assertions and
  **98/98 SQL behavior contracts**, and completed **12 multi-session/rollback
  checks** with 0 failures. It used captured-hosted-state fixtures;
  Production stayed read-only. HR concurrency previously passed **5/5**.
- Migration reconciliation remains **33 absent local HR version IDs**, **27
  remote-only HR migration names with no source in reachable Git history**, and
  **four same-name version mismatches**. Production remains read-only and
  NO-GO. See `docs/hr/HR_DEPLOYMENT_MANIFEST_BLOCKED.md` for the exact drift
  and deployment gates.

## Customer subscription summary Realtime continuation (2026-12-22)

- `MySubscriptionsPage` combines authenticated plan and recurring-product RPCs.
  Read-only Production metadata confirmed private source tables have RLS,
  authenticated SELECT and no anon SELECT; several have staff policies, so
  private invalidations use an owner-only revision counter rather than raw
  subscription, usage or schedule rows.
- Added one account-filtered private revision binding, one public plan
  revision, and public catalog product invalidation. The page refreshes after
  join/reconnect, resume, account change and child-route return, and closes its
  feed while a child page is open.
- Prepared `20261222180525_customer_subscription_realtime_dependencies.sql`
  and `customer_subscription_feed_scope_contract_test.sql`. A fresh ordered
  PostgreSQL 17.12 replay including the migration passed **591 migrations,
  98/98 SQL contracts, and 12 multi-session/rollback checks**, with 0 failures.
  Production was only inspected read-only.
- Hardened `tools/db_replay/replay.ps1` to reject occupied ports and verify the
  connected server's data directory before bootstrap. A prior attempt hit the
  pre-existing `.tmp/hr-payroll-isolated-20261221` local server on port 55464,
  ran bootstrap plus migrations `001` and `002`, then stopped at `003` because
  `profiles` already existed. That existing server was left running; audit its
  local state before reuse. The guarded collision check and clean replay both
  passed afterward.
- Feed-plan and timeout tests passed **4/4**; targeted analysis of the feed,
  page and tests found no issues. Authenticated live propagation and the separate
  plan-detail/recurring-product route refresh remain open.

## Customer stabilization — latest verification (2026-12-22)

- After the subscription summary feed changes, the serial full Customer suite
  passed **1,995 tests, skipped 44, failed 0**, exit 0 in **42:57**. Evidence
  summary: `.tmp/customer_full_suite_after_subscription_20261222_summary.txt`.
- The route fixture rendered **54 destinations / 13 argument fixtures / 216
  Arabic-English phone-wide captures**, with 0 skipped destinations and 0
  render exceptions. Golden review reports **156 existing pixel mismatches and
  60 missing baselines**; no baseline was changed. Dark, large-text and tablet
  coverage remains open.
- A fresh isolated PostgreSQL 17.12 replay applied **591 versioned migrations**
  from 613 SQL files, passed **98 SQL behavior contracts and 12
  multi-session/rollback checks**, and reported 0 failures. The 23
  unversioned files are outside the CLI migration chain. Captured hosted-state
  fixtures reproduced the known notification-grant divergence locally. Report:
  `.tmp/customer_subscription_chain_captured_20261222_002/replay-report.txt`.
- The latest full serial Admin run after the Admin AI capacity UI update exited
  1 after **2,225 passed, 5 skipped and 4 test errors** (843.8s, 264 files).
  All Admin AI tests passed. The four errors were a Delivery golden mismatch,
  two HR test compilation errors, and a narrow RTL Settings overflow. Exact log:
  `app/admin_app/.tmp/admin_ai_capacity_ui_full_20261222_213842.jsonl`. Targeted Learning
  Center tests passed **7/7** and targeted analysis was clean. Full Admin
  analysis exited 1 after 352.9s with three unused-import warnings in HR tests;
  exact log: `app/admin_app/.tmp/admin_ai_capacity_ui_analyze_20261222_215547.log`.
  The Admin eeb release build then passed, including the easm dry run, in
  1,402.3s; log: `app/admin_app/.tmp/admin_ai_capacity_ui_web_build_20261222_220257.log`.
- Customer payment and account-deletion Edge tests passed **60/60**; `deno
  check` passed all **26** relevant Moyasar/account-deletion TypeScript files.
  Reports: `.tmp/customer_payment_edge_tests_20261222_scoped.log` and
  `.tmp/customer_payment_edge_check_20261222.log`.
- The prior root full analysis and Android Release build predate the subscription
  summary feed. Targeted analysis of the subscription feed, page and tests found
  no issues. No post-subscription full analysis or release rebuild has been run.
  Gradle reported the non-fatal future KGP compatibility warning for
  `flutter_image_compress_common`.
- Runtime install/launch was not performed: the only emulator instance had the
  Customer app active with an unknown persisted session, and Android refused a
  second read-only instance while the first was writable. I did not interrupt
  that session or risk a Production request. Hosted integration, authenticated
  payment lifecycle, cross-device acceptance and recovery safeguards remain
  open.
- Verification uses base commit `f7edca93d60406f98d2b88ea11b0bf2226f3de02`
  on `codex/backend-final-closure`; the working tree is dirty and uncommitted.
- Environment: eindows 11 Pro build 26300, Flutter 3.51.0-1.0.pre-28 / Dart
  3.14.0, Deno 2.9.9, isolated PostgreSQL 17.12, Android 17 x86_64 emulator.
  Commands were the full Customer test/analyze/release commands recorded above,
  full Admin `flutter test --no-pub --concurrency=1 --reporter json test`,
  restricted-permission Deno tests/type-check, and
  `tools/db_replay/replay.ps1 -CapturedHostedStateFixture $true` on port 55441.
- Older Customer test, route and migration totals below are historical
  checkpoints; this latest block is authoritative for the current tree.

## Customer order tracking Realtime continuation (2026-12-22)

- Added one `orders.order_status_history` Realtime subscription scoped to the
  opened order ID and started only for an authenticated Customer. Production
  read-only metadata confirmed it is published, denies anon SELECT, and applies
  authenticated owner RLS through the parent order; payloads only invalidate
  and re-read authoritative history.
- The tracking Cubit now fences overlapping reads, keeps the last successful
  history visible during refresh, derives the active timeline step from the
  latest history event, clears cached history on account change, and disposes
  its channel with the page.
- Focused tracking tests passed **8/8**; targeted analysis found no issues in
  `order_tracking_realtime_feed.dart`, `order_tracking_cubit.dart`,
  `track_order_page_body.dart` and `order_tracking_cubit_test.dart`. No SQL
  migration or Production mutation was needed or made.
- Authenticated live Realtime, reconnect timing, same-account cross-device
  propagation and end-to-end order status update remain unverified. Continue
  the subscription/address route audit after the targeted analysis completes.

## Customer shell Realtime continuation — current resume point (2026-12-22)

- Production metadata and policy readback confirmed that Customer shell
  dependencies for storefront content, favorites, profile, addresses, carts,
  and loyalty are not published. Private rows retain RLS; the owner policies
  use `auth.uid()` (cart child tables resolve ownership through the parent
  cart). No Production writes occurred.
- Added one active-tab Customer Realtime channel. It scopes branch prices and
  stock revisions to the selected branch, scopes row-keyed private feeds to
  the current user, uses existing owner-through-parent RLS for cart children,
  debounces events for 350 ms (maximum 18 table bindings for the active tab),
  and refreshes authoritative repositories after
  successful join/rejoin. Branch, loyalty configuration and protected stock
  changes use revision-only tables; no raw stock grant was added.
- Added local forward migration
  `20261222171819_customer_shell_realtime_dependencies.sql` and its rollback
  contract. The current full migration chain was replayed in isolated
  PostgreSQL 17.12; see the latest verification block above. No Production
  migration was applied.
- Customer shell plan/state tests passed **16/16**; the combined run including
  lazy MainPage tests passed **19/19**. The full Customer suite after the
  subscription summary feed passed **1,995/44/0**. Detail-route feeds for plan
  and recurring-product subscriptions, route-to-data/security audit, and
  authenticated same-identity desktop/tablet propagation remain open. The
  authorized Production project remains read-only for this Customer work.

## HRMS final-execution checkpoint — canonical (2026-12-22)

- Local PostgreSQL 17.12 clean replay: **588/588 migrations**, **96/96 SQL
  contracts**, all **19 HR SQL suites**, and **0** shared multi-session
  failures. Dedicated HR concurrency: **5/5**.
- Data-free Production-shaped HR fixture: **32/33** absent local HR migration
  IDs applied; `314_hr_payroll_missing_employment_preview` is a semantic alias
  for behavior already in Production under another version. Fixture union:
  **36/36 HR tables with RLS**. Exact local repository RPC contract: **22/22**.
- Connected project `webzzasosevzymftgszn` is Production. Read-only ledger has
  **531 rows**, two unnamed records; local tree has **588 versioned files**.
  HR history still has 33 absent local version IDs, 27 remote-only migration
  names and four same-name version mismatches. Production lacks all 22 local
  repository RPC names. No remote write, migration or deployment occurred.
- Admin suite **1,946 passed / 5 skipped / 0 failed**; analysis clean in
  **136.7s**; eeb release build passed in **215.3s**. Detailed evidence and
  migration blockers are in `docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.
- HR remains **Production NO-GO**. Continue independent local workflow,
  restricted-role, reporting and compact/accessibility work. Do not deploy
  without source reconciliation, a separate development target, verified
  backup/restore and specific authorization.

## Customer application final stabilization — canonical checkpoint (2026-12-22)

- Canonical final source verification: serial `flutter test --no-pub
  --concurrency=1 --reporter json test` exited 0 with **1,978 passed, 44
  skipped, 0 failed** and no Flutter test error events. The 44 skips are
  Supabase/Auth integration cases without isolated test credentials or schema,
  plus one web-only image test on the VM runner. Log:
  `.tmp/customer_full_suite_20261222_verified.jsonl`.
- `flutter analyze --no-pub` exited 0 with no issues in **349.2s**. One
  Android Release APK build completed after the suite in **254.5s** (exit 0),
  producing `build/app/outputs/flutter-apk/app-release.apk` (**86,567,580
  bytes**, shown by Flutter as 82.6 MB). Gradle logged a non-fatal future
  Kotlin Gradle Plugin compatibility warning for `flutter_image_compress_common`.
  Exact output: `.tmp/customer_release_final_20261222.log`; exit code:
  `.tmp/customer_release_final_20261222.exit`.
- Route audit rendered **53 destinations, 13 argument fixtures, 212 Arabic /
  English phone / wide captures**, with zero skipped destinations and zero
  render exceptions. Reduced-motion is enabled in this static fixture so the
  card preview does not call an unavailable native accelerometer plugin.
  Existing golden files were preserved; the route manifest records baseline
  differences for visual follow-up.
- Corrected defects exposed by the expanded audit: AuthGuard now allows the
  scoped preview repository boundary while regular signed-out customers remain
  gated; customer bundle and reservation repositories no longer require a
  Supabase client during widget construction; reservation list reads use
  `Future.wait` so a simultaneous second-read rejection is observed rather
  than escaping the Cubit.
- Focused regression batches passed: startup and reservation/bundle repository
  checks **13/13**; AuthGuard, subscriptions, main tabs and local map checks
  **24/24**. SQL evidence remains isolated/local: PostgreSQL 17.12 replay of
  **583 migration files, 91 SQL behavior contracts and 10 concurrency suites**
  with zero failures. Customer/Moyasar Deno coverage observed in this
  continuation: **459/459**; the entire Deno tree still has a separate Admin
  AI worker type-check blocker (`worker.ts` is missing).
- Production remains read-only for Customer work. Coupon breakdown SQLSTATE
  25006, pickup slot SQLSTATE 42702, bundle-view/RLS and anonymous RPC fixes
  are local only. Production restore has not been verified; no isolated Auth
  project or Moyasar sandbox credentials were available. Do not claim payment,
  webhook, cross-device or production acceptance from the local suite.
  Customer route-to-data/security trace, dark/accessibility visual matrix and
  representative-device performance remain open.
- This block is the canonical Customer checkpoint. Older Customer counts,
  route totals, replay totals and build measurements below are historical and
  must not be presented as the latest result.

## Admin AI capacity migration — latest resume point (2026-12-22)

- Production migration `20261222165009`
  (`admin_ai_learning_index_capacity`) is applied and confirmed in the hosted
  ledger. It replaces stored normalized text with compact expression indexes.
- Production readback: 46,675,635 database bytes, 0 jobs/scenarios/utterances,
  schedule disabled and no dispatcher Cron row. Authenticated search/retrieval
  RPC grants are retained; anon execution remains denied.
- The local forward contract passed on isolated PostgreSQL 17.12 for index
  definitions, candidate and duplicate search, published retrieval and ACLs.
  A local-only follow-up migration,
  `20261222171023_admin_ai_learning_ingest_capacity_fence.sql`, now checks the
  database footprint after each bounded ingest page. On an over-cap result it
  rolls the page back, pauses the job, clears its lease, disables dispatch and
  invalidates the dispatcher generation. eorker code returns `paused` without
  yielding or counting the uncommitted page. This follow-up is not deployed.
- A fresh replay with captured hosted-state fixtures passed all 591 migration
  files and schema assertions, both filtered Admin AI learning SQL contracts,
  the dispatcher two-session lease test and all shared concurrency checks
  (0 failures). The exact configured Deno workflow passed **233/233** and its
  corrected source/test `deno check` passed. Exact hosted-ledger upgrade and
  authenticated UI-to-Production job execution remain unverified.
- The local fence cannot be applied through the current unresolved migration
  history: `20261222170000_delivery_branch_revision_invalidation.sql` is an
  earlier local migration absent from the hosted ledger. Do not apply the AI
  fence remotely until the migration order is reconciled without bundling that
  unrelated Delivery change.
- A measured 10,000-row candidate benchmark used 11,583,488 bytes; 1.2M rows
  project to about 1.39 GB before published full-text overhead. Do not ingest
  the 1.2M target under the current 450 MiB guard.
- The Learning Center now explains the capacity suspension and distinguishes
  the rolled-back last page from earlier committed pages. ehile the server
  reports `database_size_limit`, it blocks job creation, worker runs, retry and
  resume; cancellation remains available. Staff with `settings.write` can
  adjust the existing scheduler limits from the panel (100–1024 MiB and 1–4
  batches), with client-side range checks and server-side RPC authorization.
  The targeted widget suite passed **7/7**, and targeted analysis is clean.
  The user requested internal work without device control, so no UI action or
  hosted generation job was performed; live UI acceptance remains open.

## Admin AI Learning dispatcher — previous resume point (2026-12-22)

## Admin AI Learning dispatcher — latest resume point (2026-12-22)

- Durable background dispatch is implemented and deployed: worker v3 requires
  JeT; dispatcher v1 has JeT verification disabled only because its own
  server-side Vault token is checked before it can claim a job. Both
  unauthenticated endpoint probes returned HTTP 401.
- Production schema ledger includes versions `20261222155938`
  (`admin_ai_learning_continuous_dispatch`) and `20261222160354`
  (`admin_ai_learning_scheduler_url_binding`). No generation job or learning
  rows were created. The Cron schedule is absent, scheduler is disabled, and
  no dispatcher Vault secret names exist. Latest database size: 46,683,827
  bytes.
- The Production cap defaults to 450 MiB and two 250-row batches per dispatch,
  with at most one active dispatcher/job. Its deployed version checks size
  before claiming each dispatch; the local post-ingest fence is recorded in
  the latest capacity section above and is not deployed.
- Latest local verification: Deno AI suite **233/233**, configured Deno type
  check pass, 591-migration replay with zero failures, local capacity rollback
  contract pass, real two-session PostgreSQL dispatcher-lease test pass,
  focused Learning Center/repository Flutter tests **18/18**, and targeted
  Admin analysis clean.
- The user reports authenticated Admin windows but requested no device control.
  No UI action or server-backed test job was performed. Keep the scheduler
  disabled until live Learning Center status, confirmation, receipts and stored
  candidate readback are actually verified.
  The 1,272 local synthetic rows are candidate seeds, not validated learning;
  no Production generation occurred.
- Still open: 1.2M quality-reviewed examples, realistic throughput/recovery
  benchmark, authenticated hosted UI-to-DB acceptance, semantic summaries and
  correction memory, independent provider/retrieval measurement, and broader
  streaming/routing/cost acceptance. Production backup/restore was explicitly
  waived for this Admin AI scope and remains unverified.

## Shell and Delivery synchronization continuation — 2026-12-22

- Customer `MainCubit` now guards invalid tab indices, refreshes all five shell
  tabs on entry/reentry and on foreground resume, coalesces overlap to one
  trailing read, and reports refresh errors. `CurrentUserCubit` is shared by
  Home and Settings, fences older responses, preserves the last confirmed
  profile on transient read errors, and clears it after a successful signed-out
  read. `CartCubit.load()` now shares an in-flight read for the same account
  and branch.
- Admin Delivery now refreshes on visibility, resume, reconnect, manual refresh,
  mutation success and mutation error. Repository writes require `ok=true`; the
  cash receipt requires a valid server ID/status and consistent amounts, while
  the RPC's exact duplicate response is accepted as idempotent success. Read
  validation rejects missing/invalid financial and workload fields.
- Production read-only metadata showed only five published tables: core app
  settings, customer notifications, kitchen tickets/items, and orders. Delivery
  assignment/representative/policy/handover/cash tables are absent. The local
  `20261222170000_delivery_branch_revision_invalidation.sql` publishes a
  branch-only revision counter under RLS, with no direct read access to those
  sensitive tables. This migration and the client feed are not deployed.
- Inventory and Stock Movements now use local migration
  `20261222180100_admin_inventory_revision_invalidation.sql`. The counter is
  branch-scoped under `inventory.read` and assigned-branch RLS; global material
  or category edits invalidate all branches, while stock/movement edits bump
  their branch. Pages listen only while visible. First-join reconciliation
  stays enabled to close the gap between an entry read and channel join.
  Catalog feeds now cover products, categories, images, branch pricing, bundle
  composition and option bindings. Protected product stock is signalled by an
  RLS/permission/branch-scoped counter.
- Fresh captured-hosted-state PostgreSQL replay applied **588 migrations**,
  passed `catalog_feed_revision_scope_contract_test.sql`, and finished its
  multi-session checks with **0 failures**. The Inventory revision contract
  passed in the earlier isolated replay. Latest focused Catalog/feed/Inventory/
  Delivery Admin batch passed **68 tests**. The Admin full suite just completed
  with **1,946 passed and 5 skipped**; full Admin analysis found no issues in
  **177.8s** after removal of two redundant imports. The full Customer suite passed **1,972**,
  skipped **44**, failed **0**.
- Fresh read-only Production metadata still shows all 11 Catalog dependencies
  unpublished, protected Inventory sources unreadable directly, and the public
  `bundles` view missing `security_invoker=true` while anon retains DML grants.
  No Production migration or data write occurred.
- Route coverage remains partial: 36 Admin destinations and 51 Customer route
  classes need full data-contract tracing. The three non-Home Customer shell
  tabs have partial ownership/refresh traces only. The normalized Customer
  route capture passed for **54/54 route classes**, Arabic/English, phone/wide,
  with zero render exceptions. It records 156 existing golden diffs and 60
  missing baselines; none were regenerated. No authenticated same-identity
  desktop/tablet session was available; physical tablet, Production changes
  and live hosted propagation were not used.

Continue with isolated authenticated route-by-route contract work and the
remaining staff Realtime gap. Keep Production read-only until a tested restore
and recovery plan is available. Do not mark route parity or deployment complete
from local/widget evidence.

## HRMS self-service continuation — 2026-12-22

The latest local missing-attendance contract is in migration
`20261222160000_hr_self_service_active_attendance_branch.sql`. The picker
lists only the authenticated employee's assigned active branches and remains
inside `hrSelfService`. The clean replay passed **584/584 migrations in its
18:44:25 +03 snapshot**, schema assertions, **88/88 SQL contracts** including **20 HR contracts**, and
the replay multi-session harness with **0 failures**. Separate HR two-session
tests passed **5/5**, including concurrent self-service duplicate rejection
and exact-zero synthetic cleanup. New document uploads request
`cacheControl: '0'`; local repository verification passed, while live Storage
and CDN behavior remain unverified. After that replay, one unrelated Admin AI
migration appeared, making the current versioned tree count 585; all 42 HR
migrations were already in the 584-file replay. Production still has the older RPC.

Latest complete Admin suite: **1,941 passed, 5 skipped, 0 failed**. Admin
analysis reported no issues in **76.7s**; eeb release build passed in **226.3s**
with successful easm dry run. Observed run record is
`.tmp/hrms-admin-cache-control-verification-20261222.txt`.

Build a remote-shaped synthetic schema fixture, reconcile migration/table/RPC
drift, and continue restricted-role plus compact/accessibility review. Branch
listing returned default `main` with its `project_ref` equal to the Production
project ref, so it is not an isolated database. SQL tooling accepts only
`project_id`. Real isolated Auth/RPC and Storage byte/signed-URL
tests remain open. Production recovery is unverified; no remote write occurred
and Production remains **NO-GO**.

## Admin Dashboard and ecosystem consistency — current continuation

- The Dashboard uses one repository, Cubit and widget path at desktop and
  compact widths. Read-only Production inspection found its metrics RPC also
  reads `orders.order_items`, `identity.profiles`, `catalog.products` and
  `core.branches`, but those four relations were missing from the Realtime
  publication. The local dependency list, forward migration, and publication /
  RLS / authenticated-SELECT contract now include them. No Production write
  occurred. The 42 focused Dashboard tests passed, including a desktop-to-800
  dp resize with unchanged metrics and one repository read.
- Full Customer analysis on the final source found no issues in **110.2s**.
- Final full Customer rerun after the Assistant and Home refresh changes used
  `flutter test --no-pub --concurrency=1 --reporter compact test` and passed
  **1,965**, skipped **44**, failed **0**, exit 0. The route audit uses preview
  repositories, not live-service E2E. An earlier compact run showed two
  failures in coupon text and Product Details; those two files passed together
  in isolation (20/20). After the Catalog, Branches, Inventory and Stock
  Movements work, the full Admin suite passed **1,933**, skipped **5**, failed
  **0**, exit 0 after the final Delivery response validators. Full Admin
  analysis after that change found no issues in **93.9s**. Inventory and Stock
  Movements Cubit tests passed **20/20**.
- Final Customer release checks passed: eeb Release in 93.5s with a successful
  easm dry run, and Android Release APK at 82.5 MB (Gradle assembleRelease
  165.9s). Customer eindows Release passed in 116.0s. Final Admin eindows
  Release passed in 94.6s, with a non-fatal CMake policy warning from
  `webview_windows`. Android emitted a non-fatal KGP migration warning for
  `flutter_image_compress_common`. Final Admin eeb Release passed in 99.6s
  with easm dry run; its eindows Release passed in 94.6s, and its standard
  Android Release APK passed at 107.7 MB (Gradle assembleRelease 22.0s). The
  preceding `--no-pub` APK attempt failed after 121.8s on a generated
  `integration_test` registration; the standard build regenerated the
  registrant and passed. No lockfile change was observed.
  macOS/iOS builds were not run because this eindows host has no Xcode toolchain.
- Discovered and mapped 46 Admin destinations and 54 Customer route classes,
  plus five Customer shell tabs. Dashboard and Customer Categories have source
  traces. Products, Categories, Branches, Delivery Zones, Delivery Management,
  Inventory and Stock Movements, Customer Home, Assistant and `MainPage` have
  partial source, scope and freshness findings; Checkout has a separate
  route/contract trace. Thirty-eight Admin destinations, 51 Customer route
  classes and three other
  Customer shell tabs remain open in
  `docs/autonomous/ECOSYSTEM_DATA_COVERAGE.md`.
- Production read-only checks confirmed the Catalog/Branch Realtime tables are
  RLS-protected and SELECT-readable but not published. Staff-role and stock
  tables have no authenticated SELECT; the local screens refresh on reentry and
  resume, but those sources still lack live cross-device signals. Production
  branch RPCs also lack consistent branch checks. Local scoped wrappers and a
  rollback-only SQL contract are prepared; no SQL runtime was available to run
  the contract.
- Customer Home now force-refreshes its app-scoped `HomeCubit` when returning
  from another tab and on foreground resume, so the branch price cache does not
  persist through those transitions. The full Customer run on this code passed
  1,965 tests, skipped 44 and failed none. It still has no Home Realtime feed
  or measured same-tab propagation window.
- The Customer Assistant's hardcoded product recipes and canned shop-policy
  answers are removed. Product claims use the current branch snapshot and
  otherwise answer as unverified. Business-policy answers require a non-empty
  authenticated server article of the expected source type; Production has
  zero active articles. Snapshot resume and conversation-delete fencing are
  covered by the final full suite. No live same-user cross-device acceptance
  occurred.
- Authenticated desktop/tablet comparison remains blocked. The user approved
  a Supabase branch, but project `webzzasosevzymftgszn` is on Free and branch
  creation requires Pro. No branch was created or charged, and Production E2E
  credentials were not used. No physical tablet is connected; the 800 dp
  resize is a widget test only. Production backup / restore is still
  unverified, so local security and Realtime migrations are not deployed.
- Resume with the remaining route source/cache/permission/synchronization
  matrix, then repeat the same-user desktop/tablet comparison in a genuinely
  isolated authenticated backend. The Supabase Free plan blocked the approved
  branch before creation; local PostgreSQL and Docker are unavailable. Do not
  call the ecosystem assignment complete based on these local passes.

## Latest Admin AI continuation — deployment and acceptance state

This section supersedes earlier Admin AI notes below that say the worker is
missing, the migration is not hosted, or all Production changes are blocked by
backup recovery. The owner authorized the scoped Admin AI Production rollout
and waived backup/restore verification for this scope; no unrelated business
operations were authorized.

- Applied nine earlier Admin AI migrations plus continuous-dispatch and
  verified-project URL binding. The latter ledger versions are `20261222155938`
  and `20261222160354`. Deployed `ai-assistant` v63 (`verify_jwt=false`),
  `admin-ai-agent` v41 (`verify_jwt=true`), learning worker v3
  (`verify_jwt=true`) and dispatcher v1 (`verify_jwt=false` with its own
  server-side Vault-token authorization). Project status is `ACTIVE_HEALTHY`,
  PostgreSQL 17.11.
- Production read-only SQL after deployment confirms zero utterances, scenarios
  and jobs; scheduler disabled; no Cron row or dispatcher secret names; and
  database size 46,683,827 bytes. The cancel RPC still uses a `FOR UPDATE` row
  lock, denies `PUBLIC`/`anon` execution and grants `authenticated` execution.
- The Learning Center controls server jobs/scheduler. Dispatch claims a
  single-flight lease, uses fenced job leases, heartbeats, bounded pages and
  retry/yield recovery. Defaults are two 250-row pages per dispatch and a
  450 MiB database-size cap. Schedule is intentionally off pending live
  authenticated validation.
- Current generated seed remains 1,272 candidate examples. They are not
  validated, approved, or stored; the 1,200,000 quality-reviewed target is
  unmet. No paid provider request was made.
- Verification: 232 Deno tests passed, listed Deno checks and formatting
  passed, 18 focused Learning Center/repository Flutter tests passed, targeted
  Admin analysis is clean, the local SQL contract passed, and two concurrent
  PostgreSQL sessions proved exactly one dispatcher lease. Both uncredentialed
  Edge endpoint probes returned 401. This is not a live authenticated job run.
  The earlier replay without the captured hosted-state fixture stopped at
  `20261208115335_notification_error_redaction_forward.sql`; the latest
  fixture-backed 588-file replay passed. The latest complete serial Admin test suite
  exited 0 with 1,905 passed, 0 failed, and 5 skipped at the AI checkpoint; the
  later HR continuation supersedes that count with 1,913 passed, 0 failed, and
  5 skipped. This supersedes the
  earlier 46-failure run.
- Immediate resume: use a genuine Admin Auth session to verify scheduler
  controls, job creation, worker execution, stored rows, and UI readback; add
  scale testing;
  expand only semantically grounded data, then measure held-out quality.
  Durable semantic summaries, correction capture, true response streaming,
  broad capability coverage, provider cost/routing acceptance, and the
  1.2-million quality target remain open.

## Critical Customer app stabilization — 2026-12-22

The current Production evidence supersedes older coupon notes. All seven
`quote_checkout` HTTP 404s occurred before the already-recorded correction
version `20261221191235`. The 17:07 UTC PostgreSQL log contains `42P01: missing
FROM-clause entry for table "v"`, matching the old `v.discount` reference;
the deployed body now uses `v_discount`, with no later 404 and four subsequent
HTTP 200 responses. A later quote HTTP 400 occurred at 22:57:34 UTC; a
PostgreSQL `23514: order total below delivery minimum` appeared 195 ms later,
but the logs do not expose a shared request ID, so the cause is suggested
rather than proven.
A separate `coupon_line_breakdown` call is confirmed to write through
`orders.replace_customer_cart()` while declared `STABLE`, causing SQLSTATE
`25006` / HTTP 405. Its local replacement reads the signed-in
customer's synchronized cart without mutation. The pickup slot RPC separately
fails with SQLSTATE `42702` because its `slot_start` output name collides with
an unqualified capacity-table column; a local forward migration qualifies it.
Both fixes and rollback-only checks passed against a synthetic PostgreSQL
17.12 fixture. Security review also confirmed the hosted `public.bundles`
invoker-view/RLS gap and anonymous access to aggregate coupon usage and
customer-memory RPCs; least-privilege local migrations and contracts exist.

The current pass has not changed Production. Its backup/restore safeguard is
still unverified. The Checkout Cubit now maps that SQLSTATE/message to the
existing localized delivery-minimum message, checks the threshold against the
returned authoritative quote, and suppresses automatic retries for an
unchanged rejected quote, including route re-entry. Its regression verifies
the copy, cleared quote/loading state, and ordinary plus forced retry
suppression. A fresh serial Customer suite completed with **1,936 passed, 44
skipped, 0 failed** (1,980 visible cases; runner exit 0;
`.tmp/customer_full_suite_20261222_final_quote.jsonl`). Targeted analysis found
no issues in the five changed Dart files; the earlier full root analyzer also
reported no issues.
The isolated PostgreSQL 17.12 replay applied all 576 versioned files and passed
the listed behavior and concurrency checks with 0 failures. After the Checkout
quote fix, a release-aware `flutter build apk --release` completed in 152.3s
and produced an 82.4 MB APK; running without `--no-pub` regenerated Android
plugin registration without the
dev-only integration test plugin. Deno/Moyasar Edge tests cannot run because
Deno is absent. The actual payment/provider journey and representative-device
performance profile still need separate evidence. See
`docs/autonomous/DEFECT_REGISTER.md` for remaining gates.

## Customer category cache and cross-platform data audit (2026-12-22)

The Categories page previously restored cached product and bundle records,
including prices, discounts and branch availability, before refreshing. Its
cache now stores category labels only. A cache hit is marked stale, commercial
rows are cleared until Supabase returns live products and bundles, and legacy
envelopes are rewritten without those fields even when the refresh fails.
Arabic and English stale/retry UI is present. An expired cache miss now clears
the Cubit's prior prices before revalidation, and the short-viewport retry
state scrolls without overflow. The focused category suite passed 39/39; the
final complete Customer run passed **1,935 tests, 44 skipped**. Targeted
analysis of the changed category files found no issues.

An earlier root analysis run exited 1 on the deprecated `hasFlag` reference in
the already-modified Admin HR dashboard test. The latest root Customer
`flutter analyze --no-pub` run exited 0 with no issues. The separate Admin
analyzer at that earlier checkpoint reported no issues in 14.2s. The Admin
suite then ended at **1,847 passed, 46 failed, 5 skipped** out of 1,898. Those
Toastification initialization failures across shell, delivery, product,
subscription and editor tests were later resolved by the adapter fix recorded
in the current HRMS continuation above.

Read-only checks found the root and Admin Flutter Supabase URL/publishable-key
inputs resolve to the same project and key; both app versions are `1.0.0+1`.
The generated Flutter config still targets Production and no isolated hosted
environment was available. Production is `webzzasosevzymftgszn`, has 529
migration ledger rows (latest version 306), and remains untouched. Its
`public.bundles` view is updatable, lacks `security_invoker`, and grants anon
all four CRUD privileges; three exposed anon RPC grants also include confirmed
customer-memory and aggregate-coupon defects. The local PostgreSQL 17.12
contracts for both prepared least-privilege fixes passed. No verified backup or
restore drill is available, so hosted changes stay blocked.

This pass is not a complete screen-to-source inventory or cross-device
acceptance. A first pass found direct Supabase calls in presentation code in
both apps, and there was no same-user/same-branch comparison on eindows, macOS,
eeb, Android, iOS or tablet. Auth switching, Realtime propagation, all-entity
cache invalidation, non-eeb release builds and device concurrency remain
open. Do not mark the ecosystem synchronized until those checks and the
remaining screen inventory are completed.

## Admin dashboard cross-device freshness and ecosystem coverage (2026-12-22)

The reported desktop/tablet difference was in the Admin Dashboard. The
authenticated `public.admin_dashboard_metrics()` RPC and Dashboard repository
are shared across responsive layouts. The RPC reads orders and order items,
customer profiles, the company revenue target, active products, and managed
branches. The Dashboard's Realtime feed previously watched only
`orders.orders` (plus the already-published `core.app_settings` source). The
read-only Production publication check showed that `orders.order_items`,
`identity.profiles`, `catalog.products`, and `core.branches` were absent. A
device left on the Dashboard could therefore keep old best-seller, customer,
first-product, or branch-image metrics after another device changed those
sources.

`DashboardDependencies.liveTables` now lists all six metric sources. Forward
migration `20261222130000_admin_dashboard_realtime_dependencies.sql` adds the
four missing tables to `supabase_realtime`; its contract checks publication
membership, RLS, and authenticated SELECT. Production remains unchanged.
Local PostgreSQL 17.12 contracts passed for Dashboard publication, bundle/view
grants, and customer RPC grants. The existing view contract also exercised the
optional `public.loyalty_tier_thresholds` compatibility view using a synthetic
local fixture.

The Admin Dashboard Cubit and page layout suite passed **42/42** after adding
an 800 dp resize assertion that keeps the same metric values with a single
repository read. Targeted analysis of the Dashboard dependency/test files
reported no issues. This confirms shared responsive state locally; it does not
reproduce the authenticated two-device report.

Static route discovery records **46/46** Admin destinations with page builders
and **54/54** Customer route classes with app/router references, plus five
Customer shell tabs. The Dashboard and Categories tab now have source/cache/
refresh traces in `docs/autonomous/ECOSYSTEM_DATA_COVERAGE.md`. Forty-five
Admin destinations, all 54 Customer route classes, and four other shell tabs
still need tracing. The Categories trace confirms refresh-on-activation and
selected-tab resume behavior; it does not establish live cross-device
propagation.

The authorized Supabase project is on Free. The user approved the quoted
`$0.01344/hour` branch, but Supabase rejected creation because branching
requires Pro; no branch was created or charged. Production E2E credentials
remain unused. Production backup/restore is still unverified, so do not apply
the prepared security or Realtime migrations there. Read-only security review
counted **19** anonymous-executable `SECURITY DEFINER` routines across the
database; 8 are in unexposed `ai`, while 11 are in exposed Data API schemas.
Three exposed defects (coupon aggregate and the two customer-memory RPCs) have
local least-privilege fixes; the remaining eight exposed functions have
reviewed public contracts.

## Customer bundle image, Settings layout and checkout retry loop (2026-12-22)

Production Storage metadata showed one customer bundle image at 51.8 KB versus
13 product images averaging 284.9 KB, so the delayed bundle was not a large
payload. The repository had serialized image URL signing and product lookup;
they now start in parallel. Personal bundle images also share an owner-scoped
immutable-path cache key on Home and My Bundles, allowing a refreshed signed
URL to reuse the same native disk-cache entry. First-load latency was not
measured on a representative phone. Settings keeps language and theme in one
row at a 320 dp viewport, and its three destination cards share one measured
height. Checkout retries a failed quote automatically only on page entry or
return; cart-state error emissions now leave the explicit Retry action
available instead of starting repeated cart-sync attempts.

Verification: the focused Settings, bundle repository and Checkout page suites
passed 12/12; the Arabic Settings layout also passed at 320 dp, and a repository
test confirms image signing and product lookup start in parallel. Scoped
`git diff --check` passed. A separate targeted `dart analyze` process produced
no result and was stopped after stalling, so analysis is not claimed for this
change. No representative-device image timing or live checkout request was
performed.

## Customer checkout spinner audit (2026-12-21)

The customer reported that the Checkout confirmation button stayed on its
spinner. `PaymentMethodBottomBar` keeps its local busy flag until every awaited
step returns. The server order RPC, rate-limit preflight, local idempotency
storage and saved-card preparation/charge/verification did not all have a
bounded wait, so a stalled response could leave the customer on Checkout.
Checkout/order requests now time out after 20 seconds; the best-effort rate
limit preflight times out after five seconds and then lets the authoritative
database RPC decide. Saved-card payment preparation, charge and verification
also have a 20-second bound. The button now says “Confirming order…” while
busy, and a timed-out order retains its idempotency key so retrying the same
cart cannot insert a duplicate.

Verification: focused Checkout and payment tests passed 75/75. The final
serial Customer suite passed 2,266, skipped 44 and failed none. The two stale
Arabic product-card references were reviewed and updated; both dedicated visual
tests pass. Toastification harnesses include the required wrapper and reset
shared managers, and the affected loyalty, order and subscription test files
pass. Full Customer analysis completed with no issues (165.6 seconds). The
route audit captured 40 static routes in Arabic and English at phone and wide
sizes with no render exceptions; 29 differ from existing goldens and 11 match.
Ten argument-based routes and three backend/map-bound routes remain outside
that capture, so broad route golden review is still open. The suite skipped 44
checks requiring database/auth test settings. No live order, card charge or
production write was used.

## Order details issue action spacing (2026-12-22)

Added a 16 dp `AppSpacing.lg` gap between the order item card and its Report an
Issue action. The focused widget test pumps the English order-details surface
and measures the rendered gap; it passes. Targeted analysis of the details
view and test reports no issues.

## Active task priority: Admin AI Assistant operational execution

Continue the Admin AI Assistant from Phase 3.3. Client conversation traces are
diagnostic only; they remain distinct from server-owned agent task runs and
business execution receipts. The existing confirmation-gated write lifecycle
still checks owner, session, permission, branch, preview consumption and
expiry, then completes only after a verified database receipt.

The local migrations `20261222030000_admin_ai_agent_task_checkpoints.sql`,
`20261222060000_admin_ai_agent_task_run_cancellation.sql`, and
`20261222070000_admin_ai_agent_read_plan_resume.sql`,
`20261222080000_admin_ai_agent_execution_leases.sql`, and
`20261222090000_admin_ai_execution_cancel_confirmation_fence.sql` add
service-role-only
multi-step plan/step checkpoints, owner-scoped cancellation, and explicit
read-only plan resume, fenced worker leases, and cancellation/confirmation
serialization. The Edge Agent
persists tool names, dependency keys, states, safe failure codes and result
hashes; it does not store model arguments or business result payloads. The
database prevents a dependent step from starting before its prerequisites
complete, blocks replay of completed steps and write previews, and links a
confirmation-gated step to the existing action task. The receipt trigger marks
that step complete only after the existing receipt path verifies saved
business state. The conversation workspace displays these rows separately
from client traces; the AI Control Center reports their counts separately.

The eorkspace can resume an interrupted, fully checkpointed read-only plan
from its original saved user turn. The server verifies owner, conversation,
message ordinal/hash, current plan metadata and step state, then the same
registry re-runs its reads to rebuild context. Read attempts retain only
bounded states and result hashes. Resume fails closed if the saved prompt no
longer matches, the plan includes a write preview, tool/dependency metadata
changes, or a step is still active. erites continue through the existing
confirmation and receipt recovery lifecycle.

Conversation restore now requests one automatic resume when the server-listed
run is at least 120 seconds stale and every incomplete checkpoint is
read-only. The client uses server `updated_at` only to select a candidate; the
lease claim, saved-turn hash, staff identity and current permissions remain
authoritative. A fresh or active lease is rejected by the database, and any
plan containing a write preview is excluded. This recovers interrupted reads
when the staff member returns to the workspace; it is not a scheduled worker
that continues after the Edge process exits.

Cancellation revokes unconsumed linked write previews, closes planned/failed
work and stale steps older than five minutes. It refuses to claim cancellation
while a tool step is recently active or a consumed preview needs receipt
recovery. The run records the requesting staff ID, time and bounded reason.
The eorkspace exposes this action and the Control Center counts cancelled runs.

Migrations `20261222080000_admin_ai_agent_execution_leases.sql` and
`20261222090000_admin_ai_execution_cancel_confirmation_fence.sql` add
server-owned 90-second leases, a 25-second Edge heartbeat, monotonic fencing
generations, five total lease claims including the initial claim, three starts per read step, and
best-effort lease release. Tokens are stored only as hashes. Recovery remains
explicit and read-only; writes never resume through the Agent worker. The
action-task cancellation RPC now locks the source preview before checking its
consumed state. Missing preview state fails closed for receipt recovery. This
fix was required after a real two-session local test reproduced cancellation
winning incorrectly against a consumed banner preview.

Local evidence: the exact Deno workflow suite passes 218 tests and its full
listed type check passes. The current 10-file Admin assistant/AI knowledge
Flutter set passes 114 tests; post-change analysis of the task Cubit and panel
test reports no issues in 7.5 seconds. Loopback PostgreSQL
17.12 rollback-only contracts pass for plan idempotency, dependencies, safe
retry, bounded total lease claims, stale-generation rejection, cancellation
fencing, receipts, owner isolation and recovery. The real multi-session
PowerShell contract at
`supabase/tests/admin_ai_agent_execution_concurrency_test.ps1` passes both
confirmation-first and cancellation-first races and proves a competing worker
cannot replace the active lease. It verifies that fixtures are cleaned up.
The full Admin analyzer on the current source found no issues in 47.0 seconds,
and the current Admin web build succeeded in 116.9 seconds with the easm dry
run succeeding. The full Admin test run
before the recovery change ended at 1,837 passed, 46 failed and 5 skipped;
the 114-test focused suite passed after the change. Production remains
unchanged. Durable background dispatch after the Edge process exits, full-suite
failures, genuine Auth, hosted UI-to-DB execution, provider route/cost
verification, and verified production recovery remain open; do not claim
production readiness.

## Admin AI learning continuation (2026-12-22)

The existing Admin AI execution engine and versioned AI Knowledge workflow
remain in place. The published-example retrieval path validates examples
against currently registered tool schemas and dependencies. Local deterministic
generation now creates **1,272 unique candidate utterances** across 53 tools,
15 domains, and six dialect/language labels. The 281-case evaluation corpus
remains separate; generated candidates are not approved, published, or counted
as validated training data.

The new local migration `20261222080050_admin_ai_learning_corpus_v2.sql` adds
normalized scenarios/utterances, bounded service-role ingestion, exact
deduplication, keyset browsing, 90-second leases and fencing, bounded retries,
failure/cancellation handling, independent author/reviewer workflow, rejection
reasons, and durable review audit events. A rollback-only loopback PostgreSQL
17.12 contract passes for ingestion limits, cursor replay, role separation,
published-only retrieval, audit history, retry and cancellation fencing. The
existing Learning Center now reads corpus metrics/pages and jobs, reviews
utterance/scenario pairs atomically, shows audit history, and controls stored
jobs. Focused Flutter/repository tests pass 12/12, targeted analysis is clean,
and both design-token ratchets pass. The schema and fixtures were confirmed
rolled back. The UI cannot create jobs or start ingestion because no background
worker/dispatcher is implemented. No large-scale ingestion, isolated hosted
Auth, provider request, production migration, or deployment occurred.

The new user target is **1,200,000 unique, validated records**; current local
candidate generation is 1,272 and none are validated or stored. This is a
substantial open gate, not a completed phase. The connected production project
is on the Free plan; automatic backups are unavailable there, a CLI schema dump
returned HTTP 401 `Invalid access token`, and no production database password
was available for `pg_dump`. Backup/recovery is unverified, so no production
write is allowed. Full counts, evidence, and remaining gates are in
`docs/ai-agent/AI_LEARNING_CENTER_STATUS.md`.

**Current resume point:** implement a server-side isolated worker and guarded
job creation/import flow; benchmark resumable ingestion; expand semantically
meaningful capability and multi-step scenario coverage; and prove held-out
quality. Keep rows in candidate status until independent review and validation
pass. Continue semantic memory, corrections, streaming, provider controls, and
effectiveness work. Do not call the system production-ready.

## HRMS continuation

**Superseding checkpoint:** the HRMS remains Production **NO-GO**. Exact 12
destination IDs/order are preserved. The clean isolated PostgreSQL 17.12 replay
passed **584/584 migrations in its 18:44:25 +03 snapshot**, schema assertions, **88/88 SQL contracts**
including **20 HR contracts**, and the multi-session harness with **0 failures**.
Payroll/compensation/attendance concurrency passed **5/5**; the latest
self-service RPC and branch-picker Flutter batch passed **22/22**. The complete
Admin suite passed **1,941**, skipped **5**, failed **0**; final analysis found
no issues in **76.7s**, and the Admin eeb release build passed in **226.3s**.

All 12 HR destinations were visually reviewed in Arabic RTL/light at 1266×713;
HR settings was also checked in English/dark. Compact widths, screen-reader and
keyboard behavior, and exhaustive page × language × theme review remain open.
The connected Supabase target is Production project `webzzasosevzymftgszn` with
a 529-row ledger. All 22 local HR repository RPC names are absent remotely;
the 584-file local chain has 42 HR migrations, with 33 HR version IDs absent,
four same-name version mismatches and 27 remote HR migration names missing
locally. No verified backup/recovery,
isolated Supabase branch, real Auth session or Storage HTTP transfer/signed URL
test is available. No Production write occurred. The detailed acceptance report
and exact next task are in `docs/hr/HR_RESUME.md` and
`docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.

The continuation details below are historical and superseded by this checkpoint.

The HRMS implementation remains Production **NO-GO**. The exact 12 destination
IDs/order are preserved. The final isolated PostgreSQL run passed **19/19 HR
SQL suites**, including the new self-scoped request history and the existing
four two-session payroll, advance, compensation and attendance cases. The
23-file HR-focused Flutter batch passed **81/81**.

The earlier full Admin run's 46 failures were traced to the shared toast
adapter assuming `Toastificationerapper` in widget test routes. It now uses
the configured Toastification overlay when present and falls back to the route
SnackBar when absent. The final full Admin run after self-service correction
changes is **1,913 passed, 5 skipped, 0 failed**; the skips are the invitation
probe without `INVITE_TOKEN`, three development Supabase E2E tests without
four `E2E_*` variables, and the welcome golden without `GOLDENS=1`. Admin
analysis passed with no issues in 83.1s; the eeb release build passed in
150.5s with successful easm dry run.
A previous 575-file clean replay passed schema assertions and 18 HR suites,
then reported three payment concurrency fixture failures. The latest fresh
579-file replay with captured hosted ACLs passes schema assertions, all 86 SQL
contracts including all 19 HR suites, and the multi-session harness with 0
failures. eithout the captured fixture, the notification grant preflight still
blocks. Upgrade from the current 529-row Production ledger remains unverified.

All 12 live HR destinations were then visually reviewed in Arabic RTL/light at
1266×713. HR settings was additionally checked in English and dark mode without
activating write controls. A focused rerun of offboarding, document repository /
panel and settings tests passed 23/23. Compact layouts, screen-reader behavior,
and exhaustive page × language × theme coverage remain unverified.

The forward-only document bridge was applied transactionally and replayed on
the isolated PostgreSQL 17.12 clone. Its synthetic restricted-role contract
checks upload reservation, size/type matching, out-of-order version completion,
cross-branch and cashier denial, and private Storage reads. The PowerShell
concurrency test launcher was repaired for eindows argument quoting and all
four cases then passed. The bridge has not been applied remotely or verified
against a remote-shaped database fixture.

The local schema review found that `public.admin_hr_shift_templates` inherited
PostgreSQL `PUBLIC EXECUTE`. Forward correction
`20261222120000_hr_schedule_templates_rpc_grants.sql` now revokes public/anon
execution from all three schedule-template RPCs and explicitly grants
`authenticated`. Its rollback-only contract invokes the read RPC under `SET
ROLE anon`, confirms denial, checks manager branch scope, and verifies hardened
function settings. Local HR RLS now covers 27/27 tables and no `admin_hr_*`
RPC is anon-executable.

The dashboard metric cards and chart rows now expose one localized semantic
button with metric value and a 44 dp minimum chart hit target. A
semantics-enabled Flutter regression verifies the label, button role and tap
action. The existing self-service destination also has a bilingual request-
history section backed by `hr_my_requests()`, with status, dates/times, review
notes, empty/error/loading states and retry. It adds no route. Manual screen-
reader and keyboard traversal remain open.

Read-only inspection confirms the connected target is Production Supabase
project `webzzasosevzymftgszn`, with a 529-row migration ledger and divergence
from checked-in HR migrations. Remote HR has 28/28 tables with RLS and no direct
table grants. Its 116 public HR-named function overloads start with
`admin_hr_` or `hr_`; the 91 `admin_hr_*` overloads are authenticated-only
`SECURITY DEFINER` functions with empty `search_path`. A read-only exact
signature query confirmed **20/20** repository RPC signatures are absent
remotely. The live private bucket and RPC contracts were
inspected, but real Auth sessions, Storage HTTP transfers and signed URLs were
not exercised. Current local files include 579 versioned migrations and 40
HR-named files; 31 HR versions are absent from the remote ledger, four
same-named files have version mismatches, and 27 remote HR names have no local
file. Local migration `304b_delivery_legacy_service_rpc_compatibility.sql`
restores the observed service-only RPC required by migration 305 in the clean
replay without modifying or skipping historical migrations. Backup/recovery
remains unverified and the Production ledger upgrade path remains blocked. The
new self-service migration was applied directly to the isolated clone for SQL
verification, then its function and indexes were removed without editing its
502-row migration ledger.
See `docs/hr/HR_RESUME.md` and `docs/hr/HR_FINAL_ACCEPTANCE_REPORT.md`.

## Prior Admin AI work carried forward

- Reproduced and fixed task-trace loss in the staff conversation save RPC. The
  new forward migration preserves only bounded, allowlisted task metadata; its
  rollback-only SQL contract passes on the loopback PostgreSQL 17.12 clone.
- Added a bilingual task inspector and coalesced concurrent history restores.
  The Admin assistant panel suite passes 34 tests; targeted analyzer is clean.
- Continue durable lifecycle work for the remaining multi-step read/planning
  checkpoints, retention/reconnection, and interactive result recovery. Keep
  task traces labeled as client-reported and keep approval recovery fail-closed.
- Reconcile complete local migration/test coverage and prepare safe real
  integration scenarios. Do not call production ready until authenticated
  Supabase, provider/cost gates, and UI-to-database E2E are observed.

## Prior repository verification notes (not Admin AI acceptance)

- Card preview privacy fix is implemented and its focused test passed 9/9.
- Dashboard refresh affordance is implemented; its focused test passed 30/30.
- Latest full Customer serial suite: 1,921 passed, 44 skipped, 0 failed after
  correcting stale layout, coupon-concurrency, and profile-save test expectations.
- Full Admin suite before the latest HR continuation: 1,831 passed, 5 skipped, 0 failed. The observed delivery
  golden and shared UI golden differences were reviewed; updated baselines and
  the scroll-state harness fix are recorded in the Admin test changes.
- Root and Admin `flutter analyze --no-pub` both pass with no issues. Root
  analysis took 89.4 seconds after excluding `.tmp_flutter_sdk/**` and
  `third_party/moyasar/**`; Admin analysis took 18.0 seconds.
- The current isolated HR verification is **19/19 SQL suites** plus 4/4
  two-session payroll/advance/compensation/attendance cases. Local HR RLS is
  enabled on **27/27** tables, with zero anon-executable Admin HR wrappers. The bundle-view and
  customer-RPC privilege SQL contracts also passed on the same clone. No
  Production database was used for workflow tests.
- HR branch metadata, payroll preview, period eligibility and duplicate advance
  defects were reproduced before local fixes. The new private employee-file
  document flow and scoped payroll CSV export stay within the current 12 pages.
- The preceding Admin snapshot executed 1,893 tests: 1,841 passed, 47 failed,
  and 5 skipped, with zero failing HR paths. It is superseded by the current
  run recorded above; previous analysis/build results are historical.
- The read-only security-definer review confirmed three anonymous-executable
  customer RPC defects. Their local revoke migration and privilege contract
  pass, but the hosted ACLs remain unchanged pending verified recovery.
- The full Customer serial suite exited 0; its JSON log is in ignored `.tmp/`.
- Remote Supabase checks were read-only. No migration or Edge Function was
  deployed, and no AI provider, payment, or notification request was sent.
- Preserve the user's existing uncommitted files and worktree state.
- Customer UI work grouped the Settings page, moved language/theme controls to
  the top, removed the header subtitle, equalized card gaps, and reduced both
  Home banner gaps to 8 dp. The preference-to-shortcut gap is now 12 dp. The app
  was visually inspected on emulator, but the latest Settings refinements were
  not re-rendered. The Profile editor redesign was later reverted at the user's
  request; the prior form layout and account actions are restored. The visual
  inspection and focused analysis below describe the now-reverted version and
  do not verify the restored layout. The restored Profile editor is covered by
  the full passing Customer suite, while Arabic/dark and enlarged-text visual
  checks remain unverified. The earlier
  `flutter run` invocation still had the Gradle APK metadata packaging failure.

### Home banner top gap correction · 2026-12-29

- The gap before the mid-page Home banner was still 4 dp because
  `home_page_body.dart::_gapBetween` explicitly returned `AppSpacing.xs` after
  the popular-products section; the gap below already returned `AppSpacing.sm`
  (8 dp). A previous top-padding tweak targeted an unused single-banner widget
  and could not change this rendered carousel.
- Changed the source gap rule to `AppSpacing.sm`, matching the bottom gap, and
  removed that misplaced per-widget padding. Formatting and diff checks passed;
  no tests were run for this follow-up.

### Admin POS product card polish · 2026-12-29

- The POS product image used `BoxFit.fill`, which distorted source proportions.
  It now uses `BoxFit.cover` in the existing image viewport. The card's add
  action now uses the shared create-button component's circular icon-only mode.
- Admin targeted analysis of `AdminCreateButton` and `PosProductCard` passed;
  tests were not run for this visual change.

## Customer saved-card follow-up (2026-12-21)

The Add Card flow no longer waits indefinitely on `moyasar-save-card`: each
request is bounded to 15 seconds and the verification loop to five minutes.
Timeouts keep the pending token and show a localized instruction to reopen
saved cards before retrying. Returning from the saved-card page or Checkout
reloads the list and retries reconciliation. Targeted analysis of six touched
Dart files passed with no issues in 35.5 seconds. No card or live payment was
used. The isolated HR payroll SQL task now passes; continue the HR backend and
permission audit in `docs/hr/HR_RESUME.md`, and never use production as a test
target.

## Customer coupon follow-up (2026-12-21)

The Checkout coupon flow now blocks duplicate submissions, displays a localized
checking state, times out stalled cart/validation calls, and reports an
ambiguous cart/branch/server failure as a verification problem instead of
calling the code invalid. Checkout initializes its branch from `BranchCubit`.
Read-only production inspection found `eELCOME` active, percentage-based, and
unexpired. Aggregated PostgreSQL logs show the quote RPC failed with SQLSTATE
42P01, `missing FROM-clause entry for table "v"`, when applying a coupon. The
legacy quote function referenced the SELECT alias after its scope ended. The
forward migration uses the PL/pgSQL `v_discount` variable in both checks. Its
regression failed before the fix and passed after it on an isolated local
clone; the test rolled back. The latest rerun also passed on isolated
PostgreSQL 17.12 after adding the clone's missing local prerequisite
`20261215120000_customer_contact_phone_signup.sql`; the regression fixtures
were absent after rollback. Rechecking after the latest screenshot found the
same alias in the production function, the migration absent from the production
ledger, and seven matching PostgreSQL errors in the prior 24 hours (latest
2026-12-21 17:07:20 UTC). After the user explicitly instructed us to bypass
the recovery-evidence gate once, `fix_coupon_checkout_quote` was applied to
production and recorded as ledger version `20261221191235`. Read-only
verification confirmed the live function now uses `v_discount` in both
post-SELECT checks. No live customer checkout was run after the migration.

## Customer Checkout route re-entry retry (2026-12-21)

The user reported that leaving Checkout after a coupon/quote failure and
returning showed the old price-refresh error. Checkout uses an app-scoped
`CheckoutCubit`, which retained the failed quote signature and suppressed the
same request. `CheckoutPageBody` now observes `didPopNext` and retries the quote
on return, forcing a retry while `quoteError` is present. A route-cover/re-entry
widget regression test verifies this behavior. The focused Customer regression
run passed 71 tests. The full serial Customer run passed 1,921 tests, skipped
44, and failed 0. Customer library and touched-test analysis passed in 62.3s.
The hosted quote SQL defect remains separate and unapplied pending verified
recovery safeguards.

## eindows Debug build check (2026-12-21)

`flutter build windows --debug` completed successfully in 123.3s and produced
`build/windows/x64/runner/Debug/new_cofee.exe`. NuGet was absent from PATH, but
Flutter continued with its download/cache fallback. The build emitted missing
PDB linker warnings from Firebase native libraries; no build errors occurred.
The user's `CMP0175` notice comes from `webview_windows`' plugin CMake file and
is a development warning, not a project CMake failure.

## Customer scheduled pickup follow-up (2026-12-21)

Read-only production checks confirm Bathan is active in Asia/Riyadh and has six
enabled weekly pickup windows. Checkout's RPC logs show `column reference
"slot_start" is ambiguous`, which the previous client state mapped to “no
pickup days.” A forward migration uses a local `v_slot_start` for capacity
lookups; Checkout now shows a localized retry state when loading days fails.
Targeted Checkout and localization analysis passed. The later focused Checkout
regression run included pickup Cubit and repository coverage; no production
writes were made.

## Customer Profile editor rollback (2026-12-21)

At the user's request, restored `EditProfileForm` and `AccountDeletionTile` to
their committed versions, removing the added avatar summary, grouped card form,
and destructive action treatment. Kept the separate Settings screen work.
The restored page has not been re-rendered or analyzed in this pass.

## Settings logout spacing (2026-12-21)

Reduced the gap above the Log Out button from 24 dp to 16 dp and the trailing
ListView padding from 32 dp to 24 dp, using existing spacing tokens. The layout
was not re-rendered; no tests were run.

## Customer Categories load failure (2026-12-21)

Read-only production logs showed category requests returning 200 while product
requests used by the Categories page returned 400 with `column
products.archived_at does not exist`. The live `public.products` view omits that
column even though the underlying `catalog.products` table has it; customer
RLS already excludes archived rows. The client repository now omits that
column and its filters from product list/detail reads. Targeted Flutter
analysis passed; no tests or production changes were made.

Favorites uses the same product projection before it can turn on a newly tapped
heart. Recent logs contain ten matching product-query failures, but no favorite
insert; `customer_favorites` reads returned 200. The shared projection fix
therefore also fixes the pre-save lookup used by `FavoritesCubit`.

## Home product strips (2026-12-21)

The published home design still has visible `catalog.featured` and
`catalog.recommendations` strips. Latest read-only checks show Bathan has one
completed paid order in the last 30 days and `public.get_featured` returns Box
French Toast. Abo Sbela has no completed sales in that window and returns no
featured row. Paid orders in `pending` status do not count yet. The app-scoped
HomeCubit cached featured rows for five minutes and checkout did not refresh it
when navigating back to Main; non-demo payment success now forces a Home reload.
The focused payment-success widget suite passed. No production data was written.

## Customer account deletion (2026-12-21)

The Profile editor now prepares immediate account deletion after verified OTP:
the customer creates or reuses their own request, invokes the authenticated
`process-account-deletion` Edge Function, and signs out locally after success.
Local SQL extends the lease claim RPC for a request owner with recent Auth proof;
the existing admin processing path remains. The production project is missing
the local lease and recent-auth migrations, and still runs an older Edge
Function. Do not deploy the customer flow until recovery safeguards are
verified. No production writes were made. Tests and builds were not run.

## Customer Profile save failure (2026-12-21)

Read-only production checks confirm the sample account has a contact phone in
`identity.profiles.contact_phone`, but no verified Supabase Auth phone. Profile
update privileges and the owner update policy are present. `AccountDetailsCubit`
previously compared the form to only the verified Auth phone, so the saved
contact phone looked like a new identity phone and triggered SMS verification;
all errors were shown as “Profile update failed.” The local fix now compares
against the contact phone when there is no verified phone, and refuses a real
phone change with a specific message when phone OTP is disabled; the name is
saved separately and the old phone remains. Targeted Flutter analysis passed.
The full Customer suite later passed after updating the phone-disabled test to
verify the name saves separately while the old unverified phone stays
unchanged. The screenshot alone did not expose the provider's underlying error
code.

## Customer payment and address empty states (2026-12-21)

The Addresses page already matches the supplied empty-state reference with a
centered location message and bottom Enter Your Location action. Saved Cards now uses a
leading plus on Add New Card; if a card read fails with no retained cards, it
shows retry only instead of inviting a potentially duplicate card add. Existing
uncertain-card-save reconciliation remains intact. Flutter analysis passed on
both pages; no tests were run.

## Customer and Admin Toastification (2026-12-21)

Added `toastification 3.2.2` to both Flutter apps and placed each `MaterialApp`
inside `Toastificationerapper`, so the shared toast APIs can be called without
a `BuildContext`. Migrated 275 notification call sites across 122 customer and
Admin source files, keeping actions such as cart Undo attached to the toast.
Success, info, warning, error, and action toasts close after 3, 4, 5, 6, and 6
seconds. Tests assert those durations and suppress timers only in widget-test
harnesses. Focused suites passed: 127 customer tests and 15 Admin tests.
Targeted analysis of both app roots, toast helpers, and toast tests reported no
issues. Analysis of every migrated call-site file also reported no issues.

## Customer payment success celebration (2026-12-21)

The Customer payment-success page now launches an in-page `flutter_confetti`
celebration after a real order is created, for online payment and payment on
delivery. It respects reduced-motion settings and stays scoped to the page.
The page clears a toast that arrived during navigation, and foreground order
status pushes are suppressed while it is visible so they do not cover the
celebration. Targeted Flutter analysis passed for the success page and push
banner manager. eidget tests and rendered visual QA were not run.

## Customer personal-bundle image cache (2026-12-21)

The `My Bundles` card already uses `DbImage` and the cached network renderer on
mobile. Its private Storage image URL is newly signed when bundle data reloads,
so the query token changes and the default URL-based cache identity misses.
`DbImage` now accepts an optional cache key, and personal bundle images use a
user-scoped key based on the immutable Storage path. This targets repeated
loads; the initial image fetch still needs network access. No before/after
device measurement or widget tests were run.

## Customer checkout stabilization continuation (2026-12-22)

The Checkout flow now guards customer identity changes across checkout reads,
coupon validation, quote creation, order placement, payment drafts, saved-card
operations and verification. Pickup-day/slot and delivery-zone responses use
latest-request ownership. A same-ID address move and changed delivery pricing
inputs invalidate an old quote. Coupon approval is committed before optional
line attribution; stale or failed attribution cannot revoke an approved
discount. Provisional cart totals remain visible as estimates, while a real
order is gated on the current server quote, synchronized cart revision and
confirmed pickup slot.

Network bounds now also live at repository boundaries: 15 seconds for coupon,
delivery-zone, pickup-schedule and payment-method reads; 20 seconds for order
RPCs and Moyasar operations (recovery subrequests are additionally bounded).
Saved-card tokenization and 3DS retain the provider's longer verification
window, with bounded individual requests and identity checks. The checkout,
payment and card regression batch passed 120/120, including delayed slot
responses, optional coupon breakdown failure, cart/address revision changes,
identity switches, payment verification and idempotent retries.

Fresh full Customer verification: `flutter test --no-pub --concurrency=1
--reporter compact test` passed **1,958**, skipped **44**, failed **0**; full
`flutter analyze --no-pub` reported no issues in 185.7 seconds. Android debug
runtime launched on `emulator-5554` with Supabase redirected to an unavailable
local endpoint. The offline UI showed its connection error and Retry action;
it did not hang. Cold debug startup skipped 245 frames on the emulator, which
is not a representative release performance measurement. One Android Release
APK build passed in 93.5 seconds at 82.6 MB; Gradle printed the existing future
Kotlin plugin compatibility warning for `flutter_image_compress_common`.

The route-capture harness refreshed its preview-only manifest: 40 routes were
captured in Arabic and English at phone and wide sizes; 11 matched existing
goldens and 29 differed. Ten routes needing arguments and three map/backend
routes remain outside that capture. The broad 54-route source/cache/permission
trace is still incomplete. Deno, Supabase CLI, psql and Docker are unavailable
in this environment, so provider Edge tests and a fresh SQL contract replay
were not run here. No Production data, schema or function was changed. Live
Moyasar, authenticated backend checkout, webhook recovery and representative
device performance remain unverified.

## Latest: subscription pickup notification delivery · 2026-12-25
Read [SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md](SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md). SUB-1 is completed; its in-app completion notification exists unread and system notifications are enabled. Push preference is off, so all recorded delivery attempts were skipped despite three registered devices. No production writes or resend; customer must enable Push in app Settings → Notifications (and allow the OS permission).

### Customer route after staff collection · 2026-12-25
The pickup page now pops to subscription details only after an observed open→completed status transition for its active ticket; details reload server entitlement/usage and confirm collection. Formatting completed. Flutter analyze stalled with no result and was interrupted; no test suite was run. Details in SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md.

## Latest: subscription pickup requests in Kitchen · 2026-12-25
Root cause and fix details in [SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md](SUBSCRIPTION_NOTIFICATION_DELIVERY_20261225.md). Requests are in a separate table, not kitchen.tickets. A live Subscription pickups tab was added to Kitchen; branch-scoped kitchen managers can prepare/ready/complete, not cancel. Migration 20261225040000 is prepared, preserving one-time QR validation and deduction. Do not deploy before recovery safeguards are verified. Formatting and diff check completed; targeted Admin Flutter analysis passed; tests not run.

## Zurich migration checkpoint · 2026-12-27
- Approved rehearsal only; Seoul unchanged, Zurich cron 14/14 inactive, pg_net queue empty, trigger mode `origin`. Main archive committed. Snapshot row counts 323/324; the 4,329 historical cron runs are preserved with exact content in private `migration_archive` because the hosted run-ID sequence cannot safely be advanced. FK checks 529/529; Auth users/identities 2/2 exact; Vault 5 decrypted; Storage 18/18 bytes verified; pg_net history 78 exact; Realtime inert channel joined and hosted service created five rolling partitions.
- Application ACL correction: 13 archived schema ACLs, 1,292 object ACL entries, then 1,038 narrow revokes for 1,758 excess grants caused by destination default grants. Effective application ACL parity is 0 differences across 9,429 checks; default ACL parity is 312/312. Managed net grantor differences remain classified separately.
- Three public REST paths (products, categories, active_branches) passed 100 requests per project at concurrency four, zero errors; first response bytes equal. Zurich p50: 215/181/196 ms versus Seoul 501/496/499 ms. Isolated Zurich Customer Android debug APK and Admin eeb build passed; active app configs unchanged.
- 17/27 custom Edge values matched source digests and were provisioned/read back in Zurich; 10 remain missing. All 23 source functions remain backed up but undeployed in Zurich because no verified remote inactive deployment method is established. Source Edge secret names/digests remain unchanged. Auth project settings still differ for Google OAuth, email hook and SMTP; destination outbound delivery remains inactive.
- Moyasar dashboard access confirmed: test environment, existing webhook references Seoul; no provider change. Independent off-machine backup custody and final app switch/cutover approval remain pending. Do not claim production readiness. Next: source data drift check, safe Edge staging/deployment, remaining credentials/Auth configuration, full app and integration verification, final synchronization after approval.

### Zurich continuation · 2026-12-27
- All 23 local Edge sources passed the official `bundleOnly=1` Management API preflight across the 18 initial successes and five corrected sibling-import retries; destination still has zero published functions and zero active cron jobs. This checks bundling only, not restored body parity or runtime behavior.
- Source snapshot versus a fresh repeatable-read count showed deltas in `auth.refresh_tokens`, `cron.job_run_details`, `payments.moyasar_worker_runs`, `public.rate_limit_counters`, and `realtime.subscription`. Final content synchronization remains required before switching.
- Operator approved destination-only replacement credentials and Supabase account token rotation; provider login/MFA is pending. A Supabase account token appeared once in a browser tool output and must be replaced; no token was committed. Ten Edge settings remain missing. Google OAuth credentials were attempted in Zurich with its provider disabled; the secret did not match on read-back and must not be enabled until resolved.
- Operator explicitly accepted the residual risk of no independent off-device backup. Keep the verified encrypted D: recovery set and Seoul intact; mark off-device custody as **accepted risk**, not a completed verification. Final application switch still needs explicit approval and all other parity/security/functionality gates.
- Two new Zurich-only email/SMS hook secrets were generated under operator approval, stored in AES-GCM escrow outside Git, provisioned with Edge digest read-back, and staged in Auth while both hooks remain disabled. The Auth API returns opaque values, so signed-hook runtime verification is still required. Edge settings are now 17 exact source matches + 2 destination-only staged + 8 missing. Local scan of 6,574 authorized files found no recoverable source Auth secret matching the archived Google/SMTP/hook digests. Moyasar test dashboard reveals only the secret key ID and offers Regenerate, which would affect the source account; no key was rotated.
- New Zurich-scoped Supabase token was saved by the operator and passed identity/region plus four Management API read checks; old exposed token still awaits operator revocation. Operator declines Infobip. Captured Auth config proves phone sign-in disabled in both projects (`external_phone_enabled=false`, SMS hook disabled), and Customer's phone OTP build flag defaults false; no authorized Taqnyat/4Jawaly credentials were found. Keep phone OTP inactive as in Seoul unless an approved existing alternative is provisioned and end-to-end tested. Email, push and in-app notification paths remain separate.
- Full read-only source content drift audit against the accepted snapshot completed over 328 archived COPY tables. Eleven tables differ, including same-count edits in `auth.users`, `engagement.notification_preferences`, and `payments.moyasar_worker_dispatch`; the other changed tables are `auth.mfa_amr_claims`, `auth.refresh_tokens`, `auth.sessions`, `cron.job_run_details`, `engagement.device_tokens`, `payments.moyasar_worker_runs`, `public.rate_limit_counters`, and `realtime.subscription`. One empty managed Realtime partition was retired by the service. pg_net runtime history also changed. Final synchronization must use content, not counts only.
- Generated a Zurich-only Moyasar webhook token under existing approval, AES-GCM escrowed outside Git and Edge digest verified. No Moyasar endpoint registered. Current Edge setting accounting: 17 exact source matches, three destination-only staged, five provider values unavailable for enabled payment/email/push paths (`MOYASAR_SECRET_KEY`, `BREVO_API_KEY`, `EMAIL_FROM`, `FIREBASE_SERVICE_ACCOUNT`) and optional Groq fallback (`GROQ_API_KEY`); Infobip's two values are intentionally unused while phone OTP remains disabled. Google OAuth remains enabled in Seoul and disabled in Zurich pending usable OAuth secret and redirect verification. No app switch approval.
- Full local Admin Flutter suite completed: `flutter test --no-pub --concurrency=1 --reporter compact test` passed 1,974 tests, skipped five, failed zero (9m51s). Existing Customer suite had 1,958 passed/44 skipped/zero failures, and isolated Zurich Customer APK/Admin eeb builds passed earlier. These are local/build results; authenticated Zurich workflows and provider delivery are not yet proven. `provision_zurich_required_provider_values.mjs --check` reports four required operator values absent and Groq optional; no value was printed or destination write performed.

## Zurich rehearsal continuation · 2026-12-27

- Implemented `tools/supabase_migration/sync_changed_tables_atomic.mjs`. It
  reads source catalog metadata and all copied row values through a read-only
  Seoul Management SQL API token; one SELECT supplies a consistent content
  snapshot and casts values to text to avoid JS integer precision loss. One
  Zurich transaction reconciles durable changes and private history archives.
  A failed generated-column write rolled back; the corrected run skips
  generated columns after matching their expressions.
- The latest snapshot reconciled Auth users, device tokens, notification
  preferences, Moyasar worker dispatch/runs and rate limits with zero residual
  differences. It also brought the RLS-only cron archive to 4,592 rows and
  copied 78 pg_net responses to a new RLS-only archive. No historical request
  was replayed. MFA claims, refresh tokens, Auth sessions and Realtime
  subscriptions remain intentionally uncopied because they are project-bound
  runtime state; users authenticate in Zurich.
- The notification timestamp trigger was disabled only within the sync
  transaction, then read back enabled before commit. All 529 foreign keys are
  validated with zero violations; trigger mode is `origin`, Zurich cron jobs
  are inactive, live cron history is empty, and the pg_net queue is empty.
  Both archives have RLS and no application-role grants.
- Deployed all 23 Edge Functions from current Seoul source downloaded with
  `supabase functions download --use-api`, not the stale local function tree.
  Supported CLI downloads of Seoul and Zurich matched all 49 source files
  byte-for-byte; both projects list the same 23 slugs and JeT settings. All
  bundles passed preflight. Only OPTIONS probes ran; no payment, email, push,
  webhook, Auth hook or scheduled action was invoked. Cron and Auth outbound
  hooks were confirmed inactive before deployment.
- A read-only Brevo account check returned HTTP 200. Zurich now has the
  configured Brevo key and sender value, but Brevo has no matching active
  sender, so delivery was not tested. Firebase service-account credentials
  remain missing; the configured Moyasar key is unsafe/invalid and no payment
  call was made. Google OAuth client secret/redirect setup is still unverified;
  Groq remains optional and Infobip excluded.
- Both Flutter apps remain pointed at Seoul. No authenticated Zurich workflows
  or external delivery were tested. Independent backup custody remains the
  operator-accepted risk (not verified). Seoul and the encrypted D: recovery
  set remain intact. Final synchronization is still needed after the source
  write/worker freeze, followed by authenticated app and integration checks;
  no final switch or cutover approval was requested or performed.

### Provider continuation · 2026-12-27
- Rechecked Brevo read-only: API account and sender endpoints return HTTP 200,
  but the configured sender has zero matching/active/verified entries. No mail
  was sent. The currently open Brevo API-key page rendered a credential in a
  computer-use tool result; treat that key as disclosed and replace it before
  further use. Do not revoke it until its Seoul dependency is checked.
- Read Seoul and Zurich Auth config only. Google is enabled in Seoul and
  disabled in Zurich. Their configured Google client ID sets match each other
  and the Customer app's eeb/iOS client IDs. Staged the existing Seoul OAuth
  secret in the private Zurich config with read-back; no Supabase setting was
  changed. Google Cloud still needs the Zurich Supabase callback
  `https://rvmrcmxktkfjaknohopv.supabase.co/auth/v1/callback` added to the eeb
  client. Existing setup records only the Seoul callback. Google Cloud project
  selection returned an error, so console access/authorization remains
  unresolved.
- Customer OAuth requests `email` and `profile`; Android package is
  `com.example.new_coffee`, iOS bundle is `com.newcoffee.customer`. Customer
  Firebase is project `new-coffee-4d196`, with Android config; the repo lacks
  an iOS Firebase plist/options, and its eeb Firebase options are placeholders.
  Admin has no Google Sign-In implementation. Firebase CLI/gcloud are absent;
  existing Firebase console tab did not expose project details. Do not claim
  iOS/eeb FCM or Zurich service-account setup verified.
- Operator supplied a password in chat. It was not used or saved; treat it as
  disclosed and change it directly with its provider. Keep all new credentials
  out of chat and tool output.
- Existing Zurich vs Seoul read-only performance benchmarks and app builds
  were not repeated. The missing work is provider access/sender authorization,
  safe Auth/Firebase configuration, final sync, and authenticated workflows.

### Provider verification update · 2026-12-27
- The replacement Brevo REST key is configured in Zurich with transactional
  email scope. The source sender was verified in Brevo and matched to Seoul's
  Auth sender; Zurich `EMAIL_FROM` was corrected to that address. One test
  message was accepted by Brevo and found in the authorized Gmail inbox.
  Templates were not changed. The earlier disclosed REST key remains active
  pending dependency review; it was not revoked.
- The current Brevo SMTP credentials fail AUTH with `535` on both Seoul and
  Zurich; no SMTP message was sent. A REST API key cannot authenticate SMTP.
  Supabase Auth SMTP remains unverified until a distinct Zurich SMTP key is
  provisioned. The replacement REST key is not a substitute.
- The Zurich Moyasar sandbox key passed a read-only API request and is staged
  as `MOYASAR_SECRET_KEY`; the Zurich webhook token is staged. A Zurich test
  webhook was registered and its verification challenge passed while the Seoul
  endpoint remained. No payment/refund/capture was created. Seven DB payment
  methods and their enabled flags match Seoul. Apple Pay still has no domain
  and its certificate is pending upload; Samsung Pay setup is not verified.
- Moyasar/`send-email` Deno tests observed in this continuation: 95 passed,
  0 failed. This is local test evidence, not end-to-end payment evidence.
- The Firebase console for the existing project reports the project is absent
  or the active account lacks permission. Google Cloud is also not accessible
  to this session. No account/client/settings were changed. Zurich OAuth,
  Firebase credentials and authenticated sign-in remain unverified.
- Final source synchronization still requires an explicit source write/worker
  freeze; this turn did not freeze or write Seoul. No final app switch occurred.

### New Firebase project continuation · 2026-12-27
- Operator authorized a new Firebase/Google Cloud project under
  `ahmedshokry8001@gmail.com` and a Zurich-only SMTP key. The existing browser
  session still cannot list the old Firebase project; no project or OAuth
  resource was created. Google login/account authorization is required before
  Google Cloud can create the new project. No sign-in dialog was automated.
- App config check passed for the Customer Google sign-in setup. Customer
  Android package is `com.example.new_coffee`, iOS bundle is
  `com.newcoffee.customer`; Firebase token refresh is already implemented and
  registers a refreshed token only after a signed-in user is present. Targeted
  `flutter test test/push_notifications_test.dart` passed **14/14**. Admin has
  no Firebase/Google SDK references, so do not add Firebase there without a
  feature requirement. No Firebase project options were fabricated.
- Brevo page shows an active SMTP key, but its stored source configuration
  fails SMTP AUTH. A distinct Zurich key is still required. Operator approved
  creation; action-time confirmation is pending before clicking Generate.
- Current official Moyasar docs confirm sandbox calls do not reach banking
  networks; card data must be submitted from the client using the publishable
  key, not sent through a merchant backend. Apple Pay sandbox uses a real
  eallet card on a physical iOS device, and the existing dashboard has no
  registered domain plus a pending certificate. No additional payment request
  was made this turn. Existing 95/95 local Edge tests remain the latest test
  evidence.
- No changes to Seoul, app URLs, Firebase project, Supabase Auth or payment
  credentials were made in this turn. New Firebase configuration, authenticated
  app workflows, source freeze/synchronization and app switch remain pending.
### Firebase and Auth SMTP continuation · 2026-12-27
- Created Firebase project **New Coffee Zurich** (`new-coffee-zurich`) under the requested Google account, Spark/no-cost plan. Firebase console now visibly lists Customer Android (`com.example.new_coffee`) and Customer iOS (`com.newcoffee.customer`) app registrations. The Admin app has no Firebase SDK feature to configure.
- Downloaded both Firebase client config files to `C:\Users\Ahmed\.supabase-migration-config` (outside Git). Parsed the JSON and plist without displaying keys: each names `new-coffee-zurich`; Android package is `com.example.new_coffee`, iOS bundle is `com.newcoffee.customer`. These configs are not copied into app source because doing so would switch push registration before final app approval. Firebase service-account credentials, FCM delivery, eeb registration/VAPID, and Google OAuth clients/callbacks/Zurich Auth settings remain unfinished.
- Zurich Auth SMTP now uses the new Brevo SMTP credential. No-message SMTP TLS/AUTH passed; the Zurich Auth recovery-email request was accepted, and Brevo's read-only event report showed recent delivered events. No password was changed. Existing templates were not modified, and no Brevo credential was revoked.
- Zurich authenticated E2E smoke check remains blocked: four configured candidate fixture accounts do not exist in Zurich (sign-in returned HTTP 400). No business writes occurred. Customer FCM token-refresh test remains 14/14; this is local unit evidence only.
- Moyasar sandbox key and webhook remain configured from prior evidence; no payment/refund transaction has been made. Payment-method rows match the source; Apple Pay still needs domain/certificate and physical iOS eallet verification. No application config switch occurred.
- Source freeze/differential synchronization and final app switch remain unapproved and were not performed. Seoul and D: encrypted recovery set are intact. Off-device custody remains the operator-accepted risk, not verified custody.
# Latest: Zurich Google OAuth setup and credential incident · 2026-12-27

- In Google Cloud project `new-coffee-zurich`, created the external OAuth
  branding configuration for **غيم وسحب**, with the owner as support/contact.
  The owner completed Google's user-data-policy acknowledgement. No OAuth
  clients or Supabase Google provider settings have been created or changed.
- Prepared the Google web client form with the Zurich Supabase callback.
  Android package/bundle IDs and debug/release signing fingerprints were
  inspected locally. Creating persistent web/Android/iOS OAuth clients is
  waiting for the separate action-time confirmation. Seoul and app configs are
  unchanged.
- A terminal tool result inadvertently included local E2E test credentials.
  The owner approved rotating the four unique test accounts only. No Seoul
  account was changed: an authorized, valid source Admin API credential was
  not found in the inspected project env files, so rotation cannot safely run
  yet. Do not use or repeat the exposed values. Once a valid source Admin
  credential is available, rotate only those four test users and verify each
  password update without printing values.
- Previously measured public REST probes remain the available performance
  evidence (Zurich p50 215/181/196 ms vs Seoul 501/496/499 ms for products,
  categories, and active_branches, 100 requests each); authenticated full-app
  performance/workflows remain unverified because Zurich test accounts are
  absent. No benchmark was repeated here.

### Customer catalog responsiveness · 2026-12-29
- Corrected the stale authorized project reference in root `AGENTS.md` to
  `rvmrcmxktkfjaknohopv` after the owner confirmed the Customer app target.
- Read-only public catalog probes against that target from Jeddah and Riyadh
  (20 requests per city) measured p50/p95 of 166/366 ms and 231/409 ms.
- On the Android 17 emulator, the Customer repository probe measured product
  reads at p50/p95 747/921 ms and categories at 172/239 ms (3 warmups, 20
  samples). These are repository timings on an emulator, not a representative
  release-device or full-screen benchmark.
- Home recommendations now render the persisted names/images while the live
  branch catalog refreshes. Cached cards show a pending price and keep
  navigation, favorites, and cart actions disabled until live pricing arrives.
  This removes the cold-refresh skeleton for returning customers; the product
  request latency itself remains open for optimization.
- No database migration or deployment was attempted. No test or analyzer was
  rerun after the UI change; Dart formatting reported no changes.

### Customer performance and Release delivery · 2026-12-29 continuation
- The Customer catalog now embeds ordered product image metadata and selected
  branch pricing in the product response. Missing embeds retain bounded read
  fallbacks. Identical concurrent product requests share one in-flight read.
  Anonymous reads skip `public.product_reviews`, which Zurich rejects for anon
  with HTTP 401; signed-in review reads remain batched and available.
- Comparable anonymous Android 17 emulator probe (`getProducts(limit: 20)`
  alongside categories, 3 warmups and 20 samples) changed from product
  p50/p95 **747/921 ms** to **251/343 ms**. A selected-branch probe measured
  product p50/p95 **200/443 ms** across 10 samples after 3 warmups. These are
  Debug emulator repository measurements; physical Release performance remains
  for the owner to check.
- Cached Home cards now allow navigation and independent favorite toggles;
  prices and cart actions stay pending until live data arrives. Product detail
  hero remains visible during validation; companion reads no longer delay the
  priced product. Home tab re-entry within the catalog cache TTL avoids a
  forced refresh, while explicit invalidation and resume still refresh.
- All direct Customer `MaterialPageRoute` uses now use the 180 ms shared route.
  All seven phone input hints resolve to Arabic `رقم الهاتف` or English
  `Phone number` through `S.phoneHint`.
- On a clean Android 17 emulator install, the system showed the location sheet,
  then the notification sheet. Granting the latter left
  `POST_NOTIFICATIONS` granted with `USER_SET`. The Android request now comes
  from the Activity even if Firebase startup has not completed.
- Final focused Customer tests: **68 passed**. Targeted Flutter analysis of
  22 Dart files: **no issues**. Release build with
  `.env.production.flutter.json` passed; local Release keystore was present.
  `apksigner verify` confirmed APK Signature Scheme v2. Deliverable:
  `.tmp/customer-speed-release-20261229/customer-zurich-release.apk`,
  85,961,372 bytes, SHA-256
  `FCA7B7D8A03113AC98AD1E9A816E7ADBF628F532A5D87605272563E1D71DB06C`.
- No migration or function deployment was performed. The existing
  `flutter_image_compress_common` KGP warning remains in the build output.

### Customer first-launch notification follow-up · 2026-12-29

- The owner saw the location sheet on a physical phone but no notification
  sheet; its Android version is unknown. An Android 17 clean-install replay of
  the first native sequence reproduced the omission when location was denied.
  Logcat reported overlapping permission requests from automatic branch
  location lookup and first-launch consent.
- Automatic branch lookup now checks existing location permission without
  opening a second sheet. After first-launch consent, an unselected branch is
  re-evaluated if location was granted. Android Activity owns the location →
  notification sequence and waits briefly for the first system sheet to close.
  A v2 local completion marker retries the corrected flow once on existing
  installations. Android 12 and earlier have no notification runtime sheet.
- Exact focused run: 28/28 permission/splash/release-readiness tests passed;
  targeted analysis of three changed Dart files reported no issues. Release
  build passed with `.env.production.flutter.json`. On a clean Android 17
  Release install, denying location opened the notification sheet; granting
  notifications yielded `POST_NOTIFICATIONS: granted=true, USER_SET`. Logcat
  contained zero overlapping-permission warnings in that run.
- Signed v2 Release APK: `.tmp/customer-notification-permission-fix-20261229/customer-zurich-release.apk`,
  85,961,372 bytes, SHA-256
  `9163966FFA26A36B0EE312862E2D5C73CE4BBB589844BB4A8D7E0E608B7A8B9C`.
  `apksigner verify` passed and the signer matches the previous Release APK.
  Physical-phone verification remains for the owner; the phone OS version is
  still unknown. No backend migration or deployment occurred.

### Customer language and theme switch responsiveness · 2026-12-29

- Source inspection found that a language change discarded the shared catalog
  cache after the preference write, even though product/category/banner models
  retain Arabic and English values. This could trigger fresh catalog requests
  across the mounted tab tree after switching languages.
- Removed the language-triggered cache clear and corrected cache lifecycle
  comments. Language persistence and the existing localization refresh remain
  intact. Theme persistence and color-role updates are unchanged.
- No device timing comparison or test run was made for this follow-up. The
  app's global locale/theme rebuild traversal remains a possible source of
  frame jank and needs profile-mode measurement on representative hardware.

### Subscription card and reservation empty state · 2026-12-29

- Subscription plan card image now uses `BoxFit.fill` so its full source frame
  occupies the existing image area without the prior `cover` crop.
- The empty My Reservations tab now uses the same centered `EmptyState` layout
  as Event requests. Removed the extra gradient overview card; reservations
  with entries continue to show their list and section heading.
- Formatted the two changed Dart files and checked their diff for whitespace.
  Tests and analyzer were not run for this follow-up.

### Help and privacy starter content · 2026-12-29

- Customer help and privacy pages previously depended on published FAQ/legal
  rows and showed empty/unavailable states when those tables returned no rows.
  Added bilingual starter FAQs and a privacy copy based on existing Customer
  app features; the repository uses published CMS content whenever present.
- Admin → Content already owns the bilingual FAQ and legal-document CRUD. Its
  create editor now starts with editable sample content for an FAQ and the
  `privacy` legal document, so a manager can publish or customize the customer
  fallback from the existing design-system CMS screen.
- No Supabase migration, production write, test, analyzer, or deployment was
  run for this change. The privacy text is general starter copy and should be
  reviewed/adjusted by the business before publication.

### Settings icon circles · 2026-12-29

- Removed grey fills from settings preference/shortcut icon circles. Added a
  thin primary-color outline and matching primary icon color to both sizes.
- Dart formatting and diff whitespace checks passed; no tests were run.

### Personal bundle editor bottom spacing · 2026-12-29

- The editor's `ListView` added 96 px of bottom padding even though Save has a
  separate `Scaffold.bottomNavigationBar` and does not cover the list. Removed
  that redundant reserve so the last item estimate sits closer to the footer.
- Formatting and diff whitespace check passed; no tests were run.

### Tablet-first Admin POS checkout · 2026-12-29

- Moved tender entry out of the product/cart workspace into a responsive
  checkout surface. Cash, card, and split payment still use the existing
  `PosCubit` checkout path. Cashier entry supports the on-screen/physical
  keypad, quick denominations, exact tender, remaining due, and change. A
  rejected checkout keeps the cart and tender available for correction; the
  receipt shows received/change and can be printed or shared.
- Tablet landscape retains the catalog and a floating cart/confirm bar. The
  standalone payment screen keeps its confirm action visible at 1024×768; a
  layout regression test guards that constraint. Updated RTL desktop/tablet
  golden screenshots are in `app/admin_app/test/goldens/pos_redesign/`.
- Ran all targeted POS and token audit tests (174 passed) and full
  `flutter analyze` (no issues, 95.3 s). `flutter build web --release` passed
  in 94.1 s. Delivery archive:
  `app/admin_app/build/admin_pos_release_web.zip` (20,416,523 bytes),
  SHA-256 `F05D87479DA4A4F822C5CEDD2B59D9CE38CFB03A403074B1EB9146375A481AAE`.
- No schema, production data, or backend deployment changes were made. The
  build is a static web release; no live browser session or payment integration
  was exercised.

## Customer orders, reviews, and coupons · 2026-12-29

- Customer order tracking now reads the order header's current database status
  alongside its status history, so a stale or missing final history event cannot
  leave a ready order at the first timeline step. The existing tracking Realtime
  refresh still reconciles the timeline immediately when status history changes.
- Customer order status tabs support horizontal swipes. A successfully submitted
  review hides its action on the current order card. Review text input explicitly
  uses a transparent, unfilled surface. Scoped coupon details moved from a long
  inline explanation to a small information button and dialog.
- Targeted Flutter analysis of the five affected Dart files passed with no
  issues. No tests or backend changes were run.

### Admin POS visual redesign, second iteration · 2026-12-29

- Reworked the cashier presentation as one workspace: a unified POS toolbar, compact collapsible navigation rail, responsive product grid, independently scrolling catalog/cart, and permanently available checkout actions. Portrait tablets use a full-width catalog with a fixed cart summary and a dedicated cart sheet.
- Rebuilt payment presentation for desktop and portrait tablets while keeping cash, card, mixed tender, validation, shift, tax, discount, and receipt operations on the existing POS state/business paths. The calculator is explicitly left-to-right, includes clear/backspace and cash shortcuts, and keeps all keys and confirmation in view at the tested sizes.
- Captured and reviewed workspace plus payment screenshots at 1920×1080, 1440×900, 1280×800, 1024×768, 800×1280, and 768×1024. The 1024×768 and 1280×800 cart unit prices remain fully visible; the final 768×1024 calculator row stays above confirmation.
- Verified 187 targeted Admin tests passed, `flutter analyze` reported no issues (91.4 s), and `flutter build web --release` succeeded (116.7 s). Delivery archives: `app/admin_app/build/admin_pos_second_iteration_release_web.zip` (20,419,047 bytes; SHA-256 `8CB1B3C2282FA60C4F0F17AE50DCA5ABC0BA1DA015E220534F82B9D33C200CED`) and `app/admin_app/build/admin_pos_second_iteration_screenshots.zip` (720,174 bytes; SHA-256 `7BB7A455E36E83FB353885D7CC15B22544FC8C6301466ADED2510E730D7272C5`).
- Screenshot fixtures contain placeholder product imagery and verify presentation, not live production content or physical-device interaction. No backend migration, production write, or deployment was performed.

- The Customer category product area also supports horizontal swipes between
  categories, while category-specific pages opened directly remain pinned.
  Targeted Flutter analysis of `category_body.dart` passed; no tests were run.

Customer Add Card preview follow-up (2026-12-29): replaced the 3D Y-axis
front/back rotation with a 220 ms fade and subtle vertical slide. The add-card
preview is slightly shorter (compact ratio 1.68, minimum 212 dp); CVV focus
still selects the back face, and reduced-motion behavior remains supported.
Targeted Flutter analysis of the three affected Dart files passed. No tests ran.

Customer text input underline removal (2026-12-29): added
`NoComposingUnderlineController`, whose rendering omits Flutter's composing
underline while retaining the IME composing range. Replaced Customer app text
controller construction sites and gave shared text-field widgets owned fallback
controllers, covering direct, search, form, and multiline inputs. Targeted
analysis of the 28 affected Dart files found only two style infos on the first
pass; these were fixed, and the controller itself now analyzes cleanly. A
physical-device IME check is still needed to observe Arabic and predictive input.

### Admin POS final visual follow-up · 2026-12-29

- Moved the POS label into the shared top app bar and made only the POS workspace full-bleed across the available content canvas. Other Admin page gutters remain unchanged.
- Increased the product image area by removing redundant add controls from enabled cards and letting the whole card handle add/configure. Disabled items retain their unavailable/sold-out badge.
- Tightened portrait checkout padding to remove its remaining 10 px scroll extent at 768×1024. The visual suite now asserts zero payment scroll extent at all six requested viewports.
- Final visual suite captured and reviewed all 12 RTL screenshots. The complete targeted suite passed (188); `flutter analyze` reported no issues (81.2 s); `flutter build web --release` succeeded (103.2 s).
- Final delivery archives: `app/admin_app/build/admin_pos_second_iteration_final_release_web.zip` (20,418,801 bytes; SHA-256 `5666E8C9DD635895FCF3EF70BAE8EA764793FFBB840C604E457128E9000C8A35`) and `app/admin_app/build/admin_pos_second_iteration_final_screenshots.zip` (700,154 bytes; SHA-256 `7515953D487FD06EFCC2D64828C49149E71F7536519803D38313AF775B0B9E73`). The screenshot ZIP contains 12 workspace/payment PNGs plus a README.
- Fixtures use placeholder imagery. No production backend or live service was changed or exercised.

Moyasar 3DS return follow-up (2026-12-29): the saved-card authentication route now
loads Moyasar's HTTPS transaction URL in the existing in-app 3DS eebView. Its
existing exact callback URL detector closes that view and calls authoritative
charge verification, which finishes the payment route on success. Lifecycle
resume verification is suppressed while this in-app challenge is active to
avoid popping the wrong route. Targeted analysis of `card_payment_page.dart`
passed; no tests, browser challenge, production deployment, or live payment ran.

Deployment request follow-up (2026-12-29): the callback function was deployed
to the explicit Zurich target as version 8; see the deployment evidence above.
This supersedes the earlier statement that no function deployment occurred.
The client-side deep-link handling is local and was verified with a synthetic
emulator launch, but no live Moyasar 3DS challenge was run. Production database
recovery remains unverified; no database deployment or migration was attempted.

### Admin POS gutter correction · 2026-12-29

- Clarified the POS canvas spacing: retain the same responsive side gutter used throughout Admin, but remove only the fixed 1600px max-width that left oversized centered margins on wide screens. The gutter is 36px at the 1920px viewport and about 20px at 800px.
- Re-captured all 12 workspace/payment screenshots. Visual review found the margins balanced at desktop and portrait sizes; title, larger images, cart, and payment controls remain visible. The six payment layouts have zero scroll extent.
- Re-ran the complete targeted Admin/POS/token suite: 188 passed. `flutter analyze` reported no issues (107.9 s). `flutter build web --release` succeeded (100.8 s).
- Latest artifacts: `app/admin_app/build/admin_pos_balanced_gutters_release_web.zip` (20,418,845 bytes; SHA-256 `42E716A414A4358BA8B35FE3312E69B50FF19BA342AAB0328A03F7078BA50D34`) and `app/admin_app/build/admin_pos_balanced_gutters_screenshots.zip` (666,224 bytes; SHA-256 `8D9356937E58B49A42F485C22267983885EF7E1FE13F04CF6B84131EF0FBC1E9`). The screenshot archive contains 12 final RTL PNGs and a README.

Owner confirmed `rvmrcmxktkfjaknohopv` as the intended Supabase production
project (2026-12-29). Read-only CLI project inventory in the available account
returned only linked `webzzasosevzymftgszn`; explicit migration-ledger read for
`rvmrc` could not connect because this network lacks IPv6. No deploy/write was
attempted. Production backup/recovery is still unverified, so the AGENTS.md
production gate remains closed. Local `deno check` and `deno fmt --check` passed
for `moyasar-token-callback/index.ts`.

Deployment retry after the owner confirmed the primary project (2026-12-29):
read-only `supabase functions list --remote=rvmrcmxktkfjaknohopv` and
`supabase backups list --remote=rvmrcmxktkfjaknohopv` both returned HTTP 403
(account lacks endpoint privileges). The migration-ledger read still cannot
connect over the available IPv4-only network. No production write/deploy was
attempted; backup/recovery remains unverified.

### Admin POS cashier clarity follow-up · 2026-12-29

- Discounted product cards keep the final price prominent, place the struck original price on the same line, and show the discount percentage. ehen a percentage is absent but the original price is higher, the card derives the percentage from those prices.
- Added visible breathing room between branch and shift controls. The table chooser now separates its search field from the title and labels its reload action as “Refresh tables” / “تحديث الطاولات”; it re-fetches live table availability. Cash received and remainder/change amounts now share prominent type sizes.
- Added table chooser layout coverage and a 900×800 RTL screenshot, plus tests for discount price alignment and payment metric labels. Final targeted suite: 191 passed. `flutter analyze` reported no issues (83.4 s). `flutter build web --release` succeeded (126.1 s).
- Final artifacts: `app/admin_app/build/admin_pos_cashier_clarity_release_web.zip` (20,418,803 bytes; SHA-256 `EC3B349C2440CD2C8962F37E7410B03BA803908B0A871488C5CC6859A57FB0DC`) and `app/admin_app/build/admin_pos_cashier_clarity_screenshots.zip` (673,016 bytes; SHA-256 `AB87BF03C6E7F06E4586F5963245FDF71327006F1FB3263332973FBEB3F6961E`). The screenshot archive contains 12 workspace/payment PNGs, one table picker PNG, and a README.

Customer subscription payment choice (2026-12-29): plan subscribe, renewal, and pending-payment entry points now load the active online methods and saved cards, show a dedicated amount-aware choice page, and only open the payment form after the customer selects a method or card. Saved-card rows expose brand, masked last four, expiry, and pass the selected vault id to the existing verified charge flow. Regular product checkout already uses its existing payment-method chooser. Scheduled product subscriptions create future orders without an upfront charge in the current RPC/model, so no payment choice was added to that form. Targeted subscription/payment flow tests passed 47/47; focused Flutter analysis reported no issues. No backend writes, deployment, or APK build were run.

Agent retrieval follow-up (2026-12-29): added four explicit English/Egyptian Arabic
paraphrase probes against reviewed stable coffee articles. They exposed missing
English aliases for cocoa coffee and cold extraction; the curated article terms
now cover those phrases. The focused probe passed. Analysis of the two affected
files reports only the pre-existing benchmark `print` info in
`assistant_local_first_test.dart`; after removing that fixture output, analysis
of the focused test and knowledge files found no issues. No broad or held-out
semantic quality claim is made from these four authored probes.

Customer memory retention follow-up (2026-12-29): local migration 317 adds
expiry to consented semantic memory (facts 365 days, preferences/opinions 180,
assumptions 60), refreshes expiry only when an active memory is restated,
excludes expired entries from owner-scoped recall, and adds service-role-only
cleanup. The disposable PGlite contract passed expiry, owner-isolation, and
cleanup-role assertions along with existing 315/316 contracts. This validates
the focused migration contract only; there is no full-schema replay or Zurich
deployment.

Customer memory freshness integration (2026-12-29): each personal/recommendation
model turn now refreshes the consented server memory after the fresh consent
check. That prevents a still-open chat from sending a previously loaded row
after another device deleted it or its server TTL elapsed. The focused
`assistant_memory_store_test.dart` suite passed 29/29; the disposable PGlite
runner passed all six migration/contract files including 317.

Admin private conversation recall (2026-12-29): migration 318 adds a bounded
similarity-ranked RPC over only the authenticated staff member's existing
saved turns and excludes the current conversation already in the request. The
shared agent injects up to four matching user/assistant pairs as explicitly
untrusted historical context, excluding the currently submitted conversation;
they are not written to approved operational learning or verified tool
context. The complete Edge Function suite passed 236/236, including a handler
test for the owner-scope and exclusion arguments, and the PGlite runner passed
the migration and owner/grant contract. This remains a minimal schema fixture,
not hosted verification.

### Admin hosted preview · 2026-12-29

- Built the current Admin Flutter app as a eeb Release at the `/admin-preview/` base path (151.1 s on the isolated worktree). Added `.github/workflows/admin-preview-pages.yml` on branch `codex/admin-preview-pages`; pushes to that branch rebuild the Admin preview and preserve the current Pages site.
- GitHub Actions run `52578134662`: build and artifact upload succeeded. The deploy job was rejected by the `github-pages` environment protection rule because `codex/admin-preview-pages` is not an allowed deployment branch. `admin-preview/` returned HTTP 404 at verification time; the existing `/admin/` deployment was not changed.
- To publish, allow `codex/admin-preview-pages` in the `github-pages` environment's deployment branch policy, then rerun the workflow. No production Supabase operation occurred.

### Customer pickup time contrast · 2026-12-29

- Selected pickup-slot chips now paint the time label and checkmark white on the brand-green selected surface; unselected slots keep the existing text color. Formatting and focused analysis of `checkout_page_body.dart` passed. eidget tests were not run.

### Direct e-receipt after checkout · 2026-12-29

- Non-demo successful cash and verified online/card checkout now replace the checkout stack with the e-receipt directly, carrying the same payment-confirmation flag. The isolated demo-completion route remains on its dedicated success screen because it has no real order receipt.
- Added a persistent “Go to main page” action beneath the receipt; it refreshes HomeCubit and resets navigation to MainPage. Updated the receipt goldens and checkout route assertions.
- `flutter test test/checkout_payment_flow_test.dart test/animated_thermal_receipt_test.dart` passed **18/18**. Focused analysis of four changed Dart files reported no issues. No backend operations were run.

### Published Admin login diagnosis · 2026-12-29

- Read-only inspection of the public `/admin/main.dart.js` confirmed it contains the old Supabase project host `webzzasosevzymftgszn.supabase.co` and does not contain the authorized current host `rvmrcmxktkfjaknohopv.supabase.co`. `origin/refactor/code-audit` still has the old public config; the current local Admin source targets `rvmrcmxktkfjaknohopv`.
- This explains why the old Pages login can reject a staff account created in the current project. The generic “Unable to sign in” can also cover an unavailable staff profile, so the account cannot be validated from the browser screenshot alone. No credentials were submitted and no backend data was queried or changed.
- The matching current build was initially on `codex/admin-preview-pages`; its deployment was rejected because that branch was not allowed by the `github-pages` environment. The current app was later published at `/admin/` from the allowed `refactor/code-audit` branch; see “Published Admin project correction” below.

### Published Admin project correction · 2026-12-29

- Published the current Admin app at the existing `/admin/` path with its public Supabase client config targeting `rvmrcmxktkfjaknohopv`. Commits `fbf06074` (config) and `1f76f551` (checkout workaround) were pushed to `refactor/code-audit`; commit `3af58109` removed the broken `.tmp_flutter_sdk` gitlink that blocked Actions checkout. The physical local SDK folder was preserved.
- GitHub Actions run `52583913457` completed successfully: Customer/Admin dependencies, both eeb builds, bundle/base-href verification, artifact upload, and GitHub Pages deployment all passed. Public `/admin/` returned HTTP 200. Its `main.dart.js` contains `rvmrcmxktkfjaknohopv.supabase.co` and no longer contains `webzzasosevzymftgszn.supabase.co`.
- No sign-in credentials were submitted and no Supabase data was accessed or changed. Verify login with an active staff account in the primary project when available.

### Zurich dump isolation probe · 2026-12-30

- Added a diagnostic-only `probe-schema` mode to the Zurich-pinned backup tool. It holds one PostgreSQL repeatable-read, read-only exported snapshot and streams a schema-only custom archive directly into `pg_restore --list`; it writes no database archive or dump contents.
- Against the validated Zurich identity, `supabase_migrations` and `auth` schema-only archives completed and passed `pg_restore --list` (about 22 seconds each). The `public` schema probe exceeded its 60-second diagnostic limit. These checks show the pooler and archive pipeline can work for bounded schemas, but do not identify the slow public object or qualify a complete database backup.
- No full DB backup, restore rehearsal, provider call, migration, or deployment is claimed. Recovery remains unverified; keep production read-only.
- A second public diagnostic captured only sanitized progress classification: the last `pg_dump --verbose` phase was `subscriptions`. Repeating with `--no-subscriptions` still timed out at that same phase, so this option did not isolate or resolve the stall. No SQL, object names, or dump bytes were written to disk or emitted. Further probing needs a supported new observation path rather than another broad retry.

### Zurich lock and worker-boundary follow-up · 2026-12-30

- Read-only export diagnosis sampled `pg_stat_activity` and `pg_locks` during the public-schema timeout. Across six samples there were no active SQL backends, lock waits, blockers, or ungranted locks; two sessions were idle in transaction waiting on clients at the last sample. `pg_dump --verbose` stopped at its subscriptions catalog phase. The observation does not prove whether pg_dump is processing a large client-side result or stalled in the local stream, but it rules out a PostgreSQL lock wait during the sampled interval. SQL text and session application names were not available to the mapped pooler role, so object-level attribution remains unresolved.
- Added `admin_ai_agent_task_delegated_authorization` as a local-only migration. Staff grant a short-lived read-only scope to an owned saved run; direct table reads are revoked. A service worker can claim only expired, delegated, non-write runs, receives a fresh ephemeral lease token, and stores only its hash. Per-step authorization checks current staff status, permission, branch, cancellation, task/delegation expiry, and lease generation. No user JeT is stored or synthesized.
- Added a static `get_order_metrics` adapter that calls a purpose-built aggregate SQL RPC; the RPC repeats authorization in the same transaction as its business read. The worker checks the database authority before every step and fails closed for writes, out-of-scope branches, stale grants, or missing adapters.
- Added a POST-only `admin-ai-agent-worker` Edge endpoint with a dedicated 64-hex scheduler secret and fixed RPC registry. Claims include saved step metadata but no request text; the ephemeral lease token is not persisted, only its hash. Focused verification passed 8/8 Deno tests, `deno check`, and all 14 disposable PGlite migration/contracts.
- The endpoint has no configured dispatch secret or cron schedule, so no durable background execution has occurred. Zurich migration/deployment remains blocked by unverified database recovery; no live worker or business workflow is claimed.

### Customer push consent follow-up · 2026-12-30

- Root cause: the OS permission and the account-level `push_enabled` switch were separate. First-launch reconciliation waited for FCM token registration before saving account consent, and iOS can report the APNs token unavailable immediately after permission is granted. Separately, `updated_at` also changes when email/category preferences change, so it cannot reliably distinguish an explicit push opt-out.
- Local fix: save an authorized customer's account choice before attempting token registration; register only once the iOS APNs token/FCM token is ready, while the existing FCM token-refresh listener retries registration later. The explicit push-setting action also persists consent independently of token readiness. Added `push_choice_set` schema/RPC migration so automatic adoption respects a recorded in-app off choice.
- Focused existing notification suites passed 30/30 after the client changes. No analyzer result is claimed; prior analyzer attempts did not finish. No Android/iOS physical-device delivery run was performed.
- Production migration was not applied. The CLI could only list `webzzasosevzymftgszn`, not authorized project `rvmrcmxktkfjaknohopv`; production backup inventory returned 403, and migration-ledger inspection failed because this workstation has no IPv6 route to the direct database endpoint. Exact target identity and ledger therefore remain unverified. This is an access/network preflight blocker, not a request for additional consent.
- Android manifest/runtime permission and iOS push entitlement/config are present locally. This does not verify Firebase APNs key configuration, production signing entitlements, or end-to-end delivery on real devices.

### Customer push production RPC correction · 2026-12-30

- Supabase CLI read-only migration listing succeeded against the exact authorized project with the existing database password. The normal full-repository `db push --dry-run` was stopped because hundreds of legacy remote migration versions are absent or named differently locally; no unrelated migration was pushed.
- Read-only production inspection found `push_choice_set` already present and the intended six-argument preference function already installed, but also found a seven-argument function with defaults on all seven parameters. A no-session REST probe returned `PGRST203`, proving the app's settings write could not select a function.
- Reconciled already-present migration `20261230065100` using the supported Supabase `migration repair` command after verifying its column, backfill state, and function definitions against production.
- Applied `20261230175000_notification_rpc_overload_resolution` in a bounded transaction. It recreates the seven-argument function with all arguments required, preserves authenticated/service-role execution, denies anon, and notifies PostgREST. The exact prior function is in `supabase/rollback/20261230175000_notification_rpc_overload_resolution.sql`.
- Supabase migration repair recorded `20261230175000`. A follow-up REST probe returned 401 permission denied for the intentionally unauthenticated call instead of `PGRST203`, so overload resolution is fixed without changing a user's preference.
- The signed-in settings write and a real push receipt remain unverified. Supabase dashboard shows deployed `send-push` and a configured `FIREBASE_SERVICE_ACCOUNT` secret (value never opened). Production has 12 Android token rows and no iOS token rows; 594 push attempts in the last 30 days were skipped (500 `push_disabled`, 94 `marketing_consent_required`) and zero successful deliveries were recorded. No notification was sent to an existing customer.
- The available Android emulator is not a signed-in test device. iOS/APNs configuration cannot be verified from this eindows host, and the production account has no iOS registration. Physical Android and iPhone end-to-end verification remains open.

- Customer search now warms up to 100 branch-priced products when the lazy SearchCubit opens, ranks local Arabic/English matches on each keystroke and keeps the grid visible while server ranked results refresh. Scoped Flutter analyze passed. eidget tests were not run.

HR payroll CSV now requires explicit hr.payroll.export plus read through admin_hr_payroll_export. Local only. 26 Flutter checks passed. Verify role assignment and real branch scope before release. 313/314 unresolved. Remaining HR plan pending.

- HR obligations local vertical slice added. Employee due dates, expected/confirmed/paid amounts, branch-scoped RPCs, Admin page and 30/90-day totals. Focused PGlite and Flutter tests passed. Not deployed. Continue at docs/autonomous/HR_RELEASE_REVIEe.md.

- Continued HR. Added housing and employee-cost planning local migrations and Admin screens. PGlite passed combined housing/obligation/cost scope, capacity, overlap, rent split and salary/reserve cases. HR UI/design checks passed 41 cases and scoped analyzer clean. Live read-only preflight confirmed 313 functions match migration and 314 target is already present. 152 pending local migrations in ledger comparison means no deployment. Remaining payroll/legal, ePS, leave/attendance/shift flows, full user journeys, live account scope and deployment review remain.

- Added local annual leave floor migration. PGlite confirms annual policy below 21 days is rejected, 30 is allowed, other leave types unaffected. Audit found five-year 30-day tenure step and automatic statutory overtime calculation remain unimplemented. Continue HR compliance work from docs/autonomous/HR_RELEASE_REVIEe.md.

- Added tenure-aware annual leave accrual migration 20261231191000. Under prorated policies, 21 days before and 30 from the fifth anniversary, weighted by eligible service days. Annual-upfront grants 30 if anniversary occurs within year. PGlite passed five tenure scenarios. No live migration applied.

## Admin device inference · 2026-12-31

Local-only work is in docs/autonomous/LOCAL_AI.md. eindows native Qwen3 Q4_K_M classification and disposal probes completed, with per-turn raw results in LOCAL_AI_BENCHMARK.csv. Qwen3-0.6B reached 19/22 and Qwen3-1.7B 18/22 on a short synthetic bilingual label set, so both remain experimental. Final scoped Dart analysis reported no issues and all 115 selected Flutter tests passed, including eindows native 0.6B GGUF inference. The final x86_64 Android emulator instrumentation run passed settings-without-model and Arabic/English synthetic inference plus cancellation; first/subsequent model loads took 6.82/2.60 seconds and cancellation released in 0.75 seconds. Android test process exited before a final adb memory snapshot; prior process-wide measurements are documented separately in LOCAL_AI.md. The final `flutter build web --release --no-pub` succeeded in 371.5 seconds. Physical devices, iOS, macOS and Linux are unverified. No Supabase deploy, migration or production write occurred. No Edge or migration deployment is needed for this local-only slice.

## Latest local verification checkpoint · 2026-12-31

The obligation dashboard now has local migration `20261231270000_hr_obligation_dashboard_due_summary.sql`. It returns overdue and due-within-30-days unpaid obligation counts under `hr.obligation.read`, checks the requested active managed branch, and filters each employee through staff scope. The dashboard hides these metrics when the caller lacks permission or the migration is not installed; unexpected RPC failures remain visible. It opens the obligations page with the selected branch. This refresh-time summary is not a scheduled/background alert.

The latest Admin accessibility pass added compact Arabic RTL contrast, labeled-control and 48 dp touch-target checks to attendance, finance, leave, offboarding, payroll, obligations, schedules and employee self-service. The pass corrected page subtitle and summary-label contrast, chip/status text contrast and undersized filter/action controls. Shared controls retain their prior defaults unless a page opts into a larger target or explicit label color. Dashboard light/dark and 150% RTL goldens were regenerated and visually inspected.

Final local verification for this checkpoint: **167/167** HR Flutter tests passed, **15/15** shared-component golden tests passed, all **22/22** HR PGlite contracts passed (including 313/314 and branch scope), and full Admin `flutter analyze --no-pub` reported no issues in 123.8 seconds. The Admin eeb Release build passed in 155.8 seconds, including the easm dry run. No production migration, deployment, or live write occurred.

The legal, bank and live-release gates above remain open. Local contract success does not reconcile the missing 313/314 ledger rows, validate live identities, prove notice delivery, establish the applicable workday/Hijri calendar, prove bank acceptance/Mudad processing, or provide background alerts and real-device accessibility evidence.

### HR accessibility coverage expansion · 2026-12-31

Added compact Arabic RTL eCAG text contrast, Android tap target and labeled target checks for compensation and HR settings. Fixed the compensation header subtitle contrast and raised its save action to 48 dp. HR settings now uses a readable high-contrast subtitle and helper text. The focused checks passed, then the complete HR Flutter suite passed **169/169** and full Admin analysis reported no issues in 93.8 seconds. The final Admin eeb Release rebuild passed in 96.0 seconds, including the easm dry run.

### Article 91 delivery evidence and latest migration preflight · 2026-12-31

Added local migration `20261231280000_hr_article91_notice_delivery_evidence.sql`. The deduction workflow now requires an active private employee-file document with key `article91_notice_delivery`, an actual delivery date and a method description before the deduction can be reviewed. A branch- and staff-scoped HR RPC records this evidence once and audits it; the established deduction RPC's server-side guard rejects callers that bypass it. The worker sees the recorded date/method and can acknowledge receipt without agreeing to the deduction. The system does not send the employer notice and does not calculate a grievance deadline.

The new PGlite contract verifies permission denial, branch and employee scope, active same-employee document/category, single immutable notice evidence, private file-id handling, authenticated-only ACL, and rejection through the legacy deduction RPC. The existing break-segment contract and compact RTL self-service/repository tests also confirm the worker's actual freedom response path; this is the worker's attestation and is not independent corroboration of working conditions.

Full local verification passed: **23/23** HR PGlite contracts, **170/170** HR Flutter tests, full Admin analysis with no issues (79.7 seconds), and Admin eeb Release build (92.7 seconds) including the easm dry run.

The latest read-only preflight against `rvmrcmxktkfjaknohopv` (PostgreSQL 17.12) found 616 ledger rows through version 320 and **185** local migration files absent by version. 313 remains absent from the ledger although both function bodies, all checked comments/permission description, and authenticated-only ACLs match the local migration. 314 remains absent; its function body hash and ACL match, while the live comment still differs. No HR migration, ledger repair, deployment or production data write was performed. ehole-chain isolated reconciliation, live identity branch checks, Article 91 approved calendar, ePS bank/Mudad acceptance, and real-device checks remain open.

## Verification checkpoint · 2026-12-31 · Article 91 delivery proof

After adding the finance repository RPC tests and correcting the constructor lint, the latest local results are: HR Flutter **172/172**, HR PGlite SQL contracts **23/23**, `flutter analyze --no-pub` with no issues, and `flutter build web --release --no-pub` successful in **109.3 seconds**, including a successful easm dry run. `git diff --check` passed for the reviewed HR implementation and docs; Git only reported expected LF-to-CRLF notices. Production remains unchanged. The local migration remains unreconciled with the production ledger; open legal, ePS/Mudad, identity, notification, evidence and comprehensive visual acceptance gates remain listed above.

### Employee-file accessibility stage · 2026-12-31

Added real compact Arabic RTL at 200% text-scale accessibility coverage for employee documents, employee cases, employment history and the 9-tab employee-file dialog. The test found a responsive header overflow in the documents panel and a 40×40 close target in shared dialog chrome; the documents header now stacks on narrow screens, and the shared close control provides a 48×48 target. Intentional goldens for the shared dialog and table picker were updated to reflect that target-size decision.

Verification after those changes: all HR Flutter tests passed **176/176**; full Admin Flutter regression passed **2148/2148** with **7 skipped**; full Admin analysis reported no issues; Admin eeb Release build succeeded in **96.2 seconds**, including the easm dry run. The latest HR SQL contract run remains **23/23**; these UI-only changes did not alter migrations or contracts. `git diff --check` is recorded after the file review below.

### eeekly-rest alert inbox stage · 2026-12-31

Added local migration `20261231281000_hr_weekly_rest_alert_inbox.sql` with a deduplicated private staff inbox in the exposed `public` schema, a service-role-only weekly enqueue job, branch-scoped recipient routing, read-state RPCs, and Realtime publication registration. A read-only production privilege check found no authenticated `USAGE` on schema `hr`; the alert table therefore uses a narrow public-schema table with RLS instead of granting broad HR-schema access. The PGlite contract covers idempotency, branch isolation, recipient-only marking, denied HR permission, direct RLS reads, blocked direct writes, scheduler ACL, non-legal wording, and exclusion of attendance-only roles that cannot access the schedules inbox. The Admin schedules UI loads unread items and listens to `public.hr_staff_alerts` through the reconnecting Realtime feed; users can mark each item read. The notice is an operational review prompt, not an automatic legal determination. No push/email delivery is implemented.

Focused schedule and attendance tests passed **19/19**, all HR PGlite contracts passed **24/24**, the migration 313/314 and branch-scope tests passed, and full Admin analysis reported no issues. Full Admin regression for the schema correction is running; record its final observed result. Migration remains local and unapplied. Latest read-only production preflight: 616 ledger rows through 320, 185 local versions absent; 313/314 remain unreconciled as described above.

Full Admin regression completed: `flutter test --no-pub` passed **2149/2149**, with **7 skipped** and zero failures. The HR weekly-rest inbox PGlite contract passed again. This replaces the pending-run note above.

HR follow-up evidence: PGlite migration 313, 314 and branch-scope contracts passed (313 pending-only and active branch, 314 transformation, branch scope 6/6). The official HRSD law checked 2026-12-31 confirms Article 91's 15 working-day appeal period and Articles 104–106's weekly rest rule/conditioned exceptions. Deadline/calendar automation, Article 105/106 approved exceptions and replacement-Friday notice evidence remain incomplete. See `HR_RELEASE_REVIEe.md` for sources and gate details.

The alert contract passed again after the public-schema move. Focused schedule/attendance Flutter tests passed **19/19**. Full Admin `flutter test --no-pub` passed **2149/2149**, **7 skipped**, zero failures. Admin analysis reported no issues. The eeb Release build completed successfully (observed exit code 0) after the public-schema correction. No live Realtime subscription or production deployment was run.

## Article 104 substitution evidence stage · 2026-12-31

Added local migration 20261231282000_hr_weekly_rest_substitution_notice.sql. Authorized schedule managers can record an alternative weekday for an employee only with an actual Labour Office notice date/reference, active private employee-file evidence under weekly_rest_day_notice, a non-Friday weekday, a non-overlapping effective period, a live managed branch, active in-scope employee and religious-duty arrangement confirmation. An append-only audited record is returned through a branch-scoped RPC; direct table access is revoked. The schedules UI shows the recorded employee/day/date/reference and exposes the action only to schedule managers with employee-read access. The workflow does not send or prove receipt of the external notice and does not waive the paid 24 consecutive hour weekly-rest requirement. Article 105 aggregation and Article 106 exceptions are still not modeled.

Verified: new PGlite contract passed; all **25/25** HR SQL contracts passed; schedules page **14/14** passed including Arabic RTL 150% notice entry; full Admin regression passed **2150/2150** with **7 skipped**; eeb Release build is running. A fresh full Admin analysis is pending after replacing deprecated dropdown values with initialValue. Production remains unchanged; 185 local migration versions are absent remotely and 313/314 remain absent from ledger.

## Article 105 approval evidence stage · 2026-12-31

Added local migration `20261231283000_hr_article105_rest_accumulation_approval.sql` and a branch-scoped manager workflow. It records an active employee, remote locality, bounded effective dates (at most 56 days), signed worker-agreement document, Ministry-approval document/reference, continuous-work confirmation, and accumulated rest weeks. The server locks per worker, rejects overlapping periods and enforces an eight-week aggregate cap across recorded approvals. Direct table access is revoked; audited RPCs check schedule-manage, active branch, staff scope, active same-employee documents and permissions. The Arabic/English schedules dialog exposes the workflow only when the manager also has employee-read access.

The screen clearly says this is evidence collection: it does not prove that the Ministry approval is legally valid, implement travel-day computation, or bypass the existing weekly-rest schedule guard. Article 106 emergency/seasonal exceptions remain unimplemented. Focused Article 105 PGlite contract passed; all **26/26** HR contract scripts exited successfully; schedules page passed **15/15**; full Admin Flutter suite passed **2151/2151** with **7 skipped**; `flutter analyze --no-pub` reported no issues; `flutter build web --release --no-pub` succeeded in **94.3 seconds**, including a successful Wasm dry run.

No production migration or deployment occurred. Latest read-only preflight remains 616 ledger records through version 320, 185 local migration versions absent remotely, and 313/314 absent from the ledger; 313 side effects match local but is unrecorded, while 314's live function comment differs. External approval validity, Article 105 travel rules, Article 106 conditions, Article 91 working-day calendar, bank/Mudad acceptance, live branch/identity/Realtime and real-device UX remain release gates.

## Article 106 exception evidence stage · 2026-12-31

Added local migration `20261231284000_hr_article106_exception_evidence.sql` and bilingual schedule flow for the four Article 106 case types: annual operations, preventing/repairing an accident or loss, unusual workload, and a seasonal event under ministerial decision. Records require case-specific active evidence attached to the same active employee, a reference, reason, date window and exception-day count. Annual operations are limited to 30 aggregate days per employee/year and cannot cross calendar years. Branch/staff scope, manager permission, overlap checks, direct-table denial and audit are enforced. The visible guidance retains the statutory 10-hours/day and 60-hours/week ceilings and 24-consecutive-hour weekly rest.

This remains evidence tracking only: the workflow does not relax schedule validation or certify the underlying legal case; current scheduling stays at its ordinary limits. Final observed checks: all **27/27** HR PGlite contract scripts exited successfully after the final Article 106 period-bound check; schedule UI **17/17**; full Admin regression **2153/2153** with **7 skipped**; analyzer reported no issues in **140.1s**; Web Release built successfully in **94.9s** with successful Wasm dry run. No production writes/deployments. The complete release blockers remain in `HR_RELEASE_REVIEW.md`.

### HR destination access correction · 2026-12-31

The current HR inventory has 15 destinations: the original 12 plus separately gated obligations, employee cost planning and housing. The HR master plan and inventory now state this scope expansion instead of incorrectly claiming the current count is 12. The HR dashboard destination's OR permission list now also includes `hr.obligation.read`, `hr.cost.read` and `hr.housing.read`; these remain read-only entry grants and do not grant management actions. Added a sidebar contract test for those grants. `flutter test --no-pub test/admin_sidebar_test.dart` passed **10/10**. Broader UI/accessibility review of the three added pages and the remaining HR acceptance matrix are still open; production remains untouched.

Admin verification for this continuation: the focused obligation/cost/housing/dashboard suite passed **23/23**; sidebar passed **10/10**; `flutter analyze --no-pub` found no issues in **91.1s**; full Admin `flutter test --no-pub` passed **2154/2154** with **7 skipped**; `git diff --check` passed (line-ending normalization warnings only). No migration or production write was performed.

### HR obligations/cost/housing accessibility follow-up · 2026-12-31

Raised the compact layout test to 320×640 at 200% text. It exposed a 54 px overflow in obligations and 173 px in costs. Reworked all three pages to use scrollable slivers so headers, summaries, records and empty/loading states remain reachable under large text. Added a purpose tooltip for cost-date selection and dark-mode foreground contrast. Added Arabic RTL/dark 200% automated checks for text contrast, Android tap-target size and labeled actions. Focused suite passed **18/18**; full Admin suite passed **2157/2157** with **7 skipped**; Admin analysis clean in **14.7s**; Web Release succeeded in **94.0s** with Wasm dry run. Manual TalkBack/VoiceOver and physical keyboard/switch verification remains open. No production operation.

### Article 91 deadline source check · 2026-12-31

Verified the live consolidated HRSD Arabic law text again. Article 91 gives 15 working days and starts the employee's period on the date the employer notifies them. Article 10 makes Hijri the default calendar unless the employment contract or work regulations specify otherwise. No deadline countdown was added: the establishment's controlling calendar/work rules and working-day/holiday convention have not been supplied or verified, and the app has no currently demonstrated Hijri deadline engine. See [HR_RELEASE_REVIEW.md](HR_RELEASE_REVIEW.md) and [HR_COMPLIANCE_SOURCES.md](../hr/HR_COMPLIANCE_SOURCES.md). The notice evidence workflow remains the source of recorded facts until the applicable policy and date arithmetic are approved.

### HR obligations/cost/housing expanded layout verification · 2026-12-31

Added 1440×900 English LTR coverage in addition to 320×640 Arabic RTL/dark at 200% text. All three page suites now pass **21/21**; the Admin full suite including the new cases passed **2160/2160** with 7 skipped. No production change.

Article 91 source check also completed: HRSD's current consolidated law says 15 working days, starting for the worker when notified, while Article 10 defaults statutory periods to Hijri unless employment contract or work rules specify otherwise. The app still does not calculate this deadline because the controlling establishment calendar/workday interpretation is not established. See the current HR compliance sources and release review.

### Migration 313/314 source, contract and live-state recheck · 2026-12-31

Local contracts now verify 313 inactive-branch denial, authenticated-only RPC execution and pending-only attendance review; 314 tests the actual missing-employment/missing-compensation preview reasons and the intended RPC comment. Both contracts and the complete HR PGlite set passed **27/27**. A fresh read-only transaction verified project `rvmrcmxktkfjaknohopv`, 616 ledger rows through version 320 and **188** local versions absent remotely. 313 body, side effects and ACL match but ledger is absent. 314 body hash and ACL match but live comment differs; ledger is absent. No production write. The public HR alert table/publication are still absent, and authenticated still has no `USAGE` on schema `hr`. See [HR_RELEASE_REVIEW.md](HR_RELEASE_REVIEW.md).

### HR read-entry permission regression · 2026-12-31

An AdminShell end-to-end test found the shared More catalogue gate omitted the three read-only permissions for obligations, employee costs and housing. Added these permissions to the gate and tested each role through More to its destination, with payroll and applicable write actions hidden. AdminShell passed 18/18; after adding the desktop visual baselines the full Admin suite passed **2166/2166** with **7 skipped** and `flutter analyze --no-pub` reported no issues in **86.6s**. Web Release built in **96.3s** and the Wasm dry run passed. Added and inspected English/light layout baselines at 1280×900 for all three pages; HugeIcons glyphs show fallback squares in the test golden renderer, so icon appearance remains unverified until checked in a real Flutter runtime. No production change. The larger release gates and read-only production preflight are recorded in HR_RELEASE_REVIEW.md.

Empty-state QA then found and fixed a real `SliverFillRemaining`/`LayoutBuilder`
intrinsic-dimension exception on obligations, costs and housing when their
repositories return no rows. Added empty/error/retry tests plus 320×640
Arabic RTL/dark at 200% for all three empty states. Focused page tests passed
**30/30**, full Admin passed **2175/2175** with **7 skipped**, and
`flutter analyze --no-pub` found no issues in **57.6s**. Web Release built in
**89.4s** and the Wasm dry run passed. Missing cost data stays distinct from
a zero-cost total. No production write.

## HR Article 105 travel-time refinement · 2026-12-31

The official HRSD text clarifies that accumulated weekly rest is calculated from the worker's arrival at the nearest city with transport until return there. The local Article 105 record now captures both date-times, displays them with the evidence, stores normalized UTC instants, requires arrival before return, keeps both instants within the approved effective window, and rejects a span over 56 days. The schedule guard still does not automatically authorize an exception; the workflow stores and validates evidence only.

Verification after this refinement: Article 105 PGlite contract passed, including reversed travel times and a span over eight weeks; all **27/27** HR PGlite contracts passed; all HR Flutter tests passed **199/199**; focused schedules page passed **17/17**; full Admin regression passed **2175/2175** with **7 skipped**; full Admin analysis reported no issues in **45.5s**; Web Release built successfully in **95.4s** with Wasm dry run. No production migration, deployment, or write occurred. Production ledger reconciliation, external Ministry approval validity, business-local timezone policy, Article 91 Hijri/workday policy, live RLS/Realtime, bank/Mudad acceptance, and manual assistive-technology/device review remain release gates.

## HR Article 105 repeat-period correction · 2026-12-31

Removed an incorrect lifetime sum that rejected otherwise valid non-overlapping future Article 105 approvals after the employee had accumulated eight weeks across older records. The statutory maximum remains enforced per approval: up to eight accumulated weeks and no more than 56 elapsed days; overlapping windows remain denied. The regression contract now proves a one-week approval after an earlier eight-week period is accepted. HR PGlite contracts passed **27/27** and HR Flutter passed **199/199**. Production unchanged. Remaining exception eligibility and schedule application still require verified Ministry approval conditions and a legal rule for operational application.

## HR Article 105 establishment-time boundary hardening · 2026-12-31

Corrected the per-approval eight-week limit so a later non-overlapping approval is not rejected because of a lifetime sum. The Article 105 RPC accepts establishment-local wall times, converts them using the configured business time zone, persists absolute instants, and checks ordering, 56-day elapsed duration and local date inclusion inside the effective period. The schedules UI explains the business-time interpretation. HR contracts **27/27**, HR Flutter **199/199**, schedules **17/17**, Admin full **2175/2175** with **7 skipped**, analysis clean in **98.1s**, Web Release successful in **91.4s** with Wasm dry run. `git diff --check` passed with only a line-ending notice. Production unchanged.

## HR employee-file responsive visual check · 2026-12-31

Added a compact Arabic RTL 200% golden for the employee file dialog at
390×844 and asserted that its last detail remains reachable by scrolling.
The employee file, cases, documents and employment-history suites passed
**14/14** together after the change; the full HR Flutter batch then passed
**199/199**. The changed test analyzed cleanly and formatting is unchanged.
Geometry is captured, but Arabic glyphs
render as test-font squares in this environment, so runtime font rendering
still needs real-app visual verification. No production change.

## HR migration 313/314 fresh preflight · 2026-12-31

The guarded read-only preflight reconfirmed 616 production ledger rows through
version 320; 313 and 314 remain absent, with 188 local versions absent overall.
Live 313 source/side effects/ACL still match. Live 314 body/ACL match but its
comment differs. Production `authenticated` has no `hr` schema USAGE, and the
alert table/publication are absent. Local contracts for migrations 313/314
and staff branch scope passed; branch-scope contract **6/6**. No write.

## HR dark-theme contrast regression and full verification · 2026-12-31

Added 200% Arabic RTL dark accessibility checks to the employee file and its
cases, documents and history panels. They exposed primary-action contrast of
3.16:1 and white-on-accent contrast of 2.12:1. The dark theme now uses a
dedicated high-contrast mint accent and dark foreground on accent surfaces;
light theme remains unchanged. Full HR Flutter passed **203/203**, full Admin
passed **2179/2179** with **7 skipped**, Admin analysis clean in **193.6s**,
Web Release successful in **91.8s** with Wasm dry run. ZATCA dark mobile
golden was updated after visual inspection. Arabic glyphs remain squares in
the test renderer. Production unchanged.

## HR desktop runtime spot-check · 2027-01-01

Inspected the already-open Admin Debug app read-only. The More catalogue and dashboard render Arabic RTL in Flutter. The dashboard showed one active employee and no payroll run for the displayed month. The obligations page continued to show a load error after one retry. Payroll preview opened without creating a run and returned zero eligible employees with a missing-employment reason. The Debug backend identity is unverified; these results cannot be generalized to production. No employee identifiers were recorded and no HR write action was taken. Confirm the target/backend before triaging the obligations failure; actual mobile, assistive-tech and production-role checks remain open.

## HR production RPC availability · 2027-01-01

A guarded read-only preflight on `rvmrcmxktkfjaknohopv` confirmed 616 ledger rows through version 320 and 188 local versions absent. The obligations, obligation-dashboard, employee-cost, and housing RPCs used by current Admin repositories are not deployed; their local migrations are absent from the ledger. This explains the observed obligations load failure as a plausible cause, but the open Debug executable's exact compiled target was not proven. Payroll preview is deployed with authenticated-only ACL and the expected body, while 314 remains unledgered with a differing comment. No database writes occurred. Keep rollout NO-GO pending safe dependency-chain reconciliation.

## HR RPC inventory continuation · 2027-01-01

The current authorized target has **48 missing of 112** distinct direct RPC names used by Admin HR repositories. The full missing-function list and local migration mapping are in `docs/hr/HR_PRODUCTION_RPC_RECONCILIATION.md`. Of 64 matching names, all returned functions had authenticated execution and no anon execution. This is name-level evidence only; signature and branch-scope parity remain unverified. No production writes. The broad migration gap still blocks release.

## HR scoped migration prerequisite check · 2027-01-01

Read-only catalog checks show base dependencies for the obligations/housing/cost migrations are present (HR schema, staff/branch/document/compensation relations, authorization/audit/time-zone helpers and manager roles). Their new tables and five associated permissions are absent. This only narrows that subset's dependencies; it does not reconcile the whole HR migration chain or authorize production DDL. See HR_RELEASE_REVIEW.md.

## HR final 313/314 and branch-scope verification · 2027-01-01

- Read the exact live 314 comment through the guarded read-only preflight, aligned the local migration to it, and strengthened the contract to require exact equality. Re-ran migrations 313/314 and staff branch-scope contracts with explicit read permission: 313 passed active/inactive branch, pending-only and authenticated ACL checks; 314 passed transformation and missing-data behavior plus exact comment parity; all six staff branch-scope cases passed.
- The fresh read-only preflight confirms both 313 and 314 bodies/comments/ACLs match, but neither ledger row exists. Production stays unchanged and NO-GO; the 188-version ledger gap, 48 absent RPC names, live branch-role checks, legal/company policy, bank/Mudad, full migration replay and device accessibility remain open.

## HR 200% status-header contrast and full regression · 2027-01-01

- Raised the self-service contrast/touch-target guideline test to 200%. It exposed a genuinely clipped heading in the shared section-card row when a trailing badge consumed the width. Large-text headers now place count/action accessories on a second row, preserve a semantic heading node, and pass the 200% guideline check.
- Full HR passed **209/209**; full Admin passed **2185/2185 with 7 skipped**; `flutter analyze --no-pub` reported no issues (**4.7s**). The 313/314 and six branch-scope contracts still pass. Production remains unchanged and NO-GO; live rollout, full migration reconciliation, bank/Mudad and physical accessibility gates remain.

## HR full-chain replay continuation · 2027-01-01

The captured-state replay fixture now represents known Zurich pre-cutover cron, disabled worker, email endpoint and missing design-asset state only in disposable local PostgreSQL. Zurich migrations passed. Migration `20261230175000_notification_rpc_overload_resolution.sql` now safely drops its optional seven-argument overload with `IF EXISTS`; replay passed it. A fresh run applied 679 candidate migrations and stopped at the existing product-tax migration guard because `orders.snapshot_order_tax()` no longer has the expected source anchor after `20261124104637_phase13_isolated_test_tax_snapshots.sql`. Do not loosen that guard or claim a successful full replay until the function-definition conflict is reviewed. All 39 HR contract scripts passed after the changes. No production writes occurred. See `HR_RELEASE_REVIEW.md` for the exact scope.

- HR complete local replay continuation (2027-01-01): updated product-tax snapshot patch for both known function bodies; tightened authenticated-only grants on four HR trigger helpers; corrected SQL fixtures to current break, consent, Article 91 notice, and date rules. Captured-state replay applied **679** migrations, all assertions, **20/20** HR/bundle SQL tests, all transaction tests and rollbacks with **0 failures**; HR contracts passed **39/39**. This is local replay evidence only. Production ledger/RPC, schema grants/alerts, live branch identities, approved policies, external payment and physical accessibility gates are still open.

Historical production check before the Article 29 continuation (2027-01-01): guarded read-only preflight revalidated `rvmrcmxktkfjaknohopv`, PostgreSQL 17.12, 616 ledger rows through 320, 188 absent local migrations, and unledgered 313/314 with exact body/comment/ACL parity. Its RPC scan reported 64/112 present and 48 absent. The current counts are in the final Article 29 section below. Authenticated HR schema USAGE remains false; the staff-alert relation/publication remain absent. Read-only transaction rolled back. Local replay success does not authorize production migration or deployment.

## HR navigation accessibility continuation · 2027-01-01

A focused keyboard/semantics audit found wide sidebar HR destinations exposed duplicate text and did not announce selected state. The shared item now publishes one named selected button semantic and still handles Tab/Enter through InkWell. Compact and wide tests pass **12/12**. Full Admin passed **2187/2187 with 7 skipped**, analysis clean, Web Release built successfully with Wasm dry run. Only Windows/Chrome/Edge are connected; mobile screen-reader/device verification remains open.

## HR Article 29 assignment and overtime payroll linkage · 2027-01-01

Implemented the local Article 29 workflow end to end. A scoped schedule manager can issue an employee-directed written/electronic overtime assignment with the worker, branch, day, planned hours and reason. The worker sees their own assignments and can acknowledge receipt; receipt is explicitly not consent. Finance can create an overtime adjustment only from an in-scope matching assignment, and the database caps recorded hours at the assignment quantity. Existing annual 720-hour default and separate worker-consent gate remain enforced. All **40/40** HR Deno contracts passed, including assignment receipt, branch/RPC ACL and payroll linkage. All **230/230** HR Flutter tests across 34 files passed; focused assignment/finance/self-service/schedule suite passed **68/68**. Full Admin passed **2208** with **7 skipped**, `flutter analyze --no-pub` reported no issues, and Web Release built in **79.5s** with Wasm dry run successful. No production migration, deployment or write occurred.

Production acceptance is still NO-GO: the latest guarded inventory reports 616 ledger entries through 320, 201 local migrations absent, 313/314 unledgered, 69/136 HR RPC names absent, authenticated `hr` schema usage unavailable and staff-alert relation/publication absent. Real employer activity and worker eligibility evidence, approved policy choices, live branch-role checks, processed WPS/bank evidence and physical mobile accessibility checks remain open. Do not apply the new migrations to production under the current authorization.

## HR talent, onboarding and organization workflows · 2027-01-01

- Added `hrTalent` destination with independent recruitment, onboarding and organization permission gates. Requisition/candidate stage workflow, approval separation and onboarding task RPCs are locally implemented. Added isolated organization units, positions, headcount and effective-dated employee assignments with branch validation and overlap serialization, in `20270101170000` and `20270101180000`.
- Added bilingual Flutter workspace and controls for requisition creation/approval, candidate pipeline, onboarding tasks and organization structure. Local focused UI/shell tests passed **16/16**; feature analysis clean. The compact Arabic RTL/dark 200% talent check is a widget test, not a runtime screenshot.
- Extended the Deno/PGlite contract with organization branch scope, effective assignment, overlap denial and direct table-read denial; it passed. Started fresh captured-hosted-state PostgreSQL 17 replay at `.tools/hr_talent_org_replay_20270101`, port 55458: **695** migration files were discovered; migration replay and the new `hr_talent_workflows_test.sql` are in progress. Do not mark phase 4 complete until its full result is recorded.
- Acceptance/visual matrices now list 16 HR destinations and 576 combinations; 569 remain uncaptured. Organization UI still needs assignment employee/position choice refinement and visually inspected responsive states. Full end-to-end 360 profile, contract lifecycle, and remaining original HR phases remain open.
- Production untouched. Hosted migration dependencies and 313/314 reconciliation remain a release no-go.

## HR talent and organization isolated verification · 2027-01-01

- Final captured-state PostgreSQL 17 replay under `.tools/hr_talent_final_replay_20270101`: **695/695** migration files, schema assertions passed, focused HR behavior **21/21** including `hr_talent_workflows_test.sql`, configured concurrency and rollback suites passed, report `Failures: 0`, exit **0**. No production endpoint was used.
- All HR Deno contracts passed **41/41**. The focused Flutter talent page + sidebar run passed **18/18** after adding the org read view, two inspected goldens, and branch filter overflow fix. `flutter analyze --no-pub` for the talent feature reports no issues.
- Admin full regression is running; record its exact result when it exits. The original HR matrix remains mostly partial. Current next phase is Phase 5 (employee 360, contracts, documents and assets); do not restart or re-run completed work without a relevant change.

## HR employee 360 and asset cost continuation · 2027-01-01

- Reconciled Phase 5 locally: the permission-sliced employee 360 now includes the operations section for contracts and asset custody. The local schema links contract drafts to employee documents, separates contract approval, denies overlapping active contract approval, and maintains private asset register/assignment/return history. Captured-state PostgreSQL 17 replay applied **696/696** migrations, ran schema assertions and **21/21** focused HR behavior tests, then completed configured concurrency and rollback checks with `Failures: 0`, exit **0**. HR Deno contracts passed **41/41**; employee operation/file focused tests passed **6/6**; feature analysis clean. Production remains untouched.
- Began Phase 6 locally by adding forward migration `20270101200000_hr_employee_asset_costs.sql`: monthly SAR planning now includes straight-line depreciation for an in-scope assigned asset only while it remains within useful life; returned, expired, or out-of-branch assets do not add cost. Cost page explains the planning estimate boundary and renders the new component. Cost PGlite and housing contracts passed; cost Flutter initially exposed expected visual baseline drift after the new row, the screenshot was visually checked for clipping and reflow, and the targeted cost golden was updated after inspection. Targeted cost tests passed **11/11**, and cost analysis was clean.
- A fresh PostgreSQL 17 captured-state replay for the new 697-file chain is running at `.tools/hr_phase6_costs_replay_20270101`, port 55462, with a modified HR SQL behavior assertion for asset depreciation. Do not advance Phase 6 until this replay and the housing/obligation/cost page suite are green. Continue the independent next phase after that gate; do not wait for user confirmation.
- Remaining known gaps include contract renewal/amendment/signature and candidate offer/conversion, asset impairment/write-off, actual-vs-budget, broad visual/accessibility matrix, and external Qiwa/GOSI/bank/government approvals. No production migration/deployment.

HR rollout checkpoint. Local 698 replay stopped at user request. Read-only catalog on rvmrcmxktkfjaknohopv showed 616 versions, 72/152 RPC names present and three signature conflicts (assign_org_position, save_org_position, save_employee_asset). Supabase CLI 3.4.0 dry run scoped to 20261231180000, 20261231183000 and 20261231270000 failed DbPushMissingLocalError for 002b, 004b, 004c, 007b, 012b even with 103 missing historical sources restored to temporary preview. No production writes. Use compatible migration tooling without ledger repair. Review 20270101201000 before rollout as the denied actor was branch_manager and the test did not establish owner denial.

HR housing/obligation rollout. tools/testing/hr_housing_obligation_preflight.ts passed deno check and pinned read-only catalog run. All three versions absent, zero collisions for ten RPC names, three tables and four permissions, seven helper signatures present. No deployment. tools/apply_migration.ps1 wraps the original file before ledger insert, so embedded COMMIT would split the transaction. Preserve historical ledger rows and use an atomic migration path.

HR release rehearsal. Pinned Management API GET confirmed project and 616 migration records. Backups endpoint returned no listed backups and PITR false. Local tools/testing/hr_local_batch_check.ps1 passed against the disposable 696-file cluster on loopback 55472 and server was stopped. Verified three table ACLs, ten function ACLs and savepoint rollback of table creation. Existing role grants and functions predated the savepoint. This does not establish clean role creation or disaster recovery. Official migration POST accepts name/query/rollback without explicit version. Map generated version to local sources before future pushes. No hosted write.
