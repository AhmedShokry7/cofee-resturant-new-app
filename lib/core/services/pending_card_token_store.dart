import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/core/services/supabase_auth_storage.dart';

/// Keeps the provider token used to resume a pending 3DS card save encrypted.
/// Older releases stored the same short-lived credential in preferences; this
/// store migrates that copy only after the secure write succeeds.
class PendingCardTokenStore {
  PendingCardTokenStore({
    SupabaseSecretStore? secureStore,
    SharedPreferences? preferences,
  }) : _secureStore = secureStore ?? FlutterSecureStorageSecretStore(),
       _legacyPreferences = preferences;

  final SupabaseSecretStore _secureStore;
  final SharedPreferences? _legacyPreferences;

  Future<SharedPreferences> get _preferences async =>
      _legacyPreferences ?? await SharedPreferences.getInstance();

  static String _secureKey(String userId) => 'moyasar.pending-card.$userId';
  static String _legacyKey(String userId) => 'moyasar_pending_card_$userId';

  Future<void> write(String userId, String tokenId) async {
    await _secureStore.write(key: _secureKey(userId), value: tokenId);
    await (await _preferences).remove(_legacyKey(userId));
  }

  Future<String?> read(String userId) async {
    final secureKey = _secureKey(userId);
    final stored = await _secureStore.read(key: secureKey);
    final preferences = await _preferences;
    if (stored != null) {
      await preferences.remove(_legacyKey(userId));
      return stored;
    }

    final legacyKey = _legacyKey(userId);
    final legacy = preferences.getString(legacyKey);
    if (legacy == null || legacy.isEmpty) return null;
    await _secureStore.write(key: secureKey, value: legacy);
    await preferences.remove(legacyKey);
    return legacy;
  }

  /// Migrates a legacy value without exposing it to the caller.
  Future<void> migrateForUser(String userId) async {
    if (!(await _preferences).containsKey(_legacyKey(userId))) return;
    await read(userId);
  }

  Future<void> delete(String userId) async {
    Object? failure;
    StackTrace? failureStack;
    try {
      await _secureStore.delete(key: _secureKey(userId));
    } catch (error, stack) {
      failure = error;
      failureStack = stack;
    }
    try {
      await (await _preferences).remove(_legacyKey(userId));
    } catch (error, stack) {
      failure ??= error;
      failureStack ??= stack;
    }
    if (failure != null) Error.throwWithStackTrace(failure, failureStack!);
  }
}
