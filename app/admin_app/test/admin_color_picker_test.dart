import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/shared/widgets/admin_color_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final arabic in [false, true]) {
    testWidgets(
      'palette validates, confirms and cancels in ${arabic ? 'Arabic' : 'English'}',
      (tester) async {
        final previous = AppLocale.instance.language;
        addTearDown(() => AppLocale.instance.debugSet(previous));
        AppLocale.instance.debugSet(
          arabic ? AppLanguage.arabic : AppLanguage.english,
        );
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(arabic ? 340 : 600, 740);
        addTearDown(tester.view.reset);
        String? result;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(arabic ? 'ar' : 'en'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData(
              brightness: arabic ? Brightness.light : Brightness.dark,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    result = await showAdminColorPicker(
                      context: context,
                      initialColor: const Color(0xff087f68),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final hex = find.byKey(const ValueKey('admin-color-hex'));
        final save = find.widgetWithText(
          FilledButton,
          S.visualEditorColorConfirm,
        );
        await tester.tap(find.byTooltip('#EF4444').first);
        await tester.pump();
        expect(tester.widget<TextField>(hex).controller!.text, '#EF4444');
        await tester.enterText(hex, 'xyz');
        await tester.pump();
        expect(tester.widget<FilledButton>(save).onPressed, isNull);
        await tester.enterText(hex, 'aBcd12');
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(result, '#ABCD12');
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('#ABCD12'), findsOneWidget);
        await tester.tap(find.text(S.cancel));
        await tester.pumpAndSettle();
        expect(result, isNull);
      },
    );
  }
}
