import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/orders/data/order_tracking_realtime_feed.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';
import 'package:new_coffee/features/orders/presentation/manager/order_tracking/order_tracking_cubit.dart';

class _FakeOrdersRepository implements OrdersRepository {
  _FakeOrdersRepository({this.events = const [], this.error});

  List<OrderStatusEvent> events;
  Object? error;

  /// Every order id the screen asked for, in order.
  final List<String> readFor = [];

  @override
  Future<List<OrderStatusEvent>> orderHistory(String orderId) async {
    readFor.add(orderId);
    if (error != null) throw error!;
    return events;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeLiveUpdates implements OrderTrackingLiveUpdates {
  VoidCallback? onChanged;
  VoidCallback? onIdentityChanged;
  bool disposed = false;

  @override
  void start({
    required VoidCallback onChanged,
    required VoidCallback onIdentityChanged,
  }) {
    this.onChanged = onChanged;
    this.onIdentityChanged = onIdentityChanged;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

class _QueuedOrdersRepository extends _FakeOrdersRepository {
  final List<Completer<List<OrderStatusEvent>>> pending = [];

  @override
  Future<List<OrderStatusEvent>> orderHistory(String orderId) {
    readFor.add(orderId);
    final request = Completer<List<OrderStatusEvent>>();
    pending.add(request);
    return request.future;
  }
}

void main() {
  group('OrderTrackingCubit', () {
    test('the history of the order the screen opened is read', () async {
      final repository = _FakeOrdersRepository(
        events: const [OrderStatusEvent(toStatus: 'preparing')],
      );
      final cubit = OrderTrackingCubit(
        repository: repository,
        orderId: 'order-7',
      );
      addTearDown(cubit.close);
      await cubit.load();

      expect(repository.readFor, ['order-7']);
      expect(cubit.state.events, hasLength(1));
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.failed, isFalse);
    });

    test('an order with no history is empty, not still loading', () async {
      final cubit = OrderTrackingCubit(
        repository: _FakeOrdersRepository(),
        orderId: 'order-7',
      );
      addTearDown(cubit.close);
      await cubit.load();

      expect(cubit.state.events, isEmpty);
      expect(cubit.state.isLoading, isFalse);
    });

    test('a failed read is reported and a retry replaces it', () async {
      final repository = _FakeOrdersRepository(error: StateError('offline'));
      final cubit = OrderTrackingCubit(repository: repository, orderId: 'o');
      addTearDown(cubit.close);
      await cubit.load();

      expect(cubit.state.failed, isTrue);
      expect(cubit.state.events, isNull);

      repository.error = null;
      repository.events = const [OrderStatusEvent(toStatus: 'delivered')];
      await cubit.load();

      expect(cubit.state.failed, isFalse);
      expect(cubit.state.events, hasLength(1));
    });

    test('a live invalidation refreshes authoritative history', () async {
      final repository = _FakeOrdersRepository(
        events: const [OrderStatusEvent(toStatus: 'preparing')],
      );
      final liveUpdates = _FakeLiveUpdates();
      final cubit = OrderTrackingCubit(repository: repository, orderId: 'o');
      cubit.startLiveUpdates(liveUpdates);
      addTearDown(cubit.close);
      await cubit.load();

      repository.events = const [OrderStatusEvent(toStatus: 'ready')];
      liveUpdates.onChanged!();
      await Future<void>.delayed(Duration.zero);

      expect(repository.readFor, ['o', 'o']);
      expect(cubit.state.events!.last.toStatus, 'ready');
      expect(cubit.state.isLoading, isFalse);
    });

    test('a late earlier read cannot replace newer live history', () async {
      final repository = _QueuedOrdersRepository();
      final cubit = OrderTrackingCubit(repository: repository, orderId: 'o');
      addTearDown(cubit.close);
      final initial = cubit.load();
      final refresh = cubit.refresh();

      repository.pending[1].complete(const [
        OrderStatusEvent(toStatus: 'ready'),
      ]);
      await refresh;
      repository.pending[0].complete(const [
        OrderStatusEvent(toStatus: 'preparing'),
      ]);
      await initial;

      expect(cubit.state.events!.last.toStatus, 'ready');
    });

    test('account changes clear the previous customer timeline', () async {
      final repository = _FakeOrdersRepository(
        events: const [OrderStatusEvent(toStatus: 'preparing')],
      );
      final liveUpdates = _FakeLiveUpdates();
      final cubit = OrderTrackingCubit(repository: repository, orderId: 'o');
      cubit.startLiveUpdates(liveUpdates);
      addTearDown(cubit.close);
      await cubit.load();

      liveUpdates.onIdentityChanged!();

      expect(cubit.state.events, isNull);
      expect(cubit.state.failed, isTrue);
      expect(cubit.state.isLoading, isFalse);
    });

    test('closing the tracking Cubit disposes its one live feed', () async {
      final liveUpdates = _FakeLiveUpdates();
      final cubit = OrderTrackingCubit(
        repository: _FakeOrdersRepository(),
        orderId: 'o',
      );
      cubit.startLiveUpdates(liveUpdates);

      await cubit.close();

      expect(liveUpdates.disposed, isTrue);
    });
  });

  group('OrderTrackingRealtimeFeed binding', () {
    test('requires an authenticated owner and scopes one order id', () {
      expect(
        OrderTrackingRealtimeFeed.bindingFor(orderId: 'order-7', userId: null),
        isNull,
      );
      expect(
        OrderTrackingRealtimeFeed.bindingFor(orderId: ' ', userId: 'user-3'),
        isNull,
      );
      final binding = OrderTrackingRealtimeFeed.bindingFor(
        orderId: ' order-7 ',
        userId: ' user-3 ',
      )!;

      expect(binding.schema, 'orders');
      expect(binding.table, 'order_status_history');
      expect(binding.filterColumn, 'order_id');
      expect(binding.filterValue, 'order-7');
      expect(binding.userId, 'user-3');
    });
  });
}
