# Change log

## 13 December 2026

- Honored caller BoxFit in shared DbImage; added fit string mapping and origin tests.
- Corrected fixed-height catalog skeleton geometry and stale test geometry expectations.
- Added full customer review list, verified marker, pagination, retry and empty/loading handling to product details.
- Converted product detail header controls to accessible 48dp IconButtons.
- Updated outdated local cart snapshot tests and subscription/radius/hero expectations.
- Fixed delivery mobile order-header and navigation-label overflow; responsive test passes at 390/760/1365/1920dp in Arabic and English.
- Added the missing `settings.write` gate to the Admin Appearance destination and a regression invariant for route permissions.
- Reconciled all 23 prior Admin suite failures. Corrected stale shell, customer pagination, coupon lazy-list, banner hit-target, role, and delivery tests; refreshed six visually reviewed Admin goldens only.
- Correction to prior comprehensive-suite counts: hidden JSON test events were misreported as passes. Visible latest totals are Customer **1,674 pass / 44 skipped / 0 fail** and Admin **1,746 pass / 5 skipped / 0 fail**. Latest customer log is .tmp/customer-transformation-comprehensive-postaccessibility-20261213.log; skip causes are documented in TEST_MATRIX.md.
- Static analysis cleanup removed all 32 project-owned customer diagnostics. Admin has 0 diagnostics; customer has 90 remaining diagnostics confined to vendored Moyasar and the design-system catalog tool. Two focused post-cleanup batches passed 86 and 43 tests.
- Coverage and repository inventories now include the local-only security migration and SQL regression contract; the live public.bundles finding and hosted 032 schema drift are recorded as unresolved.
- Catalog product and bundle add-to-cart targets were raised to 48dp with the visible 36dp icon preserved; reviewed Arabic goldens were refreshed and before/after fixture captures saved. Ten targeted widget/card tests pass.
- Admin analyzer found one unused failure-fixture helper; removed the dead declaration and the affected test file then analyzed without issues. The full post-removal Admin package rerun remains pending.
- Preserved prior Admin golden images and saved six updated shared-control plus three delivery before/after fixture captures under `evidence/`. These are not actual device captures.

See working-tree diff for all inherited and current changes; this list is only this continuation's slice.

- Read-only linked migration comparison: 481 ledger rows (479 named); 510 local SQL migration files; 451 normalized name matches and 28 hosted names without a local basename match. Provenance is unresolved and remains a schema-parity blocker.
- Reviewed 115 hosted HR-family routines; 55 names lack local CREATE FUNCTION definitions, while all 39 literal Admin HR RPC targets have local definitions. Do not infer equivalence for the remaining names.
- Expanded ACL inspection confirmed grants are direct to anon; it also found direct authenticated grants on the service-role-only assistant rate-limit table. The local security migration and SQL contract now revoke/check both client roles. Contracts await an isolated PostgreSQL server.
- Fixed the opt-in Admin welcome-editor golden test's leaked 20-second preview-ack timer by closing its test-owned cubit. Visual inspection confirmed the old reference contained tofu glyphs; preserved before/after fixture captures, refreshed the golden, and verified the focused opt-in test passes 1/1.
- Hardened restored customer-session classification: versioned the trusted profile cache, invalidated older unclassified entries, failed closed on unknown profile lookup, preserved the auth session for retry, guarded session replacement races, and invalidated matching cache after confirmed profile removal. Four focused auth suites passed 57 tests.
- Documented read-only private HR document Storage metadata and the missing local migration source for its table, policies, bucket and scoped helper functions; recorded as a provenance/reproducibility blocker without claiming public exposure.
- Fixed notification consent interpretation when the backend response contains `push_choice_set`, retaining a legacy `updated_at` fallback for older local schemas. Added explicit on/off precedence coverage. The unmatched hosted push-adoption migration body/backfill/ACL remain blocked on authoritative provenance recovery.
- Added account-deletion claim leases and token-conditional finish transitions, restricted legacy finishing so stale failures cannot reopen completed requests, and made ambiguous Auth delete retries confirm whether the user is already absent. Seven Edge handler tests, rollback SQL lifecycle/backfill contracts and a two-session PostgreSQL 17.12 claim race pass on a copied fixture-assisted replay. No linked database write occurred.

