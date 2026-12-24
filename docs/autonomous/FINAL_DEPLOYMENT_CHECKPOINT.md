# Final deployment checkpoint · 2026-12-23

## Subscription pickup fulfilment · 2026-12-24

Production webzzasosevzymftgszn migration20261224200938, ledger586→587.
Additive preparation queue only:3 RLS tables, sequence,7 authenticated RPCs,
2 private helpers, notification trigger and Realtime entry. No existing
function replaced. Target/ledger/collisions/backup verified, isolated SQL,
concurrency and empty recovery/reapply/populated refusal proved; all9 deployed
function hashes/authority and old dependencies/ACLs/business baselines checked.
Real pickup requests0, entitlement26/used0/reserved0, orders10/payments9 unchanged.
Customer124/Admin41 tests and scoped analyses clean. Debug35.9s APKcb2f5ad5
installed; final Admin Web93.5s build ready (no hosted deployment). The actual
686 SAR attempt now captured/server-verified, subscription active. No live
pickup/credit consumption or payment-provider POST by tools. Full evidence,
hashes, exact recovery and verification limits:
[SUBSCRIPTION_PICKUP_REQUESTS_20261224.md](SUBSCRIPTION_PICKUP_REQUESTS_20261224.md).

## Customer same-day pickup and branch/cart correction · 2026-12-24

Production webzzasosevzymftgszn migration20261224071742, ledger584→585.
Three existing function definitions replaced, private effective-window helper
and authenticated today-schedule RPC added; definitions/owners/semantic grants
verified against isolated output. Exact backup restore/reapply proved first.
Pickup windows/configuration rows unchanged: Abo0, Bathan6. General branch
hours are not a fallback. Client151 tests, final analysis and Debug43.2s build
passed; APK1f95c0f5 installed. [Scoped native/recovery evidence](BRANCH_CART_PICKUP_20261224.md).
No order/payment submitted by our tools; initial empty cart/Bathan restored.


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

## 2026-12-23 continuation — owner-authorized full reconciliation

The owner reported that Codex had damaged the application, authorized stopping Codex by force, and authorized executing all remaining work on the live Production project `webzzasosevzymftgszn`. Codex desktop processes were stopped (only the Windows sandbox service remains). HEAD `3158c92d6` was clean before and after. Every change below was applied one migration at a time through the Management API with a precondition ledger check, a ledger row insert, and a read-back verification. No `db push`, no ledger repair of historical rows, no data deletion, no real charge/order/refund.

Applied and verified in Production (38 new ledger rows; ledger 542 -> 580):

- Security: `20261213120000_revoke_exposed_customer_rpc_execute` — `anon`/`authenticated` can no longer execute `recall_learned_answer`/`remember_answer` overloads (service_role only, matching Edge usage); `coupon_availability()` revoked from `anon`/`public`, kept for `authenticated`+`service_role`. Remaining anon-callable SECURITY DEFINER functions are only the intentional `admin_invitation_lookup`, `product_review_list`, `product_review_summary`.
- Realtime (publication 5 -> 43 tables): `20261222170000_delivery_branch_revision_invalidation`, `20261222171819_customer_shell_realtime_dependencies`, `20261222180100_admin_inventory_revision_invalidation`, `20261222180525_customer_subscription_realtime_dependencies`, `20261222190000_admin_catalog_realtime_dependencies`, `20261222130000_admin_dashboard_realtime_dependencies`.
- AI fence: `20261222171023_admin_ai_learning_ingest_capacity_fence`.
- Customer/runtime: `310_admin_loyalty_points_excel`, `312_admin_delete_custom_role`, `20261213100000_customer_bundle_atomic_mutations`, `20261213130000_account_deletion_claim_leases`, `20261215140000_sms_hook_delivery_deduplication`, `20261216100000_sms_operational_controls`, `20261216110000_enforce_sensitive_customer_reauthentication` (live policy already had `require_recent_reauthentication=true`, `reauthentication_max_age_seconds=300`; the constraint and identity helpers were missing).
- HR (23 files, in version order): `20261221134441` through `20261222160000` as listed in the ledger read-back. Result: 36 HR tables, all with RLS. HR policy/RPC installation only — no policy was activated and no employee/payroll data was created or changed; activating money/statutory policies remains an owner/legal decision.
- Deleted from Production: test Edge Functions `phase13-test-checkout` and `phase13-test-payment` (23 real functions remain; sources stay in repo).

