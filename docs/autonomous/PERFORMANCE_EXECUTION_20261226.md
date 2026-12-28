# Performance optimization and region evaluation — current checkpoint

User scope: both apps, all screens and critical business flows; profile/release
emulator evidence; complete regression suites; CI protection; Saudi network
comparison and a zero-data-loss migration plan. No production writes, cloud
resource creation, deployment, or migration is authorized.

Environment: Windows host confirmed by owner in Jazan, Saudi Arabia, without
VPN/proxy. Android emulator only. Flutter 3.51.0-1.0.pre-28 / Dart 3.14.0,
framework 8c85eb0017f1b07bd47289d3cde6b573c833ea01. No physical/iOS validation.

Preserved pre-existing work: app_strings.dart, notification_model.dart and
untracked 20261226000000_subscription_pickup_status_notifications.sql.

Completed observations and local changes:

- Verified production identity webzzasosevzymftgszn, ACTIVE_HEALTHY,
  ap-northeast-2. Read-only snapshot: ~49 MB database, 594 migration rows,
  latest timestamp version 20261225070000, 2 Auth users, 18 Storage objects,
  23 deployed Edge Functions. Never exported private rows or secret values.
- Generated AST inventory in docs/performance/20261226: 803 inclusive surface
  candidates, 46 Admin destination registrations, 83 route declarations,
  29 tab callsites, 347 overlay callsites, 851 network-call candidates.
  All runtime gaps are explicit; discovery is not a claim of exhaustive dynamic
  reachability or measured coverage.
- Cache reads/contains validate only the requested entry, retaining bounded
  LRU, TTL and write-time sweep. Windows AOT baseline/after raw JSON under
  .tmp/performance-20261226/cache-{before,after}.json. At 512 entries p50
  2.06us -> ~0.09us per read (microbenchmark, not frame/startup latency).
- Admin Orders now joins independent order/avatar and pickup-schedule reads.
  Android PROFILE synthetic transport (40ms per read), 100 measured samples
  after 5 warmups: p50 90.395 -> 42.709ms; p95 98.246 -> 45.024ms;
  p99 101.486 -> 45.614ms. No backend requests. Exact raw JSON and baseline/
  after APKs under .tmp/performance-20261226. Original installed Admin APK was
  backed up; restoration was initiated, verify its result before closing.
- MainPage callback binding defers provider reads. Baseline test fails due to
  eager unused provider lookup; after test and existing initial-tab tests pass
  3/3. This does not remove legitimate cart/favorite/home subscriptions.
- New CI workflow runs both regression suites and an AOT relative cache-size
  scaling guard; not executed remotely. Uses the exact installed Flutter fork.
- Final cache AOT readings are in `docs/performance/20261226/evidence`:
  at 512 entries p50 2.0601 -> 0.0925 us, p95 3.1434 -> 0.1239 us
  (96.1% lower), p99 3.6397 -> 0.1628 us. 100 batches of 10,000 reads each;
  Windows x64, isolated microbenchmark.
- Updated invalid password fixtures and the splash test to match the current
  eight-character rule and immediate cached/default handover. Targeted tests
  passed (63). The compact subscription plan grid had a reproducible 1.8px
  overflow; changed its shared aspect ratio from .60 to .58 and its seven
  focused tests now pass. This remains a screen layout correction, not a
  claimed app latency win. After adjusting its stale currency/label assertions,
  all seven subscription-plan card tests pass. Subscription-details cases also
  passed in the later combined targeted run; these synthetic pickup-history
  fixtures do not verify a live server.
- Customer full run before these fixes: 2084 passed, 44 skipped, 16 failed.
  Golden suite also reports a 147-pixel / .05% product-details mismatch; no
  goldens were regenerated. A new full Customer run was not completed, so no
  all-suite pass is claimed.
- Admin full suite after changes completed: 1974 passed, 5 skipped. Separate
  Admin subscription pickup + design-token focused run: 16 passed. An earlier
  focused run had one stale assertion and failed; the corrected test checks
  the currently unified orders queue. Admin analyzer reported no issues in
  172.5 seconds. Customer analyzer found/then had corrected its tool warnings;
  `customer-tool-analyze-final.txt` records the result.