- Hardened the `public.bundles` compatibility view with invoker security and explicit Admin DML grants gated by the underlying `catalog.product.write` RLS policy. Optional hosted bridge objects are handled only when present. Bundle security and customer-bundle lifecycle SQL contracts pass on isolated PostgreSQL.
- Fixed customer address updates to target only unarchived rows. Fixed subscription renewal to resolve the selected row and exact returned pending-row ID, and removed duplicate renewal from a pending-payment screen. Targeted suites pass: address 12, product-subscription cubit 4, subscription cubit 28, subscription detail 14.
- Added a forward migration for recurring product schedules: a user-scoped unique idempotency key and payload fingerprint prevent duplicate schedules after RPC timeouts; conflicting reuse is rejected. The database now accepts the daily recurrence already offered by the form. Rollback contract passes on the fixture-assisted PostgreSQL replay. Form wiring is awaiting approval to recover the currently modified form file after automatic review rejected restoring it from HEAD.





- 13 Dec 2026: Expanded the coverage matrix with 1,616 supplemental tracked paths for test visuals/support, platform shells, assets/configuration, replay tooling and vendored dependency files. The inventory now contains 7,833 unique records across 4,460 scoped local paths (4,444 tracked and 16 untracked), plus nine linked-metadata path references; newly added entries remain pending review.

- 13 Dec 2026: Moved location and push permission prompts from Welcome/Auth entry to customer-initiated location and notification-settings actions; cached location checks no longer prompt. Added Arabic/English iOS privacy prompt strings and contextual-consent regression coverage (3 tests); location/address workflow batch passed 33 tests.
- 13 Dec 2026: Reconciled matrix summary counts with all 7,833 live records after tagging the nine permission-flow paths; actual counts are 7,693 Discovered, 104 Tested, 12 Fixed, 12 Requires improvement, and 12 Blocked. Corrected stale analysis-running notes.

- 13 Dec 2026: Reran both public-bundle security and customer-bundle atomic SQL contracts against the isolated PostgreSQL 17.12 replay database; both passed. Updated the coverage row and status count. Evidence: .tmp/customer-bundle-security-contract-rerun-20261213.log.

- 13 Dec 2026: Account deletion status refreshes when a kept-alive customer profile resumes. A generation guard prevents older responses from overriding newer reads. Three focused widget tests pass; rejection explanation and analyzer verification remain open. Evidence: .tmp/account-deletion-tile-tests-20261213.log.

- 13 Dec 2026: Added the account-deletion lifecycle widget test to the inventory. Final counts for this slice: 4,461 local paths (4,444 tracked, 17 untracked), 7,834 matrix rows. Source inventory stays 528 Dart files; customer tests now total 253 Dart files.

- 13 Dec 2026: Reran the current Admin Flutter package suite: 1,746 passed, five environmental/opt-in skips, zero failed. Inspected each skip reason in JSON; evidence .tmp/admin-transformation-current-20261213.jsonl.

- 13 Dec 2026: Admin account-deletion review uses a repository contract, serializes per-request actions, shows progress, and avoids setState after dialog disposal. Five focused tests pass and targeted analysis is clean. Current-tree Admin suite: 1,751 passed, 5 skipped, zero failed. Coverage inventory now records 4,464 local paths, 20 untracked paths, and 7,837 rows.

- 13 Dec 2026: Recomputed the current inventory from disk and Git paths after Admin repository/tests and preserved test artifacts were added. The scope now records 4,464 local files (4,444 tracked, 20 untracked) plus nine hosted metadata references; customer test tree totals 1,054 files (253 Dart, 801 image fixtures). Coverage matrix has 7,837 unique rows over 4,473 distinct path values.

## 13 December 2026 — Edge and payment recovery follow-up

- Resolved ambiguous customer-aware AI memory RPC calls by explicitly supplying `p_customer: null`, and `p_scope: 'shared'` for writes. `deno check` passed and the AI-assistant suite passed 78/78.
- Saved-card 3DS launch now marks success only when the platform opens the validated Moyasar URL. A failed launch exposes a retry for the same already-created charge; no duplicate charge is initiated. The extracted notice tests pass 2/2; full payment-page integration remains blocked by the one-byte product-subscription form.
- Coverage matrix reconciled to 7,840 unique records and 4,466 local scoped paths; the retired private notice declaration is marked Not applicable and its extracted replacement is tested.

- Payment recovery banner now surfaces browser-launch refusal/exception while keeping the unresolved attempt retryable. The combined fixture batch passes 4/4 with sandbox compile settings and mocked external calls.
