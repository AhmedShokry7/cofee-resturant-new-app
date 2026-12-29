import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SeoulBlockingOverrides extends HttpOverrides {
  final blockedHosts = <String>[];
  final supabaseHosts = <String>{};

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.findProxy = (rawUrl) {
      final host = rawUrl.host.toLowerCase();
      if (host.endsWith('.supabase.co')) {
        supabaseHosts.add(host);
      }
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
  TestWidgetsFlutterBinding.ensureInitialized();
  const email = String.fromEnvironment('TEST_CUSTOMER_EMAIL');
  const password = String.fromEnvironment('TEST_CUSTOMER_PASSWORD');
  final skipReason = email.isEmpty || password.isEmpty
      ? 'Pass the existing Zurich test account through a private define file.'
      : null;

  test(
    'authenticated Customer reads Zurich while the Seoul host is blocked',
    () async {
      expect(AppConfig.isZurichProject, isTrue);
      expect(AppConfig.isZurichProjectUrl(AppConfig.supabaseUrl), isTrue);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const secureChannel = MethodChannel(
        'plugins.it_nomads.com/flutter_secure_storage',
      );
      final secureValues = <String, String>{};
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(secureChannel, (call) async {
            final arguments = Map<String, Object?>.from(call.arguments as Map);
            final key = arguments['key'] as String?;
            switch (call.method) {
              case 'read':
                return key == null ? null : secureValues[key];
              case 'containsKey':
                return key != null && secureValues.containsKey(key);
              case 'write':
                if (key != null) {
                  secureValues[key] = arguments['value'] as String;
                }
                return null;
              case 'delete':
                if (key != null) secureValues.remove(key);
                return null;
              case 'deleteAll':
                secureValues.clear();
                return null;
              case 'readAll':
                return secureValues;
              default:
                throw MissingPluginException('Unsupported secure storage call');
            }
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(secureChannel, null);
      });
      SupabaseService.debugReset();
      final guard = _SeoulBlockingOverrides();

      await HttpOverrides.runWithHttpOverrides(() async {
        final client = await SupabaseService.init();
        expect(client, isNotNull);

        try {
          final signedIn = await client!.auth.signInWithPassword(
            email: email,
            password: password,
          );
          expect(signedIn.user, isNotNull);
          expect(signedIn.session, isNotNull);

          final categories = await client
              .from('categories')
              .select('id')
              .limit(1);
          expect(categories, isNotEmpty);
          expect(guard.blockedHosts, isEmpty);
          expect(
            guard.supabaseHosts,
            contains('rvmrcmxktkfjaknohopv.supabase.co'),
          );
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
    skip: skipReason,
  );
}
