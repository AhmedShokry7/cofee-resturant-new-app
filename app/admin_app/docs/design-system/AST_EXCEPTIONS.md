# Individually reviewed AST color exceptions

The AST baseline is a regression ratchet only; a finding in this list is not evidence of design-system compliance. Every remaining literal belongs to the existing visual-editor color authoring surface. These values seed customer-editable themes, preset previews, component-type indicators, preview canvases, or preview shadows. They are serialized/rendered theme content rather than Admin chrome or shared component styling. The theme editor intentionally keeps these distinct values to preserve authored previews.

| Source | Existing preview token/value | Exception reason |
|---|---|---|
| `visual_editor_theme_tokens.dart:17` | `static const Color bgWarmOffWhite = Color(0xFFFAF9F6);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:18` | `static const Color surfaceSoftCream = Color(0xFFFDFBF7);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:19` | `static const Color surfaceSoftCreamSecondary = Color(0xFFF6F2EB);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:20` | `static const Color canvasBg = Color(0xFFEFECE6);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:23` | `static const Color ffPrimary = Color(0xFF0FA284);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:24` | `static const Color ffPrimaryLight = Color(0xFF87E1C5);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:25` | `static const Color ffSecondary = Color(0xFF087F68);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:26` | `static const Color ffSecondaryLight = Color(0xFF5CD1B1);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:30` | `static const Color secondaryCoffeeBrown = Color(0xFF6E473B);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:31` | `static const Color secondaryCoffeeLight = Color(0xFFF4ECE8);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:33` | `static const Color textDarkCharcoal = Color(0xFF1E2621);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:34` | `static const Color textMutedGray = Color(0xFF6E7972);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:35` | `static const Color textSubtle = Color(0xFF9AA49E);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:37` | `static const Color borderWarmGray = Color(0xFFE4DFD5);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:38` | `static const Color borderLight = Color(0xFFEFEBE4);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:39` | `static const Color borderFocus = Color(0xFF2C4C38);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:41` | `static const Color statusSuccess = Color(0xFF2E7D32);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:42` | `static const Color statusSuccessBg = Color(0xFFEDF7ED);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:43` | `static const Color statusWarning = Color(0xFFD97706);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:44` | `static const Color statusWarningBg = Color(0xFFFFFBEB);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:45` | `static const Color statusError = Color(0xFFDC2626);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:46` | `static const Color statusErrorBg = Color(0xFFFEF2F2);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:47` | `static const Color statusInfo = Color(0xFF2563EB);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:48` | `static const Color statusInfoBg = Color(0xFFEFF6FF);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:60` | `static const Color ffDarkRail = Color(0xFF12161B);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:61` | `static const Color ffDarkSurface = Color(0xFF181D24);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:62` | `static const Color ffDarkSurfaceSecondary = Color(0xFF1F252E);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:63` | `static const Color ffDarkBorder = Color(0xFF28323E);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:64` | `static const Color ffDarkCanvas = Color(0xFF0E1216);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:65` | `static const Color ffLightRail = Color(0xFF1E2822);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:66` | `static const Color ffLightCanvas = Color(0xFFF0EBE1);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:99` | `? const Color(0xFFF8FAFC)` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:104` | `? const Color(0xFF94A3B8)` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:115` | `return const Color(0xFF10B981); // Emerald` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:118` | `return const Color(0xFF8B5CF6); // Purple` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:123` | `return const Color(0xFFF59E0B); // Amber` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:126` | `return const Color(0xFF06B6D4); // Cyan` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:131` | `return const Color(0xFF38BDF8); // Sky blue` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:136` | `return const Color(0xFF6366F1); // Indigo` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:138` | `return const Color(0xFFEC4899); // Pink` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:140` | `return const Color(0xFF14B8A6); // Teal` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:148` | `: const Color(0xFFE2F2EB);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:159` | `? const Color(0xFF2B3547)` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:160` | `: const Color(0xFFDCD6CB);` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:166` | `colors: [Color(0xFF0FA284), Color(0xFF087F68)],` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:166` | `colors: [Color(0xFF0FA284), Color(0xFF087F68)],` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:176` | `: const Color(0x1422332B),` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:183` | `: const Color(0x0A22332B),` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:210` | `: const Color(0x0C2C4C38),` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:223` | `: const Color(0x1F22332D),` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |
| `visual_editor_theme_tokens.dart:231` | `: const Color(0x0D22332D),` | Visual-editor authored theme or preview content; retained for compatibility with existing customer theme rendering. |

Do not add feature-page or shared-widget literals to this exception list. An Admin UI role must use `ColorScheme`, `AppColor`, `AdminSemanticColors`, or the appropriate widget theme.