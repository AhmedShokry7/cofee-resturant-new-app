# Production readiness

Decision: **NO-GO / NOT YET ASSESSED FOR RELEASE**. Latest completed full Flutter evidence: Customer 1,674 pass/44 gated skips/0 fail (historical before the latest source changes); current-tree Admin 1,751 pass/5 gated skips/0 fail. Since that Customer run, focused local evidence includes payment redirect recovery widgets (4 focused tests) and AI-assistant Edge suite (78 Deno tests); a new payment-page test is blocked at compile time by the truncated subscription form. These prove local automated results only.

Read-only linked database review found a high-severity anonymous write path through owner-privileged `public.bundles` (see `SECURITY_AUDIT.md`). The local forward migration and SQL regression contract passed on an isolated PostgreSQL 17.12 fixture-assisted replay. Neither was applied remotely. Keep production NO-GO until hosted migration provenance is reconciled and the separately authorized release path applies and verifies the correction read-only.

The follow-up function ACL audit also found anonymous execution of customer-memory SECURITY DEFINER overloads accepting a customer UUID, plus public execution of coupon usage reporting. The exact-signature local grant migration and privilege contract passed on a fixture-assisted isolated replay, but remain unapplied to hosted. These are production blockers until an authorized rollout and read-only verification.

Read-only Storage inspection also found a private HR employee-document bucket and scoped authenticated policies backed by functions and a table absent from local migration source. No public exposure was established, but the missing lineage prevents reproducible clean installation and independent policy review. Recover the authoritative source migration and add an isolated contract before claiming schema/security parity.

Account-deletion processing also had a concurrent claim/stale finish race. A token-leased local migration and coordinated Edge update now pass seven handler tests, rollback SQL lifecycle/backfill contracts, and a two-session concurrency test against a copied fixture-assisted PostgreSQL 17.12 replay. This does not prove pristine installation or hosted state. Do not release either change until the deployment order and coordinated Edge migration rollout are reviewed.

Open acceptance gates include exhaustive per-feature review, pristine clean-install replay, reconciliation of the unmatched hosted migration/schema provenance findings, current linked database read-only re-verification, disposable-project RLS/auth integration coverage, actual Android/iOS runtime and device captures, full accessibility service checks, performance profiling, credentialed live integrations, migration provenance review, backup/recovery validation, merchant entitlements, and staging acceptance.

No deployment, linked database write, remote job activation, real payment, or refund occurred. This is not a claim that all defects are known. See `DEPLOYMENT_REQUIREMENTS.md`, `TEST_MATRIX.md`, and `RESUME_STATE.md`.

