import 'dart:async';

import 'package:admin_app/features/subscriptions_admin/domain/entities/admin_subscription.dart';
import 'package:admin_app/features/subscriptions_admin/domain/repositories/subscription_repository.dart';
import 'package:admin_app/features/subscriptions_admin/presentation/manager/admin_subscription_cubit.dart';
import 'package:admin_app/features/subscriptions_admin/presentation/manager/admin_subscription_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'a stale subscription refresh cannot replace the newest result',
    () async {
      final repository = _ControlledSubscriptionRepository();
      final cubit = AdminSubscriptionCubit(repository: repository);
      addTearDown(cubit.close);

      final firstLoad = cubit.load();
      final secondLoad = cubit.load();

      repository.requests[1].complete([_subscription('newest')]);
      await secondLoad;
      expect(cubit.state.status, AdminSubscriptionStatus.ready);
      expect(cubit.state.subscriptions.single.id, 'newest');

      repository.requests[0].complete([_subscription('stale')]);
      await firstLoad;

      expect(cubit.state.subscriptions.single.id, 'newest');
      expect(cubit.state.status, AdminSubscriptionStatus.ready);
    },
  );
}

AdminSubscription _subscription(String id) =>
    AdminSubscription(id: id, status: 'active');

class _ControlledSubscriptionRepository implements SubscriptionRepository {
  final requests = <Completer<List<AdminSubscription>>>[];

  @override
  Future<List<AdminSubscription>> loadSubscriptions() {
    final request = Completer<List<AdminSubscription>>();
    requests.add(request);
    return request.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
