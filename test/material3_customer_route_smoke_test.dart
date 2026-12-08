import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:new_coffee/app.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/navigation/app_routes.dart';
import 'package:new_coffee/core/navigation/root_navigator.dart';
import 'package:new_coffee/features/assistant/presentation/views/assistant_page.dart';
import 'package:new_coffee/features/auth/presentation/views/email_otp_page.dart';
import 'package:new_coffee/features/auth/presentation/views/otp_page.dart';
import 'package:new_coffee/features/checkout/presentation/views/checkout_page.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/bundles/presentation/views/bundle_details_page.dart';
import 'package:new_coffee/features/design/data/design_preview_store.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/home/presentation/views/banner_details_page.dart';
import 'package:new_coffee/features/home/presentation/views/see_all_products_page.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/presentation/views/product_details_page.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/presentation/views/leave_review_page.dart';
import 'package:new_coffee/features/orders/presentation/views/order_details_page.dart';
import 'package:new_coffee/features/orders/presentation/views/orders_page.dart';
import 'package:new_coffee/features/orders/presentation/views/track_order_page.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_plan_details_page.dart';
import 'package:new_coffee/features/subscriptions/data/model/customer_subscription.dart';
import 'package:new_coffee/features/product_subscriptions/data/model/product_subscription.dart';
import 'package:new_coffee/core/preview/preview_repositories.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/mock_product_repository.dart';
import 'support/fixture_map_tile_provider.dart';

