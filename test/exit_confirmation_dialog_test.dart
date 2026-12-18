import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/main/presentation/views/widgets/exit_confirmation_dialog.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await font.load();
    final icons = FontLoader('packages/hugeicons/HgiStrokeRounded')
      ..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      );
    await icons.load();
  });

  for (final scenario in <({String language, bool arabic, TextDirection dir})>[
    (language: 'en', arabic: false, dir: TextDirection.ltr),
    (language: 'ar', arabic: true, dir: TextDirection.rtl),
  ]) {
    testWidgets(
      'equal accessible actions and dialog capture · ${scenario.language}',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeClass.light(),
            locale: Locale(scenario.language),
            home: Directionality(
              textDirection: scenario.dir,
              child: const Scaffold(body: SizedBox.shrink()),
            ),
          ),
        );
        final dialogFuture = showDialog<void>(
          context: tester.element(find.byType(Scaffold)),
          builder: (_) => Directionality(
            textDirection: scenario.dir,
            child: ExitConfirmationDialog(
              isArabic: scenario.arabic,
              onStay: () {},
              onExit: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final staySize = tester.getSize(
          find.byKey(const Key('exit_dialog_stay')),
        );
        final exitSize = tester.getSize(
          find.byKey(const Key('exit_dialog_exit')),
        );
        expect(staySize.width, closeTo(exitSize.width, 0.01));
        expect(staySize.height, closeTo(exitSize.height, 0.01));
        expect(staySize.height, AppSizes.px48);
        expect(exitSize.height, AppSizes.px48);
        final stayRect = tester.getRect(
          find.byKey(const Key('exit_dialog_stay')),
        );
        final exitRect = tester.getRect(
          find.byKey(const Key('exit_dialog_exit')),
        );
        expect(
          scenario.dir == TextDirection.rtl
              ? stayRect.left > exitRect.left
              : stayRect.left < exitRect.left,
          isTrue,
        );
        final stayFrameFinder = find
            .ancestor(
              of: find.byKey(const Key('exit_dialog_stay')),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is DecoratedBox &&
                    widget.decoration is BoxDecoration &&
                    (widget.decoration as BoxDecoration).border != null,
              ),
            )
            .first;
        final stayFrame = tester.widget<DecoratedBox>(stayFrameFinder);
        expect(tester.getSize(stayFrameFinder).height, exitSize.height);
        expect(
          (stayFrame.decoration as BoxDecoration).border!.top.color,
          AppColor.primaryColor,
        );
        expect(
          find.ancestor(
            of: find.byKey(const Key('exit_dialog_exit')),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is DecoratedBox &&
                  widget.decoration is BoxDecoration &&
                  (widget.decoration as BoxDecoration).border?.top.color ==
                      AppColor.primaryColor,
            ),
          ),
          findsNothing,
        );
        expect(
          tester
              .widget<CustomTextButton>(
                find.byKey(const Key('exit_dialog_stay')),
              )
              .style,
          isNull,
        );
        expect(find.text(scenario.arabic ? 'البقاء' : 'Stay'), findsOneWidget);
        expect(find.text(scenario.arabic ? 'خروج' : 'Exit'), findsOneWidget);
        expect(tester.takeException(), isNull);
        Navigator.of(tester.element(find.byType(ExitConfirmationDialog))).pop();
        await tester.pumpAndSettle();
        await dialogFuture;
      },
    );
  }
}
