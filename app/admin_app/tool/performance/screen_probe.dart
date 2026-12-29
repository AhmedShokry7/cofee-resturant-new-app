import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:toastification/toastification.dart';
import 'package:admin_app/core/auth/admin_permission_scope.dart';
import 'package:admin_app/core/auth/admin_session.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/shell/presentation/models/admin_destinations.dart';
import 'package:admin_app/features/shell/presentation/models/admin_shell_layout_data.dart';
import 'package:admin_app/features/shell/presentation/views/admin_shell.dart';
import 'package:admin_app/features/shell/presentation/widgets/admin_mobile_layout.dart';
import 'package:admin_app/features/shell/presentation/widgets/admin_desktop_layout.dart';

// Profile-only synthetic shell probe. Never initializes Supabase or providers.
Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = _NoNetwork();
  final errors = <String>[];
  FlutterError.onError = (details) =>
      errors.add(details.exception.runtimeType.toString());
  ui.PlatformDispatcher.instance.onError = (error, stack) {
    errors.add(error.runtimeType.toString());
    return true;
  };
  const requestedRoute = String.fromEnvironment('PERF_ROUTE');
  final destinations = requestedRoute.isEmpty
      ? adminDestinations
      : adminDestinations
            .where((destination) => destination.id == requestedRoute)
            .toList(growable: false);
  if (requestedRoute.isNotEmpty && destinations.isEmpty) {
    throw StateError('PERF_ROUTE was not discovered: $requestedRoute');
  }
  final permissions = <String>{
    for (final d in destinations) ...[
      if (d.permission != null) d.permission!,
      ...d.anyPermissions,
      ...d.requiredPermissions,
    ],
  };
  final session = AdminSession(
    staffId: 'synthetic-staff',
    email: 'performance@example.invalid',
    fullName: 'Synthetic staff',
    status: 'active',
    roles: const [],
    canManageAllBranches: true,
    permissionScopes: [AdminPermissionScope(permissions: permissions.toList())],
  );
  final frames = <ui.FrameTiming>[];
  binding.addTimingsCallback(frames.addAll);
  runApp(
    ToastificationWrapper(
      child: MaterialApp(
        theme: ThemeClass.light(),
        home: AdminShell(session: session),
      ),
    ),
  );
  await binding.waitUntilFirstFrameRasterized;
  await Future<void>.delayed(const Duration(seconds: 2));
  for (final destination in destinations) {
    final samples = <double>[];
    errors.clear();
    frames.clear();
    for (var repeat = 0; repeat < 5; repeat++) {
      final data = _layout(binding.rootElement!);
      if (data == null) {
        emit({
          'event': 'blocked',
          'destination': destination.id,
          'reason': 'shell layout unavailable',
        });
        break;
      }
      if (repeat > 0) {
        data.onSelected(destination.id == 'dashboard' ? 'more' : 'dashboard');
        await binding.endOfFrame;
        await Future<void>.delayed(const Duration(milliseconds: 400));
        frames.clear();
      }
      final watch = Stopwatch()..start();
      _layout(binding.rootElement!)!.onSelected(destination.id);
      await binding.endOfFrame;
      samples.add(watch.elapsedMicroseconds / 1000);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
    }
    emit({
      'event': 'route',
      'route': destination.id,
      'navigationToFrameSubmitMs': samples,
      'uiMs': [for (final f in frames) f.buildDuration.inMicroseconds / 1000],
      'rasterMs': [
        for (final f in frames) f.rasterDuration.inMicroseconds / 1000,
      ],
      'rssBytes': ProcessInfo.currentRss,
      'errors': [...errors],
      'conditions': 'Android emulator Profile, synthetic staff, disconnected repositories; empty/error states, first visit then 4 cached revisits; frame arrays cover final revisit only; not real business/API verification',
    });
  }
  emit({'event': 'complete', 'routes': destinations.length});
  binding.removeTimingsCallback(frames.addAll);
}

AdminShellLayoutData? _layout(Element element) {
  final widget = element.widget;
  if (widget is AdminMobileLayout) return widget.data;
  if (widget is AdminDesktopLayout) return widget.data;
  AdminShellLayoutData? result;
  element.visitChildren((child) {
    result ??= _layout(child);
  });
  return result;
}

var _sequence = 0;
void emit(Map<String, Object?> value) {
  final data = jsonEncode(value), seq = _sequence++;
  final count = (data.length / 700).ceil();
  for (var i = 0; i < count; i++) {
    final end = (i + 1) * 700;
    // ignore: avoid_print
    print(
      'SCREEN_PERF_CHUNK $seq $i $count ${data.substring(i * 700, end > data.length ? data.length : end)}',
    );
  }
}

class _NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      throw const SocketException('Isolated screen probe');
}
