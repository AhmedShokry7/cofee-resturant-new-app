import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/auth/data/model/auth_exception.dart';
import 'package:new_coffee/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:new_coffee/features/auth/presentation/manager/auth/auth_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    hide AuthUser, AuthException;

// 188_separate_customer_and_staff_accounts.sql keeps the two populations in
// their own tables, so a staff login has no identity.profiles row. These tests
// cover what the customer app then does with that fact.

const _staffUid = '7d000000-0000-4000-8000-000000000001';
const _customerUid = '7d000000-0000-4000-8000-000000000002';
const _staffEmail = 'admin@test.local';
const _customerEmail = 'ahmed@gmail.com';

http.Response _json(Object body, int status, http.Request request) =>
    http.Response(
      jsonEncode(body),
      status,
      request: request,
      headers: {'content-type': 'application/json'},
    );

Map<String, dynamic> _sessionFor(String uid, String email) => {
  'access_token': 'test-access-token',
  'token_type': 'bearer',
  'expires_in': 3600,
  'expires_at':
      DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
      1000,
  'refresh_token': 'test-refresh-token',
  'user': {
    'id': uid,
    'aud': 'authenticated',
    'role': 'authenticated',
    'email': email,
    'email_confirmed_at': '2026-01-01T00:00:00Z',
    'phone': '',
    'user_metadata': {'full_name': 'Test'},
    'app_metadata': {
      'provider': 'email',
      'providers': ['email'],
    },
    'created_at': '2026-01-01T00:00:00Z',
  },
};

