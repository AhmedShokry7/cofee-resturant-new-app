import 'dart:async';

import 'admin_route_sync.dart';

AdminRouteSync createAdminRouteSync() => const _NoopRouteSync();

class _NoopRouteSync implements AdminRouteSync {
  const _NoopRouteSync();

  @override
  String? get currentDestination => null;

  @override
  Stream<String?> get routeChanges => const Stream<String?>.empty();

  @override
  void selectDestination(String id) {}

  @override
  void dispose() {}
}
