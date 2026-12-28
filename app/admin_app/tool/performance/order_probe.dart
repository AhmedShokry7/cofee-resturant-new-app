import 'dart:convert';
import 'dart:io';

import 'package:admin_app/features/orders/data/repositories/admin_order_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Standalone profile/release entrypoint. Never initializes the app or contacts
// Supabase. The synthetic transport isolates repository critical-path latency.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: Text('Running isolated order read benchmark')),
    ),
  );
  final client = SupabaseClient(
    'https://example.invalid',
    'test-key',
    httpClient: MockClient((request) async {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      return http.Response(
        request.url.pathSegments.last == 'admin_orders' ? '[]' : '{}',
        200,
        request: request,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
  final repository = AdminOrderRepository(client);
  for (var i = 0; i < 5; i++) {
    await repository.loadOrders();
  }
  final samples = <double>[];
  for (var i = 0; i < 100; i++) {
    final watch = Stopwatch()..start();
    await repository.loadOrders();
    samples.add(watch.elapsedMicroseconds / 1000);
  }
  await client.dispose();
  final sorted = [...samples]..sort();
  // Only numeric synthetic measurements are logged; no request URLs/headers.
  // ignore: avoid_print
  print(
    'ORDER_PERF ${jsonEncode({'mode': const bool.fromEnvironment('dart.vm.profile') ? 'profile' : 'other', 'runtime': Platform.version, 'samples': 100, 'warmups': 5, 'transport': 'MockClient; independent 40ms responses; empty orders; no network', 'p50Ms': sorted[49], 'p95Ms': sorted[94], 'p99Ms': sorted[98], 'rawMs': samples})}',
  );
}
