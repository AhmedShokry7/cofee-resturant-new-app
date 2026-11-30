# Marketing workspace visual QA

Updated: 2026-11-30.

## Status

**Not completed.** Earlier local admin web servers rendered the staff sign-in route at ports 8761 and 8762. The browser control service timed out while opening a fresh server, and the latest release artifact has not been inspected in a browser. The marketing routes were not reviewed after authentication. No screenshot files are currently presented as marketing QA evidence.

## Required review matrix

After an authorized test session is available, capture real browser screenshots for all eight primary destinations at desktop (1440px), tablet (768px), and mobile (390px), in Arabic RTL and English LTR, in light and dark themes. Verify navigation, loading/error/empty states, overflow, keyboard/focus, and permission-gated actions. Save the source screenshots under `docs/marketing/visual-qa/` with route, locale, theme, and viewport in each filename. Record defects and re-check after fixes.

## Current test evidence

Widget tests cover desktop English overview, campaign details and filtering, audience-rule editing, calendar view selection, automation canvas controls, the campaign builder journey, and mobile Arabic no-data rendering. They are not a substitute for browser inspection. See `MARKETING_TEST_RESULTS.md` for the current test run status.
