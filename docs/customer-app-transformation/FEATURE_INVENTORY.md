# Feature inventory

Customer lib contains 529 Dart files overall; 443 are under the 31 lib/features directories listed below. Feature status reflects the current scoped review, while deeper workflow, dependency, data-contract and failure-path coverage remains incomplete.

| Feature | Dart files | Status | Review status | Notes |
|---|---:|---|---|---|
| addresses | 8 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| assistant | 47 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| auth | 40 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| branch | 5 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| bundles | 6 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| cart | 10 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| categories | 9 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| checkout | 28 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| content | 15 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| coupon | 6 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| customer_bundles | 8 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| customer_reservations | 10 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| design | 7 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| favorites | 4 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| home | 35 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| location | 5 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| loyalty | 9 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| main | 7 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| marketing | 1 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| menu | 25 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| notifications | 17 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| on_boarding | 14 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| orders | 37 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| payment | 21 | Requires improvement | Partial | Saved-card 3DS launch failure now preserves and reopens the existing challenge; notice safety widget tests pass. Full page and payment workflow audit remains pending. |
| product_subscriptions | 7 | Requires improvement | Partial | Cubit/detail and migration slices have focused evidence; form source is one byte and blocks route verification/current full customer rerun. Remaining feature review pending. |
| profile | 20 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| search | 5 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| splash | 2 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| subscriptions | 21 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| weather | 5 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |
| welcome | 9 | Discovered | Pending | Feature files enumerated; workflow, dependencies, DB contracts and screen states require review. |

Shared app composition and routing live under lib/app.dart, lib/core/di/, and lib/core/navigation/. Feature names are repository folder names, not claims of product completeness.
