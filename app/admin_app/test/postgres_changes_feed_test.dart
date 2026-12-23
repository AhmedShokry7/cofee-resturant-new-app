import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/postgres_changes_feed.dart';

class _Channel implements RealtimeChannel {
  void Function(RealtimeSubscribeStatus status, Object? error)? _onStatus;

  @override
  RealtimeChannel subscribe([
    void Function(RealtimeSubscribeStatus status, Object? error)? callback,
    Duration? timeout,
  ]) {
    _onStatus = callback;
    return this;
  }

  void emit(RealtimeSubscribeStatus status) => _onStatus?.call(status, null);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Client implements SupabaseClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'an explicit initial read skips the first join reload but reconnect still refreshes',
    (tester) async {
      final client = _Client();
      final channels = <_Channel>[];
      var refreshes = 0;
      final feed = PostgresChangesFeed(
        tables: const [],
        channelPrefix: 'initial-read-test',
        client: client,
        refreshOnInitialSubscribe: false,
        channelFactory: (_, _) {
          final channel = _Channel();
          channels.add(channel);
          return channel;
        },
        channelRemover: (_, _) => Future<void>.value(),
      );
      addTearDown(feed.dispose);

      feed.start(() => refreshes++);
      channels.single.emit(RealtimeSubscribeStatus.subscribed);
      await tester.pump(const Duration(milliseconds: 400));
      expect(refreshes, 0);

      channels.single.emit(RealtimeSubscribeStatus.channelError);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(channels, hasLength(2));
      channels.last.emit(RealtimeSubscribeStatus.subscribed);
      await tester.pump(const Duration(milliseconds: 400));
      expect(refreshes, 1);
    },
  );

  testWidgets(
    'start during async reconnect reuses the pending reconnect instead of opening a duplicate channel',
    (tester) async {
      final client = _Client();
      final channels = <_Channel>[];
      var removeStarted = false;
      var originalCallbackInvoked = false;
      var latestCallbackInvoked = false;
      final finishRemove = Completer<void>();
      final feed = PostgresChangesFeed(
        tables: const [],
        channelPrefix: 'reconnect-test',
        client: client,
        channelFactory: (_, _) {
          final channel = _Channel();
          channels.add(channel);
          return channel;
        },
        channelRemover: (_, channel) {
          if (identical(channel, channels.first)) {
            removeStarted = true;
            return finishRemove.future;
          }
          return Future<void>.value();
        },
      );
      addTearDown(feed.dispose);

      feed.start(() => originalCallbackInvoked = true);
      expect(channels, hasLength(1));
      channels.single.emit(RealtimeSubscribeStatus.channelError);

      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(removeStarted, isTrue);
      expect(channels, hasLength(1));

      // A lifecycle owner may restart the same feed before its old channel's
      // asynchronous removal finishes. The pending reconnect should honor the
      // latest callback and open exactly one replacement when it does finish.
      feed.start(() => latestCallbackInvoked = true);
      expect(channels, hasLength(1));
      finishRemove.complete();
      await tester.pump();
      await tester.pump();

      expect(channels, hasLength(2));
      expect(feed.isActive, isTrue);
      channels.last.emit(RealtimeSubscribeStatus.subscribed);
      await tester.pump(const Duration(milliseconds: 350));
      expect(originalCallbackInvoked, isFalse);
      expect(latestCallbackInvoked, isTrue);
    },
  );

  testWidgets(
    'dispose during async reconnect prevents the pending reconnect from reopening',
    (tester) async {
      final client = _Client();
      final channels = <_Channel>[];
      var removeStarted = false;
      final finishRemove = Completer<void>();
      final feed = PostgresChangesFeed(
        tables: const [],
        channelPrefix: 'reconnect-dispose-test',
        client: client,
        channelFactory: (_, _) {
          final channel = _Channel();
          channels.add(channel);
          return channel;
        },
        channelRemover: (_, _) {
          removeStarted = true;
          return finishRemove.future;
        },
      );
      addTearDown(feed.dispose);

      feed.start(() {});
      channels.single.emit(RealtimeSubscribeStatus.channelError);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(removeStarted, isTrue);

      await feed.dispose();
      finishRemove.complete();
      await tester.pump();
      await tester.pump();

      expect(channels, hasLength(1));
      expect(feed.isActive, isFalse);
    },
  );
}
