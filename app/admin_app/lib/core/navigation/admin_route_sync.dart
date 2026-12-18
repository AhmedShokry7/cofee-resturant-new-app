import 'dart:async';

import 'package:flutter/foundation.dart';

import 'admin_route_sync_stub.dart'
    if (dart.library.html) 'admin_route_sync_web.dart'
    as implementation;

/// Keeps the admin shell's selected destination in the browser URL.
///
/// The selected HR leaf is stored in the `admin` query parameter so a manager
/// can bookmark or share a workspace and use browser back/forward navigation.
abstract interface class AdminRouteSync {
  String? get currentDestination;
  Stream<String?> get routeChanges;
  void selectDestination(String id);
  void dispose();

  static AdminRouteSync forPlatform() => kIsWeb
      ? implementation.createAdminRouteSync()
      : const _NoopAdminRouteSync();
}

class _NoopAdminRouteSync implements AdminRouteSync {
  const _NoopAdminRouteSync();

  @override
  String? get currentDestination => null;

  @override
  Stream<String?> get routeChanges => const Stream<String?>.empty();

  @override
  void selectDestination(String id) {}

  @override
  void dispose() {}
}
