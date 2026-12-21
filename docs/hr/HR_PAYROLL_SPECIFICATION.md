# HR Payroll Specification

## Observed workflow

The current backend exposes period preview and generation, payroll run listing/detail, approval, payment recording, corrections and close-period actions. Run statuses include draft, calculated, approved, paid and cancelled; a later workflow adds a closed timestamp. The app passes independent `canPrepare`, `canApprove` and `canPay` capabilities. Backend RPCs use distinct `hr.payroll.manage`, `hr.payroll.approve`, `hr.payroll.pay` and `hr.payroll.read` checks.

## Stored calculation model

- Run is unique by year/month and stores gross, deductions, net and statement count.
- Each employee statement stores basic salary, allowances, additions, attendance/advance/other deductions, gross, net, currency and calculation version.
- Line items provide component detail. PostgreSQL `numeric` is used for authoritative values.
- Statement rows are unique per run and employee. Approved/paid snapshots must not be recomputed from current compensation.
- Corrections to approved/paid statements are represented as later adjustments with an effective date; closed periods reject corrections.

## Required invariants to prove

1. Preview and generation use the same deterministic rules and compensation effective for the period.
2. Same-period concurrent generation or retry cannot create duplicate statements or duplicate deductions.
3. Each input adjustment/advance installment affects at most one period and has a traceable source reference.
4. Calculation uses exact decimal arithmetic and explicit rounding at documented stages.
5. Approval, payment recording and period close are separate; actor separation and authorization are enforced server-side.
6. Approved/paid statements remain historical snapshots; reversals and corrections are append-only and auditable.
7. Branch access is applied to run details and statements.
8. A zero-pay, terminated, probation, unpaid leave and no-compensation employee have documented outcomes.
9. Reconciliation totals agree: sum of statements equals stored run totals and adjustment/advance ledgers.
10. Statutory deductions only activate from a versioned, sourced, applicable policy; no unsupported percentage is hardcoded.

## Confirmed defect under correction

The final generator previously added a deduction before checking whether it fit, then checked the candidate with the amount counted twice. A suspended deduction could reduce net pay and remain unclaimed without a matching line item. Approved additions were included in run gross but omitted from employee statement gross/net. Migration `20261221101500_fix_hr_payroll_adjustment_claims.sql` totals additions first, includes them in statement gross/net, evaluates deductions before changing totals and claims only accepted deductions. Migration `20261221140000_hr_payroll_preview_additions_net.sql` also includes approved additions in projected preview net. The rollback-contained regression passed on an isolated PostgreSQL 17.12 clone and verified 6500 fixed pay, 200 bonus, 5000 accepted deduction and a 7000 suspended deduction; the preview regression reproduced 1500 before the fix and passed at 1700 after it.

Forward payroll migrations `20261221101500` through `20261221190000` are
applied only to the isolated local PostgreSQL clone. Nine rollback-contained HR
SQL contracts pass. The two-session runner proves one run and statement for
concurrent same-period calls, exactly one cross-period claim for a shared
salary advance, and one same-date compensation version without overlap. The
payroll contract compares preview and stored statement values for date-based
hire, termination and compensation changes; checks adjustment claims/lines;
rejects an oversized deduction; and exercises calculation, approval, payment
recording and period close. Hosted migration state, external bank-transfer
reconciliation, advance-approval races, complete reversals and approved
statutory formulas remain unverified. No production migration was applied.

## Test scenarios

Use synthetic records to calculate an ordinary fixed salary, recurring allowances, variable addition, approved absence/unpaid leave, late/early time, salary advance, approved adjustment, employee transfer mid-period, compensation change at period boundary, duplicate submission, concurrent generation, approve/pay/close, and a post-approval correction. Independently calculate expected values using decimal arithmetic and compare every component plus ledger side effects.

## Open decisions

The configurable proration policy records a source reference, effective dates,
maker and independent checker. No policy is seeded by the migration, and no
statutory or company-specific formula is assumed. Payroll detail now offers a
scoped CSV export of statement snapshots with formula-injection-safe cells.
The overtime basis, absence rules, social-insurance applicability, external
reconciliation source and complete correction/reversal policy still need
documented approval. This document does not assert statutory or legal
compliance.
