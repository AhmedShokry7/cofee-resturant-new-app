# Zurich remaining acceptance evidence · 2026-12-28

## Storage

Authorized source Storage access was obtained through the existing Supabase
Management API credentials. Every object was downloaded read-only from Seoul
and Zurich and independently hashed with SHA-256. All 18 objects match:
3,918,077 bytes total. No Storage writes occurred.

## Zurich-only authenticated accounts

Temporary Customer and Admin accounts were created only in Zurich. Authenticated
Customer reads of products/categories and active branches passed. The Admin
session resolved its Zurich staff row and the expected `staff` role. Sessions
were signed out. Cleanup removed the temporary Auth users, dependent staff
rows, test registration events and search quota counters; follow-up checks
found no remaining test rows. No business order or payment was created.

## Database content audit

A fresh source snapshot was acquired in one repeatable-read, read-only
transaction. Snapshot SHA-256:
`0df83a9c44b799028fc765ad0caecf35f497eae9b3622ec5ad8d12e4a734d788`.
The archive contains 328 COPY tables and 11,327 rows. `archive_content_audit`
reported 11 destination table differences after test cleanup. The already
accepted 12-table exact synchronization and 529 foreign-key checks were not
repeated.

The 11 differences were classified as follows:

- `auth.flow_state`, `auth.identities`, `auth.mfa_amr_claims`,
  `auth.one_time_tokens`, `auth.refresh_tokens`, `auth.sessions`, and
  `auth.users`: project-bound Auth challenges, credentials, sessions, and the
  destination owner's Zurich identity/session state. These are not portable
  business rows. The temporary test identities were removed.
- `orders.dashboard_feed_revisions`: the source branch revision is present;
  Zurich has one additional NULL-branch revision created by a test profile
  registration. It is a destination-local runtime invalidation counter, not
  order data, and is retained.
- `realtime.schema_migrations` and `storage.migrations`: migration names and
  hashes match; managed execution timestamps differ across projects.
- `realtime.subscription`: five Zurich-owned project subscriptions versus
  none in the frozen source snapshot.

The audit also records service-managed/omitted tables: 14 inactive `cron.job`
definitions are preserved in Seoul and intentionally not enabled in Zurich;
4,329 cron history rows and 78 historical pg_net responses are archived; Vault
values are restored through Vault APIs with destination-specific ciphertext;
Storage objects are checked separately by their bytes; and empty managed
Realtime date partitions are destination runtime state. The current frozen
source count comparison reports 11 differences from the older accepted
snapshot, reflecting later source activity; this is not a repeated 12-table
delta-sync claim. Current direct catalog option-table comparison passed.

## Edge Functions

- Deployed source package parity: 23 slugs / 49 files.
- Safe live GETs: `ai-assistant` and `moyasar-token-callback` returned 200.
- Invalid-token POST guards: 19 functions returned 401.
- `rate-limit` invalid-body check returned 401; malformed JSON to
  `catalog-search` returned 400. Its basic search path returned 200, and the
  exact test quota row was removed afterward.
- OPTIONS returned 2xx for 15 functions; eight handlers returned 405 because
  they do not expose OPTIONS. No provider calls or authorized business writes
  were made by these probes.
- Existing isolated Deno suite: 467/467 passed. The live probes do not
  establish authenticated payment, mail, SMS, push or privileged workflow
  coverage.

## Profile route sweeps

Android emulator profile sweeps completed for Admin (46 routes) and Customer
(53 routes), using synthetic offline preview inputs. Build and run completion
were observed. These measurements are exploratory UI evidence; they do not
measure populated Zurich backend workloads, physical devices, or release
tail-latency acceptance. The generated artifacts are under
`.tmp/performance-20261226/` and are ignored local scratch data.

## Moyasar isolation and owner action

Native Brave authenticated to the Moyasar dashboard, which visibly showed
`Test Environment`. Before removal, Seoul's endpoint was
`https://webzzasosevzymftgszn.supabase.co/functions/v1/moyasar-webhook`,
active POST, with four events: `payment_paid`, `payment_failed`,
`payment_captured`, and `payment_refunded`. The UI did not expose its
authentication configuration. Zurich's endpoint
`https://rvmrcmxktkfjaknohopv.supabase.co/functions/v1/moyasar-webhook`
was active POST with eight events. With the user's explicit authorization,
only the Seoul Test webhook was deleted. The dashboard reported success and
then showed Zurich as the sole active webhook. Live Environment was not
opened or changed. Zurich's private Edge configuration has test-prefixed
secret/publishable keys and test/sandbox mode.

No sandbox payment, refund, callback, webhook, or reconciliation transaction
was submitted in this continuation; no test event reached either project.
The next safe action is a Zurich-only sandbox flow with before/after Seoul
business counts and Zurich order/payment/refund/idempotency verification.

Apple Pay still requires the correct verified merchant domain/certificate and
a physical iOS Wallet device. No final app switch was made; Seoul and backups
remain intact.
