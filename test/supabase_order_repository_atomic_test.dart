import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';
import 'package:new_coffee/features/orders/data/repositories/supabase_order_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late SupabaseClient client;
  late SupabaseClient rateLimitClient;

  setUp(() {
    client = SupabaseClient('http://localhost:54321', 'test-key');
    rateLimitClient = SupabaseClient(
      'https://rate-limit.test',
      'anon-key',
      httpClient: MockClient(
        (request) async => http.Response(
          jsonEncode({'allowed': true}),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        ),
      ),
    );
    SupabaseService.debugSetClient(rateLimitClient);
  });
  tearDown(() {
    SupabaseService.debugSetClient(null);
    client.dispose();
    rateLimitClient.dispose();
  });

  test(
    'unversioned order placement is rejected before a network call',
    () async {
      var calls = 0;
      final repository = SupabaseOrdersRepository(
        client: client,
        rpc: (name, params) async {
          calls++;
          fail('Unexpected unversioned RPC $name: $params');
        },
        userIdProvider: () => 'user-1',
      );

      await expectLater(
        repository.placeOrder(
          branchId: 'branch-1',
          lines: const [],
          idempotencyKey: 'attempt-1',
        ),
        throwsStateError,
      );
      expect(calls, 0);
    },
  );

  test('checkout quote requires and sends the cart revision', () async {
    late String method;
    late Map<String, dynamic> params;
    final repository = SupabaseOrdersRepository(
      client: client,
      rpc: (name, sent) async {
        method = name;
        params = sent;
        return [
          {
            'subtotal': 20,
            'discount_total': 0,
            'delivery_fee': 0,
            'tax_total': 3,
            'grand_total': 23,
            'currency_code': 'SAR',
            'product_discount_total': 0,
            'cart_revision': 8,
          },
        ];
      },
      userIdProvider: () => 'user-1',
    );

    final quote = await repository.quoteCheckout(
      branchId: 'branch-1',
      lines: const [],
      fulfillmentType: 'pickup',
      expectedCartRevision: 8,
    );

    expect(method, 'quote_checkout');
    expect(params['p_expected_cart_revision'], 8);
    expect(quote.cartRevision, 8);
  });

  test(
    'order placement sends revision without an unsupported pickup argument',
    () async {
      late String method;
      late Map<String, dynamic> params;
      final repository = SupabaseOrdersRepository(
        client: client,
        rpc: (name, sent) async {
          method = name;
          params = sent;
          return [
            {
              'order_id': 'order-1',
              'order_number': 'ORD-1',
              'subtotal': 20,
              'discount_total': 0,
              'delivery_fee': 0,
              'tax_total': 0,
              'grand_total': 20,
              'points_earned': 2,
              'reused_existing_order': false,
              'product_discount_total': 0,
            },
          ];
        },
        userIdProvider: () => 'user-1',
      );

      await repository.placeOrderWithQuote(
        branchId: 'branch-1',
        lines: const [PlaceOrderLine(productId: 'product-1', quantity: 1)],
        idempotencyKey: 'attempt-1',
        expectedTotal: 20,
        expectedCartRevision: 8,
        paymentMethodCode: 'cash',
      );

      expect(method, 'place_order_with_quote');
      expect(params['p_expected_cart_revision'], 8);
      expect(params['p_payment_method_code'], 'cash');
      expect(params.containsKey('p_scheduled_pickup_at'), isFalse);
    },
  );

  test(
    'order placement fails closed when the rate-limit service is unavailable',
    () async {
      final edgeClient = SupabaseClient(
        'https://rate-limit.test',
        'anon-key',
        httpClient: MockClient(
          (request) async => http.Response(
            jsonEncode({'error': 'temporarily unavailable'}),
            503,
            headers: {'content-type': 'application/json'},
            request: request,
          ),
        ),
      );
      SupabaseService.debugSetClient(edgeClient);
      addTearDown(() {
        SupabaseService.debugSetClient(null);
        edgeClient.dispose();
      });

      var rpcCalls = 0;
      final repository = SupabaseOrdersRepository(
        client: client,
        rpc: (name, params) async {
          rpcCalls++;
          expect(name, 'place_order_with_quote');
          return [
            {
              'order_id': 'order-1',
              'order_number': 'ORD-1',
              'subtotal': 20,
              'discount_total': 0,
              'delivery_fee': 0,
              'tax_total': 0,
              'grand_total': 20,
              'points_earned': 0,
              'reused_existing_order': false,
              'product_discount_total': 0,
            },
          ];
        },
        userIdProvider: () => 'user-1',
      );

      await expectLater(
        repository.placeOrderWithQuote(
          branchId: 'branch-1',
          lines: const [PlaceOrderLine(productId: 'product-1', quantity: 1)],
          idempotencyKey: 'attempt-edge-outage',
          expectedTotal: 20,
          expectedCartRevision: 8,
          paymentMethodCode: 'cash',
        ),
        throwsStateError,
      );

      expect(rpcCalls, 0);
    },
  );

  test('an explicit rate-limit denial still prevents the order RPC', () async {
    final edgeClient = SupabaseClient(
      'https://rate-limit.test',
      'anon-key',
      httpClient: MockClient(
        (request) async => http.Response(
          jsonEncode({'error': 'Too many requests'}),
          429,
          headers: {'content-type': 'application/json'},
          request: request,
        ),
      ),
    );
    SupabaseService.debugSetClient(edgeClient);
    addTearDown(() {
      SupabaseService.debugSetClient(null);
      edgeClient.dispose();
    });

    var rpcCalls = 0;
    final repository = SupabaseOrdersRepository(
      client: client,
      rpc: (name, params) async {
        rpcCalls++;
        return const [];
      },
      userIdProvider: () => 'user-1',
    );

    await expectLater(
      repository.placeOrderWithQuote(
        branchId: 'branch-1',
        lines: const [PlaceOrderLine(productId: 'product-1', quantity: 1)],
        idempotencyKey: 'attempt-rate-limited',
        expectedTotal: 20,
        expectedCartRevision: 8,
        paymentMethodCode: 'cash',
      ),
      throwsStateError,
    );
    expect(rpcCalls, 0);
  });

  test('scheduled checkout uses the revision-aware schedule RPC', () async {
    late String method;
    late Map<String, dynamic> params;
    final repository = SupabaseOrdersRepository(
      client: client,
      rpc: (name, sent) async {
        method = name;
        params = sent;
        return [
          {
            'order_id': 'order-1',
            'order_number': 'ORD-1',
            'subtotal': 20,
            'discount_total': 0,
            'delivery_fee': 0,
            'tax_total': 0,
            'grand_total': 20,
            'points_earned': 2,
            'reused_existing_order': false,
            'product_discount_total': 0,
          },
        ];
      },
      userIdProvider: () => 'user-1',
    );

    await repository.placeOrderWithQuote(
      branchId: 'branch-1',
      lines: const [PlaceOrderLine(productId: 'product-1', quantity: 1)],
      idempotencyKey: 'attempt-2',
      expectedTotal: 20,
      expectedCartRevision: 8,
      paymentMethodCode: 'cash',
      scheduledPickupAt: DateTime.utc(2027, 1, 2, 12),
    );

    expect(method, 'place_order_with_pickup_schedule');
    expect(params['p_expected_cart_revision'], 8);
    expect(params['p_payment_method_code'], 'cash');
    expect(params['p_scheduled_pickup_at'], '2027-01-02T12:00:00.000Z');
  });
}
