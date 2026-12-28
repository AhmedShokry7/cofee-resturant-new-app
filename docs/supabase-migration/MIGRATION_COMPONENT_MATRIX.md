# Component parity matrix

| Component | Current evidence | Required before acceptance |
|---|---|---|
| Application schemas, data, sequences, roles, grants | Five-member shared read-only snapshot; 328 main COPY tables and two pg_net tables; 324 roots plus seven child partitions; 30 sequence states; exact source content fingerprint; 32 roles/25 memberships locally restored exactly | Compatible managed restore, exact row/content/constraint/index/ownership/ACL/RLS/function parity; no failed restore remnants |
| Migration history | 594 main ledger records exactly match separate encrypted ledger archive | Restore with supported managed procedure; compare all records and guarded hosted definitions |
| Auth | Two user UUIDs, two hashes, two identities captured in consistent archive | Managed restore, UUID/hash/identity parity, provider/settings parity and live sign-in; old sessions may need reauthentication |
| Storage | All 18 source object bytes / 3,918,077 bytes encrypted and SHA-256 verified | Restore and compare target bytes, buckets, metadata and policies; reconcile later uploads/deletes |
| Edge Functions | All 23 deployed bodies encrypted and verified (50,934,622 bytes); deployment metadata captured | Deploy inert, compare deployed version/body/config, test authorized and denied calls; enable separately |
| Vault and secrets | Five encrypted rows and encrypted root key captured; five source decryptions passed; 10/27 custom Edge values escrowed | Supported target root procedure, five target decryptions, 17 destination secret reprovisions and behavior checks |
| Realtime | Publication and table metadata inventoried | Target publication/settings/replica identity and connect/deny/reconnect tests |
| Cron, pg_net, webhooks, workers | 14 cron jobs and pg_net response/queue/sequence snapshot; queue empty, 78 historical responses | Restore only with all outbound work inactive; compare job definitions/states, never replay historical requests automatically |
| Customer and Admin apps | Public target config can be staged privately; isolated config regression checks passed; runtime source refs limited to current public fallbacks | Approved release with explicit target defines; OAuth/deep links, session/cache, denied reads and performance testing |
| External providers and project settings | Encrypted effective API/Auth/DB/Realtime/Storage settings; 34 Edge digest entries; 17 custom values unavailable locally | Secure destination provisioning and callback ownership, synthetic provider tests and exact approved substitution ledger |

Unknown or inaccessible objects block acceptance. Detailed live catalog evidence stays outside Git.
