<!-- MOMENTIC SKILLS START (mo) -->
## Momentic agent skills (`qa skills`)

This project has Momentic agent skills installed in `.agents\skills/`. Before you run Mo sessions with the `qa` CLI, load the most relevant skill: `mo-qa`.
<!-- MOMENTIC SKILLS END (mo) -->

## Customer Material 3 design governance

- This repository root is the Customer Flutter application. Keep Admin code in `app/admin_app` and Supabase migrations outside this UI scope.
- `lib/core/theme/app_color.dart`, `tokens.dart`, `typography.dart`, `motion_tokens.dart`, `ThemeClass`, and the `ThemeData` extensions are the only shared design foundation. Use `Theme.of(context)` roles and existing app tokens in shared components and screens.
- Modern uses `ThemeClass.light/dark(preset: DesignPreset.modern)` and the IBM Plex Sans Arabic family. Classic remains the default/fallback until the existing approval and publishing flow selects Modern; never publish it from customer code.
- Interactive targets use at least `AppDimensions.tapTargetMin` (48 logical pixels). Smaller visible glyphs may sit inside a larger hit region.
- Preserve business behavior, navigation, backend integrations, and customer data contracts during visual migrations. Add status meaning through text and icons as well as color.
- Before adding a hardcoded design value, extend the semantic token or theme role. Run `dart run tool/design_system_ast_audit.dart --check`; review and document any exact legacy exception instead of adding a file-wide suppression.
