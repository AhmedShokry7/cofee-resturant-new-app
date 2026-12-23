import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:new_coffee/app.dart';
import 'package:new_coffee/core/constant/app_images.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/navigation/app_routes.dart';
import 'package:new_coffee/core/navigation/root_navigator.dart';
import 'package:new_coffee/features/assistant/presentation/views/assistant_page.dart';
import 'package:new_coffee/features/addresses/presentation/views/address_form_page.dart';
import 'package:new_coffee/features/addresses/data/model/address_model.dart';
import 'package:new_coffee/features/addresses/presentation/views/address_form_route_args.dart';
import 'package:new_coffee/features/checkout/presentation/views/add_address_page.dart';
import 'package:new_coffee/features/auth/presentation/views/otp_page.dart';
import 'package:new_coffee/features/auth/presentation/views/email_otp_page.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/bundles/presentation/views/bundle_details_page.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/home/presentation/views/banner_details_page.dart';
import 'package:new_coffee/features/home/presentation/views/see_all_products_page.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/presentation/views/product_details_page.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/presentation/views/leave_review_page.dart';
import 'package:new_coffee/features/orders/presentation/views/order_details_page.dart';
import 'package:new_coffee/features/orders/presentation/views/track_order_page.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_plan_details_page.dart';
import 'package:new_coffee/features/splash/presentation/views/splash_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/no_network_tile_provider.dart';

/// Isolated route rendering against the actual customer app and its existing
/// preview repositories. It never calls bootstrap/Supabase or performs actions.
void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    // Flutter's widget-test default font is Ahem. Load the exact bundled brand
    // font so bilingual screenshots reflect the app rather than test glyphs.
    final font = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await font.load();
    final iconFont = FontLoader('packages/hugeicons/HgiStrokeRounded')
      ..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      );
    await iconFont.load();
    final materialIcons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialIcons.load();
  });

  testWidgets('captures static customer routes in Arabic and English', (
    tester,
  ) async {
    // The card preview subscribes to the physical accelerometer when motion
    // is enabled. Widget tests have no native sensor plugin; reduced motion
    // gives the intended static visual state and avoids platform-channel noise.
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    const viewports = <({String id, Size size})>[
      (id: 'phone', size: Size(390, 844)),
      (id: 'wide', size: Size(1280, 800)),
    ];
    const captureKey = Key('customer-screen-audit-capture');
    tester.view.physicalSize = viewports.first.size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    AppLocale.instance.debugSet(AppLanguage.arabic);

    await tester.pumpWidget(
      const RepaintBoundary(
        key: captureKey,
        child: MyApp(
          currentRoute: '/home',
          onboardingDone: true,
          initialThemeMode: mui.ThemeMode.light,
          previewMode: true,
        ),
      ),
    );

    final routeEvidence = <Map<String, Object?>>[];
    final argumentRoutes = _argumentRouteCases();
    const routesCapturedWithFixtures = {
      AddressFormPage.routeName,
      AddAddressPage.routeName,
    };
    final routes = <({String route, Object? arguments})>[
      (route: SplashView.routeName, arguments: null),
      for (final route in AppRoutes.routes.keys)
        if (!routesCapturedWithFixtures.contains(route))
          (
            route: route,
            arguments: route == EmailOtpPage.routeName
                ? const EmailOtpPageArgs(email: 'audit@example.invalid')
                : null,
          ),
      ...argumentRoutes,
    ];
    for (final routeCase in routes) {
      final route = routeCase.route;
      final row = <String, Object?>{'route': route};
      if (routeCase.arguments != null) {
        row['argumentFixture'] = routeCase.arguments.runtimeType.toString();
      }
      final screenshots = <String>[];
      final errors = <String>[];
      for (final viewport in viewports) {
        tester.view.physicalSize = viewport.size;
        await tester.pump();
        for (final language in [AppLanguage.arabic, AppLanguage.english]) {
          final localeErrors = <String>[];
          AppLocale.instance.debugSet(language);
          rootNavigatorKey.currentState!.pushNamedAndRemoveUntil(
            route,
            (_) => false,
            arguments: routeCase.arguments,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          Object? error;
          while ((error = tester.takeException()) != null) {
            localeErrors.add('${language.code}/${viewport.id}: $error');
          }
          errors.addAll(localeErrors);
          if (localeErrors.isEmpty) {
            final slug = route
                .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '-')
                .replaceAll(RegExp(r'^-+|-+$'), '')
                .toLowerCase();
            final wideSuffix = viewport.id == 'wide' ? '-wide' : '';
            final capture =
                'test/screenshots/customer-routes/$slug-${language.code}$wideSuffix.png';
            // Golden comparison failures can surface through the test binding
            // as framework exceptions on the next pump. Drain them here so a
            // mismatch is attributed to the locale whose image was compared,
            // rather than the following locale. Keep capture evidence even
            // when the baseline differs; this harness is an audit, not a
            // command to silently bless new goldens.
            try {
              await expectLater(
                find.byKey(captureKey),
                matchesGoldenFile(capture.replaceFirst('test/', '')),
              );
            } on Object catch (error) {
              final message = error.toString();
              if (message.contains('Pixel test failed') ||
                  message.contains('Golden') ||
                  message.contains('non-existent file')) {
                errors.add('${language.code}/${viewport.id} golden: $message');
              } else {
                rethrow;
              }
            }
            while ((error = tester.takeException()) != null) {
              errors.add('${language.code}/${viewport.id} golden: $error');
            }
            screenshots.add(capture);
          }
        }
      }
      row['screenshots'] = screenshots;
      row['errors'] = errors.map(_stableRenderError).toList(growable: false);
      final hasGoldenMismatch = errors.any(
        (error) => error.contains('golden:'),
      );
      row['status'] = screenshots.length == 4
          ? hasGoldenMismatch
                ? 'captured Arabic and English at phone and wide viewports; one or more baselines differ'
                : 'captured Arabic and English at phone and wide viewports'
          : screenshots.isEmpty
          ? 'render exception'
          : 'partial locale capture';
      routeEvidence.add(row);
    }
    File('docs/design-system/route-capture-manifest.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert({
          'fixture': 'MyApp(previewMode: true), Supabase not initialized, empty/offline preview repositories',
          'viewports': [
            for (final viewport in viewports) {'id': viewport.id, 'width': viewport.size.width, 'height': viewport.size.height},
          ],
          'locales': ['ar', 'en'],
          'argument_routes_captured': [
            {'route': EmailOtpPage.routeName, 'fixture': 'EmailOtpPageArgs'},
            for (final route in argumentRoutes) {'route': route.route, 'fixture': route.arguments.runtimeType.toString()},
          ],
          'argument_routes_not_captured': const [],
          'skipped_screens': const [],
          'routes': routeEvidence,
        })}\n',
      );
    tester.view.reset();
  });
}

