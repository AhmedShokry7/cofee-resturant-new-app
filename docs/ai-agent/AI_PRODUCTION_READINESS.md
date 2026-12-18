# AI Production Readiness

**Decision: NOT READY.** This document records the state assessed on 2026-11-30.

Current implementation has an Edge provider proxy, usage telemetry, scoped assistant reads, and preview/confirm RPCs for selected operations. A bounded model-driven read-only tool orchestrator is now implemented for four existing RPCs. It lacks model-invokable write previews, a verified provider/model connection, persistent admin tasks/conversations, full-domain coverage, broad evaluation evidence, complete visual QA, and live scenario evidence.

Database deployment is blocked by the documented migration divergence and absence of a verified restorable backup/PITR. A fresh read-only CLI query labeled the linked target `production` and found no Supabase branches, while the earlier audit records an owner-confirmed TEST classification for the same ref. Treat it as potentially production until reconciled. See `docs/production-audit/MIGRATION_RECONCILIATION.md` and `BACKUP_AND_ROLLBACK.md`. No migration or Edge Function deployment was made. Provider credentials remain untested. Reassess only after these evidence gaps are closed.
