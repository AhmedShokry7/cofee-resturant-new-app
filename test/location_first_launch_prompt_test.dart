import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A new installation is asked once after Welcome is already visible.
void main() {
  test('first-run prompts do not hold the splash before Welcome', () {
    final splash = File(
      'lib/features/splash/presentation/views/splash_view.dart',
    ).readAsStringSync();
    final permissionCall = splash.indexOf('requestPermissions().catchError');
    final navigation = splash.indexOf(
      'Navigator.of(context).pushReplacementNamed(widget.targetRoute)',
    );
    expect(permissionCall, greaterThanOrEqualTo(0));
    expect(
      splash,
      contains(
        'this.firstLaunchPermissionRequester = requestFirstLaunchPermissions',
      ),
    );
    expect(navigation, greaterThanOrEqualTo(0));
    expect(permissionCall, greaterThan(navigation));
    // Not gated on the Welcome route: a first launch resuming elsewhere must
    // still get its once-only location + notification prompts.
    expect(splash, isNot(contains('widget.targetRoute == WelcomePage')));

    final bootstrap = File('lib/core/startup/app_bootstrap.dart')
        .readAsStringSync();
    expect(bootstrap, contains("'first_launch_permissions_requested'"));
    expect(
      bootstrap,
      contains('LocationPermissionService.requestForUserIntent()'),
    );
    expect(
      bootstrap,
      contains('FirebaseMessaging.instance.requestPermission()'),
    );
  });

  test(
    'cached location checks stay silent; explicit location action requests',
    () {
      final source = File(
        'lib/features/location/presentation/widgets/location_picker.dart',
      ).readAsStringSync();
      final cachedStart = source.indexOf(
        'Future<Position?> _lastKnownPosition()',
      );
      final permissionCheckStart = source.indexOf(
        'Future<bool> _hasPermission()',
      );
      final actionStart = source.indexOf('_devicePosition() async {');
      expect(cachedStart, greaterThanOrEqualTo(0));
      expect(permissionCheckStart, greaterThan(cachedStart));
      expect(actionStart, greaterThan(permissionCheckStart));
      final cachedLookup = source.substring(cachedStart, permissionCheckStart);
      expect(cachedLookup, isNot(contains('requestPermission')));
      expect(cachedLookup, contains('_hasPermission()'));
      expect(
        source.substring(permissionCheckStart, actionStart),
        contains('LocationPermissionService.hasPermission'),
      );
      final actionEnd = source.indexOf('on TimeoutException', actionStart);
      expect(actionEnd, greaterThan(actionStart));
      expect(
        source.substring(actionStart, actionEnd),
        contains('LocationPermissionService.requestForUserIntent'),
      );
    },
  );

  test('in-app push settings keep their explicit permission request', () {
    final source = File(
      'lib/features/notifications/data/services/push_service.dart',
    ).readAsStringSync();
    final actionStart = source.indexOf('static Future<bool> setEnabled(');
    expect(actionStart, greaterThanOrEqualTo(0));
    expect(
      source.substring(actionStart),
      contains('FirebaseMessaging.instance.requestPermission()'),
    );
  });
}
