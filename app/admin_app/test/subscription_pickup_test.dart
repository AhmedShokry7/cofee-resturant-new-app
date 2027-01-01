import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/features/orders/presentation/manager/admin_order_cubit.dart';
import 'package:admin_app/features/orders/presentation/pages/order_page.dart';
import 'package:admin_app/features/orders/data/repositories/subscription_pickup_repository.dart';
import 'package:admin_app/features/orders/presentation/manager/subscription_pickup_cubit.dart';
import 'package:admin_app/features/orders/presentation/pages/subscription_pickup_queue.dart';

import 'golden_harness.dart';

final captureKey = GlobalKey();
Future<void> capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('PICKUP_CAPTURE')) return;
  await tester.runAsync(() async {
    final image =
        await (captureKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('../../.tmp/subreq24-admin-$name.png')
        .writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

Map<String, dynamic> row([String status = 'pending']) => {
  'id': 'request-1',
  'request_number': 'SUB-42',
  'branch_id': 'branch-1',
  'branch_name_ar': 'الفرع الأول',
  'branch_name_en': 'First branch',
  'status': status,
  'pickup_date': '2026-12-25',
  'quantity': 3,
  'customer_note': 'Less ice',
  'lines': [
    {'name_ar': 'لاتيه', 'name_en': 'Latte', 'quantity': 3},
  ],
};
Future<void> pumpQueue(
  WidgetTester tester,
  AdminSubscriptionPickupCubit cubit, {
  bool manage = true,
  bool arabic = false,
  double width = 390,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  AppLocale.instance.debugSet(
    arabic ? AppLanguage.arabic : AppLanguage.english,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: arabic ? ThemeClass.dark() : ThemeClass.light(),
      home: Directionality(
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
        child: RepaintBoundary(
          key: captureKey,
          child: Scaffold(
            body: BlocProvider.value(
              value: cubit,
              child: SubscriptionPickupQueue(canManage: manage),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadGoldenFonts);
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
  testWidgets('filtered pickup queue overlaps open count lookup', (
    tester,
  ) async {
    final cubit = AdminSubscriptionPickupCubit(
      repository: AdminSubscriptionPickupRepository(
        rpc: (_, body) async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          return [row('ready')];
        },
      ),
    );
    addTearDown(cubit.close);
    final start = tester.binding.clock.now();
    Duration? elapsed;
    final loading = cubit
        .setFilters(requestStatus: 'ready')
        .then((_) => elapsed = tester.binding.clock.now().difference(start));
    await tester.pump(const Duration(milliseconds: 170));
    await loading;
    expect(cubit.state.openCount, 1);
    expect(elapsed, const Duration(milliseconds: 80));
  });
  test(
    'RPC scopes list and sends only status/code, without monetary mutation',
    () async {
      final calls = <({String name, Map<String, dynamic> body})>[];
      final repo = AdminSubscriptionPickupRepository(
        rpc: (name, body) async {
          calls.add((name: name, body: body));
          return name.startsWith('staff_') ? [row()] : row('completed');
        },
      );
      await repo.list(branchId: 'branch-1', status: 'ready');
      await repo.update('request-1', 'completed', pickupCode: 'ABCD1234');
      expect(calls.first.name, 'staff_subscription_pickup_requests');
      expect(calls.first.body, {
        'p_branch_id': 'branch-1',
        'p_status': 'ready',
        'p_limit': 100,
      });
      expect(calls.last.name, 'update_subscription_pickup_request');
      expect(calls.last.body, {
        'p_request_id': 'request-1',
        'p_status': 'completed',
        'p_pickup_code': 'ABCD1234',
      });
    },
  );
  test(
    'late old filter result cannot replace new queue; refreshes coalesce',
    () async {
      final gate = Completer<dynamic>();
      var lists = 0;
      final cubit = AdminSubscriptionPickupCubit(
        repository: AdminSubscriptionPickupRepository(
          rpc: (_, body) async {
            if (lists++ == 0) return gate.future;
            expect(body['p_status'], anyOf('ready', isNull));
            return [row('ready')];
          },
        ),
      );
      addTearDown(cubit.close);
      final first = cubit.load();
      final second = cubit.setFilters(requestStatus: 'ready');
      gate.complete([row('pending')]);
      await Future.wait([first, second]);
      expect(cubit.state.items.single.status, 'ready');
      expect(lists, 3);
      expect(cubit.state.openCount, 1);
    },
  );
  test(
    'same request cannot update twice while busy; wrong code preserves ready',
    () async {
      final gate = Completer<dynamic>();
      var writes = 0;
      final cubit = AdminSubscriptionPickupCubit(
        repository: AdminSubscriptionPickupRepository(
          rpc: (name, _) async {
            if (name.startsWith('staff_')) return [row('ready')];
            writes++;
            return gate.future;
          },
        ),
      );
      addTearDown(cubit.close);
      await cubit.load();
      final request = cubit.state.items.single;
      final updating = cubit.update(request, 'completed', code: 'BADCODE1');
      expect(await cubit.update(request, 'completed', code: 'BADCODE1'), false);
      expect(writes, 1);
      gate.completeError(
        const PostgrestException(message: 'invalid pickup code', code: '23514'),
      );
      expect(await updating, false);
      expect(cubit.state.items.single.status, 'ready');
      expect(cubit.state.busy, isEmpty);
      expect(cubit.state.error, S.subscriptionPickupWrongCode);
    },
  );
  test('late response after close emits nothing', () async {
    final gate = Completer<dynamic>();
    final cubit = AdminSubscriptionPickupCubit(
      repository: AdminSubscriptionPickupRepository(rpc: (_, _) => gate.future),
    );
    final loading = cubit.load();
    await cubit.close();
    gate.complete([row()]);
    await loading;
    expect(cubit.isClosed, true);
  });
  testWidgets(
    'ready collection requires code, submits once, dialog disposes safely',
    (tester) async {
      var status = 'ready';
      final updates = <Map<String, dynamic>>[];
      final cubit = AdminSubscriptionPickupCubit(
        repository: AdminSubscriptionPickupRepository(
          rpc: (name, body) async {
            if (name.startsWith('staff_')) return [row(status)];
            updates.add(body);
            status = body['p_status'] as String;
            return row(status);
          },
        ),
      );
      addTearDown(cubit.close);
      await cubit.load();
      await pumpQueue(tester, cubit);
      await tester.tap(find.text(S.subscriptionPickupCollect));
      await tester.pumpAndSettle();
      expect(updates, isEmpty);
      final submit = find.byKey(
        const ValueKey('confirm-subscription-collection'),
      );
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.enterText(find.byType(TextField), '12345678');
      await tester.pump();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(updates.single['p_pickup_code'], '12345678');
      expect(cubit.state.items.single.status, 'completed');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'subscription pickups appear in the unified read-only orders queue',
    (tester) async {
      final normal = AdminOrderCubit();
      addTearDown(normal.close);
      final pickup = AdminSubscriptionPickupCubit(
        repository: AdminSubscriptionPickupRepository(
          rpc: (_, _) async => [row()],
        ),
      );
      addTearDown(pickup.close);
      await pickup.load();
      final search = AdminSearchController();
      addTearDown(search.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeClass.light(),
          home: Scaffold(
            body: OrderPage(
              searchController: search,
              cubit: normal,
              pickupCubit: pickup,
              canManage: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('#SUB-42'), findsOneWidget);
      expect(find.byType(TabBarView), findsNothing);
      expect(pickup.state.items.single.number, 'SUB-42');
      expect(tester.takeException(), isNull);
    },
  );
  for (final ar in [false, true]) {
    testWidgets(
      'read-only queue fits compact ${ar ? 'RTL' : 'LTR'} without write controls',
      (tester) async {
        final cubit = AdminSubscriptionPickupCubit(
          repository: AdminSubscriptionPickupRepository(
            rpc: (_, _) async => [row()],
          ),
        );
        addTearDown(cubit.close);
        await cubit.load();
        await pumpQueue(tester, cubit, manage: false, arabic: ar, width: 320);
        expect(find.text('SUB-42'), findsOneWidget);
        expect(find.byType(FilledButton), findsNothing);
        expect(tester.takeException(), isNull);
        await capture(tester, ar ? 'ar-dark-narrow' : 'en-light-narrow');
      },
    );
  }
}
