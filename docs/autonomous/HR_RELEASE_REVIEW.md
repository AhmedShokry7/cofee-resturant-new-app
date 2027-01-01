## Article 101 source correction · 2027-01-01

The prior local conclusion that Article 101 caps workplace presence at 11 hours was incorrect. HRSD's current Arabic Article 101 page states 12 hours; the November 2025 consolidated law PDF does not support the 11-hour reading. Forward migration 20270101161000_hr_article101_twelve_hour_presence_correction.sql restores schedule and actual-attendance audit thresholds to 720 minutes. Schedule forms and regression contracts are aligned. No production migration has been applied.

# HR release review

## HR reference data branch scope · 2027-01-01

`admin_hr_reference()` previously filtered branch names but formed its `departments` list from all employment rows. New local migration `20270101160000_hr_reference_department_branch_scope.sql` adds `hr.can_access_staff(e.staff_id)` to that aggregation. The branch-manager SQL regression now asserts the caller receives its own branch's department and not the other branch's value. Captured-hosted replay applied all **692** local migrations, passed schema assertions and **1/1** selected behavior test, plus the configured concurrency and rollback checks (**Failures: 0**); all **40/40** HR Deno contracts passed. Read-only hosted comparison confirms `admin_hr_reference()` is present with its expected signature but does not yet match this scoped local definition. Production is unchanged and remains NO-GO.

## Permission-aware dashboard entry · 2027-01-01

Roles that can access employee, attendance, schedule, leave, payroll, finance or obligation dashboard sections retain the HR dashboard shortcut. Cost, housing, compensation and settings readers continue to see their own authorized destinations without an empty dashboard entry. Focused shell/sidebar tests **30/30**, full Admin **2212 passed / 7 skipped**, `flutter analyze --no-pub` clean (**12.5s**), and Web Release built in **72.9s** with a successful Wasm dry run. No backend or production change.

## Per-worker obligations and housing date clarity · 2027-01-01

Obligation cards show localized dates and due-today/tomorrow/in-days/overdue text. Paid, verified and cancelled rows are excluded from urgency labels; date-only arithmetic is stable across DST. Housing cards label recurring rent due day, lease end/open-ended status, and localized occupancy start. Focused tests **28/28**. Both changed desktop goldens were visually inspected. No production mutation occurred.

## Latest complete local replay · 2027-01-01

After the Article 29 overtime assignment migrations were added, captured-state replay applied all **691** migrations in isolated PostgreSQL 17.12. Migration/schema assertions passed, all **23/23** selected HR/bundle behavior tests passed, and configured concurrency plus rollback checks completed with **Failures: 0** and exit **0**. Legacy HR SQL fixtures now configure work-hour policy before schedule publication; payroll fixtures record a current attendance review after final calculation and before approval. Follow-up 313, 314, six-case branch-scope and Article 29 assignment contracts all exited **0**.

Current worktree UI regression also passed: Admin **2208 passed / 7 skipped**, and `flutter analyze --no-pub` reported no issues in **103.2s**.
Admin Web Release built successfully in **78.7s** with a successful Wasm dry run.

Production remains **NO-GO**. Read-only inventory: project `rvmrcmxktkfjaknohopv`, PostgreSQL 17.12, 616 ledger rows through 320, 201 local migration versions absent, 136 HR RPC names with 69 absent. Migrations 313/314 remain unledgered despite matching current body/comment/ACL. The assignment/finance RPCs are local only. Branch identity, employer-specific policy, WPS/bank acceptance and physical mobile accessibility remain release gates. No production write or deployment occurred.

## Article 99 employee-specific daily-hour review · 2027-01-01

Local migrations `20270101151000_hr_article99_employee_work_hour_categories.sql` and `20270101152000_hr_article99_actual_work_audit.sql` add a reviewed 7/8/9-hour daily limit per employee. HR settings UI records the current job title, establishment activity, source reference, effective date and two review confirmations; it displays the recorded history and flags job-title changes for review. RPC access requires `hr.settings.manage`, `hr.employee.read`, authenticated execution and staff scope. The database refuses a policy save if a future published shift exceeds the requested limit. Schedule publication and the actual-work audit use the same dated limit; nonmatching/missing reviews fall back to the establishment Article 98 basis, and weekly policy stays capped at 48 hours. This captures employer review inputs but does not independently verify the establishment license, source, job-assignment history or legal conclusion. No company eligibility mapping has been entered.

The Article 99 PGlite contract checks default eight hours, seven/nine-hour choices, false confirmations, current job match, staff scope, future-shift preflight, changed-job fallback, audit and ACL. The actual-work audit contract checks the exact 9:00/9:01 boundary. All **39/39** HR contracts and **225/225** HR Flutter tests (33 files) passed. Full Admin passed **2203 with 7 skipped**; analysis found no issues (**65.3s**); Web Release built successfully (**77.4s**, Wasm dry run succeeded). No production migration or write occurred.

## Historical Article 101 correction, superseded after source re-check · 2027-01-01

This historical entry recorded an incorrect interpretation. HRSD current Arabic Article 101 states a 12-hour workplace-presence ceiling. Migration `20270101150000` temporarily encoded an 11-hour limit and is corrected by forward migration `20270101161000`; do not use this older test result as current policy evidence. The prior claims about 660 minutes and the 11-hour rollout gate describe superseded local code only. The existing five-consecutive-work-hour break rule, 30-minute break minimum and 24-hour weekly-rest rule remain separate. The schedule and actual-attendance PGlite contracts passed, schedule UI passed **19/19**, and all **38/38** HR contracts passed.

