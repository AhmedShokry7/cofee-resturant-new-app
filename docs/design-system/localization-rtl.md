# Localization and direction audit

## Existing authority

- `AppLocale` selects Arabic (`rtl`) or English (`ltr`) and exposes locale direction.
- Customer strings are centralized in `app_strings.dart` and `app_copy.dart`; database-backed names/descriptions may be bilingual content.
- The app registers Flutter localizations and uses IBM Plex Sans Arabic for Arabic and Latin text.
- Layouts should follow the current locale for reading direction using directional padding/alignment. Physical screen edges can remain physical where intended.

## Source evidence

- AST scanner found 14 explicit `TextDirection.rtl/ltr` constructions and one explicit physical-inset candidate (see `ast-audit.json`). Each requires surrounding-context review; direction literals can represent deliberate language scopes.
- 19 AST literal user-facing text candidates were found; they can be debug, fixture, localized, or user-facing values and are not confirmed localization defects.
- Widgetbook preview rendered Arabic RTL and English LTR examples for the shared button and form field. This verifies component samples only, not complete screens.
- `screens.json` contains 74 screen-source candidates. 38 static routes have Arabic/English baseline screenshots at phone and wide sizes, overview-reviewed from contact sheets. That does not verify RTL/LTR consistency for interactive/data states or generator-only routes.

## Full route review remains open

Check mixed Arabic/Latin values, digits and currency; localized product/backend content; icon mirroring; row ordering; directional insets; dialogs/sheets; text wrapping and expansion; input direction; locale switch persistence; and page/navigation transitions. Record every screen and state with a screenshot before labeling RTL consistency verified.
