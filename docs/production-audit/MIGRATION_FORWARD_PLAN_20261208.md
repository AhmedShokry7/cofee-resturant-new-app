# Forward-only Supabase Migration Plan — 2026-12-08

**Target:** existing project `webzzasosevzymftgszn`  
**State:** preparation only; **not safe for execution approval yet**  
**Authority:** current read-only ledger/catalog evidence in `MIGRATION_REMOTE_LEDGER_LIVE_20261208.csv`, `MIGRATION_LIVE_RECONCILIATION_20261208.csv`, `REMOTE_SCHEMA_INVENTORY_20261208.md`, focused effects in `MIGRATION_RECONCILIATION_ADDENDUM_20261208.md`, and local replay evidence cited there.

## Guardrails

- No `db push`, blanket replay, ledger repair, historical migration edit, destructive DDL, real-data mutation, Edge Function deployment, or theme publication.
- The direct database archive has integrity evidence, but no full isolated restore has succeeded. Storage object bytes and external configuration/secrets are also not fully backed up. Therefore this plan is not a production execution authorization request.
- All 429 remote ledger rows and all 460 local sources must be reconciled by effects and provenance, not filename/version matching alone. Current deltas: 360 same version/name, 81 local-only, 19 same-version/different-name, 50 remote-only. The 360 matches do not have full body/effect equivalence proof.
- Obtain a new live ledger/catalog snapshot immediately before any future batch; the current snapshot is time-bounded. Recompute dependencies and hashes before staging.

## Current reviewed forward candidates

These four migrations have focused local SQL review and disposable PostgreSQL replay evidence. They are candidate units, not confirmed omissions from the current live database. Each must be checked against the recovered database and refreshed live catalog before execution.

| Order | Migration | SHA-256 | Intended effect | Required precondition / verification |
|---|---|---|---|---|
| A | `20261207225303_repair_delivery_status_authorization.sql` | `4305AAEE519106B04004F2D03D961D6330EF29BF150000F936619125DD50CE68` | Forward-repairs delivery states; installs reason/lifecycle-aware 3-arg status RPC; revokes old 2-arg RPC from public API roles while retaining any service-role grant. | Compare current check constraint, both overload definitions and ACLs, delivery event trigger, existing status values, and role grants. Verify permitted state transitions and denied cross-branch/reasonless updates using rollback-only synthetic records. Never rewrite existing status data without separate approval. |
| B | `20261208090000_admin_notification_error_redaction.sql` | `CDFDEA575C7408C02E273AE741EE300C3DE78315366D4BFE044CA7235C1AB128` | Hides raw notification errors behind sanitized public wrappers and moves historical implementations to private schema. | Verify prerequisite campaign filter/function migration provenance; compare all function bodies, private schema ACLs, public grants, API signatures and schema cache behavior. Synthetic error outputs must contain no provider/raw detail. |
| C | `20261208100000_fix_app_design_restore_publish_overload.sql` | `E4C7C3A7447C6B329C804A2FE3DF7FCC3698ED0808ADB9AA137861257EDBBB31` | Fixes the version-restore overload to call the named three-argument publish RPC while retaining authorization/validity checks and appending an audited version. | Verify current overload definitions/ACLs and audit table; use a disposable theme fixture. Confirm restoration appends a new version and does not publish Modern or alter the active customer theme. |
| D | `20261208110000_restore_manager_customers_read_permission.sql` | `F0392161346B4AED3A894C02CAD91D4261467722DF2069831D59282BBCA79146` | Restores the `customers.read` manager permission grant after system-role seeding. | Verify permission/role schema and current grants; synthetic owner/manager/cashier/branch-manager checks, including customer and branch isolation. |

The order above is only a provisional dependency order. Migration B may depend on notification campaign filter reconciliations among the local-only set. The exact order and whether any candidate is needed must be recomputed from the isolated restored state plus a fresh live comparison.

## Remaining candidate repair set beyond the four deeply reviewed items

The execution map classifies these 20 local-only sources as pending candidates without exact per-file catalog proof. The statement-effect CSV contains each exact source SHA-256 and effect summary. Treat them as a candidate set for verification, **not** an instruction to apply all of them:

