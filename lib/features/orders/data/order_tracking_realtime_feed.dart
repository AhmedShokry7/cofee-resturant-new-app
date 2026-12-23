import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The only live input used by the tracking screen. Callbacks request a
/// repository refresh; Realtime row payloads are never rendered directly.
abstract interface class OrderTrackingLiveUpdates {
  void start({
    required VoidCallback onChanged,
    required VoidCallback onIdentityChanged,
  });

  Future<void> dispose();
}

@immutable
class OrderTrackingRealtimeBinding {
  const OrderTrackingRealtimeBinding({
    required this.orderId,
    required this.userId,
  });

  final String orderId;
  final String userId;

  String get schema => 'orders';
  String get table => 'order_status_history';
  String get filterColumn => 'order_id';
  String get filterValue => orderId;
}

/// Keeps one customer-owned order status-history subscription while its
/// tracking page is visible. Existing SELECT RLS remains the authorization
/// boundary and resolves ownership through the parent order.
class OrderTrackingRealtimeFeed implements OrderTrackingLiveUpdates {
  OrderTrackingRealtimeFeed({
    required this.client,
    required this.orderId,
    this.debounceDuration = const Duration(milliseconds: 350),
  });

  final SupabaseClient client;
  final String orderId;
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

  static OrderTrackingRealtimeBinding? bindingFor({
    required String orderId,
    required String? userId,
  }) {
    final id = orderId.trim();
    final owner = userId?.trim();
    if (id.isEmpty || owner == null || owner.isEmpty) return null;
    return OrderTrackingRealtimeBinding(orderId: id, userId: owner);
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
      final activeOwner = client.auth.currentUser?.id;
      if (activeOwner == _ownerId) return;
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
    if (_disposed ||
        _ownerId == null ||
        bindingFor(orderId: orderId, userId: _ownerId) == null) {
      return;
    }
    final generation = ++_generation;
    final binding = bindingFor(orderId: orderId, userId: _ownerId)!;
    final channel = client
        .channel('customer-order-track-${_channelSequence++}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: binding.schema,
          table: binding.table,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: binding.filterColumn,
            value: binding.filterValue,
          ),
          callback: (_) => _queueChange(generation),
        );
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
          // Reconcile after the initial join and every reconnect. A change
          // between the page's first read and the join cannot be lost.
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
