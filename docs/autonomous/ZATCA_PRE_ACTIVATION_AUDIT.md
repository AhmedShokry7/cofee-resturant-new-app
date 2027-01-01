# ZATCA commercial readiness and pre-activation audit

**Status:** Production activation remains blocked. Taxpayer Simulation
onboarding remains blocked until the runtime project source is reconciled,
the establishment provides its tax classifications, and an owner authorizes
Simulation. No production migration, Edge deployment, EGS registration,
Simulation onboarding, or real payment was performed.

## Superseding local engineering continuation · 2026-12-31

The latest continuations below supersede older statements in this document
that subscription billing lacks an invoice lifecycle or that fewer than seven
local ZATCA migrations exist. Seven ZATCA migrations are currently local and
unapplied.

The local product tax engine supports effective-dated `S`, `Z`, `E`, and `O`
classifications, mixed-category documents, deterministic discount/charge
allocation, and document-level category rounding. Inclusive totals carry signed
`rounding_amount` into UBL `PayableRoundingAmount`; mixed credit notes preserve
their original tax-category bases. Product classifications other than standard
rate require an authorized reason and owner approval. These migrations remain
local, so deployed behavior must not be assumed to have changed. PDF/A-3b with
embedded authoritative XML passed veraPDF 1.30.4 on six synthetic samples; this
is not taxpayer Simulation evidence.

Latest local evidence: ZATCA Node/PGlite **44/44**, including synthetic
missing/valid/expiring/expired certificate states and recorded revocation;
full Edge Deno **530/530**,
focused Moyasar payment/refund **28/28**, Customer subscription tests **19/19**,
and Admin ZATCA workspace/visual tests **4/4**. After fixing the route-audit
fixture, the full Customer suite passed **2,178 / 45 skipped / 0 failed**,
including all 54 routes with no render errors. Full Customer and Admin analysis
report no issues. The complete serial Admin suite and JSON rerun both reported
**2,121 passed / 7 skipped / 1 failed**. The sole failure is unrelated
`test/local_ai_test.dart`: it expects `Specify`, while the current local
assistant returns `Clarify`; isolated rerun reproduces it. The AI implementation
and test were left untouched.
The route audit retains 60 missing golden comparisons and 156 pixel differences;
no baseline was regenerated.

Subscription purchase, renewal, upgrade/downgrade, approved price adjustment,
and successful full/partial refunds now enter the fiscal event path. Failed
payments do not issue invoices; refunds produce linked credit notes only after
provider success. The migration and Admin workspace support owner-approved tax
policy, safe retry, and document status review. Cancellation by itself does
not fabricate a tax adjustment. All seven local ZATCA schema migrations remain
unapplied. Authenticated taxpayer UI evidence remains open, and production
activation stays blocked.

Buyer delivery adds append-only access events and five-minute private URLs for
owner-authorized order/subscription invoices and reported or cleared
credit/debit notes. Customer screens can open, download, share, and print
PDF/A-3, with a separate XML action. The mock provider accepts only `.test`
recipients and stores a SHA-256 fingerprint. Delivery PGlite contracts passed
3/3 and the full local ZATCA Node/PGlite suite passed 44/44. These remain local
contract results: the migration is unapplied, no full PostgreSQL/Supabase stack
is installed, and real-provider delivery plus backup/restore remain open.

## Supabase identity and runtime configuration

The intended project is `rvmrcmxktkfjaknohopv` in `eu-central-2`.
Repository/configuration evidence identifies `webzzasosevzymftgszn` as the
historical source project. The unrelated inherited `ldnjeyytwenxrteggjry`
value is set as a Windows **User** `SUPABASE_URL` and is inherited by this
process; the Windows Machine value is unset. It was not contacted. No
environment credential value was read or changed.

