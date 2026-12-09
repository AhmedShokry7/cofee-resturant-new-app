import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/marketing/data/marketing_event_recorder.dart';

void main() {
  test('records authenticated events with a canonical UUID and safe payload', () async {
    String? method;
    Map<String, dynamic>? parameters;
    final recorder = SupabaseMarketingEventRecorder(
      isAuthenticated: () => true,
      eventIdFactory: () => '00112233445566778899aabbccddeeff',
      rpc: (name, params) async {
        method = name;
        parameters = params;
      },
    );

    await recorder.record(
      eventType: 'product_viewed',
      branchId: 'branch-1',
      properties: {
        'product_id': 'product-1',
        List<String>.filled(65, 'x').join(): 'discarded key',
      },
    );

    expect(method, 'record_customer_event');
    expect(parameters?['p_event_type'], 'product_viewed');
    expect(parameters?['p_branch_id'], 'branch-1');
    expect(
      parameters?['p_event_id'],
      matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')),
    );
    expect(parameters?['p_properties'], {'product_id': 'product-1'});
    expect(parameters?['p_occurred_at'], isA<String>());
  });

  test('does not call the backend for a signed-out customer', () async {
    var calls = 0;
    final recorder = SupabaseMarketingEventRecorder(
      isAuthenticated: () => false,
      rpc: (_, __) async => calls++,
    );

    await recorder.record(eventType: 'app_opened');

    expect(calls, 0);
  });

  test('read-only profiling suppresses startup and activity event writes', () async {
    var calls = 0;
    final recorder = SupabaseMarketingEventRecorder(
      enabled: false,
      isAuthenticated: () => true,
      rpc: (_, __) async => calls++,
    );

    await recorder.record(eventType: 'app_opened');
    await recorder.record(eventType: 'product_viewed');

    expect(calls, 0);
  });

  test('swallows transport errors so tracking cannot interrupt shopping', () async {
    final recorder = SupabaseMarketingEventRecorder(
      isAuthenticated: () => true,
      rpc: (_, __) async => throw StateError('offline'),
    );

    await expectLater(
      recorder.record(eventType: 'product_added_to_cart'),
      completes,
    );
  });
}
