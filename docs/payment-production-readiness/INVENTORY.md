# Payment deployment order

Review in order. Names below index static declarations only. Inspect grants, dynamic SQL, schedules and dependencies in the hashed SQL before approval.

## 20261212120000_moyasar_durable_attempt_reservations.sql

SHA256 6F37D7F90CB3A9379780261108D75697D78217CB300A1B479D3646061A0A605D

- public.reserve_moyasar_checkout_intent
- public.reserve_moyasar_target_attempt
- public.finalize_moyasar_target_attempt
- public.moyasar_reconciliation_issues
- public.moyasar_reconciliation_candidates
- public.touch_moyasar_reconciliation
- public.admin_moyasar_reliability_queue
- public.customer_moyasar_attempts
- public.finalize_moyasar_refunded_order
- public.identify_moyasar_refund
- public.mark_moyasar_refund_dispatched
- public.admin_prepare_moyasar_partial_refund
- public.dispatch_moyasar_reconciliation

## 20261212130000_moyasar_settlement_reconciliation.sql

SHA256 E7111B66FED96933F174B42E5DFC9071C44FA17D71DFB2595654F1F8C6A2A9A5

- payments.moyasar_settlements
- payments.moyasar_settlement_lines
- payments.moyasar_settlement_issues
- payments.moyasar_settlement_scan
- public.claim_moyasar_settlement_scan
- public.finish_moyasar_settlement_scan
- public.moyasar_settlement_next_page
- public.record_moyasar_settlement_page
- public.finalize_moyasar_settlement
- public.admin_moyasar_settlement_report
- public.admin_moyasar_unsettled_payments
- public.admin_request_moyasar_recheck
- public.dispatch_moyasar_settlement_reconciliation

## 20261212182145_moyasar_immutable_checkout_snapshot.sql

SHA256 54A849622A0502BBC0E3AD2AA847DA10E760713E1E320A9B7483F39BE57F3C25

- public.guard_moyasar_checkout_snapshot_immutable
- tr_moyasar_checkout_snapshot_immutable
- public.reserve_moyasar_checkout_intent
- public.finalize_moyasar_checkout
- orders.reprice_cart

## 20261212210000_moyasar_settlement_count_integrity.sql

SHA256 05EC9BE2E50DF37446F9B0CC5D7C0EE8C8C187D036B0E974B1BC7281B02E563C

- public.finalize_moyasar_settlement

## 20261212211500_moyasar_settlement_report_filters.sql

SHA256 E18A95DF852BBE7F1588E0D8294407A90130E3BD5CE5FA72921C1F796323EE47

- public.admin_moyasar_settlement_report

## 20261214092000_moyasar_reservation_conflicts.sql

SHA256 800BF1C463DF81D53347D8BCD71578A1584D6DDE0F33BEE805C0C7FC5E11AF0A


## 20261214092100_moyasar_refund_dispatch_evidence.sql

SHA256 00C11A64DE646CB58C6D45854988C31F201B17B185B4E3F7183AA56FD8ECC81B

- public.moyasar_refund_was_dispatched

## 20261214092200_customer_refund_history.sql

SHA256 6429AC97D02C634138D89EE7D7D06D416DB1751F8E27F9B152AB213EA261C08C

- public.customer_refund_history

## 20261214092300_moyasar_bounded_recovery.sql

SHA256 8E3ED92B1DACFB9EB253ABC31875C8A22F8A8A140098682114893A3532E1D2CE

- payments.moyasar_recovery_schedule
- public.moyasar_reconciliation_candidates
- public.admin_request_moyasar_recheck

## 20261214092400_moyasar_refund_review.sql

SHA256 42229852EC1DCD263A1FBAB889D9D496B27B6834AA41F1EF7CAD619378A70D8A

- payments.refund_policy
- payments.refund_reviews
- public.admin_refund_policy
- public.admin_request_refund_review
- public.admin_decide_refund
- public.admin_refund_reviews
- payments.bind_refund_review
- bind_refund_review

## 20261214092500_admin_payment_report.sql

SHA256 18A2F8F49AA8E3A28045FBA03BB0D895ECEC7E1600381B9E74101140D902B447

