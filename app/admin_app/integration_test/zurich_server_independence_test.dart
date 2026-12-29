import 'dart:io';

import 'package:admin_app/core/auth/admin_session.dart';
import 'package:admin_app/core/config/app_config.dart';
import 'package:admin_app/core/result/result.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

class _SeoulBlockingOverrides extends HttpOverrides {
  final blockedHosts = <String>[];
  final supabaseHosts = <String>{};

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.findProxy = (uri) {
      final host = uri.host.toLowerCase();
      if (host.endsWith('.supabase.co')) supabaseHosts.add(host);
      if (host == 'webzzasosevzymftgszn.supabase.co') {
        blockedHosts.add(host);
        return 'PROXY 127.0.0.1:9';
      }
      return 'DIRECT';
    };
    return client;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const email = String.fromEnvironment('TEST_ADMIN_EMAIL');
  const password = String.fromEnvironment('TEST_ADMIN_PASSWORD');
  final skipReason = email.isEmpty || password.isEmpty
      ? 'Pass the authorized Zurich Admin test identity through a private define file.'
      : null;

  testWidgets(
    'authenticated Admin session validates only against Zurich with Seoul blocked',
    (tester) async {
      expect(AppConfig.isZurichProject, isTrue);
      expect(AppConfig.isZurichProjectUrl(AppConfig.supabaseUrl), isTrue);

      SupabaseService.debugReset();
      final guard = _SeoulBlockingOverrides();
      await HttpOverrides.runWithHttpOverrides(() async {
        final client = await SupabaseService.init();
        expect(client, isNotNull);

        try {
          final result = await SupabaseAuthRepository(client)
              .signIn(email: email, password: password);
          expect(result, isA<Success<AdminSession>>());
          if (result is! Success<AdminSession>) return;
          expect(result.value.status, 'active');
          expect(client!.auth.currentSession, isNotNull);
          expect(
            guard.supabaseHosts,
            contains('rvmrcmxktkfjaknohopv.supabase.co'),
          );
          expect(guard.blockedHosts, isEmpty);
          expect(
            guard.supabaseHosts,
            isNot(contains('webzzasosevzymftgszn.supabase.co')),
          );
        } finally {
          if (client!.auth.currentSession != null) {
            await client.auth.signOut();
          }
          SupabaseService.debugReset();
        }
      }, guard);
    },
    skip: skipReason != null,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
