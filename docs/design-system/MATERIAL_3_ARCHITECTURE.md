# Customer Material 3 Architecture

## Scope and ownership

Material 3 is implemented inside the existing Customer `Modern` theme. `Classic` remains the default fallback through `ThemeClass.light()` and `ThemeClass.dark()`; Modern is still selected explicitly and has not been published. `AppColor`, `ThemeClass`, `tokens.dart`, `typography.dart`, `MotionTokens`, `DesignMotionScope`, and the existing versioned theme engine remain the owning architecture. No Admin source, Supabase database, migration, or backend behavior was changed by this implementation.

The inherited shared-checkout snapshot is recorded separately in [implementation-baseline.md](implementation-baseline.md), including baseline commit `75ea2d6aa34449474096df64e0dc377fbb21f9c1` and all 567 Customer paths copied. New implementation paths are enumerated there as a separate section.

## Theme construction

`ThemeClass` constructs one semantic `ColorScheme` per brightness from the existing New Coffee brand colors and semantic surface colors. It fills primary/on-primary and containers, secondary, tertiary, error, inverse, surface-container, outline, scrim, and shadow roles. `AppSemanticColors` extends the scheme for success, warning, information, disabled, selected, and focus roles, including state overlays. Text and outline pairs are contract-tested for WCAG AA contrast thresholds.

Modern composes the complete 15-role Material 3 `TextTheme` with the app-bundled IBM Plex Sans Arabic family. Role-specific line-height multipliers and letter spacing live in `AppTextHeights` and `AppLetterSpacings`. The theme keeps text scaling enabled and does not bind semantic content to fixed-height text boxes.

Shared widgets read the current theme at build time. `CustomBtn` maps variants to ColorScheme roles, supports disabled and state-layer feedback, and exposes button semantics. `CustomTextFormField` uses input/focus roles and the existing shared icon sizing. Theme settings remain a `ThemeExtension` so geometry scaling is not inferred from a second global design system.

## Component ownership

ThemeData centralizes button variants, icon buttons, text fields, cards, dialogs, bottom sheets, chips, list tiles, navigation bars and rails, tabs, FABs, popup menus, tooltips, snackbars, progress indicators, checkboxes, radios, and switches. Geometry comes from `AppSpacing`, `AppSizes`, `AppDimensions`, `AppRadius`, and `AppElevation`; interactive control targets use a 48 logical pixel minimum. Motion uses the existing `MotionTokens` and reduced-motion scope.

The isolated Widgetbook project contains the interactive V3 comparison and a direct live Material 3 controls story. Its synthetic dialog and sheet actions are local preview behavior and do not submit commerce actions.

## Runtime selection and boundaries

The published design reader, fallback, approval and rollback flow remains the authority for selecting a preset. This implementation does not call the publish path. Customer screens continue using their existing route, state, repository, and integration boundaries. The live component preview is an isolated local fixture. It has no Supabase connection.

## Known migration boundary

This theme establishes Material 3 for every Customer screen that selects Modern. The inherited screen migration spans many Customer routes, but complete per-state verification remains open: the existing 38 static offline route captures are not all reachable app coverage, and argument, authenticated, backend-bound, dialog, sheet, and overlay states require additional synthetic fixtures. See [SCREEN_COMPLIANCE_MATRIX.md](SCREEN_COMPLIANCE_MATRIX.md) and [VISUAL_QA_REPORT.md](VISUAL_QA_REPORT.md) for evidence and unverified combinations.
