import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/services/pending_card_token_store.dart';
import 'package:new_coffee/core/services/supabase_auth_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemorySecretStore implements SupabaseSecretStore {
  final values = <String, String>{};
  bool failWrites = false;
  bool failDeletes = false;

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
  Future<void> delete({required String key}) async {
    if (failDeletes) throw StateError('secure delete failed');
    values.remove(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('writes pending provider tokens to secure storage only', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final secrets = _MemorySecretStore();
    final store = PendingCardTokenStore(
      secureStore: secrets,
      preferences: preferences,
    );

    await store.write('customer-1', 'token_private');

    expect(secrets.values['moyasar.pending-card.customer-1'], 'token_private');
    expect(preferences.getString('moyasar_pending_card_customer-1'), isNull);
  });

  test('migrates legacy token only after secure write succeeds', () async {
    SharedPreferences.setMockInitialValues({
      'moyasar_pending_card_customer-1': 'token_legacy',
    });
    final preferences = await SharedPreferences.getInstance();
    final secrets = _MemorySecretStore();
    final store = PendingCardTokenStore(
      secureStore: secrets,
      preferences: preferences,
    );

    expect(await store.read('customer-1'), 'token_legacy');
    expect(secrets.values['moyasar.pending-card.customer-1'], 'token_legacy');
    expect(preferences.containsKey('moyasar_pending_card_customer-1'), isFalse);
  });

  test('preserves legacy value when secure migration fails', () async {
    SharedPreferences.setMockInitialValues({
      'moyasar_pending_card_customer-1': 'token_legacy',
    });
    final preferences = await SharedPreferences.getInstance();
    final secrets = _MemorySecretStore()..failWrites = true;
    final store = PendingCardTokenStore(
      secureStore: secrets,
      preferences: preferences,
    );

    await expectLater(store.read('customer-1'), throwsStateError);
    expect(
      preferences.getString('moyasar_pending_card_customer-1'),
      'token_legacy',
    );
  });

  test('delete clears both encrypted and legacy copies', () async {
    SharedPreferences.setMockInitialValues({
      'moyasar_pending_card_customer-1': 'token_legacy',
    });
    final preferences = await SharedPreferences.getInstance();
    final secrets = _MemorySecretStore()
      ..values['moyasar.pending-card.customer-1'] = 'token_secure';
    final store = PendingCardTokenStore(
      secureStore: secrets,
      preferences: preferences,
    );

    await store.delete('customer-1');

    expect(secrets.values, isEmpty);
    expect(preferences.containsKey('moyasar_pending_card_customer-1'), isFalse);
  });

  test(
    'delete removes legacy plaintext even if secure deletion fails',
    () async {
      SharedPreferences.setMockInitialValues({
        'moyasar_pending_card_customer-1': 'token_legacy',
      });
      final preferences = await SharedPreferences.getInstance();
      final secrets = _MemorySecretStore()
        ..values['moyasar.pending-card.customer-1'] = 'token_secure'
        ..failDeletes = true;
      final store = PendingCardTokenStore(
        secureStore: secrets,
        preferences: preferences,
      );

      await expectLater(store.delete('customer-1'), throwsStateError);

      expect(secrets.values['moyasar.pending-card.customer-1'], 'token_secure');
      expect(
        preferences.containsKey('moyasar_pending_card_customer-1'),
        isFalse,
      );
    },
  );
}
