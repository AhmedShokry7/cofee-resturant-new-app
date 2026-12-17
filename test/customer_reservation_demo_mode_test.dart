import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:new_coffee/features/customer_reservations/data/repositories/customer_reservation_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'authorized demo reservation uses isolated RPC with normalized contact',
    () async {
      final calls = <String>[];
      final client = SupabaseClient(
        'https://demo-test.supabase.co',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          final name = request.url.pathSegments.last;
          calls.add(name);
          if (name == 'customer_verification_policy') {
            return http.Response(
              jsonEncode({
                'mode': 'email_first',
                'version': 2,
                'demo': {'enabled': true, 'authorized': true},
              }),
              200,
              request: request,
            );
          }
          if (name == 'create_demo_customer_workflow') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final payload = body['p_payload'] as Map<String, dynamic>;
            expect(body['p_workflow_type'], 'reservation');
            expect(payload['contact_phone'], '+966501234567');
            expect(body['p_idempotency_key'], isNotEmpty);
            return http.Response(
              jsonEncode({
                'demo': true,
                'workflow_id': '00000000-0000-4000-8000-000000000002',
                'reference': 'DEMO-RESERVATION',
                'status': 'simulated',
              }),
              200,
              request: request,
            );
          }
          return http.Response('unexpected RPC $name', 404, request: request);
        }),
      );

      final simulated = await CustomerReservationRepository(client: client)
          .create(
            branchId: '00000000-0000-4000-8000-000000000010',
            reservedFor: DateTime.now().add(const Duration(days: 2)),
            requestedEndAt: DateTime.now().add(
              const Duration(days: 2, minutes: 90),
            ),
            partySize: 2,
            contactPhone: '٠٥٠١٢٣٤٥٦٧',
          );

      expect(simulated, isTrue);
      expect(calls, [
        'customer_verification_policy',
        'create_demo_customer_workflow',
      ]);
      await client.dispose();
    },
  );

  test('Production Mode keeps the existing live reservation RPC', () async {
    final calls = <String>[];
    final client = SupabaseClient(
      'https://demo-test.supabase.co',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        final name = request.url.pathSegments.last;
        calls.add(name);
        if (name == 'customer_verification_policy') {
          return http.Response(
            jsonEncode({
              'mode': 'email_first',
              'version': 2,
              'demo': {'enabled': false, 'authorized': false},
            }),
            200,
            request: request,
          );
        }
        if (name == 'create_customer_reservation') {
          return http.Response('null', 200, request: request);
        }
        return http.Response('unexpected RPC $name', 404, request: request);
      }),
    );

    final simulated = await CustomerReservationRepository(client: client)
        .create(
          branchId: '00000000-0000-4000-8000-000000000010',
          reservedFor: DateTime.now().add(const Duration(days: 2)),
          contactPhone: '+966501234567',
        );

    expect(simulated, isFalse);
    expect(calls, [
      'customer_verification_policy',
      'create_customer_reservation',
    ]);
    await client.dispose();
  });
}
