// توكنات الهندسة: المصدر الوحيد للمسافات والحواف والأحجام في التطبيق كله.
//
// ثلاث عائلات فقط، ولا رقم يتكرر في عائلتين:
//   AppSpacing  للمسافات والحشو والفواصل  (شبكة: 2، 4، 8، 12، 16، 20، 24، 32، 48)
//   AppRadius   لنص أقطار الزوايا         (شبكة: 2، 4، 8، 12، 16، 20، 24 + pill)
//   AppSizes    لأحجام الصناديق والأيقونات (شبكة خطوتها نقطتان)
// أمّا AppDimensions فتحتوي المقاسات الدلالية لمكون بعينه (حقل، جدول، كارت سجل، صفحة)
// وتُبنى على العائلات الثلاث كلما تساوي قيمة أحد خطواتها.
import 'package:flutter/animation.dart';

/// مسافات الحشو والفواصل بين العناصر.
abstract final class AppSpacing {
  AppSpacing._();

  /// بلا مساحة.
  static const double none = 0.0;

  /// ضيقة جدًا: فاصل شعري بين علامتين.
  static const double xxs = 2.0;

  /// ضيقة: داخل الشارات والأوسمة.
  static const double xs = 4.0;

  /// صغيرة: المسافة الافتراضية بين عنصرين متجاورين.
  static const double sm = 8.0;

  /// متوسطة: حشو الحقول والبطاقات الصغيرة.
  static const double md = 12.0;

  /// كبيرة: حشو البطاقات.
  static const double lg = 16.0;

  /// أكبر: فواصل أقسام داخل الحقل الواحد.
  static const double xl = 20.0;

  /// كبيرة جدًا: حشو صناديق الصفحة.
  static const double xxl = 24.0;

  /// قصوى: هوامش الصفحة.
  static const double xxxl = 32.0;

  /// فسحة نادرة بين الكتل الكبيرة.
  static const double huge = 48.0;
}

/// نص أقطار زوايا العناصر.
abstract final class AppRadius {
  AppRadius._();

  /// زاوية قائمة بلا انحناء.
  static const double none = 0.0;

  /// للانحناءات الشعرية على الحدود الرفيعة.
  static const double xs = 2.0;

  /// للانحناء الصغير داخل الجداول.
  static const double sm = 4.0;

  /// الانحناء المعتاد للبطاقات الصغيرة والأوسمة.
  static const double md = 8.0;

  /// الانحناء المعتاد للحقول والبطاقات.
  static const double lg = 12.0;

  /// انحناء الكروت والأزرار الكبيرة.
  static const double xl = 16.0;

  /// انحناء النوافذ الحوارية.
  static const double xxl = 20.0;

  /// انحناء الأجزاء العائمة.
  static const double xxxl = 24.0;

  /// شكل الكبسولة: قيمة أكبر من أي عنصر فتُقص عند النصف.
  static const double pill = 999.0;

  // استثناءات موثقة: أطر محاكاة الأجهزة، انحناءها من تصميم الجهاز نفسه لا من الشبكة.

  /// جسم الهاتف في معاينة المتجر.
  static const double phoneBody = 40.0;

  /// شاشة الهاتف داخل جسمه.
  static const double phoneScreen = 32.0;

  /// جسم محاكي أندرويد.
  static const double emulatorBody = 36.0;

  /// شاشة المحاكي داخل جسمه.
  static const double emulatorScreen = 29.0;
}

/// أحجام الصناديق والأيقونات والنقاط على شبكة خطوة نقطتين.
///
/// كل خطوة تستخدمها شاشة موضوعة هنا؛ أضف خطوة جديدة عند الحاجة بدل كتابة
/// رقم مباشر داخل الـ widget.
abstract final class AppSizes {
  AppSizes._();

