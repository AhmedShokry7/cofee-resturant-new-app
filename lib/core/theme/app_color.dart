import 'package:cupertino_ui/cupertino_ui.dart';

/// Every colour in the app, and the only file allowed to write one.
///
/// Brand colours are the mutable pair: the runtime theme (and the preview
/// applied at startup) repaints the whole UI through them, so a screen reads
/// [AppColor.primaryColor] rather than caching a copy of it in either mode.
/// Theme roles are named by their job, not by their hue.
class AppColor {
  // Brand
  static const Color primaryDefault = Color(0xff007C63);
  static Color primaryColor = primaryDefault;

  /// The darker gradient stop keeps white button labels readable.
  static Color get primaryColorEnd => primaryColorDeep;

  /// The pressed, header and text-on-tint end of the brand.
  static Color get primaryColorDeep =>
      Color.lerp(primaryColor, blackDefault, 0.18)!;

  /// The brand at 6% strength: a selected row, a soft chip, a tinted header.
  /// Defined as a dark-aware getter in the neutrals section below.

  /// The brand drawn as a ring around a tappable control, such as the bell in
  /// the home header. A getter rather than a swatch: [primaryColor] is the
  /// mutable pair, so the ring has to repaint with the runtime theme.
  static Color get primaryRing => primaryColor.withAlpha(75);

  /// الذهبي الهادئ لشعار الهيدر الأخضر وأيقونة الولاء فوقه: لون واحد يعرفه
  /// كل سطح داكن يحتاج لمسة العلامة الدافئة بلا لون خام في الشاشات.
  static const Color brandGold = Color(0xFFC7925B);

  /// التدرج الأخضر العميق للجزء العلوي من الرئيسية على ثلاث درجات:
  /// الترويسة من [homeHeaderStart] إلى [homeHeaderMid]، وشريط البحث
  /// من [homeHeaderMid] إلى [homeHeaderEnd]، فتبدو الكتلة كلها تدرجًا
  /// واحدًا متواصلًا من أغمق درجة في الأعلى إلى طرف الزر الأساسي في
  /// الأسفل، وتبقى على هوية التطبيق الحالية وتتحدث حين تتحدث.
  static Color get homeHeaderStart =>
      Color.lerp(primaryColor, blackDefault, 0.5)!;
  static Color get homeHeaderMid =>
      Color.lerp(primaryColor, blackDefault, 0.32)!;
  static Color get homeHeaderEnd => primaryColorDeep;

  /// سطح شفاف فوق الأخضر العميق (كبسولة الولاء وزر الجرس): أبيض مخفف
  /// بلا كتابة ألفا في الشاشات.
  static Color get onPrimarySurface => whiteColor.withAlpha(31);

  /// حلقة فوق الأخضر العميق حول زر الجرس وكبسولة الولاء.
  static Color get onPrimaryRing => whiteColor.withAlpha(64);

  static Color secondryColor = secondryDefault;

  // Neutrals
  //
  // الوضع الداكن يقلب هذه الرموز من مكان واحد: [isDarkMode] تضبطها إدارة
  // الوضع (ThemeModeCubit) فتنقلب كل قراءة لاحقة، فلا تبقى شاشة ترسم بحياد
  // فاتح بعد التبديل.
  static bool isDarkMode = false;

  static const _grey = Color(0xff6B6B6B);
  static const _lightGrey = Color(0xffF5F5F5);
  static const _black = Color(0xff000000);
  static const blackDefault = _black;
  static const inkDefault = Color(0xff1A1A1A);
  static Color get greyColor => isDarkMode ? darkTextSecondary : _grey;
  static Color get lightGreyColor => isDarkMode ? darkCard : _lightGrey;
  static Color get blackColor => isDarkMode ? darkText : _black;
  static const whiteColor = Color(0xffFFFFFF);
  static const whiteMuted = Color(0xB3FFFFFF);

  /// الصف المحدَّد والخلفية الملوّنة الناعمة: في الداكن تصير تظليلاً من لون
  /// العلامة بدل الغاشم الفاتح الذي يصمّ على السطح الداكن.
  static Color get primarySoft => primaryColor.withAlpha(isDarkMode ? 56 : 24);

  static Color borderColor = borderDefault;

  /// Light surface color used as fallback background for product images.
  static Color surfaceColor = surfaceDefault;

