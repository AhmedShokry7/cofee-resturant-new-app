import 'dart:convert';

import 'package:admin_app/features/delivery/data/delivery_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class _JsonRpcClient extends http.BaseClient {
  _JsonRpcClient(this.payload);

  final Object? payload;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(
        Stream<List<int>>.value(utf8.encode(jsonEncode(payload))),
        200,
        headers: const {'content-type': 'application/json'},
        request: request,
      );
}

SupabaseClient _client(Object? payload) => SupabaseClient(
  'https://example.supabase.co',
  'test-publishable-key',
  httpClient: _JsonRpcClient(payload),
);

void main() {
  test('delivery assignment rejects a response without ok=true', () async {
    final client = _client({'success': true});
    addTearDown(client.dispose);

    await expectLater(
      DeliveryRepository(client).assign('order-1', 'staff-1'),
      throwsA(isA<FormatException>()),
    );
  });

  test(
    'representative save requires the server returned representative id',
    () async {
      final client = _client({'ok': true});
      addTearDown(client.dispose);

      await expectLater(
        DeliveryRepository(client).saveRepresentative(
          branchId: 'branch-1',
          staffId: 'staff-1',
          active: true,
          availability: 'available',
          capacity: 3,
        ),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test('cash collection validates the authoritative receipt values', () async {
    final client = _client({
      'ok': true,
      'collection_id': 'collection-1',
      'status': 'collected',
      'expected_amount': 45.5,
      'collected_amount': 45.5,
    });
    addTearDown(client.dispose);

    final result = await DeliveryRepository(client)
        .confirmCashCollection('order-1', collectedAmount: 45.5);

    expect(result['collection_id'], 'collection-1');
  });

  test(
    'cash collection rejects malformed or contradictory receipt outcomes',
    () async {
      for (final payload in <Object?>[
        {'ok': true, 'collection_id': 'collection-1', 'status': 'collected'},
        {
          'ok': true,
          'collection_id': 'collection-1',
          'status': 'short',
          'expected_amount': 50,
          'collected_amount': 45,
        },
        {
          'ok': true,
          'collection_id': 'collection-1',
          'status': 'collected',
          'expected_amount': 45.5,
          'collected_amount': 40,
        },
      ]) {
        final client = _client(payload);
        addTearDown(client.dispose);
        await expectLater(
          DeliveryRepository(client)
              .confirmCashCollection('order-1', collectedAmount: 45.5),
          throwsA(isA<FormatException>()),
        );
      }
    },
  );

  test(
    'an exact repeated cash receipt is accepted as idempotent success',
    () async {
      final client = _client({
        'ok': true,
        'duplicate': true,
        'collection_id': 'collection-1',
        'status': 'collected',
      });
      addTearDown(client.dispose);

      final result = await DeliveryRepository(client)
          .confirmCashCollection('order-1', collectedAmount: 45.5);

      expect(result['duplicate'], isTrue);
    },
  );
}