- Customer identity: `20261126161000_mandatory_verified_customer_phone.sql`.
- Admin notification directory and filters: `20261207192000_admin_notification_campaign_directory_reconciled.sql`, `20261207192100_admin_notification_campaign_filters_reconciled.sql`.
- Admin staff invitation and assistant metrics: `20261207192200_admin_delete_staff_invitation_reconciled.sql`, `20261207192300_admin_assistant_abandoned_cart_metrics_reconciled.sql`, `20261207192400_admin_assistant_subscription_metrics_reconciled.sql`.
- Subscription/branch/coupon authorization: `20261207192500_restore_subscription_management_role_grants.sql`, `20261207192600_enforce_branch_manager_subscription_scope.sql`, `20261207192700_enforce_role_branch_scope.sql`, `20261207192800_coupon_redemptions_branch_scope.sql`.
- Loyalty and marketing capture: `20261207210000_loyalty_redemption_return_current_balance.sql`, `20261207221751_restore_marketing_event_capture.sql`.
- Delivery and theme history: `20261207225303_repair_delivery_status_authorization.sql`, `20261208024503_app_design_version_history_keyset_pagination.sql`.
- Notification redaction and Theme Studio restore/publish: `20261208090000_admin_notification_error_redaction.sql`, `20261208100000_fix_app_design_restore_publish_overload.sql`, `20261208170000_app_design_publish_lock_order.sql`.
- Customer permission, identity-trigger grants, and checkout/refund concurrency: `20261208110000_restore_manager_customers_read_permission.sql`, `20261208150000_harden_identity_trigger_function_grants.sql`, `20261208180000_moyasar_checkout_refund_claim.sql`.

Four additional local-only sources have a saved-catalog classification of a known forward-remediation gap: `20261207090750_customer_websites_admin_read_permission.sql` (read-only `customer_websites.read`), `20261207091621_restrict_revenue_target_direct_writes.sql`, `20261207092731_gate_hr_dashboard_headcount.sql`, and `20261207114325_restrict_app_settings_direct_access.sql`. Keep appSettings unavailable to Admin until a safe allowlist is verified; do not widen its direct policy. Each must be checked against the restored schema and fresh live state.

Two broad/partial gaps need narrower current-state decisions: version `301_delivery_management_center.sql` must not be replayed; compare its constraint and RPC effects and use candidate A only if needed. `20261130160000_marketing_cloud_foundation.sql` must not be replayed; its broad effects were partially represented in the old snapshot. Verify whether `20261207221751_restore_marketing_event_capture.sql` is sufficient and whether its registration/coupon triggers or event rows already exist before considering a narrow replacement. Neither path may mutate existing customer/order/payment/loyalty data during verification.

Five sources currently marked superseded/partially represented need an explicit no-op or narrow-remediation outcome after restored-state comparison: `20261207035321_customer_search_rate_limit_boundary.sql`, `20261207085252_admin_content_view_authenticated_dml.sql`, `20261207110000_app_design_min_app_version_gate.sql`, `20261207130000_customer_product_subscription_rls_scope.sql`, and `20261207190000_theme_screen_preset_overrides.sql`. The latter must not change the active customer theme or publish Modern.

## Other known discrepancies requiring forward-only decisions

- `20261130160000_marketing_cloud_foundation.sql` (SHA-256 `F4971787101E8F6DFA6925E4621753704162A55A34BDF370181449F10ACCAB35`) is broad and only partly represented in the prior catalog. Its registration and coupon-redemption capture effects were absent in that snapshot. **Do not replay it**; derive a narrow forward repair only after fresh function/trigger, migration-ledger, and event-data analysis.
- Version `301_delivery_management_center.sql` (SHA-256 `82F4BE37599A64446C8D5912C88288286186F9BDA7B02C0875A273C1D045146B`) was only partially represented in the prior schema snapshot and is not a candidate for replay. The forward repair in A is the focused reviewed candidate, subject to fresh verification.
- Version `152_admin_customer_avatar_url.sql` is superseded by ledger-applied 208. Do not recreate its obsolete RPC.
- The six reviewed same-version/name conflicts in `MIGRATION_CONFLICT_EFFECT_REVIEW_20261207.csv` have captured effect evidence, but different ledger names do not establish provenance. Do not add duplicate version rows or mark historical versions applied without the full source/effect proof and a tested reconciliation method.
- The rest of the 81 local-only, 19 conflicting, and 50 remote-only entries remain unclassified for SQL effect, dependency, supersession, or forward-only remediation. The execution map is a work index, not an execution script.

