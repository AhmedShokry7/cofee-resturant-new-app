# Security audit

Status: in progress; confirmed anonymous database privilege defects are prepared for local remediation only.

## Confirmed live finding — public bundle view

Read-only PostgreSQL metadata inspection found `public.bundles` had no `security_invoker=true`, was owned by postgres, and allowed anon SELECT/INSERT/UPDATE/DELETE. The view directly selects from `catalog.bundles` and is automatically updatable. The base table has RLS enabled, grants anon SELECT but no DML, and limits authenticated write policy to `identity.has_permission('catalog.product.write')`. Because the public view uses owner privileges, the view path bypasses the base table's grants and RLS for anonymous writes. This is a confirmed configuration exposure; no write was attempted against the linked database.

Prepared local-only remediation: `supabase/migrations/20261213110000_secure_public_bundle_view.sql` sets invoker security and revokes anonymous DML while preserving authenticated view writes for the Admin repository. `supabase/tests/public_bundle_view_security_test.sql` asserts those grants and the underlying permission policy. Both migration and SQL contract passed in an isolated PostgreSQL 17.12 fixture-assisted replay. The migration was not applied remotely. Production remains NO-GO until hosted migration provenance is reviewed and the exact fix is separately authorized, deployed, then verified read-only.

The hosted migration ledger lists `032_public_bridge_views`, whose local SQL explicitly configured invoker security and SELECT-only anon grants. The live relation has neither property. Later DDL or manual drift was not identified, so the migration ledger is not treated as evidence that the live security state matches source.

## Confirmed live finding — anonymous customer RPC execution

Read-only function ACL inspection found anon can execute `public.recall_learned_answer(text, real, uuid)` and `public.remember_answer(text, text, text, text, text, text, uuid)`. Both are SECURITY DEFINER with an empty search_path, but their local bodies use the supplied customer UUID to read or write personal assistant memories; these functions are intended for the Edge Function service role. Local migration 230 adds the customer UUID parameters but revokes only the older two- and five-argument signatures, leaving the new overloads executable. The live ACL includes PUBLIC/anon and other client roles. No RPC was invoked.

The same metadata review found anon has EXECUTE on `public.coupon_availability()`, although local migration 067 grants it only to authenticated and service_role without revoking the PostgreSQL default PUBLIC grant. The function is read-only and scopes customer counts via `auth.uid()`, but also returns total redemption counts. The customer app calls it with a signed-in session.

Prepared but not applied: `supabase/migrations/20261213120000_revoke_exposed_customer_rpc_execute.sql` and `supabase/tests/customer_rpc_execute_privileges_test.sql`. The migration restricts the exact current memory signatures to service_role and coupon availability to authenticated/service_role. The SQL privilege contract passed in the fixture-assisted replay. The migration remains unapplied remotely; compare hosted history and apply only through a separately authorized release. Production is NO-GO.

Metadata scope: 659 SECURITY DEFINER functions exist in the configured PostgREST schemas; all 659 have a function-level search_path setting. Eleven are executable by anon. The eight other anon-executable functions are the catalog/price/branch reads, the token-gated pre-login invitation lookup, and published product-review reads; local source defines these as public/customer-safe surfaces. This was a metadata plus targeted source review, not a body-by-body audit of all 659 functions.

RLS policy metadata scope: 161 policies across the configured API schemas; none target anon or PUBLIC for INSERT, UPDATE, DELETE, or ALL. Public/anon read policies are present for intentional catalog and reference data. This metadata check does not supersede predicate-by-predicate ownership/branch review or function authorization.

## Hosted HR document storage source gap

Read-only Storage metadata inspection found a private `hr-private-documents` bucket (20 MiB; PDF/JPEG/PNG only) and three authenticated policies for document read, upload and cleanup. They call SECURITY DEFINER wrappers with an empty search_path; wrapper bodies delegate to staff/HR permission, ownership and document-state checks. Inner HR helpers are not executable directly by authenticated users. No personal document rows or contents were inspected. No matching local source was found for the bucket, `storage.objects` policies, wrappers, helper functions or `hr.employee_documents` relation. This is a high-severity migration provenance/reproducibility gap that prevents an independent security review; the observed boundary is private and scoped, and the metadata does not establish a live public exposure. Reconcile the original HR migration source before making changes. Do not create a metadata-only substitute migration.

Additional scoped findings: all base relations in the inspected PostgREST schemas had RLS enabled. The metadata scan found seven anon-writable public objects. Three bridge views use invoker security and their underlying tables deny anon DML. Customer bundle tables and `public.assistant_rate_limit_counters` had broad anon table grants but RLS enabled without an anon policy. These paths are constrained by the inspected RLS/base grants, but the surplus privileges are removed in the prepared migration as defense in depth. Four catalog/relationship views retain anon SELECT only; authenticated grants are not changed. Expanded ACLs confirmed the anon grants were direct to anon rather than PUBLIC grants. The service-role-only public.assistant_rate_limit_counters also had direct authenticated table grants; the prepared local migration now revokes authenticated and anon access only to that table, while leaving authenticated customer-bundle access unchanged; the SQL contract asserts the rate-limit ACL. The hosted table still has RLS enabled without client policies; the change is defense in depth and is not applied remotely. Review of all grants, functions, storage, and policies remains incomplete.

## Other verified work

Admin route `appearance` previously had neither a primary permission nor explicit alternatives; it now requires `settings.write`, guarded by a destination permission invariant test. Earlier scoped review of address/profile/avatar/favorite/review/notification/saved-card/customer-bundle ownership found no confirmed defect. This does not replace full RLS/RPC/storage review. Continue checking SECURITY DEFINER search paths, IDOR, branch/customer scope, secrets, logs, rate limits and privacy. No credentials are included here. No remote writes occurred.



## Customer permission timing and disclosure — local fix

Read-only review found both Welcome and Auth triggered location and notification OS prompts before customer intent, and the location picker attempted permission during cached-position lookup even though its comment said that lookup was silent. Those eager calls are removed. Location permission is requested from the explicit current-location action; push permission remains inside the customer-controlled settings toggle. The iOS usage descriptions now cover the observed location purposes and are localized in Arabic and English. Contextual-consent and location/address focused suites passed. Actual iOS device prompt behavior remains unverified. No permission grants or device settings were modified by tests.
## 2026-12-21 isolated privilege-contract rerun

Applied the existing `20261213110000_secure_public_bundle_view.sql` and
`20261213120000_revoke_exposed_customer_rpc_execute.sql` only to the isolated
loopback PostgreSQL 17.12 clone. `public_bundle_view_security_test.sql` and
`customer_rpc_execute_privileges_test.sql` both passed. These tests confirm
local ACL/view state after the fixes; the hosted project remains unchanged and
the previously observed live findings remain open until a separately gated
release.

## AI assistant RPC overload resolution — fixed locally

Migration 230 retains both legacy and customer-aware overloads with defaults. The customer AI Edge Function had sent only shared-memory common parameters, making PostgREST overload selection ambiguous and causing memory recall/write to degrade silently. Edge calls now include the discriminator arguments (`p_customer: null`; and `p_scope: 'shared'` for writes), preserving shared-only semantics and selecting the 3-/7-argument signatures. The SQL ACL migration itself is unchanged. A Deno regression test intercepts the actual local Supabase RPC request and asserts recall sends the explicit customer discriminator. `deno check` passed for handler and test; AI-assistant suite passed 78/78. No hosted call or deployment occurred. The write discriminator is source-reviewed; the test does not drive the default write adapter end to end.
