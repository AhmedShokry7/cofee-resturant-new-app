import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as mui;
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart' as fl;
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_card.dart';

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
    final materialIcons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialIcons.load();
  });

  tearDown(() => AppLocale.instance.debugSet(AppLanguage.arabic));

  testWidgets('photo-led product cards fit mobile in English and Arabic', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);

    const products = [
      ProductModel(
        id: 'latte-1',
        nameEn: 'Iced Spanish Latte',
        nameAr: 'لاتيه إسباني مثلج',
        categoryEn: 'Cold coffee',
        categoryAr: 'قهوة باردة',
        descriptionEn: 'Espresso with creamy milk',
        descriptionAr: 'إسبريسو مع حليب كريمي',
        price: 18,
        oldPrice: 21,
        appliedDiscountPercentage: 14,
        image: 'assets/images/product.png',
        averageRating: 4.8,
        reviewCount: 128,
      ),
      ProductModel(
        id: 'latte-2',
        nameEn: 'Salted Caramel Latte',
        nameAr: 'لاتيه كراميل مملح',
        categoryEn: 'Signature drinks',
        categoryAr: 'مشروبات مميزة',
        descriptionEn: 'Double espresso, house caramel',
        descriptionAr: 'إسبريسو مزدوج وكراميل محضر لدينا',
        price: 22,
        image: 'assets/images/product.png',
        averageRating: 4.9,
        reviewCount: 86,
      ),
    ];

    const captureKey = Key('photo-led-product-cards');
    for (final language in [AppLanguage.english, AppLanguage.arabic]) {
      AppLocale.instance.debugSet(language);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeClass.light(),
          locale: Locale(language.code),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            fl.GlobalWidgetsLocalizations.delegate,
            mui.GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: RepaintBoundary(
              key: captureKey,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < products.length; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(
                        child: ProductCard(
                          product: products[i],
                          showFavorite: false,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/images/product.png'),
          tester.element(find.byKey(captureKey)),
        ),
      );
      await tester.pumpAndSettle();
      // The locale warning comes from the dependency's Cupertino delegate,
      // which does not advertise Arabic despite rendering the UI correctly.
      tester.takeException();
      await expectLater(
        find.byKey(captureKey),
        matchesGoldenFile('screenshots/product-cards-${language.code}.png'),
      );
    }
  });
}
