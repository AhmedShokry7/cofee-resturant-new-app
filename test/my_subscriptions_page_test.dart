import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/preview/preview_repositories.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/product_subscriptions/data/model/product_subscription.dart';
import 'package:new_coffee/features/product_subscriptions/data/repositories/product_subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/my_subscriptions_page.dart';
import 'package:new_coffee/features/subscriptions/data/customer_subscription_realtime_feed.dart';
import 'package:new_coffee/features/subscriptions/data/model/customer_subscription.dart';
import 'package:new_coffee/shared/widgets/page_tabs.dart';

class _LiveUpdates implements CustomerSubscriptionLiveUpdates {
  VoidCallback? change;
  bool disposed = false;
  @override
  void start({
    required VoidCallback onChanged,
    required VoidCallback onIdentityChanged,
  }) {
    change = onChanged;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

class _CountingProducts implements ProductSubscriptionReader {
  int reads = 0;
  List<ProductSubscription> data = const [];
  Completer<List<ProductSubscription>>? gate;
  @override
  Future<List<ProductSubscription>> listMine() {
    reads++;
    return gate?.future ?? Future.value(data);
  }
}

class _PendingProductSubscriptions implements ProductSubscriptionReader {
  final Completer<List<ProductSubscription>> response = Completer();

  @override
  Future<List<ProductSubscription>> listMine() => response.future;
}

void main() {
  for (final rtl in [false, true]) {
    testWidgets(
      'subscription type/history tabs work during loading, swipe and realtime / rtl=$rtl',
      (tester) async {
        AppLocale.instance.debugSet(
          rtl ? AppLanguage.arabic : AppLanguage.english,
        );
        SupabaseService.debugSetSignedIn(true);
        addTearDown(SupabaseService.debugReset);
        final feed = _LiveUpdates();
        final products = _CountingProducts()
          ..data = const [
            ProductSubscription(
              id: 'product-current',
              status: 'active',
              frequency: 'weekly',
              branchId: 'b',
              name: 'Weekly beans',
            ),
            ProductSubscription(
              id: 'product-old',
              status: 'cancelled',
              frequency: 'weekly',
              branchId: 'b',
              name: 'Old beans',
            ),
          ]
          ..gate = Completer<List<ProductSubscription>>();
        await tester.pumpWidget(
          MaterialApp(
            home: MultiRepositoryProvider(
              providers: [
                RepositoryProvider<SubscriptionRepository>.value(
                  value: const PreviewSubscriptionRepository(
                    subscriptions: [
                      CustomerSubscription(
                        id: 'plan-current',
                        planId: 'p',
                        planNameEn: 'Current plan',
                        planNameAr: 'Current plan',
                      ),
                      CustomerSubscription(
                        id: 'plan-old',
                        planId: 'p',
                        status: 'expired',
                        planNameEn: 'Old plan',
                        planNameAr: 'Old plan',
                      ),
                    ],
                  ),
                ),
                RepositoryProvider<ProductSubscriptionReader>.value(
                  value: products,
                ),
              ],
              child: Directionality(
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                child: MySubscriptionsPage(liveUpdatesFactory: () => feed),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text(S.subscriptionPlansTab), findsOneWidget);
        expect(find.text(S.subscriptionProductsTab), findsOneWidget);
        await tester.tap(find.text(S.subscriptionProductsTab));
        await tester.pump(const Duration(milliseconds: 350));
        products.gate!.complete(products.data);
        await tester.pumpAndSettle();
        expect(find.text('Weekly beans').hitTestable(), findsOneWidget);
        expect(tester.widget<PageTabs>(find.byType(PageTabs)).selectedIndex, 1);
        await tester.drag(find.byType(TabBarView), Offset(rtl ? 650 : -650, 0));
        await tester.pumpAndSettle();
        expect(find.text('Old plan').hitTestable(), findsOneWidget);
        expect(find.text('Old beans').hitTestable(), findsOneWidget);
        expect(products.reads, 1);
        feed.change!();
        await tester.pumpAndSettle();
        expect(tester.widget<PageTabs>(find.byType(PageTabs)).selectedIndex, 2);
        expect(products.reads, 2);
        await tester.tap(find.text(S.subscriptionPlansTab));
        await tester.pumpAndSettle();
        expect(find.text('Current plan').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'realtime refresh stays synchronous and ignores late changes after disposal',
    (tester) async {
      AppLocale.instance.debugSet(AppLanguage.english);
      SupabaseService.debugSetSignedIn(true);
      addTearDown(SupabaseService.debugReset);
      final feed = _LiveUpdates();
      final products = _CountingProducts();
      await tester.pumpWidget(
        MaterialApp(
          home: MultiRepositoryProvider(
            providers: [
              RepositoryProvider<SubscriptionRepository>.value(
                value: const PreviewSubscriptionRepository(),
              ),
              RepositoryProvider<ProductSubscriptionReader>.value(
                value: products,
              ),
            ],
            child: MySubscriptionsPage(liveUpdatesFactory: () => feed),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(products.reads, 1);
      feed.change!();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(products.reads, 2);
      products.gate = Completer<List<ProductSubscription>>();
      feed.change!();
      feed.change!();
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      expect(feed.disposed, isTrue);
      final before = products.reads;
      feed.change!();
      products.gate!.complete(const []);
      await tester.pumpAndSettle();
      expect(products.reads, before);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('a stalled read reaches the retry state within its deadline', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    SupabaseService.debugSetSignedIn(true);
    addTearDown(() => SupabaseService.debugSetSignedIn(false));
    final products = _PendingProductSubscriptions();

    await tester.pumpWidget(
      MaterialApp(
        home: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<SubscriptionRepository>.value(
              value: const PreviewSubscriptionRepository(),
            ),
            RepositoryProvider<ProductSubscriptionReader>.value(
              value: products,
            ),
          ],
          child: const MySubscriptionsPage(
            requestTimeout: Duration(milliseconds: 20),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 25));
    await tester.pump();

    expect(find.text(S.couldNotLoadSubscription), findsOneWidget);
    expect(find.text(S.retry), findsOneWidget);
  });
}
