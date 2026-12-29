import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/features/auth/data/repositories/supabase_auth_repository.dart';

void main() {
  group('Google sign-in client configuration', () {
    test('web receives the Web client as clientId only', () {
      final config = SupabaseAuthRepository.googleSignInClientConfiguration(
        isWeb: true,
      );

      expect(config.clientId, AppConfig.googleServerClientId);
      expect(config.serverClientId, isNull);
    });

    test(
      'Android receives the Web client from its registered Google project',
      () {
        final config = SupabaseAuthRepository.googleSignInClientConfiguration(
          isWeb: false,
          platform: TargetPlatform.android,
        );

        expect(config.clientId, isNull);
        expect(config.serverClientId, AppConfig.googleAndroidServerClientId);
        expect(config.serverClientId, startsWith('496541472556-'));
      },
    );

    test(
      'iOS receives native and server client IDs in their correct slots',
      () {
        final config = SupabaseAuthRepository.googleSignInClientConfiguration(
          isWeb: false,
          platform: TargetPlatform.iOS,
        );

        expect(config.clientId, AppConfig.googleIosClientId);
        expect(config.serverClientId, AppConfig.googleServerClientId);
      },
    );
  });
}