  /// خط رفيع بمقدار بكسل واحد.
  static const double px1 = 1.0;
  static const double px2 = 2.0;
  static const double px4 = 4.0;
  static const double px6 = 6.0;
  static const double px8 = 8.0;
  static const double px10 = 10.0;
  static const double px12 = 12.0;
  static const double px14 = 14.0;
  static const double px16 = 16.0;
  static const double px18 = 18.0;
  static const double px20 = 20.0;
  static const double px22 = 22.0;
  static const double px24 = 24.0;
  static const double px26 = 26.0;
  static const double px28 = 28.0;
  static const double px30 = 30.0;
  static const double px32 = 32.0;
  static const double px34 = 34.0;
  static const double px36 = 36.0;
  static const double px38 = 38.0;
  static const double px40 = 40.0;
  static const double px42 = 42.0;
  static const double px44 = 44.0;
  static const double px48 = 48.0;
  static const double px52 = 52.0;
  static const double px56 = 56.0;
  static const double px64 = 64.0;
  static const double px72 = 72.0;
  static const double px96 = 96.0;
}

/// مدد ومنحنيات الحركة المعتمدة. الواجهات لا تكتب `Duration` ولا
/// `Curves` حرفيًا بل تشير إلى هذه الأسماء، كي لا تتباين مكوّنة تكتب
/// ٢٥٠ وأختها ٣٠٠ لنفس الإحساس.
abstract final class AppMotion {
  const AppMotion._();

  /// تلميحات وتفاعلات صغيرة: ظل زر، تغيّر لون سريع.
  static const Duration fast = Duration(milliseconds: 160);

  /// حركة مكوّن قياسية: فتح قائمة، تبديل حالة.
  static const Duration normal = Duration(milliseconds: 200);

  /// ظهور وانتقالات تحتاج تنفّسًا: ألواح، إظهار محتوى.
  static const Duration smooth = Duration(milliseconds: 300);

  /// انتقالات أبطأ قليلًا كالشريط القابل للطيّ.
  static const Duration deliberate = Duration(milliseconds: 350);

  /// المنحنى المعتمد لمعظم الحركات: يخرج سريعًا ويستقر بنعومة.
  static const Curve emphasized = Curves.easeOutCubic;

  /// منحنى بسيط للانتقالات القصيرة.
  static const Curve standard = Curves.easeOut;

  /// Starting scale for the order-confirmed banner.
  static const double checkoutSuccessInitialScale = 0.94;
}

/// مقاسات دلالية لمكون بعينه؛ لا رقم هنا يكرر رقمًا في العائلات الثلاث.
abstract final class AppDimensions {
  static const double editorLayersWidth = 282;
  static const double editorInspectorWidth = 350;
  static const double editorImagePreviewHeight = 120;
  static const double editorPreviewMinWidth = 384;
  static const double editorWide =
      editorLayersWidth + editorInspectorWidth + editorPreviewMinWidth;
  static const double editorPickerHeight = 560;
  const AppDimensions._();

  // الشعار
  static const double logoSmall = AppSizes.px40;
  static const double logoMedium = AppSizes.px64;
  static const double logoStartup = AppSizes.px96;
  static const double logoIcon = AppSizes.px36;

  // أعرض الاستخدام المشترك
  static const double formMaxWidth = 420.0;

  /// Compact toast width that remains inside narrow admin viewports.
  static const double toastWidth = 320.0;
  static const double sidebarWidth = 248.0;
  static const double sidebarLogoSize = AppSizes.px44;

  // عروض الحوارات الدلالية: عرض يعني دورًا. استبدل العرض الحرفي
  // الذي يطابق أحد هذه الأدوار قبل أن تخترع رقمًا جديدًا.
  /// حوار نموذج قصير (إدخال واحد إلى ثلاثة): موافقات وإدخال سريع.
  static const double dialogFormWidth = 420.0;

  /// حوار انتقاء (اختيار موظف/فرع/تاريخ مع قائمة).
  static const double dialogPickerWidth = 440.0;

