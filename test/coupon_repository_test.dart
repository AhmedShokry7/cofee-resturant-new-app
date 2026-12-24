import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:new_coffee/core/services/supabase_service.dart';

import 'package:new_coffee/features/coupon/data/repositories/coupon_repository.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Coupons are server-validated. There is no seeded offline list: any attempt
/// to read or validate coupons without a Supabase backend must fail closed with
/// a [StateError]. Client-side guards (empty code) still surface errors early.
void main() {
  tearDown(() => SupabaseService.debugSetClient(null));

  test('empty coupon code throws an ArgumentError', () async {
    const repository = CouponRepositoryImpl();
    await expectLater(
      repository.validate(code: '   ', subtotal: 50),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('active coupons require a configured backend', () async {
    const repository = CouponRepositoryImpl();
    await expectLater(repository.activeCoupons(), throwsA(isA<StateError>()));
  });

  test('coupon validation requires a configured backend', () async {
    const repository = CouponRepositoryImpl();
    await expectLater(
      repository.validate(code: 'WELCOME200', subtotal: 50),
      throwsA(isA<StateError>()),
    );
  });

  test(
    'cart coupon uses its database quota without an Edge dependency',
    () async {
      var edgeCalls = 0;
      final edgeClient = SupabaseClient(
        'https://rate-limit.test',
        'anon-key',
        httpClient: MockClient((request) async {
          edgeCalls++;
          return http.Response(
            jsonEncode({'error': 'temporarily unavailable'}),
            503,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      var rpcCalls = 0;
      final rpcClient = SupabaseClient(
        'https://coupon.test',
        'anon-key',
        httpClient: MockClient((request) async {
          rpcCalls++;
          expect(request.url.path, '/rest/v1/rpc/validate_coupon_for_cart');
          expect(jsonDecode(request.body)['p_expected_cart_revision'], 4);
          return http.Response(
            jsonEncode([
              {
                'coupon_id': 'coupon-1',
                'code': 'SAVE10',
                'discount': 10,
                'message': 'Applied',
                'cart_subtotal': 100,
                'reason_code': 'applied',
                'cart_revision': 4,
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      SupabaseService.debugSetClient(edgeClient);
      addTearDown(edgeClient.dispose);
      addTearDown(rpcClient.dispose);
      final repository = CouponRepositoryImpl(client: rpcClient);

      final validated = await repository.validateForCart(
        code: 'SAVE10',
        subtotal: 100,
        branchId: 'branch-1',
        lines: const [PlaceOrderLine(productId: 'product-1', quantity: 1)],
        expectedCartRevision: 4,
      );
      expect(validated.discount, 10);
      expect(validated.cartRevision, 4);
      expect(rpcCalls, 1);
      expect(edgeCalls, 0);
    },
  );

  test('database quota rejection is propagated without retry', () async {
    var calls = 0;
    final client = SupabaseClient(
      'https://coupon.test',
      'anon-key',
      httpClient: MockClient((request) async {
        calls++;
        return http.Response(
          jsonEncode({
            'code': 'P0001',
            'message': 'coupon_validation rate limit exceeded',
          }),
          429,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    await expectLater(
      CouponRepositoryImpl(client: client).validateForCart(
        code: 'SAVE',
        subtotal: 10,
        branchId: 'branch',
        lines: const [],
        expectedCartRevision: 4,
      ),
      throwsA(isA<PostgrestException>()),
    );
    expect(calls, 1);
  });

  test(
    'HTTP 409 preserves the cart conflict code and returns after one request',
    () async {
      var calls = 0;
      final client = SupabaseClient(
        'https://coupon.test',
        'anon-key',
        httpClient: MockClient((request) async {
          calls++;
          return http.Response(
            jsonEncode({
              'code': '40001',
              'message': 'cart_revision_conflict',
              'details': 'expected_revision=4 actual_revision=5',
              'hint': null,
            }),
            409,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      await expectLater(
        CouponRepositoryImpl(client: client).validateForCart(
          code: 'SAVE',
          subtotal: 10,
          branchId: 'branch',
          lines: const [],
          expectedCartRevision: 4,
        ),
        throwsA(
          isA<PostgrestException>()
              .having((e) => e.code, 'code', '40001')
              .having((e) => e.message, 'message', 'cart_revision_conflict'),
        ),
      );
      expect(calls, 1);
    },
  );

  test(
    'a timed-out validation does not queue another cart-lock request',
    () async {
      var calls = 0;
      final gate = Completer<http.Response>();
      final client = SupabaseClient(
        'https://coupon.test',
        'anon-key',
        httpClient: MockClient((request) {
          calls++;
          return gate.future;
        }),
      );
      addTearDown(client.dispose);
      await expectLater(
        CouponRepositoryImpl(
          client: client,
          requestTimeout: const Duration(milliseconds: 20),
        ).validateForCart(
          code: 'SAVE',
          subtotal: 10,
          branchId: 'branch',
          lines: const [],
          expectedCartRevision: 4,
        ),
        throwsA(isA<TimeoutException>()),
      );
      gate.complete(
        http.Response(
          '[]',
          200,
          headers: {'content-type': 'application/json'},
          request: http.Request(
            'POST',
            Uri.parse(
              'https://coupon.test/rest/v1/rpc/validate_coupon_for_cart',
            ),
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(calls, 1);
    },
  );
}
