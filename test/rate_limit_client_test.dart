import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/shared/utils/rate_limit_client.dart';

/// Deterministic cover for the authenticated write preflight. No database or
/// external network is touched here.
void main() {
  tearDown(() => SupabaseService.debugSetClient(null));

  /// Builds a client whose Edge Function answers with [body].
  SupabaseClient clientAnswering(
    String body, {
    int statusCode = 200,
    String contentType = 'application/json',
  }) {
    return SupabaseClient(
      'https://catalog.test',
      'anon-key',
      httpClient: MockClient((request) async {
        return http.Response(
          body,
          statusCode,
          headers: <String, String>{'content-type': contentType},
          request: request,
        );
      }),
    );
  }

  test(
    'a decoded JSON body is read instead of being cast to a string',
    () async {
      SupabaseService.debugSetClient(
        clientAnswering(
          jsonEncode(<String, dynamic>{
            'allowed': true,
            'limit': 120,
            'remaining': 119,
          }),
        ),
      );

      expect(
        await RateLimitClient().check('search'),
        isTrue,
        reason: 'the edge function allowed the request',
      );
    },
  );

  test('a request over the limit is refused', () async {
    SupabaseService.debugSetClient(
      clientAnswering(
        jsonEncode(<String, dynamic>{
          'allowed': false,
          'limit': 120,
          'remaining': 0,
        }),
      ),
    );

    expect(
      await RateLimitClient().check('search'),
      isFalse,
      reason: 'the edge function refused the request',
    );
  });

  test('an Edge Function 429 exception is refused', () async {
    SupabaseService.debugSetClient(
      clientAnswering(
        jsonEncode(<String, dynamic>{'error': 'Too many requests'}),
        statusCode: 429,
      ),
    );

    expect(await RateLimitClient().check('search'), isFalse);
  });

  test('guest catalogue access is not blocked by a per-user quota', () async {
    SupabaseService.debugSetClient(
      clientAnswering(
        jsonEncode(<String, dynamic>{'error': 'Authentication required'}),
        statusCode: 401,
      ),
    );

    expect(await RateLimitClient().check('search'), isTrue);
  });

  test('a failing edge function refuses the request', () async {
    SupabaseService.debugSetClient(
      clientAnswering('{"error":"boom"}', statusCode: 500),
    );

    expect(
      await RateLimitClient().check('search'),
      isFalse,
      reason: 'an unavailable quota check is not an allow decision',
    );
  });

  test('a body that is not JSON fails closed', () async {
    SupabaseService.debugSetClient(
      clientAnswering('not json at all', contentType: 'text/plain'),
    );

    expect(
      await RateLimitClient().check('search'),
      isFalse,
      reason: 'an unreadable answer is not an allow decision',
    );
  });

  test(
    'protected endpoint result distinguishes denial from unavailability',
    () async {
      SupabaseService.debugSetClient(
        clientAnswering(
          jsonEncode(<String, dynamic>{'error': 'Too many requests'}),
          statusCode: 429,
        ),
      );
      expect(
        await RateLimitClient().checkProtectedEndpoint('place_order'),
        RateLimitCheckResult.denied,
      );

      SupabaseService.debugSetClient(
        clientAnswering(
          jsonEncode(<String, dynamic>{'error': 'Authentication required'}),
          statusCode: 401,
        ),
      );
      expect(
        await RateLimitClient().checkProtectedEndpoint('place_order'),
        RateLimitCheckResult.unauthenticated,
      );

      SupabaseService.debugSetClient(
        clientAnswering('not json', contentType: 'text/plain'),
      );
      expect(
        await RateLimitClient().checkProtectedEndpoint('place_order'),
        RateLimitCheckResult.unavailable,
      );
    },
  );

  test('no backend at all fails open', () async {
    SupabaseService.debugSetClient(null);

    expect(
      await RateLimitClient().check('search'),
      isTrue,
      reason: 'without a backend there is nothing to limit',
    );
  });
}
