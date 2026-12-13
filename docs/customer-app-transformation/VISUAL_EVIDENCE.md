# Customer visual evidence

Created 13 December 2026. The `before` folder contains the checked-in Flutter screenshot references as they existed before the focused golden refresh; it is not presented as a runtime capture of the historical production app. The `after` folder contains the reviewed current fixture renders copied after golden update.

The product detail, photo-led product card, and modern product card fixtures were compared visually before updating references. The current page uses the existing shared price label (whole SAR values omit `.00`), current fixed-height card geometry, and current category/rating composition. Existing behavior/layout tests passed after the refresh. These are fixture-based captures, not authenticated backend or physical-device evidence.

| Area | Before reference | After fixture capture | Verification |
|---|---|---|---|
| Product details, Arabic/English, Classic/Modern | `evidence/before/product-details-*.png` | `evidence/after/product-details-*.png` | `test/product_details_layout_test.dart` passed 15/15. |
| Product cards, Arabic/English | `evidence/before/product-cards-*.png` | `evidence/after/product-cards-*.png` | `test/product_card_visual_test.dart` passed. |
| Modern cards, Arabic/English | `evidence/before/modern-product-cards-*.png` | `evidence/after/modern-product-cards-*.png` | `test/modern_product_cards_visual_test.dart` passed. |

Screen-wide runtime captures, text scaling, accessibility services, low-bandwidth behavior, and real-device performance remain unverified.

Admin delivery screens: before/after fixture captures for orders, representatives, and settings are in evidence/before and evidence/after. These are Flutter widget golden captures (390×844, English fixture data), including responsive wrapping and the verified details/handover navigation. They are not device runtime captures.

Admin shared-control golden captures: six reviewed before/after fixture screenshots cover the Arabic directory header, narrow page header, filter button, English badge/filter state, and Arabic/English page headers. Baselines were refreshed only after visual comparison showed the current rendered controls and actions were present and aligned. These remain widget captures, not live-device verification.

## Design catalog screenshot refresh — 13 Dec 2026

Preserved the old and reviewed current captures for seven stale design-catalog references: five current-side Arabic route CTAs, the shared button gallery, and the shared text-field gallery. The shared button golden had an outdated blue palette; the current app uses the Ghem & Sohob green and solid disabled state. The field golden predated current field focus/error styling. Updated references only after visual inspection. The full package suite passes 29/29. Before and after images are in `evidence/before/design-system-catalog/` and `evidence/after/design-system-catalog/`.