import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:new_coffee/features/product_subscriptions/data/model/product_subscription.dart';
import 'package:new_coffee/features/product_subscriptions/data/repositories/product_subscription_repository.dart';
import 'package:new_coffee/features/product_subscriptions/presentation/manager/product_subscriptions_cubit.dart';
import 'package:new_coffee/features/product_subscriptions/presentation/manager/product_subscriptions_state.dart';

void main() {
  group('ProductSubscriptionsCubit', () {
    test(
      'keeps the last successful items after refresh failure and retry',
      () async {
        final repository = _SubscriptionRepository();
        final cubit = ProductSubscriptionsCubit(repository);

        await cubit.load();
        expect(cubit.state.items.single.id, 'cached');

        repository.failNext = true;
        await cubit.load();
        expect(cubit.state.status, ProductSubscriptionsStatus.failure);
        expect(cubit.state.error, ProductSubscriptionsError.load);
        expect(cubit.state.items.single.id, 'cached');

        await cubit.load();
        expect(cubit.state.status, ProductSubscriptionsStatus.loaded);
        expect(cubit.state.error, isNull);
        expect(cubit.state.items.single.id, 'refreshed');

        await cubit.close();
      },
    );

    test('only the latest overlapping load may update state', () async {
      final repository = _SubscriptionRepository();
      final older = Completer<List<ProductSubscription>>();
      final newer = Completer<List<ProductSubscription>>();
      repository.responses.addAll([older, newer]);
      final cubit = ProductSubscriptionsCubit(repository);

      final firstLoad = cubit.load();
      final secondLoad = cubit.load();
      newer.complete([_subscription('newer')]);
      await secondLoad;
      older.complete([_subscription('older')]);
      await firstLoad;

      expect(cubit.state.items.single.id, 'newer');
      expect(cubit.state.status, ProductSubscriptionsStatus.loaded);

      await cubit.close();
    });

    test(
      'completed actions after close do not start refreshes or emit',
      () async {
        final repository = _SubscriptionRepository();
        final action = Completer<void>();
        repository.pauseResponse = action;
        final cubit = ProductSubscriptionsCubit(repository);

        final pause = cubit.pause('subscription');
        await cubit.close();
        action.complete();
        await pause;

        expect(repository.listCalls, 0);
        await cubit.pause('subscription');
        await cubit.skipRun('run');
        expect(repository.skipRunCalls, 0);
      },
    );

    test('load called after close is ignored', () async {
      final repository = _SubscriptionRepository();
      final cubit = ProductSubscriptionsCubit(repository);
      await cubit.close();

      await expectLater(cubit.load(), completes);
      expect(repository.listCalls, 0);
    });
  });
}

class _SubscriptionRepository extends ProductSubscriptionRepository {
  _SubscriptionRepository()
    : super(
        client: SupabaseClient(
          'https://subscriptions.test',
          'test-key',
          authOptions: const FlutterAuthClientOptions(
            autoRefreshToken: false,
            persistSession: false,
          ),
        ),
      );

  bool failNext = false;
  int listCalls = 0;
  int skipRunCalls = 0;
  Completer<void>? pauseResponse;
  final List<Completer<List<ProductSubscription>>> responses = [];
  int _defaultResponse = 0;

  @override
  Future<List<ProductSubscription>> listMine() async {
    listCalls++;
    if (responses.isNotEmpty) return responses.removeAt(0).future;
    if (failNext) {
      failNext = false;
      throw StateError('private backend detail');
    }
    _defaultResponse++;
    return [_subscription(_defaultResponse == 1 ? 'cached' : 'refreshed')];
  }

  @override
  Future<void> pause(String id) => pauseResponse?.future ?? Future.value();

  @override
  Future<bool> skipRun(String runId) async {
    skipRunCalls++;
    return true;
  }
}

ProductSubscription _subscription(String id) => ProductSubscription(
  id: id,
  status: 'active',
  frequency: 'weekly',
  branchId: 'branch',
);
