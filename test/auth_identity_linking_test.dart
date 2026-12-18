import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/auth/data/model/auth_exception.dart';
import 'package:new_coffee/features/auth/data/repositories/identity_linking_repository.dart';
import 'package:new_coffee/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    hide AuthUser, AuthException;

const _uid = '7d000000-0000-4000-8000-000000000010';
const _otherUid = '7d000000-0000-4000-8000-000000000011';
const _email = 'verified@example.test';

http.Response _json(Object body, int status, http.Request request) =>
    http.Response(
      jsonEncode(body),
      status,
      request: request,
      headers: {'content-type': 'application/json'},
    );

Map<String, dynamic> _identity(
  String id,
  String provider, {
  String userId = _uid,
}) => {
  'id': id,
  'identity_id': id,
  'user_id': userId,
  'provider': provider,
  'identity_data': {'email': _email},
  'created_at': '2026-12-01T00:00:00Z',
  'last_sign_in_at': '2026-12-01T00:00:00Z',
};

class _AuthBackend {
  _AuthBackend({
    List<Map<String, dynamic>>? identities,
    this.emailConfirmed = true,
    this.phoneConfirmed = false,
    this.phone,
    this.contactPhone,
    this.verifyAsUserId,
    this.rejectAppleLink = false,
  }) : identities = identities ?? [_identity('email-id', 'email')];

  final List<Map<String, dynamic>> identities;
  final bool emailConfirmed;
  final bool phoneConfirmed;
  final String? phone;
  final String? contactPhone;
  final String? verifyAsUserId;
  final bool rejectAppleLink;
  String activeUserId = _uid;
  final requests = <http.Request>[];
  final calls = <String>[];
  Map<String, dynamic>? otpBody;
  Map<String, dynamic>? verifyBody;

  Map<String, dynamic> user([String? id]) => {
    'id': id ?? activeUserId,
    'aud': 'authenticated',
    'role': 'authenticated',
    'email': _email,
    'email_confirmed_at': emailConfirmed ? '2026-12-01T00:00:00Z' : null,
    'phone': phone ?? '',
    'phone_confirmed_at': phoneConfirmed ? '2026-12-01T00:00:00Z' : null,
    'user_metadata': {if (contactPhone != null) 'contact_phone': contactPhone},
    'app_metadata': {
      'provider': 'email',
      'providers': identities.map((identity) => identity['provider']).toList(),
    },
    'identities': identities,
    'created_at': '2026-12-01T00:00:00Z',
  };

  Map<String, dynamic> session([String? id]) => {
    'access_token': 'test-access-token-${id ?? _uid}',
    'token_type': 'bearer',
    'expires_in': 3600,
    'expires_at':
        DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
        1000,
    'refresh_token': 'test-refresh-token-${id ?? _uid}',
    'user': user(id),
  };

  SupabaseClient client() => SupabaseClient(
    'https://identity.test',
    'publishable-test-key',
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.implicit,
    ),
    httpClient: MockClient((request) async {
      requests.add(request);
      final path = request.url.path;
      calls.add('${request.method} $path');
      if (path.endsWith('/auth/v1/token')) {
        if (request.url.queryParameters['grant_type'] == 'refresh_token') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          activeUserId = body['refresh_token'] == 'test-refresh-token-$_uid'
              ? _uid
              : _otherUid;
          return _json(session(activeUserId), 200, request);
        }
        return _json(session(activeUserId), 200, request);
      }
      if (path.endsWith('/auth/v1/user')) {
        return _json(user(activeUserId), 200, request);
      }
      if (path.endsWith('/auth/v1/otp')) {
        otpBody = jsonDecode(request.body) as Map<String, dynamic>;
        return _json({}, 200, request);
      }
      if (path.endsWith('/auth/v1/verify')) {
        verifyBody = jsonDecode(request.body) as Map<String, dynamic>;
        activeUserId = verifyAsUserId ?? _uid;
        return _json(session(activeUserId), 200, request);
      }
      if (path.contains('/rest/v1/profiles')) {
        return _json(
          [
            {
              'id': _uid,
              'full_name': 'Customer',
              'contact_phone': contactPhone,
              'avatar_url': null,
            },
          ],
          200,
          request,
        );
      }
      if (path.endsWith('/auth/v1/user/identities/google-id') &&
          request.method == 'DELETE') {
        identities.removeWhere((identity) => identity['id'] == 'google-id');
        return _json({}, 200, request);
      }
      if (path.endsWith('/auth/v1/user/identities/authorize')) {
        if (rejectAppleLink) {
          return _json(
            {
              'message': 'identity already exists',
              'code': 'identity_already_exists',
            },
            422,
            request,
          );
        }
        return _json({'url': 'https://apple.test/authorize'}, 200, request);
      }
      return _json({}, 404, request);
    }),
  );
}

