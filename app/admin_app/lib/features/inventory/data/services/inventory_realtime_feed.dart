import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Listens to branch revisions only. Inventory rows and movement details stay
/// behind their permission-checked RPCs and are never exposed through Realtime.
class InventoryRealtimeFeed extends PostgresChangesFeed {
  InventoryRealtimeFeed([SupabaseClient? client])
    : super(
        client: client,
        channelPrefix: 'admin-inventory-invalidations',
        tables: const <RealtimeTable>[
          RealtimeTable('inventory', 'inventory_feed_revisions'),
        ],
      );
}