- public.admin_payment_report

## Pending local payment follow-up · 15 December 2026

These local migrations have not been applied to the hosted project. Apply only after review, in timestamp order, and only after confirming the live `supabase_migrations.schema_migrations` history does not already include an equivalent consolidated deployment.

The hosted ledger contains payment versions `20261214143850` (the consolidated cutover), `20261214144444` (worker tickets), `20261214150219` (transition notifications), and the applied card correction recorded below. It does **not** contain the pending local migrations listed here. Hosted version `289` remains `favorite_product_alerts`; the Admin directory migration was coordinated and assigned local version `20261215100000` without changing the hosted favorite migration.

### 20261214195242_admin_moyasar_control_status.sql

SHA256 `F678CDB52BD87C4A0D53CB99A853972A74A972E454F0CA2E64DD2539B7700017`

Pending hosted. Adds the authenticated, branch-scoped operational status RPC. Depends on the deployed worker-ticket and transition-notification records plus existing payment report objects.

### 20261214201934_admin_moyasar_operational_controls.sql

SHA256 `681C7E9EB04309A0E374DB3AAAEE2103592ED7CA14095E44285A5D8112BC8FA9`

Pending hosted. Depends on the status/control objects and existing Admin permissions. Adds guarded payment suspension, method configuration audit, entry gate and database-side reservation/payment-entry enforcement. Any local Edge function that calls `moyasar_payment_entry_gate` must be deployed only after this migration is installed and verified.

### 20261215001500_payment_bank_reconciliation.sql

SHA256 `80FF4FB44CDE07AA9A8CABE293B3BF2CD6D025315831B2C93945A5BDF97B38E1`

Depends on the existing Moyasar settlement tables and Admin identity/branch permissions. Adds bank statement import, matching, approval, audit and report RPCs. Provider settlements remain distinct from independently confirmed bank deposits.

### 20261215013000_moyasar_refund_allocation.sql

SHA256 `F142DA35FE17CDA0E8AA602B16EE091D3A6F15701CE433F8FF1CEEBB5379735A`

Depends on `20261212182145_moyasar_immutable_checkout_snapshot.sql`, `20261214092400_moyasar_refund_review.sql`, the financial refund foundation and Admin audit/permission tables. Contains immutable per-unit refund allocation, review, adjustment and post-success effects. This version includes the tested prior-refund total and SQL alias corrections. The feature remains disabled unless a branch policy is explicitly configured. Rollback is safe only while all new allocation/snapshot data is empty; otherwise recover forward and retain audit/financial evidence.

## Applied standalone card correction · 15 December 2026

Hosted Supabase registered `20261215094325 / moyasar_card_not_saved_only_by_default` using the prepared, fingerprint-guarded SQL. The source migration is now [20261215094325_moyasar_card_not_saved_only_by_default.sql](../../supabase/migrations/20261215094325_moyasar_card_not_saved_only_by_default.sql), SHA256 `9E4922860DDE1289E4D91F94C316F080CF75D6A1CB32446261953809A6EE97AC`. The originally prepared filename/version `20261215020000` is archived locally under `.tmp/payment-card-correction/` to preserve evidence; it is not pending or to be pushed separately.

The change updated exactly one `payments.payment_methods` row: `card.requires_saved_card` from true to false. The active/online flags and creation timestamp are unchanged. `mada` and all six other payment methods match their pre-change fingerprints/timestamps. No Edge function, permission, grant, or security function was changed. The approved SQL, original full migration ledger/payment-method rows, and post-change evidence are in `.tmp/payment-card-correction/`. No Edge deployment is required.

### Deployment containment

