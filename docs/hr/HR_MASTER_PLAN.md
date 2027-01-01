# HRMS Master Plan

**Baseline date:** 2026-12-21  
**Latest local review:** 2027-01-01
**Status:** Planned local workflows are implemented and locally verified. The latest guarded production inventory has 69 of 136 statically named HR RPCs absent and 202 local migration versions absent from its ledger. Production rollout and legal/company policy activation remain gated; this is not an enterprise-readiness claim.

**Article 29 assignment source and local workflow (2027-01-01):** HRSD's updated February
2025 Arabic Implementing Regulations set Article 22's annual default at 720
hours (exceeding it requires worker consent) and Article 29 requires a written
or electronic assignment directed to the worker stating overtime days and
hours. Local migrations `20270101153000` and `20270101154000` record a scoped
per-day order, return it only to the assigned worker, log receipt separately
from consent, and require a matching order before overtime payroll adjustment.
The manager/employee UI and finance linkage pass the full **40/40** HR SQL
suite and **230/230** HR Flutter tests. Keep attendance variances informational
and payroll reconciliation gated until employer rules and production gates are
reviewed. See `HR_COMPLIANCE_SOURCES.md` and
`HR_PRODUCTION_RPC_RECONCILIATION.md`.

**Article 99 per-employee implementation (2027-01-01):** Migrations
`20270101151000`/`20270101152000` and bilingual settings UI record individual
7/8/9-hour daily reviews with job/activity snapshots, source, effective date,
confirmations, branch scope, audit, future-shift preflight and matching actual
attendance thresholds. Missing/review-invalid records keep the Article 98
baseline. All **39/39** HR contracts and **225/225** HR Flutter tests pass;
full Admin **2203 / 7 skipped**, analysis clean (**65.3s**) and Web Release
built (**77.4s**, Wasm dry run). No employee eligibility data has been entered;
company evidence/legal approval and production reconciliation remain open.

**Article 101 / Article 99 review (2027-01-01):** HRSD's current Arabic
Article 101 text caps daily workplace presence at 12 hours. The earlier local
11-hour migration `20270101150000` was based on a mistaken reading and is
superseded by forward correction `20270101161000`, which restores the database
schedule and actual-attendance thresholds to 720 minutes. The bilingual
template/recurring forms use the same limit. Corrected schedule, attendance
and migration-history contracts are being rerun against the corrected chain.
Full Admin passed **2201 / 7 skipped**, analysis found no issues (**36.0s**),
and Web Release built successfully (**75.8s**, Wasm dry run). The official NCAR consolidated Labor Law reproduces Article 99 Ministerial
Decision 1/836 and lists work in cafes for the nine-hour daily category. The
licensed activity and each affected employee's actual job/assignment still
need review; no blanket 9-hour schedule policy is enabled.

**Latest end-to-end continuation (2027-01-01):** Authenticated worker self-consent and prospective revocation are now part of the local 720-hour overtime workflow. The private event log is append-only; finance links the event/document to each above-default adjustment and the database rechecks annual reservations and active consent. All **39/39** HR PGlite contracts and **44/44** focused finance/self-service tests passed. Full Admin passed **2201 / 7 skipped**, full analysis reported no issues (**61.6s**) and the Admin Web Release build succeeded (**74.6s**, Wasm dry run). Fresh guarded live preflight remains read-only: PostgreSQL 17.12, ledger 616 through 320, 122 RPC names, 64 present/58 missing, 0 signature mismatches, 54/63 body matches. Migrations 313/314 remain unledgered despite exact current function/comment/ACL parity. No production write or deployment occurred.

**Latest verification addendum (2027-01-01):** The local payroll
migration patch chain through HR 2840 passed in a captured-state replay only
after seven unrelated migrations were explicitly excluded; the aggregate
schema-ledger assertion therefore failed and a clean full replay is still
open. Separately, all **30/30** HR PGlite contracts and the rollback-only
payroll workflow SQL test passed on PostgreSQL 17.12. The workflow fixture now
honors the 30-minute break, employee-linked written consent and the 50%
aggregate deduction ceiling. Fresh guarded read-only preflight still reports
616 production ledger rows through 320, 64/112 HR RPCs present and 48 absent;
the effective-function preflight now models dynamic migration replacements
and reports **54/63** present body matches. Migration 211500's employee
nested-branch scope is covered by a dedicated contract. All **30/30** HR
PGlite contracts, **209/209** Admin HR UI tests, full Admin **2185 passed / 7 skipped**, and full Admin analysis (**32.1s**) pass;
The leave-type contract verifies default preservation and complete audit snapshots; a cost-planning contract covers branch scope and salary/rent/renewal estimates. No production writes occurred.

**Permission/UI continuation (2027-01-01):** The shell has an end-to-end
widget regression proving that a user with only `hr.cost.read` can discover
and open the HR dashboard and employee-cost page, while payroll stays hidden.
Shell/sidebar tests passed **28/28**. Fresh local HR verification passed
**30/30** PGlite contract scripts and **207/207** Flutter tests; full Admin
analysis reported no issues (**49.4s**). This verifies local behavior, not
live production roles or branch assignments.

**Large-text UI continuation (2027-01-01):** Expanded compact RTL layout and
contrast checks across the HR screen suite to explicit 200% text while keeping
purpose-built visual baselines at their documented scale. Fixed confirmed
page/dialog overflows by allowing attendance, finance and offboarding content
to scroll when large text expands the header; capped shared dialog form widths
to the viewport; expanded long dropdowns; stacked finance/WPS actions; and
made payroll statement details a single scrollable list. A further 200% pass
exposed a clipped self-service card heading: shared section-card headers now
stack accessories below the heading at large text sizes, and the heading has
its own semantic header node. The 200% contrast/touch-target check now passes.
Fresh verification passed **209/209** HR tests, **2185/2185** Admin tests with
**7 skipped**, and full Admin analysis with no issues (**4.7s**). Local only;
external and production gates remain.

