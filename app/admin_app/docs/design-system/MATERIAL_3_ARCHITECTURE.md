# Admin Material 3 architecture

Status: implemented in the isolated `codex/admin-m3-standardization` worktree.

## Ownership

`ThemeClass` is the sole light/dark theme factory. It enables Material 3 and supplies every `ColorScheme` role, the complete `TextTheme`, global Material component themes, and the `AdminSemanticColors` and `AdminDensityTheme` extensions. `AppColor` remains the brand and legacy compatibility source; new and migrated UI should consume `Theme.of(context).colorScheme` or the semantic status extension. Do not introduce a second theme or palette.

| Concern | Source of truth |
|---|---|
| Brand and Material surfaces | `lib/core/theme/app_color.dart`, projected by `ThemeClass` |
| Business status pairs | `lib/core/theme/admin_semantic_colors.dart` |
| M3 type ramp and Admin roles | `lib/core/theme/typography.dart` |
| Spacing, sizes, radii, breakpoints, density, elevation, motion | `lib/core/constants/app_dimensions.dart` |
| App shadows | `lib/core/theme/app_shadows.dart` |
| Theme and component defaults | `lib/core/theme/theme_class.dart` |
| Shared Admin contracts | `lib/shared/widgets/` |

`ThemeClass.light()` and `.dark()` default to `AppDensity.standard`. A density profile can be selected at the theme boundary. Density is not a permission or business setting. Touch platforms retain a 48 logical-pixel minimum for interactive controls.

## M3 role mapping

Light and dark `ColorScheme`s explicitly set primary, secondary, tertiary, error, all surface/container roles, inverse roles, outline, scrim and shadow. Existing Admin brand colors seed the primary family; neutral surfaces and text contrast are defined per brightness. Business statuses are separate from Material `error`: success, warning, information, pending, failed, cancelled, refunded, paid/unpaid, active/inactive, draft/published and financial movement each have foreground, container and border roles.

The 15 Material type roles map to the retained Arabic/Latin family selection. The bundled IBM Plex Sans Arabic, Cairo, Tajawal, Alexandria and Poppins choices are not replaced by a hard-coded family in `TextTheme`.

## Composition contract

Feature routes retain their existing ownership of data, permissions, calculations, localization and navigation. They inherit global M3 defaults, and should compose `AdminPageHeader`, `AdminPageFrame`, `AdminDirectoryPanel`, `AdminToolbar`, `AdminMetricCard`, `AdminStatusBadge`, the shared form controls and shared dialog chrome. Feature code must not make a local palette, type ramp, density, or shape system.

## Motion

`AppMotion` owns common timings and curves. `durationFor` resolves reduced-motion preference to zero duration. Keep business timers and debounce delays out of UI motion policy.
