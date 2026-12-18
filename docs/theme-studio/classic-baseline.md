# Classic Customer Design Baseline

Captured before Dynamic Theme Engine renderer changes. Classic remains implicit whenever the published document has no preset or cannot be accepted by the running app. The screen captures are existing local visual-QA fixtures; do not overwrite these files when recording a Modern comparison.

## Capture matrix and repository

- Route capture references: `docs/design-system/route-capture-manifest.json` and existing test fixtures under `test/screenshots/customer-routes/`.
- Route captures: `test/screenshots/customer-routes/`.
- Fixture: `MyApp(previewMode: true)` with Supabase disabled and empty/offline preview repositories.
- Sizes: phone 390×844 and wide 1280×800; English LTR and Arabic RTL.
- These establish shell, typography, navigation and empty/offline states. They do **not** establish populated data appearance for most routes.
- Existing populated card and reservation fixtures: `test/screenshots/product-cards-en.png`, `product-cards-ar.png`, `reservation-spaces-en.png`, `reservation-spaces-ar.png`.

## Immutable reference hashes

| Capture | SHA-256 |
|---|---|
| `test/screenshots/customer-routes/mainroute-en.png` | `A64E4E85F9BAFEA165C1A77784B53EF73F516EEBCFF676F7870E82F242E4602C` |
| `test/screenshots/customer-routes/mainroute-ar.png` | `A08AADBCB2CC758059B3D8538039FB2E67A7469FE668E1D915777304CD9E5A9B` |
| `test/screenshots/customer-routes/mainroute-en-wide.png` | `47DC6BAB4BDF79B913CE0A8BEE30638080FCE80D23FCACB7B6C75922398E12AA` |
| `test/screenshots/customer-routes/mainroute-ar-wide.png` | `CEAD5D25CDA3647D4EDBE5EACD16C7EAF48E9CEA42140823330994BF9FD9D7CA` |
| `test/screenshots/product-cards-en.png` | `7029EFB333054861274B6FB6CA184DAA7287EEE2DDC23E5A0E003D81FDE62541` |
| `test/screenshots/product-cards-ar.png` | `6A170BB347ABCFD2FCC9ED5AE4AFEDD3C8337B4DDCD8586D6C3BB64FCF0DB749` |
| `test/screenshots/reservation-spaces-en.png` | `4BE6FB9B519636780CD905D39CD1F122ED53B040B57506055F834E0AABB5A7D8` |
| `test/screenshots/reservation-spaces-ar.png` | `9D3757E1FC0B99988B872D8DE502A91D324886BE92081E0CDE80966FEDB13F5E` |

## Visual notes

- The existing Classic home has a clean white canvas, simple search capsule, brand-blue loyalty/notification actions, floating assistant, and five-item bottom navigation. The route capture shows an empty content region because the fixture has no products; that is a data-fixture limitation, not evidence the populated screen is blank in production.
- Existing product cards retain the product photography, New Coffee green add action, price, title and rating vocabulary. The captured two-card English fixture uses side-by-side cards and is the populated comparison reference for the first Modern pass.
- Reservation captures use the production IBM Plex Sans Arabic and icon fonts; both directions were inspected in the prior visual-QA batch.
- Preservation gate: Classic screenshots and customer-route goldens must remain byte-identical unless an explicit Classic regression is separately reviewed and accepted.

## Missing baseline coverage

Populated fixtures are still needed for Home section data, catalog, product details, cart/checkout, payment success, orders/tracking, loyalty, subscription, offer, profile/auth, and assistant. Screens with argument-only routes are excluded from the current route suite. Do not claim a complete Classic/Modern comparison until both themes render the same populated fixtures for those flows.
