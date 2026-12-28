import 'dart:async';
import 'dart:convert';

import 'package:admin_app/features/orders/data/repositories/admin_order_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('starts pickup schedules while the order read is still pending', () async {
    final orders = Completer<http.Response>();
    final schedules = Completer<http.Response>();
    final requests = <String, http.Request>{};
    final client = SupabaseClient(
      'https://example.invalid',
      'test-key',
      httpClient: MockClient((request) {
        final name = request.url.pathSegments.last;
        requests[name] = request;
        return name == 'admin_orders' ? orders.future : schedules.future;
      }),
    );
    addTearDown(client.dispose);
    final pending = AdminOrderRepository(client).loadOrders();
    await Future<void>.delayed(Duration.zero);
    // Unblock both reads even on failure so a regression cannot hang the suite.
    final startedTogether = requests.length == 2;
    orders.complete(
      http.Response(
        '[]',
        200,
        request: requests['admin_orders'],
        headers: {'content-type': 'application/json'},
      ),
    );
    await Future<void>.delayed(Duration.zero);
    schedules.complete(
      http.Response(
        '{}',
        200,
        request: requests['admin_order_pickup_schedules'],
        headers: {'content-type': 'application/json'},
      ),
    );
    expect(await pending, isEmpty);
    expect(startedTogether, isTrue);
  });

  test(
    'schedule failure preserves orders; order failure still propagates',
    () async {
      for (final failed in ['admin_order_pickup_schedules', 'admin_orders']) {
        final client = SupabaseClient(
          'https://example.invalid',
          'test-key',
          httpClient: MockClient((request) async {
            final name = request.url.pathSegments.last;
            return http.Response(
              name == failed
                  ? '{"message":"synthetic failure","code":"42501"}'
                  : (name == 'admin_orders' ? '[]' : '{}'),
              name == failed ? 403 : 200,
              request: request,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
        addTearDown(client.dispose);
        final pending = AdminOrderRepository(client).loadOrders();
        if (failed == 'admin_orders') {
          await expectLater(pending, throwsA(isA<PostgrestException>()));
        } else {
          expect(await pending, isEmpty);
        }
      }
    },
  );

  test('records the independent order read critical path', () async {
    final started = <String>[];
    final completed = <String>[];
    final client = SupabaseClient(
      'https://example.invalid',
      'test-key',
      httpClient: MockClient((request) async {
        final name = request.url.pathSegments.last;
        started.add(name);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        completed.add(name);
        return http.Response(
          jsonEncode(name == 'admin_orders' ? [] : {}),
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(client.dispose);
    final watch = Stopwatch()..start();
    await AdminOrderRepository(client).loadOrders();
    watch.stop();
    expect(started.toSet(), {'admin_orders', 'admin_order_pickup_schedules'});
    expect(completed.length, 2);
    // Diagnostic only: correctness below uses controlled completers, not time.
    // ignore: avoid_print
    print('ORDER_READ_SYNTHETIC_MS=${watch.elapsedMicroseconds / 1000}');
  });
}