  /// حوار تحرير مندوب التوصيل كما هو مصمم في لوحة إدارة التوصيل.
  static const double dialogStaffEditorWidth = 460.0;

  /// لوحة جانبية داخل حوار (معاينة/تفاصيل مقسمة).
  static const double dialogPanelWidth = 560.0;

  /// حوار عريض بنموذج كامل (حقول متعددة في صفين).
  static const double dialogWideWidth = 620.0;

  /// ورقة عمل داخل حوار (محرّر محتوى أو جدول مضمن).
  static const double dialogSheetWidth = 760.0;

  /// Checkout workspace with an order summary beside the payment keypad.
  static const double posCheckoutDialogWidth = 1040.0;

  /// The order panel stays compact so the catalogue keeps more width.
  static const double posCartPanelMinWidth = 288.0;
  static const double posCartPanelMaxWidth = 360.0;
  static const double posCartPanelWidthFactor = 0.25;
  static const double posCartSheetMaxWidth = 680.0;
  static const double posNavigationRailWidth = AppSizes.px72;
  static const double posProductCardPreferredWidth = 208.0;
  static const double posProductCardAspectRatio = 1.0;
  static const double posProductCardMinHeight = 192.0;
  static const double posProductCardMaxHeight = 260.0;
  static const double posToolbarInlineSearch = 1040.0;
  static const double posToolbarControlHeight = AppSizes.px48;
  static const double posToolbarBranchMaxWidth = 196.0;
  static const double posToolbarShiftMaxWidth = 180.0;
  static const double posCategoryRailHeight = AppSizes.px48;
  static const double posDesktopSplitWidth = 960.0;
  static const double posCheckoutTwoColumnMinWidth = 960.0;
  static const double posCheckoutModalMinWidth = 640.0;
  static const double posCheckoutKeyHeight = AppSizes.px52;
  static const double posCheckoutQuickAmountHeight = AppSizes.px56;
  static const double posCheckoutQuickAmountMinWidth = 64.0;
  static const double posCheckoutExactAmountMinWidth = 104.0;
  static const double posCheckoutMethodHeight = AppSizes.px52;
  static const double posCartBarHeight = AppSizes.px72;

  /// مساحة نافذة إعداد جدول الاستلام، التي تعرض جدول الأيام والاستثناءات جنبًا إلى جنب.
  static const double pickupScheduleDialogWidth = 920.0;
  static const double pickupScheduleDialogHeight = 760.0;

  /// سجل تدقيق تشغيلي يحتاج مساحة لعرض بيانات الحدث كاملة.
  static const double dialogAuditWidth = 680.0;

  // هوامش الصفحة
  /// الهامش الأيسر والأيمن في كل صفحة؛ غيّره لتحريك محتوى كل الصفحات معًا.
  static const double pageHorizontalPadding = AppSpacing.xxxl;

  /// الهامش العلوي والسفلي في كل صفحة.
  static const double pageVerticalPadding = AppSpacing.xxl;

  /// الحشو داخل البطاقة التي تحوي جسم الصفحة.
  static const double pageCardPadding = AppSpacing.lg;

  /// أقصى عرض لمحتوى الصفحة قبل أن يُوسَّط.
  ///
  /// ارفعه ليستفيد من الشاشة العريضة، وخفضه للحفاظ على قراءة الصفوف الطويلة.
  static const double contentMaxWidth = 1760.0;

  /// Map viewport used by the delivery operations workspace.
  static const double deliveryOperationsMapHeight = 420.0;

  /// Customer map viewport inside delivery order details.
  static const double deliveryDetailsMapHeight = 260.0;
  static const double deliveryRepCardWidth = 360.0;
  static const double deliverySettingsControlWidth = 300.0;

  /// تحت هذا العرض تتحول جداول السجلات إلى بطاقات.
  static const double tableBreakpoint = 720.0;

