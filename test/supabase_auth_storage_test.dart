import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/services/supabase_auth_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemorySecrets implements SupabaseSecretStore {
  final Map<String, String> values = {};
  bool failWrites = false;

  @override
  Future<bool> containsKey({required String key}) async =>
      values.containsKey(key);

  @override
  Future<String?> read({required String key}) async => values[key];

  @override
  Future<void> write({required String key, required String value}) async {
    if (failWrites) throw StateError('secure write failed');
    values[key] = value;
  }

  @override
  Future<void> delete({required String key}) async => values.remove(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('migrates legacy session only after encrypted write succeeds', () async {
    SharedPreferences.setMockInitialValues({'sb-project-auth-token': 'old'});
    final preferences = await SharedPreferences.getInstance();
    final secrets = _MemorySecrets();
    final storage = SupabaseAuthStorage.forTesting(
      sessionKey: 'sb-project-auth-token',
      secureStore: secrets,
      legacyStore: preferences,
    );

    await storage.initialize();

    expect(secrets.values['sb-project-auth-token'], 'old');
    expect(preferences.containsKey('sb-project-auth-token'), isFalse);
    expect(await storage.hasAccessToken(), isTrue);
    expect(await storage.accessToken(), 'old');
  });

  test(
    'preserves legacy session if the encrypted migration write fails',
    () async {
      SharedPreferences.setMockInitialValues({'sb-project-auth-token': 'old'});
      final preferences = await SharedPreferences.getInstance();
      final secrets = _MemorySecrets()..failWrites = true;
      final storage = SupabaseAuthStorage.forTesting(
        sessionKey: 'sb-project-auth-token',
        secureStore: secrets,
        legacyStore: preferences,
      );

      await expectLater(storage.initialize(), throwsA(isA<StateError>()));

      expect(preferences.getString('sb-project-auth-token'), 'old');
      expect(secrets.values, isEmpty);
    },
  );

  test(
    'cleans a stale legacy session after an interrupted secure write',
    () async {
      SharedPreferences.setMockInitialValues({
        'sb-project-auth-token': 'legacy',
      });
      final preferences = await SharedPreferences.getInstance();
      final secrets = _MemorySecrets()..values['sb-project-auth-token'] = 'new';
      final storage = SupabaseAuthStorage.forTesting(
        sessionKey: 'sb-project-auth-token',
        secureStore: secrets,
        legacyStore: preferences,
      );

      await storage.initialize();

      expect(await storage.accessToken(), 'new');
      expect(preferences.containsKey('sb-project-auth-token'), isFalse);
      await preferences.setString('sb-project-auth-token', 'stale');
      await storage.removePersistedSession();
      expect(await storage.hasAccessToken(), isFalse);
      expect(preferences.containsKey('sb-project-auth-token'), isFalse);
    },
  );

  test('migrates PKCE value and securely persists future values', () async {
    SharedPreferences.setMockInitialValues({'auth.pkce.verifier': 'legacy'});
    final preferences = await SharedPreferences.getInstance();
    final secrets = _MemorySecrets();
    final storage = SupabaseAuthStorage.forTesting(
      sessionKey: 'sb-project-auth-token',
      secureStore: secrets,
      legacyStore: preferences,
    );

    expect(await storage.getItem(key: 'auth.pkce.verifier'), 'legacy');
    expect(secrets.values['supabase-pkce:auth.pkce.verifier'], 'legacy');
    expect(preferences.containsKey('auth.pkce.verifier'), isFalse);

    await storage.setItem(key: 'auth.pkce.verifier', value: 'new');
    expect(await storage.getItem(key: 'auth.pkce.verifier'), 'new');
    await storage.removeItem(key: 'auth.pkce.verifier');
    expect(await storage.getItem(key: 'auth.pkce.verifier'), isNull);
  });

  test(
    'cleans stale legacy PKCE verifier after an interrupted migration',
    () async {
      SharedPreferences.setMockInitialValues({'auth.pkce.verifier': 'old'});
      final preferences = await SharedPreferences.getInstance();
      final secrets = _MemorySecrets()
        ..values['supabase-pkce:auth.pkce.verifier'] = 'new';
      final storage = SupabaseAuthStorage.forTesting(
        sessionKey: 'sb-project-auth-token',
        secureStore: secrets,
        legacyStore: preferences,
      );

      expect(await storage.getItem(key: 'auth.pkce.verifier'), 'new');
      expect(preferences.containsKey('auth.pkce.verifier'), isFalse);
    },
  );
}
