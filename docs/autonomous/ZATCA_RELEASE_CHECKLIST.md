# ZATCA release and rollback checklist

This checklist describes a future authorized release. No production or
taxpayer-Simulation onboarding, database migration, function deployment, or
real transaction was performed for this workspace change.

## Current verified boundary

- Intended authorized project: `rvmrcmxktkfjaknohopv`, active healthy in
  `eu-central-2`; read-only ledger evidence: 616 migrations through
  `20261230230000`.
- `webzzasosevzymftgszn` is the historical repository project reference.
  The unrelated `ldnjeyytwenxrteggjry` value is a Windows User
  `SUPABASE_URL`, inherited by this process; the Machine value is unset. It
  was not contacted. Repo build wrappers read the local `.env` files, and
  Flutter, Edge, and worker guards now reject other project targets. The
  Windows User value remains unchanged because tools outside this repository
  may depend on it; the owner should update/remove it after checking those
  tools.
- `supabase/migrations/20261231010000_zatca_management_workspace.sql` is local
  and unapplied. It is a single 1,152-line transaction assembled from the
  existing ZATCA SQL modules. Do not use a broad migration push: unrelated HR
  migrations are also local.
- Production onboarding and submission are blocked in the UI, SQL onboarding
  RPCs, Edge onboarding function, dispatch path, and worker.
- The local product engine supports effective-dated `S`, `Z`, `E`, and `O`
  classifications, mixed categories, inclusive/exclusive amounts, discounts,
  configured charges, document-level category rounding, and mixed credit
  and debit notes. Product assignments still need establishment/tax-adviser
  approval; the code does not classify products on its own.
- Private archives now contain PDF/A-3b with authoritative XML embedded as an
  `Alternative` attachment, plus a separately archived XML object. veraPDF
  1.30.4 passed six synthetic samples. This does not prove taxpayer Simulation
  acceptance or production archive permissions.
- Subscription billing now creates routed invoices for captured initial,
  renewal, upgrade, downgrade, and approved price-adjustment events; captures
  retain branch, environment, buyer, discount, and payment identity. Failed
  payments create no invoice. Successful full/partial refunds create linked
  credit notes using the original mixed-tax snapshot. Owner and tax-adviser
  approval is still required for every subscription taxable-event policy.
- The business is not registered and has no real CR/VAT data or production
  credentials. Synthetic identities remain in isolated fixtures. Missing
  establishment data blocks activation, not further local development.

## Exact local release inventory

The ZATCA schema migrations in this local release are
`20261231010000_zatca_management_workspace.sql`,
`20261231210000_product_tax_engine.sql`,
`20261231220000_zatca_pdfa_xml_delivery.sql`,
`20261231230000_zatca_versioned_wrapping_keys.sql`,
`20261231240000_zatca_mixed_credit_note_tax.sql`, and
`20261231250000_zatca_subscription_fiscal_events.sql`, and
`20261231260000_zatca_buyer_document_delivery.sql`. The last migration adds
append-only buyer access history, owner-scoped subscription/order document
access, and signed-link expiration metadata. They depend on the existing
`core.branches`, `orders.invoices`, `orders.invoice_adjustments`, and POS,
payment, staff-permission, and organization schemas referenced by its
functions. Recheck each live table, column, type, role, grant, trigger, and
function definition before applying it. The migration creates the
`einvoice.units`, `einvoice.pos_device_bindings`, `einvoice.jobs`,
`einvoice.audit_events`, `einvoice.sale_context`, and
`einvoice.worker_principals` tables, plus
`orders.invoice_adjustment_documents`; it adds commercial-registration,
national-address, and business-activity columns to the existing branch record.