  /// تحت هذا العرض تتخلى صفحة الدخول عن لوحة العلامة.
  static const double loginWideBreakpoint = 900.0;

  // جدول البيانات
  static const double tableRowMinHeight = AppSizes.px64;
  static const double tableRowMaxHeight = 84.0;
  static const double tableColumnSpacing = AppSizes.px28;
  static const double tableThumbnailSize = AppSizes.px64;
  static const double cardThumbnailSize = AppSizes.px64;
  static const double cardImageHeight = 156.0;

  // بطاقة السجل
  static const double recordCardRadius = AppRadius.md;

  /// العرض الذي تُقاس عنده أعمدة شبكة البطاقات: مساحة الشاشة تُقسم عليه،
  /// فيأتي عدد الأعمدة من حجم النافذة لا من عتبات مكتوبة في كل صفحة.
  static const double recordCardIdealWidth = 280.0;

  /// أقصى أعمدة الشبكة: بعد هذا العرض تكبر البطاقة مع الشاشة بدل أن تصغر،
  /// لأن الاسم تحتها يصبح غير مقروء.
  static const int recordCardMaxColumns = 5;
  static const double bannerCardIdealWidth = 340.0;
  static const int bannerCardMaxColumns = 4;
  static const double bannerCardExtent = 348.0;
  static const double bannerCardImageHeight = 190.0;
  static const double bannerImageDialogPreviewHeight = 150.0;
  static const double bannerImageDialogMaxBodyHeight = 320.0;
  static const double recordFieldRadius = AppRadius.sm;
  static const double recordFieldHeight = AppSizes.px36;
  static const double recordFieldLabelWidth = 94.0;
  static const double recordFieldValueWidth = AppSizes.px48;
  static const double recordFieldActionWidth = AppSizes.px32;
  static const double recordCheckBoxSize = AppSizes.px20;
  static const double recordCheckBoxColumnWidth = 31.0;
  static const double recordActionCircle = AppSizes.px30;
  static const double recordCardImageMaxHeight = 260.0;
  static const double recordImageInset = 15.0;
  static const double recordLangWidth = AppSizes.px48;
  static const double recordLanguageTagHeight = AppSizes.px32;
  static const double recordPriceRowWidth = 289.0;
  static const double recordFooterHeight = AppSizes.px40;
  static const double recordSaveBarHeight = AppSizes.px40;

  // شبكة بطاقات المنتجات
  /// أضيق عرض لبطاقة المنتج قبل أن يقل عدد الأعمدة.
  static const double productCardMinWidth = 280.0;

  /// أكثر عدد بطاقات في الصف على الشاشات العريضة.
  static const int productCardMaxColumns = 5;

  // حقل النموذج: القيم الفردية (13، 21) بقيت أرقامًا لأنها مقاس بصري خاص بالحقل لا خطوة من الشبكة.
  static const double fieldRadius = AppRadius.lg;
  static const double fieldPadding = AppSizes.px14;
  static const double fieldVerticalPadding = 13.0;
  static const double fieldIconSize = 21.0;
  static const double fieldIconBox = AppSizes.px40;
  static const double fieldIconMinHeight = AppSizes.px24;
  static const double fieldIconStart = AppSizes.px14;
  static const double fieldIconEnd = AppSizes.px10;
  static const double fieldLabelGap = AppSpacing.xs;
  static const double fieldLabelBottom = AppSpacing.sm;
  static const double fieldBorderWidth = AppSizes.px1;
  static const double fieldFocusBorderWidth = AppSizes.px2;

  // مكونات مشتركة
  /// عرض بطاقة ملخص الطلب في الصف الأفقي.
  static const double orderSummaryCardWidth = 168.0;

  // حوار «الأحجام والإضافات» الذي يُفتح من بطاقة المنتج
  /// عرض معاينة السعر النهائي في سطر خيار واحد.
  static const double productOptionPriceWidth = 96.0;