/// Exercises the real Customer route table with an isolated Modern design
/// document and deterministic preview repositories. No Supabase is started.
void main() {
  late ProductModel product;
  late OrderItemModel order;
  late FixtureMapTileProvider mapTiles;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    Directory('test/goldens/material3_routes').createSync(recursive: true);
    final font = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    final hugeIcons = FontLoader('packages/hugeicons/HgiStrokeRounded')
      ..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      );
    await hugeIcons.load();
    mapTiles = await FixtureMapTileProvider.create();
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
    SharedPreferences.setMockInitialValues({
      'location_permission_prompted_v1': true,
      'cart_v1_guest': jsonEncode([
        {'productId': '1', 'quantity': 2, 'note': 'Oat milk', 'unitPrice': 25},
      ]),
    });
    product = const ProductModel(
      id: '1',
      nameAr: 'قهوة اليوم',
      nameEn: 'House coffee',
      categoryAr: 'قهوة ساخنة',
      categoryEn: 'Hot coffee',
      descriptionAr: 'قهوة محمصة حديثًا مع وصف طويل لاختبار التفاف النص.',
      descriptionEn:
          'Freshly roasted coffee with a long description for wrapping.',
      price: 18.5,
      oldPrice: 21,
      image: '',
      isFeatured: true,
    );
    order = OrderItemModel(
      id: 'fixture-order-line',
      orderId: 'fixture-order',
      orderNumber: 'NC-2048',
      product: product,
      status: OrderStatus.active,
      quantity: 2,
      unitPrice: 18.5,
      lineTotal: 37,
      placedAt: DateTime.utc(2026, 11, 20),
      databaseStatus: 'preparing',
      grandTotal: 40,
    );
    DesignPreviewStore.instance.setDocument(
      PublishedDesign(theme: const PublishedTheme(preset: DesignPreset.modern))
          .toDocument(),
    );
  });

  tearDown(() {
    DesignPreviewStore.instance.setDocument(null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/geolocator_android'),
          null,
        );
  });

  for (final brightness in [mui.ThemeMode.light, mui.ThemeMode.dark]) {
    testWidgets(
      'Modern route smoke ${brightness.name} Arabic and English',
      (tester) => withClock(Clock.fixed(DateTime(2026, 12, 8, 12)), () async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          RepaintBoundary(
            key: const Key('material3-customer-route-capture'),
            child: MyApp(
              currentRoute: '/home',
              onboardingDone: true,
              initialThemeMode: brightness,
              previewMode: true,
              previewSignedIn: false,
              previewCatalogRepository: const MockProductRepository(),
              previewSubscriptionRepository:
                  const PreviewSubscriptionRepository(
                    subscriptions: [
                      CustomerSubscription(
                        id: 'fixture-plan-subscription',
                        planId: 'fixture-plan',
                        planNameAr: 'باقة القهوة الشهرية',
                        planNameEn: 'Monthly coffee plan',
                        status: 'active',
                        cupsEntitled: 12,
                        cupsUsed: 3,
                      ),
                    ],
                  ),
              previewProductSubscriptionReader:
                  const PreviewProductSubscriptionReader(
                    subscriptions: [
                      ProductSubscription(
                        id: 'fixture-product-subscription',
                        status: 'active',
                        frequency: 'weekly',
                        branchId: 'fixture-branch',
                        name: 'Weekly beans',
                      ),
                    ],
                  ),
              previewMapTileProvider: mapTiles,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        unawaited(
          precacheImage(
            const AssetImage('assets/images/product.png'),
            tester.element(
              find.byKey(const Key('material3-customer-route-capture')),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();

        final bundle = BundleModel(
          id: 'fixture-bundle',
          nameAr: 'مجموعة القهوة',
          nameEn: 'Coffee set',
          descriptionAr: 'مجموعة مختارة',
          descriptionEn: 'A curated coffee set',
          productIds: const ['fixture-coffee'],
          price: 29,
          imageUrl: '',
        );
        final plan = SubscriptionPlan(
          id: 'fixture-plan',
          code: 'monthly',
          nameAr: 'الخطة الشهرية',
          nameEn: 'Monthly plan',
          descriptionAr: 'خطة تجريبية',
          descriptionEn: 'Synthetic preview plan',
          price: 99,
          cupsPerCycle: 12,
        );
        final banner = BannerModel(
          id: 'fixture-banner',
          image: '',
          titleAr: 'عرض القهوة',
          titleEn: 'Coffee offer',
          subtitleAr: 'عرض تجريبي',
          subtitleEn: 'Synthetic offer',
          descriptionAr: 'تفاصيل العرض',
          descriptionEn: 'Offer details',
          isPublished: true,
        );

        final argumentRoutes = <String, Object>{
          AssistantPage.routeName: const AssistantPageArgs(
            isReturning: true,
            firstName: 'Alya',
          ),
          ProductDetailsPage.routeName: product,
          BundleDetailsPage.routeName: bundle,
          SubscriptionPlanDetailsPage.routeName: plan,
          OrderDetailsPage.routeName: order,
          BannerDetailsPage.routeName: banner,
          SeeAllProductsPage.routeName: SeeAllProductsArgs(
            title: 'Featured coffee',
            subtitle: 'Long content route fixture',
            products: [product],
          ),
          OtpPage.routeName: const OtpPageArgs.phoneChange('+966500000000'),
          TrackOrderPage.routeName: order,
          LeaveReviewPage.routeName: order,
        };
        final routes = <String>{
          ...AppRoutes.routes.keys,
          ...argumentRoutes.keys,
        };
        expect(AppRoutes.routes, hasLength(41));
        expect(argumentRoutes, hasLength(10));
        expect(routes, hasLength(51));
        final errors = <String>[];
        for (final route in routes) {
          for (final language in [AppLanguage.arabic, AppLanguage.english]) {
            AppLocale.instance.debugSet(language);
            rootNavigatorKey.currentState!.pushNamedAndRemoveUntil(
              route,
              (_) => false,
              arguments: route == EmailOtpPage.routeName
                  ? const EmailOtpPageArgs(email: 'fixture@example.invalid')
                  : argumentRoutes[route],
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));
            final captureName = switch (route) {
              MainPage.routeName => 'home',
              ProductDetailsPage.routeName => 'product_details',
              CheckoutPage.routeName => 'checkout',
              OrdersPage.routeName => 'orders',
              _ => null,
            };
            if (captureName != null) {
              await expectLater(
                find.byKey(const Key('material3-customer-route-capture')),
                matchesGoldenFile(
                  'goldens/material3_routes/${captureName}_${brightness.name}_${language.code}.png',
                ),
              );
            }
            Object? error;
            while ((error = tester.takeException()) != null) {
              errors.add(
                '${brightness.name}/${language.code}/$route: '
                '${error.runtimeType}: ${error.toString().split('\n').first}',
              );
            }
          }
        }

        expect(errors, isEmpty, reason: errors.join('\n'));
      }),
    );
  }
}
