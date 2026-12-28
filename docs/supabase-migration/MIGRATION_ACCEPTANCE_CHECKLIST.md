# Migration acceptance checklist

- [x] Source inventory, consistent database snapshot, supplemental pg_net, Auth and current Storage/Edge/config bytes are captured and checked; refresh all at the final write fence.
- [x] The current encrypted database/Auth/Storage/Edge/config source backup is complete and checksummed. This does not prove managed restoration.
- [ ] Recovery passphrase has been read back from independent encrypted external storage and the detached recovery set verified with it.
- [ ] All 17 unavailable custom Edge values are securely reprovisioned or each approved replacement is documented and tested.
- [ ] Isolated full restore, including required extensions and managed services, passes.
- [ ] Migration ledger and guarded hosted-definition divergence are resolved without weakening guards.
- [ ] Destination project identity, region, resources, emptiness and permissions are verified.
- [ ] Destination rehearsal passes Auth, Storage, Edge, RPC, security denial and business invariants.
- [ ] Exact source/destination row, PK, hash, sequence, policy, function, job and object comparisons pass with approved difference allowlist.
- [ ] Webhook intake and both rollback scenarios pass synthetic rehearsal.
- [ ] Customer and Admin releases, OAuth/deep links, cache/session handling and staged performance benchmarks pass.
- [ ] Explicit destination-write, source-fence, transfer and cutover approvals are recorded.
- [ ] Final frozen snapshot and Storage delta match; destination alone becomes writable.
- [ ] Production post-cutover reconciliation and monitoring pass.

Current decision: **REJECT / NOT READY**. No checkbox above is assumed complete from a catalog export or readable archive.
