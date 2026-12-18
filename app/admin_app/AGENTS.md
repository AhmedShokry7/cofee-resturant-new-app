# Admin app contribution rules

These rules apply to every change under `app/admin_app`.

## Architecture

- Keep code feature-first under `lib/features/<feature>/`.
- Keep pages as route and lifecycle entry points. Compose the screen from focused presentation widgets; give each page one primary responsibility.
- Put reusable UI in `lib/shared/widgets`, shared behavior in `lib/core`, and feature-specific behavior inside that feature.
- Keep Supabase and other data access in repositories. Widgets must not issue database queries or own business rules.
- Keep state transitions in Cubit/Bloc and repositories behind feature-facing APIs.
- Reuse existing components, formatters, state views, and tokens before adding another implementation. When two features need the same behavior, extract one well-named shared abstraction instead of copying it.
- Do not add placeholder pages, duplicate state enums, or unexplained one-off files. Remove obsolete code only after checking references.

## UI and accessibility

- Follow the shared Salla-inspired admin design: calm neutral canvas, white surfaces, restrained green accent, compact controls, clear hierarchy, and consistent spacing.
- Use `AppColor`, `AppDimensions`, `AppFonts`, and the shared theme. Do not hard-code repeated colors, radii, spacing, or icon sizes in pages.
- Use HugeIcons for ordinary UI icons and keep icons visually restrained (normally 16–20 px).
- Support Arabic RTL and English LTR, light and dark themes, keyboard focus, and responsive mobile, tablet, and desktop layouts.
- Use the shared sidebar on wide screens and a drawer on narrow screens. Tables must have a usable narrow-screen card fallback or horizontal scrolling.
- Keep actions explicit and labels localized through `S`; do not use decorative controls that imply a behavior they do not perform.

## Design system enforcement

- The design token ratchet tests `test/design_token_audit_test.dart` (regex) and `test/design_token_ast_scan_test.dart` (AST, via the scanner in `test/design_token_ast_scanner.dart`) must pass for any change under `lib/features` or `lib/shared`. They fail when a new hardcoded color, font size, font weight, border radius, or UI motion value/curve appears in scope.
- Never raise a ratchet baseline without a documented justification at the baseline site. If you fix violations, tighten the baseline instead.
- Documented exceptions: `visual_editor/` and `email_design/` canvas editors, `*print*`/`*exporter*` PDF typography, `Colors.transparent`, and the ring-painter shadow scrim. The full policy lives in `docs/design_system.md`.
- The dev-only component gallery is `lib/dev_gallery.dart` (run with `flutter run -t lib/dev_gallery.dart`). New shared components must be added to the gallery; gallery code must not enter production entrypoints.
- Golden baselines in `test/goldens/` are only regenerated after an announced design decision, never to paper over unintended visual changes.

## Layout and composition enforcement

- Page composition follows one of the approved patterns (directory, dashboard, master-detail, operational center, settings/forms) documented in `docs/design_system.md` §5.2 — do not invent a page structure per feature. The live skeletons are demonstrated in `lib/dev_gallery.dart` (Page patterns section) with goldens in `test/page_patterns_golden_test.dart`.
- Page chrome comes from `AdminPageFrame` (responsive inset, centred 1600px column, vertical rhythm). Never re-implement page padding with raw `EdgeInsets` in a page.
- Dialog widths use the `AppDimensions` dialog family (`dialogFormWidth` 420, `dialogPickerWidth` 440, `dialogPanelWidth` 560, `dialogWideWidth` 620, `dialogSheetWidth` 760) — match the role, not a new literal.
- Layout tokens (`sidebarWidth`, `tableRowMinHeight/Max`, `tableBreakpoint`, `AppBreakpoints.*`) are the only source for those dimensions. A genuinely new dimension becomes a named semantic token in `AppDimensions`, never a bare number copied between files.
- Responsive tables keep a narrow-screen fallback (cards or horizontal scroll) below `tableBreakpoint`/`AppBreakpoints.pageCanvas`; verify with the pattern goldens at narrow and wide widths.
- Token compliance is necessary but not sufficient: visual hierarchy and density are verified by golden tests and real-screen review, not by the scanners.

## Safety and workflow

- Preserve existing permissions, access checks, and business behavior when reorganizing UI.
- Never put service-role credentials in the app. Supabase client keys must remain public/publishable keys.
- Inspect the existing feature and its tests before editing. Make the smallest complete refactor, then format and analyze the admin app. Run tests relevant to changed behavior.
- Do not create a new dependency or plugin to solve a problem already covered by Flutter or an existing package without documenting why it is needed.
