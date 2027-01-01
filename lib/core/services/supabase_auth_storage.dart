import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Encrypted native Supabase session and PKCE storage with a one-time
/// migration from the SDK's former SharedPreferences keys.
///
/// Web deliberately keeps the SDK's default browser storage implementation.
class SupabaseAuthStorage extends LocalStorage implements GotrueAsyncStorage {
  SupabaseAuthStorage({
    SupabaseSecretStore? secureStorage,
    this._legacyPreferences,
  }) : _secureStorage = secureStorage ?? FlutterSecureStorageSecretStore();

  static const String _sessionKeyPrefix = 'sb-';
  static const String _sessionKeySuffix = '-auth-token';
  static const String _pkcePrefix = 'supabase-pkce:';

  final SupabaseSecretStore _secureStorage;
  final SharedPreferences? _legacyPreferences;
  late String _sessionKey;
  late SharedPreferences _preferences;

  Future<SharedPreferences> get _prefs async =>
      _legacyPreferences ?? await SharedPreferences.getInstance();

  @override
  Future<void> initialize() async {
    WidgetsFlutterBinding.ensureInitialized();
    _preferences = await _prefs;
    // Supabase's default persistSessionKey is based on the project ref.
    // SupabaseService sets this key before initialization via [forProject].
    final key = _sessionKey;
    if (!_preferences.containsKey(key)) return;
    final storedSession = await _secureStorage.read(key: key);
    if (storedSession != null) {
      // A prior launch may have crashed after the encrypted write but before
      // deleting the legacy plaintext copy. Complete that migration now.
      await _preferences.remove(key);
      return;
    }

    final oldValue = _preferences.getString(key);
    if (oldValue == null) return;
    await _secureStorage.write(key: key, value: oldValue);
    await _preferences.remove(key);
  }

  static SupabaseAuthStorage forProject(String url) => SupabaseAuthStorage()
    .._sessionKey =
        '$_sessionKeyPrefix${Uri.parse(url).host.split('.').first}'
        '$_sessionKeySuffix';

  @visibleForTesting
  SupabaseAuthStorage.forTesting({
    required String sessionKey,
    required SupabaseSecretStore secureStore,
    required SharedPreferences legacyStore,
  }) : this._forTesting(
         sessionKey: sessionKey,
         secureStore: secureStore,
         legacyStore: legacyStore,
       );

  SupabaseAuthStorage._forTesting({
    required this._sessionKey,
    required SupabaseSecretStore secureStore,
    required SharedPreferences legacyStore,
  }) : _secureStorage = secureStore,
       _legacyPreferences = legacyStore;

  @override
  Future<bool> hasAccessToken() async =>
      await _secureStorage.containsKey(key: _sessionKey);

  @override
  Future<String?> accessToken() => _secureStorage.read(key: _sessionKey);

  @override
  Future<void> removePersistedSession() async {
    await _secureStorage.delete(key: _sessionKey);
    await (await _prefs).remove(_sessionKey);
  }

  @override
  Future<void> persistSession(String persistSessionString) =>
      _secureStorage.write(key: _sessionKey, value: persistSessionString);

  @override
  Future<String?> getItem({required String key}) async {
    final secureKey = '$_pkcePrefix$key';
    final stored = await _secureStorage.read(key: secureKey);
    if (stored != null) {
      // Finish cleanup when an earlier process stopped between the secure
      // write and deletion of the old SharedPreferences verifier.
      await (await _prefs).remove(key);
      return stored;
    }

    final preferences = await _prefs;
    final legacyValue = preferences.getString(key);
    if (legacyValue == null) return null;
    await _secureStorage.write(key: secureKey, value: legacyValue);
    await preferences.remove(key);
    return legacyValue;
  }

  @override
  Future<void> setItem({required String key, required String value}) async {
    await _secureStorage.write(key: '$_pkcePrefix$key', value: value);
    await (await _prefs).remove(key);
  }

  @override
  Future<void> removeItem({required String key}) async {
    await _secureStorage.delete(key: '$_pkcePrefix$key');
    await (await _prefs).remove(key);
  }
}

abstract interface class SupabaseSecretStore {
  Future<bool> containsKey({required String key});
  Future<String?> read({required String key});
  Future<void> write({required String key, required String value});
  Future<void> delete({required String key});
}

class FlutterSecureStorageSecretStore implements SupabaseSecretStore {
  FlutterSecureStorageSecretStore([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(
              resetOnError: true,
              migrateWithBackup: true,
            ),
          );

  final FlutterSecureStorage _storage;

  @override
  Future<bool> containsKey({required String key}) =>
      _storage.containsKey(key: key);

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);
}
