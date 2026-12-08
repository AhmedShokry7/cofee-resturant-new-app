# Release blockers — 2026-11-30

## Current status update — 2026-12-08

The table below is a historical snapshot and must not be read as current
status. Current backend/integration classifications are in
[`BACKEND_INTEGRATION_HANDOFF_20261208.md`](BACKEND_INTEGRATION_HANDOFF_20261208.md).

| Historical ID | Current classification |
|---|---|
| AUD-001 duplicate migration versions | Closed for the current clean-install chain; live ledger has 450 direct rows / 445 CLI-parseable rows. Historical name/body provenance differences remain documented. |
| AUD-002 Customer final tests | Deferred until backend + Customer + Admin integration; comprehensive run occurs once afterward. |
| AUD-003 Admin analyzer/browser verification | Deferred until integration; UI-only visual review remains with the Admin workstream. |
| AUD-004 Delivery Zones | Backend schema, authorization, and status repairs are applied and verified; authenticated end-to-end workflow remains for the post-integration run. |
| AUD-005 Android package/signing identity | External owner decision remains. |
| AUD-006 iOS build/signing | Requires an approved macOS/Xcode environment and owner configuration. |
| AUD-007 Moyasar test environment | External test credentials/mode remain unavailable; provider actions stay mocked. |
| AUD-008 Backup/recovery | Archive and Storage bytes are integrity-verified; complete isolated restore remains unproven. Owner accepted this residual risk for authorized non-destructive migrations; it remains an operational readiness gap. |
| AUD-009 end-to-end workflows | Deferred until all three workstreams are integrated; no real customer/provider operations used. |
| AUD-010 Admin visual golden | Owned by the isolated visual workstream. |
| AUD-011 emulator/device journey | Environment-dependent and deferred to final verification. |
| AUD-012 map/geocoding provider | Provider/terms decision remains external; attribution code is present. |

The legacy authenticated `public.place_order` phone-verification bypass found
during this closure was fixed by migration `20261208144700`. The migration is
ledgered, and live postconditions confirm the Auth check, replay ordering,
preserved grants and pinned security attributes. No business rows changed.

| ID | Severity | Scope | Evidence | Required closeout | Owner action |
|---|---|---|---|---|---|
| AUD-001 | P0 | Database/migrations | Customer suite `migration_chain_test.dart` fails because local versions 222/223/262/263 collide; Phase 4 report records 360 local files and 329 TEST ledger rows | Obtain restorable snapshot and isolated database; replay/reconcile full chain; compare schema and ledger before any TEST repair | Yes: approve/provide isolated DB and restore point |
| AUD-002 | P1 | Customer release | Full suite 1,463 pass, 43 skip, 1 migration failure; no current fresh release-device journey | Close AUD-001, investigate content skips, install/retest release on a responsive emulator/device | No, once environment works |
| AUD-003 | P1 | Admin release | Tests 1,519 pass, 5 skip; analyzer 18 issues with warnings; no full browser CRUD/role session | Resolve genuine warnings (preserve concurrent user edits), account for each skip, test all routes and roles on release web | No |
| AUD-004 | P1 | Delivery Zones | Local 297/298 code and 10 validator/model tests only; saved Phase 4 ledger omits these migrations; no current remote query | Verify exact TEST project/ledger, backup, replay, then live polygon/boundary/overlap/fee/branch/checkout tests | Yes for restore point/test environment |
| AUD-005 | P1 | Identity/Android | Fresh APK is signed and target API 36; ZIP alignment and 12 native ELF libraries pass 16 KB checks, but package is `com.example.new_coffee`, version 1.0.0+1 | Confirm commercial package ID and release signing identity; rebuild and verify on device | Yes |
| AUD-006 | P1 | iOS | Windows has no Xcode build path; `GoogleService-Info.plist` absent; bundle ID and entitlements not verified on device | Configure approved macOS/Xcode runner, Firebase/APNs, privacy manifest, signing and device test | Yes |
| AUD-007 | P1 | Payments | No Moyasar TEST credentials/mode proof or Phase 5 test transactions; no webhook/idempotency suite run against provider | Confirm TEST endpoint/key identity and complete isolated payment scenarios; no real charges | Yes: provide/confirm TEST environment |
| AUD-008 | P1 | Backup/operations | Phase 4 dump attempts produced 0-byte dump; snapshots are not restorable; backup inventory reported zero managed backups and PITR disabled | Establish backup retention and complete restore drill before migration or launch | Yes |
| AUD-009 | P1 | Overall E2E | Full workflow and staff cross-branch tests not rerun; only historical single unpaid pickup order | Execute isolated Customer/Admin/DB workflow matrix after gates above | No after test data accounts are available |
| AUD-010 | P2 | Admin visual editor | Phase 3 golden diff remained 9.59%; reference refresh was rejected and no new visual approval recorded | Design owner reviews intentional layout/reference change, then rerun golden | Yes for design decision |
| AUD-011 | P2 | Emulator check | ADB saw emulator but install/launch shell commands stalled; installation state unknown | Restore responsive emulator shell and verify installed release startup/authenticated path | No |
| AUD-012 | P2 | Map provider/operations | Admin uses hard-coded `tile.openstreetmap.org` tiles and public Nominatim reverse geocoding. Attribution is now visible in all three Admin maps and focused tests pass, but production traffic volume, caching, endpoint switching, referer/user-agent behavior, provider contact and terms have not been verified | Owner selects/approves a map/geocoding provider for commercial use; configure a switchable endpoint, compliant client identity/cache, attribution, privacy notice and fallback | Yes for provider choice |

