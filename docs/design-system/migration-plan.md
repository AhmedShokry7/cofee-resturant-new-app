# Controlled migration plan

1. **Approval gate:** review `canonical-proposal.md`; no appearance-changing migration starts before approval.
2. **Resolve toolchain:** make the project package cache available without upgrading Flutter or changing architecture; run the existing analyzer baseline and record exact SDK/runtime details.
3. **Validate audit tool:** inspect all scanner candidate classes against Dart AST/resolved analyzer output; map `design_token_lints` to the real `AppColor`/token classes, and establish a baseline without bulk fixes. Add only non-overlapping Verita rules if they execute reliably.
4. **Visual baseline:** boot the existing app, record route reachability, capture Arabic/English states at representative sizes, and record failures/unavailable surfaces.
5. **Batch A:** consolidate approved shared primitives and migrate welcome/onboarding/auth with behavior signatures preserved.
6. **Batch B:** migrate customer journeys by feature: home/catalog, cart/checkout/payment, orders/subscriptions/loyalty, profile/notifications/assistant, then additional routes.
7. **Catalog:** create an isolated Widgetbook app only if dependency resolution works with the current Flutter SDK; keep it out of production dependencies.
8. **Enforcement:** after tokens are approved, enable lints with a measured baseline and specific reviewed exceptions; add CI only after the checks run deterministically in CI's actual SDK/cache environment.
9. **Verification:** run analyzer, requested tests, RTL/LTR/responsive and accessibility checks, supported builds, plus before/after visual comparisons. Document platform/device scope and never claim unvisited screens.

Preserve business logic, authentication, navigation, backend/Supabase, payments, state, analytics, localization and user edits. Do not change database/backend files.