Root and Admin Flutter source defaults, their checked-in local `.env` inputs,
generated Flutter define files, and `supabase/config.toml` resolve to the
verified Zurich ref. The app build wrappers read those files instead of the
inherited process URL. `AppConfig` already rejects any other project at
runtime. This audit added the same exact URL check to Flutter config
generation, both ZATCA Edge Functions, and the private worker's direct
PostgreSQL connection preflight. The worker requires
`ZATCA_PROJECT_REF=rvmrcmxktkfjaknohopv` and refuses an alternate database
host before connecting. No local environment file or key was silently
rewritten.

The Windows User variable is still set to the stale host. The owner should
update or remove it after checking tools outside this repository that may use
that global variable. Until then, use the repository build wrappers. They now
fail closed if either local Flutter Supabase URL differs from the verified
project.

## Commercial workflow audit

| Workflow | Existing server path | Verified scope | Remaining tax/document gap |
| --- | --- | --- | --- |
| Customer online orders | `quote_checkout` → `place_order_with_quote` → order tax snapshot → invoice after the order is paid | Local engine supports mapped `S`, `Z`, `E`, and `O` categories, mixed-category snapshots, discount allocation, and configured charges | The category-engine migrations are unapplied. Product classification and third-party-funded promotion treatment need owner/tax-adviser approval |
| Admin POS sales | `admin_pos_place_order` / table checkout → order tax snapshot → paid invoice | Company buyer data, payment recording, clearance gate and POS EGS routing are present | New mixed-category engine is local only; an authenticated buyer delivery workflow remains unverified |
| Product discounts, coupons, bundles | Checkout repricing, order lines, and discount snapshots | Bundle components are expanded server-side; the local engine allocates line and invoice discounts deterministically across tax categories | Third-party-funded promotion treatment still needs an establishment-approved tax policy |
| Delivery charges | Order tax snapshot with `delivery_fee_taxable` | The configured treatment is snapshotted with the order | Taxability is one setting for the delivery fee; additional charge types have no tax-category model |
| Cash / online payment | Payment transaction and order state | An invoice is issued once an order is marked paid; refund status does not mutate an invoice | Tax point for any fulfillment/payment sequence where supply begins before the order is marked paid needs owner workflow confirmation |
| Refunds | Successful payment refund → `admin_issue_refund_credit_note` or subscription refund path | Full/partial refund can create one immutable linked credit note; mixed-category amounts, duplicate/excess checks, provider confirmation, and EGS routing are covered in local tests | Existing order-refund workflow requires accountant VAT confirmation; subscription allocation uses the captured refund and original invoice snapshot. Deployment is pending |
| Debit notes | `admin_issue_debit_note` | Mixed-category allocation, original-invoice reference, cumulative caps, idempotency, and EGS routing are covered locally | Migration is unapplied; authenticated customer delivery remains unverified |
| Paid subscription plans | Subscription payment reservations and `begin_subscription_fiscal_cycle` | Captured initial, renewal, upgrade/downgrade, and approved adjustment events route through the invoice queue with buyer/branch/environment snapshots; confirmed full/partial refunds can create a linked credit note | Each plan's voucher/advance-supply classification and tax point still need documented establishment/tax-adviser approval. Cancellation alone does not create a document |
| Gift cards / stored value | No corresponding feature found in current app source | Not applicable to current implementation | Re-audit if this feature is introduced |

The local tax engine snapshots category, rate, legal reason where applicable,
inclusive/exclusive mode, discounts, configured charges, and deterministic
allocations. The ZATCA UBL renderer accepts `S`, `Z`, `E`, and `O` categories in
SAR and rejects inconsistent rates or missing legal reasons. Non-SAR documents
remain unsupported. Since the new migrations have not been applied, the
currently deployed calculator remains the existing homogeneous 15% SAR path.

The subscription fiscal event path records an owner-approved policy by plan,
branch, event kind, and environment, with an adviser reference. The policy
selects the applicable category and treatment; software never infers it.
ZATCA's Retail VAT guideline distinguishes qualifying vouchers from other
commercial documents, so transferability and redemption rules still need
classification by the owner and qualified tax adviser before issuing real
subscription invoices.