  /// الأدوار التي تملكها طبقة الشكل المنشورة.
  ///
  /// الثلاثة أعلاه حملت الاسم قبل الاستوديو، وهذا ما أضيف له: خلفية الصفحة
  /// وسطح البطاقة والنصّ، مقصورة على المواضع التي يقرّر فيها الثيم الدور —
  /// فلو رُسمت فوق لون لوحة (`whiteColor`) لتغيّر معها حرفٌ أبيض على زرّ ملوّن.
  /// الأصل هنا هو القيمة التي كان عليها التطبيق، فالطبعة المحايدة ترسم اليوم.
  static Color background = backgroundDefault;
  static Color cardSurface = cardSurfaceDefault;
  static Color textPrimary = textPrimaryDefault;
  static Color textSecondary = textSecondaryDefault;

  /// Input hints follow the published secondary-text role in light mode and
  /// the accessible dark-mode secondary role on dark surfaces.
  static Color get inputTextColor =>
      isDarkMode ? darkTextSecondary : textSecondary;

  /// الأصل الذي ترجع إليه الأدوار حين يلغيها مستند أو لا مستند: تُكتب مرة واحدة
  /// في هذا الملف، فلا يحفظ قارئ التصميم شاشةً ويسترجعها من ذاكرته.
  static const Color secondryDefault = Color(0xff007B40);
  static const Color surfaceDefault = Color(0xffF9F9F9);
  static const Color borderDefault = Color(0xffE6E6E6);
  static const Color backgroundDefault = whiteColor;
  static const Color cardSurfaceDefault = whiteColor;
  static const Color textPrimaryDefault = _black;
  static const Color textSecondaryDefault = _grey;

  /// Built-in Modern preset colours. Kept in the shared semantic token file so
  /// the runtime theme applier selects roles instead of defining raw swatches.
  static const Color modernPrimary = Color(0xFF075E4B);
  static const Color modernSecondary = brandGold;
  static const Color modernCardSurface = Color(0xFFFFFDF9);
  static const Color modernBackground = Color(0xFFF7F3ED);
  static const Color modernTextPrimary = Color(0xFF2E241E);
  static const Color modernTextSecondary = Color(0xFF75675D);
  static const Color modernBorder = Color(0xFFE7DED1);

  /// A glyph on a light surface: pure black reads too harsh next to the text.
  static const Color iconOnLight = Color(0xff242424);

  /// The dimmer behind a modal route or an expanded image.
  static const Color scrimColor = Color(0x8A000000);

  /// No paint at all, for a fill or border that has to be absent.
  static const Color transparent = Color(0x00000000);

  /// Drop shadows, one per strength the app draws. Named by weight, not alpha.
  static const Color shadowSoft = Color(0x14000000);
  static const Color shadowMedium = Color(0x1F000000);
  static const Color shadowStrong = Color(0x4D000000);

  /// The veil over a photo that carries text or a mark on top of it.
  static const Color photoScrim = Color(0x59000000);
  static const Color subtleOverlay = Color(0x11000000);

  // State
  static const greenDefault = Color.fromARGB(255, 1, 116, 1);
  static Color get greenColor => isDarkMode ? primaryColor : greenDefault;

  /// A completed action, such as an item landing in the cart. The pair is the
  /// same green, ending lighter, that the primary button uses for blue.
  static const Color successColorDeep = Color(0xFF15803D);
  static const Color successColor = Color(0xFF22C55E);

  /// Global warning/status role. Provider brands keep their own local roles.
  static const Color warningColor = Color(0xFF92400E);
  static const Color warningColorDark = Color(0xFFFBBF24);
  static const Color warningContainerLight = Color(0xFFFFF3D6);
  static const Color warningContainerDark = Color(0xFF5B3A0B);
  static const Color onWarningContainerLight = Color(0xFF5C3B00);
  static const Color onWarningContainerDark = Color(0xFFFFE7B0);

  /// Global informational/status role.
  static const Color informationColor = Color(0xFF075985);
  static const Color informationColorDark = Color(0xFF7DD3FC);
  static const Color informationContainerLight = Color(0xFFE3F4FC);
  static const Color informationContainerDark = Color(0xFF123D57);
  static const Color onInformationContainerLight = Color(0xFF0C4A6E);
  static const Color onInformationContainerDark = Color(0xFFD5F1FF);