## Store and regulatory references

- Google Play's current help page states new apps and updates must target Android 16/API 36 from August 31, 2026. The fresh artifact reports target API 36; other Play policy, privacy disclosures and store review are not thereby verified. [Google Play target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-en)
- OpenStreetMap's public tile policy requires visible attribution, an identifying User-Agent (and Referer for web), cache behavior, and explains the public service is best-effort without an SLA; commercial services should account for possible loss of service. Attribution was added locally, but production provider suitability is open. [OSM Tile Usage Policy](https://operations.osmfoundation.org/policies/tiles/)
- Public Nominatim requires identifiable User-Agent/Referer, visible attribution, and a maximum of one request per second per application; no load/caching test was run. [Nominatim Usage Policy](https://operations.osmfoundation.org/policies/nominatim/)
- Apple's review rules require in-app account deletion when an app supports account creation and require appropriate privacy practices. This code review did not establish App Store approval or privacy disclosure completeness. [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/), [account deletion guidance](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion/)
- Apple requires privacy manifests/reason declarations for applicable data collection and required-reason APIs. The iOS archive and bundled manifests were not produced or inspected on Windows. [Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files), [required-reason APIs](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)
- ZATCA publishes e-invoicing regulations and technical requirements. Whether the business/POS is in the applicable scope and which integration phase applies needs a business-specific assessment; no legal/tax compliance claim is made here. [ZATCA laws and regulations](https://zatca.gov.sa/en/E-Invoicing/Introduction/LawsAndRegulations/Pages/default.aspx), [e-invoicing requirements](https://zatca.gov.sa/en/RulesRegulations/Taxes/Pages/ConReqTech.aspx)
- Saudi PDPL obligations depend on controller/processor roles and actual data processing. Obtain a qualified privacy review for purposes, retention, transfers, notices and rights handling. [SDAIA controller/processor guide](https://dgp.sdaia.gov.sa/wps/portal/pdp/knowledgecenter/details/PDPLCP/)

**Phase 5 remediation note:** Visible OpenStreetMap attribution is now present on all three Admin maps. A banner-card footer overflow discovered by the full-suite rerun was fixed by increasing the shared card extent; focused banner and catalog gating tests pass (10/10), and the final Admin suite passes 1,519 tests with 5 gated skips.
