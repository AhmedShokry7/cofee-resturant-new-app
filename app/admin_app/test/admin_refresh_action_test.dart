import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/admin_density_theme.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  Future<void> pumpButton(
    WidgetTester tester, {
    required bool busy,
    required VoidCallback onRefresh,
    AppDensity density = AppDensity.standard,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(density: density),
        home: Scaffold(
          body: Center(
            child: AdminRefreshAction(busy: busy, onRefresh: onRefresh),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// الدوّارة لا تتوقف فلا يصلح `pumpAndSettle` معها؛ نضخّ إطارين بعينهما.
  Future<void> pumpBusyButton(
    WidgetTester tester,
    VoidCallback onRefresh,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AdminRefreshAction(busy: true, onRefresh: onRefresh),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('idle button carries the refresh icon and fires on tap', (
    tester,
  ) async {
    var refreshed = false;
    await pumpButton(tester, busy: false, onRefresh: () => refreshed = true);

    expect(find.byIcon(AppIcons.refresh), findsOneWidget);
    expect(find.byTooltip('Refresh'), findsOneWidget);
    await tester.tap(find.byType(AdminRefreshAction));
    expect(refreshed, isTrue);
  });

  testWidgets('busy button swaps the icon for a spinner and refuses taps', (
    tester,
  ) async {
    var refreshed = false;
    await pumpBusyButton(tester, () => refreshed = true);

    expect(find.byIcon(AppIcons.refresh), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(AdminRefreshAction), warnIfMissed: false);
    expect(refreshed, isFalse);
  });

  testWidgets('refresh extent follows density and keeps touch target floor', (
    tester,
  ) async {
    for (final density in AppDensity.values) {
      await pumpButton(tester, busy: false, onRefresh: () {}, density: density);
      final size = tester.getSize(find.byType(IconButton));
      final expected = AdminDensityTheme(density: density)
          .iconButtonExtentFor(defaultTargetPlatform);
      expect(size.width, expected);
      expect(size.height, expected);
    }
  });
}
