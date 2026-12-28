# Supabase cross-account migration readiness

Status: **SOURCE BACKUP VERIFIED; COMPLETE RECOVERY AND MIGRATION NOT READY.** Source: `webzzasosevzymftgszn` (`ap-northeast-2`). Destination is not yet known. Production was read only during this preparation.

## Observed preparation

- Five encrypted database members share one exported read-only PostgreSQL snapshot: custom main archive, roles, migration ledger, pg_net runtime, and exact counts. Decryption, authenticated tags, SHA-256, archive TOC and all 328 COPY-table contents passed. The 324 root tables and seven child partitions are covered without double counting; pg_net's two unlogged tables are supplemental. Source content fingerprint: `60b675eae53e849c3deaa595047f37e379e3775ac39d0bfe1948bc730c11ad20`.
- Source Auth includes two users, two password hashes and two identities; separate migration-history archive matches all 594 main-archive ledger records. Thirty sequence states include the supplemental pg_net sequence. Source inventory and extension omissions are documented privately and in the extension audit.
- All 18 Storage object bytes (3,918,077 bytes) and 23 deployed Edge bodies (50,934,622 bytes) were exported, decrypted and checksummed. Five Vault secret ciphertext rows and the encrypted Vault root key are captured; only the source's live Vault decryption has been checked.
- The 32 roles and 25 memberships restored exactly in an isolated PostgreSQL fixture, including password hashes, grantor provenance and membership options. The full database restore correctly rolls back atomically at the genuine missing `pg_cron` extension. No mock extension or stripped object was accepted.
- The final 117-file offline recovery set was verified from its copied toolkit with no source contact. It includes the operator guide, current checkers, 10-value Edge escrow and portable AES-256-GCM key envelope. The envelope decrypted the bundle using a separate locally DPAPI-protected passphrase; wrong-key verification failed as expected. External off-machine custody/read-back is pending. Its private manifest remains outside Git.
- Project settings are encrypted. Ten of 27 custom Edge secret values matched source SHA-256 digests in authorized local files and were encrypted in the recovery set. Seventeen values are unavailable and have a provider-by-provider reprovision plan.
- Native Windows cannot reproduce the eight exact managed Supabase extensions/services here; the mandatory compatible managed restoration rehearsal remains destination-dependent. The previous clean migration replay's guarded-definition divergence is a separate strategy and must not be bypassed.

## Acceptance gates

| Gate | State |
|---|---|
| Source catalog and snapshot | Verified: 324 roots, seven partitions, eight extensions; exact COPY content and supplemental pg_net checked |
| Source backup including Storage bytes | Verified for captured point in time; later writes need final fence and recapture/delta |
| Backup integrity | Authenticated encryption, decryption, checksums, TOC, content and negative corruption/key tests passed |
| Independent recovery key custody | Portable envelope verified locally; external passphrase escrow/read-back pending |
| Local full restoration | Blocked by absent authentic Supabase managed runtime; partial PostgreSQL restore rejected atomically |
| Migration toolkit | Source export, offline checks, read-only destination parity and app staging prepared; destination execution untested |
| Destination credentials | Pending destination project |
| Destination rehearsal | Pending destination and approval for writes |
| Managed-service parity | Pending compatible destination rehearsal; 17 Edge values require secure reprovisioning |
| Actual migration | Not started |
| Cutover approval | Pending |
| Production acceptance | Pending |

Zero loss of acknowledged writes and zero security regression remain acceptance criteria. Neither has been demonstrated by a managed restoration. Do not enable destination workers, change application configuration, fence source writes, or transfer live data without explicit approval. The current backup is a verified source recovery milestone, **not** the final cutover backup.

## Official procedures reviewed

- [Supabase migration choices](https://supabase.com/docs/guides/platform/migrating-within-supabase)
- [Supabase CLI backup and restore](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore)
- [Restore to a new project](https://supabase.com/docs/guides/platform/clone-project)
- [Read-only Management API query](https://supabase.com/docs/reference/api/v1-read-only-query)

The CLI guide separates roles, schema, data, migration history, managed-schema customizations, Vault encryption root key, Storage object bytes, Edge Functions, and project configuration. No one database archive proves whole-project recovery.