The official NCAR consolidated Labor Law reproduces Article 99's Ministerial Decision **1/836** (9/9/1427H), which expressly lists work in cafes for the nine-hour daily category. This corrects secondary copies that misstate its number. HRSD's November 2025 amended-law PDF retains Article 99 but omits this historical decision text from its body; no repeal was identified in the official consolidated source checked. The establishment license activity and individual employee job/assignment still require verification, so the nine-hour category is not blanket-enabled. Sources: [HRSD November 2025 Labor Law PDF](https://www.hrsd.gov.sa/sites/default/files/2025-11/labor-law.pdf), [NCAR official consolidated Labor Law and Decision 1/836](https://ncar.gov.sa/api/index.php/resource/eyJpdiI6IlJlTy9JdUpFcWUybG9BLzlKQ0luTEE9PSIsInZhbHVlIjoiL3lZK0l5M3JVVTZQNlF1WUp3bWswdz09IiwibWFjIjoiNTY3NTFlOTQ5ZGIxMGQ5ODVmN2M4ZmZiNzg5YmRmZTJiOTczNWFmYTdlODQ5ZDkwZTRmOGY5ZDUyY2YyNGZhMCIsInRhZyI6IiJ9/Documents/PrintedAttachPath).

## HR worker self-consent and final local verification · 2027-01-01

Local migrations `20270101142000` and `20270101143000` complete the overtime evidence path. A worker can view their own annual use, explicitly accept possible overtime above 720 hours, and append a withdrawal that applies to future assignments. The manager adjustment stores the exact employee event or active employee-linked document; the trigger reserves positive hours under a worker/year lock and rechecks the consent at adjustment creation/approval. The event table denies direct client access and update/delete; authenticated RPCs derive the worker from the current session.

The employee Overtime tab explains the consequence and withdrawal scope before recording consent. Focused finance/self-service UI and repository tests passed **44/44**; both overtime consent PGlite contracts passed; all **38/38** HR contracts passed. Full Admin passed **2201/2201 with 7 skipped**. `flutter analyze --no-pub` found no issues (**61.6s**); `flutter build web --release --no-pub` built successfully (**74.6s**, Wasm dry run succeeded). The seven skips include development-project integration cases; no production credentials were used.

Fresh guarded read-only production preflight confirms `rvmrcmxktkfjaknohopv`, PostgreSQL 17.12, ledger **616 through 320**, **122** local HR RPC names, **64 present / 58 missing**, no argument-signature mismatches, and **54/63** normalized body matches. Migrations 313/314 remain absent from the ledger, although their current bodies, comments/side effects and ACLs match; **196 local migration versions** remain absent. The new consent migrations/RPCs are not deployed. No production writes, ledger repairs or function deployment occurred.

The consent event shows which authenticated account acted and when. It does not establish independent identity verification, absence of pressure, or legal applicability for the worker's role and assignment. Keep worker/legal review, employer policy, live branch-role verification, external bank/WPS/Mudad acceptance and production migration reconciliation as release gates.

## HR Article 99 source check · 2027-01-01

The official NCAR consolidated Labor Law reproduces Article 99's Ministerial Decision 1/836 dated 9/9/1427H and lists work in cafes among the nine-hour daily categories. HRSD's November 2025 amended-law PDF retains Article 99 but does not reproduce the decision in its body. The old source gap is resolved, while license activity and employee/job applicability remain review gates; no blanket exception is enabled. See the newer correction above.

## HR payroll attendance approval review · 2027-01-01

Local migration `20270101140000_hr_payroll_attendance_review.sql` keeps append-only payroll attendance review records with reviewer, timestamp, required note and a fingerprint of the canonical month snapshot. The payroll-run trigger requires the latest snapshot to match when a run transitions to approved; attendance or schedule changes invalidate it. The manager recording a review needs `hr.payroll.manage` and all-branch scope. An independent approver can inspect status under `hr.payroll.approve`; trigger calculation uses the same private canonical snapshot helper, not manager permissions. No anonymous or direct table access is granted.

Admin payroll preview shows current/stale/unreviewed status, manager-only note recording, and explains why an independent approver cannot proceed without a current review. The flow does not decide overtime eligibility or pay. The review contract and all **34/34** HR PGlite contracts passed; payroll page **18/18**; full Admin **2195 passed / 7 skipped**; full analysis clean (**10.0s**); Web Release built (**73.6s**, Wasm dry run succeeded). Local only, not deployed.

Latest guarded read-only live preflight: 616 ledger rows through 320; 118 HR RPC names with 64 present/54 missing; 63/63 available signatures match, 54/63 normalized bodies match; 193 local migration versions absent. Migrations 313/314 are still unledgered. No production writes or deployment.

## HR monthly payroll attendance cross-check · 2027-01-01

Local migration `20270101130000_hr_payroll_attendance_hours.sql` adds a read-only monthly report for users with `hr.payroll.manage` and all-branch scope. It splits closed attendance at local midnight, subtracts completed actual break intervals, returns actual and scheduled minutes per active non-terminated employee, and reports open attendance sessions even when they started before the selected month. The Admin preview displays actual/scheduled hours per employee and warns that open sessions are excluded from closed-hour totals. It does not determine overtime eligibility or add overtime wages.

The contract passed for cross-midnight sessions, break subtraction, scheduled metric, stale open session, payroll/manage and all-branch guards, and anonymous ACL. Payroll UI passed **16/16**, with a compact Arabic regression. All HR PGlite contracts passed **33/33**; full Admin passed **2193 with 7 skipped**; full analysis reported no issues (**91.0s**); Web Release built successfully (**75.6s**, Wasm dry run succeeded). The function/migration remain local.

Latest guarded read-only production inventory: 116 HR RPC names, 64 present and 52 absent; 63/63 available local argument signatures match, and 54/63 normalized bodies match. The live ledger remains 616 through 320; **192** local migrations are absent. Versions 313/314 are still unledgered but current local/live bodies, side effects/comments and ACLs match. No write or deployment.

## HR Article 98 scheduled-hours baseline · 2027-01-01

Added `20270101110000_hr_standard_schedule_hours.sql` and a bilingual HR settings workflow. The establishment chooses daily or weekly, supplies a source reference and a non-future effective date. Until that policy exists, published schedules are rejected. The trigger totals actual scheduled minutes after breaks independently per employee, limits the selected basis to 8/day or 48/week in the configured business timezone, rejects local day/week and policy-effective-date boundary crossings, and is serialized against policy updates. Saving a basis first checks affected existing published schedules. This is a planned-schedule guard, not proof that actual punches or payroll are within limits.

PGlite verifies missing setup, existing published-schedule preflight, employee-isolated totals, both daily/weekly caps, cross-boundary rejection, setting permission, authenticated-only RPC execution and denied anonymous execution. Flutter settings page/cubit tests pass. Full Admin passed **2189 with 7 skipped**, the complete HR PGlite contract set passed **31/31**, final Admin analysis reported no issues (**36.4s**), and Web Release built (**73.1s**, Wasm dry run succeeded). Source: [HRSD Labor Law Articles 98–100](https://www.hrsd.gov.sa/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87).

Article 99 authorized job/category exceptions and Article 105/106 exception application are not automatically enabled. Actual-hours audit and payroll reconciliation remain open. Production was not changed.

## HR RPC and shared navigation final local check · 2027-01-01

The guarded preflight source was inspected: its only database transaction is `BEGIN READ ONLY`, followed by catalog reads and `ROLLBACK`. A fresh run against the pinned `rvmrcmxktkfjaknohopv` still reports PostgreSQL 17.12, ledger 616 through 320, 188 absent local migration versions, 112 app RPC names with 64 present and 48 absent, exact argument-type parity for all 63 present names having local definitions, and 54/63 normalized function bodies matching. It reads catalog metadata/function definitions only and does not read employee rows or write production.

The shared wide sidebar now announces one labeled button and its selected state. Compact/wide semantic and keyboard tests passed 12/12. Full Admin tests passed **2187 with 7 skipped**, `flutter analyze --no-pub` reported no issues, and the Admin Web Release build passed with Wasm dry run. Physical assistive-technology verification is unavailable on the connected Windows/Chrome/Edge targets. Production remains **NO-GO**; no HR migration, deployment, ledger edit or production write was performed.

The final legal-gate review confirmed Articles 105 and 106 are stored as evidence but do not automatically disable schedule guards. HRSD's current Labor Law text limits Article 105 accumulation to qualifying remote, continuous work with worker agreement and Ministry approval, up to eight weeks, counted using arrival/return at the nearest transport city. Article 106 covers four listed situations, exempts the specified normal-hour/rest provisions, caps actual time at ten hours/day and sixty hours/week, and limits annual inventory work to thirty days/year; its implementing regulation sets a 27-hour/year overtime default unless the worker consents. Automatic schedule waivers must remain gated until the establishment's operating cases, evidence/work orders, worker consent, Ministry approvals and exact payroll overtime treatment are confirmed. The relevant source text is [HRSD Labor Law Articles 104–107](https://www.hrsd.gov.sa/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87) and [HRSD Implementing Regulations Articles 22–23](https://www.hrsd.gov.sa/sites/default/files/2023-02/The%20Implementing%20Regulations%20of%20Labor%20Law%20and%20its%20Annexes.pdf).

## HR large-text card header and contrast continuation · 2027-01-01

At 200% text scale, a self-service card heading was clipped to a narrow strip because the shared section-card header reserved width for its trailing status badge. The shared card now stacks its count/actions below the title at large text scales and exposes the title as a semantic header. The self-service 200% contrast and touch-target guideline test now passes. The complete HR Flutter suite passed **209/209**, all **30/30** HR SQL contract scripts passed, complete Admin passed **2185 with 7 skipped**, full Admin analysis found no issues (**4.7s**), and the Web Release build passed in **77.7s** with a successful Wasm dry run. This remains widget-level evidence; TalkBack/VoiceOver and physical-device checks remain open.
## HR 313/314 final read-only reconciliation · 2027-01-01

The guarded read-only preflight revalidated project `rvmrcmxktkfjaknohopv` on PostgreSQL 17.12: 616 ledger rows through version 320; migrations 313 and 314 are both absent. Migration 313 function bodies, side effects/comments and authenticated-only ACLs match. Migration 314 function body hash, exact live function comment and authenticated-only ACL match after its local migration/comment contract was aligned to the observed live text. Neither ledger row was changed; no production writes occurred. The current 188 local-version gap and 48 absent RPCs remain, so production stays NO-GO.

Permissioned local checks passed: migration 313 active/inactive branch, pending-only and ACL cases; migration 314 transformation, missing-data and exact comment assertions; staff branch scope **6/6**. `git diff --check` passed on the scoped migration, test and documentation edits.

## HR permission-aware navigation continuation · 2027-01-01

The shell/sidebar suite passed **28/28**. Its end-to-end route checks prove
that each of `hr.obligation.read`, `hr.cost.read` and `hr.housing.read` can
enter the dashboard through the More catalogue and open its own read-only
screen; the payroll destination remains hidden. Fresh complete HR local
verification passed **30/30** PGlite contract scripts, **207/207** Flutter
tests across 33 files and full Admin analysis with no issues (**49.4s**).
These tests do not authenticate against production or verify real branch-role
assignments. Production remains NO-GO under the migration/RPC and authorization
gates below.

## HR large-text responsive UX continuation · 2027-01-01

The compact RTL matrix now runs selected page layout and contrast checks at
200%, alongside the existing Arabic/English/theme/desktop golden coverage.
The 200% pass exposed overflows in attendance, finance and offboarding, narrow
dialog controls, and a self-service status badge whose label needed a darker
foreground. Added whole-page scrolling layouts for the expanded attendance,
finance and offboarding headers; made dialog forms adapt to viewport width;
expanded long dropdown fields; stacked finance/WPS actions; and made payroll
run details one scrollable list. The employee WPS form has direct Arabic RTL
200% coverage. A 200% self-service contrast check exposed a clipped section
heading beside its status badge. The shared card header now stacks its title
and trailing accessories at large text scales, and the 200% contrast guideline
passes. Fresh HR tests passed **209/209**; full Admin passed **2185/2185 with
7 skipped**; `flutter analyze --no-pub` reported no issues in **4.7s**. No
production operation occurred.
Physical screen-reader/keyboard and device checks remain open.

## HR cost currency continuation · 2027-01-01
The employee cost screen now labels salary and allowances using their stored currency. Housing rent and renewal reserves remain SAR; foreign-currency monthly totals stay unavailable. The focused cost-page suite passed **11/11**, including English USD and compact Arabic RTL at 200%, contrast/tap/semantic checks and the reviewed desktop English/light golden update. The full HR UI suite passed **207/207 across 33 files**. Full Admin analysis reported no issues in **4.2s**.

## HR dashboard permission continuation · 2027-01-01
A separate permission review confirmed the hr.employee.read headcount gate survives the later 20261231210800 dashboard wrapper. Its updated PGlite contract proves the unprivileged headcount is null while self-service attendance remains available, and an out-of-scope branch is rejected. The page inventory now includes the obligation, cost and housing dashboard entry permissions. All **30/30** HR SQL contracts pass; production identity and branch checks remain open.

## Payroll migration continuation · 2027-01-01

The 313/314 local contracts and staff branch-scope contract pass. Corrected
1950, 2010, 2020 and 2040 to handle the 314-era legacy preview implementation;
the five-day cashier-loss limit now accumulates per employee/run and does not
claim blocked items. Focused deduction-cap, written-consent and worker-appeal
contracts pass, as do all **30/30** HR PGlite contracts, including employee
nested branch metadata scope.

The end-to-end payroll workflow SQL test passed on isolated PostgreSQL 17.12
after its synthetic shift was given the required 30-minute break and its
manual deductions were linked to active employee-specific written consent
within the 50% aggregate cap. The fixture transaction rolled back.

A captured-state migration replay applied the HR chain through
`20261231284000_hr_article106_exception_evidence.sql`, including 313/314 and
the corrected payroll chain, but this is not a clean full replay. Seven
unrelated migrations were explicitly skipped by a temporary runner because
the captured isolated database lacks unrelated cart, cron, design, tax and
ZATCA prerequisites. Its aggregate migration-ledger assertion reported a
failure for the excluded migrations. The payroll workflow SQL was then run
directly against that isolated database and passed. Do not treat the replay
as a production compatibility certification.

The guarded live inventory is unchanged: 616 migration rows through version
320, 188 local versions absent, and 48/112 direct HR RPC names absent. Live
313/314 ledger reconciliation and exact function comment parity remain open.
No production DDL, data, grant, ledger mutation or deployment occurred.
Production release remains **NO-GO**.

Fresh Admin HR UI verification passed **205/205** tests across 33 files, and
full `flutter analyze --no-pub` reported no issues in **47.4s**. A guarded
read-only RPC preflight repeated the same target/counts: 64/112 present,
48/112 absent, exact type match for all 63 local signatures available for
present RPCs, authenticated-only execution for every matched function, and
54/63 normalized bodies matching after the preflight began applying exact
dynamic forward-migration replacements. That resolves the apparent employee
directory body difference: local migration 20261221150000 already filters
nested branch and role metadata, and a new PGlite contract verifies manager,
shared-employee, all-branch and self-service behavior. Migration 20270101091000 now matches the remote leave-type default-preservation behavior and audits every policy field before/after; its local contract passes. Nine body differences remain, mostly RPC implementations from unledgered local migrations. A dedicated cost-planning contract also passes for selected/all-branch visibility, SAR salary plus rent and renewal reserve, non-SAR incomplete totals, permission denial and authenticated-only ACL. This catalog check does not prove behavior for actual production branch assignments.

## Historical HR RPC semantic reconciliation · 2027-01-01

Follow-up on the three normalized body differences whose latest local SQL
source is ledgered found that the live versions are more conservative in
several specific cases. `admin_hr_employees` filters nested branch and role
arrays through `identity.can_manage_branch(sr.branch_id)` twice, while local
212 does not add those nested checks. This comparison found no branch leak;
the catalog/body check still does not exercise actual live role assignments.
`admin_hr_save_leave_type` preserves an existing annual-day default if the
argument is omitted, whereas local 212 assigns the omitted null. The live
`admin_hr_generate_payroll` candidate query excludes a null-hire-date employee
terminated before the pay period. Local SQL puts that record into the loop,
but `hr.payroll_period_compensation` returns `not_employed` and generation
skips it. The workflow SQL fixture now asserts that this exact null-hire,
pre-period termination case produces no statement. PostgreSQL 17 binaries are
available under `.tools/postgresql17/bin`; the isolated full replay was
attempted twice. The clean-install run stopped at
`20261208115335_notification_error_redaction_forward.sql` because expected
captured-hosted service-role grants were absent. Re-running with the replay's
captured-hosted fixture passed that migration. The next failure exposed a
chain conflict: `20261223130000_restore_role_permission_grant_guard_live_definition.sql`
rejected the hardened definition installed by preceding local migration
`23114000`. I updated its preflight to accept either the inspected legacy
markers or the complete already-guarded form; replay then passed `23130000`.
Replay currently stops at
`20261223172306_support_automatic_bundle_prices_in_carts.sql` because its
captured function fingerprint does not match after preceding cart changes.
This is before HR migrations, so the modified payroll workflow has not run.
Existing PGlite contracts do not substitute for it. No statement-level
discrepancy is established by source review.

These findings refine the earlier body-difference classification; they do not
resolve the eight differing RPCs sourced from migrations missing in the
ledger, the 48 missing RPC names, or branch behavior for real users. Exact
argument types match for the 63 present functions with local definitions,
but named-argument and result-shape parity have not been proven. No DDL,
grants, ledger changes, or production writes were made. Production remains
NO-GO pending complete dependency and authorization reconciliation.

## Attendance and finance accessibility continuation · 2026-12-31

Added compact Arabic RTL accessibility-guideline coverage to attendance and
finance. Attendance exposed low-contrast page/filter descriptions and four
controls below 48 dp; their text now meets the contrast target and the create,
date-range, branch-filter and clear-filter actions reach 48 dp. Toolbar and
filter widgets gained opt-in target sizing while retaining their prior
defaults. Finance exposed low-contrast subtitle and summary labels plus a
short filter target; those labels now use a higher-contrast color and the
filter target is 48 dp. The shared metric card gained an optional label-color
override with its existing default retained.

The attendance and finance guideline tests now pass for text contrast,
Android target size and labeled controls. All **162/162** HR Flutter tests
passed, the shared component golden suites passed **15/15**, full Admin
analysis reported no issues, and Admin eeb Release built in **232.0 seconds**
with the easm dry run successful. The payroll, obligations, schedule,
attendance and finance screens now have compact RTL accessibility checks.
Visual snapshots for attendance/finance and other HR pages, plus device
screen-reader/keyboard checks, remain open. No migration or deployment
occurred.

## Branch-scoped obligation due summary · 2026-12-31

Added local RPC `admin_hr_obligation_dashboard` to return overdue and
next-30-day unpaid obligation counts using the configured business timezone.
The function requires `hr.obligation.read`, verifies selected branch access,
and scopes workers through `hr.can_access_staff` plus branch membership. Its
ACL is authenticated-only. The Admin dashboard displays overdue counts in red
and upcoming counts in warning color; each opens the existing obligations
screen with the selected branch. ehen the user lacks obligation-read access,
the dashboard omits these metrics entirely. These are in-app dashboard
reminders on load/refresh; no background delivery or push is configured.

The PGlite contract verifies date windows, unpaid statuses, all-branch and
selected-branch counts, out-of-scope denial, permission denial and RPC ACL.
All **22/22** HR PGlite contracts and **160/160** HR Flutter tests passed;
dashboard tests also passed **15/15** with updated desktop English, desktop
Arabic dark and compact Arabic RTL goldens reviewed. Full Admin analysis had no
issues and Admin eeb Release built in **123.5 seconds** with the easm dry run
successful. The local migration remains unapplied. Background staff alerts,
other HR screens' full visual/accessibility coverage and live branch checks
remain open.

## Payroll accessibility refinement · 2026-12-31

Added a compact Arabic RTL accessibility-guideline test for the payroll page.
It initially found the page subtitle at **3.15:1**, below the **4.5:1** target
for normal text. The subtitle now uses the higher-contrast HR dashboard color
for both themes. The focused guideline test passes for text contrast, Android
touch targets and labeled controls. Full payroll page tests passed **13/13**;
targeted Dart analysis reported no issues and `git diff --check` passed. The
The weekly-rest dashboard/schedule slice passed **24/24**. All **22/22** HR
PGlite contracts passed, and the full HR Flutter suite passed **158/158**
after the refinements. Payroll, obligations and schedules now have compact RTL
accessibility checks for contrast, Android target size and labeled controls.
Other HR pages still need their own contrast/touch-target matrix and rendered
visual inspection. No migration, deployment, bank operation or live write
occurred.
The complete Admin analysis reported no issues, and Admin eeb Release built in
**107.6 seconds** with the easm dry run successful.

## Latest continuation and read-only reconciliation · 2026-12-31

## Dashboard visual and accessibility pass · 2026-12-31

Rendered and inspected the HR dashboard at **1280×900 / DPR 1 / English / light / 100%**, **390×844 / DPR 1 / Arabic RTL / light / 150%**, and **1280×900 / DPR 1 / Arabic RTL / dark / 100%**. The compact capture exposed the employee-total label overflowing the chart hole; it now wraps into two centered lines. HR dashboard headings and section subtitles use a higher contrast foreground in both themes. Dashboard filter, chart legend, and bar actions have 48 px minimum targets. Added stable visual baselines at `app/admin_app/test/goldens/hr_dashboard_desktop_en_light.png`, `hr_dashboard_compact_ar_rtl_150.png`, and `hr_dashboard_desktop_ar_dark.png`.

Flutter's text contrast, Android tap-target and labeled-tap-target guidelines pass for the dashboard in light and dark themes. The full HR Flutter suite passed **155/155** tests, the shared admin filter/golden suites passed **21/21**, full Admin analysis reported no issues, and the final Admin eeb Release built successfully (easm dry run passed; build 123.8 seconds). The dashboard matrix is covered; the exhaustive visual matrix for every HR page, other enlarged-text/theme combinations and real-device TalkBack/VoiceOver/keyboard checks remain open. No database write or deployment occurred.

The HR notification-routing review found that the existing `engagement.notifications` inbox is customer-only (`identity.profiles` FK), while staff are deliberately separate in `identity.staff_members`. It is not a safe staff-alert route. Proactive weekly-rest alerts therefore need a staff-scoped inbox/outbox plus an authenticated branch-filtered read/ack flow (and delivery channel policy) before routing employee/week details. The current dashboard's on-demand audit remains the only HR surface for these items.

Current local HR verification: **22/22** PGlite contracts and **31/31** Flutter HR test files passed in an isolated validation copy; full Admin `flutter analyze --no-pub` passed with no issues; `flutter build web --release --no-pub` passed, including its easm dry run; targeted format check is clean. Isolation avoided a eindows native-asset DLL held by a concurrent native-inference test. Migration `20261231210900` adds scoped, durable weekly-rest review notes, the dashboard surfaces unreviewed weekly-rest items, and the obligations page can plan a separate renewal cycle from the actual payment date and requires a new fee estimate. No production migration or deployment occurred.

The latest read-only preflight verified target `rvmrcmxktkfjaknohopv`, PostgreSQL **17.12**, **616** migration ledger rows through version `320`, and **181** local migration files absent from the ledger. Ledger entries for `313` and `314` are still absent. Both live 313 function bodies, its attendance table/function comments, and the updated permission description match local. The live 314 payroll-preview definition has the expected missing-employment guard and expected function-body hash, but its function comment differs from the local migration. Therefore 314 is not fully reconciled either. Checked RPCs are owned by `postgres`, executable by `authenticated`, and unavailable to `anon`. No database write occurred. The local HR migrations remain unreconciled and unapplied.

Remaining gates: official work-calendar based Article 91 deadline handling and auditable external notice delivery; approved statutory exceptions; proactive weekly-rest notification routing; independent break-freedom evidence; bank-accepted ePS plus processed-file/Mudad workflow; complete visual/accessibility review; live synthetic branch identity checks; and safe isolated migration reconciliation.

## ePS bank instruction export · 2026-12-31

Added local migration `20261231210200_hr_wps_standard_file_export.sql`. A ePS-specific export RPC now requires payroll read plus `hr.payroll.wps.export`, all-branch scope, complete employee banking/ID profiles, SAR statements, and an approved unpaid run. It creates one file reference per run, uses official tagged TAB-delimited fields and CRLF rows, validates the header total against net transactions, and returns the same encrypted snapshot for a retry after a cancelled/failed save. It is audited by run/reference/hash. It does not mark payroll paid or claim bank/Mudad completion.

The payroll dialog separates readiness from “Prepare bank file”; it asks for a unique 1–16 character reference and Gregorian value date, downloads a `.txt`, and explains that the bank must process/certify it before Mudad submission. Both establishment and worker profile forms validate the required four-letter SARIE destination/bank code before sending it to the server. The implementation follows the [HRSD ePS technical specification](https://www.hrsd.gov.sa/sites/default/files/2017-06/ePS%20eages%20File%20Technical%20Specification.pdf) for tags, TAB values, SAR, decimal-comma amounts, totals, and unique file references. The establishment's bank must confirm accepted employer input details and transport convention; this is not a bank integration and no signed bank output is produced.

The ePS PGlite contract passed field/totals/TAB/CRLF checks, original-content retry even after a payment profile changes, duplicate reference rejection, all-branch enforcement, dedicated permission enforcement, unpaid approved status, and profile validation. The Flutter test rejects incomplete SARIE codes in both profile dialogs before invoking save. No deployment or live bank/Mudad test occurred. A run retains one immutable file snapshot; a correction needs a separately reconciled replacement process.

## eeekly rest scheduling guard · 2026-12-31

The current [HRSD consolidated Arabic Labour Law (November 2025)](https://prod.hrsd.gov.sa/sites/default/files/2025-11/labor-law.pdf#page=34), Articles 101–104, requires a break of at least 30 minutes before more than five consecutive work hours, caps workplace presence at 12 hours/day (migration 20270101161000 corrects the earlier local 11-hour interpretation), says breaks are outside actual work and workers are not under employer authority or required to stay, and provides one paid weekly rest day lasting at least 24 consecutive hours. Friday is the default; an employer may substitute another day for some workers after notifying the Labor Office and enabling religious duties. Note: the English BOE PDF mirror currently renders Article 104 as two days, while the current official Arabic consolidated text states one day with the 24-hour minimum. This implementation follows the Arabic text and keeps legal review of the translation discrepancy on the release checklist. Migration `20261231210400_hr_weekly_rest_interval_guard.sql` supersedes the earlier date-count implementation in `20261231210300`: it merges published schedules and recorded attendance into intervals, then requires an actual 24-hour uncovered gap in each affected local week. This allows work on all seven dates if intervals still provide the required gap, and rejects seven dates without one. The Arabic/English UI explains the elapsed-time rule. The PGlite contract covers both boundary cases, attendance inclusion, six-day schedules and drafts.

The guard checks local calendar weeks, does not model Article 105 accumulated rest (which requires agreement and Ministry approval), Article 106 emergency/seasonal exceptions, or evidence of notice when substituting Friday. Migration `20261231210500_hr_weekly_rest_actual_audit.sql` adds a read-only audit of completed attendance weeks with no 24-hour gap. It includes open sessions clipped to the completed week and checks the last completed week on the default schedule-page range. Migration `20261231210900_hr_weekly_rest_review_acknowledgement.sql` adds one durable, audited review record per employee/week, requires schedule or attendance management permission and staff scope, and returns the review status with the audit item. The schedule page lets a manager add a review note and displays who reviewed it. Review acknowledgement is not a legal finding. The audit and review list remain on-demand when the schedule page loads; proactive notification routing and legally approved exceptions remain open. Related current contracts passed **3/3**; latest full verification passed **22/22** HR PGlite contracts and **31/31** HR Flutter test files; focused and full Admin analysis and Admin eeb release build passed. No production migration or deployment occurred.

## Article 101 scheduled break intervals · 2026-12-31

The [current HRSD Labor Law text](https://prod.hrsd.gov.sa/sites/default/files/2025-11/labor-law.pdf#page=34) requires a break of at least 30 minutes before work exceeds five consecutive hours and caps workplace presence at 12 hours per day (migration 20270101161000 corrects the earlier local 11-hour interpretation). Article 102 states that breaks are excluded from actual working time and the worker is outside employer authority and need not remain at the workplace during them. Migration `20261231210600_hr_schedule_break_interval_plan.sql` stores explicit `break_segments` for every work schedule, derives interval offsets from shift start and total break duration, backfills existing non-cancelled shifts, and returns the plan through the schedule list RPC. For long shifts it creates multiple intervals. Each required interval is at least 30 minutes, and no planned continuous work block exceeds five hours. UI schedule rows show the exact local times, and editors explain automatic placement. UI checks now calculate minimum break totals from actual work duration after breaks rather than gross span.

The PGlite contract verifies 5-, 6-, 10-, 10.5- and 12-hour cases, the exact 12-hour fixture, longer first-break offset arithmetic, insufficient totals, over-12-hour denial, existing-row backfill, schedule RPC output and authenticated-only RPC ACL. Migration `20261231210700_hr_actual_break_compliance_audit.sql` adds a read-only audit over completed sessions for missing, short, late or incomplete breaks, continuous work beyond five hours and presence over twelve hours. Migration `20261231210800_hr_actual_break_segments.sql` stores ordered actual intervals, backfills the prior single interval, calculates all unpaid break minutes for attendance and payroll, and returns each interval to employee and administrator views. On completion the worker may report whether they were free from work direction; an older client with no answer remains explicitly unverified. The audit distinguishes unverified and negative reports. The report is evidence of the worker's response, not independent proof of actual freedom. SQL contracts passed **21/21**; all **29/29** HR Flutter test files passed; attendance UI passed **5/5**, self-service passed **15/15**, focused and full Admin analysis reported no issues, and the Admin eeb release build passed. Article 103 minister-approved continuous-work exceptions are not modeled. Proactive routing/deduplication, review acknowledgement and legally approved exceptions remain open. No deployment occurred.

## Current court refund stage · 2026-12-31

This is the latest checkpoint and supersedes older continuation totals below. All **17** HR PGlite contracts passed, the complete Admin HR Flutter suite passed **134/134** across 29 files, scoped HR analysis reported no issues, and the Admin web release build passed.

At this historical preflight checkpoint, project `rvmrcmxktkfjaknohopv` had PostgreSQL 17.12, **616** ledger rows through `320`, and **170** local migration files absent from the ledger. Versions `313` and `314` were absent from history. Both live 313 attendance function bodies matched the local source; live 314 payroll preview had the intended missing-employment guard. The checked RPCs were owned by `postgres`, executable by `authenticated`, and not executable by `anon`. No remote write occurred. The duplicate `20261231210000` HR/product migration version was resolved locally; the HR receipt migration now uses `20261231210100`. The newest preflight recorded above additionally compared side effects and found the 314 function comment still differs from local.

Migration `20261231205000_hr_article91_court_refunds.sql` records one employee-linked Labor Court outcome per Article 91 cashier deduction. The server derives the amount previously withheld from paid payroll line items, calculates any refund as the excess over the court award, and gives a due date seven calendar days after the judgment date. Refund transfers are entered as partial or final payments only with an active proof document in that employee's file. A paid deduction lacking its source-linked payroll line fails closed and requires reconciliation. Payroll approval and payment recheck the court-award ceiling, locking the related adjustment against a simultaneous court update. Employee self-service shows the award, refund due/paid and deadline; finance can register the ruling and receipt.

This tracks operator-entered judgments and externally completed bank transfers; it does not file a court case, validate the judgment's authenticity, or initiate a transfer. The 15-working-day worker/employer grievance window still lacks delivery evidence and official workday-calendar computation. The complete Article 91 contract passed self-scope/payroll hold, court award cap, seven-day refund balance, payment-proof and ACL checks. Focused finance, employee self-service and employee-document tests passed; the HR suite passed 134/134.

Migration `20261231210100_hr_article91_worker_notice_acknowledgement.sql` exposes only the current employee's notices and records an idempotent, audited receipt time. The linked damage deduction RPC returns its discrepancy ID so self-service can map each notice to the right case. The card shows the branch and recorded evidence summary, and states receipt does not mean agreement or acceptance of liability. The focused contract passed self-scope, mapping, repeat-write, cross-employee denial and ACL checks; all 17 HR SQL contracts and 134 Flutter tests passed, and scoped analysis is clean. This does not prove external delivery or compute the 15-working-day deadline.

The release build passed. The regex design-token ratchet passed; the AST ratchet's fixture tests passed, but its whole-tree scan fails before reaching the HR files because it cannot parse the untracked `features/admin_assistant/local/store.dart` (`Unsupported operation: '-' in analyzeQuote`). HR layout was exercised in the compact Arabic/RTL test. The exhaustive screen/theme/scale matrix is still pending.

## Latest continuation checkpoint · 2026-12-31

This checkpoint supersedes older test totals and pending-version counts in this file. All **17** current `hr_*_contract.ts` PGlite contracts passed. The complete Admin HR Flutter regression passed **130/130** tests across 29 files. Scoped HR analysis reported no issues. `flutter build web --release` passed, including its easm dry run.

Migration `20261231204000_hr_worker_damage_appeals.sql` adds self-scoped employee filing and withdrawal for cashier-damage deductions, independent employer review, and payroll hold while an appeal is pending. Preview output identifies the hold. The UI explains that internal appeal is not a Labor Court filing. The appeal contract and focused UI tests passed. It does not record a court judgment, calculate the official 15-working-day window, or trigger/reconcile the statutory seven-day refund; those remain open legal workflow requirements.

The latest read-only preflight identifies `rvmrcmxktkfjaknohopv`, PostgreSQL 17.12, 616 migration ledger rows through version 320, and **165** local versions absent from that ledger. Versions 313 and 314 remain absent from the ledger. New `hr_migration_313_contract.ts` executes migration 313 against a scoped synthetic PGlite schema and verifies active managed-branch listing, denial for an out-of-scope employee, and that an allowed attendance request stays pending without inserting a session. `hr_migration_314_contract.ts` passes the old-definition transformation; the read-only remote function comparison remains described below. No production mutation occurred. Local tests are not live identity or production schema verification.

The official [HRSD Labor Law page](https://www.hrsd.gov.sa/en/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87) confirms Article 91's worker-fault/instruction-violation requirement, exclusion of third-party fault and force majeure, five-day-wage monthly cap, 15-working-day grievance window, and refund within seven days of a Labor Court award. The new evidence and internal appeal implementation covers employer-side record keeping and payroll pause only; notice delivery, official calendar calculation, court adjudication and refund execution remain unimplemented.

## Employee obligations implementation

The local migration `20261231180000_hr_employee_obligations.sql` adds an employee obligation ledger for residency permits, work permits, insurance, health certificates, contracts and related due dates. It stores expected, invoice-confirmed and paid amounts separately. Paid entries require a payment date and amount. A verified entry additionally requires a document belonging to the same employee. RPCs restrict reads and writes to authorized staff scope and manageable active branches. The Admin page shows upcoming 30- and 90-day commitments and allows managers to record and update them. Staff without manage permission can read only their allowed branch records. Article 40 cost categories cover recruitment, Iqama/work permits and renewals, employer-caused delay fines, profession change, service transfer, exit/re-entry and the return ticket after employment for applicable non-Saudi workers. The form visibly assigns those costs to the employer and the database rejects a review-only payer for them. This metadata does not authorize wage deductions; no government fee is hardcoded.

Local verification passed the obligation migration in PGlite, including role grants, branch-scoped staff selection, and six read/write cases. The new page and navigation passed focused Flutter tests, narrow RTL rendering, design-token tests and scoped static analysis. The migration has not been applied remotely. Current cost totals use confirmed invoice amounts when available and expected amounts otherwise. They exclude paid, verified and cancelled entries.

## Current result

The payroll export change is local. A separate `hr.payroll.export` permission is inserted, granted to the existing `manager` role, and available to `owner` through the established owner permission rule. The export RPC checks that permission and calls the existing payroll detail RPC, which requires `hr.payroll.read` and filters every statement through `hr.can_access_staff`. The Flutter export action requests a fresh server payload, so revocation while the dialog is open prevents the save action.

This controls the named export action. Payroll readers still receive statement details through the existing read RPC, so a general prohibition on downloading those details is not guaranteed by this change.

## Migrations 313 and 314

313 creates or replaces `admin_hr_attendance_staff` and `admin_hr_request_attendance_record`. The latest live read-only preflight confirmed both function bodies, the attendance table comment, both function comments, and the `hr.attendance.manage` permission description match local. Both RPCs are owned by `postgres`, executable by `authenticated`, and unavailable to `anon`. Their repository bodies require `hr.attendance.manage`, staff access, and `identity.can_manage_branch` for the selected active branch. The request creates a pending correction and does not directly create a session. The live migration ledger does not contain version 313.

314 searches for exact text in `admin_hr_preview_payroll`. The latest live read-only preflight confirmed that the remote function definition has the expected missing-employment branch and PostgreSQL MD5 fingerprint. However, the live function comment says only that employees without employment records are missing; local 314 also documents employees without period-covering compensation and their exclusion from generation. The ledger is absent and applying local 314 would update the comment, so 314 is not fully reconciled. A local PGlite test also passed the older-definition transformation path. A different remote function definition still fails the guard and requires review.

An earlier preflight found 162 pending local migrations. The latest preflight found 181. Migrations 313 and 314 remain absent from the ledger; 313's full side effects match local, while 314's function body matches but its comment does not. The checked functions are owned by `postgres`, executable by `authenticated`, and not executable by `anon`. A broad `db push` would include unrelated work. No HR migration has been applied during this review. Ledger reconciliation and an isolated complete HR replay remain required before a production change.

## Branch-scope observations

The existing payroll detail RPC requires `hr.payroll.read` and applies `hr.can_access_staff` to aggregates and every statement. The helper grants self, all-branch, or shared-branch access. The attendance request in 313 additionally requires the selected branch to be active and manageable. Branch access has not been exercised against live identities. A release check needs synthetic employees in two branches and a manager restricted to one, including a multi-branch employee, with checks of list, detail, export, and attendance request responses.

## Verification

The local PGlite contract passed four authorization cases for the new export wrapper. A second PGlite contract executed the repository's actual `hr.can_access_staff` definition and passed six cases covering self, a shared branch, a separate branch, a worker in two branches, global scope, and an unknown identity. Flutter payroll page, CSV, and design-token tests passed 26 cases. The sidebar and self-service tests passed 20 cases after making self-service available to authenticated staff without administrative HR permissions. No production migration was applied. These local SQL fixtures do not recreate the full live HR schema or verify production identity assignments.

## Housing and employee cost planning

Local migrations 20261231183000 and 20261231184500 add branch-scoped housing sites, lease periods, rent due day, capacity, date-bounded staff occupancy, and an HR planning cost RPC. The RPC selects effective-dated compensation, splits actual monthly rent among current occupants, adds unpaid upcoming obligation reserve by coverage months, and flags missing salary/non-SAR currency. It labels the output as a planning estimate, not payroll or accounting accrual. Housing assignment checks branch scope, lease dates, occupancy overlap, and capacity. supabase/tests/hr_housing_contract.ts applies the housing, obligations and cost migrations together in PGlite. Housing scope/assignment/read and cost components passed. Flutter housing, costs and obligations pages, narrow RTL checks, sidebar and design ratchets passed 41 focused tests with clean scoped analysis. No migrations deployed.

## Saudi annual leave audit

The official HRSD Labor Law source states at Article 109 that annual leave is at least 21 days per service year and at least 30 after five consecutive years. Existing leave accrual uses approved versioned policies and manually assigned balances; its current schema can accept a policy below that statutory floor, and it does not calculate the five-year step by employee tenure. Migration 20261231190000 now enforces the 21-day floor for new annual leave defaults and policy writes and seeds the annual default to 21. PGlite passed minimum rejection, 30-day acceptance and non-annual leave cases. The 30-day tenure step is implemented and locally tested below.

The [HRSD labor-law page](https://www.hrsd.gov.sa/en/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87) states Article 98 limits of eight actual hours per day or 48 per week generally, and during Ramadan six per day or 36 per week for Muslims. The page also identifies statutory categories and situations with different treatment under Articles 99, 100, 106 and 108. The existing overtime calculator selects effective-dated compensation server-side, uses monthly wage / 240 for hourly rates, calculates actual hourly wage plus 50% of basic hourly wage, rounds to halalas and records the calculation inputs for audit. The narrow SQL contract passed compensation-date, employee-scope, finance-permission and anonymous-denial checks. The domain calculator passed amount, rounding and invalid-input tests; finance page tests and scoped analysis passed. Interaction-level overtime rendering remains a visual QA item.

## Five-year annual leave calculation

Migration 20261231191000 overrides annual balance accrual. For annual policies, employees who have completed five continuous years receive at least 30 days. Under service-day-prorated policies, the annual entitlement is weighted at 21 days before the fifth-service anniversary and 30 days from the anniversary through the eligible part of the year. The service period stops on the recorded termination date. For annual-upfront policies, any employee reaching the fifth anniversary during the leave year receives 30 days in that annual grant. Contractual policy entitlements above the statutory minimum remain in effect. PGlite checks passed for a senior employee, a fifth-year transition during the year, a mid-year hire, a mid-year termination and upfront accrual. No manual balance was overwritten: existing year balances are still skipped by the established idempotent workflow.

## Saudi overtime calculation

Migration `20261231192000_hr_saudi_overtime_basis.sql` adds an authenticated RPC that requires `hr.finance.adjust`, verifies employee access, and selects compensation effective on the entered date. It returns the basic and total wage components plus the Article 107 hourly basis. The dialog derives the amount from monthly basic/effective wages, validates positive finite hours, rounds the total payable amount to halalas, and records the calculation inputs in the adjustment reason. Stale asynchronous responses are ignored when staff or date changes, and unavailable salary basis gets a clear bilingual state. PGlite passed authorized in-scope calculation, out-of-scope denial, missing-effective-compensation denial, missing-permission denial and anon denial. The standalone Flutter calculator tests passed 3/3; the HR Flutter regression passed 116/116; scoped analysis passed. Interaction-level overtime dialog selection and visual inspection remain open. This migration is local only.

## ePS private profile and readiness stage

Migration `20261231193000_hr_wps_private_payment_profiles.sql` adds separate `hr.payroll.wps.manage` and `hr.payroll.wps.export` permissions without granting either to manager roles by default. Establishment and worker bank/identity values are encrypted with a Vault-managed key; tables deny direct authenticated access and definer RPCs enforce permission, active staff and branch scope. Establishment edits require all-branch management scope. The payroll UI exposes profile editing only to ePS managers and readiness only to ePS exporters, including non-SAR warnings. Compact Arabic payroll detail now keeps statement actions on a separate row and scrolls correctly at 390×844 with 150% text. The complete HR and permission Flutter group passed 128 tests; scoped analysis passed; the ePS PGlite contract passed encryption, readiness, role denial, branch scope and input validation.

This stage reports readiness only. It does not generate the bank-processed ePS file or submit it to Mudad. HRSD's [August 2025 ePS guide](https://www.hrsd.gov.sa/sites/default/files/2025-08/dlyl-almstkhdm-lbrnamj-hmayt-alajwr.pdf) requires the bank's format and establishment, employee, IBAN/card, wage-component and identity fields. Bank-specific file specification, payroll transfer metadata and an approved Mudad/bank integration are still absent. The UI states that limitation. No payment values or identity data were tested against production.

## Ramadan work-hours scheduling stage

Migration `20261231194000_hr_ramadan_schedule_limits.sql` adds an explicit schedule marker and a stored `daily` or `weekly` Article 98 basis. The one-off and recurring schedule dialogs let an authorized schedule manager choose whether the selected worker shifts are covered and which basis the establishment applies; the app stores no religion field and never infers applicability from nationality. Once a basis is applied to an employee's week, later legacy schedule writes inherit that basis, and the server trigger counts all non-cancelled shifts in that week. Daily basis enforces no more than six actual work hours per local day; weekly basis enforces no more than 36 actual work hours per week. The same employee week cannot mix bases. Daily-basis shifts crossing local midnight are rejected because the schedule model has no break-time location with which to divide actual hours safely. The schedule list shows the applied basis.

The PGlite contract passed daily and weekly limits, multiple shifts on one day, legacy-write inheritance, mixed-basis rejection, overnight handling, schedule marker output, and anonymous denial. Schedule UI tests passed 6/6, including compact Arabic RTL at 390×844 with 150% text for both schedule dialogs; scoped analyzer reported no issues. The full HR and permissions Flutter suite passed 129/129 after this stage.

This enforces the selected Article 98 daily or weekly maximum for scheduled time only. It does not determine who is covered, set the official Ramadan lunar-calendar dates, or evaluate exceptions or approvals under Articles 99, 100, 106 and 108. HR must select covered workers and actual dates, and a legal review of the establishment's adopted daily/weekly basis and exceptions is still required before production reliance. Scheduled Article 101 break intervals are now generated, but actual break-segment capture remains a release gate.

## Article 101 schedule break and presence guard

Migration `20261231200000_hr_schedule_break_span_limits.sql` introduced the former 12-hour presence cap, superseded by migration 20270101150000; migration `20261231210600_hr_schedule_break_interval_plan.sql` supersedes its aggregate-only check. Server-generated break intervals now use cumulative work time and include multiple breaks for long shifts. The PGlite contract covers exact timing, required duration, schedule RPC output and backfill. Actual attendance has only one break pair at present; actual placement for several breaks and whether the worker was released from employer control still need recorded operational data and a follow-up audit.

## Saudi payroll deduction safeguards

Migration `20261231195000_hr_sar_deduction_limits.sql` adds guarded changes to the existing payroll preview and generation routines. Employer advance recovery is capped at 10% of monthly gross wage due, and recorded statement deductions are capped at 50% in aggregate. Approved deductions that exceed the available legal room remain unclaimed for later review; the existing workflow no longer double-counts a suspended adjustment. The preview mirrors the generation calculation and states the caps before an operator generates or approves a run. A PGlite contract applied the migration against both function shapes and verified both caps and rollback of a suspended deduction.

The [HRSD Labor Law text](https://www.hrsd.gov.sa/en/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87) sets the Article 92 loan recovery and Article 93 aggregate deduction rules. Manual deductions now require an employee-linked active private HR document categorized as written consent; approval checks the employee and document category, payroll excludes approved records with missing/inactive evidence, and the preview exposes the exception. Superseded versions remain valid historical evidence. The application checks the document record and its scope, not the signature or contents. Court-ordered exceptions and a verified legal basis for each deduction remain release gates; the automated cap alone does not establish that an individual deduction is lawful. ePS output and Mudad integration gaps also remain.

Migration `20261231202000_hr_cashier_damage_five_day_cap.sql` adds the Article 91 monthly ceiling to cashier-loss deductions: the total in one employee's run cannot exceed five daily wages, even if the configurable cashier limit is higher. Migration `20261231203000_hr_article91_damage_liability_evidence.sql` adds a second server-side gate: only a negative cash variance can reach deduction; the reviewer must select worker negligence or a documented instruction violation, attach active evidence from the attributed employee's private file, enter the actual worker-notification date, and affirm that neither third-party fault nor force majeure contributed. The legacy deduction RPC enforces the same gate, so callers cannot bypass the new UI. Evidence document listing checks finance permission and employee/branch access and does not expose storage paths. The UI provides both Arabic and English labels and blocks submit when evidence is missing or an excluded cause is checked. The Article 91 PGlite contract and focused finance/document tests passed; scoped analysis passed.

This records the employer's assessment and notice date; the application does not send or prove delivery of that notice. eorker court appeal and employer grievance tracking, the 15-working-day deadline (including the applicable official calendar), and the seven-day refund after a court judgment still need an employee/management workflow. A manual evidence description is not a substitute for validating the attached document and the underlying facts.

The Article 91 form now explicitly says it does **not** calculate the worker's grievance deadline, that the case review date is not notice evidence, and that the operator must retain the delivery method/date evidence. This wording follows HRSD's current Article 91 text: the worker window starts when the employer notifies the worker; it does not infer delivery from the manager's assessment. HRSD Article 10 also says statutory periods and dates default to the Hijri calendar unless the employment contract or work regulations state otherwise. The applicable workday definition, holiday exclusions, governing contract/work-regulation calendar, and accepted notice channels still need an approved policy before a countdown can be implemented. Sources: [HRSD Labor Law Articles 10 and 91](https://www.hrsd.gov.sa/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87).

The focused finance page suite passed **11/11** after this UX correction, including an assertion that the notice help explicitly states no deadline is calculated. Targeted formatter and analyzer checks passed. No database change or deployment occurred.

## Latest local verification checkpoint

On 2026-12-31, all 14 prior HR PGlite contracts passed, including migrations 313/314, branch-scope, payroll caps, written consent, Article 91 and Article 101. The newer Article 91 liability-evidence contract also passed, along with the five-day cap and written-consent contracts. Focused finance and employee-document tests passed, including compact Arabic finance layout; scoped finance/document analysis reported no issues. The latest complete HR run was 127 tests before the new Article 91 widget case; rerun the full suite before recording a new total. A fresh read-only preflight verified the target project, PostgreSQL 17.12 and 616 ledger rows through version 320; 163 local migration versions were absent remotely at that checkpoint. No production write was performed.

## Remaining release gates

No HR migration has been deployed. The latest read-only remote ledger preflight observed 616 entries (latest version 320) and 163 local migration files absent by version. Existing remote schema includes some local HR effects, and migrations 313/314 are not in the ledger despite their function state being present. A normal `db push` could include unrelated migrations and is not a safe HR rollout. The Ramadan, ePS, deduction and schedule-guard migrations remain local and unverified remotely.

The ePS bank instruction format is now implemented as described above and is distinct from the payroll management CSV. It is still not the bank-processed signed file. HRSD's [current upload service](https://www.hrsd.gov.sa/en/ministry-services/services/%D8%B1%D9%81%D8%B9-%D9%85%D9%84%D9%81-%D8%AD%D9%85%D8%A7%D9%8A%D8%A9-%D8%A7%D9%84%D8%A3%D8%AC%D9%88%D8%B1) requires the bank-processed output to continue through the ePS/Mudad workflow; bank-specific file acceptance and any supported submission integration remain unverified. Keep the payroll wage-payment deadline visible independently of the local file generation step.

Do not claim production behavior until HR migrations are individually reconciled and live synthetic branch tests pass. The schedule UI and server guard now support an explicit Ramadan basis, but applicability, lunar dates, statutory exceptions, actual break capture, on-demand-only weekly-rest alerts and approved company policy need review before reliance. No religion is inferred from nationality. Full page-by-page visual inspection and authorized real-identity branch checks are still pending.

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

At this checkpoint, read-only preflight against `rvmrcmxktkfjaknohopv` (PostgreSQL 17.12) found 616 ledger rows through version 320 and **183** local migration files absent by version. This historical count predates later local migrations; the newest preflight reports 185. 313 remains absent from the ledger although both function bodies, comments, permission description and authenticated-only ACLs match the local migration. 314 remains absent; its function body hash and ACL match, while the live comment still differs. No HR migration, ledger repair, deployment or production data write was performed.

## Verification checkpoint · 2026-12-31 · Article 91 delivery proof

After adding the finance repository RPC tests and correcting the constructor lint, the latest local results are: HR Flutter **172/172**, HR PGlite SQL contracts **23/23**, `flutter analyze --no-pub` with no issues, and `flutter build web --release --no-pub` successful in **109.3 seconds**, including a successful easm dry run. `git diff --check` passed for the reviewed HR implementation and docs; Git only reported expected LF-to-CRLF notices. Production remains unchanged. The local migration remains unreconciled with the production ledger; open legal, ePS/Mudad, identity, notification, evidence and comprehensive visual acceptance gates remain listed above.

### Employee-file accessibility stage · 2026-12-31

Added real compact Arabic RTL at 200% text-scale accessibility coverage for employee documents, employee cases, employment history and the 9-tab employee-file dialog. The test found a responsive header overflow in the documents panel and a 40×40 close target in shared dialog chrome; the documents header now stacks on narrow screens, and the shared close control provides a 48×48 target. Intentional goldens for the shared dialog and table picker were updated to reflect that target-size decision.

Verification after those changes: all HR Flutter tests passed **176/176**; full Admin Flutter regression passed **2148/2148** with **7 skipped**; full Admin analysis reported no issues; Admin eeb Release build succeeded in **96.2 seconds**, including the easm dry run. The latest HR SQL contract run remains **23/23**; these UI-only changes did not alter migrations or contracts. `git diff --check` is recorded after the file review below.

## eeekly-rest alert inbox · local only · 2026-12-31

Migration `20261231281000_hr_weekly_rest_alert_inbox.sql` stores deduplicated HR operational notices in `public.hr_staff_alerts` for active, scoped schedule readers/managers. A new read-only production privilege check found authenticated users lack `USAGE` on schema `hr`, while they have usage on `public`; the table is placed narrowly in `public` with RLS so the app can subscribe without broadening HR-schema privileges. The scheduled server job audits recent completed weeks; the app loads the recipient's unread notices and listens for RLS-scoped Realtime updates, with an explicit mark-read action. Attendance-only roles are excluded because the inbox appears on the schedules page. Contract covers branch isolation, idempotence, recipient-only updates, denied permission, direct public-table RLS, blocked direct writes and service-only scheduler ACL. Focused schedules/attendance tests passed 19/19 and Admin analyzer is clean. The latest full Admin run for this schema correction is still running. These notices ask a manager to review records; they do not decide legal compliance. Delivery is in-app only. Nothing was applied to production.

Full Admin regression completed after the stage entry above: `flutter test --no-pub` passed **2149/2149**, with **7 skipped**, zero failures. Alert contract passed; no production deployment/live subscription was tested.

### Alert delivery and migration 313/314 checks · 2026-12-31

The weekly-rest inbox milestone is now complete locally: the targeted schedule test file passed **13/13**, the new alert PGlite contract passed (including exclusion of attendance-only roles), the migration 313 contract passed (active-branch scope, pending-only list and out-of-scope denial), the migration 314 transformation contract passed, and the dedicated staff branch-scope contract passed **6/6**. Full Admin Flutter regression passed **2149/2149** with **7 skipped** and zero failures; full Admin analyze was clean. eeb Release build passed in **95.8 seconds**, including the easm dry run.

Official HRSD Arabic consolidated Labour Law text (Articles 91, 101–106; retrieved 2026-12-31) confirms: Article 91 appeal is within 15 working days; Articles 101–102 require a 30-minute break after no more than five consecutive work hours and prohibit requiring presence under employer control during the break; Article 104 provides Friday as default, allows substitution for some workers after Labour Office notice, and requires paid 24 consecutive hours; Articles 105–106 contain conditioned exceptions. Existing product does not calculate the Article 91 deadline, model Article 105/106 exception approvals, or prove Article 104 substitute-day notice. Sources: [HRSD Labour Law, working conditions](https://www.hrsd.gov.sa/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87) and [HRSD notice that the amendments took effect 19 February 2025](https://www.hrsd.gov.sa/media-center/news/%D9%88%D8%B2%D8%A7%D8%B1%D8%A9-%D8%A7%D9%84%D9%85%D9%88%D8%A7%D8%B1%D8%AF-%D8%A7%D9%84%D8%A8%D8%B4%D8%B1%D9%8A%D8%A9-%D9%88%D8%A7%D9%84%D8%AA%D9%86%D9%85%D9%8A%D8%A9-%D8%A7%D9%84%D8%A7%D8%AC%D8%AA%D9%85%D8%A7%D8%B9%D9%8A%D8%A9-%D8%AA%D8%B9%D9%84%D9%86-%D8%B9%D9%86-%D8%A8%D8%AF%D8%A1-%D8%B3%D8%B1%D9%8A%D8%A7%D9%86-%D8%AA%D8%B9%D8%AF%D9%8A%D9%84%D8%A7%D8%AA-%D9%86%D8%B8%D8%A7%D9%85-%D8%A7%D9%84%D8%B9%D9%85%D9%84).

This is separate from the SQL/UI release gate: the newest migration remains local. A fresh read-only production preflight found versions 313 and 314 absent from the ledger and **185** local migration versions absent remotely. Production must not receive a broad migration push. No live permission, Realtime, cron, ePS/Mudad or bank processing was asserted here.

Final SQL replay for the current local HR contract set: **24/24 passed** after the inbox permission refinement. This included all available `hr_*_contract.ts` files, including the new alert contract. `git diff --check` passed for the touched HR implementation, migration, contract and autonomous docs; only expected LF-to-CRLF warnings were emitted.

### Realtime schema privilege correction · 2026-12-31

A read-only production preflight found `authenticated` has no `USAGE` on the private `hr` schema, but does have usage on `public`. The inbox table and Realtime publication target were moved to `public.hr_staff_alerts`; the migration does not grant broad HR-schema usage. Authenticated users receive table `SELECT` only, protected by recipient, active-staff, schedule-permission and branch RLS. The API RPC still owns mark-read updates. The PGlite contract now executes as `authenticated` to prove an in-scope branch read succeeds, another branch sees zero rows, and direct insert/update grants are absent. Attendance-only roles remain denied.

Verification on this design: weekly-rest alert PGlite contract passed; all **24/24** HR PGlite contracts passed; focused schedules/attendance tests passed **19/19**; full Admin regression passed **2149/2149** with **7 skipped**; Admin analyze reported no issues. eeb Release build completed successfully with observed exit code 0. Production remains unchanged; live Realtime subscription is still unverified.

### Latest local inbox verification · 2026-12-31

After switching the inbox table to public.hr_staff_alerts, the full Admin Flutter suite passed **2149/2149** with **7 skipped**, analysis reported no issues, all **24/24** HR SQL contracts passed, focused schedules/attendance tests passed **19/19**, and the eeb Release build completed with observed exit code 0. This does not verify the deployed Realtime publication. The migration remains local. The 616-row ledger/185-absent-version reconciliation, missing 313/314 ledger entries, legal rule gaps and ePS/Mudad/bank acceptance still block production release.

### Article 104 alternate rest-day evidence · 2026-12-31

Local-only: migration 20261231282000_hr_weekly_rest_substitution_notice.sql records the actual Labour Office notice date/reference and active employee-linked private notice document, target employee/branch, chosen non-Friday alternative day, effective dates, and manager confirmation of religious-duty arrangements. Server checks active branch, staff/branch scope, schedule-manage permission, notice-before-effective, valid document key/status, and non-overlapping employee periods; table reads/writes stay behind scoped RPCs and audit is append-only. Schedules UI is bilingual and manager/employee-read gated; 200%/compact accessibility suite passes with the schedule page suite. It does not transmit or prove external notice receipt and leaves the 24-hour paid rest guard in force. The HRSD Arabic consolidated law, Article 104, requires notice to the competent Labour Office and enabling religious duties; Articles 105/106 have additional distinct conditions and are not implemented. Source: [HRSD Labour Law, Articles 104–106](https://www.hrsd.gov.sa/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87).

Verification: new PGlite contract passed, all **25/25** HR SQL contracts passed, schedules page **14/14**, full Admin tests **2150/2150** with **7 skipped**. eeb Release build and post-fix analyzer remain pending.

## Article 105 evidence scope · 2026-12-31

Migration `20261231283000_hr_article105_rest_accumulation_approval.sql` and the schedules UI capture the evidence packet for an Article 105 case: remote locality, continuous-work confirmation, worker agreement, Ministry approval and reference, dates, and claimed accumulated-rest weeks. Server validation requires two distinct active documents attached to the same active in-scope worker; each effective interval and claimed accumulated-rest period is limited to eight weeks, and periods cannot overlap. There is no lifetime cap that sums unrelated, non-overlapping approvals. Branch/staff permissions, private table ACL and audit are enforced. This is evidence tracking only: it does not validate approval sufficiency or alter the current schedule guard. Article 106 cases remain unimplemented. Source: [HRSD Labour Law, Articles 104–106](https://www.hrsd.gov.sa/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87).

Verification: all 26 local HR contract scripts exited 0; schedules UI 15/15; full Admin regression 2151/2151 with 7 skipped; analyzer clean; Web Release built in 94.3s with Wasm dry run. No production migration or deployment. The 616-row production ledger through 320, 185 missing local versions, and 313/314 reconciliation gates remain unchanged.

## Article 105 repeat-period cap correction · 2026-12-31

Review found that the initial local Article 105 RPC incorrectly summed accumulated weeks across all of an employee's historical approvals. That turned the statutory eight-week maximum for an accumulation period into a lifetime cap. Removed the cross-record sum; a single approval remains limited to eight accumulated weeks and 56 elapsed days, and overlapping approvals remain rejected. Added a contract proving a later non-overlapping one-week approval succeeds after an earlier eight-week approval, while >8 weeks per record, >56 days and overlap are still rejected. HR PGlite contracts passed **27/27** and HR Flutter passed **199/199**. No product Dart code changed in this correction; full Admin **2175/2175** and full analysis/build results from the preceding verified checkpoint remain applicable to that unchanged source. No production write/deployment.

## Article 106 exception evidence · 2026-12-31

Local migration `20261231284000_hr_article106_exception_evidence.sql` records one of the four statutory cases, employee-linked category-specific evidence, reason/reference, date window and exception-day count. Annual operations are limited to 30 aggregate days per employee per calendar year. Authenticated writes require schedule-manage and active branch/staff scope; direct table access is revoked and the change is audited. The Admin dialog shows the 10-hours/day and 60-hours/week statutory ceilings and preserves 24 consecutive weekly rest. This is evidence collection only: legal eligibility is not decided, exception work limits are not authorized automatically, and the normal schedule guard remains. Seasonal evidence must be maintained under the appropriate case-specific employee-file key for the ministerial decision. Source: [HRSD Labour Law, Article 106](https://www.hrsd.gov.sa/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87).

Verification after the final SQL bounds check: all **27/27** HR PGlite contract scripts exited 0; schedules UI **17/17**; full Admin **2153/2153** with **7 skipped**; analysis no issues; Web Release succeeded in **94.9s** with Wasm dry run. The production ledger and 313/314 reconciliation, live identity/branch policy, approved exceptions, bank/Mudad, external evidence validation and device acceptance remain open.

## Article 91 statutory calendar re-check · 2026-12-31

Re-checked the current HRSD consolidated Arabic Labor Law page. Article 91(2) provides a 15-working-day grievance period; the worker's period starts when the employer notifies the worker. Article 10 says periods and dates under the Law are calculated in the Hijri calendar unless the employment contract or work regulations say otherwise. This confirms that simply adding 15 Gregorian weekdays would be unsafe. The configured establishment's effective employment terms/work regulations and the legally applicable definition of working days/holidays have not been verified, and this app has no Hijri deadline calculation library or versioned applicable calendar today. The current flow therefore records actual notice evidence but does not show a computed deadline. Do not enable a countdown until the effective source/policy and expected day-count convention are confirmed, implemented with Hijri conversion, and independently reviewed. Source: [HRSD consolidated Labor Law, Articles 10 and 91](https://www.hrsd.gov.sa/knowledge-centre/decisions-and-regulations/regulation-and-procedures/%D9%86%D8%B8%D8%A7%D9%85-%D8%A7%D9%84%D8%B9%D9%85%D9%84). No database change or deployment occurred.

## Fresh 313/314 and branch-access preflight · 2026-12-31

Ran `tools/testing/hr_remote_preflight.ts` in a read-only transaction after verifying its fixed project-ref and database-user identity guards. It identified `rvmrcmxktkfjaknohopv`, PostgreSQL 17.12, 616 ledger entries through version 320, and **188** local migration versions absent remotely. Both versions `313` and `314` are absent from the ledger. For 313, the live function-body comparisons, attendance permission description, table/function comments, postgres ownership and authenticated-only RPC ACL all match local source. For 314, the live preview function MD5 is the expected `2b68bfe45b3a2d744b56bfbfddf968bf` and ACL matches, but the live function comment is `Permission-scoped preview; active staff without an employment record are listed as missing data and remain ineligible.` rather than the local migration's complete reason description. Authenticated still lacks `USAGE` on schema `hr`; the production alert table and Realtime publication are absent. No write was performed.

Strengthened local PGlite contracts accordingly: 313 now tests inactive-branch denial and authenticated-only execution in addition to managed-branch scope, pending-only creation, and out-of-scope denial. 314 now executes the preview and distinguishes missing employment, missing compensation, and fully covered staff, and checks the resulting contract comment. The full **27/27** HR contract suite passed. Reconciliation/deployment remains unsafe: the missing ledger entries and 188-version local/remote gap require an approved narrowly scoped process; no manual ledger edits or production migration were attempted.

## HR read-entry permission regression · 2026-12-31

Shell-level tests exposed a missing permission edge: readers with only
`hr.obligation.read`, `hr.cost.read`, or `hr.housing.read` could not see the
shared More catalogue because its visibility gate omitted these three read
permissions. Added them to the gate and exercised the real More-to-page
navigation for each reader. The tests assert payroll stays hidden and
obligation/housing write actions are absent. AdminShell passed **18/18**;
the full Admin suite passed **2163/2163** with **7 skipped**; `flutter analyze
--no-pub` reported no issues in **34.2s**; `flutter build web --release
--no-pub` succeeded in **96.3s**, including the Wasm dry run. No production
change. This provides entry visibility only;
server RPC branch/staff checks and page-specific write gates remain the
authorization boundary.

Added 1280×900 English/light visual baselines for obligations, costs and
housing and inspected them. The screen hierarchy, page headers, summary
cards, rows and planning labels are visible and unclipped. The test renderer
shows fallback square glyphs for HugeIcons even after loading the dependency
font, so icon appearance is explicitly not accepted from these goldens and
needs a real Flutter runtime screenshot. This is a test-renderer limitation
until reproduced in the built app.

After adding the three visual baselines and the test font-loader helper, the
focused obligations/costs/housing suites passed **21/21**. Full Admin tests
passed **2166/2166** with **7 skipped**; full Admin analysis reported no issues
in **86.6s**. The application code is unchanged by this visual-test follow-up;
the previously observed Web Release build remains successful.

## Empty and recoverable-error review · 2026-12-31

Added empty-data and repository-failure/retry tests for obligations, costs and
housing. They exposed a runtime layout exception in all three empty states:
`SliverFillRemaining` queried intrinsic dimensions through
`AdminEmptyState`'s `LayoutBuilder`. Replaced that composition with a bounded
half-viewport empty-state sliver, preserving centered content and scrolling.
Added compact Arabic RTL/dark tests at **320×640 and 200%** for all three
empty states, including scroll-to-content where needed. The focused page
suite now passes **30/30**; full Admin passed **2175/2175** with **7 skipped**;
full Admin analysis found no issues in **57.6s**. The empty states render
without exceptions; error states expose retry, and cost empty state does not
present missing values as zero. Web Release built successfully in **89.4s**
with a successful Wasm dry run. No migration or production write occurred.

## Article 105 travel-boundary evidence refinement · 2026-12-31

HRSD Article 105 says the accumulated-rest period is measured from the worker's arrival at the nearest city with transport through return to that city. The local record stores both date-times and displays them beside the evidence. Server checks require ordered timestamps and cap the elapsed span at 56 days. Times are entered as establishment-local wall time; the server resolves them with the configured `hr.business_time_zone()` (falling back to `Asia/Riyadh`) and stores absolute `timestamptz` instants. Arrival and return must fall within the effective period in that same business timezone. This is evidence validation; no automatic exception to the weekly-rest guard is granted. Source: [HRSD Labour Law, Article 105](https://www.hrsd.gov.sa/%D8%B4%D8%B1%D9%88%D8%B7-%D8%A7%D9%84%D8%B9%D9%85%D9%84-%D9%88%D8%B8%D8%B1%D9%88%D9%81%D9%87).

Verification: Article 105 PGlite contract passed, including reversed timestamps, out-of-period boundaries and >56-day travel span; all **27/27** HR PGlite contracts passed; all HR Flutter tests **199/199**; schedules page **17/17**; full Admin **2175/2175** with **7 skipped**; Admin analysis clean; Web Release succeeded with Wasm dry run. Production unchanged. The established business time zone setting itself and external approval validity still need owner/Ministry-backed validation before any legal decision is automated.

## Article 105 establishment-time and period-limit correction · 2026-12-31

Corrected the eight-week check to apply per approval instead of summing unrelated historical approvals across the worker's lifetime. The database now receives establishment-local wall times, resolves them through the configured business IANA zone, and stores absolute instants. It enforces the 56-day elapsed cap after timezone resolution and verifies both local dates are inside the effective period in that same zone. Invalid or out-of-period values cannot bypass the UI via direct RPC. The UI explains the timezone behavior. Article 105 PGlite contract passed, all **27/27** HR contracts passed, HR Flutter passed **199/199**, schedules UI passed **17/17**, full Admin passed **2175/2175** with **7 skipped**, Admin analysis reported no issues in **98.1s**, Web Release succeeded in **91.4s** with Wasm dry run, and `git diff --check` passed (line-ending notice only). No production change.

## Fresh HR migration and branch-scope recheck · 2026-12-31

Re-ran the read-only remote preflight against the guarded target
`rvmrcmxktkfjaknohopv` (PostgreSQL 17.12). The ledger remains at **616** rows
through version **320**; local versions **313** and **314** are absent, and
**188** local migration versions are absent overall. Live 313 bodies, side
effects/comments, ownership and authenticated-only ACL match local source.
Live 314's body hash and authenticated-only ACL match, while its comment
remains different from the more complete local contract. Production
authenticated still lacks `USAGE` on schema `hr`; `public.hr_staff_alerts`
and its Realtime publication are absent. No write occurred.

Re-ran the local contracts: 313 active/inactive branch and pending-only
behavior passed; 314 transform/missing-data/comment contract passed; staff
branch-scope cases passed **6/6**. This proves local behavior, not live
authenticated branch identity. Reconciliation and rollout remain gated; no
manual ledger repair or HR migration was attempted.

## Dark theme contrast and regression pass · 2026-12-31

Added compact Arabic RTL at 200% and dark-theme accessibility coverage for
the employee file, performance/relations cases, private documents, and
employment history. The new checks exposed 3.16:1 contrast on the dark
theme's primary color in outlined/text controls and 2.12:1 for white text on
the new accent background. Added a dedicated light dark-theme accent
(`#52C5A5`) and paired it with a dark foreground; this reaches at least
6.10:1 on the darkest tested raised surface and keeps the existing light
theme unchanged. The updated ZATCA dark mobile golden was visually inspected;
only the accent/link color changed.

Focused employee-file tests passed, and the full HR Flutter batch passed
**203/203**. Full Admin passed **2179/2179** with **7 skipped**; full Admin
analysis reported no issues in **193.6s**; Web Release built in **91.8s** and
the Wasm dry run passed. The font glyph limitation in Flutter test goldens
remains: the renderer shows squares for Arabic text, so runtime typography
still needs device/app inspection. No production operation occurred.

## Article 40 obligations, compact form and regression · 2027-01-01

The obligation form now names the Article 40 categories (recruitment, Iqama/work permit, employer-caused delay fines, profession change, service transfer, exit/re-entry and return ticket after employment) and clarifies that the employer-cost treatment applies to non-Saudi workers when applicable. The form displays a semantic employer-cost notice, prevents those categories from being marked review-only, and does not make a wage deduction. The save RPC stores the responsibility explicitly and rejects contradictory statutory payer input. No current government fee is hardcoded. Official source: [HRSD Article 40 cost guidance](https://www.hrsd.gov.sa/knowledge-centre/articles/64434); source details are in `docs/hr/HR_COMPLIANCE_SOURCES.md`.

The first focused test run exposed a compact dropdown overflow and two misplaced text assertions; `isExpanded` on the dialog dropdowns and corrected pre-save assertions resolved these. The golden was regenerated and visually inspected: the employee card now includes the employer-cost line without crowding. A final compact Arabic 320×640 / 200% test also passes. Full Flutter HR batch: **205/205**. All **27/27** HR PGlite contracts passed, including branch scope and migrations 313/314. The first complete HR SQL pass caught a WPS contract fixture whose fixed value date had become past; the fixture now derives `current_date`, and the WPS contract passed both alone and in the final 27/27 run. Full Admin passed **2181/2181** with **7 skipped**; final `flutter analyze --no-pub` found no issues (89.3s); Web Release built in **86.3s** and the Wasm dry run passed. No production migration/deployment or live HR write occurred. Production remains **NO-GO** under the existing 616-row/320 ledger and 188-absent-local-migration preflight; 48/112 RPC names are absent.

## HR desktop runtime spot-check · 2027-01-01

Read-only review of the already-running Admin Debug desktop window confirmed that the Arabic RTL HR “More” catalogue displays the grouped HR destinations, and the HR dashboard renders in the Flutter runtime after loading. The dashboard read showed one active employee and no payroll run for the displayed period; this is a runtime observation only and does not establish the data source or representativeness.

Two live-screen observations need release follow-up: the employee-obligations destination settled on “Unable to load obligations” even after one read-only retry; the payroll page loaded and its preview opened, but reported zero eligible employees and a missing employment-record reason, so no payroll run was created. The open Debug window's backend identity was not verified during this spot-check; treat these as findings for that running instance, not as a production diagnosis. No employee names or identifiers were copied into this report, and no HR write action was used.

This runtime pass visually confirms Arabic glyphs and desktop RTL composition on the dashboard and More catalogue. It does not cover narrow widths, dark mode, screen readers, keyboard/switch access, or a production-authenticated branch role. Keep the corresponding release gates open, and identify the exact deployment/backend before diagnosing the obligations failure.

## HR read-only RPC availability check · 2027-01-01

The guarded read-only preflight was extended in a temporary copy of the existing script to inspect the RPCs used by obligations, housing, employee cost planning, and the HR obligation dashboard. It revalidated project `rvmrcmxktkfjaknohopv`, PostgreSQL 17.12, and 616 ledger rows through version 320; 188 local migration versions remain absent. No rows or employee data were queried, and the transaction was read-only.

The current target has no `admin_hr_employee_obligations`, `admin_hr_obligation_staff`, or `admin_hr_obligation_dashboard` function, and no employee-cost or housing RPCs requested by their current repositories. The owning local migrations `20261231180000_hr_employee_obligations.sql`, `20261231270000_hr_obligation_dashboard_due_summary.sql`, `20261231183000_hr_housing.sql`, and `20261231184500_hr_employee_cost_planning.sql` are not in the ledger. This is consistent with the obligations read failure observed in the running Admin app; the exact compiled target of that Debug executable was not independently proven. Local SQL/UI success cannot substitute for deployed RPC availability.

The remote payroll preview RPC does exist and retains authenticated-only execution with the expected body hash, while its ledger version 314 is absent and its function comment differs from the local migration. The read-only preview in the running app created no payroll run. These findings reinforce the existing NO-GO: do not apply a standalone HR migration or repair the ledger manually; first reconcile the dependency chain through an approved scoped release process.

## HR RPC signatures and normalized body surface · 2027-01-01

Expanded the guarded read-only inventory to compare all **112** literal Admin HR RPC names with live `pg_proc`, exact identity argument types, owner, `SECURITY DEFINER`, authenticated/anon EXECUTE, and the latest local SQL function source. The check revalidated the exact target and ledger: `rvmrcmxktkfjaknohopv`, PostgreSQL 17.12, 616 rows through version 320. Results: **64 present**, **48 absent**; **63/63** present functions with local definitions have matching argument type signatures. The only present name without local SQL is `admin_hr_archive_shift_template(uuid)`, identified as hosted-only. All 64 present functions are `postgres`-owned, `SECURITY DEFINER`, executable by `authenticated`, and not executable by `anon`; this is ACL metadata only and does not prove branch isolation.

Historical initial comparison matched **52/63** definitions. The current effective-function preflight applies exact dynamic patches and reports **54/63** matches; migration 20270101091000 resolved leave-type default preservation and complete audit parity. Nine differences remain: eight from unledgered local migrations and one payroll candidate-query shape with covered no-statement behavior. No data rows, DDL, migrations, ledger entries, or grants were changed. The exact 313/314 checks still show unledgered versions; keep production NO-GO until the differing definitions and the whole dependency chain are reconciled.

## HR RPC reconciliation inventory · 2027-01-01

A guarded, read-only name-level scan compared 112 distinct direct RPC names in the Admin HR repositories with the current `rvmrcmxktkfjaknohopv` database. 64 names exist remotely; 48 do not. All matched signatures have authenticated execution and no anon execution. The full missing-name-to-local-migration map is in `docs/hr/HR_PRODUCTION_RPC_RECONCILIATION.md`. This is name availability evidence only; argument/result compatibility and branch RLS still need signature/behavior review. No data or schema was written.

## Scoped dependency inventory for obligations, housing and cost · 2027-01-01

A catalog-only query on the guarded target confirmed the prerequisites referenced by these migrations: `hr`, active staff/role/branch relations, employee documents, compensations, `hr.require_permission`, `hr.can_access_staff`, `hr.assert_staff_access`, `identity.can_manage_branch`, `identity.audit(text,text,uuid,jsonb,jsonb,uuid)`, `hr.business_time_zone()`, and the manager/branch-manager roles are present. The new obligation/housing tables and the five obligation/housing/cost permission codes are absent, as expected for the unapplied local migrations.

This narrows the direct prerequisites for the employee-obligation/housing/cost set and confirms the additive changes would create missing objects rather than update these particular base objects. It does not establish complete dependency closure for the 48 missing RPCs, validate live per-role branch behavior, authorize a production write, or reconcile the 188-version ledger gap. The full feature remains unreleasable until the required HR migration chain is reviewed as a whole.

## Full-chain captured replay continuation · 2027-01-01

- Added a replay-only Zurich fixture that validates the ten deterministic cron rows created by the local migration chain, marks them inactive, adds four inert captured-state rows, and recreates the two disabled worker routes plus the missing email/design settings. The Zurich routing and unavailable-design-asset migrations then passed without changing their guards.
- Fixed `20261230175000_notification_rpc_overload_resolution.sql` to use `DROP FUNCTION IF EXISTS`; the full chain showed the expected seven-argument overload can be absent after the preceding six-argument consent migration. Replay passed that migration after the fix.
- A fresh captured-state replay applied **679 candidate migrations** through `20261231210000_product_tax_engine.sql`, then stopped at that migration's existing `orders.snapshot_order_tax()` source-anchor guard. Its precondition does not match the function definition left by `20261124104637_phase13_isolated_test_tax_snapshots.sql`. No unrelated tax migration or guard was changed. The full chain and assertions remain unverified.
- Re-ran all **39** `hr_*_contract.ts` scripts: Deno exited 0 and the contract scripts reported their scenario checks, including 313/314 and branch scope. These are top-level PGlite scripts, so Deno reports `0 tests` in its harness summary after their checks run.
- Local Admin and HR Flutter/Web results remain as recorded in the prior checkpoint. Production remains unchanged and NO-GO: ledger/deployment authorization, production `hr` schema usage and alerts, live role/branch checks, employer policy approvals, external WPS/bank evidence and physical assistive-technology checks are still open.

## Complete local HR replay · 2027-01-01

The fresh captured-state replay applied **679** candidate migrations; all migration/schema assertions passed, all **20/20** filtered SQL behavior tests for HR and automatic bundle pricing passed, and all multi-session concurrency and rollback checks passed. Report ended `Failures: 0`. All **39/39** HR PGlite contract scripts passed on a separate Deno run. Replay-only Zurich fixtures were explicitly scoped and cleaned; no production writes occurred. The product-tax migration now handles both known base and Phase 1.3 `snapshot_order_tax()` definitions and still rejects unknown source shapes. Current test evidence does not establish production deployment, live branch authorization, approved company/legal policy, processed WPS/bank settlement, or physical assistive-technology readiness.

## Production preflight revalidation · 2027-01-01

Ran the guarded read-only preflight again against the identity-pinned `rvmrcmxktkfjaknohopv` target. It returned PostgreSQL 17.12, **616** ledger rows through version `320`, and **189** local migrations absent. Neither `313` nor `314` is in the ledger; current 313 bodies/side effects/ACL and 314 body/comment/ACL all match locally. `authenticated` still lacks `USAGE` on `hr`, `public.hr_staff_alerts` is absent, and the alert is not in Realtime. Transaction was `BEGIN READ ONLY` and rolled back; no production writes occurred. These exact facts keep production rollout NO-GO even though local replay is clean.

## HR navigation keyboard and selected-state audit · 2027-01-01

Applied the Flutter accessibility audit to the shared Admin sidebar because every HR page depends on this navigation. Added compact and wide HR destination tests for one spoken label, button role, selected state, and Tab/Enter activation. The tests exposed a real wide-sidebar gap: selection was not in semantics and child text duplicated the destination label. The wide item now owns one labeled selected button node and excludes child semantics while retaining InkWell keyboard/pointer behavior. Targeted sidebar test passed **12/12**. Full Admin passed **2187/2187 with 7 skipped**; `flutter analyze --no-pub` reported no issues (**4.3s**); Web Release built in **79.3s**, Wasm dry run succeeded; Dart format check passed. `flutter devices --machine` found Windows, Chrome, Edge only, so physical TalkBack/VoiceOver and mobile behavior remain unverified.
## HR actual attendance-hours review · 2027-01-01

The local `20270101120000_hr_actual_work_hours_audit.sql` RPC reads closed sessions only, splits work and recorded break intervals at establishment-local midnight, then groups by employee/day or employee/week according to the configured Article 98 basis. It lists only overages and checks schedule/attendance read permission, `hr.can_access_staff`, selected-branch access, and authenticated-only execution. PGlite covered daily and weekly totals, two breaks in one shift, a cross-midnight session, permission, branch scope and anonymous ACL. Schedule UI passed **18/18** with an expandable, bilingual, compact-safe review panel.

The result is limited to recorded sessions the caller can access. It cannot establish complete punch capture, aggregate across branches hidden from the caller, decide Article 99/105/106 eligibility, approve overtime, or calculate payroll. This new migration/RPC has not been reconciled or applied to production.

Final stage verification: all **32/32** HR PGlite contracts passed; the schedule UI passed **19/19**, including an added desktop expansion regression after the full suite; full Admin passed **2190/2190 with 7 skipped** before that test-only addition; full Admin analysis reported no issues (**68.6s**); Web Release built successfully (**73.0s**, Wasm dry run succeeded). A fresh read-only production pass reports 616 ledger rows through 320, 115 repository HR RPC names (64 present/51 missing), 63/63 available local argument signatures matching, 54/63 normalized bodies matching, and 191 local migration versions absent. Migrations 313/314 are still not ledgered; their current live bodies, relevant side effects/comments and ACLs match local source. No production writes or deployments.

## Historical Article 29 checkpoint · superseded by latest complete replay above

Local Article 29 manager issue, worker receipt, and payroll-link UI is complete and verified by **40/40** HR Deno contracts, **230/230** HR Flutter tests, focused Article 29/finance/self-service/schedule tests **68/68**, full Admin **2208 passed / 7 skipped**, clean full analysis, and Web Release **79.5s** (Wasm dry run passed). The new migrations `20270101153000` and `20270101154000` remain local.

Re-ran the catalog preflight against the pinned target. Both scripts issue only `BEGIN READ ONLY` catalog/function queries and `ROLLBACK`. Current result: `rvmrcmxktkfjaknohopv`, PostgreSQL 17.12, 616 ledger rows through 320, **201** local migration files missing from the ledger, and **136** statically named HR RPCs with **67 present / 69 absent**. Signature mismatches: 0; normalized bodies: **57/66** match. All returned functions remain postgres-owned security-definer, authenticated-executable and anon-denied. All five assignment/finance RPCs are absent. The scanner now includes conditional RPC first arguments; `hr_rpc_surface_scan_contract.ts`, `deno check`, and `deno fmt --check` pass. `authenticated` still lacks schema `hr` USAGE; the staff-alert relation and Realtime publication are absent. No production write/deployment occurred.

At the time of this checkpoint, isolated PostgreSQL binaries were not available and a new full-chain replay had not been run. This paragraph is historical; the replay was later completed successfully as recorded at the top of this file. Production remains NO-GO under the migration/RPC gap, live employer policy/worker evidence, WPS/bank and device-accessibility gates.

