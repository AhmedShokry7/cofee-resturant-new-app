# HR Policy Matrix

| Policy area | Current storage or behavior | Current ownership | Required versioning/validation | Status |
|---|---|---|---|---|
| Business time zone | `hr.settings.business_time_zone` (default currently `Asia/Riyadh`) | `hr.settings.manage`; backend time formatting | Validate supported IANA zones; effective date and historical interpretation | Partial; verify all timestamps and migrations |
| Attendance grace/deductions | `late_grace_minutes`, late/early minute rates, absence day rate, maximum salary deduction percent | Settings RPC; payroll calculation | Effective-dated policy; independent examples; legal/company policy source | Exists as current values; policy versioning not demonstrated |
| Cashier discrepancy | `cashier_deduction_allowed`, deduction cap and separate discrepancy review | Finance permission and backend review | Evidence, employee response, lawful review, approval and no duplicate deduction | Safeguards exist; end-to-end verification pending |
| Leave types | Active types, paid flag, document requirement, balance tracking, default annual days | `hr.settings.manage` | Effective dates, jurisdiction/group scope, holiday calendar, accrual/carryover rules | Partial configuration |
| Leave balance | Year, entitlement and used days | Leave review RPC | Ledgered adjustments and deterministic accrual/usage source | Manual balance exists; complete ledger/accrual not demonstrated |
| Schedules | Draft/published/cancelled; schedule patterns and effective range | `hr.schedule.manage` | Availability, rest, overtime, holidays, coverage and leave conflict rules | Partial |
| Compensation | Basic, housing, transport, other allowance, currency, effective dates | `hr.compensation.manage` | Effective-dated approvals and overlap/concurrency tests | Partial; history and approval need end-to-end verification |
| Payroll | Period-based calculated snapshots, approvals, pay record and close | Separate payroll manage/approve/pay permissions | Versioned calculation rules, statutory policy, maker-checker, reversal and reconciliation | Workflow exists; core acceptance tests pending |
| Offboarding | Checklist; final settlement note; separate access suspension | Employee write permission | Jurisdiction- and contract-specific settlement, notice and approval policy | Workflow partial; settlement calculation absent |
| Documents | No HR document policy/storage model found in inspected migrations | Not established | Private bucket, metadata, versions, expiry and retention | Not verified / missing in inspected schema |
| Notifications | No complete HR alert routing contract established in inspected files | Existing app notifications need audit | Permission-aware recipients, deduplication, preferences, audit | Not verified |

## Precedence target

The current settings model is a single-row policy, so it cannot represent explicit version precedence. Before adding overrides, define one deterministic order, for example: jurisdiction/statutory rule → company policy → employee-group/branch override, with each record effective-dated. This is a design requirement, not current behavior.
