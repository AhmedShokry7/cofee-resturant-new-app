import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart' show CircularProgressIndicator;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/startup/app_bootstrap.dart'
    show StartupTarget, waitForStartupBackend;
import 'package:new_coffee/core/startup/backend_health_check.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/splash/presentation/views/widgets/splash_brand_mark.dart';
import 'package:new_coffee/main.dart';

void main() {
  testWidgets('a late session restore succeeds without a manual retry', (
    tester,
  ) async {
    final client = Completer<bool>();
    final result = waitForStartupBackend(
      reachable: Future.value(true),
      initialization: client.future,
      clientReady: () => false,
    );
    await tester.pump(const Duration(seconds: 9));
    client.complete(true);
    expect(await result, isTrue);
  });

  testWidgets('offline startup skips the session extension', (tester) async {
    final result = waitForStartupBackend(
      reachable: Future.value(false),
      initialization: Completer<bool>().future,
      clientReady: () => false,
    );
    await tester.pump(const Duration(seconds: 8));
    expect(await result, isFalse);
  });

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

  test('backend probe recovers a transient connection failure before declaring startup unavailable', () async {
    var attempts = 0;
    final reachable = await isSupabaseReachable(
      'https://project.supabase.co',
      request: (_) async {
        if (++attempts == 1) throw const SocketException('cold connection');
        return http.Response('', 401);
      },
    );
    expect(reachable, isTrue);
    expect(attempts, 2);
  });

  test('backend probe treats DNS and server failures as unavailable', () async {
    var serverAttempts = 0;
    expect(
      await isSupabaseReachable(
        'https://project.supabase.co',
        request: (_) async {
          serverAttempts++;
          return http.Response('', 503);
        },
      ),
      isFalse,
    );
    expect(serverAttempts, 2);
    var dnsAttempts = 0;
    expect(
      await isSupabaseReachable(
        'https://project.supabase.co',
        request: (_) async {
          dnsAttempts++;
          throw const SocketException('offline');
        },
      ),
      isFalse,
    );
    expect(dnsAttempts, 2);
  });

  testWidgets('a failed startup is visible and can be retried', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final attempts =
        <
          Completer<
            ({
              String? currentRoute,
              bool onboardingDone,
              bool backendReady,
              PublishedDesign? initialDesign,
            })
          >
        >[];
    var loadCount = 0;

    await tester.pumpWidget(
      StartupGate(
        load: () {
          loadCount++;
          final attempt =
              Completer<
                ({
                  String? currentRoute,
                  bool onboardingDone,
                  bool backendReady,
                  PublishedDesign? initialDesign,
                })
              >();
          attempts.add(attempt);
          return attempt.future;
        },
      ),
    );
    await tester.pump();
    // أثناء الإقلاع: خلفية فارغة بلون الافتتاحية، بلا علامة مكررة
    // (تظهر مرة واحدة في شاشة الافتتاحية) وبلا نص تحميل وسيط.
    expect(find.byType(SplashBrandMark), findsNothing);
    expect(find.text(S.startupConnecting), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    attempts.single.complete((
      currentRoute: null,
      onboardingDone: false,
      backendReady: false,
      initialDesign: null,
    ));
    await tester.pumpAndSettle();
    expect(find.text(S.startupOffline), findsOneWidget);

    await tester.tap(find.text(S.retry));
    await tester.pump();
    expect(loadCount, 2);
    expect(find.byType(SplashBrandMark), findsNothing);
    expect(find.text(S.startupConnecting), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    attempts.last.complete((
      currentRoute: null,
      onboardingDone: false,
      backendReady: false,
      initialDesign: null,
    ));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(S.startupOffline), findsOneWidget);
  });

  testWidgets('a stalled startup times out into the retry state', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      StartupGate(
        load: () => Completer<StartupTarget>().future,
        startupTimeout: const Duration(milliseconds: 100),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(S.startupOffline), findsOneWidget);
    expect(find.text(S.retry), findsOneWidget);
  });

  testWidgets('a late startup cannot finish a newer retry', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final attempts = <Completer<StartupTarget>>[];
    await tester.pumpWidget(
      StartupGate(
        load: () {
          final attempt = Completer<StartupTarget>();
          attempts.add(attempt);
          return attempt.future;
        },
        startupTimeout: const Duration(milliseconds: 500),
      ),
    );
    await tester.pump();
    expect(attempts, hasLength(1));

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text(S.startupOffline), findsOneWidget);

    await tester.tap(find.text(S.retry));
    await tester.pump();
    expect(attempts, hasLength(2));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    attempts.first.complete((
      currentRoute: null,
      onboardingDone: false,
      backendReady: false,
      initialDesign: null,
    ));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(S.startupOffline), findsNothing);

    attempts.last.complete((
      currentRoute: null,
      onboardingDone: false,
      backendReady: false,
      initialDesign: null,
    ));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(S.startupOffline), findsOneWidget);
  });
}
