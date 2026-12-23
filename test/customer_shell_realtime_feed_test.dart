import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/features/main/data/customer_shell_realtime_feed.dart';
import 'package:new_coffee/features/main/presentation/manager/main/main_cubit.dart';

void main() {
  group('CustomerShellRealtimePlan', () {
    test('catalog events are limited to the active tab and branch', () {
      final plan = CustomerShellRealtimePlan.forTab(
        MainTab.categories,
        branchId: 'branch-a',
        userId: 'customer-a',
      );

      expect(
        plan.map((binding) => binding.qualifiedName),
        containsAll([
          'catalog.products',
          'catalog.categories',
          'catalog.product_images',
          'catalog.branch_product_pricing',
          'catalog.customer_shell_feed_revisions',
          'catalog.customer_branch_stock_feed_revisions',
        ]),
      );
      expect(
        plan,
        isNot(
          contains(
            anyOf(
              isA<CustomerShellRealtimeBinding>().having(
                (binding) => binding.schema,
                'schema',
                'orders',
              ),
              isA<CustomerShellRealtimeBinding>().having(
                (binding) => binding.schema,
                'schema',
                'identity',
              ),
            ),
          ),
        ),
      );

      final prices = plan.singleWhere(
        (binding) => binding.table == 'branch_product_pricing',
      );
      expect(prices.filterColumn, 'branch_id');
      expect(prices.filterValue, 'branch-a');

      final stock = plan.singleWhere(
        (binding) => binding.table == 'customer_branch_stock_feed_revisions',
      );
      expect(stock.filterColumn, 'branch_id');
      expect(stock.filterValue, 'branch-a');

      final storefront = plan.singleWhere(
        (binding) => binding.table == 'customer_shell_feed_revisions',
      );
      expect(storefront.effect, CustomerShellRealtimeEffect.storefront);
    });

    test(
      'home follows public content and only the signed-in wallet/profile',
      () {
        final plan = CustomerShellRealtimePlan.forTab(
          MainTab.home,
          branchId: 'branch-a',
          userId: 'customer-a',
        );
        final profile = plan.singleWhere(
          (binding) => binding.table == 'profiles',
        );
        final wallet = plan.singleWhere(
          (binding) => binding.table == 'loyalty_accounts',
        );
        final transactions = plan.singleWhere(
          (binding) => binding.table == 'loyalty_transactions',
        );

        expect(profile.filterColumn, 'id');
        expect(profile.filterValue, 'customer-a');
        expect(wallet.filterColumn, 'user_id');
        expect(wallet.filterValue, 'customer-a');
        expect(transactions.filterColumn, 'user_id');
        expect(transactions.filterValue, 'customer-a');
        expect(plan.map((binding) => binding.table), contains('banners'));
        expect(
          plan.map((binding) => binding.table),
          isNot(contains('coupons')),
        );
        final loyaltyRevision = plan.singleWhere(
          (binding) => binding.table == 'customer_loyalty_feed_revisions',
        );
        expect(loyaltyRevision.effect, CustomerShellRealtimeEffect.loyalty);
        expect(plan.length, 18);
      },
    );

    test('cart children depend on owner-through-parent RLS', () {
      final plan = CustomerShellRealtimePlan.forTab(
        MainTab.cart,
        branchId: 'branch-a',
        userId: 'customer-a',
      );
      final cart = plan.singleWhere((binding) => binding.table == 'carts');
      final items = plan.singleWhere(
        (binding) => binding.table == 'cart_items',
      );
      final options = plan.singleWhere(
        (binding) => binding.table == 'cart_item_options',
      );

      expect(cart.filterColumn, 'user_id');
      expect(cart.filterValue, 'customer-a');
      expect(items.filterColumn, isNull);
      expect(options.filterColumn, isNull);
      expect(plan.length, 16);
    });

    test(
      'guest Home keeps public loyalty updates without private wallet rows',
      () {
        final plan = CustomerShellRealtimePlan.forTab(
          MainTab.home,
          branchId: null,
          userId: null,
        );
        final tables = plan.map((binding) => binding.qualifiedName).toSet();

        expect(tables, contains('loyalty.loyalty_rewards'));
        expect(tables, contains('loyalty.loyalty_rules'));
        expect(tables, contains('loyalty.loyalty_tier_thresholds'));
        expect(tables, contains('catalog.customer_loyalty_feed_revisions'));
        expect(tables, isNot(contains('loyalty.loyalty_accounts')));
        expect(tables, isNot(contains('loyalty.loyalty_transactions')));
      },
    );

    test(
      'guest plans contain no customer-owned rows or branch price scope',
      () {
        final plan = CustomerShellRealtimePlan.forTab(
          MainTab.favorites,
          branchId: null,
          userId: null,
        );

        expect(
          plan.map((binding) => binding.qualifiedName),
          isNot(contains('engagement.customer_favorites')),
        );
        expect(
          plan.map((binding) => binding.qualifiedName),
          isNot(contains('catalog.branch_product_pricing')),
        );
        expect(
          plan.map((binding) => binding.qualifiedName),
          isNot(contains('catalog.customer_branch_stock_feed_revisions')),
        );
      },
    );

    test('settings only subscribes to the current profile and addresses', () {
      final plan = CustomerShellRealtimePlan.forTab(
        MainTab.settings,
        branchId: 'branch-a',
        userId: 'customer-a',
      );

      expect(
        plan.map((binding) => binding.qualifiedName),
        unorderedEquals(['identity.profiles', 'identity.customer_addresses']),
      );
      expect(
        plan.every((binding) => binding.filterValue == 'customer-a'),
        isTrue,
      );
    });
  });
}
