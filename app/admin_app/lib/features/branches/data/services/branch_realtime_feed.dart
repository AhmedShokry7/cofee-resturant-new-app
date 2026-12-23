import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/postgres_changes_feed.dart';

/// Tables that can change the Branches directory or its headline metrics.
/// Staff membership has no client SELECT grant, so it is reconciled when the
/// screen is shown again or the app resumes instead of subscribing to it.
class BranchRealtimeFeed extends PostgresChangesFeed {
  BranchRealtimeFeed([SupabaseClient? client])
    : super(
        channelPrefix: 'admin-branches-live',
        tables: const <RealtimeTable>[
          RealtimeTable('core', 'branches'),
          RealtimeTable('core', 'delivery_zone_branches'),
          RealtimeTable('core', 'delivery_zones'),
          RealtimeTable('orders', 'orders'),
        ],
        client: client,
      );
}
