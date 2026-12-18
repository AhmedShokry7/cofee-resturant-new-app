# New Coffee Differential Security Review — Notification Diagnostic Redaction

**Review date:** 2026-12-08  
**Scope:** `supabase/migrations/20261208090000_admin_notification_error_redaction.sql`, `supabase/tests/admin_notification_error_redaction_test.sql`, and the existing RPC definitions/call sites they wrap.  
**Risk:** HIGH (authorization and private diagnostic data).  
**Recommendation:** CONDITIONAL PASS for local integration; do not treat as hosted verification.  
**Findings:** 0 confirmed vulnerabilities in the reviewed scope; 2 verification limitations remain.

## What changed

The forward-only migration replaces `public.admin_push_health()` and moves three historical RPC bodies into the non-API `private` schema, then re-creates public redacting wrappers for notification metrics, filtered notifications, and account-deletion requests. Notification errors are reduced to known stable categories or `delivery_failure`; deletion details become `deletion_failure`; pg_net error text becomes `webhook_failure`.

The four public function contracts remain intact. Existing staff/permission checks remain in the underlying implementations. Execute grants are retained: `admin_notification_metrics()` and `admin_notifications_filtered(...)` remain executable by `authenticated` and `service_role`; account-deletion listing remains `authenticated`; push health remains `authenticated`. Anonymous execute is revoked. Private raw implementations are not executable by API roles, and `private` schema usage is revoked for API roles.

## Security review

| Area | Result | Evidence |
|---|---|---|
| Authorization | Pass locally | Historical definitions enforce staff plus `notifications.read` for notification RPCs and `admin.staff.write` for deletion listing. Contract checks public grants and inaccessible private functions/schema. |
| Diagnostic disclosure | Pass locally | Synthetic sentinel values are returned only as generic categories by all four RPCs. pg_net masking source is asserted. |
| Response compatibility | Pass locally | Public signatures/return types and payload structure are preserved; filtered row ordering is reconstructed with ordinality. |
| Historical context | Pass | `git blame` attributes original metrics authorization to commit `c81121f9`; prior migrations grant the same execute roles preserved by the wrapper. No authorization check was removed. |
| Call sites | Bounded | Admin notification page calls metrics and filtered RPCs; staff account-deletion dialog calls its directory RPC; the Admin AI capability registry also exposes notification metrics. Existing focused Admin suite had no notification redaction failures. |
| SQL behavior | Pass in isolated replay | Rollback-contained contract and full replay passed: 452 migrations, 35 schema assertions, 17 SQL behavior contracts, 2 concurrent transaction regressions, 0 failures. The expanded contract also verifies non-staff denial for each of the four RPCs. |

## Adversarial scenarios considered

- An anonymous user invokes a public RPC to obtain stored provider details: execute is revoked; push health denial and grants are contract-checked. The other wrappers have the same explicit revokes, but their anonymous denial is not individually invoked in the fixture.
- An authenticated non-staff user invokes notification metrics/directory RPCs: the original staff and permission predicates remain inside the private function body. The expanded synthetic contract switches claims to a non-staff customer and confirms SQLSTATE 42501 for all four RPCs.
- An authenticated caller tries the renamed raw function: private schema usage and raw function execute privileges are revoked and checked by the contract.
- A provider exception includes tokens or endpoints: the helper returns an allowlisted category or generic failure marker. Synthetic payloads confirm raw sentinels do not escape.

## Limitations and follow-up

1. This is isolated PostgreSQL replay, not execution against the linked Supabase project. No current hosted RLS, grant, schema-cache, Edge Function, or RPC behavior was verified.
2. Recovery remains unproven: prior full restore attempts failed on hosted-role privileges and unavailable Supabase extensions. The Management API token was invalid. Do not apply this or other migrations remotely until the existing project has a verified backup and a tested recovery procedure.
3. Anonymous execution is denied by ACL and grant checks for all four wrappers; the contract invokes anonymous denial at runtime for push health. The other public functions are not called under `anon`; catalog grant assertions verify their revoked execute privileges.
4. This review is limited to the four diagnostic RPC boundaries and their direct application/Edge call sites; it is not a full database security audit.

## Evidence

- Migration: `supabase/migrations/20261208090000_admin_notification_error_redaction.sql`
- Contract: `supabase/tests/admin_notification_error_redaction_test.sql`
- Replay: `.tmp/db-replay-notification-redaction-20261208/replay-report.txt`
- Replay SHA-256: `C96423F0FA34129610BEA277C51EB3817237D45602F0E82265007A84D1F98262`
- Admin comprehensive suite after the client change: 1,934 passed, 5 skipped, 7 delivery-page errors; zero notification-redaction failures. See `app/.tmp/admin-notification-redaction-20261208.jsonl`.
