import 'dart:convert';

import 'package:admin_app/features/branches/data/repositories/admin_branch_repository.dart';
import 'package:admin_app/features/catalog/data/repositories/admin_product_repository.dart';
import 'package:admin_app/features/delivery/data/delivery_repository.dart';
import 'package:admin_app/features/inventory/data/repositories/admin_inventory_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class _JsonRpcClient extends http.BaseClient {
  _JsonRpcClient(this.payload);

  final Object? payload;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(jsonEncode(payload))),
      200,
      headers: const {'content-type': 'application/json'},
      request: request,
    );
  }
}

SupabaseClient _client(Object? payload) => SupabaseClient(
  'https://example.supabase.co',
  'test-publishable-key',
  httpClient: _JsonRpcClient(payload),
);

void main() {
  test(
    'catalog RPC rejects a response with the wrong top-level shape',
    () async {
      final client = _client(<dynamic>[]);
      addTearDown(client.dispose);

      await expectLater(
        AdminProductRepository(client).loadCatalog(),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test('catalog RPC rejects a missing total instead of deriving one', () async {
    final client = _client(<String, dynamic>{
      'products': <dynamic>[],
      'categories': <dynamic>[],
      'branch_id': null,
    });
    addTearDown(client.dispose);

    await expectLater(
      AdminProductRepository(client).loadCatalog(),
      throwsA(isA<FormatException>()),
    );
  });

  test(
    'catalog RPC rejects a product row missing its stock quantity',
    () async {
      final client = _client(<String, dynamic>{
        'products': <Object?>[
          <String, dynamic>{
            'id': 'product-1',
            'name_ar': 'قهوة',
            'name_en': 'Coffee',
            'base_price': 12,
            'is_featured': false,
            'is_active': true,
          },
        ],
        'categories': <dynamic>[],
        'branch_id': null,
        'total': 1,
      });
      addTearDown(client.dispose);

      await expectLater(
        AdminProductRepository(client).loadCatalog(),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test('branch RPCs reject malformed rows and metrics', () async {
    final listClient = _client(<dynamic>[null]);
    addTearDown(listClient.dispose);
    await expectLater(
      AdminBranchRepository(listClient).loadBranches(),
      throwsA(isA<FormatException>()),
    );

    final rowClient = _client(<Object?>[
      <String, dynamic>{
        'id': 'branch-1',
        'code': 'ONE',
        'name_ar': 'فرع',
        'name_en': 'Branch',
        'address': 'Address',
        'is_active': true,
        'staff_count': 0,
        'zone_count': 0,
      },
    ]);
    addTearDown(rowClient.dispose);
    await expectLater(
      AdminBranchRepository(rowClient).loadBranches(),
      throwsA(isA<FormatException>()),
    );

    final metricsClient = _client(<String, dynamic>{});
    addTearDown(metricsClient.dispose);
    await expectLater(
      AdminBranchRepository(metricsClient).loadMetrics(),
      throwsA(isA<FormatException>()),
    );
  });

  test(
    'inventory RPCs reject missing rows, totals, filters, and metrics',
    () async {
      final pageClient = _client(<String, dynamic>{'rows': <dynamic>[]});
      addTearDown(pageClient.dispose);
      await expectLater(
        AdminInventoryRepository(pageClient).loadPage(),
        throwsA(isA<FormatException>()),
      );

      final filtersClient = _client(<String, dynamic>{
        'branches': <dynamic>[],
        'categories': null,
      });
      addTearDown(filtersClient.dispose);
      await expectLater(
        AdminInventoryRepository(filtersClient).loadFilters(),
        throwsA(isA<FormatException>()),
      );

      final metricsClient = _client(<String, dynamic>{});
      addTearDown(metricsClient.dispose);
      await expectLater(
        AdminInventoryRepository(metricsClient).loadMetrics(),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test('movement RPC rejects missing headline values', () async {
    final client = _client(<String, dynamic>{});
    addTearDown(client.dispose);

    await expectLater(
      AdminInventoryRepository(client).loadMovementMetrics(),
      throwsA(isA<FormatException>()),
    );
  });

  test('delivery center rejects missing or malformed response sections', () async {
    final missingSections = _client(<String, dynamic>{'orders': <dynamic>[]});
    addTearDown(missingSections.dispose);
    await expectLater(
      DeliveryRepository(missingSections).load(),
      throwsA(isA<FormatException>()),
    );

    final malformedOrder = _client(<String, dynamic>{
      'orders': <Object?>[null],
      'representatives': <dynamic>[],
      'settings': <dynamic>[],
    });
    addTearDown(malformedOrder.dispose);
    await expectLater(
      DeliveryRepository(malformedOrder).load(),
      throwsA(isA<FormatException>()),
    );
  });

  test('delivery center rejects missing financial and workload values', () async {
    final invalidOrder = _client(<String, dynamic>{
      'orders': <Object?>[
        <String, dynamic>{
          'id': 'order-1',
          'order_number': 'N-1',
          'branch_id': 'branch-1',
          'status': 'ready',
          'payment_status': 'paid',
          'cash_due': 0,
          'verified_paid': 4,
          'verified_refunded': 0,
        },
      ],
      'representatives': <dynamic>[],
      'settings': <dynamic>[],
    });
    addTearDown(invalidOrder.dispose);
    await expectLater(
      DeliveryRepository(invalidOrder).load(),
      throwsA(isA<FormatException>()),
    );

    final invalidRepresentative = _client(<String, dynamic>{
      'orders': <dynamic>[],
      'representatives': <Object?>[
        <String, dynamic>{
          'id': 'representative-1',
          'staff_id': 'staff-1',
          'branch_id': 'branch-1',
          'active': true,
          'availability': 'online',
          'capacity': 4,
          'workload': null,
        },
      ],
      'settings': <dynamic>[],
    });
    addTearDown(invalidRepresentative.dispose);
    await expectLater(
      DeliveryRepository(invalidRepresentative).load(),
      throwsA(isA<FormatException>()),
    );

    final invalidCandidate = _client(<Object?>[
      <String, dynamic>{
        'staff_id': 'staff-1',
        'branch_id': 'branch-1',
        'is_representative': 'false',
      },
    ]);
    addTearDown(invalidCandidate.dispose);
    await expectLater(
      DeliveryRepository(invalidCandidate).candidates(),
      throwsA(isA<FormatException>()),
    );
  });

  test('delivery center accepts valid empty result sets', () async {
    final client = _client(<String, dynamic>{
      'orders': <dynamic>[],
      'representatives': <dynamic>[],
      'settings': <dynamic>[],
    });
    addTearDown(client.dispose);

    final result = await DeliveryRepository(client).load();
    expect(result.orders, isEmpty);
    expect(result.representatives, isEmpty);
    expect(result.settings, isEmpty);
  });
}
