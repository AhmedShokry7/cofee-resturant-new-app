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

Migration `20261221133620_hr_payroll_claim_concurrency.sql` serializes same-period generation, locks adjustment and advance source rows, and prevents an unsettled advance already held by a calculated or approved run from being claimed by another open period. The workforce SQL contract passes the serial duplicate-claim scenario. Two-session races, broader reconciliation and hosted migration state remain unverified. These local-only migrations have not been applied to production.

## Test scenarios

Use synthetic records to calculate an ordinary fixed salary, recurring allowances, variable addition, approved absence/unpaid leave, late/early time, salary advance, approved adjustment, employee transfer mid-period, compensation change at period boundary, duplicate submission, concurrent generation, approve/pay/close, and a post-approval correction. Independently calculate expected values using decimal arithmetic and compare every component plus ledger side effects.

## Open decisions

The exact present formula, day/hour denominator, overtime basis, absence rules, social-insurance applicability, deduction ordering, rounding convention, payslip access/export, reconciliation source and maker-checker policy must be read from the final active SQL functions and approved policy. This document does not assert statutory or legal compliance.