Deliberately not applied, with live evidence:

- `297`/`298` delivery-zone polygon migrations: live `resolve_delivery_zone` already orders by `priority` via `core.zone_covers_point`, and `delivery_zones_for_branch` already returns `polygon`. Applying them would regress the live geographic implementation.
- `20261221200000_hr_private_employee_documents`: its `admin_hr_archive_employee_document(p_document_id) returns jsonb` conflicts with the deployed `(p_id) returns void` contract that the current Admin app calls (`params: {'p_id': ...}`). The deployed-contract bridge `20261222110000` was applied instead.
- Aliases already live under remote versions (verified by object/literal comparison): Admin AI task migrations (remote `20261222094xxx`/`20261222095xxx`), `313`, `314`, `20261221133000` (remote `20261221191235`), `20261221145002` (live pickup RPC already qualifies `orders.pickup_slot_capacity.slot_start`), `20261223114000` (superseded by `20261223130000`), checkout-reuse and corpus/dispatch migrations.

Verification observed in this session (not historical):

- Code RPC inventory vs live catalog: 415 unique `rpc(...)` names in Customer lib + Admin lib + Edge functions; **415 present, 0 missing** (was 389/26 missing).
- `flutter analyze --no-pub` Customer: exit 0, no issues (145.6s). Admin: exit 0, no issues.
- Live read-backs: ledger 580 rows; realtime publication 43 tables; HR 36 tables all RLS; reauth helpers present with correct grants; DB size 47,969,971 bytes.
- Migration list after: 472 matched, 121 local-only (aliases/historical/superseded above), 103 remote-only (no local source; unchanged).

Still open (unchanged by this session):

- No Moyasar sandbox or isolated Supabase environment: no real-provider payment/webhook journey has been verified. Purchasing release remains **NO-GO** for store release until that evidence exists.
- Full Flutter test suites and release builds were not rerun in this session; only analysis and live object verification were observed.
- `_reset_backup` schema (63 empty tables, not exposed via Data API) and `quote_checkout_legacy` (service-role only, contains the old `v.discount` bug) remain for an explicit owner cleanup decision. Neither affects the running apps.
- Historical ledger divergence (121 local-only / 103 remote-only) remains documented provenance debt; do not `db push` or repair it away.

## 2026-12-23 session 2 — sandbox verification, cleanup, fresh build, full suites

Owner instructions this session: (1) keep the app on sandbox working correctly, with only the production switch left until after the client demo; (2) execute the remaining cleanup in the project's interest; (3) activate HR policies, legal review afterwards; (4) run the full suites. Final goal: customer app working correctly against Production (prices, coupons, payment reachability).

Sandbox/payment verification (observed live):

- Edge secrets present by name: `MOYASAR_SECRET_KEY`, `MOYASAR_MODE`, `MOYASAR_ENABLED_PAYMENT_METHODS`, `MOYASAR_MERCHANT_VERIFIED_METHODS`, `MOYASAR_WEBHOOK_SECRET_TOKEN` (values are digest-rendered by the CLI and were not recorded).
- `moyasar-prepare-payment` probes: OPTIONS returns 204 with CORS headers; unauthenticated POST returns 401. No payment POST was sent.
- Client gating (`MoyasarCheckoutConfig.isConfigured`): development+sandbox+`pk_test_` or production+production+`pk_live_`. `.env.flutter.json` is development/sandbox with a `pk_test_` key and `USE_MOYASAR=true`. `.env.production` currently has no live Moyasar publishable key, so a production-mode build would correctly leave payments disabled until the owner supplies the live key at launch time. The sandbox demo path needs no further server change.
- Customer REST probes as `anon` (publishable key): `products` returns active rows with `base_price` values; `branches`/`categories` return rows. `branch_product_pricing` base table has **0 rows** (75 active products), so branch overrides/discounts are empty and the client falls back to `base_price` by design. Coupon/quote contracts verified live: `validate_coupon`, `validate_coupon_for_cart`, 7-arg `quote_checkout`, and `coupon_availability` all grant `authenticated` with the exact signatures the current Dart code calls. Conclusion: HEAD code and the live schema agree; the previously installed APK predated the recovery commits. A fresh release APK was built from HEAD with `.env.flutter.json` (sandbox) defines after deleting the stale generated `GeneratedPluginRegistrant.java` (debug `integration_test` registration): `build/app/outputs/flutter-apk/app-release.apk`, 86,420,124 bytes, 2026-12-23. It is a demo/sandbox artifact, not a store-signed release.

