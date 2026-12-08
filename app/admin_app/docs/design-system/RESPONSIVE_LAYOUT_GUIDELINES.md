# Admin responsive layout guidelines

- Use the shared `AppBreakpoints` and `AppDimensions` roles before adding a breakpoint or fixed extent.
- Keep the persistent sidebar only when the shell breakpoint leaves room for the working content; collapse it to the existing drawer behavior at narrower widths.
- Let page content take available width up to the shared content maximum. Keep horizontal page inset fluid and directional, and preserve scroll rather than clipping when text grows.
- Tables may transition to the existing card/list treatment below their semantic table breakpoint. Keep column labels available when rows become cards.
- Toolbars should wrap or stack search, filters and actions; do not compress labels into unreadable controls. Compact density is intended for desktop workspaces and does not reduce touch targets on touch devices.
- Forms and dialog bodies must fit the viewport width, use scrollable content for tall forms, and keep actions reachable when the keyboard is open.
- At 1.3x and larger text, allow rows/cards to grow. Avoid fixed heights around text unless the content itself is clipped/scrollable by design.
- Use `EdgeInsetsDirectional`, logical alignment and locale-aware number formatting so the same layout works in Arabic RTL and English LTR.
- Respect `MediaQuery.disableAnimations` through `AppMotion.durationFor` for non-essential transitions.

Before adding a route-specific layout exception, verify the shell, header, page frame, table fallback and density profile in the development gallery at the narrow and wide widths.
