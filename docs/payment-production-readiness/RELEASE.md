# Hosted payment handover · Sandbox only

The December 14 authorization supersedes the historical proposal below. It applies to the existing project only. See [the deployment tracker](IMPLEMENTATION_TRACKER.md) for ledger mapping. Do not execute the original five or eleven inputs again. The project has no confirmed isolated financial test tenant.

## Actual deployment

All eleven functions were active. The JWT endpoints are prepare-payment v22, charge-saved-card v22, verify-payment v22, partial-refund v1, refund-order v4, delete-card v16 and save-card v16. Public entrypoints are token-callback v17 and webhook v19. Internal endpoints are reconcile v2 and settlement-reconcile v4. Each has the moyasar- prefix. Webhook and worker requests authenticate inside the handler. Empty requests returned 401 on ten endpoints and 200 on the static callback. The sandbox key succeeded on read-only settlement and webhook listing. The expected URL was listed for paid, failed and refunded events. No payment event was synthesized.

Workers use a fresh random ticket per dispatch with only its hash retained in payments.moyasar_worker_dispatch. The earlier static Vault token design is retired because the network queue has broad grants. Do not use the old URL settings or shared token instructions. The database binds the destination to the project reference. The worker can claim a matching ticket once for up to 45 seconds. Keep MOYASAR_ISOLATED_SETTLEMENT_FIXTURE unset on the business project.

## Containment and verification

1. Stop new submissions. Disable only the affected rows in payments.moyasar_worker_dispatch by worker name. Confirm no active request remains. Do not cancel or repeat an uncertain refund. Keep incoming evidence and verify every unsettled provider ID.
2. For notification problems stop delivery through the activation gate. Use the saved events-containment.sql only after verifying the exact six triggers and prior dispatch definition. It preserves all event and customer rows. No activation record exists in Sandbox.
3. The private checkpoint holds eight prior Edge bundles and JWT settings. Revert only after matching database compatibility. The previous preparation endpoints cannot populate snapshots. Never put them back in front of the snapshot constraint independently. Disable routes without a prior version. Do not expose the older endpoints to active attempts during recovery.
4. The rehearsed containment.sql is for an empty Moyasar ledger only. Disable the two workers and contain the later event layer first. It restores the original finalizer and cart repricer, checks original function hashes, removes only payment-specific schedules and revokes new RPC access. Keep additive records and migration history. If any attempt exists stop and forward-repair instead. Never run the local fixture or test bootstrap on a hosted database.
5. Confirm unchanged cart conflict response and cart RPC fingerprints, branch access, order counts, provider totals and catalog HTTP responses. Observe idle transaction counts, job executions and denied calls. The remaining physical backup and business disaster-recovery exercise must be completed by the project owner before Live.
