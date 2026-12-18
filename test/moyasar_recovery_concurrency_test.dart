import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:new_coffee/features/payment/data/repositories/moyasar_recovery_repository.dart';

class _Recovery extends MoyasarRecoveryRepository {
  _Recovery(SupabaseClient client) : super(client: client);
  int calls = 0;
  final gate = Completer<void>();
  @override
  Future<List<MoyasarRecoverableAttempt>> attempts() async {
    calls++;
    await gate.future;
    return const [];
  }
}

void main() {
  test(
    'banner and confirmation share one read and release it on completion',
    () async {
      final client = SupabaseClient(
        'https://fixture.invalid',
        'fixture',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      addTearDown(client.dispose);
      final banner = _Recovery(client);
      final checkout = _Recovery(client);
      final read = banner.recover();
      expect(identical(read, checkout.recover()), isTrue);
      banner.gate.complete();
      expect(await read, isEmpty);
      expect(banner.calls, 1);
      expect(checkout.calls, 0);
      checkout.gate.complete();
      await checkout.recover();
      expect(checkout.calls, 1);
    },
  );
}
