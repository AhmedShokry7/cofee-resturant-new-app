# FATOORA service

Node 22 server component. No keys belong in Flutter, Git or application logs.
Use `npm ci --ignore-scripts` here. The pinned third-party Rawasi implementation
handles the UBL and signature formats. PostgreSQL stores the chain and retry data.
PGlite provides an isolated test database.

## Verification

Run `node --test *.test.mjs`, `node standards.mjs` and `node sandbox.mjs`.
The last command contacts only the developer portal with an ephemeral test unit.
It uses fixture.sql, queue.sql, readers.sql, company.sql and refund.sql in memory. Never apply fixture.sql
to an application database. The fixture substitutes the sales tables, authentication
and branch checks. It does not exercise the full Supabase checkout or deployed RLS.

On 2026-12-31 the final sandbox run passed six compliance checks, six queue
submissions and six SDK sample submissions. Each group covers both invoice types
and both kinds of notes. A first attempt returned certificate-permissions.
The sandbox now uses the VAT identity on its synthetic certificate. The server
worker rejects an identity mismatch. Only test harness requests use sample data.

## Admin management workspace

The Admin Payments workspace has a ZATCA tab for branch configuration, unit
onboarding, invoice states, warnings, retries, XML access, PDF access and audit
events. Seller legal name and VAT stay on the existing branch record. The
additional commercial registration and national address fields live on that
same branch, and saving the structured address also refreshes the existing
display address. The existing organization and branch are the source of the
seller and location data; the ZATCA profile does not create a parallel company
record.

Each branch/environment can have multiple independent EGS units. Every unit
owns its certificate lifecycle, credentials, invoice counter, previous hash,
queue and worker binding. One or more POS device references can route to one
unit; a cashier device is not assumed to be an EGS. A branch with multiple
active units must have an explicit default or a device binding for the sale.
Ambiguous and unbound routes fail closed. Keep an EGS unit only where it
represents an independently issuing software instance that needs its own
identity and chain.

Simulation onboarding requires owner authorization and a separate synthetic or
Simulation tenant. Production onboarding is hard-blocked in the Admin UI,
database onboarding RPCs, Edge Function and dispatch worker. It cannot be
enabled by selecting an environment. OTPs are request-only and are not logged
or persisted in client storage. Private keys and certificate credentials are
encrypted server-side with AES-GCM, using environment-specific wrapping keys
and additional authenticated data bound to unit and environment.

The worker uses a dedicated PostgreSQL login bound to one EGS unit. The worker
passes its configured unit ID into every dispatch claim, and the counter/hash
advance targets that unit ID directly. Invoice and adjustment access is scoped
to that unit and branch; the Edge Function's
`service_role` credential is not used by the worker. Idempotent submissions
reuse the same signed XML, UUID, counter and hash. Retry is restricted to
retryable outcomes; issued fiscal data cannot be changed or deleted. Standard
invoices and standard notes wait for clearance. Simplified invoices and notes
use reporting and the 24-hour reporting target.

The private archive serves an immutable PDF/A-3b rendering for a base invoice
or adjustment document. PDFKit embeds the authoritative signed/cleared XML as
an `Alternative` attachment and stores the XML separately under a deterministic
write-once path. Authorized Admin users receive short-lived download links.
veraPDF 1.30.4 independently passed six synthetic Arabic/English samples:
simplified and standard invoices, credit and debit notes, a mixed-category
credit note, and a receipt. This evidence covers generated samples only; it is
not a ZATCA acceptance result or a replacement for taxpayer Simulation checks.
Simplified documents require immediate printed presentation unless the parties
agree on electronic or other human-readable presentment.

Buyers can request owner-scoped, short-lived private links to invoice and
submitted adjustment PDF/A-3/XML artifacts. View, download, share, and print
link issuance is recorded in immutable per-document access history. A mock
delivery path accepts only synthetic `.test` recipients and stores a recipient
hash, not the address; it does not send email. Link issuance does not prove the
buyer opened or printed a document. The local Customer UI includes order and
subscription invoices and submitted credit/debit notes. No public storage URL
is used. External provider setup, hosted RLS verification, and authenticated
live UI checks remain release tasks.

## Commercial tax scope and blockers

