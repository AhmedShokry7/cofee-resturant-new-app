import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghem_sohob_design_catalog/v3_studio.dart';
import 'package:ghem_sohob_design_catalog/v3_tokens.dart';
import 'package:ghem_sohob_design_catalog/v3_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadV3AppFonts);

  test('published snapshot preserves the observed customer colors', () async {
    final snapshot = jsonDecode(
      await rootBundle.loadString(
        'assets/review/published_theme_snapshot.json',
      ),
    ) as Map<String, dynamic>;
    final colors = (snapshot['theme'] as Map)['colors'] as Map;
    expect(colors['primary'], '#007C63');
    expect(colors['secondary'], '#007B40');
    expect(snapshot['readOnly'], isTrue);
  });

  test('candidate semantic color pairs pass their thresholds', () {
    for (final appearance in CatalogAppearance.values) {
      final pairs = contrastPairs(
        CatalogTokens.forView(CatalogSide.proposed, appearance),
      );
      expect(
        pairs.where((p) => !p.passes),
        isEmpty,
        reason: '${appearance.name} candidate contrast matrix',
      );
    }
  });

  test(
    'published runtime issues remain visible to the future publish gate',
    () {
      final light = contrastPairs(
        CatalogTokens.forView(CatalogSide.current, CatalogAppearance.light),
      );
      final dark = contrastPairs(
        CatalogTokens.forView(CatalogSide.current, CatalogAppearance.dark),
      );
      expect(
        light.any((p) => !p.passes),
        isTrue,
        reason:
            'Do not hide the published green-to-blue button gradient issue.',
      );
      expect(
        dark.any((p) => !p.passes),
        isTrue,
        reason: 'Do not hide the current dark control-boundary contrast issue.',
      );
    },
  );

  test('responsive formula preserves 2-column 360px phone grid', () {
    expect(v3ProductColumnsForWidth(320), 1);
    expect(v3ProductColumnsForWidth(360), 2);
    expect(v3ProductColumnsForWidth(390), 2);
    expect(v3ProductColumnsForWidth(430), 2);
    expect(v3ProductColumnsForWidth(768), 4);
    expect(v3ProductColumnsForWidth(1024), 4);
    expect(v3ProductTileWidthForWidth(360), greaterThanOrEqualTo(150));
  });

  testWidgets('OTP cells are decorative under one non-overlapping field', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    await tester.pumpWidget(
      const MaterialApp(
        home: V3ComponentGallery(
          family: 'Inputs, search and OTP',
          side: CatalogSide.current,
          arabic: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('v3-otp-single-field'));
    expect(field, findsOneWidget);
    expect(tester.getSize(field).height, 56);
    expect(tester.getSize(field).width, greaterThan(300));
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('selected configuration export opens readable JSON', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(
      const MaterialApp(home: V3Studio(initialTab: V3StudioTab.tokens)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export JSON'));
    await tester.pumpAndSettle();
    expect(find.text('Selected configuration · JSON'), findsOneWidget);
    expect(find.text('Copy JSON'), findsOneWidget);
    expect(find.textContaining('publishedSnapshot'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });

  for (final route in v3Routes) {
    final slug = route.toLowerCase().replaceAll(' ', '_');
    for (final side in CatalogSide.values) {
      testWidgets('golden $route · ${side.name} · Arabic RTL', (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: V3RoutePreview(
              route: route,
              side: side,
              appearance: CatalogAppearance.light,
              arabic: true,
              scale: 1,
            ),
          ),
        );
        await tester.runAsync(() async {
          final context = tester.element(find.byType(V3RoutePreview));
          await precacheImage(
            const AssetImage('packages/new_coffee/assets/images/product.png'),
            context,
          );
          await precacheImage(
            const AssetImage('packages/new_coffee/assets/images/banar.png'),
            context,
          );
          await precacheImage(
            const AssetImage('packages/new_coffee/assets/images/logo.png'),
            context,
          );
        });
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(V3RoutePreview),
          matchesGoldenFile('goldens/v3_routes/${slug}_${side.name}.png'),
        );
        expect(tester.takeException(), isNull);
        await tester.binding.setSurfaceSize(null);
      });
    }
  }

  testWidgets('customer journeys adapt at phone and tablet widths', (
    tester,
  ) async {
    const profiles =
        <({double width, CatalogAppearance mode, bool arabic, double scale})>[
          (width: 320, mode: CatalogAppearance.light, arabic: true, scale: 1),
          (width: 360, mode: CatalogAppearance.light, arabic: false, scale: 1),
          (width: 390, mode: CatalogAppearance.dark, arabic: true, scale: 1.3),
          (width: 430, mode: CatalogAppearance.dark, arabic: false, scale: 2),
          (width: 768, mode: CatalogAppearance.light, arabic: true, scale: 1.5),
          (width: 1024, mode: CatalogAppearance.dark, arabic: false, scale: 2),
        ];
    for (final profile in profiles) {
      await tester.binding.setSurfaceSize(Size(profile.width, 844));
      for (final route in v3Routes) {
        for (final side in CatalogSide.values) {
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              home: V3RoutePreview(
                route: route,
                side: side,
                appearance: profile.mode,
                arabic: profile.arabic,
                scale: profile.scale,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason:
                '$route · ${side.name} · ${profile.width}px · ${profile.mode.name} · ${profile.scale}× · ${profile.arabic ? 'RTL' : 'LTR'}',
          );
        }
      }
    }
    await tester.binding.setSurfaceSize(null);
  });
}
