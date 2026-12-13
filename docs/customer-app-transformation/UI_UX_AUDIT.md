# UI/UX audit

Status: in progress. Product reviews are now displayed instead of discarding fetched review rows; product detail header controls have accessible 48dp targets. Catalog product and bundle add-to-cart hit areas now measure 48dp while the visible circle stays 36dp. Visual review showed a 4px vertical content shift in Arabic catalog-card captures, with no clipping; only the affected baselines were refreshed after review. Before/after captures are under evidence/before and evidence/after. These are fixture/golden comparisons, not device verification. Runtime visual coverage remains partial; emulator screenshots have been unreliable. The opt-in Admin welcome-editor Arabic fixture now passes after fixing cubit timer disposal and refreshing its tofu-text baseline following visual comparison; this is fixture coverage, not device verification.


## Focused catalog visual review — 13 Dec 2026

Compared the stored and rendered Arabic RTL captures for Cart, Checkout, Login, Product details, and Subscriptions. The visible difference was confined to the current primary CTA state; the stored references showed the older gradient while the current widget rendered the solid disabled state. Refreshed only those five references after review. Before/after evidence is stored under `evidence/`.
The shared button and field preview screenshots were also visually compared. The old button capture used a blue theme; the current widget render uses the established Ghem & Sohob green. The field capture showed old border/focus treatment. Both updated captures were preserved and only these stale references were refreshed. The button test confirms the complete control set including both destructive actions.
## Permission prompt timing — corrected

Welcome and Auth no longer interrupt entry with location or push dialogs. The address map's initial cached-position check is silent; permission appears only when the customer chooses current location. Push permission stays tied to the in-app notification setting. iOS system explanations now use accurate, localized text. Focused tests pass for consent contracts and location/address flows; full auth/push runtime suite is awaiting recovery of the blocked form source.
## Account deletion status after app resume — corrected locally

The profile tab stays mounted in the main IndexedStack, while the deletion tile previously read server status only at initState. It now refreshes when lifecycle resumes. A generation counter prevents a slower pre-resume read from overwriting the latest status; failed refreshes retain the last known status. Three widget tests pass for resume refresh, out-of-order results, and transient failure. Rejection-note display remains deferred because Admin currently stores only a generic review note; the customer should see a reason only after the Admin workflow captures a meaningful, customer-safe explanation. These are widget fixtures, not device verification.


## Admin account-deletion action feedback — corrected locally

Both actions for a request now disable while either one is running, and the active control shows a progress indicator. Duplicate taps cannot issue a second RPC or Edge Function call. A repository contract makes loading and action behavior independently testable. Three UI lifecycle/concurrency tests and two transport tests pass. The generic rejection note is not shown to customers as a meaningful reason; the Admin flow still needs a purposeful explanation if business policy requires one.


## Saved-card redirect recovery state — visual limitation

The failure state is covered by widget assertions for its retry action and safe URL handling. A test-rendered before/after PNG capture was attempted, but the Flutter test harness stalled during `RenderRepaintBoundary.toImage`; no screenshots are claimed for this payment-state change. The current in-app runtime and full page-level visual verification remain blocked by the subscription form compile issue.
