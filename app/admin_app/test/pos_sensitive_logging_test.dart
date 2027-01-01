import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/features/pos/data/repositories/admin_pos_repository.dart';
import 'package:admin_app/features/pos/domain/entities/pos_shift.dart';

void main() {
  test('POS order logs omit customer, order, and payment details', () async {
    const branchId = 'branch-private-1001';
    const tableId = 'table-private-2002';
    const paymentMethodId = 'method-private-3003';
    const idempotencyKey = 'idem-private-4004';
    const customerId = 'customer-private-5005';
    const orderNumber = 'receipt-private-6006';
    final lines = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
    addTearDown(() => debugPrint = originalDebugPrint);

    final client = SupabaseClient(
      'https://pos.test',
      'publishable-test-key',
      httpClient: MockClient((request) async {
        expect(
          request.url.path,
          endsWith('/admin_pos_place_table_order_for_egs'),
        );
        expect(request.body, contains('pos-device-safe-id'));
        return http.Response(
          jsonEncode(<String, Object?>{
            'order_id': 'order-private-7007',
            'order_number': orderNumber,
            'grand_total': 1234.56,
            'reused': false,
          }),
          200,
          request: request,
          headers: const {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(client.dispose);

    final result =
        await AdminPosRepository(
          client,
          () async => 'pos-device-safe-id',
        ).placeOrder(
          branchId: branchId,
          lines: const <Map<String, Object?>>[
            {'product_id': 'product-private-8008', 'quantity': 2},
          ],
          fulfillmentType: 'table',
          paymentMethodId: paymentMethodId,
          idempotencyKey: idempotencyKey,
          tableId: tableId,
          customerId: customerId,
          note: 'private customer note',
        );

    expect(result.orderNumber, orderNumber);
    expect(result.grandTotal, 1234.56);
    final logOutput = lines.join('\n');
    for (final sensitiveValue in <String>[
      branchId,
      tableId,
      paymentMethodId,
      idempotencyKey,
      customerId,
      orderNumber,
      '1234.56',
      'product-private-8008',
      'private customer note',
    ]) {
      expect(logOutput, isNot(contains(sensitiveValue)));
    }
    expect(logOutput, contains('placeOrder started'));
    expect(logOutput, contains('placeOrder completed'));
  });

  test('cash-shift logs omit shift identifiers and drawer amounts', () async {
    const shiftId = 'shift-private-9009';
    const branchId = 'branch-private-1010';
    const amount = 987.65;
    const reason = 'private drawer explanation';
    final lines = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
    addTearDown(() => debugPrint = originalDebugPrint);

    final client = SupabaseClient(
      'https://pos.test',
      'publishable-test-key',
      httpClient: MockClient((request) async {
        expect(request.url.path, endsWith('/admin_pos_record_cash_movement'));
        return http.Response(
          jsonEncode(<String, Object?>{
            'id': shiftId,
            'branch_id': branchId,
            'opening_float': 250.0,
            'cash_sales': 1000.0,
            'cash_in': 0.0,
            'cash_out': amount,
            'expected_cash': 262.35,
          }),
          200,
          request: request,
          headers: const {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(client.dispose);

    final shift = await AdminPosRepository(client).recordCashMovement(
      shiftId: shiftId,
      kind: PosCashMovementKind.cashOut,
      amount: amount,
      reason: reason,
    );

    expect(shift.id, shiftId);
    expect(shift.expectedCash, 262.35);
    final logOutput = lines.join('\n');
    for (final sensitiveValue in <String>[
      shiftId,
      branchId,
      '$amount',
      reason,
      '250.0',
      '1000.0',
      '262.35',
    ]) {
      expect(logOutput, isNot(contains(sensitiveValue)));
    }
    expect(logOutput, contains('recordCashMovement completed'));
  });
}
