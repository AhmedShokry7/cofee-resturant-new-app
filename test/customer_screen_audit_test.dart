import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:new_coffee/app.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/navigation/app_routes.dart';
import 'package:new_coffee/core/navigation/root_navigator.dart';
import 'package:new_coffee/features/addresses/presentation/views/address_form_page.dart';
import 'package:new_coffee/features/checkout/presentation/views/add_address_page.dart';
import 'package:new_coffee/features/auth/presentation/views/email_otp_page.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/my_subscriptions_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    const externalMapRoutes = {
      AddressFormPage.routeName,
      AddAddressPage.routeName,
    };
    const backendBoundRoute = MySubscriptionsPage.routeName;
    final routes = AppRoutes.routes.keys
        .where(
          (route) =>
              !externalMapRoutes.contains(route) && route != backendBoundRoute,
        )
        .toList(growable: false);
    for (final route in routes) {
      final row = <String, Object?>{'route': route};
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
            arguments: route == EmailOtpPage.routeName
                ? const EmailOtpPageArgs(email: 'audit@example.invalid')
                : null,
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
      row['errors'] = errors;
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
                for (final viewport in viewports)
                  {
                    'id': viewport.id,
                    'width': viewport.size.width,
                    'height': viewport.size.height,
                  },
              ],
              'locales': ['ar', 'en'],
              'argument_routes_not_captured': [
                {'route': 'assistantRoute', 'fixture': 'AssistantPageArgs'},
                {'route': 'productDetailsRoute', 'fixture': 'ProductModel'},
                {'route': 'bundleDetailsRoute', 'fixture': 'BundleModel'},
                {
                  'route': 'subscriptionPlanDetailsRoute',
                  'fixture': 'SubscriptionPlan',
                },
                {
                  'route': 'orderDetailsRoute',
                  'fixture': 'OrderItemModel, OrderGroup, or order ID',
                },
                {'route': 'bannerDetailsRoute', 'fixture': 'BannerModel'},
                {
                  'route': 'seeAllProductsRoute',
                  'fixture': 'SeeAllProductsArgs',
                },
                {'route': 'otpRoute', 'fixture': 'String or OtpPageArgs'},
                {'route': 'trackOrderRoute', 'fixture': 'OrderItemModel'},
                {'route': 'leaveReviewRoute', 'fixture': 'OrderItemModel'},
              ],
              'skipped_screens': [
                for (final route in externalMapRoutes)
                  {
                    'route': route,
                    'reason': 'The address form embeds FlutterMap with a public OpenStreetMap tile URL. This pass avoids external network requests; no offline tile fixture is wired into the production widget.',
                  },
                {
                  'route': backendBoundRoute,
                  'reason': 'This page directly constructs a Supabase-backed repository instead of using the preview repository provider. It is omitted to keep the harness backend-free.',
                },
              ],
              'routes': routeEvidence,
            })}\n',
      );
    tester.view.reset();
  });
}
