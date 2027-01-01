import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/features/customers/domain/entities/admin_customer.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer_metrics.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer_page.dart';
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
  String? requestedSearch;
  String? requestedFilter;
  int? requestedLimit;
  int? requestedOffset;
  int reportedTotal = 0;

  @override
  Future<List<AdminCustomer>> loadCustomers() async {
    if (failure != null) throw failure!;
    return customers;
  }

  @override
  Future<AdminCustomerPage> loadCustomerPage({
    required String search,
    required String filter,
    required int limit,
    required int offset,
  }) async {
    if (failure != null) throw failure!;
    requestedSearch = search;
    requestedFilter = filter;
    requestedLimit = limit;
    requestedOffset = offset;
    return AdminCustomerPage(
      rows: customers,
      total: reportedTotal == 0 ? customers.length : reportedTotal,
    );
  }

  @override
  Future<AdminCustomerMetrics> loadMetrics() async {
    if (failure != null) throw failure!;
    return metrics;
  }
}

void main() {
  test(
    'returning to a pending customer page uses its first response',
    () async {
      final repository = _OutOfOrderCustomerRepository();
      final cubit = AdminCustomerCubit(repository: repository);
      addTearDown(cubit.close);
      final first = cubit.load(page: 0);
      final second = cubit.load(page: 1);
      final back = cubit.load(page: 0);
      expect(repository.customers, hasLength(2));
      repository.metrics.single.complete(AdminCustomerMetrics.empty);
      const page = AdminCustomerPage(rows: [], total: 12);
      repository.customers.first.complete(page);
      await Future.wait([first, back]);
      final readyOnFirstResponse =
          cubit.state.status == AdminCustomerStatus.ready;
      repository.customers.last.complete(page);
      await second;
      expect(readyOnFirstResponse, isTrue);
      expect(cubit.state.page, 0);
    },
  );

  test('a stale customer refresh cannot replace the newest result', () async {
    final repository = _OutOfOrderCustomerRepository();
    final cubit = AdminCustomerCubit(repository: repository);
    addTearDown(cubit.close);

    final firstLoad = cubit.load(page: 0);
    final secondLoad = cubit.load(page: 1);

    repository.customers[1].complete(
      const AdminCustomerPage(
        rows: [AdminCustomer(id: 'newest', fullName: 'Newest')],
        total: 10,
      ),
    );
    repository.metrics.single.complete(AdminCustomerMetrics.empty);
    await secondLoad;
    expect(cubit.state.customers.single.id, 'newest');

    repository.customers[0].complete(
      const AdminCustomerPage(
        rows: [AdminCustomer(id: 'stale', fullName: 'Stale')],
        total: 10,
      ),
    );
    await firstLoad;

    expect(cubit.state.status, AdminCustomerStatus.ready);
    expect(cubit.state.customers.single.id, 'newest');
  });

  test('a customer query completing after close does not emit', () async {
    final repository = _OutOfOrderCustomerRepository();
    final cubit = AdminCustomerCubit(repository: repository);

    final pendingLoad = cubit.load();
    await cubit.close();
    repository.customers.single.complete(
      const AdminCustomerPage(
        rows: [AdminCustomer(id: 'late', fullName: 'Late')],
        total: 1,
      ),
    );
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

  test(
    'customer directory passes bounded search and filter arguments',
    () async {
      final repository = _FakeCustomerRepository()..reportedTotal = 37;
      final cubit = AdminCustomerCubit(repository: repository);
      addTearDown(cubit.close);
      await cubit.load(search: '  ahmed  ', filter: 'buyers', page: 2);

      expect(repository.requestedSearch, 'ahmed');
      expect(repository.requestedFilter, 'buyers');
      expect(repository.requestedLimit, AdminCustomerCubit.pageSize);
      expect(repository.requestedOffset, 18);
      expect(cubit.state.total, 37);
    },
  );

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
  final customers = <Completer<AdminCustomerPage>>[];
  final metrics = <Completer<AdminCustomerMetrics>>[];

  @override
  Future<List<AdminCustomer>> loadCustomers() {
    return Future.value(const <AdminCustomer>[]);
  }

  @override
  Future<AdminCustomerPage> loadCustomerPage({
    required String search,
    required String filter,
    required int limit,
    required int offset,
  }) {
    final request = Completer<AdminCustomerPage>();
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
