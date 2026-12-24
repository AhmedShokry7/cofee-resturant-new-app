import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/home/data/model/home_catalogue_snapshot.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_popular_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_document_sections.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_card.dart';
import 'package:new_coffee/shared/widgets/loading/app_skeletonizer.dart';

import 'support/mock_product_repository.dart';

class _HomeFixture extends HomeCubit {
  _HomeFixture() : super(repository: const MockProductRepository()) {
    emit(
      const HomeState(
        hasLoadedOnce: true,
        isLoading: false,
        cachedPresentationProducts: [
          HomeProductPresentation(
            id: 'cached-only',
            nameEn: 'Cached product',
            nameAr: 'منتج محفوظ',
            image: '',
          ),
        ],
      ),
    );
  }

  @override
  Future<void> load({bool forceRefresh = false}) async {}
}

void main() {
  for (final fixture in [
    (width: 390.0, dark: false, arabic: false, scale: 1.0),
    (width: 840.0, dark: true, arabic: true, scale: 1.0),
    (width: 390.0, dark: false, arabic: true, scale: 1.4),
    (width: 840.0, dark: false, arabic: false, scale: 1.0),
  ]) {
    final name =
        '${fixture.width.toInt()}-${fixture.dark ? 'dark' : 'light'}-'
        '${fixture.arabic ? 'ar' : 'en'}-${fixture.scale}';
    testWidgets(
      'cached metadata waits for a complete product snapshot: $name',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final previousLanguage = AppLocale.instance.language;
        AppLocale.instance.debugSet(
          fixture.arabic ? AppLanguage.arabic : AppLanguage.english,
        );
        addTearDown(() => AppLocale.instance.debugSet(previousLanguage));
        tester.view.physicalSize = Size(fixture.width, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final home = _HomeFixture();
        addTearDown(home.close);
        final semantics = tester.ensureSemantics();
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: fixture.dark ? ThemeClass.dark() : ThemeClass.light(),
            home: MediaQuery(
              data: MediaQueryData(
                disableAnimations: true,
                textScaler: TextScaler.linear(fixture.scale),
              ),
              child: Directionality(
                textDirection: fixture.arabic
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: BlocProvider<HomeCubit>.value(
                  value: home,
                  child: RepaintBoundary(
                    key: boundaryKey,
                    child: Scaffold(
                      body: SingleChildScrollView(
                        child: Column(
                          children: [
                            const HomePopularSection(),
                            buildHomeDocumentSection(
                              PublishedSection(
                                id: 'featured-grid',
                                type: DesignWidgetTypes.productGrid,
                                dataSource: DesignDataSources.featured,
                                properties: const {'maxItems': 2, 'columns': 2},
                              ),
                            )!,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text(S.pricePending), findsNothing);
        expect(find.text('Cached product'), findsNothing);
        expect(find.text('منتج محفوظ'), findsNothing);
        expect(find.byType(ProductCard), findsWidgets);
        for (final element in find.byType(ProductCard).evaluate()) {
          expect(AppSkeletonizer.isActive(element), isTrue);
          expect((element.widget as ProductCard).isPlaceholder, isTrue);
        }
        expect(tester.takeException(), isNull);
        final boundary =
            boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final picture = await boundary.toImage(pixelRatio: 1);
          final bytes = await picture.toByteData(
            format: ui.ImageByteFormat.png,
          );
          final file = File('.tmp/checkout-latency23-visual/home-$name.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          picture.dispose();
        });
        await tester.pumpWidget(const SizedBox.shrink());
        semantics.dispose();
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );
  }
}
