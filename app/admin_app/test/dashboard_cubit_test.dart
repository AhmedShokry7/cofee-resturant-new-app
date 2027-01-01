import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:admin_app/features/dashboard/di/dashboard_dependencies.dart';
import 'package:admin_app/features/dashboard/domain/entities/admin_dashboard_metrics.dart';
import 'package:admin_app/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:admin_app/features/dashboard/presentation/manager/admin_dashboard_cubit.dart';
import 'package:admin_app/features/dashboard/presentation/manager/admin_dashboard_state.dart';

const _metrics = AdminDashboardMetrics(
  todayOrders: 8,
  todayRevenue: 211.71,
  activeOrders: 4,
  totalOrders: 12,
);

/// القراءة الوحيدة التي تحتاجها اللوحة، مزروعة للتحكم في نجاحها وفشلها.
/// الهدف الذي ترجعه القراءة هو الذي كُتب في المزروع لا في الكيان، فاختبار
/// «الحفظ يعيد القراءة» لا ينجح إلا إذا قرعت اللوحة القاعدة مرة ثانية.
class _FakeDashboardRepository implements DashboardRepository {
  _FakeDashboardRepository({
    this.result,
    this.targetSaver,
    double? initialTarget,
  }) : savedTarget = initialTarget;

  final Future<AdminDashboardMetrics> Function(int call)? result;
  final Future<void> Function(double?)? targetSaver;

  double? savedTarget;
  int loads = 0;

  @override
  Future<AdminDashboardMetrics> loadMetrics() {
    loads++;
    if (result != null) return result!(loads);
    return Future.value(
      AdminDashboardMetrics(
        todayOrders: 8,
        todayRevenue: 211.71,
        activeOrders: 4,
        totalOrders: 12,
        monthlyRevenueTarget: savedTarget,
      ),
    );
  }

  @override
  Future<void> saveRevenueTarget(double? value) async {
    if (targetSaver != null) return targetSaver!(value);
    savedTarget = value;
  }
}

class _FakeDashboardLiveFeed extends PostgresChangesFeed {
  _FakeDashboardLiveFeed()
    : super(tables: const [], channelPrefix: 'test-dashboard');

  void Function()? _onChanged;
  bool disposed = false;

  @override
  void start(void Function() onChanged) => _onChanged = onChanged;

  void publish() => _onChanged?.call();

  @override
  Future<void> dispose() async {
    disposed = true;
    _onChanged = null;
  }
}

