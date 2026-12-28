# Source extensions and logical export omissions

Source project `webzzasosevzymftgszn`, PostgreSQL 17.11. The installed versions, schemas, extension dependencies, `extconfig`, and runtime settings were queried inside `BEGIN READ ONLY`; detailed evidence is in the ignored private `source-extensions.json` and `extension-table-audit.json` files. No installed extension declares a dependency on another installed extension in `pg_depend` or `pg_available_extension_versions`.

| Extension | Exact version | Schema | Extension configuration relations |
|---|---:|---|---|
| pg_cron | 1.6.4 | pg_catalog | cron.job, cron.job_run_details, cron.jobid_seq, cron.runid_seq |
| pg_net | 0.20.4 | extensions | none registered |
| pg_stat_statements | 1.11 | extensions | none |
| pg_trgm | 1.6 | extensions | none |
| pgcrypto | 1.3 | extensions | none |
| plpgsql | 1.0 | pg_catalog | none |
| supabase_vault | 0.3.1 | vault | vault.secrets |
| uuid-ossp | 1.1 | extensions | none |

`shared_preload_libraries` includes `pg_stat_statements`, `pgaudit`, `plpgsql`, `plpgsql_check`, `pg_cron`, `pg_net`, `pgsodium`, `auto_explain`, `pg_tle`, `plan_filter`, and `supabase_vault`. A preload entry is not proof that an SQL extension is installed. `cron.use_background_workers=off`, `cron.database_name=postgres`, `pg_net.database_name=postgres`, `pg_net.batch_size=200`, and `pg_net.ttl=6 hours` were observed. Rehearsal must prevent cron, pg_net workers, webhooks, and Edge calls from reaching external systems before any database import.

## Object coverage and restoration classification

The catalog inventory has 433 relations: 330 ordinary tables (including 7 partitions), 30 sequences, 68 views, 4 materialized views, and 1 partitioned table. Of 365 base/partitioned/materialized/sequence relations, 8 are extension owned. Three are unlogged: `net._http_response`, `net.http_request_queue`, and `net.http_request_queue_id_seq`.

The first complete standard custom archive has TABLE DATA for 328 tables. Against 323 inventoried nonpartition ordinary tables, only the two `net` tables lack TABLE DATA. It contains 29 of 30 sequence states; only `net.http_request_queue_id_seq` is missing. It includes TABLE DATA for `cron.job`, `cron.job_run_details`, and `vault.secrets`; SEQUENCE SET entries for both cron sequences; and definitions plus data for all four materialized views. These are archive TOC checks, not restored-data parity checks.

| Omitted component | Reason | Required procedure |
|---|---|---|
| pg_net response rows | Extension owned, unlogged, not in `extconfig`; explicitly naming the table in `pg_dump --data-only --table` still produced an empty archive | Export rows from the same held read-only snapshot as JSON under authenticated encryption. Import only into a compatible, network-isolated pg_net 0.20.4 environment. Compare row content and counts before enabling workers. |
| pg_net request queue | Same reason; currently observed empty, but snapshot content must decide | Preserve encrypted records. Never execute historical queued requests on restore. If nonempty, quarantine them and require an explicit replay/discard decision before networking can be enabled. |
| pg_net queue sequence | Extension owned, unlogged and absent from standard SEQUENCE SET TOC | Capture `last_value` and `is_called` under the same snapshot; set only after compatible extension installation and with outbound workers disabled. |
| Extension code and extension owned definitions | `pg_dump` represents an extension by `CREATE EXTENSION`, not every owned object definition | Install only matching, supported extension versions in the compatible restore environment; compare schema and object inventory to source. Never substitute mock objects. |
| Platform configuration and services | Not in a PostgreSQL custom archive | Restore and verify Auth/Data API/Realtime/Storage settings, Edge deployments and secret values, Storage bytes and buckets, Vault root key, API keys, SMTP/OAuth/payment integrations separately. New destination credentials and endpoints require deliberate remapping. |

Historical pg_net responses may contain HTTP content and are sensitive. They remain encrypted outside Git. A queued request must never be imported into an active pg_net worker. The official [pg_net documentation](https://supabase.com/docs/guides/database/extensions/pg_net) confirms its request and response tables are unlogged and that responses expire by default. The [Supabase backup and restore guide](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore) calls out separately handled managed components.

## Compatible isolated runtime

`supabase start` requires a Docker API compatible container manager. On this Windows host, `docker`, Podman, and related container CLIs are absent; `wsl --status` reports WSL is not installed. Supabase's experimental native runtime supports Linux and Apple silicon macOS, not Windows. Native PostgreSQL 17.12 here has no compatible pg_cron, pg_net, or supabase_vault binaries. Installing substitutes or stripping extension objects would invalidate the rehearsal. A full isolated Supabase project restore therefore remains blocked on this host. The mandatory next rehearsal is a supported, isolated Supabase stack with the versions above, or a newly created destination project after explicit approval for destination writes. The official [local development requirements](https://supabase.com/docs/guides/local-development) and [runtime guide](https://supabase.com/docs/guides/local-development/docker-and-native-runtimes) describe these requirements.
