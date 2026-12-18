# Fly-to-Cart regression: banner tests (handoff to animation workstream)

## Status (2026-12-14, re-verified)
Resolved in the shared tree. `test/banner_details_page_test.dart` passes 12/12 and
`test/cart_animation_test.dart` passes on the current working tree, with no CartCubit provider errors.

## What happened
| Run | Lib source | Test file | Result | CartCubit errors |
|---|---|---|---|---|
| Isolated baseline | HEAD (`git archive`) | HEAD | +12 all pass | 0 |
| Working tree, earlier snapshot | working-tree `lib/` with build-time `context.read<CartCubit>()` | HEAD | +5 -7 | 7 |
| Working tree, current (product_card.dart modified 21:04) | working-tree `lib/` with `getCart: () => context.read<CartCubit>()` | current | +12 all pass | 0 |

The earlier failure came from a build-time `context.read<CartCubit>()` in
`ProductCard.build` (`product_card.dart`, `CartAdditionSpec.product(...)`). The
Fly-to-Cart owner has since moved the read into a lazy `getCart` closure, which runs on
tap inside `CartAdditionSpec.capture()`. That matches the fix proposed here, and the
animation capture path is intact.

## Remaining at-risk build-time constructions (same pattern, not exercised by tests)
If any of these still call `context.read<CartCubit>()` during build, they can throw the same way:
- `lib/features/product_details/.../product_details_bottom_bar.dart` (~line 70)
- `lib/features/bundles/.../bundle_details_page.dart` (~line 61)
- `lib/features/home/.../home_bundles_section.dart` (~line 233)
- `lib/features/home/.../home_personal_bundles_section.dart` (~line 304)
- `lib/features/assistant/.../assistant_product_list.dart` (~line 97)

Recommendation: the owner should confirm each uses a lazy `getCart` closure.

## Ownership
Files belong to the Fly-to-Cart workstream. Performance work did not edit them.
