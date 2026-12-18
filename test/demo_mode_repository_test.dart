import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:new_coffee/features/auth/data/repositories/demo_mode_repository.dart';
import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('Demo Mode requires the current account authorization flag', () async {
    var response = <String, dynamic>{
      'mode': 'email_first',
      'version': 3,
      'demo': {'enabled': true, 'authorized': true},
    };
    final client = SupabaseClient(
      'https://demo-test.supabase.co',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        expect(request.url.path, endsWith('/rpc/customer_verification_policy'));
        return http.Response(jsonEncode(response), 200, request: request);
      }),
    );
    final repository = DemoModeRepository(client: client);

    expect(await repository.isCurrentCustomerAuthorized(), isTrue);
    response = {
      'mode': 'email_first',
      'version': 4,
      'demo': {'enabled': true, 'authorized': false},
    };
    expect(await repository.isCurrentCustomerAuthorized(), isFalse);
    response = {
      'mode': 'email_first',
      'version': 5,
      'demo': {'enabled': true},
    };
    expect(await repository.isCurrentCustomerAuthorized(), isFalse);
    await client.dispose();
  });

  test('demo payment options are available without payment configuration', () {
    const cod = PaymentMethodModel(
      id: 'demo-cash',
      label: 'Cash simulation',
      code: 'demo_cash',
    );
    const sandbox = PaymentMethodModel(
      id: 'demo-sandbox',
      label: 'Sandbox simulation',
      code: 'demo_sandbox',
      isOnline: true,
    );

    expect(cod.canStartNewPayment, isTrue);
    expect(sandbox.canStartNewPayment, isTrue);
    expect(sandbox.isCardMethod, isFalse);
  });

  test(
    'demo workflow requires an explicit simulated server response',
    () async {
      Map<String, dynamic>? submitted;
      final client = SupabaseClient(
        'https://demo-test.supabase.co',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          expect(
            request.url.path,
            endsWith('/rpc/create_demo_customer_workflow'),
          );
          submitted = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'demo': true,
              'workflow_id': '00000000-0000-4000-8000-000000000001',
              'reference': 'DEMO-TEST',
              'status': 'simulated',
            }),
            200,
            request: request,
          );
        }),
      );
      final result = await DemoModeRepository(client: client).createWorkflow(
        workflowType: 'checkout',
        payload: {'payment_method': 'sandbox_online'},
        idempotencyKey: 'test-demo-key',
      );

      expect(result['status'], 'simulated');
      expect(submitted?['p_workflow_type'], 'checkout');
      expect(submitted?['p_idempotency_key'], 'test-demo-key');
      expect(submitted?['p_payload'], {'payment_method': 'sandbox_online'});
      await client.dispose();
    },
  );
}
