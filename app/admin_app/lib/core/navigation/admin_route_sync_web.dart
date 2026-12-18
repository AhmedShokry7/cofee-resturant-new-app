import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'admin_route_sync.dart';

AdminRouteSync createAdminRouteSync() => _BrowserAdminRouteSync();

class _BrowserAdminRouteSync implements AdminRouteSync {
  _BrowserAdminRouteSync() {
    web.window.addEventListener('popstate', _onPopState);
  }

  static const _queryKey = 'admin';
  final StreamController<String?> _routeChanges =
      StreamController<String?>.broadcast();
  late final JSFunction _onPopState = _handlePopState.toJS;

  void _handlePopState(web.Event _) => _routeChanges.add(currentDestination);

  @override
  String? get currentDestination =>
      Uri.tryParse(web.window.location.href)?.queryParameters[_queryKey];

  @override
  Stream<String?> get routeChanges => _routeChanges.stream;

  @override
  void selectDestination(String id) {
    final uri = Uri.parse(web.window.location.href);
    final query = Map<String, String>.from(uri.queryParameters)
      ..[_queryKey] = id;
    web.window.history.pushState(
      null,
      '',
      uri.replace(queryParameters: query).toString(),
    );
  }

  @override
  void dispose() {
    web.window.removeEventListener('popstate', _onPopState);
    unawaited(_routeChanges.close());
  }
}
