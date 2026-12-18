# Hosted reset checkpoint (2026-12-09)

Target: `webzzasosevzymftgszn`. Read-only inventory was run against the live
`postgres` database; output is in the ACL-restricted recovery directory at
`C:\Users\Ahmed\.codex\recovery\new-coffee-reset-20261209\reset-inventory.txt`.
It includes the complete current relation/FK/trigger/policy/job/storage catalog,
not just a fixed application-table list. The SQL is `inspect_hosted_reset.sql`.

The fresh custom-format database archive is
`new-coffee-postgres17-retry.dump` in that recovery directory (4,865,727 bytes,
SHA-256 `84456672A014175FE15072DCF2BD4006603B5A98A775F31C5290723AFE9A0AC8`).
`pg_restore --list` succeeded. A separate Storage export contains 76 objects
(26,052,991 bytes); verify its manifest and all object hashes before deletion.
The user accepted the residual risk of no full isolated restore rehearsal.

## Executed cleanup (2026-12-09)

The user authorized a transaction-local exception for the 25 old synthetic
invoices. Their rows were separately exported to the ACL-restricted external
recovery directory as `protected-invoices.csv` (SHA-256
`3D51720CCA61C0C91340617B7A54087D1DF466646242694E45299FDA98FA8AD6`).
The reset script saves the original invoice protection function, temporarily
allows deletion only for the transaction's 25 invoice IDs, restores the exact
original function before commit, and verifies its definition and trigger state.
It never disables a trigger.

The executed `reset_operational_draft.sql` has SHA-256
`50475B2EB03B7E8275A4FE08317777E00CBDBABDCD4819C7B22BA3C0BFC8D8A3`.
A rollback-only rehearsal passed,
then the hosted transaction committed. Postcheck found zero rows in all 165
classified operational tables. `_reset_backup` had 433 rows across 63 tables;
its separate protected transaction deleted them and verified all 63 tables
empty. One Owner Auth account, staff row, and `owner` role assignment remain.
The invoice function and trigger hashes/enabled state match preflight.

Auth users and Storage objects are separate supported API cleanup phases.

The earlier independent AI history transaction deleted 28 rows across 12
tables. The full reset postcheck includes those tables and all other classified
operational tables. Auth users are deleted through the Supabase administrative
API, and Storage objects through the Storage API; neither is removed by direct
SQL against Auth or Storage metadata.
