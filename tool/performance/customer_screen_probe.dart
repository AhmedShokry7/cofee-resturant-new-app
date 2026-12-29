import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/app.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/navigation/app_routes.dart';
import 'package:new_coffee/core/navigation/root_navigator.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/auth/presentation/views/email_otp_page.dart';

import '../../test/support/customer_audit_routes.dart';

// Isolated app route probe. No bootstrap, Supabase initialization or network.
// Empty/error states are intentional; timings do not prove production loading.
Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  SupabaseService.enterPreviewMode();
  HttpOverrides.global = _NoNetwork();
  AppLocale.instance.setPreviewLanguage(AppLanguage.english);
  final errors = <String>[];
  FlutterError.onError = (details) {
    errors.add(details.exception.runtimeType.toString());
    emit({
      'event': 'framework_error',
      'type': details.exception.runtimeType.toString(),
    });
  };
  ui.PlatformDispatcher.instance.onError = (error, stack) {
    errors.add(error.runtimeType.toString());
    emit({'event': 'async_error', 'type': error.runtimeType.toString()});
    return true;
  };
  final frameTimes = <ui.FrameTiming>[];
  binding.addTimingsCallback(frameTimes.addAll);
  final startup = Stopwatch()..start();
  runApp(
    const MyApp(
      previewMode: true,
      onboardingDone: true,
      initialThemeMode: ThemeMode.light,
    ),
  );
  await binding.waitUntilFirstFrameRasterized;
  emit({
    'event': 'first_frame',
    'dartEntryToRasterMs': startup.elapsedMicroseconds / 1000,
    'scope':
        'offline preview; excludes native process launch and real bootstrap',
  });
  await Future<void>.delayed(const Duration(seconds: 3));
  final fixtures = customerAuditArgumentRoutes();
  final cases = <({String route, Object? arguments})>[
    for (final route in AppRoutes.routes.keys)
      if (!fixtures.any((f) => f.route == route))
        (
          route: route,
          arguments: route == EmailOtpPage.routeName
              ? const EmailOtpPageArgs(email: 'audit@example.invalid')
              : null,
        ),
    ...fixtures,
  ];
  const requestedRoutes = String.fromEnvironment('PERF_ROUTES');
  const requestedRoute = String.fromEnvironment('PERF_ROUTE');
  final routeFilter = requestedRoutes.isNotEmpty
      ? requestedRoutes.split(',').map((route) => route.trim()).toSet()
      : requestedRoute.isNotEmpty
      ? {requestedRoute}
      : <String>{};
  final selectedCases = routeFilter.isEmpty
      ? cases
      : cases.where((route) => routeFilter.contains(route.route)).toList();
  if (routeFilter.isNotEmpty && selectedCases.length != routeFilter.length) {
    final found = selectedCases.map((route) => route.route).toSet();
    final missing = routeFilter.difference(found).join(', ');
    throw StateError('PERF_ROUTE was not discovered: $missing');
  }
  const repetitions = int.fromEnvironment('PERF_REPEATS', defaultValue: 5);
  const settleMilliseconds = int.fromEnvironment(
    'PERF_SETTLE_MS',
    defaultValue: 1200,
  );
  for (final route in selectedCases) {
    final samples = <double>[];
    errors.clear();
    frameTimes.clear();
    for (var repeat = 0; repeat < repetitions; repeat++) {
      final watch = Stopwatch()..start();
      unawaited(
        rootNavigatorKey.currentState!.pushNamedAndRemoveUntil<void>(
          route.route,
          (_) => false,
          arguments: route.arguments,
        ),
      );
      await SchedulerBinding.instance.endOfFrame;
      samples.add(watch.elapsedMicroseconds / 1000);
      // Let animations run unchanged and allow delayed frame reports to arrive.
      await Future<void>.delayed(
        const Duration(milliseconds: settleMilliseconds),
      );
    }
    emit({
      'event': 'route',
      'route': route.route,
      'sampleCount': samples.length,
      'navigationToFrameSubmitMs': samples,
      'uiMs': [
        for (final f in frameTimes) f.buildDuration.inMicroseconds / 1000,
      ],
      'rasterMs': [
        for (final f in frameTimes) f.rasterDuration.inMicroseconds / 1000,
      ],
      'totalSpanMs': [
        for (final f in frameTimes) f.totalSpan.inMicroseconds / 1000,
      ],
      'rssBytes': ProcessInfo.currentRss,
      'imageCacheBytes': PaintingBinding.instance.imageCache.currentSizeBytes,
      'errors': [...errors],
      'conditions':
          'Profile/release emulator, English light, offline preview/synthetic arguments, $repetitions navigations; no tail-latency acceptance claim',
    });
  }
  emit({'event': 'complete', 'routes': selectedCases.length});
  binding.removeTimingsCallback(frameTimes.addAll);
}

var _sequence = 0;
void emit(Map<String, Object?> value) {
  final data = jsonEncode(value);
  final sequence = _sequence++;
  final count = (data.length / 700).ceil();
  for (var index = 0; index < count; index++) {
    final end = (index + 1) * 700;
    final part = data.substring(
      index * 700,
      end > data.length ? data.length : end,
    );
    // Keep each Android log line below logcat's truncation limit.
    // ignore: avoid_print
    print('SCREEN_PERF_CHUNK $sequence $index $count $part');
  }
}

class _NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      throw const SocketException('Offline performance probe');
}