  // Material 3 surface-container roles; values are named by appearance and
  // hierarchy so ThemeData remains the only composition layer.
  static const Color lightSurfaceDim = Color(0xFFE5E7E3);
  static const Color lightSurfaceContainerLow = Color(0xFFFAFAF7);
  static const Color lightSurfaceContainer = Color(0xFFF3F4F0);
  static const Color lightSurfaceContainerHigh = Color(0xFFEFF0EC);
  static const Color darkSurfaceDim = Color(0xFF111827);
  static const Color darkSurfaceBright = Color(0xFF303A49);
  static const Color darkSurfaceContainerLowest = Color(0xFF0C1119);
  static const Color darkSurfaceContainerLow = Color(0xFF161F2C);
  static const Color darkSurfaceContainerHigh = Color(0xFF222D3C);
  static const Color darkSurfaceContainerHighest = Color(0xFF2A3544);
  static const Color darkInverseSurface = Color(0xFFE6E9ED);
  static const Color lightInverseSurface = Color(0xFF202523);

  static const Color successContainerLight = Color(0xFFE8F5EA);
  static const Color successContainerDark = Color(0xFF164B2B);
  static const Color onSuccessDark = Color(0xFF06210F);
  static const Color onSuccessContainerLight = Color(0xFF14532D);
  static const Color onSuccessContainerDark = Color(0xFFD8FBE3);
  static const Color onWarningLight = Color(0xFFFFFFFF);
  static const Color onWarningDark = Color(0xFF2B1700);
  static const Color onInformationLight = Color(0xFFFFFFFF);
  static const Color onInformationDark = Color(0xFF062033);
  static const Color disabledForegroundLight = Color(0xFF68716A);
  static const Color disabledForegroundDark = Color(0xFF7D8794);
  static const Color disabledContainerLight = Color(0xFFE8EAE6);
  static const Color disabledContainerDark = Color(0xFF303A49);
  static const Color focusColorDark = Color(0xFF9BE6D3);

  /// Payment-provider and card-network artwork colors. These are brand marks,
  /// not application accent roles; keeping them here lets payment widgets use
  /// the centralized color source without recoloring the providers.
  static const Color stcPayStart = Color(0xFF5B159A);
  static const Color stcPayEnd = Color(0xFF3D0878);
  static const Color stcPayShadow = Color(0x293D0878);
  static const Color stcPaySoft = Color(0xFFE9D8F7);
  static const Color stcPayAction = Color(0xFF4B0A86);
  static const Color stcPayMarkSurface = Color(0x29FFFFFF);
  static const Color errorSurface = Color(0x14DC2626);
  static const Color errorBorder = Color(0x3DDC2626);
  static const Color visaBlue = Color(0xFF1434CB);
  static const Color visaNavy = Color(0xFF071B5B);
  static const Color mastercardCharcoal = Color(0xFF303030);
  static const Color mastercardBlack = Color(0xFF111111);
  static const Color amexBlue = Color(0xFF2E77BC);
  static const Color amexNavy = Color(0xFF17466E);
  static const Color madaPurple = Color(0xFF6B2D91);
  static const Color madaDeepPurple = Color(0xFF35154F);
  static const Color discoverCharcoal = Color(0xFF333333);
  static const Color discoverBlack = Color(0xFF151515);
  static const Color unionPayRed = Color(0xFFD63435);
  static const Color unionPayBlue = Color(0xFF163E78);

  /// Used for messages that block an action, such as an option combination the
  /// selected branch cannot make. It was missing, so an unavailable product had
  /// no established colour to reuse.
  static const errorColor = Color(0xFFDC2626);

  /// The darker half of [errorColor], for a gradient that reports a failure.
  static const Color errorColorDeep = Color(0xFFB91C1C);

  /// The dot that counts unread items. Brighter than [errorColor] because it
  /// sits on a white chip and has to read as a badge, not as an error message.
  static const Color unreadBadgeColor = Color(0xFFFF3B30);

  /// Skeleton placeholders, one step apart so the highlight sweep is visible.
  static Color get skeletonBase =>
      isDarkMode ? darkCard : const Color(0xffE9E9E9);
  static Color get skeletonHighlight =>
      isDarkMode ? darkSurface : const Color(0xffF7F7F7);

  // Dark mode
  static const darkBackground = Color(0xff111827);
  static const darkSurface = Color(0xff1B2432);
  static const darkCard = Color(0xff1B2432);
  static const darkBorder = Color(0xff3A3A3A);
  static const darkText = Color(0xffF2F4F7);
  static const darkTextSecondary = Color(0xffAAB3C0);
}
