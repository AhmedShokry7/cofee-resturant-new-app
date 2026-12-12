# Moyasar payment reliability tracker

Updated: 12 December 2026. All changes are local. No production database, live charge, or live refund was touched.

## Production failure scenarios

| Scenario | Implemented recovery | Isolated evidence | Status |
|---|---|---|---|
| Charged, app terminated or restarted | Server-owned checkout intent survives the app; scheduled worker fetches provider by UUID and retries SQL finalization. Customer recovery RPC lists unresolved attempts on reopening and offers a validated bank challenge URL if authentication is still required. | `moyasar-reconcile/index.test.ts`: finalizer crash/retry; Flutter checkout tests | Implemented locally; live device test pending |
| Charged, internet lost | Client keeps outcome pending; worker runs independently, fetches provider state and finalizes. | `moyasar-reconcile/index.test.ts`: provider outage stays unknown | Implemented locally; live outage test pending |
| Provider created payment, response lost | `given_id` UUID is reserved before provider POST and reused; saved-card retry first fetches that UUID. A provider 404 retries POST with the same `given_id`. | `moyasar-charge-saved-card/index.test.ts`: 404 retry uses original UUID; [Moyasar idempotency](https://docs.moyasar.com/api/idempotency) | Implemented locally |
| Repeated Pay taps | Cubit blocks simultaneous saved-card calls; database reservation returns the same UUID to independent requests. | `card_payment_cubit_test.dart`: double tap; `moyasar_attempt_reservation_concurrency_test.ps1` | Implemented locally |
| Multiple devices | Per-user transaction advisory lock serializes checkout allocation by cart revision. Different checkout keys cannot allocate two charges for the same cart. | `moyasar_attempt_reservation_concurrency_test.ps1`: two sessions, lock wait, one row and one UUID | Implemented locally |
| Payment succeeds, order finalization fails | Verified intent remains `captured`; no automatic compensating refund; worker retries idempotent `finalize_moyasar_checkout`. | `moyasar-reconcile/index.test.ts`: injected first finalizer 503, second succeeds, zero provider writes | Implemented locally |
| Webhook missing, delayed, duplicate or stale | Webhook fetches provider status; scheduled worker independently rechecks; captured/finalized states are monotonic. | `moyasar-webhook/index.test.ts`; `moyasar-verify-payment/index.test.ts`: stale state guard | Implemented locally; delivery timing live test pending |
| Backend crashes during target finalization | `finalize_moyasar_target_attempt` commits transaction status with order/subscription effect in one PostgreSQL transaction; worker retries on later runs. | `moyasar_target_finalization_recovery_test.sql`: forced activation failure leaves the transaction pending, then retry captures once | Implemented locally |
| Refund succeeds, response lost | Refund claim is durable; repeated request only GETs provider and never POSTs again; worker compares cumulative `refunded` and finishes the ledger and cancellation. | `moyasar-refund-order/index.test.ts`: timeout, reused pending, already refunded; `moyasar-reconcile/index.test.ts`: lost response and cancellation | Implemented locally; live refund test pending |

## Controls and operations

- Checkout and target attempts are reserved by service-role RPCs before any provider charge. The provider payment ID is Moyasar's documented `given_id` UUID; the same ID is used to fetch and verify the payment. See [idempotency](https://docs.moyasar.com/api/idempotency) and [fetch payment](https://docs.moyasar.com/api/payments/02-fetch-payment).
- Only provider-fetched status, amount, currency and ID can advance a payment. Order ownership and association are checked before accepting client verification. Unknown outcomes stay unresolved.
- The reconciler is authenticated with a separate secret, scheduled by `pg_cron`, rotates due attempts, and checks at most 10 provider records per run. It never creates a charge or refund.
- The admin Payments page has a branch-scoped reliability queue for unresolved payments, paid but unfinalized orders, refund recovery, and discrepancies.
- The admin order detail offers a SAR partial refund. A staff/branch-scoped RPC checks the remaining refundable balance, reserves the exact amount in the ledger, and the Edge Function confirms provider cumulative refunds. A partial refund leaves the order open.
- Refund claims persist a provider-dispatch marker before POST. The reconciler does not attribute an unmarked external refund to a local claim; it raises a discrepancy for staff review.
- Moyasar documents that a partial refund changes the payment status to `refunded` while `refunded` is cumulative. The webhook now leaves target capture intact on that event and lets the refund ledger reconcile it. See [payment operations](https://docs.moyasar.com/guides/payment-operations) and [refund response](https://docs.moyasar.com/api/payments/05-refund-payment).
- The customer checkout page shows and retries recovery, and blocks a new charge while another attempt remains unresolved.
- Secrets are held in Edge Secrets and Vault. The rollout must provision `MOYASAR_RECONCILE_SECRET`, `moyasar_reconcile_token`, and `core.app_settings.moyasar_reconcile_url` as described in `.env.example`.

## Verification and remaining gates

- 28 focused Deno tests pass using fixtures with network disabled, including saved-card 404 replay, partial refund lost-response, repeat-request, unmarked external-refund, and partial-refund webhook cases. 14 Flutter payment/recovery tests pass with explicit sandbox fixture defines, including a reopened checkout challenge URL guard. Focused Flutter and admin analysis report no issues.
- New migration applied in disposable PostgreSQL; the two-session reservation, target rollback/retry, and partial refund authorization/balance/unknown-outcome SQL tests passed. The admin order detail layout test also passed. Full repository migration replay stops at unrelated old migration `305_delivery_status_security_completion.sql`; later legacy preflight migrations also block a straight continuation. The payment migration was validated separately after applying payment prerequisites.
- Production readiness remains **blocked** until the new functions, migration, cron configuration, merchant settings and app build are deployed and verified together. No live payments or refunds were authorized.
- Merchant activation and authorized live tests remain necessary for Mada/Visa/Mastercard 3DS challenges and frictionless flows, Apple Pay, Samsung Pay, STC Pay, saved-card tokenization, full/partial refunds and real webhook delivery. Native recurring subscription lifecycle and settlement-file reconciliation remain outside this completed reliability implementation.