The exact newly declared `public` functions are `admin_zatca_bind_worker_login`,
`invoice_document_access`, `pos_signed_invoice_qr`, `pos_company_sale`,
`my_order_invoice`, `admin_issue_refund_credit_note`,
`admin_issue_debit_note`, `invoice_adjustment_document_access`,
`reserve_moyasar_subscription_attempt`, `subscription_payment_quote`,
`begin_subscription_fiscal_cycle`, `set_subscription_invoice_buyer`,
`admin_save_subscription_tax_policy`, `admin_approve_subscription_tax_policy`,
`admin_set_subscription_price_adjustment`, `admin_subscription_fiscal_workspace`,
`admin_retry_subscription_fiscal_event`, `admin_prepare_subscription_refund`,
`record_subscription_refund_credit_note`, `my_subscription_invoices`,
`claim_invoice_adjustment_document_generation`,
`complete_invoice_adjustment_document_generation`,
`fail_invoice_adjustment_document_generation`,
`admin_zatca_save_branch_profile`, `admin_zatca_authorize_onboarding`,
`admin_zatca_finish_onboarding`, `admin_zatca_workspace`,
`admin_zatca_register_unit`, `admin_zatca_bind_device`,
`admin_pos_place_table_order_for_egs`, `admin_zatca_set_default_unit`,
`admin_zatca_deactivate_unit`, `admin_zatca_mark_unit_revoked`,
`admin_zatca_retry`, `admin_zatca_document`, and
`admin_zatca_onboarding_context`. The migration also declares
`record_invoice_document_delivery` and
`invoice_document_delivery_history`, and extends `my_order_invoice`,
`my_subscription_invoices`, `invoice_document_access`, and
`invoice_adjustment_document_access` for buyer delivery. The migration also declares
`orders.ensure_invoice_adjustment_document_row` and internal `einvoice`
functions for worker-to-unit scope, queue/audit transitions, document
integrity, and branch context. Do not deploy a UI or worker that calls these
RPCs until their deployed signatures and permissions match this migration.

The only ZATCA Edge Functions in the local release inventory are
`supabase/functions/zatca-onboard` and
`supabase/functions/invoice-documents`; the shared exact-project URL guard at
`supabase/functions/_shared/supabase_project.ts` is their local dependency.
The private Node service entrypoint is `services/zatca/worker.mjs`, with its
queue/signing implementation in `dispatch.mjs`, `document.mjs`, `queue.sql`,
`readers.sql`, and `company.sql`/`refund.sql` test harness modules. Verify the
worker's Node 22 runtime, TLS database URI, one-unit database login, project
reference, environment-specific wrapping key, and supervised restart policy
before deployment. It is simulation-only in this release.

Latest local verification: the ZATCA Node/PGlite suite is **44/44**, including
subscription events, mixed notes, multiple-unit dispatch isolation, synthetic
certificate missing/valid/expiring/expired status, recorded revocation, and
buyer delivery authorization, immutable history, synthetic-recipient
restriction, subscription ownership, and note visibility;
focused Moyasar payment/refund Deno is **28/28**, and the full Edge Deno suite
is **530/530**. Customer subscription-focused tests passed **19/19**. After
correcting the route-audit fixture, the full Customer suite passed **2,178 / 45
skipped / 0 failed**, including all 54 routes with zero render errors.
Customer full analysis also reports no issues.

This continuation also passed the invoice-document and Moyasar webhook Edge
tests **10/10**. The changed Customer invoice/order/receipt/subscription suite
and targeted analysis are recorded in `RESUME.md` after the final rerun.
Docker, Supabase CLI, `psql`, and PostgreSQL server
executables are absent, so the new migration has only PGlite contract evidence;
hosted PostgreSQL behavior, live ACLs, and backup/restore remain unverified.
No migration was applied or Edge Function deployed.

The complete serial Admin suite in an isolated temporary app copy and its JSON
rerun both finished at **2,121 passed / 7 skipped / 1 failed**. Isolated
reproduction identifies the unrelated AI wording test (`Specify` expected,
`Clarify` actual); the AI implementation and test were left untouched. Changed
ZATCA workspace and desktop/mobile visual tests passed **4/4** independently,
and full Admin analysis reports no issues. Existing route audit artifacts record 60
missing golden comparisons and 156 pixel differences in
`docs/design-system/route-capture-manifest.json`; no golden was regenerated.
Official Developer Portal returned six clean clearance/reporting outcomes and
accepted six queued submissions for synthetic invoice/note variants. Supabase
CLI and Docker are not installed in this workstation, so no local Supabase
stack or full `supabase test db` execution was possible; PGlite workspace
contracts are the isolated database evidence available here.

## Activation checklist

### A. Establishment and identity

- [ ] After legal establishment and VAT registration, owner enters only the
  authority-issued legal name, CR/VAT numbers, national address, activity, and
  branch addresses. No synthetic legal data is carried into that profile.
- [ ] Owner records existing invoicing integration information and confirms
  that every branch profile matches the establishment's issued documents.
- [ ] Owner confirms which issuing software instances are independent EGS
  units. Assign all relevant POS devices to the correct unit; choose a default
  only where the business architecture permits it.
