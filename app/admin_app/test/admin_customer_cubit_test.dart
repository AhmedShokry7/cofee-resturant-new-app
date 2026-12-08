import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/features/customers/domain/entities/admin_customer.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer_metrics.dart';
import 'package:admin_app/features/customers/data/repositories/admin_customer_repository.dart';
import 'package:admin_app/features/customers/presentation/manager/admin_customer_cubit.dart';
import 'package:admin_app/features/customers/presentation/manager/admin_customer_state.dart';

class _FakeCustomerRepository extends AdminCustomerRepository {
  _FakeCustomerRepository({
    this.customers = const <AdminCustomer>[],
    this.metrics = AdminCustomerMetrics.empty,
  });

  List<AdminCustomer> customers;
  AdminCustomerMetrics metrics;
  Object? failure;

  @override
  Future<List<AdminCustomer>> loadCustomers() async {
    if (failure != null) throw failure!;
    return customers;
  }

  @override
  Future<AdminCustomerMetrics> loadMetrics() async {
    if (failure != null) throw failure!;
    return metrics;
  }
}

void main() {
  test('a stale customer refresh cannot replace the newest result', () async {
    final repository = _OutOfOrderCustomerRepository();
    final cubit = AdminCustomerCubit(repository: repository);
    addTearDown(cubit.close);

    final firstLoad = cubit.load();
    final secondLoad = cubit.load();

    repository.customers[1].complete(const [
      AdminCustomer(id: 'newest', fullName: 'Newest'),
    ]);
    repository.metrics[1].complete(AdminCustomerMetrics.empty);
    await secondLoad;
    expect(cubit.state.customers.single.id, 'newest');

    repository.customers[0].complete(const [
      AdminCustomer(id: 'stale', fullName: 'Stale'),
    ]);
    repository.metrics[0].complete(AdminCustomerMetrics.empty);
    await firstLoad;

    expect(cubit.state.status, AdminCustomerStatus.ready);
    expect(cubit.state.customers.single.id, 'newest');
  });

  test('a customer query completing after close does not emit', () async {
    final repository = _OutOfOrderCustomerRepository();
    final cubit = AdminCustomerCubit(repository: repository);

    final pendingLoad = cubit.load();
    await cubit.close();
    repository.customers.single.complete(const [
      AdminCustomer(id: 'late', fullName: 'Late'),
    ]);
    repository.metrics.single.complete(AdminCustomerMetrics.empty);

    await expectLater(pendingLoad, completes);
    expect(cubit.state.customers, isEmpty);
  });

  test('load emits the customers and the metrics of the repository', () async {
    const customer = AdminCustomer(id: 'c1', fullName: 'Customer One');
    const metrics = AdminCustomerMetrics(
      totalCustomers: 1,
      newCustomers: 1,
      currentBuyers: 1,
      currentSpent: 80,
    );
    final repository = _FakeCustomerRepository(
      customers: const <AdminCustomer>[customer],
      metrics: metrics,
    );
    final cubit = AdminCustomerCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.load();

    expect(cubit.state.status, AdminCustomerStatus.ready);
    expect(cubit.state.customers, const <AdminCustomer>[customer]);
    expect(cubit.state.metrics, same(metrics));
    expect(cubit.state.errorMessage, isNull);
  });

  test('a failed reload keeps the customers already on screen', () async {
    const customer = AdminCustomer(id: 'c1', fullName: 'Customer One');
    final repository = _FakeCustomerRepository(
      customers: const <AdminCustomer>[customer],
    );
    final cubit = AdminCustomerCubit(repository: repository);
    addTearDown(cubit.close);
    await cubit.load();

    repository.failure = StateError('offline');
    await cubit.load();

    expect(cubit.state.status, AdminCustomerStatus.failure);
    expect(cubit.state.customers, const <AdminCustomer>[customer]);
    // الفشل يُقال، لكن نصّ الاستثناء التقني يبقى في السجل وحده.
    expect(cubit.state.errorMessage, isNotNull);
    expect(cubit.state.errorMessage, isNot(contains('offline')));
  });
}

class _OutOfOrderCustomerRepository extends AdminCustomerRepository {
  final customers = <Completer<List<AdminCustomer>>>[];
  final metrics = <Completer<AdminCustomerMetrics>>[];

  @override
  Future<List<AdminCustomer>> loadCustomers() {
    final request = Completer<List<AdminCustomer>>();
    customers.add(request);
    return request.future;
  }

  @override
  Future<AdminCustomerMetrics> loadMetrics() {
    final request = Completer<AdminCustomerMetrics>();
    metrics.add(request);
    return request.future;
  }
}