Future<SupabaseAuthRepository> _signedIn(
  _AuthBackend backend, {
  bool? phoneOtpEnabledOverride,
}) async {
  final client = backend.client();
  SupabaseService.debugSetClient(client);
  final repository = SupabaseAuthRepository(
    phoneOtpEnabledOverride: phoneOtpEnabledOverride,
    identityOAuthStarter: (client, provider, redirectTo) async {
      if (backend.rejectAppleLink) {
        await client.auth.getLinkIdentityUrl(provider, redirectTo: redirectTo);
      }
      backend.identities.add(_identity('apple-id', 'apple'));
      return true;
    },
    identityLinkCallbackWaiter: (_, _, _) async {},
  );
  await repository.signIn(email: _email, password: 'correct-password');
  return repository;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLocale.instance.debugSet(AppLanguage.english);
    SupabaseService.debugReset();
  });
  tearDown(SupabaseService.debugReset);

  test('identity methods resolve from the canonical Auth UUID', () async {
    final backend = _AuthBackend(
      identities: [
        _identity('email-id', 'email'),
        _identity('google-id', 'google'),
      ],
    );
    final repository = await _signedIn(backend);

    final methods = await repository.linkedIdentityMethods();

    expect(methods.map((method) => method.provider), ['email', 'google']);
    expect(methods.every((method) => method.userId == _uid), isTrue);
    expect(
      backend.calls.where((call) => call.contains('/profiles')),
      isNotEmpty,
    );
  });

  test(
    'email reauthentication never uses contact phone as identity evidence',
    () async {
      final backend = _AuthBackend(
        identities: [
          _identity('email-id', 'email'),
          _identity('google-id', 'google'),
        ],
        contactPhone: '+966501234567',
      );
      final repository = await _signedIn(backend);

      final channel = await repository.requestIdentityReauthentication();
      await repository.verifyIdentityReauthentication(code: '123456');

      expect(channel, IdentityReauthenticationChannel.email);
      expect(backend.otpBody?['email'], _email);
      expect(backend.otpBody?['create_user'], isFalse);
      expect(backend.otpBody?.containsKey('phone'), isFalse);
      expect(backend.verifyBody?['email'], _email);
      expect(backend.verifyBody?['type'], 'email');
      expect(backend.verifyBody?.containsKey('phone'), isFalse);
    },
  );

  test('contact phone alone cannot start identity reauthentication', () async {
    final backend = _AuthBackend(
      emailConfirmed: false,
      contactPhone: '+966501234567',
    );
    final repository = await _signedIn(backend);

    await expectLater(
      repository.requestIdentityReauthentication(),
      throwsA(
        isA<AuthException>().having(
          (error) => error.message,
          'message',
          'identity_reauthentication_unavailable',
        ),
      ),
    );
    expect(backend.otpBody, isNull);
  });

  test('verified Auth phone is used only when phone OTP is enabled', () async {
    final backend = _AuthBackend(
      emailConfirmed: false,
      phoneConfirmed: true,
      phone: '+966501111111',
      contactPhone: '+966502222222',
    );
    final repository = await _signedIn(backend, phoneOtpEnabledOverride: true);

    final channel = await repository.requestIdentityReauthentication();
    await repository.verifyIdentityReauthentication(code: '654321');

    expect(channel, IdentityReauthenticationChannel.verifiedPhone);
    expect(backend.otpBody?['phone'], '+966501111111');
    expect(backend.otpBody?['create_user'], isFalse);
    expect(backend.verifyBody?['phone'], '+966501111111');
    expect(backend.verifyBody?['type'], 'sms');
  });

  test(
    'account switch during OTP proof restores original session and fails',
    () async {
      final backend = _AuthBackend(
        identities: [
          _identity('email-id', 'email'),
          _identity('google-id', 'google'),
        ],
        verifyAsUserId: _otherUid,
      );
      final repository = await _signedIn(backend);
      await repository.requestIdentityReauthentication();

      await expectLater(
        repository.verifyIdentityReauthentication(code: '123456'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'identity_account_changed',
          ),
        ),
      );
      expect(backend.calls, contains('POST /auth/v1/token'));
      expect(SupabaseService.client.auth.currentUser?.id, _uid);
    },
  );

  test(
    'consent, account conflict, and last-method checks fail closed',
    () async {
      final conflictBackend = _AuthBackend(
        identities: [
          _identity('email-id', 'email'),
          _identity('google-id', 'google'),
        ],
        rejectAppleLink: true,
      );
      final conflictRepo = await _signedIn(conflictBackend);
      await conflictRepo.requestIdentityReauthentication();
      await conflictRepo.verifyIdentityReauthentication(code: '123456');
      await expectLater(
        conflictRepo.linkIdentity(provider: 'apple', consentGiven: false),
        throwsA(isA<AuthException>()),
      );
      await expectLater(
        conflictRepo.linkIdentity(provider: 'apple', consentGiven: true),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'identity_conflict',
          ),
        ),
      );

      SupabaseService.debugReset();
      final singleBackend = _AuthBackend();
      final singleRepo = await _signedIn(singleBackend);
      await singleRepo.requestIdentityReauthentication();
      await singleRepo.verifyIdentityReauthentication(code: '123456');
      await expectLater(
        singleRepo.unlinkIdentity(identityId: 'email-id'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'identity_last_method',
          ),
        ),
      );
      expect(
        singleBackend.calls.where((call) => call.startsWith('DELETE ')),
        isEmpty,
      );
    },
  );

  test('provider callback account switch restores the original user', () async {
    final backend = _AuthBackend(
      identities: [
        _identity('email-id', 'email'),
        _identity('google-id', 'google'),
      ],
    );
    final client = backend.client();
    SupabaseService.debugSetClient(client);
    final repository = SupabaseAuthRepository(
      identityOAuthStarter: (_, _, _) async => true,
      identityLinkCallbackWaiter: (client, _, _) async {
        await client.auth.setSession('foreign-refresh-token');
      },
    );
    await repository.signIn(email: _email, password: 'correct-password');
    await repository.requestIdentityReauthentication();
    await repository.verifyIdentityReauthentication(code: '123456');

    await expectLater(
      repository.linkIdentity(provider: 'apple', consentGiven: true),
      throwsA(
        isA<AuthException>().having(
          (error) => error.message,
          'message',
          'identity_account_changed',
        ),
      ),
    );

    expect(backend.activeUserId, _uid);
    expect(client.auth.currentUser?.id, _uid);
  });

  test(
    'unlink checks ownership and preserves the same customer UUID',
    () async {
      final backend = _AuthBackend(
        identities: [
          _identity('email-id', 'email'),
          _identity('google-id', 'google'),
        ],
      );
      final repository = await _signedIn(backend);
      await repository.requestIdentityReauthentication();
      await repository.verifyIdentityReauthentication(code: '123456');

      await expectLater(
        repository.unlinkIdentity(identityId: 'belongs-to-other-user'),
        throwsA(isA<AuthException>()),
      );
      expect(
        backend.calls.where((call) => call.startsWith('DELETE ')),
        isEmpty,
      );

      await repository.requestIdentityReauthentication();
      await repository.verifyIdentityReauthentication(code: '123456');
      await repository.unlinkIdentity(identityId: 'google-id');

      expect(SupabaseService.client.auth.currentUser?.id, _uid);
      expect(backend.identities.map((identity) => identity['provider']), [
        'email',
      ]);
      expect(
        backend.calls,
        contains('DELETE /auth/v1/user/identities/google-id'),
      );
      expect(
        backend.calls.where((call) => call.contains('/rest/v1/')),
        isNotEmpty,
      );
    },
  );
}
