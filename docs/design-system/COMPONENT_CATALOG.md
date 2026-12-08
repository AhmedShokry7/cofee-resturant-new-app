# Customer Component Catalog

## Theme-driven components

| Component | Theme owner | States covered |
| --- | --- | --- |
| Filled, elevated, outlined, and text buttons | `FilledButtonTheme`, `ElevatedButtonTheme`, `OutlinedButtonTheme`, `TextButtonTheme` | Default, disabled, focused, hovered, pressed |
| Icon buttons | `IconButtonTheme` | Default, focus/hover/press state layers; 48dp minimum |
| Branded shared button | `CustomBtn` | Primary, secondary, outlined, destructive, loading, disabled, optional icon and gradient |
| Text fields | `InputDecorationTheme`, `CustomTextFormField` | Resting, focus, hint, prefix/suffix, error, disabled |
| Cards, dialogs, bottom sheets | `CardTheme`, `DialogTheme`, `BottomSheetTheme` | Surface, border, elevation, modal content |
| Chips | `ChipTheme` and native Material chips | Default, selected, disabled |
| Checkbox, radio, switch | ThemeData selection themes | Selected, unselected, disabled, interactive |
| Navigation bar and rail | `NavigationBarTheme`, `NavigationRailTheme` | Selected destination, inactive destination, labels |
| Tabs | `TabBarTheme` | Selected, unselected, indicator, divider |
| FAB, popup menu, tooltip | ThemeData component themes | Branded surface, content, shape, text |
| List tiles | `ListTileTheme` | Primary/secondary text and icon roles |
| Snackbars and progress indicators | ThemeData component themes | Transient message, active progress, track |
| Product, order, loyalty, payment, and feedback widgets | Existing Customer feature/shared widgets and screen token migration | Existing feature-owned states; see the route evidence matrix before claiming complete coverage |

## Reusable Customer components

`CustomBtn` and `CustomTextFormField` were explicitly migrated in this implementation to consume semantic theme roles while retaining Classic fallback behavior. Other Customer widgets continue to use the existing token architecture and the inherited screen migration; the AST ledger and route matrix identify the remaining literal and rendering work instead of implying every feature widget is already fully semantic.

The isolated Widgetbook gallery includes the existing comparison families (buttons, inputs/OTP, selection, tabs/chips, dropdowns, navigation, product/quantity, dialogs/sheets, notifications, feedback, orders, loyalty/subscriptions), route comparisons, token controls, contrast gate, and a direct live M3 component view. Live controls include enabled and disabled buttons, icon button, text input, checkbox, switch, radios, choice chip, navigation bar, success/warning/information surfaces, snackbar, dialog, and bottom sheet.

## Interaction contract

- Do not reduce the shared interactive minimum below 48 logical pixels.
- Keep native Material controls for focus, keyboard, semantics, and platform feedback where possible.
- Custom controls expose a role, label, enabled state, and tap action.
- Use ColorScheme and semantic status roles; keep business meaning independent from motion.
- Synthetic gallery actions are local only. They do not trigger order, payment, or backend work.

## Verification

`test/material3_theme_contract_test.dart` checks ColorScheme completeness/contrast, type roles, Classic fallback, and minimum target tokens. `test/quantity_stepper_accessibility_test.dart` checks localized labels and 48dp targets. `tools/design_system_catalog/test/v3_m3_gallery_test.dart` verifies the live dialog and bottom-sheet actions.