- Customer Android x86_64 emulator Profile route probe: 49 route rows were
  captured from the discovered static + argument-route set, five navigation
  observations per row, with offline preview/synthetic arguments. The run
  ended without a complete marker in captured logcat; treat this as partial.
  Data includes first-frame, navigation-to-frame-submit, frame UI/raster,
  RSS/image cache and error types. The first-frame metric excludes native
  process launch and app bootstrap. Emulator data is not physical-device data;
  per-route n=5 cannot establish p95/p99. Do not interpret frame budget
  exceedances as a precise dropped-frame rate. No screen was populated from
  production.
- Admin Android x86_64 emulator Profile sweep reached 13 destinations and was
  stopped before completion. Synthetic staff, denied network, empty/error
  states. Captured StateErrors show expected disconnected repositories; this
  does not verify business flows. No Admin screen-wide performance pass.
- Both original APKs were pulled before probes and reinstalled successfully:
  `.tmp/performance-20261226/customer-installed-before.apk` and
  `admin-installed-before.apk`. Emulator package paths were observed after
  restoration.

Remaining performance work (not accepted as complete):

- Customer suite fixture/golden failures and subscription-details tests remain
  unresolved; Admin suite passed as recorded above. Customer route audit wrote
  `docs/design-system/route-capture-manifest.json`; inspect the diff and retain
  pre-existing visual references. No final full-suite rerun occurred.
- Globalping regional study completed 20 rounds x 2 Saudi datacenter probes
  (Riyadh Wafai AS202105, Jeddah Oracle AS31898), all five regional EC2 HTTPS
  HEAD endpoints. Raw files .tmp/performance-20261226/regions/. Measures AWS
  regional network/control-plane responses, not equivalent Supabase APIs.
  p99 at n=20 per vantage is exploratory/max, not a reliable tail estimate.
- Jazan regional probe completed 100 rotated rounds per region; actual local
  categories id-only GET baseline completed n=100, p50 .938616s, p95 1.77342s,
  p99 1.922546s, 47-byte payload. Fresh curl processes, no connection reuse.
- Saudi real public catalogue GET probe completed with safe-to-ship publishable
  key only; no customer Auth/PAT/service secret goes to Globalping. Exported
  artifacts omit request headers and bodies. Measurements are public.
- Realtime two read-only samples: 219 list_changes calls and 2202.3153221ms
  execution over ~126.131236s (~1.74 calls/s, ~10.06ms/call). Accumulated stats
  do not establish CPU utilization or a client leak. No index proposed.

Local PostgreSQL logical replay was attempted in a verified new isolated data
directory/port with portable PostgreSQL 17.12. It stopped at the above live
definition preflight guard. Do not change the guard to pass the harness. Later
migrations/contracts were not run. Docker/CLI unavailable, so this is not full
Supabase Auth/Storage/Realtime integration. Remaining work includes fixing and
rerunning all Customer suite failures, finishing a safe Admin probe with
isolated repositories, exercising local full-flow contracts, network-profile
conditions and hard performance/CI gates. No remote CI run was observed.

Region decision and zero-data-loss plan: `docs/performance/20261226/REGION_MIGRATION_REVIEW.md`.
Regional measurements and raw percentiles: `NETWORK_MEASUREMENTS.md` and
`evidence/network-samples.json`. Zurich is a provisional measured-proxy p95
recommendation; no target Supabase API comparison exists. Production remains
read-only and in Seoul. No project/resources created.

Migration evidence: Supabase current region list includes all five candidates,
no Saudi hosted region. Restore-to-new-project stays in the same region and
starts external cron/extensions immediately; use a rehearsed logical restore
for cross-region migration and isolate outbound workers. Auth/Storage settings,
keys, object bytes, Edge Functions, cron, webhooks and mobile app rollout need
separate handling. SupabaseAuthStorage keys depend on project reference.
No verified backup/restore path or target exists; migration remains blocked.

Targets: cold <1500ms, warm <500ms, cached navigation <150ms/content <100ms,
API p95 <500ms and search <300ms where feasible, feedback <50ms/cart <100ms,
60/120Hz supported hardware, dropped frames <1%, no avoidable duplicates,
subscription leaks or unresolved regressions. These are targets, not passes.
