import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/startup/backend_health_check.dart';
import 'package:new_coffee/main.dart';

void main() {
  test(
    'backend probe sends no credentials and treats gateway errors as reachable',
    () async {
      Uri? requested;
      final reachable = await isSupabaseReachable(
        'https://project.supabase.co/',
        request: (uri) async {
          requested = uri;
          return http.Response('', 401);
        },
      );

      expect(reachable, isTrue);
      expect(
        requested,
        Uri.parse('https://project.supabase.co/auth/v1/health'),
      );
    },
  );

  test('backend probe treats DNS and server failures as unavailable', () async {
    expect(
      await isSupabaseReachable(
        'https://project.supabase.co',
        request: (_) async => http.Response('', 503),
      ),
      isFalse,
    );
    expect(
      await isSupabaseReachable(
        'https://project.supabase.co',
        request: (_) async => throw const SocketException('offline'),
      ),
      isFalse,
    );
  });

  testWidgets('a failed startup is visible and can be retried', (tester) async {
    final attempts =
        <
          Completer<
            ({String? currentRoute, bool onboardingDone, bool backendReady})
          >
        >[];
    var loadCount = 0;

    await tester.pumpWidget(
      StartupGate(
        load: () {
          loadCount++;
          final attempt =
              Completer<
                ({String? currentRoute, bool onboardingDone, bool backendReady})
              >();
          attempts.add(attempt);
          return attempt.future;
        },
      ),
    );
    await tester.pump();
    expect(find.text(S.startupConnecting), findsOneWidget);

    attempts.single.complete((
      currentRoute: null,
      onboardingDone: false,
      backendReady: false,
    ));
    await tester.pumpAndSettle();
    expect(find.text(S.startupOffline), findsOneWidget);

    await tester.tap(find.text(S.retry));
    await tester.pump();
    expect(loadCount, 2);
    expect(find.text(S.startupConnecting), findsOneWidget);
  });
}
