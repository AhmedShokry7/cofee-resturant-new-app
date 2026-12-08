import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart' as mui;
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/preview/preview_repositories.dart';
import 'package:new_coffee/core/preview/preview_session_scope.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/product_subscriptions/data/model/product_subscription.dart';
import 'package:new_coffee/features/product_subscriptions/data/repositories/product_subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/data/model/customer_subscription.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/my_subscriptions_page.dart';

void main() {
  const activePlan = CustomerSubscription(
    id: 'fixture-plan-subscription',
    planId: 'fixture-plan',
    planNameAr: 'باقة القهوة الشهرية',
    planNameEn: 'Monthly coffee plan',
    status: 'active',
    cupsEntitled: 12,
    cupsUsed: 3,
  );
  const product = ProductSubscription(
    id: 'fixture-product-subscription',
    status: 'active',
    frequency: 'weekly',
    branchId: 'fixture-branch',
    name: 'Weekly beans',
  );

  setUpAll(() async {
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

  Future<void> pumpFixture(
    WidgetTester tester, {
    required String key,
    required mui.ThemeMode brightness,
    required AppLanguage language,
    List<CustomerSubscription> plans = const [],
    List<ProductSubscription> products = const [],
  }) async {
    AppLocale.instance.debugSet(language);
    await tester.pumpWidget(
      PreviewSessionScope(
        isSignedIn: true,
        child: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<SubscriptionRepository>.value(
              value: PreviewSubscriptionRepository(subscriptions: plans),
            ),
            RepositoryProvider<ProductSubscriptionReader>.value(
              value: PreviewProductSubscriptionReader(subscriptions: products),
            ),
          ],
          child: mui.MaterialApp(
            theme: ThemeClass.light(preset: DesignPreset.modern),
            darkTheme: ThemeClass.dark(preset: DesignPreset.modern),
            themeMode: brightness,
            locale: Locale(language.code),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              mui.GlobalMaterialLocalizations.delegate,
              flutter_localizations.GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: RepaintBoundary(
              key: ValueKey(key),
              child: const MySubscriptionsPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final brightness in [mui.ThemeMode.light, mui.ThemeMode.dark]) {
    for (final language in [AppLanguage.arabic, AppLanguage.english]) {
      testWidgets(
        'Modern authenticated active and available subscription ${brightness.name}/${language.code}',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 844);
          addTearDown(tester.view.reset);
          await pumpFixture(
            tester,
            key: 'active-${brightness.name}-${language.code}',
            brightness: brightness,
            language: language,
            plans: const [activePlan],
            products: const [product],
          );

          expect(
            find.text(
              language == AppLanguage.arabic
                  ? activePlan.planNameAr
                  : activePlan.planNameEn,
            ),
            findsOneWidget,
          );
          expect(find.text('Weekly beans'), findsOneWidget);
          if (language == AppLanguage.english) {
            expect(find.textContaining('Available: 9 / 12'), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byKey(ValueKey('active-${brightness.name}-${language.code}')),
            matchesGoldenFile(
              'goldens/material3_routes/subscriptions_${brightness.name}_${language.code}.png',
            ),
          );
        },
      );
    }
  }

  testWidgets('expired subscriptions move to history and empty is explicit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFixture(
      tester,
      key: 'expired',
      brightness: mui.ThemeMode.light,
      language: AppLanguage.english,
      plans: [activePlan.copyWith(status: 'expired')],
    );
    expect(find.textContaining('Previous subscriptions'), findsOneWidget);
    await tester.tap(find.textContaining('Previous subscriptions'));
    await tester.pumpAndSettle();
    expect(find.text('Monthly coffee plan'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pumpFixture(
      tester,
      key: 'empty',
      brightness: mui.ThemeMode.dark,
      language: AppLanguage.arabic,
    );
    expect(find.text(S.noSubscriptionYet), findsOneWidget);
    expect(find.text(S.noProductSubscriptionsYet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
