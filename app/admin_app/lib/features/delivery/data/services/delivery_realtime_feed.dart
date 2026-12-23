import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Invalidates Delivery Center reads when a branch revision or order changes.
///
/// `delivery_feed_revisions` contains only branch id and a counter. RLS grants
/// visibility to active delivery managers for their assigned branches, so the
/// feed never streams customer, payment, or representative details.
class DeliveryRealtimeFeed extends PostgresChangesFeed {
  DeliveryRealtimeFeed([SupabaseClient? client])
    : super(
        client: client,
        channelPrefix: 'admin-delivery-invalidations',
        tables: const <RealtimeTable>[
          RealtimeTable('orders', 'orders'),
          RealtimeTable('orders', 'delivery_feed_revisions'),
        ],
      );
}
