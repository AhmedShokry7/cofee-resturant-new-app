import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/theme_class.dart';

/// حاضنة العينات الذهبية المشتركة — تحميل الخطوط والثيم واللغة مرة
/// واحدة لكل ملفات العينات، بدل تكرار الإعداد في كل ملف.
Future<void> loadGoldenFonts() async {
  final fontLoader = FontLoader('IBM Plex Sans Arabic')
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
  await fontLoader.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  await (FontLoader('packages/hugeicons/HgiStrokeRounded')..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      ))
      .load();
}

/// يضخّ عيّنة داخل تطبيق مصغّر بثيم فاتح، بعرض نافذة محدَّد.
///
/// ضخّتان بمده محددة: الدوّار لا يستقر أبدًا فلا يصلح pumpAndSettle.
Future<void> pumpGolden(
  WidgetTester tester,
  Widget child, {
  Locale locale = const Locale('ar'),
  double width = 900,
}) async {
  tester.view.physicalSize = Size(width, 500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    mui.MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeClass.light(),
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: mui.GlobalMaterialLocalizations.delegates,
      home: mui.Scaffold(
        backgroundColor: AppColor.adminSubtle,
        body: mui.Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: mui.Align(
            alignment: mui.AlignmentDirectional.topStart,
            child: child,
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump(const Duration(milliseconds: 200));
}
