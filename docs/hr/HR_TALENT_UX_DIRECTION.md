# HR talent and onboarding UI direction

**Direction:** a calm, operational people-workflow surface that puts the next hiring or onboarding decision first, uses compact tables/cards with clear status text, and keeps actions beside their records. It reuses the Admin type, semantic colors, spacing, icons, localization, RTL, and motion already in the app.

- **Type:** IBM Plex Sans Arabic (current Admin default) with the existing heading/body scale. Long candidate names and titles wrap; identifiers and dates keep explicit directionality.
- **Density:** balanced. Desktop uses a bounded content column plus a supporting queue; phone becomes a single scrollable task stream; tablet retains two clear regions when each remains readable.
- **Palette and geometry:** existing light/dark semantic surfaces and borders, existing status tones with text labels, 12 dp shared corner geometry. No new gradients or decorative KPI cards.
- **Motion:** brief, interruptible state transitions for create, stage change and completion; no continuous shimmer or movement that changes reading order.
- **Primary users/tasks:** branch HR staff create approved requisitions and move candidates; hiring managers review assigned candidates; HR/onboarding staff close checklist tasks. Candidate contact data is visible only to recruitment readers in their authorized branch.
- **States:** initial load, refresh, no requisitions, no candidates, filtered-empty, partial source failure, permission denial, validation error, save pending, success, stage-transition confirmation, completed onboarding, and unavailable branch.
- **Accessibility acceptance:** semantic page/section labels, full screen-reader names for status and counts, keyboard and switch reachable controls, 44 dp minimum targets, 200% scaling without losing primary actions, no color-only state, and matching RTL/LTR focus order.