- None of the entries under **Pending local payment follow-up** above has been run against the hosted project. The standalone card correction in the section above is already applied. The eleven original migration inputs represented by the deployed consolidated payment cutover must not be replayed.
- **Edge deployment order:** apply and verify `20261214201934_admin_moyasar_operational_controls.sql` (the payment-entry gate schema/RPC) before deploying any local Edge bundle that calls `moyasar_payment_entry_gate`. Then deploy only the dependent, reviewed functions. This gate is independent of the standalone card row correction; no Edge deploy is needed for that correction.
- Resolved 2026-12-15: hosted version `289` remains `favorite_product_alerts`. The separate Admin directory migration is now `20261215100000_admin_customer_staff_directory_pages.sql`, after checking local and hosted version inventories. The favorite alerts migration and ledger are unchanged; the directory migration remains unapplied to hosted Supabase.
- Back up the hosted schema/function definitions and migration ledger before the separately approved deployment, use the existing two-second lock and bounded statement timeout conventions, verify each stage, then retain the rollback/containment package. Never roll back after allocation data is written; use forward repair.

## Deployment package reconciliation · 15 December 2026

Read-only Supabase migration and Edge Function inventories were refreshed for project `webzzasosevzymftgszn`. The hosted ledger confirms `20261214081019/cart_conflict_legacy_http_409`, consolidated payment cutover `20261214143850`, `20261214144444/moyasar_worker_tickets`, `20261214150219/moyasar_transition_notifications`, and `20261215094325/moyasar_card_not_saved_only_by_default` are already registered. Hosted version `289` remains `favorite_product_alerts`. The five settlement/checkout and six payment follow-up inputs in the sections above are represented by the consolidated cutover; do not replay those originals.

Pending, unapplied local payment migrations remain exactly these four, in timestamp/dependency order:

1. `20261214195242_admin_moyasar_control_status.sql` — SHA256 `F678CDB52BD87C4A0D53CB99A853972A74A972E454F0CA2E64DD2539B7700017`. A local rollback is now present at `supabase/rollback/20261214195242_admin_moyasar_control_status.sql`; it refuses to run until the dependent operational-controls migration is rolled back.
2. `20261214201934_admin_moyasar_operational_controls.sql` — SHA256 `681C7E9EB04309A0E374DB3AAAEE2103592ED7CA14095E44285A5D8112BC8FA9`. This adds the payment-entry-gate RPC. Apply and verify it before any local Edge function version that calls the gate.
3. `20261215001500_payment_bank_reconciliation.sql` — SHA256 `80FF4FB44CDE07AA9A8CABE293B3BF2CD6D025315831B2C93945A5BDF97B38E1`.
4. `20261215013000_moyasar_refund_allocation.sql` — current SHA256 `F142DA35FE17CDA0E8AA602B16EE091D3A6F15701CE433F8FF1CEEBB5379735A`. This replaces the stale `04C97F…` hash previously recorded above. The exact current hash has now passed the fresh isolated PostgreSQL 17 replay recorded in the closure acceptance below. Keep the allocation feature fail-closed and do not roll back after allocation state exists.

The payment-entry gate callsites are `moyasar-prepare-payment` and `moyasar-charge-saved-card`; the deployed versions remain active and are not changed by this local preparation. If deploying their gate-aware local versions, apply/verify migration `20261214201934` first, then deploy and verify those two functions. Recovery, verification, refund and webhook handlers are not gated by the new-entry suspension control.

Read-only Edge source comparison adds these deployment dependencies: hosted `moyasar-prepare-payment` v22 and `moyasar-charge-saved-card` v22 do **not** yet call the entry gate; hosted `moyasar-webhook` v19 does not have the local receipt lifecycle; hosted `moyasar-reconcile` v2 and `moyasar-settlement-reconcile` v4 do not have the local worker-run lifecycle; `moyasar-admin-status` is not deployed. The local hashes to review after migration `20261214201934` are:

