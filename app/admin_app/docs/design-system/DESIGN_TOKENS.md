# Admin Material 3 token reference

All dimensions are logical pixels unless identified as a duration or curve.

## Geometry and density

`AppSpacing` is the 4dp base rhythm with named 2, 4, 8, 12, 16, 20, 24, 28, 32, 40, 48, 56 and 64 roles. `AppRadius` defines the corner scale through M3 extra-large 28 and a pill role. `AppSizes` is the shared two-pixel size family; `AppDimensions` names component-specific widths/heights, table geometry, search sizes, field geometry, breakpoints and dialog roles. `AppElevation` defines none, surface, raised, overlay and dialog levels.

| Profile | Control | Icon button | Field min | Table row min | List item min | Filter chip | Toolbar |
|---|---:|---:|---:|---:|---:|---:|---:|
| Compact | 32 | 32 | 36 | 40 | 36 | 28 | 36 |
| Standard | 40 | 40 | 44 | 48 | 44 | 32 | 44 |
| Comfortable | 48 | 48 | 52 | 56 | 52 | 40 | 52 |

All density profiles enforce at least 48px hit targets on Android, iOS and Fuchsia. Compact remains available for desktop data-heavy workspaces.

## Typography

The standard M3 roles are `displayLarge/Medium/Small` (57/45/36), `headlineLarge/Medium/Small` (32/28/24), `titleLarge/Medium/Small` (22/16/14), `bodyLarge/Medium/Small` (16/14/12) and `labelLarge/Medium/Small` (14/12/11). Admin role helpers name page headings, descriptions, section/card titles, KPI values, table headings/cells, form labels/inputs, helper/error text, navigation, chart labels, metadata, dialogs and tabular financial values.

## Status color roles

Use `Theme.of(context).extension<AdminSemanticColors>()!` for status surfaces. Each status exposes a foreground, container and border color. Use `ColorScheme.error` for actual form/system errors and semantic `failed` for business state. Do not infer status from color alone; retain text/icon and semantics.

## Motion

`AppMotion.fast`, `normal`, `smooth` and `deliberate` centralize timing. Use `durationFor(..., reduceMotion: MediaQuery.disableAnimations)` at explicit transitions. Shared chart reveal uses the smooth token.
