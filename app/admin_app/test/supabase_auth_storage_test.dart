import 'package:admin_app/core/services/supabase_auth_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemorySecrets implements SupabaseSecretStore {
  final Map<String, String> values = {};

  @override
  Future<bool> containsKey({required String key}) async =>
      values.containsKey(key);

  @override
  Future<String?> read({required String key}) async => values[key];

  @override
  Future<void> write({required String key, required String value}) async =>
      values[key] = value;

  @override
  Future<void> delete({required String key}) async => values.remove(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('migrates session and PKCE preferences to encrypted storage', () async {
    SharedPreferences.setMockInitialValues({
      'sb-admin-auth-token': 'session',
      'auth.pkce.verifier': 'verifier',
    });
    final preferences = await SharedPreferences.getInstance();
    final secrets = _MemorySecrets();
    final storage = SupabaseAuthStorage.forTesting(
      sessionKey: 'sb-admin-auth-token',
      secureStore: secrets,
      legacyStore: preferences,
    );

    await storage.initialize();
    expect(secrets.values['sb-admin-auth-token'], 'session');
    expect(await storage.getItem(key: 'auth.pkce.verifier'), 'verifier');
    expect(preferences.containsKey('sb-admin-auth-token'), isFalse);
    expect(preferences.containsKey('auth.pkce.verifier'), isFalse);
  });
}