## ZATCA document requirements and presentment

The official Phase 2 detailed guideline permits the electronic invoice to be
generated/archived as XML or PDF/A-3 with embedded XML. Standard invoices and
notes are sent to FATOORA as XML for clearance; simplified invoices and notes
are sent as XML for reporting within 24 hours. Standard buyer presentment must
be XML or PDF/A-3. If a PDF is selected for the Phase 2 electronic document,
ordinary PDF is not a substitute for PDF/A-3. Simplified invoices must be
presented immediately in printed form unless the parties agree to electronic
or another human-readable form. Human-readable content must be Arabic, with
additional languages allowed.

The local archive stores signed/cleared XML and can generate a private,
immutable bilingual PDF/A-3b with that XML embedded. veraPDF validation covered
six synthetic samples, including invoices, notes, and mixed-tax output.
Buyer access now uses the private `invoice-documents` function for orders,
subscription invoices, and submitted adjustment notes. The customer app can
view/open, download, share, and print the PDF/A-3, and download XML when the
submitted artifact exists. Each action issues a five-minute private signed URL
and adds an append-only audit event; the audit records authorization, not proof
that a recipient opened or printed the bytes. A mock delivery path accepts only
`.test` recipient domains and persists a hash, never the address. These local
migrations/functions are not deployed, so hosted ACLs, authenticated buyer
workflows, and external delivery acceptance remain unverified.

Sources:

