import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/postgres_changes_feed.dart';

/// Tables that drive product/category snapshots, branch pricing and stock.
class CatalogRealtimeFeed extends PostgresChangesFeed {
  CatalogRealtimeFeed([SupabaseClient? client])
    : super(
        channelPrefix: 'admin-catalog-live',
        tables: const <RealtimeTable>[
          RealtimeTable('catalog', 'products'),
          RealtimeTable('catalog', 'categories'),
          RealtimeTable('catalog', 'product_images'),
          RealtimeTable('catalog', 'branch_product_pricing'),
          RealtimeTable('catalog', 'branch_stock_feed_revisions'),
        ],
        client: client,
      );
}

/// Bundle snapshots include bundle composition and the product catalogue.
class BundleRealtimeFeed extends PostgresChangesFeed {
  BundleRealtimeFeed([SupabaseClient? client])
    : super(
        channelPrefix: 'admin-bundles-live',
        tables: const <RealtimeTable>[
          RealtimeTable('catalog', 'bundles'),
          RealtimeTable('catalog', 'bundle_items'),
          RealtimeTable('catalog', 'products'),
          RealtimeTable('catalog', 'categories'),
          RealtimeTable('catalog', 'product_images'),
          RealtimeTable('catalog', 'branch_product_pricing'),
          RealtimeTable('catalog', 'branch_stock_feed_revisions'),
        ],
        client: client,
      );
}

/// Option-group snapshots include their values and product/category bindings.
class OptionGroupRealtimeFeed extends PostgresChangesFeed {
  OptionGroupRealtimeFeed([SupabaseClient? client])
    : super(
        channelPrefix: 'admin-option-groups-live',
        tables: const <RealtimeTable>[
          RealtimeTable('catalog', 'option_groups'),
          RealtimeTable('catalog', 'option_values'),
          RealtimeTable('catalog', 'option_group_categories'),
          RealtimeTable('catalog', 'product_option_groups'),
          RealtimeTable('catalog', 'product_option_value_pricing'),
          RealtimeTable('catalog', 'products'),
          RealtimeTable('catalog', 'categories'),
        ],
        client: client,
      );
}
