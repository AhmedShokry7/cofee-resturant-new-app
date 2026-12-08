import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:new_coffee/app.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/navigation/root_navigator.dart';
import 'package:new_coffee/features/checkout/presentation/views/checkout_page.dart';
import 'package:new_coffee/features/design/data/design_preview_store.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/presentation/views/product_details_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/mock_product_repository.dart';

/// Exercises the Customer shell and purchase path at every requested width.
/// Data stays synthetic and the preview catalog/cart never touch Supabase.
void main() {
  final product = const ProductModel(
    id: '1',
    nameAr: 'قهوة اليوم',
    nameEn: 'House coffee',
    categoryAr: 'قهوة ساخنة',
    categoryEn: 'Hot coffee',
    descriptionAr: 'قهوة محمصة حديثًا مع وصف طويل لاختبار التفاف النص.',
    descriptionEn:
        'Freshly roasted coffee with a longer description for wrapping.',
    price: 18.5,
    image: '',
  );
  const List<double> widths = [320, 360, 390, 430, 600, 768, 1024];

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final fonts = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await fonts.load();
    final materialIcons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialIcons.load();
    final hugeIcons = FontLoader('packages/hugeicons/HgiStrokeRounded')
      ..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      );
    await hugeIcons.load();
  });

  tearDown(() => DesignPreviewStore.instance.setDocument(null));

  for (final themeMode in [mui.ThemeMode.light, mui.ThemeMode.dark]) {
    testWidgets('Modern responsive routes ${themeMode.name}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(widths.first, 844);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'cart_v1_guest': jsonEncode([
          {'productId': '1', 'quantity': 2, 'note': 'Oat milk'},
        ]),
      });
      DesignPreviewStore.instance.setDocument(
        PublishedDesign(
          theme: const PublishedTheme(preset: DesignPreset.modern),
        ).toDocument(),
      );

      await tester.pumpWidget(
        MyApp(
          currentRoute: '/home',
          onboardingDone: true,
          initialThemeMode: themeMode,
          previewMode: true,
          previewCatalogRepository: const MockProductRepository(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      final errors = <String>[];
      for (final width in widths) {
        tester.view.physicalSize = Size(width, 844);
        for (final language in [AppLanguage.arabic, AppLanguage.english]) {
          AppLocale.instance.debugSet(language);
          for (final route in [
            MainPage.routeName,
            ProductDetailsPage.routeName,
            CheckoutPage.routeName,
          ]) {
            rootNavigatorKey.currentState!.pushNamedAndRemoveUntil(
              route,
              (_) => false,
              arguments: route == ProductDetailsPage.routeName ? product : null,
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 100));
            Object? error;
            while ((error = tester.takeException()) != null) {
              errors.add(
                '${themeMode.name}/${language.code}/${width.toInt()}px/$route: $error',
              );
            }
          }
        }
      }
      expect(errors, isEmpty, reason: errors.join('\n'));
    });
  }

  testWidgets('Modern core routes reflow at 2x text in Arabic and English', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 844);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({
      'cart_v1_guest': jsonEncode([
        {'productId': '1', 'quantity': 2, 'note': 'Oat milk'},
      ]),
    });
    DesignPreviewStore.instance.setDocument(
      PublishedDesign(theme: const PublishedTheme(preset: DesignPreset.modern))
          .toDocument(),
    );

    for (final themeMode in [mui.ThemeMode.light, mui.ThemeMode.dark]) {
      await tester.pumpWidget(
        MyApp(
          currentRoute: '/home',
          onboardingDone: true,
          initialThemeMode: themeMode,
          previewMode: true,
          previewCatalogRepository: const MockProductRepository(),
        ),
      );
      for (final language in [AppLanguage.arabic, AppLanguage.english]) {
        AppLocale.instance.debugSet(language);
        for (final route in [
          MainPage.routeName,
          ProductDetailsPage.routeName,
          CheckoutPage.routeName,
        ]) {
          rootNavigatorKey.currentState!.pushNamedAndRemoveUntil(
            route,
            (_) => false,
            arguments: route == ProductDetailsPage.routeName ? product : null,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          expect(
            tester.takeException(),
            isNull,
            reason: '${themeMode.name}/${language.code}/2x/$route at 320dp',
          );
        }
      }
    }
  });
}