/// Answers the three endpoints one password sign-in touches, and records the
/// paths so a test can see whether the session was closed again.
SupabaseClient _client({
  required String uid,
  required String email,
  required bool hasCustomerRow,
  required List<String> seen,
  bool profileLookupFails = false,
}) {
  var profileName = 'Test';
  return SupabaseClient(
    'https://login.test',
    'publishable-test-key',
    httpClient: MockClient((request) async {
      final path = request.url.path;
      seen.add(path);
      if (path.endsWith('/auth/v1/token')) {
        return _json(_sessionFor(uid, email), 200, request);
      }
      if (path.endsWith('/auth/v1/logout')) {
        return _json({}, 200, request);
      }
      if (path.endsWith('/auth/v1/user')) {
        final session = _sessionFor(uid, email);
        return _json(session['user'] as Object, 200, request);
      }
      if (path.contains('/rest/v1/profiles')) {
        if (profileLookupFails) {
          return _json({'message': 'offline'}, 503, request);
        }
        if (request.method == 'PATCH') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if (body['full_name'] is String) {
            profileName = body['full_name'] as String;
          }
          return _json(hasCustomerRow ? {'id': uid} : [], 200, request);
        }
        return _json(
          hasCustomerRow
              ? [
                  {'id': uid, 'full_name': profileName},
                ]
              : [],
          200,
          request,
        );
      }
      return _json([], 200, request);
    }),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLocale.instance.debugSet(AppLanguage.english);
  });

  tearDown(SupabaseService.debugReset);

  test('a staff login is refused, and its session is closed', () async {
    final seen = <String>[];
    SupabaseService.debugSetClient(
      _client(
        uid: _staffUid,
        email: _staffEmail,
        hasCustomerRow: false,
        seen: seen,
      ),
    );

    Object? thrown;
    try {
      await SupabaseAuthRepository().signIn(
        email: _staffEmail,
        password: 'anything',
      );
    } catch (error) {
      thrown = error;
    }

    expect(thrown, isA<AuthException>());
    expect((thrown as AuthException).message, 'staff account');
    expect(seen, contains('/auth/v1/token'));
    expect(seen, contains('/rest/v1/profiles'));
    expect(
      seen,
      contains('/auth/v1/logout'),
      reason: 'the session must not stay open',
    );
  });

  test('a restored staff session is not surfaced as a customer', () async {
    final seen = <String>[];
    final client = _client(
      uid: _staffUid,
      email: _staffEmail,
      hasCustomerRow: false,
      seen: seen,
    );
    SupabaseService.debugSetClient(client);
    await client.auth.setSession('test-refresh-token');

    final user = await SupabaseAuthRepository().currentUser();

    expect(user, isNull);
    expect(client.auth.currentUser, isNull);
    expect(seen, contains('/rest/v1/profiles'));
    expect(seen, contains('/auth/v1/logout'));
  });

  test(
    'a trusted customer cache restores access during an offline lookup',
    () async {
      SharedPreferences.setMockInitialValues({
        'cached_profile_v2': jsonEncode({
          'id': _customerUid,
          'name': 'Cached Customer',
          'email': _customerEmail,
        }),
      });
      final seen = <String>[];
      final client = _client(
        uid: _customerUid,
        email: _customerEmail,
        hasCustomerRow: true,
        seen: seen,
        profileLookupFails: true,
      );
      SupabaseService.debugSetClient(client);
      await client.auth.setSession('test-refresh-token');

      final user = await SupabaseAuthRepository().currentUser();

      expect(user?.id, _customerUid);
      expect(user?.name, 'Cached Customer');
      expect(client.auth.currentUser?.id, _customerUid);
      expect(seen, isNot(contains('/auth/v1/logout')));
    },
  );

  test('a mismatched cache is cleared and never returned offline', () async {
    SharedPreferences.setMockInitialValues({
      'cached_profile_v2': jsonEncode({
        'id': _staffUid,
        'name': 'Other Account',
        'email': _staffEmail,
      }),
    });
    final seen = <String>[];
    final client = _client(
      uid: _customerUid,
      email: _customerEmail,
      hasCustomerRow: true,
      seen: seen,
      profileLookupFails: true,
    );
    SupabaseService.debugSetClient(client);
    await client.auth.setSession('test-refresh-token');

    final user = await SupabaseAuthRepository().currentUser();

    final preferences = await SharedPreferences.getInstance();
    expect(user, isNull);
    expect(client.auth.currentUser?.id, _customerUid);
    expect(preferences.getString('cached_profile_v2'), isEmpty);
    expect(seen, contains('/rest/v1/profiles'));
  });

  test(
    'a staff profile update cannot write a trusted customer cache',
    () async {
      final seen = <String>[];
      final client = _client(
        uid: _staffUid,
        email: _staffEmail,
        hasCustomerRow: false,
        seen: seen,
      );
      SupabaseService.debugSetClient(client);
      await client.auth.setSession('test-refresh-token');

      Object? thrown;
      try {
        await SupabaseAuthRepository().updateProfile(fullName: 'Admin');
      } catch (error) {
        thrown = error;
      }

      final preferences = await SharedPreferences.getInstance();
      expect(thrown, isA<AuthException>());
      expect((thrown as AuthException).message, 'staff account');
      expect(preferences.getString('cached_profile_v2'), isNull);
      expect(seen, isNot(contains('/auth/v1/user')));
      expect(seen, contains('/auth/v1/logout'));
    },
  );

  test('a customer profile update can write the trusted cache', () async {
    final seen = <String>[];
    final client = _client(
      uid: _customerUid,
      email: _customerEmail,
      hasCustomerRow: true,
      seen: seen,
    );
    SupabaseService.debugSetClient(client);
    await client.auth.setSession('test-refresh-token');

    final updated = await SupabaseAuthRepository().updateProfile(
      fullName: 'Customer Name',
    );

    final preferences = await SharedPreferences.getInstance();
    final cache = jsonDecode(
      preferences.getString('cached_profile_v2')!,
    ) as Map<String, dynamic>;
    expect(updated.name, 'Customer Name');
    expect(cache['id'], _customerUid);
    expect(seen, contains('/rest/v1/profiles'));
  });

  test(
    'an unclassified legacy profile cache cannot admit a staff session',
    () async {
      SharedPreferences.setMockInitialValues({
        'cached_profile_v1': jsonEncode({
          'id': _staffUid,
          'name': 'Admin',
          'email': _staffEmail,
        }),
      });
      final seen = <String>[];
      final client = _client(
        uid: _staffUid,
        email: _staffEmail,
        hasCustomerRow: false,
        seen: seen,
      );
      SupabaseService.debugSetClient(client);
      await client.auth.setSession('test-refresh-token');

      final user = await SupabaseAuthRepository().currentUser();
      final preferences = await SharedPreferences.getInstance();

      expect(user, isNull);
      expect(client.auth.currentUser, isNull);
      expect(seen, contains('/rest/v1/profiles'));
      expect(preferences.getString('cached_profile_v1'), isEmpty);
    },
  );

  test(
    'a profile lookup failure keeps an unclassified user out of the app',
    () async {
      final seen = <String>[];
      final client = _client(
        uid: _customerUid,
        email: _customerEmail,
        hasCustomerRow: true,
        seen: seen,
        profileLookupFails: true,
      );
      SupabaseService.debugSetClient(client);
      await client.auth.setSession('test-refresh-token');

      final user = await SupabaseAuthRepository().currentUser();

      expect(user, isNull);
      expect(client.auth.currentUser?.id, _customerUid);
      expect(seen, isNot(contains('/auth/v1/logout')));
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString('cached_profile_v2'), isNull);
    },
  );
  test('a customer login still completes', () async {
    final seen = <String>[];
    SupabaseService.debugSetClient(
      _client(
        uid: _customerUid,
        email: _customerEmail,
        hasCustomerRow: true,
        seen: seen,
      ),
    );

    final user = await SupabaseAuthRepository().signIn(
      email: _customerEmail,
      password: 'anything',
    );

    expect(user.id, _customerUid);
    expect(user.email, _customerEmail);
    expect(seen, isNot(contains('/auth/v1/logout')));
  });

  test('the refusal reads as the wrong app, not as wrong credentials', () {
    expect(AuthCubit.messageFor('staff account'), S.authStaffAccount);
    expect(S.authStaffAccount, isNot(S.authInvalidCredentials));
  });

  test('the Arabic sentence names the admin app', () {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    expect(S.authStaffAccount, contains('تطبيق الإدارة'));
  });
}
