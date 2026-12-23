# New Coffee Autonomous Engineering Plan

**Updated:** 2026-12-21 UTC  
**Branch:** `codex/backend-final-closure`  
**Overall status:** In progress; release readiness is not established.

## Execution order

1. Protect and reconcile the existing worktree changes before edits.
2. Address confirmed security and data-integrity issues, starting with the
   hosted `public.bundles` security-definer view finding.
3. Keep the full Customer and Admin suites green after follow-up code changes;
   inspect screenshot diffs before changing goldens.
4. Keep both analyzers clean and verify Customer/Admin builds.
5. Continue Admin AI Assistant implementation and deterministic authorization
   tests. The separate synthetic evaluation route is implemented locally; obtain
   genuine-session evidence only when project-scoped Auth Admin access and the
   provider cost gate are available.
6. Review each business module across UI, state, repository, backend, database,
   and permissions; retain prior reports as evidence only when their scope and
   date match the current implementation.
7. Verify integrations, CI, localization, accessibility, responsiveness,
   performance, and deployment/recovery procedures.

## Safety and scope

- Existing user changes are preserved. The worktree was already dirty before
  this pass; those changes are not treated as authored here.
- Read-only live checks target only Supabase project `webzzasosevzymftgszn`.
- No production DDL, data mutation, Edge deployment, provider request, payment,
  notification, or release action has been performed in this pass.
- The prior production audit records backups but no tested full restore. Remote
  changes remain gated until recovery is verified in an isolated environment.

## Current confirmed priorities

- **P0 security:** Supabase reports `public.bundles` as a SECURITY DEFINER
  view. Read-only checks confirm it is updatable, grants anon
  SELECT/INSERT/UPDATE/DELETE, and lacks `security_invoker`; the base table
  grants anon SELECT only and uses RLS with public `is_active` reads. The local
  forward migration and regression contract already exist and passed on an
  isolated PostgreSQL replay. The migration is absent from the hosted ledger;
  production application remains blocked by unverified recovery.
- **P1 payment privacy:** Existing local changes exposed the complete PAN in a
  shared preview. Restored masked output and disabled last-four reveal on the
  Add Card page; focused payment preview test passed 9/9.
- **P1 dashboard usability:** Restored the dashboard refresh action using the
  shared component; focused Admin layout test passed 30/30. Also restored
  refresh actions on delivery and nine HR pages.
- **AI evaluation:** The older `syntheticDiagnostic` route uses in-memory
  fixtures. The new separately gated `syntheticEvaluation` route uses a
  synthetic JWT for scoped read-only RPCs in local code; its adapter tests pass,
  but genuine hosted Auth, database, provider, and cost behavior remain blocked
  or unverified.
- **Customer RPC security:** Read-only ACL review confirmed three anonymous
  SECURITY DEFINER execution defects: customer-memory recall, customer-memory
  write, and aggregate coupon availability. A forward revoke migration and
  privilege contract are prepared locally; live ACLs were not changed.
- **Regression:** Latest serial Customer suite is 1,962 passed, 44 skipped, 0
  failed. The Admin suite is 1,831 passed, 5 skipped, 0 failed. Delivery and
  shared UI golden changes were reviewed, and the delivery test harness resets
  scroll state between tests.
- **Customer UI:** Settings hierarchy and banner spacing were refined with
  existing design tokens. The root analyzer passes; Arabic/dark/enlarged-text
  rendering and a screenshot of the latest settings refinements remain pending.
  The Settings header subtitle was
  removed, card gaps were unified, and the vertical gap between those rows was
  reduced to 12 dp; the observed Gradle APK metadata packaging issue is recorded
  in the verification matrix. The Profile editor redesign with a profile
  summary and grouped personal/contact information was reverted at the user's
  request. Its earlier analysis/build and visual inspection describe the
  reverted version; the restored form still needs a visual pass.

## Active HRMS implementation assignment (2026-12-21)

Preserve the 12 existing HR-section destination IDs, audit and implement inside
those pages, and keep technical records in `docs/hr/`. Focused HR/staff Flutter
tests passed 59/59; the sidebar inventory test passed 8/8. Eight rollback-only
SQL contracts now pass on an isolated PostgreSQL 17.12 clone after local
forward corrections for payroll composition/claims, payroll preview net, and
nested employee branch metadata. Production is untouched. See
`docs/hr/HR_RESUME.md` for the next step.

Admin `flutter analyze --no-pub` passed without issues (18.0 seconds). Fresh
Customer and Admin `flutter build web --no-pub` runs passed in 141.5 and 160.5
seconds. Mobile and desktop builds were not run. These results do not close the
SQL, security, policy or lifecycle acceptance gaps.

## Customer saved-card follow-up (2026-12-21)

The card-add flow now has bounded verification requests and a five-minute
overall polling deadline. Uncertain outcomes preserve the pending token and
give the customer a localized recovery instruction. Targeted analysis reported
no issues. Returning to saved cards from Settings or Checkout reloads the list
and retries reconciliation. Analysis of six touched Dart files passed in 35.5
seconds; no payment sandbox, live provider or production backend was used.
Validate the complete flow with Moyasar sandbox credentials before claiming an
end-to-end integration pass.

The latest Settings refinement reduced the vertical gaps around Log Out to 16
dp above and 24 dp below using shared tokens. Its visual result has not been
re-rendered.

## Customer coupon follow-up (2026-12-21)

The Customer Checkout serializes coupon submissions, shows localized progress,
bounds validation waits, and distinguishes server/cart/branch verification
failures from a rejected code. Reassessment on 2026-12-22 supersedes the older
`v.discount` diagnosis: the current read-only Production function body uses
`v_discount`, and project history records the prior fix as ledger version
`20261221191235`. Seven recent quote RPC 404s remain unattributed because
gateway aggregation lacks the matching PostgreSQL error and exact arguments.
A separate, confirmed `coupon_line_breakdown` defect returns HTTP 405 because a
`STABLE` function writes via `orders.replace_customer_cart()`. The local
read-only fix and synthetic PostgreSQL regression passed. Pickup scheduling has
a confirmed `42702` ambiguous `slot_start` defect and a local forward fix with
a passing synthetic regression. Production changes remain blocked by the
unverified backup/restore gate; no Production DDL was issued in this pass.

## Customer Profile editor rollback (2026-12-21)

Restored the prior account form and account-deletion row at the user's request.
The independent Settings page redesign remains. No visual verification of the
restored account form has been run.