## Reconciliation review coverage (current evidence)

- The 81 local-only versions are currently divided into 50 partial structural overlaps with definitions/grants/data unresolved, 20 pending candidates without exact per-file catalog proof, 5 superseded/partially represented, 4 known forward-remediation gaps, and the two specific partial gaps for delivery and marketing. This is a saved-snapshot classification, not proof of present live state.
- The archived migration ledger includes its statement arrays. A controlled PostgreSQL 17.12 analysis database imported only `supabase_migrations.schema_migrations` from the archive; this was **not** the full database restore. It contained 429 rows, 3,496 recorded array statements across 346 non-null arrays (331 arrays were nonempty). A lexer compared recorded remote SQL with the local source and generated `MIGRATION_STATEMENT_EFFECT_REVIEW_20261208.csv` for all 510 reconciliation rows.
- Among the 360 same-version/name pairs, 237 canonically match their recorded remote SQL, 68 have no recorded remote body, and 55 differ. Of those 55, 45 have the same coarse operation/target summary but still have text/body differences; 10 differ in operation shape, specifically versions `005`, `032`, `101`, `102`, `103`, `105`, `106`, `107`, `210`, and `242`. Review those ten first against remote archived schema definitions, ACLs and data effects. Do not label coarse effect-shape matches as equivalent.
- A separate catalog comparison covers 753 latest local function definitions (`MIGRATION_FUNCTION_BODY_REVIEW_20261208.csv`): 17 body-and-attribute matches, 452 matching bodies with attribute text differences, 35 body differences, and 249 with no current catalog definition. Twenty literal invoker/default-invoker differences are semantically equivalent. Sixteen live functions have pinned `search_path` values absent from local source; retain this live hardening. Some body-different functions originate from local-only or conflicting migration candidates, but a matching migration array is not proof of matching current function definitions. Review those diffs on the isolated restored baseline before selecting any migration.
- The statement-effect classifier is a prioritization aid, not a SQL interpreter. Version `242` has 315 remote ledger array entries versus 26 parsed local statements, including many procedural fragments; do not use its coarse summaries to establish equivalence. The two conflicting versions `226`/`227` remain unresolved provenance conflicts even where the coarse target sets overlap.
- Of the 19 name conflicts, 4 sources canonically match the recorded SQL body, 13 have no remote statement body, and 2 differ (versions `226` and `227`). The four matches still do not justify migration-ledger repair without provenance approval. Of the 50 remote-only versions, 5 have current helper sources, 13 preserved legacy sources, and 32 have no exact local source; 17 of the 50 have no recorded remote statement body.
- These statement comparisons are direct migration-history evidence, not proof that current live objects still equal those historical effects. The prior structural object checks found many expected objects but did not fully compare function bodies, grants, policy predicates, trigger actions, or DML effects. The 98 versions without recorded SQL text still require schema/provenance review. Reconcile current definitions against the full archive, perform the isolated restore, then refresh the live catalog before authorizing any batch.

This is why no full, exact production batch can yet be safely approved. The actual effect/provenance gap has been quantified; completing it requires body-level review against a proven restored baseline, not reopening the completed static snapshot collection.

## Minimum execution protocol after gates

1. Verify archive restore and recovery of Storage bytes, deployed function sources, external secret references, and project configuration in an isolated environment. Preserve source hashes and do not print secret values.
2. On the restored instance, compare the migration ledger and catalog to the archived state; execute the full body/effect/provenance review for all 429 remote rows and 460 local files, recording per-version outcomes and hashes.
3. Refresh the live read-only ledger/catalog and verify the isolated findings still apply. Produce a minimal DAG of only required forward repairs. All unresolved or superseded historical sources stay out of the hosted execution set.
4. Rehearse each exact batch transactionally where supported on the isolated restore, then verify RLS, grants/RPC authorization, branch/customer isolation, constraints, event consistency, and application/Edge Function contracts. No batch proceeds on an unexplained diff.
5. Present an approval packet listing only final selected migration file paths and SHA-256 values, dependency order, SQL effects, pre/post assertions, recovery point, and failure/stop procedure. Wait for explicit approval of that exact packet.
6. If approved, apply one batch at a time to the existing project, verify ledger and live behavior after each batch, and stop on any unexpected result. Do not alter business rows or the active theme.

No remote execution command is included because the recovery, complete reconciliation, and approval gates are unmet.
