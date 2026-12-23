import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class CustomerSubscriptionLiveUpdates {
  void start({
    required VoidCallback onChanged,
    required VoidCallback onIdentityChanged,
  });

  Future<void> dispose();
}

@immutable
class CustomerSubscriptionRealtimeBinding {
  const CustomerSubscriptionRealtimeBinding({
    required this.schema,
    required this.table,
    this.filterColumn,
    this.filterValue,
  });

  final String schema;
  final String table;
  final String? filterColumn;
  final String? filterValue;
}

/// Invalidates the customer's subscription summary from owner-scoped revision
/// rows and already-public plan/product configuration. Private subscription,
/// usage and schedule rows never leave the authoritative RPC boundary.
class CustomerSubscriptionRealtimeFeed
    implements CustomerSubscriptionLiveUpdates {
  CustomerSubscriptionRealtimeFeed({
    required this.client,
    this.debounceDuration = const Duration(milliseconds: 350),
  });

  final SupabaseClient client;
  final Duration debounceDuration;

  StreamSubscription<AuthState>? _authSubscription;
  RealtimeChannel? _channel;
  Timer? _debounce;
  Timer? _retry;
  VoidCallback? _onChanged;
  VoidCallback? _onIdentityChanged;
  String? _ownerId;
  int _generation = 0;
  int _retryAttempt = 0;
  int _channelSequence = 0;
  bool _started = false;
  bool _disposed = false;

  static List<CustomerSubscriptionRealtimeBinding> bindingsForUser(
    String? userId,
  ) {
    final ownerId = userId?.trim();
    if (ownerId == null || ownerId.isEmpty) return const [];
    return [
      CustomerSubscriptionRealtimeBinding(
        schema: 'subscriptions',
        table: 'customer_subscription_feed_revisions',
        filterColumn: 'user_id',
        filterValue: ownerId,
      ),
      const CustomerSubscriptionRealtimeBinding(
        schema: 'subscriptions',
        table: 'customer_plan_feed_revisions',
      ),
      const CustomerSubscriptionRealtimeBinding(
        schema: 'catalog',
        table: 'products',
      ),
    ];
  }

  @override
  void start({
    required VoidCallback onChanged,
    required VoidCallback onIdentityChanged,
  }) {
    if (_started || _disposed) return;
    _started = true;
    _onChanged = onChanged;
    _onIdentityChanged = onIdentityChanged;
    _ownerId = client.auth.currentUser?.id;
    _authSubscription = client.auth.onAuthStateChange.listen((_) {
      if (client.auth.currentUser?.id == _ownerId) return;
      _ownerId = null;
      _generation++;
      _retry?.cancel();
      _retry = null;
      _debounce?.cancel();
      _debounce = null;
      unawaited(_removeActiveChannel());
      _onIdentityChanged?.call();
    });
    unawaited(_connect());
  }

  Future<void> _connect() async {
    final ownerId = _ownerId;
    final bindings = bindingsForUser(ownerId);
    if (_disposed || bindings.isEmpty) return;
    final generation = ++_generation;
    var channel = client.channel(
      'customer-subscriptions-live-${_channelSequence++}',
    );
    for (final binding in bindings) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: binding.schema,
        table: binding.table,
        filter: binding.filterColumn == null
            ? null
            : PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: binding.filterColumn!,
                value: binding.filterValue!,
              ),
        callback: (_) => _queueChange(generation),
      );
    }
    _channel = channel;
    channel.subscribe((status, _) {
      if (_disposed ||
          generation != _generation ||
          !identical(channel, _channel)) {
        return;
      }
      switch (status) {
        case RealtimeSubscribeStatus.subscribed:
          _retryAttempt = 0;
          // Close the initial read/subscription gap and refresh after recovery.
          _onChanged?.call();
        case RealtimeSubscribeStatus.channelError:
        case RealtimeSubscribeStatus.timedOut:
        case RealtimeSubscribeStatus.closed:
          _scheduleRetry(generation);
      }
    });
  }

  void _queueChange(int generation) {
    if (_disposed || generation != _generation) return;
    _debounce?.cancel();
    _debounce = Timer(debounceDuration, () {
      _debounce = null;
      if (!_disposed && generation == _generation) _onChanged?.call();
    });
  }

  void _scheduleRetry(int generation) {
    if (_disposed || generation != _generation || _retry != null) return;
    final seconds = 1 << _retryAttempt.clamp(0, 4);
    _retryAttempt = (_retryAttempt + 1).clamp(0, 4);
    _retry = Timer(Duration(seconds: seconds), () async {
      _retry = null;
      if (_disposed || generation != _generation || _ownerId == null) return;
      await _removeActiveChannel();
      if (_disposed || generation != _generation) return;
      await _connect();
    });
  }

  Future<void> _removeActiveChannel() async {
    final channel = _channel;
    _channel = null;
    if (channel == null) return;
    try {
      await client.removeChannel(channel);
    } catch (_) {
      // A socket that already closed needs no additional recovery action.
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    _retry?.cancel();
    _retry = null;
    _debounce?.cancel();
    _debounce = null;
    await _authSubscription?.cancel();
    _authSubscription = null;
    await _removeActiveChannel();
    _onChanged = null;
    _onIdentityChanged = null;
  }
}
