import 'dart:convert';

import 'package:admin_app/features/payments/data/repositories/moyasar_reliability_repository.dart';
import 'package:admin_app/features/payments/data/models/moyasar_control_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('control status uses the authenticated Edge contract and parses runtime configuration', () async {
    late Uri requestedUri;
    final client = SupabaseClient(
      'https://fixture.supabase.co',
      'fixture-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        requestedUri = request.url;
        expect(request.method, 'POST');
        expect(request.headers['apikey'], 'fixture-anon-key');
        return http.Response(
          jsonEncode({
            'configuration': {
              'mode': 'sandbox',
              'credentials_configured': true,
              'webhook_configured': true,
              'merchant_capabilities': 'unknown',
              'available_methods': [
                {
                  'code': 'card',
                  'active': true,
                  'online': true,
                  'server_enabled': true,
                },
              ],
            },
            'financial_records': {
              'transactions': 4,
              'refunds': 1,
              'settlements': 2,
            },
            'workers': [
              {'worker': 'reconcile', 'health': 'healthy', 'enabled': true},
            ],
            'webhook': {
              'visible': true,
              'receipts': 8,
              'failures': 1,
              'duplicates': 3,
            },
            'permissions': {
              'manage_methods': true,
              'manage_suspension': true,
              'view_global_config': true,
              'view_audit': true,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);

    final value = await MoyasarReliabilityRepository(client: client)
        .loadControlStatus();

    expect(requestedUri.path, '/functions/v1/moyasar-admin-status');
    expect(value.mode, 'sandbox');
    expect(value.credentialsConfigured, isTrue);
    expect(value.transactionCount, 4);
    expect(value.settlementCount, 2);
    expect(value.webhookReceiptCount, 8);
    expect(value.webhookFailureCount, 1);
    expect(value.webhookDuplicateCount, 3);
    expect(value.methods.single.code, 'card');
    expect(value.methods.single.serverEnabled, isTrue);
    expect(value.workers.single.health, WorkerHealth.healthy);
    expect(value.canManageMethods, isTrue);
    expect(value.canManageSuspension, isTrue);
    expect(value.canViewGlobalConfig, isTrue);
    expect(value.webhookConfigured, isTrue);
  });

  test('control status rejects a non-object Edge response', () async {
    final client = SupabaseClient(
      'https://fixture.supabase.co',
      'fixture-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient(
        (request) async => http.Response('[]', 200, request: request),
      ),
    );
    addTearDown(client.dispose);

    await expectLater(
      MoyasarReliabilityRepository(client: client).loadControlStatus(),
      throwsStateError,
    );
  });
}
