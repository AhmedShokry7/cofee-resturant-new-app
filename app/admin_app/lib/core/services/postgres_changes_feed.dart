import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/supabase_service.dart';

/// The connection health visible to a Realtime-backed feature.
enum RealtimeFeedStatus { connecting, connected, reconnecting, unavailable }

/// A table a [PostgresChangesFeed] listens to, with the schema holding it.
class RealtimeTable {
  const RealtimeTable(this.schema, this.table);

  final String schema;
  final String table;
}

/// Subscribes to a set of tables so one screen reacts the moment another
/// screen, another device, or the database itself changes them.
///
/// Events are coalesced: one order update writes the order, its history and
/// its ticket, and the reader only needs one reload after that burst.
///
/// The subscription heals itself: a dropped socket or a failed join is retried
/// with a backoff, and every successful (re)join triggers one reload so changes
/// made while the channel was down are not lost.
class PostgresChangesFeed {
  PostgresChangesFeed({
    required this.tables,
    required this.channelPrefix,
    this.client,
    this.debounceDuration = const Duration(milliseconds: 350),
    this.refreshOnInitialSubscribe = true,
    this.channelFactory,
    this.channelRemover,
  });

  /// The tables whose writes move the counter.
  final List<RealtimeTable> tables;

  /// The prefix of the channel name, so two readers never share a channel.
  final String channelPrefix;

  final SupabaseClient? client;
  final Duration debounceDuration;

  /// Whether the first join invalidates after subscription is established.
  /// Keep this enabled when a caller starts its first read before the channel
  /// joins, so a write in that gap cannot be missed. Callers may disable it
  /// only when their authoritative read is guaranteed to run after join.
  final bool refreshOnInitialSubscribe;

  /// Optional lifecycle hooks for transports and deterministic tests.
  @visibleForTesting
  final RealtimeChannel Function(SupabaseClient client, String name)?
  channelFactory;
  @visibleForTesting
  final Future<void> Function(SupabaseClient client, RealtimeChannel channel)?
  channelRemover;

  RealtimeChannel? _channel;
  SupabaseClient? _activeClient;
  Timer? _debounce;
  Timer? _retry;
  VoidCallback? _onChanged;
  ValueChanged<RealtimeFeedStatus>? onStatusChanged;
  int _attempt = 0;
  int _channelSeq = 0;
  bool _disposed = false;
  bool _reconnecting = false;
  bool _hasSubscribedSinceStart = false;

  bool get isActive => _channel != null;

  void start(VoidCallback onChanged) {
    if (_channel != null || _retry != null) return;
    _disposed = false;
    _onChanged = onChanged;
    _activeClient = client ?? SupabaseService.client;
    _attempt = 0;
    _hasSubscribedSinceStart = false;
    _reportStatus(RealtimeFeedStatus.connecting);
    if (_reconnecting) return;
    _open();
  }

  void _open() {
    final client = _activeClient;
    final onChanged = _onChanged;
    if (_disposed || client == null || onChanged == null) return;

    final channelName = '$channelPrefix:${_channelSeq++}';
    var channel =
        channelFactory?.call(client, channelName) ??
        client.channel(channelName);
    for (final table in tables) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: table.schema,
        table: table.table,
        callback: (_) => _notify(),
      );
    }

    _channel = channel;
    channel.subscribe((status, _) => _onStatus(channel, status));
  }

  void _onStatus(RealtimeChannel channel, RealtimeSubscribeStatus status) {
    if (_disposed || !identical(channel, _channel)) return;

    switch (status) {
      case RealtimeSubscribeStatus.subscribed:
        _attempt = 0;
        _reportStatus(RealtimeFeedStatus.connected);
        // The first load and the subscribe are raced, and a reconnect may have
        // missed an event. Callers with an explicit initial/reentry read can
        // skip only the first redundant reload for this start cycle.
        final isFirstSubscribe = !_hasSubscribedSinceStart;
        _hasSubscribedSinceStart = true;
        if (!isFirstSubscribe || refreshOnInitialSubscribe) _notify();
        break;
      case RealtimeSubscribeStatus.channelError:
      case RealtimeSubscribeStatus.timedOut:
      case RealtimeSubscribeStatus.closed:
        _reportStatus(RealtimeFeedStatus.reconnecting);
        _scheduleReconnect();
        break;
    }
  }

  void _scheduleReconnect() {
    if (_disposed || _onChanged == null || _retry != null) return;
    final seconds = 1 << _attempt.clamp(0, 4);
    _attempt = (_attempt + 1).clamp(0, 4);
    _retry = Timer(Duration(seconds: seconds), () {
      if (_attempt >= 2) _reportStatus(RealtimeFeedStatus.unavailable);
      _reconnect();
    });
  }

  Future<void> _reconnect() async {
    _retry = null;
    if (_disposed || _onChanged == null || _reconnecting) return;

    _reconnecting = true;
    final oldChannel = _channel;
    final client = _activeClient;
    _channel = null;
    try {
      if (oldChannel != null && client != null) {
        try {
          final remove = channelRemover;
          if (remove != null) {
            await remove(client, oldChannel);
          } else {
            await client.removeChannel(oldChannel);
          }
        } catch (_) {
          // The socket may already be gone; opening a channel reconnects it.
        }
      }
      if (_disposed) return;
      _open();
    } finally {
      _reconnecting = false;
    }
  }

  void _notify() {
    _debounce?.cancel();
    _debounce = Timer(debounceDuration, () {
      if (!_disposed) _onChanged?.call();
    });
  }

  void _reportStatus(RealtimeFeedStatus status) {
    if (!_disposed) onStatusChanged?.call(status);
  }

  Future<void> dispose() async {
    _disposed = true;
    _retry?.cancel();
    _retry = null;
    _debounce?.cancel();
    _debounce = null;
    _onChanged = null;
    onStatusChanged = null;
    final channel = _channel;
    final client = _activeClient;
    _channel = null;
    _activeClient = null;
    if (channel != null && client != null) {
      try {
        final remove = channelRemover;
        if (remove != null) {
          await remove(client, channel);
        } else {
          await client.removeChannel(channel);
        }
      } catch (_) {
        // Closing a dead socket is not an error worth surfacing.
      }
    }
  }
}