- [ZATCA E-Invoicing Detailed Guideline](https://zatca.gov.sa/en/e-invoicing/introduction/guidelines/documents/e-invoicing_detailed__guideline.pdf), sections 4.1–4.2, 6.3–6.4, and FAQ on PDF/A-3.
- [ZATCA E-Invoice Specifications](https://zatca.gov.sa/en/e-invoicing/systemsdevelopers/pages/e-invoice-specifications.aspx), XML implementation standard and data dictionary.
- [ZATCA Retail Sector VAT Guideline](https://zatca.gov.sa/en/HelpCenter/guidelines/Documents/Guideline-For-Retail-Sector-under-VAT-Provisions.pdf), retail pricing, discount, voucher, and date-of-supply sections.
- [ZATCA Digital Economy VAT Guideline](https://zatca.gov.sa/en/HelpCenter/guidelines/Documents/Guideline-For-the-Digital-Economy-Sector-under-VAT-Provisions.pdf), online supply and advance payment date-of-supply sections.

## Security, EGS, and recovery

- The existing workspace supports multiple EGS units per branch/environment,
  multiple POS bindings per unit, per-unit certificate credentials, invoice
  counters, hash chains, queues, and audit history. Ambiguous unit routing
  fails closed.
- Admin RPCs apply staff permission and branch checks. The dedicated worker
  login maps to exactly one unit, and RLS limits its unit/job/invoice access.
  The Edge service-role credential is not used by the worker.
- Signed XML, UUID, counter, and hash stay stable across retry. Standard
  clearance is distinct from simplified reporting. Uncertain transport
  outcomes retain the signed document for safe retry/review.
- Renewal creates a new key/CSR and replaces the wrapped credential. Expiry
  alerts begin at 30 days. FATOORA revocation is an external procedure; the
  app only records revocation after an owner confirms it. Wrapping-key rotation
  and recovery of archived credentials still need an operator runbook.
- Worker restart recovery and queue semantics are covered by isolated tests,
  not a live Simulation worker restart. No backup/restore rehearsal was run.
  Archive retention and disaster recovery must be verified against the
  establishment's approved storage/retention policy.

## Admin UI and permissions regression review

The existing workspace UI/goldens cover Arabic RTL, light desktop and dark
mobile states. These are synthetic widget renders. No authenticated Admin
browser session was used, so a live signed-in UI workflow and actual desktop /
mobile screenshots remain unverified.

The two `admin_shell_test.dart` failures were outdated expectations rather
than authorization regressions. `hrSelfService` intentionally has no business
permission because its RPCs identify the active employee from `auth.uid()` and
return the caller's own records. The no-permission test account still has an
active staff identity, so self-service is the only area it should see. The
test now verifies that exception and keeps all business destinations hidden;
no HR behavior or permission check was changed.

## Full regression verification

The final serial Admin run passed 2,070 tests, skipped 5 credentialed cases,
and failed one full-suite HR compact-layout test. The failed consent-form
layout test passed when run alone (1/1), so it is order-dependent; no HR
implementation or permission behavior was changed. Admin analysis passed. The
final serial Customer run passed 2,160 tests, skipped 45 credentialed cases,
and failed two reproducible unrelated tests: the profile password-dialog tap
is outside the test viewport, and the search error-state test received no
error message. The suite also reported one Settings test-file loading failure,
but the focused rerun of the affected test files passed all Settings cases.
Customer analysis passed.

Full Edge Deno tests passed 523/523, ZATCA Node/PGlite tests passed 22/22,
Flutter config guard checks passed 41/41, and focused Admin shell tests passed
15/15. Official Developer Portal validation returned clean clearance/reporting
results for six standard/simplified invoice and note types and accepted six
queued submissions. No local Supabase CLI or Docker is installed, so a full
local Supabase database test was not possible. Synthetic Admin widget goldens
are available at `app/admin_app/test/goldens/zatca_workspace_desktop.png` and
`zatca_workspace_mobile_dark.png`; there is no authenticated Admin screenshot.
The Customer route-capture manifest lists 54 routes, 60 unavailable golden
files, and 156 pixel differences; baselines were not regenerated.

## Deployment and recovery boundary

The previously verified remote ledger was 616 entries through
`20261230230000` on the authorized RVM project. The local
`20261231010000_zatca_management_workspace.sql` migration is unapplied. Edge
changes are local. The project also has other local migration work, including
HR files; a blanket push is unsafe. Read [ZATCA release and rollback
checklist](ZATCA_RELEASE_CHECKLIST.md) before a future release. Apply only the
reviewed ZATCA migration and matching functions after the owner explicitly
authorizes that exact scope and the current ledger/schema are checked
read-only.

Rollback is forward-only once the migration or any fiscal row exists. A failed
transaction must leave the ledger unchanged before retry. After a successful
additive schema deployment, disable the ZATCA worker/onboarding and roll back
only the app/Edge release if needed; keep empty fiscal tables, roles, migration
history, invoices, XML, jobs, and audit records. Never reset a chain or remove
issued documents. Resolve uncertain submission outcomes against the original
UUID before retrying.

## Owner activation checklist

1. Reconcile the Windows User `SUPABASE_URL` after checking external tools;
   keep all New Coffee builds on the verified RVM project.
2. Supply verified seller legal/VAT/CR/address/activity and each branch's
   address, then confirm the independent EGS topology and POS assignments.
3. Have the tax adviser map product VAT categories, discounts/additional
   charges, partial-refund allocation, and subscription plan tax-event timing.
   Keep nonstandard/unmapped cases blocked until the server engine supports
   and snapshots those classifications.
4. Choose the standard invoice buyer-presentment channel: XML delivery, or a
   separately implemented and validated PDF/A-3 package.
5. Review the exact migration/function inventory and RLS against the live
   ledger; authorize a narrow deployment and approved rollback procedure.
6. Provision environment-specific wrapping keys and a per-unit worker login
   only in approved secret stores. Complete authenticated Simulation
   onboarding in the Admin UI; enter OTP only there.
7. Exercise all document types, subscriptions, refunds, concurrent issuance,
   duplicate submissions, network interruption, Arabic rendering, archive
   access, branch isolation, and recovery on the authorized Simulation tenant.
8. Keep production onboarding blocked. Any future production request requires
   separate explicit owner authorization and a separately reviewed code
   change.