String _stableRenderError(String error) => error.replaceAllMapped(
  RegExp(r'(Render[A-Za-z0-9_]+#)[0-9a-fA-F]+'),
  (match) => '${match.group(1)}<id>',
);

List<({String route, Object arguments})> _argumentRouteCases() {
  const product = ProductModel(
    id: 'audit-product',
    name: 'Audit Coffee',
    nameAr: 'قهوة اختبار',
    nameEn: 'Audit Coffee',
    category: 'Coffee',
    description: 'Local visual audit product.',
    price: 18,
    image: AppImages.product,
  );
  const bundle = BundleModel(
    id: 'audit-bundle',
    title: 'Audit bundle',
    subtitle: 'Local visual audit bundle.',
    productIds: ['audit-product'],
    price: 18,
    nameAr: 'باقة اختبار',
    nameEn: 'Audit bundle',
    descriptionAr: 'باقة محلية لمراجعة الشاشة.',
    descriptionEn: 'Local visual audit bundle.',
    components: [BundleComponent(productId: 'audit-product', quantity: 1)],
  );
  const plan = SubscriptionPlan(
    id: 'audit-plan',
    code: 'AUDIT',
    nameAr: 'خطة اختبار',
    nameEn: 'Audit plan',
    descriptionAr: 'خطة محلية لمراجعة الشاشة.',
    descriptionEn: 'Local visual audit plan.',
    price: 25,
    cupsPerCycle: 3,
  );
  const activeOrder = OrderItemModel(
    id: 'audit-order-line',
    orderId: 'audit-order',
    orderNumber: 'ORD-AUDIT-001',
    product: product,
    status: OrderStatus.active,
    quantity: 1,
    unitPrice: 18,
    lineTotal: 18,
    fulfillmentType: 'pickup',
    databaseStatus: 'preparing',
    grandTotal: 18,
  );
  const completedOrder = OrderItemModel(
    id: 'audit-completed-line',
    orderId: 'audit-completed-order',
    orderNumber: 'ORD-AUDIT-002',
    product: product,
    status: OrderStatus.completed,
    quantity: 1,
    unitPrice: 18,
    lineTotal: 18,
    fulfillmentType: 'pickup',
    databaseStatus: 'completed',
    grandTotal: 18,
  );
  const banner = BannerModel(
    id: 'audit-banner',
    image: AppImages.product,
    titleAr: 'عرض اختبار',
    titleEn: 'Audit offer',
    subtitleAr: 'شريط محلي لاختبار الوجهة.',
    subtitleEn: 'Local banner route fixture.',
    descriptionAr: 'هذه بيانات محلية لمراجعة شاشة تفاصيل العرض.',
    descriptionEn: 'Local fixture for the banner details screen.',
    ctaLabelAr: 'عرض المنتجات',
    ctaLabelEn: 'View products',
    target: BannerTarget.none,
    isPublished: true,
  );
  const address = AddressModel(
    id: 'audit-address',
    label: 'Home',
    details: 'Riyadh',
    latitude: 24.7136,
    longitude: 46.6753,
  );

  return [
    (
      route: AddressFormPage.routeName,
      arguments: AddressFormRouteArgs(
        address: address,
        tileProvider: NoNetworkTileProvider(),
      ),
    ),
    (
      route: AddAddressPage.routeName,
      arguments: AddressFormRouteArgs(
        address: address,
        tileProvider: NoNetworkTileProvider(),
      ),
    ),
    (
      route: AssistantPage.routeName,
      arguments: const AssistantPageArgs(isReturning: true, firstName: 'Ahmed'),
    ),
    (route: ProductDetailsPage.routeName, arguments: product),
    (route: BundleDetailsPage.routeName, arguments: bundle),
    (route: SubscriptionPlanDetailsPage.routeName, arguments: plan),
    (route: OrderDetailsPage.routeName, arguments: activeOrder),
    (route: BannerDetailsPage.routeName, arguments: banner),
    (
      route: SeeAllProductsPage.routeName,
      arguments: const SeeAllProductsArgs(
        title: 'Audit products',
        subtitle: 'Fixture based route capture.',
        products: [product],
      ),
    ),
    (route: OtpPage.routeName, arguments: '+966500000000'),
    (route: TrackOrderPage.routeName, arguments: activeOrder),
    (route: LeaveReviewPage.routeName, arguments: completedOrder),
  ];
}
