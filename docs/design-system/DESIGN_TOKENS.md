# Customer Design Tokens

These tokens extend the existing Customer design architecture. Feature widgets should use semantic ColorScheme roles, `Theme.of(context).textTheme`, the existing spacing/dimension families, and `MotionTokens`; do not create local role palettes.

## Color roles

| Role family | Light/dark source | Intended use |
| --- | --- | --- |
| `primary`, `onPrimary`, `primaryContainer`, `onPrimaryContainer` | `AppColor.primaryColor`, derived brand tint, dark-aware text roles | Main action, selected navigation, brand emphasis |
| `secondary`, `onSecondary`, secondary container roles | Existing New Coffee secondary brand token and surface blend | Supporting actions and secondary emphasis |
| `tertiary` and container roles | Existing success brand colors | Distinct tertiary emphasis and success surface |
| `error` and container roles | Existing error palette | Validation and destructive recovery |
| `surface`, `surfaceDim/Bright`, five surface-container roles | Existing light/dark neutrals | Page, card, field, and overlay hierarchy |
| `onSurface`, `onSurfaceVariant`, `outline`, `outlineVariant` | Existing primary/secondary text and border neutrals | Text hierarchy and boundaries |
| `inverseSurface`, `onInverseSurface`, `inversePrimary`, `scrim`, `shadow` | Theme-derived roles | Inverse controls, modal barriers, and elevation |
| `AppSemanticColors.success/warning/information` and container pairs | Existing commerce status palette | Order, branch, payment, and service status |
| `AppSemanticColors.disabled/focus/selected` and overlays | Theme-derived state roles | Disabled controls, focus indication, selection, hover, press |

Contrast tests cover primary, secondary, tertiary, error, surface, status text, and outline roles for both brightness modes.

## Type

All Material 3 text roles use `IBM Plex Sans Arabic`, bundled in the application and shared across Arabic and Latin text. Font files cover weights 400, 500, 600, and 700. Modern role sizes are display 57/45/36, headline 32/28/24, title 22/16/14, body 16/14/12, and label 14/12/11 logical pixels. `AppTextHeights` and `AppLetterSpacings` carry role-specific metrics. Text remains system-scalable.

Classic keeps the existing type scale.

## Layout, shapes, and components

- Base spacing rhythm: 4, 8, 12, 16, 20, 24, 28, 32, 40, 48, 56, and 64 logical pixels; semantic names such as `screenMargin`, `sectionGap`, `cardInset`, `formGap`, `dialogInset`, and `bottomSheetInset` map to these values.
- Existing measured legacy geometry remains named under the same `AppSpacing`, `AppSizes`, and `AppDimensions` owners while screens migrate. Do not add a second token class for the same purpose.
- M3 shape steps are sourced from `AppRadius`: none, 4, 8, 12, 16, 28, and pill. Component radii use `AppDimensions` and the existing theme radius scale.
- `AppDimensions.tapTargetMin` is 48 logical pixels. Visible controls may be larger.
- `AppElevation` centralizes flat, raised, and floating levels. Existing `AppShadows` owns the rendered box shadows.
- `AppIconSize` owns semantic icon sizes. `AppOpacity` owns pressed, hovered, focused, and focus-tint values.
- Responsive breakpoints live in `AppBreakpoints`; content max-width is tokenized.

## Motion

`MotionTokens` owns standard entrance, state, content, page, success, loading, carousel, and message durations and curves. `DesignMotionScope` resolves reduced motion at the widget boundary; theme selection does not replace the platform's navigation behavior.

## Exception policy

Asset dimensions, optical alignment, platform insets, genuine content-driven sizing, and published customer-configured geometry can remain as named exceptions. Every legacy AST candidate currently has its own record with source file, category, line, and syntax in [ast-exceptions.json](ast-exceptions.json). New candidates fail the guard until migrated or individually reviewed and recorded.
