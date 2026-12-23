# Final deployment checkpoint · 2026-12-23

Resume from this file. Do not rerun suites or builds already recorded in the recovery logs. Continue only with the open deployment reconciliation and release gates below. Production project: `webzzasosevzymftgszn` (`cofee-resturant-new-app`, ap-northeast-2, PostgreSQL 17.11). The owner authorized non-destructive Production changes and waived backup verification. Preserve current data. No real charge, order, refund, destructive migration, or payment-provider POST was made.

## Production work completed in this session

The `.env` Supabase access token was used without printing or committing it. `supabase projects list` confirmed the target and authenticated administrative access. A read-only Production SQL readback confirmed the following nine versions and names are in `supabase_migrations.schema_migrations`:

- `20261207192800_coupon_redemptions_branch_scope`
- `20261213110000_secure_public_bundle_view`
- `20261222073903_customer_coupon_breakdown_read_only`
- `20261222210000_guard_admin_payment_confirmation`
- `20261222211000_checkout_payment_and_coupon_guards`
- `20261222212000_coupon_cart_pricing_integrity`
- `20261223113000_isolate_order_and_loyalty_notifications`
- `20261223120000_restore_private_pickup_and_function_boundaries`
- `20261223121000_customer_verified_phone_and_profile_writes`
- `20261223130000_restore_role_permission_grant_guard_live_definition`

The readback confirmed Production `public.coupon_line_breakdown(uuid,text,jsonb)` no longer contains `replace_customer_cart`.

The live Admin permission RPC initially failed the intended authorization checks: it had the owner-role and `admin.role.write` checks but no owner-only permission fence, no self-held-role fence, and no limit on granting permissions the caller did not hold. Added and applied the guarded forward migration `20261223130000_restore_role_permission_grant_guard_live_definition`. Its preflight matched the exact inspected legacy body. Read-only postflight confirmed all three guards are present, `anon` has no execute privilege, and `authenticated` retains execute privilege. The live pickup-slot RPC already qualified its capacity-table slot reference, so `20261221145002` was unnecessary and was not applied. The coupon quote fix `20261221191235` is already in Production's ledger and its live implementation uses the discount target variable; the `20261221133000` local ID is an alias and was not reapplied.

Fifteen Edge Functions were deployed to this same project using `--use-api --yes`, then the live function list was read back. Observed versions: `moyasar-verify-payment` 25, `moyasar-webhook` 22, `moyasar-reconcile` 6, `moyasar-settlement-reconcile` 7, `moyasar-admin-status` 3, `moyasar-prepare-payment` 28, `moyasar-charge-saved-card` 25, `moyasar-refund-order` 7, `moyasar-partial-refund` 3, `moyasar-save-card` 18, `moyasar-delete-card` 18, `admin-ai-agent` 42, `ai-assistant` 64, `admin-ai-learning-worker` 4, `admin-ai-learning-dispatcher` 2. Existing JWT settings were retained. Public HTTP OPTIONS checks returned expected CORS responses on browser functions; webhook and server-only reconcile endpoints reject OPTIONS. No POST or provider transaction was sent.

`deno test --frozen` passed **11/11** for the targeted CORS/refund/Admin AI tests in this deployment session. Prior CI evidence for source commit `84a34c96adf5b96fff7aa71b206590077361ad7c`, full Deno `477/477`, and previous Flutter partial/full results are historical and do not validate current Production end-to-end purchasing. Do not repeat already successful long suites absent new source changes.

## Remaining Production database reconciliation

Do not run `db push`, `migration repair`, or blind SQL. Earlier `migration list --remote` found 527 remote entries versus 592 recognized local entries; `db push --dry-run` stopped because remote versions have no matching local migration files. The following still need exact current-object/precondition reconciliation before application:

- `20261221145002` pickup change was not needed: the live RPC already qualified the capacity table reference and therefore avoided the ambiguity this migration fixes.
- `20261223114000` was not replayed against the stale live Admin function. Its guards were restored by the separately versioned, preconditioned `20261223130000` migration described above.
- `20261221133000` aliases `20261221191235`, which is already in the Production ledger. The live coupon quote implementation uses the PL/pgSQL target variable, so it was not reapplied.

The three reviewed items above are reconciled. Other local-versus-remote migration history differences remain; do not apply unmatched files or repair the ledger to hide provenance. The reconciled migration CSVs and contract matrix remain the deployment index.

## Verification and release limits

No isolated hosted Supabase environment or Moyasar sandbox credentials were available. There is no verified real-provider sandbox customer journey, authenticated Customer-to-Admin persisted order journey, or production-like database integration proof. Do not substitute mocks. No real financial writes were used. The latest complete Customer/Admin suite, release build, and broader CI evidence are recorded in `RESUME.md` and related project logs; the interrupted/partial suites remain partial. Current source changes were not all built as a frozen release artifact after the final deployment changes. Therefore the overall purchasing release decision remains **NO-GO**, despite the successful scoped Production deployment above.

## Immediate resume sequence

1. Check `git status`, latest remote hash, and this checkpoint. Preserve all pre-existing working-tree changes; commit only this checkpoint update in an isolated worktree.
2. Read-only inspect current Production definitions, grants, triggers, and exact preconditions for the three unresolved migration items above. Apply only a reviewed forward change if a concrete defect is demonstrated; read back every resulting object and ledger row.
3. Keep Production smoke checks read-only. Obtain/use an isolated Supabase environment plus actual Moyasar sandbox access to verify payment, checkout, coupons, concurrency, recovery, and Admin persistence end to end.
4. For any source change, run only relevant targeted tests. Do not claim full-suite, static-analysis, build, CI, or sandbox success unless newly observed. Preserve the earlier successful evidence without rerunning it unnecessarily.
5. Update this checkpoint with exact evidence and external blockers. Do not declare GO until unresolved P0/P1 purchasing defects and the end-to-end release gates are cleared.
