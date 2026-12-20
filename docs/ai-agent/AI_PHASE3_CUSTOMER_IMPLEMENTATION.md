# Phase 3 — Customer AI Implementation and Integration

**Status: PARTIAL — local work preserved; live integration is not ready for approval.**

## Implementation

- Preserved Phase 2 branch-aware and modifier-aware deterministic pricing, fail-closed replies, availability-versus-stock handling, and minimized model context.
- The existing local `handler.ts` derives shared-memory keys on the server and uses the `v2:` policy with exact-only recall.
- The connected project was inspected read-only. No Customer AI migration, data seed, or Edge deployment was applied in Phase 3.

## Actual database checks

| Check | Observed result |
|---|---|
| Active Latte, branch Bathan | `catalog.resolve_effective_price` returned **12.00 SAR**, available |
| Active Latte, branch Abo Sbela | **12.00 SAR**, available |
| Latte optional Sugar option | Accepted; `option_deltas=0.00`, total **12.00 SAR** |
| Inactive Latte | Returned unavailable with `product inactive` |
| Unknown product UUID | Rejected with SQLSTATE `P0002`, `product … not found` |
| Option not linked to product | Rejected with SQLSTATE `23514`, `option not available for product` |
| Required product option groups | **0** in the current database; required-modifier success path cannot be proven from live rows |
| Branch overrides / physical stock | **0** branch pricing rows and **0** stock rows; stock is unknown, not zero inventory |
| Ingredient/allergen knowledge | `ai.product_knowledge` has **0 rows**; all **75 active products** have no knowledge row |

The actual price call proves the canonical database function for the tested product. It does not prove branch overrides, required modifiers, stock, or the provider's ability to answer ingredients and allergens. The product table has an allergen array, but no ingredient facts are available from `ai.product_knowledge`.

## Deployed Edge status

The connected `ai-assistant` deployment is version **61**. Its retrieved handler source does not contain the local `v2:` shared-memory key behavior. Therefore the current worktree's Phase 0/0.1 shared-memory protection is **not live** on this target. It was not deployed because the Deno test/type-check gate has not run.

## Local verification

- All Customer assistant test files plus product snapshot tests: **248/248 PASS**.
- `flutter analyze lib/features/assistant`: **PASS**, no issues.
- Deno security tests and type checks: **NOT VERIFIED**. Deno is not installed in the current Windows environment. CI workflow added; no CI run has happened yet.

## Remaining customer risks

- The deployed Edge Function predates the local memory v2 change.
- No actual ingredient/allergen ground truth exists for active products.
- No branch price override, required modifier, or inventory rows exist for live integration checks.
- No provider-backed Customer request was made; local fallback remains the tested path.
