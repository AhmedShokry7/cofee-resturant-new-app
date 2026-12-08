# New Coffee Integration Manifest — 2026-12-08

## Integrated revision

- Branch: `codex/final-project-integration`
- Integration base: `75ea2d6aa34449474096df64e0dc377fbb21f9c1`
- Backend closure: `codex/backend-final-closure` — `85f531fb401e1804cc394dbf5993e1775fd90817`
- Customer M3 implementation: `codex/customer-m3-standardization` — `5ec9bd11b7f5a97e8ec0f986c701e01dd60cf454`
- Customer accepted handoff: `7a871f3630ca2713aa2c589810afe5acc515e5a8`
- Admin M3 implementation and accepted handoff: `codex/admin-m3-standardization` — `8b54397a17d9d506694f9935676a81d12d2a774a`
- Protected recovery refs: `refs/codex/recovery/backend-closure`, `refs/codex/recovery/customer-m3`, `refs/codex/recovery/customer-m3-implementation`, `refs/codex/recovery/admin-m3`, and `refs/codex/recovery/functional-baseline`.

The backend-first order preserves the latest backend implementation at the integration base. Customer and Admin M3 were sibling branches from the shared base, so they were merged onto backend closure in that order. The inherited Customer dirty worktree contained 678 entries (256 tracked changes and 422 untracked); the Admin worktree had 82 untracked QA/intermediate items. Their source and document changes were reviewed and preserved in the integration history; generated and visual evidence was kept outside Git. No original worktree was reset, cleaned, or edited.

## Recovery and provenance

The accepted implementation worktrees are retained. Dirty Customer/Admin patches, SHA-256 file manifests, and source/document versus generated/visual copies are stored outside Git at `C:\Users\Ahmed\.codex\recovery\new-coffee-integration-20261208-184342`. The complete Customer and catalog visual test failure captures are copied under that snapshot's `qa-run-20261208` directory. The original worktrees remain the primary rollback source; protected refs above pin all accepted commits and the backend implementation.

Recovery source-manifest hashes: Customer `867E7A0DB21D2E6DC12A03F05C2809F8AF7CE5B0BA35D5E90A9EAD661FEF3B5A`; Admin `51DAC37EBD4545D2DD46ECEEE7AD85B633CBF0A9A55A8BAEFB3033212D6C059A` (SHA-256 of the respective `*-files.sha256.csv` manifests).

Rollback for source review is to check out the protected backend closure or one of the accepted refs in a separate worktree. Do not reset or clean the original Customer/Admin worktrees. Hosted Supabase state has **no integration changes**: no migration replay, schema write, business-row mutation, Edge deployment, provider operation, theme publication, or hosted workflow was performed during this integration.

## Semantic integration decisions

- Customer merge conflicts (24 files) were resolved hunk by hunk: accepted M3 tokens/rendering were retained while newer auth, session, checkout, rate-limit, catalog-search, subscription, address, payment, and backend contracts were kept. The remaining inherited Customer functional baseline was reviewed and merged separately.
- Admin merge conflicts (14 files) were resolved hunk by hunk: M3 shell/components/responsive behavior were retained with existing workflow and permission logic. The coupon compact-layout fix and Customer websites directory panel remain present. Generated binary failure captures were not merged over the accepted baseline.
- `home_search_bar.dart` now passes the required theme context into both search-pill token lookups. The Home document renderer tests now supply the same context contract as production.
- Address editor tests now provide `FixtureMapTileProvider`, keeping map tiles offline and synthetic. No production dependency was made optional.
- Subscription scope contract tests normalize CRLF before checking SQL source text; SQL semantics were not altered.
- A stale Theme Studio test expectation now checks the accepted inherited 18dp card radius. The customer bottom navigation's duplicate unreachable block was removed; this also returned the AST scan to its accepted 161 classified findings with zero unresolved design values.
- Admin analyzer issues were fixed directly (deprecated imports, dead test helper/import, and style findings); no scanner scope, suppression, permission, or test assertion was weakened.

## Verification evidence

| Area | Result | Limits |
|---|---|---|
| Customer analyzer (`flutter analyze lib test`) | 0 errors; 33 info/warning diagnostics | Remaining diagnostics are identified by analyzer; no full warning cleanup attempted. |
| Admin analyzer (`flutter analyze`) | No issues found | Full suite separately passed. |
| Customer full suite | Interrupted at 1,658 passed, 44 skipped, 22 failures observed | Stalled on the inherited preview-capture test; address-provider and CRLF contract failures were fixed and affected suites passed, but the full suite was not rerun after fixes. |
| Customer focused contracts and UI | 54 auth/security/migration/rate-limit/payment/theme tests passed; 26 address/offline-map/subscription-contract tests passed; 30 Home/route/theme tests passed; 8 screen-preset tests passed | Does not substitute for the incomplete full suite. The route golden audit still reports visual diffs. |
| Customer AST governance | Passed: 525 Dart files, 161 classified findings, 0 unresolved unauthorized values | Baseline/exception scope was not widened. |
| Admin full suite | 1,742 passed, 5 classified skips, 0 failures | Synthetic/local tests only; no authenticated production workflows. |
| Admin AST governance | 10 tests passed, scanner ratchet clean | No exception/scope widening. |
| Theme Studio parity | Cross-system parity and SQL schema/theme contract tests passed; `design_theme_screen_override_test.dart` passed 8 tests after the stale radius assertion was aligned | No theme was published; Classic remains active and Modern remains preview-only. |
| Deno Edge suites | 358 passed, 0 failed | Local tests do not exercise provider transactions or authenticated hosted end-to-end workflows. |
| Deno entrypoint checks | All 19 Edge Function entrypoints passed `deno check` | No functions were deployed. |
| Design-system catalog | Test package now resolves; 7 golden comparisons failed | Captures retained outside Git. Goldens were not regenerated. |
| Database and live contracts | Previously documented 21 forward-only repairs and the approved 13-function deployment remain the backend handoff; focused local migration/RLS contracts passed | No hosted writes during this integration. Clean isolated restore and concurrency replay remain unproven due unavailable matching Supabase extensions/virtualization. |

Focused commands and preserved evidence are described in the existing handoff and tracker; no test failure is represented as a pass. Full Customer execution's screenshot artifacts are retained outside Git.

## Release gates and recommendation

**NO-GO for production release.** The Customer suite has not completed after regression fixes, Customer route and catalog goldens remain different from reference images, authenticated hosted Customer/Admin workflows were not run, Tap payment and FCM provider secrets are unavailable for safe provider tests, a full isolated database restore remains unproven, and no physical device/browser/performance run was available. Dependency/security scan and release signing/configuration inspection remain unverified. No release artifacts were produced.

The existing database recovery archive has verified integrity but is not proof of successful disaster recovery. The prior approved 13 Edge deployments and 21 forward-only database repairs remain documented in the backend tracker; they are outside this integration and were not repeated.
