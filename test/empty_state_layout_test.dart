import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/shared/widgets/app_icon.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/empty_state.dart';

void main() {
  for (final width in [320.0, 900.0]) {
    for (final rtl in [false, true]) {
      testWidgets(
        'empty message and action share the page centre at $width / rtl=$rtl',
        (tester) async {
          tester.view.physicalSize = Size(width, 740);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              theme: rtl ? ThemeClass.dark() : ThemeClass.light(),
              home: Directionality(
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                child: Scaffold(
                  appBar: AppBar(title: const Text('Page')),
                  body: EmptyState(
                    icon: AppIcons.creditCard,
                    title: rtl ? 'لا توجد بطاقات محفوظة' : 'No saved cards',
                    action: CustomBtn(
                      key: const ValueKey('empty-action'),
                      text: rtl ? 'إضافة بطاقة' : 'Add card',
                      onPressed: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final page = tester.getRect(find.byType(EmptyState));
          final icon = tester.getRect(find.byType(AppIcon));
          final action = tester.getRect(
            find.byKey(const ValueKey('empty-action')),
          );
          expect((icon.top + action.bottom) / 2, closeTo(page.center.dy, 1));
          expect(action.center.dx, closeTo(page.center.dx, 1));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'a short screen with enlarged text can scroll to the empty action',
    (tester) async {
      tester.view.physicalSize = const Size(320, 240);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2.5)),
            child: Scaffold(
              body: EmptyState(
                icon: AppIcons.location,
                title: 'No addresses saved yet',
                subtitle: 'Add an address to choose where your next order will arrive.',
                action: CustomBtn(text: 'Add address', onPressed: () => taps++),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add address'));
      await tester.tap(find.text('Add address'));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
