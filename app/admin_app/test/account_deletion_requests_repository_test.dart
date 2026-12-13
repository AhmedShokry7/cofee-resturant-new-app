import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/features/staff/data/repositories/account_deletion_requests_repository.dart';

void main() {
  test('uses the existing RPC and Edge Function contracts', () async {
    final requests = <http.Request>[];
    final client = SupabaseClient(
      'https://test-project.supabase.co',
      'test-publishable-key',
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith(
          '/rpc/admin_list_account_deletion_requests',
        )) {
          return http.Response(
            jsonEncode([
              {'id': 'request-1', 'status': 'pending'},
            ]),
            200,
            headers: const {'content-type': 'application/json'},
            request: request,
          );
        }
        if (request.url.path.endsWith('/rpc/admin_reject_account_deletion')) {
          return http.Response('', 204, request: request);
        }
        if (request.url.path.endsWith(
          '/functions/v1/process-account-deletion',
        )) {
          return http.Response('{"ok":true}', 200, request: request);
        }
        return http.Response('unexpected request', 500, request: request);
      }),
    );
    addTearDown(client.dispose);
    final repository = SupabaseAccountDeletionRequestsRepository(client);

    expect(await repository.load(), [
      {'id': 'request-1', 'status': 'pending'},
    ]);
    await repository.reject('request-1');
    await repository.process('request-1');

    expect(requests, hasLength(3));
    expect(
      requests[0].url.path,
      endsWith('/rpc/admin_list_account_deletion_requests'),
    );
    expect(jsonDecode(requests[0].body), {'p_limit': 100});
    expect(
      requests[1].url.path,
      endsWith('/rpc/admin_reject_account_deletion'),
    );
    expect(jsonDecode(requests[1].body), {
      'p_id': 'request-1',
      'p_note': 'Reviewed by administration',
    });
    expect(
      requests[2].url.path,
      endsWith('/functions/v1/process-account-deletion'),
    );
    expect(jsonDecode(requests[2].body), {'request_id': 'request-1'});
  });

  test('reports a non-success processing response as a failure', () async {
    final client = SupabaseClient(
      'https://test-project.supabase.co',
      'test-publishable-key',
      httpClient: MockClient((request) async {
        return http.Response('processing failed', 503, request: request);
      }),
    );
    addTearDown(client.dispose);
    final repository = SupabaseAccountDeletionRequestsRepository(client);

    await expectLater(
      repository.process('request-1'),
      throwsA(isA<Exception>()),
    );
  });
}
