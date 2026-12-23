import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/subscriptions/data/customer_subscription_realtime_feed.dart';

void main() {
  group('CustomerSubscriptionRealtimeFeed', () {
    test('guests do not receive a customer subscription feed', () {
      expect(CustomerSubscriptionRealtimeFeed.bindingsForUser(null), isEmpty);
      expect(CustomerSubscriptionRealtimeFeed.bindingsForUser(' '), isEmpty);
    });

    test('private subscription changes use one owner revision row', () {
      final bindings = CustomerSubscriptionRealtimeFeed.bindingsForUser(
        ' customer-7 ',
      );
      final revision = bindings.singleWhere(
        (binding) => binding.table == 'customer_subscription_feed_revisions',
      );

      expect(revision.schema, 'subscriptions');
      expect(revision.filterColumn, 'user_id');
      expect(revision.filterValue, 'customer-7');
      expect(
        bindings.map((binding) => '${binding.schema}.${binding.table}'),
        containsAll([
          'subscriptions.customer_subscription_feed_revisions',
          'subscriptions.customer_plan_feed_revisions',
          'catalog.products',
        ]),
      );
    });

    test('private usage and schedule tables are not sent as row feeds', () {
      final sources = CustomerSubscriptionRealtimeFeed.bindingsForUser(
        'customer-7',
      ).map((binding) => '${binding.schema}.${binding.table}').toSet();

      expect(sources, isNot(contains('subscriptions.subscriptions')));
      expect(sources, isNot(contains('subscriptions.subscription_usage')));
      expect(sources, isNot(contains('subscriptions.plans')));
      expect(sources, isNot(contains('subscriptions.plan_branches')));
      expect(sources, isNot(contains('subscriptions.plan_products')));
      expect(
        sources,
        isNot(contains('subscriptions.customer_product_subscriptions')),
      );
      expect(
        sources,
        isNot(contains('subscriptions.customer_product_subscription_runs')),
      );
    });
  });
}
