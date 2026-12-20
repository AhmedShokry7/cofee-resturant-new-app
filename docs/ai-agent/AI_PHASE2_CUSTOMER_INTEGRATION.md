# Phase 2 — Customer AI Integration

> **Phase 3 follow-up (2026-12-20):** Direct read-only calls to the connected database confirmed the canonical pricing RPC for an active Latte on both branches and for its optional Sugar choice. There are no required option groups, branch price rows, or physical stock rows. The AI product-knowledge table has no rows for any of the 75 active products. The locally changed shared-memory policy is not present in deployed `ai-assistant` version 61. The live catalog and deployed Customer Edge limitations are recorded in `AI_PHASE3_CUSTOMER_IMPLEMENTATION.md`.

**Status:** implemented locally and tested with synthetic Flutter fakes. No live database, provider, or customer data was used.

## Changes

- Customer price answers now call `CatalogRepository.resolvePrice`, which maps to the existing `catalog.resolve_effective_price` RPC in `SupabaseProductRepository`.
- The selected branch ID is passed through. Explicit modifier labels are matched against the product's actual option groups and the resulting option value IDs are passed to the resolver. Existing draft choices are used only for the same product and only when the question did not choose another value.
- A missing resolver result, RPC error, ambiguous single-select option, missing required option, or branch change produces an unverified-price response. The assistant no longer falls back to `ProductModel.price` for an exact local price answer.
- Branch catalog availability is represented separately from physical inventory. The model can say the item is unavailable for branch ordering when the canonical function reports that; unknown branch state and physical stock remain explicitly unknown.
- Product reads now ask for active, non-archived rows. `ProductModel` retains catalog activity, branch ordering state, and its optional reason through copy and local snapshots. Snapshot schema version is now 2.
- The model's live menu context no longer contains a snapshot price or hard-coded ingredients from `AssistantCatalog`. It includes product description, listed allergens, listed option names, catalog activity, branch ordering state, and “physical stock unknown.” Empty ingredient/allergen data is described as not listed.
- The system prompt prohibits quoting a price from general menu context. Exact prices are left to the deterministic canonical pricing path.

## Local test evidence

| Check | Result |
|---|---|
| All `test/assistant*_test.dart` files | **PASS — 235/235** (Phase 1 baseline was 229; five new canonical pricing cases and one new availability-context case were added) |
| `test/product_model_snapshot_test.dart` | **PASS — included in final combined run**; verifies v2 snapshot and active/archive/branch state |
| Targeted `flutter analyze` | **PASS — no issues found**, 7 selected Dart files |
| `git diff --check` | **PASS**; Git emitted existing LF/CRLF normalization notices for other dirty files |

The final combined run over all `test/assistant*_test.dart` files and `test/product_model_snapshot_test.dart` passed **248/248**. Tests prove fake resolver arguments and output handling; they do not prove the live RPC is available or correct in a hosted database. No product availability or stock record was read.

## Remaining Customer work

- Run the same price/options cases against synthetic rows and independent database results in a confirmed development branch.
- Validate product active filtering and branch availability against the exact target migration/schema version.
- Test Arabic colloquial option aliases against a larger synthetic option dictionary; this change matches names/codes present in the loaded catalogue and intentionally refuses unresolved required choices.
- Verify live retrieval and provider answers only after the environment and cost boundary are approved.