void main() {
  test('dashboard watches scoped revisions for private metric sources', () {
    final tables = DashboardDependencies.liveTables
        .map((table) => '${table.schema}.${table.table}')
        .toSet();

    expect(tables, <String>{
      'orders.orders',
      'orders.dashboard_feed_revisions',
      'core.app_settings',
      'catalog.products',
      'core.branches',
    });
    expect(tables, isNot(contains('identity.profiles')));
    expect(tables, isNot(contains('orders.order_items')));
  });

  group('dashboard cubit', () {
    test('live events during a slow read share one follow-up', () async {
      final first = Completer<AdminDashboardMetrics>();
      final repository = _FakeDashboardRepository(
        result: (call) async => call == 1 ? await first.future : _metrics,
      );
      final feed = _FakeDashboardLiveFeed();
      final cubit = AdminDashboardCubit(repository: repository, liveFeed: feed);
      addTearDown(cubit.close);
      final loading = cubit.load();
      cubit.startLiveUpdates();
      for (var i = 0; i < 10; i++) {
        feed.publish();
      }
      first.complete(_metrics);
      await loading;
      await Future<void>.delayed(Duration.zero);
      expect(repository.loads, 2);
      expect(cubit.state.status, AdminDashboardStatus.ready);
    });

    test('load publishes what the database returned', () async {
      final cubit = AdminDashboardCubit(repository: _FakeDashboardRepository());

      await cubit.load();

      expect(cubit.state.status, AdminDashboardStatus.ready);
      expect(cubit.state.metrics.todayRevenue, 211.71);
      expect(cubit.state.errorMessage, isNull);
      await cubit.close();
    });

    test('a live order event reloads dashboard metrics', () async {
      final repository = _FakeDashboardRepository();
      final liveFeed = _FakeDashboardLiveFeed();
      final cubit = AdminDashboardCubit(
        repository: repository,
        liveFeed: liveFeed,
      );
      await cubit.load();
      cubit.startLiveUpdates();

      final refreshed = cubit.stream.firstWhere(
        (state) =>
            state.status == AdminDashboardStatus.ready && repository.loads == 2,
      );
      liveFeed.publish();
      await refreshed;

      expect(repository.loads, 2);
      await cubit.close();
      expect(liveFeed.disposed, isTrue);
    });

    test('hidden dashboards defer live reload until shown again', () async {
      final repository = _FakeDashboardRepository();
      final liveFeed = _FakeDashboardLiveFeed();
      final cubit = AdminDashboardCubit(
        repository: repository,
        liveFeed: liveFeed,
      );
      await cubit.load();
      cubit.setShown(false);
      cubit.startLiveUpdates();

      liveFeed.publish();
      await Future<void>.delayed(Duration.zero);
      expect(repository.loads, 1);

      final refreshed = cubit.stream.firstWhere(
        (state) =>
            state.status == AdminDashboardStatus.ready && repository.loads == 2,
      );
      cubit.setShown(true);
      await refreshed;

      expect(repository.loads, 2);
      await cubit.close();
    });

    test('a refused read becomes a failure the page can retry', () async {
      final cubit = AdminDashboardCubit(
        repository: _FakeDashboardRepository(
          result: (_) async => throw const PostgrestException(
            message: 'missing permission: orders.read',
            code: '42501',
          ),
        ),
      );

      await cubit.load();

      expect(cubit.state.status, AdminDashboardStatus.failure);
      expect(cubit.state.hasMetrics, isFalse);
      // السبب يصل بالعربية التي يقرأها الأدمن، ونصّ القاعدة يبقى في السجل.
      expect(cubit.state.errorMessage, S.errorNoPermission);
      expect(cubit.state.errorMessage, isNot(contains('orders.read')));
      await cubit.close();
    });

    test(
      'a second load replaces the numbers with what the base holds now',
      () async {
        final cubit = AdminDashboardCubit(
          repository: _FakeDashboardRepository(
            result: (call) async =>
                call == 1 ? _metrics : AdminDashboardMetrics.empty,
          ),
        );

        await cubit.load();
        await cubit.load();

        expect(cubit.state.metrics.totalOrders, 0);
        await cubit.close();
      },
    );

    test(
      'search and range change state without reading the base again',
      () async {
        final repository = _FakeDashboardRepository();
        final cubit = AdminDashboardCubit(repository: repository);

        await cubit.load();
        cubit.search('  Espresso ');
        cubit.setSalesRange(7);

        expect(cubit.state.query, 'espresso');
        expect(cubit.state.salesRangeDays, 7);
        expect(repository.loads, 1);
        await cubit.close();
      },
    );

    test(
      'a saved target is re-read from the base, not edited locally',
      () async {
        final repository = _FakeDashboardRepository(initialTarget: 1200);
        final cubit = AdminDashboardCubit(repository: repository);
        await cubit.load();

        final saved = await cubit.saveRevenueTarget(1500);

        expect(saved, isTrue);
        expect(repository.savedTarget, 1500);
        expect(cubit.state.targetStatus, AdminDashboardTargetStatus.idle);
        // الرقم المعروض جاء من قراءة ثانية للقاعدة، لا من تعديل الحالة المحلية.
        expect(cubit.state.metrics.monthlyRevenueTarget, 1500);
        expect(repository.loads, 2);
        await cubit.close();
      },
    );

    test(
      'a refused write reports itself and leaves the board on screen',
      () async {
        final cubit = AdminDashboardCubit(
          repository: _FakeDashboardRepository(
            targetSaver: (_) async => throw const PostgrestException(
              message: 'missing permission: settings.write',
              code: '42501',
            ),
          ),
        );
        await cubit.load();

        final saved = await cubit.saveRevenueTarget(900);

        expect(saved, isFalse);
        expect(cubit.state.targetStatus, AdminDashboardTargetStatus.failure);
        expect(cubit.state.targetError, S.errorNoPermission);
        expect(cubit.state.targetError, isNot(contains('settings.write')));
        expect(cubit.state.status, AdminDashboardStatus.ready);
        expect(cubit.state.metrics.totalOrders, 12);
        await cubit.close();
      },
    );
  });
}