  /// أقصى ما يبلغه الحوار من عرض وارتفاع؛ ما زاد عليهما يُمرَّر.
  static const double productOptionDialogMaxWidth = 760.0;
  static const double productOptionDialogMaxHeight = 620.0;
  static const double searchFieldWidth = 320.0;
  static const double searchFieldWidthCompact = 240.0;
  static const double toolbarActionHeight = AppSizes.px42;
  static const double dialogButtonHeight = AppSizes.px40;
  static const double placeholderIconBox = 72.0;

  /// ضلع مصغّر صورة المنتج في شريط المعاينة، عرضًا كان أو ارتفاعًا.
  static const double imageThumbnailTileSize = 84.0;

  /// أقصى عرض بكسلي يُفكّ تشفير الصورة إلى مثله؛ ما يزيد عليه يُصغَّر قبل
  /// الرسم حتى لا تُجمَّد واجهة الأدمن بفكّ صورة بكاميرا الهاتف كاملة.
  static const double imagePreviewCacheWidth = 768;

  /// ارتفاع معاينة الصورة داخل نافذة اختيار المصدر.
  static const double imageDialogPreviewHeight = 260;

  /// أعلى ما تبلغه نافذة الصورة: ما زاد عليها يُمرَّر، حتى لا تخرج المصادر
  /// نفسها خارج الشاشة على الهاتف الصغير.
  static const double imageDialogMaxBodyHeight = 420;
  static const double indicatorSize = AppSizes.px24;
  static const double iconSizeSm = AppSizes.px20;
  static const double spinnerSize = AppSizes.px22;
  static const double spinnerSizeLg = AppSizes.px24;
  static const double spinnerStroke = 2.5;
  static const double borderStrong = AppSizes.px2;

  /// ارتفاع السطر المضغوط داخل الجداول.
  static const double textHeightTight = 1.4;

  // رسوم لوحة التحكم
  /// قطر رسم الدونات وسماكة حلقته: مقاسان بصريان للرسم لا خطوة من الشبكة.
  static const double donutSize = 150.0;
  static const double donutThickness = 18.0;

  /// ارتفاع لوحة المنحنى دون صف تسميات المحور.
  static const double trendChartHeight = 210.0;

  /// أقصى عدد تسميات تُطبع تحت المنحنى؛ المحور ينقصها حين يضيق العرض.
  static const int trendChartLabelCount = 7;

  /// مدة ظهور الرسوم والشريط عند أول رسم، موحّدة كي لا تتباين البطاقات.
  static const Duration chartRevealDuration = Duration(milliseconds: 600);

  /// مدة ملء حلقة هدف الشهر ورقم نسبتها: أطول قليلًا كي يُقرأ التقدّم لا يُومَض.
  static const Duration targetRingRevealDuration = Duration(milliseconds: 1200);

  /// الفارق بين بطاقة والتي تليها في الظهور المتدرّج، بالترتيب على الصفحة.
  static const Duration revealStepDelay = Duration(milliseconds: 60);

  /// تدرّج المنطقة المسحوبة تحت خط المنحنى، من لون الخط إلى الشفافية.
  static const double trendAreaTopAlpha = .18;

  /// الفجوة بين قطعتي دونات، بالدرجات.
  static const double donutGapDegrees = 2.5;

  // إطار صفحات السجلات (AdminPageFrame)
  /// الفراغ الجانبي خارج عمود الصفحة، وعلى النافذة الضيقة.
  /// Shared page inset scaled to the available width so content gains space
  /// continuously as the viewport gets narrower.
  static double pageHorizontalInset(double width) =>
      (width * 0.025).clamp(8.0, 36.0).toDouble();

  /// الحشو الداخلي لعمود الصفحة: جانبين وسقف وأرضية.
  static const double pageFrameInnerTopWide = AppSpacing.xxl;
  static const double pageFrameInnerTopNarrow = AppSpacing.lg;
  static const double pageFrameInnerBottomWide = 21.0;
  static const double pageFrameInnerBottomNarrow = AppSpacing.md;

