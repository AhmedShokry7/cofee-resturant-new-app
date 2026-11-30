import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/theme/app_theme.dart';
import 'package:admin_app/features/appearance/presentation/pages/appearance_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('unknown or missing saved font falls back to IBM Plex', () {
    expect(AdminFontFamily.fromName(null), AdminFontFamily.plex);
    expect(AdminFontFamily.fromName('comicSans'), AdminFontFamily.plex);
    expect(AdminFontFamily.fromName('poppins'), AdminFontFamily.poppins);
  });

  testWidgets('choosing a font and mode applies and persists them', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 900,
            height: 1400,
            child: const AppearancePage(),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('font-cairo')));
    await tester.pump();
    expect(AppTheme.instance.font, AdminFontFamily.cairo);

    await tester.tap(find.byKey(const ValueKey('mode-dark')));
    await tester.pump();
    expect(AppTheme.instance.mode, AppThemeMode.dark);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('admin_font_family'), 'cairo');
    expect(preferences.getString('admin_theme_mode'), isNotNull);

    await AppTheme.instance.setFont(AdminFontFamily.plex);
    await AppTheme.instance.setMode(AppThemeMode.system);
  });
}