Online checkout and ordinary Admin POS sales share the server-side order tax
snapshot and invoice issuance path. The local product engine supports
effective-dated `S`, `Z`, `E`, and `O` classifications, exact-cent VAT-inclusive
and VAT-exclusive totals, line and invoice discounts, configured charges,
deterministic allocations, and immutable per-line/category snapshots. Existing
products retain their 15% standard-rated default until an authorized Admin
workflow explicitly reclassifies them. Z/E/O assignments require a legal
reason; the software does not infer those classifications. The local Admin tax
workspace offers a preview and owner-confirmed bulk assignment. These new
schema changes are not deployed, so keep using the currently deployed tax
behavior until the scoped release is authorized and verified.

Rounding follows ZATCA XML Implementation Standard v1.2: half-up to two
decimals, with each VAT category amount calculated from its document-level
taxable base. The SQL allocator distributes category cents deterministically
to invoice lines and records any inclusive-price difference as a signed
`rounding_amount`; UBL writes it as `PayableRoundingAmount`. Synthetic PGlite
and UBL tests cover a 0.04 SAR inclusive line, a mixed invoice, and credit-note
rounding. [Official standard, section 10](https://zatca.gov.sa/ar/E-Invoicing/SystemsDevelopers/Documents/20230519_ZATCA_Electronic_Invoice_XML_Implementation_Standard_%20vTrack.pdf).

Paid subscription plans now use the existing order invoice, EGS queue, XML and
PDF/A-3 archive paths. Initial purchases, renewals, upgrades, downgrades, and
approved pre-payment price adjustments retain the issuing branch, event source,
buyer snapshot, list price and discount. Failed payments create a fiscal event
without an invoice. Cancellations do not fabricate a tax adjustment; an actual
refund creates a credit note linked to the immutable original invoice after
the original document is reported or cleared. Standard company buyers create
standard invoices; individual buyers create simplified invoices.

Subscription taxable events and tax categories are never inferred. Each plan,
branch, event kind and environment needs an owner-approved tax policy with a
qualified adviser reference. Payment quotes select Production explicitly and
the server stores that environment in the payment reservation, so a later
Sandbox or Simulation policy cannot change the route after payment. Local tests
use synthetic Sandbox transactions directly. Production payment, Simulation,
and onboarding remain gated. The business is not yet registered, so no real
seller or buyer credentials were introduced. No gift-card/stored-value feature
was found. Recurring product purchases that create ordinary orders continue
through the ordinary order tax path.

Full and partial refunds allocate credit across the immutable original mixed
tax breakdown, allocate halalas deterministically, record payable rounding,
and link one immutable credit note per successful refund. The subscription
refund path derives the VAT allocation from the captured refund and original
invoice; the existing order-refund workflow still requires an accountant's
entered VAT confirmation to match its computed allocation. Debit notes now use
the same mixed-category allocator for inclusive/exclusive amounts, preserve
the original invoice reference, enforce cumulative amount/VAT caps, and queue
through the existing EGS route. Subscription invoices and notes feed the
existing private XML/PDF archive after ZATCA reporting or clearance.

Local technical verification now includes PGlite subscription lifecycle,
production-reservation environment isolation, idempotent retry, individual and
company UBL generation, full and partial refunds, mixed debit notes, failed
payment, discounts, and captured-amount mismatches. These isolated tests do
not substitute for legal classification decisions, a taxpayer Simulation run,
or ZATCA acceptance.

## Commissioning on an isolated tenant

The additional POS scenario runs the company RPC against a substitute checkout
function, including the invoice trigger and real note issuance logic. The developer
portal cleared a SAR 115 sale including SAR 15 VAT and a SAR 11.50 credit including
SAR 1.50 VAT. The payment refund status is simulated. Pending, duplicate and excess
cases were checked. For a reproducible print test set SANDBOX_PRINT_FIXTURE to a
new absolute file in a temporary directory during the sandbox run. Pass that path
and COFFEE_TEST_OUTPUT (a dedicated artifact directory) to the Admin Flutter
pos_company_test.dart run with --update-goldens. No keys are exported.

1. Project identity was verified read-only: the authorized Zurich project is
   `rvmrcmxktkfjaknohopv` (`ACTIVE_HEALTHY`, `eu-central-2`); its ledger has 616
   entries through `20261230230000`. `webzzasosevzymftgszn` is historical and
   `ldnjeyytwenxrteggjry` remains an unverified inherited `SUPABASE_URL`; no
   connection was made to that host. The local migration
   `supabase/migrations/20261231010000_zatca_management_workspace.sql` is not
   applied. Reconcile the runtime URL source and recheck target/ledger/RPC
   definitions before any narrowly scoped deployment.
2. Do not start Simulation onboarding until owner approval and actual
   establishment information are provided. Use a separate database with
   synthetic transactions and never connect a simulation unit to live orders.
   Confirm EGS topology for each branch and bind each private worker login to
   exactly one unit using the owner-only `admin_zatca_bind_worker_login` RPC.
   Review scoped grants and RLS before commissioning.
3. The Admin wizard generates the CSR on the server and receives the OTP in a
   one-time request. Provision distinct random 32-byte Base64 keys for
   `ZATCA_WRAP_KEY_SANDBOX_V1` and `ZATCA_WRAP_KEY_SIMULATION_V1` in the Edge
   Function secret store. Set `ZATCA_WRAP_KEY_ACTIVE_VERSION_SANDBOX=1` and
   `ZATCA_WRAP_KEY_ACTIVE_VERSION_SIMULATION=1`. The existing unversioned key
   names are read only as a v1 compatibility fallback. Keep a different key per
   environment and service. They are never set in
   Flutter, committed or logged. The onboarding function validates
   establishment/CSR input, requests a compliance CSID, runs six reference
   checks, and obtains the signing CSID. Developer sandbox uses synthetic seller
   details. Simulation remains blocked until an owner starts the approved
   workflow. Production remains blocked in code.
4. Provide `ZATCA_ENV`, `ZATCA_BRANCH`, `ZATCA_UNIT_ID`,
   `ZATCA_PROJECT_REF=rvmrcmxktkfjaknohopv`, the matching environment-specific
   `ZATCA_WRAP_KEY_SIMULATION_V1` and `ZATCA_DB_URL` to the private worker through its secret
   manager. Use a TLS PostgreSQL URI for the direct
   `db.rvmrcmxktkfjaknohopv.supabase.co:5432/postgres` endpoint, without query
   options, and the bound per-unit worker login. The worker rejects any other
   project reference or database host before connecting.
   Supervise `node worker.mjs` with restart and outage alerts.
   Forward ZATCA_ATTENTION and ZATCA_RENEW_CERTIFICATE to operations. Check
   einvoice.alerts independently of the worker. Escalate unsent simplified
   invoices before 24 hours. Investigate warnings, rejections and ambiguous
   receipts against the original UUID. Never reset the chain or edit issued data.
5. To rotate the simulation wrapping key, add a new random 32-byte Base64
   secret such as `ZATCA_WRAP_KEY_SIMULATION_V2` to both the Edge Function and
   per-unit worker secret store. Set
   `ZATCA_WRAP_KEY_ACTIVE_VERSION_SIMULATION=2` only after the new secret is
   available. Run the private worker's `node rotate-keys.mjs` once per bound
   unit with the same project guard, TLS database URL and target key version.
   The unit-scoped SQL update is atomic and idempotent. A rerun checks and
   decrypts a completed v2 envelope before it reports success. Keep v1
   available until all units, renewal workflows and restores are verified.
   Never copy plaintext credentials or private keys into logs.
6. Before activation, verify all document types, refund/reconciliation, Arabic
   rendering, archival access, outage recovery, duplicate handling, unit/branch
   isolation and reporting deadlines against the taxpayer's authorized
   Simulation tenant. No authenticated tenant UI flow, real taxpayer onboarding,
   migration, function deployment or production submission was performed here.
   Before offering paid subscription plans commercially, release the new
   subscription invoice path and obtain approval for every tax event and
   classification. Synthetic local invoice and refund paths are implemented
   and tested; no subscription provider payment is enabled before the
   establishment and Production route are authorized.

## Boundaries

The POS collects a Saudi registered buyer's legal name, VAT identifier and address.
This validates format only. Other checkout flows continue to issue simplified
invoices. The POS QR, PDF access and customer invoice reader gate standard
invoices on clearance. Confirm deployed permissions and legacy client behavior.
Existing refund authorization and note issuance remain separate from submission.
Existing deployed SQL supports homogeneous 15% SAR until the local tax-engine
migrations are released. Local order code covers mixed categories and mixed
credit/debit-note allocation; the subscription event-to-document path and its
refund credit-note path now use the same tax and EGS queues. These local
changes remain unapplied and no taxpayer activation is claimed. A print retry
does not repeat a sale. XML and
PDF/A-3 archives are private and content-addressed locally; production
retention, restore, storage ACL, and authenticated tenant workflows still need
authorized site verification.

The GitHub workflow checks four XML standard and data dictionary files daily
after publication to the default branch. Dependabot proposes package changes.
Review any changed requirements and sandbox results before changing standards.json
or merging. Regulatory notices outside that page require separate monitoring.
