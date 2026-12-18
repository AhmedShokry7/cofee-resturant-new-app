import 'dart:async';

import 'package:admin_app/features/subscription_plans_admin/domain/entities/admin_subscription_plan.dart';
import 'package:admin_app/features/subscription_plans_admin/domain/entities/admin_subscription_plan_product.dart';
import 'package:admin_app/features/subscription_plans_admin/domain/repositories/subscription_plan_repository.dart';
import 'package:admin_app/features/subscription_plans_admin/presentation/manager/admin_subscription_plan_cubit.dart';
import 'package:admin_app/features/subscription_plans_admin/presentation/manager/admin_subscription_plan_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a stale plan refresh cannot replace the newest result', () async {
    final repository = _ControlledPlanRepository();
    final cubit = AdminSubscriptionPlanCubit(repository: repository);
    addTearDown(cubit.close);

    final firstLoad = cubit.load();
    final secondLoad = cubit.load();
    repository.requests[1].complete([_plan('newest')]);
    await secondLoad;
    expect(cubit.state.status, AdminSubscriptionPlanStatus.ready);
    expect(cubit.state.plans.single.id, 'newest');

    repository.requests[0].complete([_plan('stale')]);
    await firstLoad;
    expect(cubit.state.plans.single.id, 'newest');
  });

  test('a plan query completing after close does not emit', () async {
    final repository = _ControlledPlanRepository();
    final cubit = AdminSubscriptionPlanCubit(repository: repository);

    final pendingLoad = cubit.load();
    await cubit.close();
    repository.requests.single.complete([_plan('late')]);

    await expectLater(pendingLoad, completes);
    expect(cubit.state.plans, isEmpty);
  });
}

AdminSubscriptionPlan _plan(String id) => AdminSubscriptionPlan(
  id: id,
  code: id,
  nameEn: id,
  nameAr: id,
  durationDays: 30,
);

class _ControlledPlanRepository implements SubscriptionPlanRepository {
  final requests = <Completer<List<AdminSubscriptionPlan>>>[];

  @override
  Future<List<AdminSubscriptionPlan>> loadPlans() {
    final request = Completer<List<AdminSubscriptionPlan>>();
    requests.add(request);
    return request.future;
  }

  @override
  Future<List<AdminSubscriptionPlanProduct>> loadProductOptions() async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
