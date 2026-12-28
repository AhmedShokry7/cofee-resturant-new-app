# Future rollback runbook — not authorized

## Before destination accepts writes

Keep the source fenced while determining whether destination validation failed. Restore the original app/provider routing only after confirming source and webhook intake state. Resume source workers once, reconcile queued events and lift the source fence under commander approval. Preserve destination evidence. Test this path with synthetic data before cutover approval.

## After destination accepts writes

Never point clients back at the old source snapshot directly. Fence destination writes, durably capture all acknowledged destination changes and provider/webhook state, then prove a reverse delta for new/changed/deleted orders, payments/refunds, stock movements, Auth users, Storage objects and tombstones, queues and idempotency keys. Reconcile each payment with the provider and each business aggregate with the database. Run `node tools/supabase_migration/transition_gate.mjs rollback <private-evidence.json>`; this is a fail-closed evidence check, not an automatic reverse transfer. Only after a complete, verified reverse transfer and approval may source become authoritative again. If that cannot be proven, use forward repair on the destination and keep the source fenced. No automated deletion or project reset is permitted.
