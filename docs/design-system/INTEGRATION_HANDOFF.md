# Customer Material 3 integration handoff

## Accepted reference

| Item | Reference |
| --- | --- |
| Branch | `codex/customer-m3-standardization` |
| Accepted commit | `5ec9bd11b7f5a97e8ec0f986c701e01dd60cf454` |
| Commit parent / rollback base | `75ea2d6aa34449474096df64e0dc377fbb21f9c1` |
| Commit scope | 159 Customer design-system, fixture, governance, and visual-evidence paths |
| AST evidence | 525 Dart files, 161 individually classified findings, 247 semantic token reads, zero unresolved unauthorized values in scanner scope |

## Implementation-owned changes

The accepted commit owns the Customer M3 foundation and its contract tests: `lib/core/theme/` (semantic colors, typography, dimensions, component themes, motion and preview settings), shared token-driven components in `lib/shared/widgets/`, Customer screen token migrations, the Customer published-theme renderer, address-tile injection, subscription repository DI, the route/fixture test support, the Material 3 gallery, and the M3 AST/compliance/visual evidence in `docs/design-system/` and `test/`.

The complete committed path list is the accepted commit itself (`git show --name-only 5ec9bd11b7f5a97e8ec0f986c701e01dd60cf454`). The compliance, AST, and baseline documents remain the source of truth for design scope and verification evidence.

## Inherited functional work and same-file overlap

The isolated checkout recorded 574 inherited paths copied from the shared checkout in [implementation-baseline.md](implementation-baseline.md). Those changes were not reset. The accepted commit intersects 72 paths in that inherited manifest. The overlap includes `lib/app.dart`, `lib/core/di/app_providers.dart`, route/preview wiring, theme and design-renderer files, shared component files, selected Customer feature files, dependency manifests, and M3 tests/goldens.

Git records full file snapshots for those selected paths, not a semantic separation of inherited and M3 hunks. During integration, compare those files against the latest workstream versions and merge the M3 theme/widget changes into the newer functional implementation. Do not replace a newer file wholesale with this branch’s version. The remaining inherited and unrelated working-tree changes were left in place after the accepted commit.

## Potential integration conflicts

| Contract area | Accepted M3 touchpoints | Integration risk and preservation rule |
| --- | --- | --- |
| Startup, theme selection, and routing | `lib/app.dart`, `lib/core/di/app_providers.dart`, `lib/core/navigation/app_route_generator.dart`, `lib/core/preview/`, `lib/features/design/data/` | Merge Modern preview/theme wiring into the newest app boot, auth guards, route arguments, and backend provider registration. Keep Classic as production default; Modern stays preview-only. |
| Shared authentication | App/provider/route wiring and shared auth-facing Customer components | Preserve the latest authentication state transitions, trusted phone verification, session storage, and failure behavior. The M3 commit does not own the auth repository or phone-auth cubit changes. |
| Catalog and search | Shared product card/theme roles and renderer tokens | Keep the latest Supabase catalog repository and search boundary intact; merge presentation-only token reads around it. |
| Checkout and payments | Checkout shared widgets, `payment_success_page.dart`, card payment visual roles | Preserve payment repository, saved-card/tokenization, redirect, and checkout business behavior. Reconcile theme roles without replacing payment flows. |
| Subscription DI | Product-subscription reader/repository DI and Customer subscription screens | Confirm the latest repository binding, authentication requirements, and production data behavior; local fixtures remain test-only. |
| Theme Studio / remote design contract | `PublishedDesign`, Customer design applier, dynamic home/welcome renderers, theme tokens | Check schema and component-variant parity with the current Admin editor and Supabase migration before integration. The isolated parity test could not run because the Admin package and referenced migration were absent here. |

The accepted commit does not modify Supabase migrations, Edge Functions, Admin source, the Supabase service, auth repositories, phone-auth logic, or the Supabase product-search repository. These Backend and Admin changes were not available for a three-way integration comparison in this isolated checkout, so their newer security and behavioral guarantees must be verified during coordinated integration.

## Required integration verification

- Re-run Customer analysis and the full Customer regression suite after merging onto the latest Backend/Admin base.
- Verify trusted phone verification, auth/session behavior, security repairs, and catalog-search boundaries remain intact.
- Run Customer/Admin/Supabase theme-contract parity against the actual current migration and editor source.
- Exercise authenticated Customer flows, including checkout/payment and subscriptions, using approved integration fixtures/environments.
- Recheck Arabic RTL, English LTR, light/dark, large text, touch targets, and responsive behavior after conflict resolution.
- Perform physical-device checks, screen-reader and keyboard accessibility, UI/raster profiling, and final release builds.
- Confirm Classic is still active in production configuration and Modern is still preview-only; do not publish Modern.

These are pending integration checks; this handoff does not claim they passed.

## Rollback

The accepted commit’s parent is `75ea2d6aa34449474096df64e0dc377fbb21f9c1`. If the M3 integration must be backed out after merge, use a reviewed revert of `5ec9bd11b7f5a97e8ec0f986c701e01dd60cf454`; do not reset or clean the shared checkout, and retain the inherited worktree changes.