- [ ] Owner authorizes taxpayer Simulation onboarding. Keep all secret values
  and OTP entry inside approved server-side storage and the onboarding UI; do
  not put them in chat, source control, logs, or client persistence.
- [ ] Owner/tax adviser approves product categories, promotional and
  third-party discounts, additional charges, and each subscription taxable
  event (purchase, renewal, upgrade/downgrade, discount/price adjustment,
  cancellation and refund). Configure each approved policy by branch and
  environment. Keep unmapped categories blocked.
- [ ] Owner confirms whether buyers receive the cleared XML or the current
  PDF/A-3b package with its embedded authoritative XML.
- [ ] The owner signs in with a role allowed to manage each target branch.

### B. Scoped database and function release

- [ ] Recheck the runtime URL source, Supabase project identity, migration
  ledger, live function definitions, branch permissions, and relevant RLS in
  read-only mode immediately before any deployment.
- [ ] Review only the seven local ZATCA migrations listed above and their exact
  dependent function changes. Reconcile dependencies with the live schema;
  verify existing roles and grants are preserved and that worker access stays
  bound to one unit/branch.
- [ ] Obtain explicit authorization for the exact migration and deployment
  scope. Apply only the reviewed ZATCA migration versions in order; do not
  push the unrelated local migration queue.
- [ ] Verify the ledger row and the new schema/RPC definitions read-only.
  Confirm no unit was registered and no business invoice was queued by the
  migration.
- [ ] Deploy the reviewed matching ZATCA onboarding, invoice-document,
  subscription-payment, saved-card, and refund Edge Functions. Provision
  separate 32-byte wrapping keys in protected server secret stores for each
  enabled environment. Provide the worker a dedicated TLS database login
  bound to its EGS unit.
- [ ] Publish the compatible Admin/worker release only after SQL and function
  checks pass. Keep the production block in place.

### C. Simulation verification

- [ ] Complete onboarding with synthetic transactions and an owner-entered OTP
  in the approved UI. Verify CSR identity, compliance results, certificate
  acquisition, encrypted storage, certificate expiry, renewal, and revocation.
- [ ] Verify one standard invoice and standard credit/debit notes reach
  clearance; verify simplified invoices and notes are reported within the
  applicable 24-hour deadline.
- [ ] Verify partial/full refunds, financial reconciliation, QR values,
  signed/cleared XML, invoice references, Arabic/English PDF output, note PDF
  archive access, audit events, and branch isolation.
- [ ] Exercise duplicate requests, simultaneous issuance, network interruption,
  unknown submission outcomes, safe retries and certificate expiry alerts.
  Confirm retry preserves the original UUID, signature, counter and hash.
- [ ] Record evidence and any Simulation acceptance failures. PDF/A-3b and
  embedded XML were validated with synthetic samples only; verify actual
  cleared/reported documents and authorized downloads in the establishment's
  Simulation tenant.

### D. Production gate

- [ ] Production remains blocked after Simulation acceptance. A separate owner
  authorization and a future reviewed code change are required to remove the
  production block. No current selection or typed confirmation can activate
  production.

## Rollback and recovery

1. **Before migration:** stop the release. The current change is local, so no
   database rollback is needed.
2. **Migration fails inside its transaction:** verify PostgreSQL rolled back
   the transaction and confirm the migration ledger is unchanged before any
   retry. Do not bypass or edit migration history.
3. **Migration succeeds but app/Edge verification fails before onboarding:**
   stop the ZATCA worker and disable onboarding traffic. Roll back the Admin
   and Edge deployment to the last compatible build. Leave additive schema,
   roles, and empty tables in place; prepare a reviewed forward-fix migration
   after inspecting live state. Do not drop fiscal tables or delete migration
   ledger entries.
4. **Any fiscal document or EGS credential exists:** do not reset a unit
   counter/hash chain, delete jobs/audit records, or edit issued documents.
   Preserve XML, PDF, certificate lifecycle history, and audit state. Stop
   automated dispatch if necessary, inspect the original UUID and remote
   outcome, and resume only through a verified retry using the same signed
   identity. Use a compensating forward migration for schema defects.
5. **Simulation or production API outcome is uncertain:** do not issue a new
   invoice as a substitute. Resolve the original UUID against stored request
   and response state before retrying. Production submissions are currently
   blocked.

There is intentionally no destructive SQL down migration: fiscal records and
hash-chain state cannot be safely discarded. A future rollout must review a
specific forward recovery plan against the live state before execution.