| Function/source | Local SHA256 | Dependency |
|---|---|---|
| `supabase/functions/_shared/moyasar.ts` | `C837045477E102DF89E3B743878C3597B5D5572ABE4E1806A78779D31B168912` | Shared bundle source |
| `moyasar-admin-status/index.ts` | `50A26933DDCE8195E613354B3AFD7B2C416E4014D9F03F7D4815FB3334AE6CE5` | `public.admin_moyasar_control_status_v2()` |
| `moyasar-prepare-payment/index.ts` | `5302E7E20677E1C3B378EB2D5F529325A99ADDC3C03073E2123498BE2099C93C` | `moyasar_payment_entry_gate()` |
| `moyasar-charge-saved-card/index.ts` | `9B9A36CA4D0CC9F6D9898F36EC71A462ED0B33730D2FBB4B67565FC7A1DF7E91` | `moyasar_payment_entry_gate()` |
| `moyasar-webhook/index.ts` | `E8F1826FE2571F434961F43C38D64B4082DF8AC87228BAF412E33EDEE2F74345` | webhook receipt RPCs from `20261214201934` |
| `moyasar-reconcile/index.ts` | `4A74D7AA1BD8811366A1EDD6AF2DE06E77752DECFC5154001E2920CC6B28138F` | worker-run RPCs from `20261214201934` |
| `moyasar-settlement-reconcile/index.ts` | `1E9037BBAC9B68861B28282C0C5EE07642779BC3C4208E4C853D4BDFC029111C` | worker-run RPCs from `20261214201934` |

The local/hosted source comparison found `moyasar-partial-refund`, `moyasar-refund-order`, and `moyasar-verify-payment` source unchanged after line-ending normalization, so they are not in this pending Edge bundle. The local Deno 2.9.9 toolchain is available; the full Moyasar Edge suite and the gate-dependent function slice passed as recorded below. Hosted deployment approval remains outstanding.

The independent Admin directory migration `20261215100000_admin_customer_staff_directory_pages.sql` remains unapplied and separate from the payment sequence; SHA256 `FC2F771121BFAF8736DEC92490E738B3977F2DFE4F3E7A163878023F62E1B50F`, rollback at `supabase/rollback/20261215100000_admin_customer_staff_directory_pages.sql`. It does not resolve or replace hosted version 289.

This package is prepared for review only. No hosted schema, Edge function, scheduled job or business data was changed during this reconciliation.

## Final local acceptance and owner approval set · 15 December 2026

The current, exact refund-allocation migration hash above passed a fresh local replay using the captured-hosted-state compatibility fixture. The replay used project-local PostgreSQL 17.12, applied 499 CLI-numeric migrations, ran 60 SQL behavior tests and all 9 multi-session concurrency suites, and completed rollback/containment checks with `Failures: 0`. Refund-allocation concurrency passed: two same-line claims serialized, one reserved the last unit, and the competing request failed closed. Report: `.tmp/closure-full-pg17-20261215/replay-report.txt`.

This is **captured-hosted-state-compatible replay, not pristine installation acceptance**. The harness flag `-CapturedHostedStateFixture` fingerprints and supplies historical hosted function state and installs the legacy phone-test fixture before selected compatibility checks. A separate no-fixture run stopped at `305_delivery_status_security_completion.sql` with `function "public.admin_delivery_set_status(uuid,text)" does not exist`; the local migration directory has no `303_*.sql` source. That failure does not invalidate the captured-state replay and must not be reported as a clean-install pass. The failed no-fixture report is `.tmp/closure-final-pg17-20261215/replay-report.txt`.

The exact pending payment schema set for one approval is these four migrations, in order:

1. `20261214195242_admin_moyasar_control_status.sql` — `F678CDB52BD87C4A0D53CB99A853972A74A972E454F0CA2E64DD2539B7700017`.
2. `20261214201934_admin_moyasar_operational_controls.sql` — `681C7E9EB04309A0E374DB3AAAEE2103592ED7CA14095E44285A5D8112BC8FA9`.
3. `20261215001500_payment_bank_reconciliation.sql` — `80FF4FB44CDE07AA9A8CABE293B3BF2CD6D025315831B2C93945A5BDF97B38E1`.
4. `20261215013000_moyasar_refund_allocation.sql` — `F142DA35FE17CDA0E8AA602B16EE091D3A6F15701CE433F8FF1CEEBB5379735A`.

The exact pending Edge deployment set is six local functions: `moyasar-admin-status` (after migration 1), then `moyasar-prepare-payment`, `moyasar-charge-saved-card`, `moyasar-webhook`, `moyasar-reconcile`, and `moyasar-settlement-reconcile` after migration 2. Their per-entry source hashes and RPC dependencies are in the table above. The two entry-gate callers passed focused Deno tests **15/15** in `.tmp/final-edge-gate-tests-20261215.log`; the previously completed full Moyasar Edge suite remains **46/46**. Keep `verify_jwt` settings and all authorization checks unchanged. Use only the existing Sandbox key configuration; the functions require the existing `MOYASAR_MODE=sandbox` and test secret, whose values are not recorded here.

