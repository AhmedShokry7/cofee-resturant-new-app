import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Invalidates the visible order bucket when an owned order changes.
/// The list remains server-authoritative; this feed only requests a re-read.
class CustomerOrdersRealtimeFeed {
  CustomerOrdersRealtimeFeed({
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
  String? _ownerId;
  int _generation = 0;
  int _retryAttempt = 0;
  int _channelSequence = 0;
  bool _started = false;
  bool _disposed = false;

  void start({required VoidCallback onChanged}) {
    if (_started || _disposed) return;
    _started = true;
    _onChanged = onChanged;
    _ownerId = client.auth.currentUser?.id;
    _authSubscription = client.auth.onAuthStateChange.listen((_) {
      final ownerId = client.auth.currentUser?.id;
      if (ownerId == _ownerId) return;
      _ownerId = ownerId;
      _generation++;
      _retry?.cancel();
      _retry = null;
      _debounce?.cancel();
      _debounce = null;
      unawaited(_removeChannel());
      _onChanged?.call();
      if (ownerId != null) unawaited(_connect());
    });
    unawaited(_connect());
  }

  Future<void> _connect() async {
    final ownerId = _ownerId;
    if (_disposed || ownerId == null || ownerId.isEmpty) return;
    final generation = ++_generation;
    final channel = client
        .channel('customer-orders-live-${_channelSequence++}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'orders',
          table: 'orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: ownerId,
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
      await _removeChannel();
      if (_disposed || generation != _generation) return;
      await _connect();
    });
  }

  Future<void> _removeChannel() async {
    final channel = _channel;
    _channel = null;
    if (channel == null) return;
    try {
      await client.removeChannel(channel);
    } catch (_) {
      // A channel that already closed needs no additional recovery action.
    }
  }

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
    await _removeChannel();
    _onChanged = null;
  }
}
