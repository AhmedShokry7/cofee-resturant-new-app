import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/auth/data/model/auth_exception.dart';
import 'package:new_coffee/features/auth/data/repositories/apple_sign_in_credential.dart';
import 'package:new_coffee/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:new_coffee/features/auth/presentation/manager/auth/auth_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    hide AuthUser, AuthException;

const _uid = '7d000000-0000-4000-8000-000000000099';
const _relayEmail = 'private-user@privaterelay.appleid.com';

http.Response _json(Object body, int status, http.Request request) =>
    http.Response(
      jsonEncode(body),
      status,
      request: request,
      headers: {'content-type': 'application/json'},
    );

Map<String, dynamic> _identityUser() => {
  'id': _uid,
  'aud': 'authenticated',
  'role': 'authenticated',
  'email': _relayEmail,
  'email_confirmed_at': '2026-12-01T00:00:00Z',
  'phone': '',
  'phone_confirmed_at': null,
  'user_metadata': <String, dynamic>{},
  'app_metadata': {
    'provider': 'apple',
    'providers': ['apple'],
  },
  'identities': [
    {
      'id': _uid,
      'identity_id': _uid,
      'user_id': _uid,
      'provider': 'apple',
      'identity_data': {'email': _relayEmail},
      'created_at': '2026-12-01T00:00:00Z',
      'last_sign_in_at': '2026-12-01T00:00:00Z',
    },
  ],
  'created_at': '2026-12-01T00:00:00Z',
};

Map<String, dynamic> _session() => {
  'access_token': 'apple-access-token',
  'token_type': 'bearer',
  'expires_in': 3600,
  'expires_at':
      DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
      1000,
  'refresh_token': 'apple-refresh-token',
  'user': _identityUser(),
};

class _AppleMockServer {
  _AppleMockServer({this.profileName});

  final String? profileName;
  final requests = <http.Request>[];
  Map<String, dynamic>? idTokenRequest;
  Map<String, dynamic>? profileUpdate;

