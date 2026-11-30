# Marketing workspace visual QA

Updated: 2026-11-30.

## Status

**Not completed.** A fresh local admin web server rendered the actual staff sign-in page at `http://127.0.0.1:8761`. No authorized test login was available, so the marketing routes could not be opened. No screenshot files are currently presented as marketing QA evidence.

## Required review matrix

After an authorized test session is available, capture real browser screenshots for all eight primary destinations at desktop (1440px), tablet (768px), and mobile (390px), in Arabic RTL and English LTR, in light and dark themes. Verify navigation, loading/error/empty states, overflow, keyboard/focus, and permission-gated actions. Save the source screenshots under `docs/marketing/visual-qa/` with route, locale, theme, and viewport in each filename. Record defects and re-check after fixes.

## Current test evidence

Widget tests cover desktop English overview, campaign filtering, and mobile Arabic no-data rendering. They are not a substitute for browser inspection. See `MARKETING_TEST_RESULTS.md` for the current test run status.
