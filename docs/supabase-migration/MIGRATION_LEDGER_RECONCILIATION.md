# Migration ledger reconciliation

The repository has historical local/remote ledger divergence documented in `docs/production-audit/MIGRATION_RECONCILIATION.md`. The accepted consistent source snapshot contains 594 ledger rows in the main archive and an independently captured history archive; exact multisets match. Refresh the ledger under the final write fence and compare all rows against the managed destination. Never use `db push` or blanket `migration repair` to erase divergence.

The clean local replay failure at `20261223130000_restore_role_permission_grant_guard_live_definition.sql` is a correct precondition stop: it targets the inspected weaker hosted body, while the local fixture already contains the guarded definition. A deployed-snapshot restoration must restore the current hardened function and then restore ledger records separately. A clean migration replay needs an explicit fixture/history resolution that preserves the guard. Neither path is yet validated end to end.
