# Component catalog

## Isolated Widgetbook

The catalog is in `tools/design_system_catalog`, pins `widgetbook: ^3.25.0`, depends on the app by local path, and does not add Widgetbook to the shipped customer app. It reuses `ThemeClass.light()`, `CustomBtn`, `CustomTextFormField`, `AppColor`, `AppFonts`, and the font assets. Run it with:

```powershell
cd tools/design_system_catalog
flutter pub get
flutter run -d chrome
```

The live catalog is open in the current Codex in-app browser at `http://127.0.0.1:5877`.

## Actual preview states observed

| Component | State preview | Evidence / interpretation |
| --- | --- | --- |
| `CustomBtn` | Normal | Real gradient primary action and shared bilingual sample rendered. |
| `CustomBtn` | Disabled | Existing `enabled: false` treatment rendered. |
| `CustomBtn` | Loading | Existing spinner/loading behavior rendered. |
| `CustomBtn` | Destructive/error | Existing destructive variant rendered; this is a semantic variant, not a server-error state. |
| `CustomBtn` | Secondary/success label | Secondary variant rendered with success copy. No distinct success visual state exists on the component. |
| `CustomBtn` | Pressed | Story is marked interactive, but the component exposes no separately configurable pressed state. A held/tap transition still needs a focused motion capture. |
| `CustomTextFormField` | Normal | App field rendered with Arabic and English labels and placeholders. |
| `CustomTextFormField` | Focused | Focus tint and cursor rendered. The paired preview exposes a focus-node sharing behavior that should be checked if isolated focus parity is required. |
| `CustomTextFormField` | Read only | Existing read-only mode rendered; the component has no distinct disabled parameter/state. |
| `CustomTextFormField` | Validation error | `AutovalidateMode.always` plus an intentionally invalid preview value displayed Arabic/English validation text and error border. |
| `CustomTextFormField` | Success label | Helper copy previewed; the field has no distinct success border/state API. |

The persisted Flutter golden screenshots below are real renders of app widgets from the isolated test harness, not screenshot files of customer routes. They use a 480 × 900 logical-pixel surface and include Arabic RTL and English LTR samples.

![Shared button catalog: normal, disabled, loading, and destructive variants in Arabic and English](/D:/final%20app/new_cofee/tools/design_system_catalog/test/screenshots/catalog-buttons.png)

![Shared field catalog: normal, focused, read-only, and validation error variants in Arabic and English](/D:/final%20app/new_cofee/tools/design_system_catalog/test/screenshots/catalog-fields.png)

The in-app browser service became unavailable after its retry timed out. The images above come from the passing Flutter golden tests and remain reviewable without that browser session. The Widgetbook shell uses its own dark surface; preview canvas is explicitly set to the app background token so the component and text specimens remain legible.

## Preview gaps to resolve after approval

- Add a real tap/pressed interaction capture only if the existing control exposes a stable pressed effect; appearance changes to `CustomBtn` require approval.
- Disabled and success states are not currently first-class `CustomTextFormField` states. Do not add APIs or change their visuals until the desired semantics are approved.
- Review focus pairing, keyboard behavior, text scaling, accessibility tree and compact/large viewports.
- Extend this catalog with actual page header, navigation, card and loading components after their canonical variants are selected from the evidence inventory.
