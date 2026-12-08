import 'dart:convert';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:new_coffee/features/assistant/data/assistant_server_memory.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    hide AuthUser, AuthException;

http.Response _json(Object body, int status, http.Request request) =>
    http.Response(
      jsonEncode(body),
      status,
      request: request,
      headers: {'content-type': 'application/json'},
    );

void main() {
  test(
    'privacy RPCs abort a stalled transport within their deadline',
    () async {
      final httpClient = _AbortAwareHangingClient();
      final client = SupabaseClient(
        'https://memory.test',
        'publishable-test-key',
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.implicit,
        ),
        httpClient: httpClient,
      );
      addTearDown(client.dispose);

      await client.auth.signInWithPassword(
        email: 'memory@example.test',
        password: 'synthetic-password',
      );
      final store = ServerAssistantMemoryStore(
        client,
        privacyRpcTimeout: const Duration(milliseconds: 30),
      );

      await expectLater(
        store.setConsent(memory: false),
        throwsA(isA<TimeoutException>()),
      );
      expect(httpClient.rpcAborted, isTrue);
    },
  );

  test(
    'privacy writes surface server failures while learning stays best effort',
    () async {
      final rpcCalls = <String>[];
      final client = SupabaseClient(
        'https://memory.test',
        'publishable-test-key',
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.implicit,
        ),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/auth/v1/token')) {
            return _json(
              {
                'access_token': 'test-access-token',
                'token_type': 'bearer',
                'expires_in': 3600,
                'refresh_token': 'test-refresh-token',
                'user': {
                  'id': 'assistant-memory-test-user',
                  'aud': 'authenticated',
                  'role': 'authenticated',
                  'email': 'memory@example.test',
                  'app_metadata': {
                    'provider': 'email',
                    'providers': ['email'],
                  },
                  'user_metadata': <String, dynamic>{},
                  'created_at': '2026-12-01T00:00:00Z',
                },
              },
              200,
              request,
            );
          }
          if (request.url.path.contains('/rest/v1/rpc/assistant_')) {
            rpcCalls.add(request.url.path.split('/').last);
            return _json(
              {
                'message': 'synthetic database failure',
                'code': 'XX000',
                'details': null,
                'hint': null,
              },
              500,
              request,
            );
          }
          return _json(<String, Object?>{}, 404, request);
        }),
      );
      addTearDown(client.dispose);

      await client.auth.signInWithPassword(
        email: 'memory@example.test',
        password: 'synthetic-password',
      );
      final store = ServerAssistantMemoryStore(client);

      await expectLater(store.consent(), throwsA(isA<PostgrestException>()));
      await expectLater(
        store.setConsent(memory: false),
        throwsA(isA<PostgrestException>()),
      );
      await expectLater(
        store.forget(id: 'synthetic-memory'),
        throwsA(isA<PostgrestException>()),
      );
      await expectLater(store.erase(), throwsA(isA<PostgrestException>()));

      expect(
        await store.remember(
          kind: AssistantMemoryKind.fact,
          key: 'synthetic:key',
          value: 'Synthetic value',
        ),
        isNull,
        reason: 'optional learning must remain best effort',
      );
      expect(
        rpcCalls,
        containsAllInOrder([
          'assistant_get_consent',
          'assistant_set_consent',
          'assistant_forget',
          'assistant_erase',
          'assistant_remember',
        ]),
      );
    },
  );
}

class _AbortAwareHangingClient extends http.BaseClient {
  bool rpcAborted = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path.endsWith('/auth/v1/token')) {
      await request.finalize().drain<void>();
      final body = jsonEncode({
        'access_token': 'test-access-token',
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'test-refresh-token',
        'user': {
          'id': 'assistant-memory-test-user',
          'aud': 'authenticated',
          'role': 'authenticated',
          'email': 'memory@example.test',
          'app_metadata': {
            'provider': 'email',
            'providers': ['email'],
          },
          'user_metadata': <String, dynamic>{},
          'created_at': '2026-12-01T00:00:00Z',
        },
      });
      return http.StreamedResponse(
        Stream.value(utf8.encode(body)),
        200,
        headers: {'content-type': 'application/json'},
        request: request,
      );
    }
    if (request is http.AbortableRequest && request.abortTrigger != null) {
      await request.finalize().drain<void>();
      await request.abortTrigger;
      rpcAborted = true;
      throw http.RequestAbortedException(request.url);
    }
    throw StateError('Unexpected request ${request.url.path}');
  }
}