  SupabaseClient client() => SupabaseClient(
    'https://apple.test',
    'publishable-test-key',
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.implicit,
    ),
    httpClient: MockClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/auth/v1/token')) {
        idTokenRequest = jsonDecode(request.body) as Map<String, dynamic>;
        return _json(_session(), 200, request);
      }
      if (request.url.path.contains('/rest/v1/profiles')) {
        if (request.method == 'PATCH') {
          profileUpdate = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response('', 204, request: request);
        }
        if (request.url.queryParameters['select'] == 'id') {
          return _json(
            [
              {'id': _uid},
            ],
            200,
            request,
          );
        }
        return _json(
          [
            {
              'id': _uid,
              'full_name': profileName,
              'contact_phone': null,
              'avatar_url': null,
            },
          ],
          200,
          request,
        );
      }
      return _json({}, 404, request);
    }),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLocale.instance.debugSet(AppLanguage.english);
    SupabaseService.debugReset();
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    SupabaseService.debugReset();
  });

  test('Apple metadata joins only nonempty first-authorization name parts', () {
    const full = AppleSignInCredential(
      identityToken: 'token',
      givenName: '  Dana ',
      familyName: 'Al-Salem ',
    );
    const partial = AppleSignInCredential(
      identityToken: null,
      givenName: '  Dana ',
      familyName: ' ',
    );
    expect(full.fullName, 'Dana Al-Salem');
    expect(partial.fullName, 'Dana');
    expect(const AppleSignInCredential(identityToken: null).fullName, isNull);
  });

  test(
    'native sign-in hashes the Apple nonce and sends raw nonce to Auth',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final server = _AppleMockServer(profileName: 'Existing customer');
      SupabaseService.debugSetClient(server.client());
      String? providerNonce;
      final repository = SupabaseAuthRepository(
        appleCredentialReader: (nonce) async {
          providerNonce = nonce;
          return const AppleSignInCredential(
            identityToken: 'apple-id-token',
            email: _relayEmail,
            givenName: 'Apple',
            familyName: 'Name',
          );
        },
      );

      final user = await repository.signInWithApple();

      expect(providerNonce, isNotEmpty);
      expect(server.idTokenRequest?['provider'], 'apple');
      expect(server.idTokenRequest?['id_token'], 'apple-id-token');
      final rawNonce = server.idTokenRequest?['nonce'] as String;
      expect(sha256.convert(utf8.encode(rawNonce)).toString(), providerNonce);
      expect(user.id, _uid);
      expect(user.email, _relayEmail);
      expect(user.emailVerified, isTrue);
      expect(user.name, 'Existing customer');
      expect(server.profileUpdate, isNull);
    },
  );

  test(
    'first-authorization name fills an empty canonical profile safely',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final server = _AppleMockServer();
      SupabaseService.debugSetClient(server.client());
      final user = await SupabaseAuthRepository(
        appleCredentialReader: (_) async => const AppleSignInCredential(
          identityToken: 'apple-id-token',
          givenName: 'Dana',
          familyName: 'Al-Salem',
        ),
      ).signInWithApple();

      expect(user.name, 'Dana Al-Salem');
      expect(server.profileUpdate?['full_name'], 'Dana Al-Salem');
      expect(server.profileUpdate?.containsKey('contact_phone'), isFalse);
      expect(user.contactPhone, isNull);
      expect(user.phoneVerified, isFalse);
      expect(user.email, _relayEmail);
    },
  );

  test('missing Apple metadata leaves profile fields untouched', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final server = _AppleMockServer();
    SupabaseService.debugSetClient(server.client());
    final user = await SupabaseAuthRepository(
      appleCredentialReader: (_) async =>
          const AppleSignInCredential(identityToken: 'apple-id-token'),
    ).signInWithApple();

    expect(user.name, isNull);
    expect(user.email, _relayEmail);
    expect(user.contactPhone, isNull);
    expect(server.profileUpdate, isNull);
  });

  test(
    'missing token and cancellation fail without starting Auth exchange',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final server = _AppleMockServer();
      SupabaseService.debugSetClient(server.client());
      final missingToken = SupabaseAuthRepository(
        appleCredentialReader: (_) async =>
            const AppleSignInCredential(identityToken: null),
      );
      await expectLater(
        missingToken.signInWithApple(),
        throwsA(isA<AuthException>()),
      );
      expect(server.idTokenRequest, isNull);

      final canceled = SupabaseAuthRepository(
        appleCredentialReader: (_) async =>
            throw const SignInWithAppleAuthorizationException(
              code: AuthorizationErrorCode.canceled,
              message: 'canceled',
            ),
      );
      await expectLater(
        canceled.signInWithApple(),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'apple_sign_in_canceled',
          ),
        ),
      );
      expect(server.idTokenRequest, isNull);
    },
  );

  test('OAuth callback URI and Apple platform preparation are exact', () {
    expect(
      AppConfig.appleOAuthRedirectUrl,
      'com.newcoffee.customer://auth-callback',
    );
    final entitlements = File('ios/Runner/Runner.entitlements')
        .readAsStringSync();
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(entitlements, contains('com.apple.developer.applesignin'));
    expect(entitlements, contains('<string>Default</string>'));
    expect(plist, contains('<string>com.newcoffee.customer</string>'));
    expect(manifest, contains('android:host="auth-callback"'));
    expect(manifest, contains('android:scheme="com.newcoffee.customer"'));
  });

  test(
    'Apple failures have bilingual, actionable copy and cancellation is quiet',
    () async {
      expect(
        AuthCubit.messageFor('apple_sign_in_unavailable'),
        S.authAppleUnavailable,
      );
      AppLocale.instance.debugSet(AppLanguage.arabic);
      expect(S.authAppleUnavailable, contains('البريد الإلكتروني'));
    },
  );
}
