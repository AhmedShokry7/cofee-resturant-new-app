import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/features/catalog/data/services/catalog_realtime_feed.dart';

List<String> _tables(CatalogRealtimeFeed feed) => [
  for (final table in feed.tables) '${table.schema}.${table.table}',
];

void main() {
  test(
    'product and category feed watches prices, images and safe stock revision',
    () {
      final feed = CatalogRealtimeFeed();
      expect(_tables(feed), <String>[
        'catalog.products',
        'catalog.categories',
        'catalog.product_images',
        'catalog.branch_product_pricing',
        'catalog.branch_stock_feed_revisions',
      ]);
      expect(feed.refreshOnInitialSubscribe, isTrue);
    },
  );

  test('bundle feed watches bundle composition and its catalogue inputs', () {
    final feed = BundleRealtimeFeed();
    expect(
      feed.tables.map((table) => '${table.schema}.${table.table}'),
      <String>[
        'catalog.bundles',
        'catalog.bundle_items',
        'catalog.products',
        'catalog.categories',
        'catalog.product_images',
        'catalog.branch_product_pricing',
        'catalog.branch_stock_feed_revisions',
      ],
    );
    expect(feed.refreshOnInitialSubscribe, isTrue);
  });

  test(
    'option-group feed watches groups, values and product/category scope',
    () {
      final feed = OptionGroupRealtimeFeed();
      expect(
        feed.tables.map((table) => '${table.schema}.${table.table}'),
        <String>[
          'catalog.option_groups',
          'catalog.option_values',
          'catalog.option_group_categories',
          'catalog.product_option_groups',
          'catalog.product_option_value_pricing',
          'catalog.products',
          'catalog.categories',
        ],
      );
      expect(feed.refreshOnInitialSubscribe, isTrue);
    },
  );
}
