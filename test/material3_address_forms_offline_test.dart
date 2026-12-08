import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart' as mui;
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/preview/preview_repositories.dart';
import 'package:new_coffee/core/preview/preview_session_scope.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/addresses/presentation/views/address_form_page.dart';
import 'package:new_coffee/features/checkout/presentation/views/add_address_page.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/location/data/repositories/place_search_repository.dart';

import 'support/fixture_map_tile_provider.dart';

void main() {
  late FixtureMapTileProvider mapTiles;
  setUpAll(() async {
    mapTiles = await FixtureMapTileProvider.create();
    final font = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/geolocator_android'),
          (call) async => switch (call.method) {
            'isLocationServiceEnabled' => false,
            'checkPermission' || 'requestPermission' => 0,
            'getLastKnownPosition' => null,
            _ => null,
          },
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/geolocator_android'),
          null,
        );
  });

  Future<void> pumpAddress(
    WidgetTester tester, {
    required String key,
    required Widget page,
    required mui.ThemeMode brightness,
    required AppLanguage language,
  }) async {
    AppLocale.instance.debugSet(language);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      PreviewSessionScope(
        isSignedIn: true,
        child: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<PlaceSearchRepository>.value(
              value: const PreviewPlaceSearchRepository(),
            ),
            RepositoryProvider<TileProvider>.value(value: mapTiles),
          ],
          child: mui.MaterialApp(
            theme: ThemeClass.light(preset: DesignPreset.modern),
            darkTheme: ThemeClass.dark(preset: DesignPreset.modern),
            themeMode: brightness,
            locale: Locale(language.code),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              mui.GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: RepaintBoundary(key: ValueKey(key), child: page),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    // Let the synthetic tile provider complete its in-memory image decode.
    await tester.pump(const Duration(milliseconds: 150));
  }

  for (final pageCase in [
    (name: 'address-book', page: const AddressFormPage()),
    (name: 'checkout', page: const AddAddressPage()),
  ]) {
    for (final brightness in [mui.ThemeMode.light, mui.ThemeMode.dark]) {
      for (final language in [AppLanguage.arabic, AppLanguage.english]) {
        testWidgets(
          '${pageCase.name} map stays offline ${brightness.name}/${language.code}',
          (tester) async {
            addTearDown(tester.view.reset);
            await pumpAddress(
              tester,
              key: '${pageCase.name}-${brightness.name}-${language.code}',
              page: pageCase.page,
              brightness: brightness,
              language: language,
            );
            // Location requests are answered by the local method-channel mock;
            // tiles come from an in-memory provider and place search is empty.
            expect(find.byType(FlutterMap), findsOneWidget);
            expect(tester.takeException(), isNull);
            await expectLater(
              find.byKey(
                ValueKey(
                  '${pageCase.name}-${brightness.name}-${language.code}',
                ),
              ),
              matchesGoldenFile(
                'goldens/material3_routes/address_${pageCase.name}_${brightness.name}_${language.code}.png',
              ),
            );
          },
        );
      }
    }
  }
}