## Scope and invariants

- Admin application: `app/admin_app`; HR backend: `supabase/`.
- The original 12 destinations remain. Three permission-scoped workflows were added for obligations, employee cost planning and housing. The current inventory is in [HR_PAGE_INVENTORY.md](HR_PAGE_INVENTORY.md).
- Existing identity and permission systems remain authoritative. Branch access is checked in backend RPCs as well as UI visibility.
- Configured Supabase is production. Local migrations and isolated SQL contracts only until target, ledger, dependencies and recovery evidence are reconciled.
- No statutory or company rule is activated without its applicability, source, effective date, approval and tested examples.

## Execution phases and evidence

1. **Baseline and map — complete locally.** HR destinations and permission surfaces are inventoried; feature state, repositories, RPCs, migrations and tests are documented.
2. **Integrity and access — local implementation substantially complete.** Permission-scoped RPCs, branch/staff checks, maker-checker workflows, audit trails and local migration contracts cover the implemented workflows. Live synthetic identity checks and migration reconciliation remain open.
3. **Lifecycle workflows — implemented locally with policy gates.** Employee records, attendance, schedules, leave/accrual, compensation, payroll/WPS preparation, finance, offboarding, obligations, cost planning and housing have local workflows. Statutory and company-specific values remain unseeded or require approved policy versions where indicated in [HR_POLICY_MATRIX.md](HR_POLICY_MATRIX.md).
4. **Operational UX — broad local pass complete; device and full visual matrix open.** Arabic RTL and English LTR, permission-aware navigation, branch filters, actionable obligation dashboard links, form guidance, responsive layouts and focused accessibility checks are implemented. Full-page visual coverage and assistive-technology/device checks remain open.
5. **Independent verification — local correction verified.** Captured-state replay applied **693** migrations and passed schema assertions, the focused **1/1** branch-reference behavior test, configured concurrency and rollback checks (**Failures: 0**, exit 0). All **40/40** HR Deno contracts and the corrected schedule page **20/20** passed. The full Admin regression, analyzer, release build and complete visual matrix must be rerun after the current code changes. Exact production boundaries are in [HR_RELEASE_REVIEW.md](../autonomous/HR_RELEASE_REVIEW.md). No production write or deployment occurred.
6. **Acceptance — not complete.** Requirements and external gates are tracked in [HR_FINAL_ACCEPTANCE_REPORT.md](HR_FINAL_ACCEPTANCE_REPORT.md) and [HR_RELEASE_REVIEW.md](../autonomous/HR_RELEASE_REVIEW.md). Do not describe production readiness or legal compliance as established while critical gates remain.

## Current remaining gates

- Reconcile the production migration ledger and live definitions before any HR deployment. The latest read-only preflight confirms versions 313 and 314 are not recorded; both now match local function bodies, comments/side effects and ACLs. The same check reports **202** local migration versions absent and **69/136** repository HR RPC names absent; local `admin_hr_reference()` now intentionally differs because its department list is branch-filtered. No HR write is covered by the AI-only production exception.
- Production authenticated users currently lack `USAGE` on schema `hr`; the production staff-alert relation/publication is absent. Do not broaden grants as a shortcut. Resolve through a separately scoped and reviewed deployment plan.
- Establishment decisions are needed for work calendar/Hijri handling, statutory-policy applicability, leave/workday treatment, payroll rates and exceptions. Do not infer countdowns or employee outcomes from unapproved defaults.
- External workflows remain unproven: Labor Office notice delivery/receipt, Ministry approval sufficiency, bank acceptance and processed WPS/Mudad submission, and actual payment rails.
- Live synthetic branch identity checks, complete visual/accessibility review, physical-device TalkBack/VoiceOver/keyboard checks and independent evidence for break freedom remain open. Local branch scope has six passing synthetic cases; that is not live role-assignment verification.

## Completion rule

Use the acceptance matrix in [HR_FINAL_ACCEPTANCE_REPORT.md](HR_FINAL_ACCEPTANCE_REPORT.md). A feature is not PASS from UI presence or a mock alone; attach the exact observed artifact or test. Keep local implementation, live integration, policy approval and legal outcome as separate claims.

## Latest local stage · Article 29 assignment and finance linkage · 2027-01-01

The manager can issue a scoped electronic worker assignment containing the work date, planned overtime hours and reason. Worker self-service lists only the caller's assignments and records a receipt acknowledgement that is not consent. Finance overtime adjustments require a matching assignment and cannot exceed its hours; the independent worker-consent and 720-hour gates remain active. Verification passed **40/40** HR SQL contracts, **230/230** HR Flutter tests, full Admin **2208 passed / 7 skipped**, clean full analysis, and Web Release (**79.5s**, Wasm dry run passed). This closes the local UI/backend stage only. No production migration or deployment occurred; the production acceptance gates above remain unchanged.

The later obligation/housing UX pass adds per-worker localized due dates and relative urgency, distinguishes closed records from overdue ones, and shows rent due day, lease end and occupancy start in localized form. Focused tests passed **28/28**; full Admin now passes **2212 / 7 skipped**, analysis is clean and Web Release builds successfully. This improves local clarity; hosted reminder delivery and production data remain unreconciled.
