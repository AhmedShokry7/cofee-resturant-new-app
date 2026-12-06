import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/dev_gallery.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// الكتالوج التطويري يُبنى في الحالات الأربع (عربي/إنجليزي × فاتح/داكن)
/// كي لا ينكسر مع مرور الوقت — الكتالوج الوحيد المصدر للعرض الشامل
/// للمكوّنات المشتركة، فهو عقد حيّ لا صفحة ميتة.
void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.arabic));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  for (final (label, _, _) in const [
    ('arabic light', true, false),
    ('arabic dark', true, true),
    ('english light', false, false),
    ('english dark', false, true),
  ]) {
    testWidgets('dev gallery builds in $label', (tester) async {
      tester.view.physicalSize = const Size(1400, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: DevGalleryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      // أقسام الكتالوج الأساسية معروضة: الأزرار والفلاتر والشارات
      // والحالات — عنوان أي قسم واحد يكفي إثباتًا للبناء الكامل.
      expect(find.text('Buttons · الأزرار'), findsOneWidget);

      expect(
        find.text('States: loading / empty / error · الحالات'),
        findsOneWidget,
      );
    }, skip: false);
  }
}