The unrelated `20261215100000_admin_customer_staff_directory_pages.sql` remains a separate, unapplied Admin migration (`FC2F771121BFAF8736DEC92490E738B3977F2DFE4F3E7A163878023F62E1B50F`) and is not part of this payment approval set. No hosted changes or deployments have been made. One explicit owner approval is required before applying the four migrations to project `webzzasosevzymftgszn` and deploying the six named functions.

## Hosted deployment completed · 15 December 2026

**This section supersedes the earlier “prepared for review only / no hosted changes” status above.** Following explicit owner approval, the four payment migrations and the independent Admin customer/staff directory migration were applied to project `webzzasosevzymftgszn`. The payment-entry gate migration was applied and verified before any dependent function deployment. Final hosted ledger versions match the exact five local migration filenames; each source SHA-256 above was rechecked before application. The connector initially generated an execution-time version for each operation; after confirming the one uniquely named MCP-created ledger row and absence of the source version, its ledger version was corrected to the reviewed source filename version while preserving the recorded SQL statements. No migration source was re-applied to correct the ledger.

Applied versions, in order: `20261214195242`, `20261214201934`, `20261215001500`, `20261215013000`, and separate Admin stage `20261215100000`. The full hash and per-stage verification report is `.tmp/supabase-deployment-20261216/deployment-report.md`; pre-deployment hosted ledger, deployed function inventory, targeted SQL definitions/ACLs, table/RLS state, payment method flags, permission assignment counts, scheduled jobs and baseline data counts are in the same evidence directory.

The six reviewed Edge bundles are ACTIVE: `moyasar-admin-status` v1 (`verify_jwt=true`), `moyasar-prepare-payment` v23 (`true`), `moyasar-charge-saved-card` v23 (`true`), `moyasar-webhook` v20 (`false`), `moyasar-reconcile` v3 (`false`), and `moyasar-settlement-reconcile` v5 (`false`). The control-status function calls `admin_moyasar_control_status_v2`, so its deployment followed the operational-controls migration. Deployed bundle fingerprints and runtime checks are in the deployment report.

Post-deploy project status is `ACTIVE_HEALTHY` on PostgreSQL 17.11; Supabase health issues returned none. Read-only product/category/branch REST requests returned HTTP 200. Products (133), categories (6), branches (1), orders (1), profiles (2), and staff (1) match the pre-deployment snapshot; two published design versions remain. Existing reconciliation and settlement jobs stayed active at their original schedules; the two new retention jobs are active. Within the observed 16:04–16:18 UTC window, scheduled reconciliation and settlement calls returned 200, there were no HTTP 504s, and no ungranted locks.

No order, payment, refund, bank statement, business-data write, secret change, or Live activation occurred. Hosted Moyasar secret mode is not exposed through the connected read tools and was not changed. New `payments.methods.configure`, `payments.suspension.manage`, and `payments.config.read` permission codes currently have no role assignments; the owner must assign them only to approved staff roles before using those corresponding control actions. Refund allocation remains disabled until an explicit branch policy is configured. Authenticated Admin UI flows were not exercised without a staff session. The local CLI-linked dump/list path returned 401 invalid access token; the targeted connector SQL snapshots are preserved.



Current-source artifact refresh and focused test results: see .tmp/supabase-deployment-20261216/deployment-report.md section **Current-source Customer handover refresh**. The Customer release string fix corrected a localization test failure; focused tests passed. Updated signed Customer APK/AAB hashes are recorded there. No emulator was taken over.


Operational acceptance follow-up (16 Dec 2026): see .tmp/supabase-deployment-20261216/deployment-report.md, section **Operational acceptance follow-up**. Current Customer final regression is 1,841 passed / 44 skipped / 0 failed. Owner permissions are implicit; no financial grants or refund policy were added. Hosted Sandbox mode, authenticated Admin workflows, isolated OTP/order/payment acceptance, and Profile instrumentation remain pending the owner actions described in that report.