  /// أقصى عرض لعمود الصفحة قبل أن يوسَّط.
  static const double pageFrameMaxContentWidth = 1600.0;

  /// أقصى عرض لصفحة سجل مفردة (تفاصيل الطلب) حيث تقرأ عمودًا واحدًا.
  static const double detailMaxContentWidth = 1280.0;

  /// مستويات عرض جسم الديالوج: تختار كل نافذة المستوى الذي يستوعب حقولها،
  /// فالأرقام مقياسًا واحدًا مشتركًا بدل رقم حر في كل نموذج.
  static const double dialogBodyWidthCompact = 320.0;
  static const double dialogBodyWidthSmall = 360.0;
  static const double dialogBodyWidthMedium = 400.0;
  static const double dialogBodyWidthWide = 440.0;
  static const double dialogBodyWidthLarge = 480.0;
  static const double dialogBodyWidthContent = 500.0;
  static const double dialogBodyWidthPanel = 520.0;
  static const double dialogBodyWidthExtra = 600.0;
  static const double dialogBodyWidthExtraWide = 620.0;
  static const double dialogBodyWidthFull = 640.0;

  /// مستويات ارتفاع جسم الديالوج حين يمرر محتواه داخليًا بدل النافذة.
  static const double dialogBodyHeightShort = 120.0;
  static const double dialogBodyHeightImage = 260.0;
  static const double dialogBodyHeightPicker = 300.0;
  static const double dialogBodyHeightForm = 400.0;
  static const double dialogBodyHeightTall = 560.0;

  /// ارتفاع كانفس الدليل في تخطيط الهاتف: كل صفحة تختار المستوى الذي يستوعب
  /// جدولها قبل أن تمرر الصفحة، فتبقى الأرقام في مكان واحد.
  static const double directoryCanvasHeightSm = 560.0;
  static const double directoryCanvasHeightMd = 620.0;
  static const double directoryCanvasHeightLg = 640.0;
  static const double directoryCanvasHeightXl = 660.0;
  static const double directoryCanvasHeightXxl = 700.0;
  static const double directoryCanvasHeightXxxl = 720.0;
  static const double directoryCanvasHeightHuge = 760.0;
}

/// نقاط عرض النافذة التي يغيّر عندها التخطيط شكله.
abstract final class AppBreakpoints {
  const AppBreakpoints._();

  /// شبكة لوحة صحة الدفع تصير عمودًا واحدًا.
  static const double cardGrid = 520.0;

  /// Minimum card content width for the event request detail cells to use two columns.
  static const double eventRequestInfoGridMinWidth = 340.0;

  /// Keeps customer booking review cards readable on wide reservation pages.
  static const double customerReservationRequestMaxWidth = 760.0;
  static const double customerReservationInfoCellWidth = 220.0;

  /// الديالوجات تأخذ حشوها الضيق.
  static const double dialogPadding = 600.0;

  /// مساحة عمل صور المنتج تصير عمودًا واحدًا.
  static const double imageWorkspace = 640.0;

  /// صفحات السجلات تتحول إلى كانفس قابل للتمرير بدل العمود الممتد.
  static const double pageCanvas = 700.0;

  /// مساحة الهاتف الضيقة فقط تجعل مقاييس المطبخ عمودين؛ على التابلت تصطف
  /// المقاييس الأربعة في صف واحد.
  static const double kitchenMetricsGrid = 600.0;

  /// النافذة تعتبر واسعة: بطاقات المقاييس تصير عمودين والديالوج العريض يصغر.
  static const double wideLayout = 900.0;

  /// Keep the admin navigation in a drawer until a tablet has enough room for
  /// both a persistent sidebar and the page's working area.
  static const double adminDesktopShell = 1200.0;
}
