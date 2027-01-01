import 'package:admin_app/core/locale/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/email_design/presentation/email_design_page.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('email design hides controls when permission is absent', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: EmailDesignPage(canManage: false)),
      ),
    );
    await tester.pump();

    expect(
      find.text('You do not have permission to manage email design.'),
      findsOneWidget,
    );
    expect(find.text('Save OTP email design'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  Future<void> pumpPage(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: EmailDesignPage(canManage: true))),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('all six email colors use the shared picker', (tester) async {
    await pumpPage(tester, const Size(1440, 960));
    final triggers = find.byTooltip(S.visualEditorPickColor);
    expect(triggers, findsNWidgets(6));
    await tester.ensureVisible(triggers.first);
    await tester.pumpAndSettle();
    await tester.tap(triggers.first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('admin-color-hex')),
      '#AC12EF',
    );
    await tester.pump();
    await tester.tap(find.text(S.visualEditorColorConfirm));
    await tester.pumpAndSettle();
    expect(find.text('#AC12EF'), findsWidgets);
  });

  testWidgets('clearly presents the editor as an OTP email design', (
    tester,
  ) async {
    await pumpPage(tester, const Size(1440, 1000));

    expect(find.text('OTP EMAIL SETTINGS'), findsOneWidget);
    expect(find.text('Verification code email design'), findsOneWidget);
    expect(find.text('Verification code email content'), findsOneWidget);
    expect(find.text('Email preview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Arabic UI identifies the page as an OTP message editor', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    await pumpPage(tester, const Size(390, 844));

    expect(find.text('إعدادات رسائل OTP'), findsOneWidget);
    expect(find.text('تصميم رسائل رمز التحقق'), findsOneWidget);
    expect(find.text('محتوى رسالة رمز التحقق'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OTP editor remains usable on a narrow mobile viewport', (
    tester,
  ) async {
    await pumpPage(tester, const Size(390, 844));

    expect(find.text('OTP EMAIL SETTINGS'), findsOneWidget);
    expect(find.text('Verification code email content'), findsOneWidget);
    expect(find.text('Save OTP email design'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