Cleanup executed (owner item 2):

- Dropped schema `_reset_backup` after exact-count verification that all 63 tables contain 0 rows and no external dependents exist.
- Dropped `public.quote_checkout_legacy` (single overload; no reference in `lib/` or `supabase/functions/`; execute was already denied to `anon`/`authenticated`/`service_role`).
- Database size: 47,969,971 -> 47,552,179 bytes. Postflight: schema and function absent.

HR policy activation (owner item 3) — not fabricated:

- All 36 HR tables exist with RLS and all 415 code-called RPCs are present live, but `hr.leave_policy_versions`, `hr.payroll_proration_policy_versions`, and `hr.settlement_policy_versions` contain **0 rows**, as do employment/payroll/leave business tables. There is no existing draft to approve. Activating policies requires the owner's actual values (leave days per type, proration rule source/content, settlement formula source). None were invented. As soon as the owner supplies them, drafts can be inserted and approved through the installed RPCs, then reviewed legally.

Full suites observed in this session:

- Customer: `flutter test --no-pub --concurrency=1` exit 0 — **2,345 passed, 0 failed, 44 skipped** (isolated-credential integration cases).
- Admin: exit 0 — **2,242 passed, 0 failed, 5 skipped**.
- `flutter analyze --no-pub`: Customer clean (145.6s), Admin clean. Release APK built (above). KGP warning for `flutter_image_compress_common` remains non-fatal.

Remaining gates before a store release (unchanged in substance):

- Authenticated sandbox payment journey (test card, 3DS, webhook, reconciliation) still needs a real test session/credentials; structural verification above does not substitute for it.
- Production launch: supply live Moyasar publishable/secret keys via the production build workflow and flip `MOYASAR_MODE=production`; payments stay safely disabled until then.
- HR policy values from the owner (see above), then legal review.
- Store signing keys are not present in this repository checkout.

## 2026-12-23 continuation — pickup RPC ambiguity actually applied

Correction to the earlier claim in this file that the live pickup RPC was
already qualified: the read-back body qualified only the left side
(`orders.pickup_slot_capacity.slot_start=slot_start`); the unqualified right
side still collides with the PL/pgSQL OUT variable, reproducing SQLSTATE
42702 against Production for branch Bathan
(`754361f6-f3f8-4022-9039-2904ccab7067`, 6 enabled windows).
At the owner's explicit request, migration
`20261221145002_fix_ambiguous_pickup_slot_capacity_lookup` was applied as a
single `CREATE OR REPLACE FUNCTION` through the Management API, its ledger
row was inserted, and read-backs confirmed `v_slot_start`, preserved
`authenticated` execute (anon denied), 95 slots for Bathan tomorrow and 12
pickup days in the next 14. App-side follow-ups in the same session: pickup
load failures are now recorded via `SafeDiagnostics`, checkout no longer
force-requotes on route re-entry when inputs are unchanged, the cart page
prefetches the settled quote in the background, and the pickup timing
options use the same pill radius as the fulfillment options.

## Customer cart automatic-bundle correction · 2026-12-23

Applied/read back `20261223172306_support_automatic_bundle_prices_in_carts` to
`webzzasosevzymftgszn`, ledger583→584. Exact inspected upsert/inner repricer
functions only; no business rows edited. Selected-branch automatic component
pricing now honors NULL bundle_price; explicit prices and all security guards
retained. Scoped backups, isolated contract and exact restore/reapply verified
before deployment. Owners/ACLs and two expected postflight hashes matched.
Client stale-read/pending-operation fix installed;139 tests, final targeted
analysis/Debug build and real bundle mutation/branch/coupon/cold-restore checks
passed. Original Madrid1×20 restored, no pending ops, Checkout ready. No
order/payment by these tools. This is scoped cart acceptance, not a purchasing
release GO. See `CART_MUTATION_REGRESSION_20261223.md` for exact artifacts/limits.
