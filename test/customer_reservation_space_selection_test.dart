import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/customer_reservations/presentation/views/reservation_space_selection_page.dart';

List<Map<String, dynamic>> _spaces() => List.generate(
  11,
  (index) => {
    'id': 'space-$index',
    'name': 'Space $index',
    'capacity': 4,
    'image_url': '',
  },
);

void main() {
  setUpAll(() async {
    final brandFont = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await brandFont.load();
    final icons = FontLoader('packages/hugeicons/HgiStrokeRounded')
      ..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      );
    await icons.load();
    final materialIcons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialIcons.load();
  });

  testWidgets('English room selection labels and pagination work', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: ReservationSpaceSelectionPage(spaces: _spaces()),
      ),
    );

    expect(find.text('Choose a room or table'), findsOneWidget);
    expect(find.text('Choose the best space for your booking'), findsOneWidget);
    expect(find.text('11 places'), findsOneWidget);
    expect(find.text('Capacity: 4 people'), findsWidgets);
    expect(find.text('1 / 2'), findsOneWidget);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('screenshots/reservation-spaces-en.png'),
    );
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('Space 10'), findsOneWidget);
    expect(find.text('Previous'), findsOneWidget);
  });

  testWidgets('Arabic room selection uses RTL localized labels', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ReservationSpaceSelectionPage(spaces: _spaces()),
        ),
      ),
    );

    expect(find.text('اختيار غرفة أو طاولة'), findsOneWidget);
    expect(find.text('اختر المكان الأنسب لحجزك'), findsOneWidget);
    expect(find.text('11 مكانًا'), findsOneWidget);
    expect(find.text('سعة 4 أشخاص'), findsWidgets);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('التالي'), findsOneWidget);
    expect(find.byIcon(AppIcons.forward), findsOneWidget);
    expect(find.byIcon(AppIcons.back), findsOneWidget);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('screenshots/reservation-spaces-ar.png'),
    );
  });
}
