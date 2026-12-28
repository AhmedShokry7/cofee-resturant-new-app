# Interactive handoff — source backup accepted, migration blocked

The accepted 117-file encrypted set remains at `%USERPROFILE%\.supabase-migration-backups\source-backup-set-20261226-v8`. Its portable encrypted key envelope is inside the set; the separate passphrase remains protected locally by DPAPI. Neither an encrypted external USB drive nor a trusted password-manager vault is available yet, so **independent off-machine custody is pending**. Do not move an unencrypted recovery passphrase beside the archives. No source or Zurich write is authorized.

## A. Edge and external services

Use the complete 27-row [Edge operator table](EDGE_OPERATOR_HANDOFF.md). Ten exact values are in encrypted escrow; 17 need provider-owner action. The table names the deployed Function bodies containing each reference and the exact acquisition route. Brave Search is unresolved: a generic word occurs in deployed bundles, but no Brave credential name or API endpoint was found. Confirm intended Brave behavior with the AI owner; do not invent or silently omit a credential. The same review applies to FourJawaly and Taqnyat SMS fallbacks.

## B. Recovery custody when independent media become available

1. Prepare **two independent locations**: an encrypted external USB drive for the complete set and a trusted password-manager vault or separate encrypted drive for the passphrase. [BitLocker To Go](https://support.microsoft.com/en-gb/windows/security/encryption/bitlocker-drive-encryption) is one supported Windows removable-drive option. Unlock the target and confirm its encryption/protection status before any passphrase export. Preserve the local v8 set unchanged.
2. Copy the entire `source-backup-set-20261226-v8` directory to the encrypted backup drive. Include all 117 manifest members, `manifest.json`, `recovery/portable-key.enc`, toolkit, documentation and evidence. Do not substitute a ZIP of unknown completeness or merge files from older versions.
3. Export the **passphrase only** to the separate encrypted key drive using `portable_key.ps1 -Action ExportPassphrase -ExportPath <separate-encrypted-drive-path> -IConfirmEncryptedExternalStorage`, or import it into the trusted password manager through a private local session. Never store the passphrase on the backup drive or in Git/chat/logs.
4. Unmount/remount each drive (or sign out/in to the password manager). Read the passphrase back from its independent location. Run `portable_key.ps1 -Action Verify -SealedPath <backup-drive>\recovery\portable-key.enc -PassphraseFile <separate-key-drive-path>`. In the same private PowerShell session, run `portable_key.ps1 -Action UsePortable` with those paths, set `MIGRATION_BACKUP_SET_DIR` to the backup-drive copy, and run `node <backup-drive>\toolkit\backup_set.mjs verify`. This checks the HMAC-protected 117-file manifest, authenticated decryption and inner component hashes using the copied media alone.
5. On a separate recovery machine when practical, repeat the detached verification without the original Windows DPAPI file or source Supabase account. Record only pass/fail, medium identifiers and date in private evidence. Independent custody is accepted only after read-back and detached verification pass. A successful offline check still does **not** prove managed Supabase restoration.

Do not perform steps 1–5 until independent media exist. The current local DPAPI copy and encrypted set remain secured and unchanged.

## C. Private Zurich configuration

The placeholder file is [zurich-destination.env](<C:/Users/Ahmed/.supabase-migration-config/zurich-destination.env>). It is outside Git in a Windows ACL-protected directory accessible only to the current user and SYSTEM. It contains **no filled secrets**. Its first section is the only section loaded for initial read-only checks. All 27 custom Edge names are represented as later-phase placeholders. Never paste this file into chat or add it to Git.

| Field(s) | Obtain from the new Zurich project | Initial read-only need |
|---|---|---|
| `DEST_PROJECT_REF`, `DEST_REGION` | Open the new project; the ref is the `<project-id>` in its Dashboard URL. Confirm the region shown by the project and later by the Management API is `eu-central-2`. | Required |
| `DEST_SUPABASE_URL` | Project **Connect** dialog; copy the project URL exactly. | Required |
| `PGHOST`, `PGUSER`, `PGPORT`, `PGDATABASE` | Project **Connect → Session pooler** (port 5432) or **Direct connection**. Copy host and user; do not derive the pooler hostname from the region. Use database `postgres`. Transaction pooler port 6543 is excluded. | Required |
| `PGPASSWORD` | The password chosen when creating this **new** project, from your private credential vault. Dashboard does not display it later. Resetting it is a separate destination write and is outside this read-only phase. | Required |
| `PGSSLROOTCERT`, `PGSSLMODE` | Project **Database settings → SSL Configuration → Download Certificate**. Save the CA certificate privately; `PGSSLMODE=verify-full` is prefilled. | Required |
| `DEST_SUPABASE_ACCESS_TOKEN` | Account **Access Tokens** → create a scoped PAT for **only this new project**, read-only permissions for Project settings, Database, Auth config, Edge Functions, Edge Function secrets and Storage. Set expiry. | Required |
| `DEST_PUBLISHABLE_KEY` | Project **Settings → API Keys** (or Connect); select the publishable key for future Customer/Admin builds. | Later only |
| `DEST_SERVICE_ROLE_KEY` | Project **Settings → API Keys**; use a server-only secret or supported legacy service-role key for approved Storage/Auth verification. Never bundle it into Flutter. | Later only |
| Auth provider, SMTP/SMS, site/redirect, external provider and Edge placeholders | Project **Authentication** provider/URL/SMTP settings, **Edge Functions → Secrets**, and the respective provider owners/private vaults; see the 27-row table. | Later only |

Dashboard paths and security properties were checked against current [connection](https://supabase.com/docs/guides/database/connecting-to-postgres), [API key](https://supabase.com/docs/guides/getting-started/api-keys), [scoped PAT](https://supabase.com/docs/guides/platform/personal-access-tokens), [SSL certificate](https://supabase.com/docs/guides/database/psql), [Edge secret](https://supabase.com/docs/guides/functions/secrets), and [Auth redirect](https://supabase.com/docs/guides/auth/redirect-urls) documentation.

## D. Initial destination phase, read only

After the owner privately fills the seven pending fields reported by the loader, run from the workspace in one private PowerShell session:

```powershell
.\tools\supabase_migration\load_destination_config.ps1 -Action Check
.\tools\supabase_migration\load_destination_config.ps1 -Action LoadReadOnly
.\tools\supabase_migration\destination_preflight.ps1 -DestinationProjectRef $env:DEST_PROJECT_REF
node tools\supabase_migration\verify_destination_extensions.mjs .tmp\supabase-migration\source-extensions.json $env:DEST_PROJECT_REF
.\tools\supabase_migration\destination_inventory.ps1 -DestinationProjectRef $env:DEST_PROJECT_REF -SkipExactCounts
```

These steps read Management API metadata and use explicit read-only SQL. The scripts require the target ref/region, a copied direct/session host, port 5432 and TLS certificate verification; they reject the source ref. Stop on any identity, extension, permission or configuration mismatch. Do **not** run restore, deployment, secret creation, Storage upload or application-switch commands. The first destination phase is compatibility evidence only; a separate explicit approval is needed for data transfer and any destination write.
