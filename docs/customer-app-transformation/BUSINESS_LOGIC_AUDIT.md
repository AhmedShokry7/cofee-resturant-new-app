# Business logic audit

Status: in progress. Discovered customer feature groups are enumerated in FEATURE_INVENTORY.md; full entry-to-outcome, eligibility, calculations, persistence and recovery review remains pending. Preserve current policies; do not invent commercial rules. Payment-critical business guarantees are recorded in the payment tracker and must be preserved.

## Push-consent and notification preference state

The customer model previously inferred `chosen` from `updated_at`, which conflates an email/category preference change with a push decision when both are stored in the same row. A saved hosted DDL snapshot returns explicit `push_choice_set`; the client now treats that boolean as authoritative and uses the timestamp only for older responses. Regression tests cover explicit true/false and legacy payloads. The unmatched push-adoption migration's original backfill/ACL are unavailable, so older clients and clean local schema replay are not claimed to match hosted semantics. Current hosted ACL requires a fresh read-only verification; no RPC was invoked.

