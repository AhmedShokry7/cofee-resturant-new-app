import 'dart:convert';

import 'package:admin_app/features/orders/data/repositories/admin_order_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'refund preview and allocation use the authenticated RPC contracts',
    () async {
      final calls = <Map<String, dynamic>>[];
      final client = SupabaseClient(
        'https://fixture.supabase.co',
        'fixture-anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          expect(request.method, 'POST');
          calls.add({
            'path': request.url.path,
            'body': jsonDecode(request.body),
          });
          return http.Response(
            jsonEncode(
              calls.length == 1
                  ? {'compatibility': 'snapshot_v1', 'lines': []}
                  : calls.length == 2
                  ? {
                      'decision': 'pending',
                      'review_id': 'review-fixture',
                      'amount_minor': 450,
                    }
                  : {'status': 'complete'},
            ),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);

      final repository = AdminOrderRepository(client);
      final preview = await repository.previewMoyasarRefundAllocation(
        'order-fixture',
      );
      final result = await repository.requestMoyasarRefundAllocation(
        orderId: 'order-fixture',
        selections: const [
          {
            'order_item_id': 'item-fixture',
            'quantity': 1,
            'return_confirmed': true,
          },
        ],
        includeDelivery: false,
        reason: 'Synthetic acceptance case',
        requestKey: 'request-fixture',
        policyVersion: 3,
      );
      final effects = await repository.applyMoyasarRefundEffects(
        'refund-fixture',
      );

      expect(preview['compatibility'], 'snapshot_v1');
      expect(result['decision'], 'pending');
      expect(effects['status'], 'complete');
      expect(calls[0]['path'], '/rest/v1/rpc/admin_moyasar_refund_preview');
      expect(calls[0]['body'], {'p_order_id': 'order-fixture'});
      expect(
        calls[1]['path'],
        '/rest/v1/rpc/admin_request_moyasar_refund_allocation',
      );
      expect(calls[1]['body'], {
        'p_order_id': 'order-fixture',
        'p_selections': [
          {
            'order_item_id': 'item-fixture',
            'quantity': 1,
            'return_confirmed': true,
          },
        ],
        'p_include_delivery': false,
        'p_reason': 'Synthetic acceptance case',
        'p_request_key': 'request-fixture',
        'p_expected_policy_version': 3,
      });
      expect(
        calls[2]['path'],
        '/rest/v1/rpc/admin_apply_moyasar_refund_effects',
      );
      expect(calls[2]['body'], {'p_refund_id': 'refund-fixture'});
    },
  );
}
