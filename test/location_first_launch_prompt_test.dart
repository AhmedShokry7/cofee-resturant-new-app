import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A new installation is asked once after Welcome is already visible.
void main() {
  test('first-run prompts do not hold the splash before Welcome', () {
    final splash = File(
      'lib/features/splash/presentation/views/splash_view.dart',
    ).readAsStringSync();
    final permissionCall = splash.indexOf('requestPermissions()');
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
    expect(splash, contains('await branchForRefresh.load()'));

    final branchLocation = File(
      'lib/features/branch/data/services/branch_location_service.dart',
    ).readAsStringSync();
    expect(
      branchLocation,
      contains('LocationPermissionService.hasPermission()'),
    );
    expect(branchLocation, isNot(contains('requestForUserIntent()')));

    final bootstrap = File('lib/core/startup/app_bootstrap.dart')
        .readAsStringSync();
    expect(
      bootstrap,
      contains("'first_launch_native_permissions_v2_requested'"),
    );
    expect(
      bootstrap,
      contains('LocationPermissionService.requestForUserIntent()'),
    );
    expect(bootstrap, contains("'new_coffee/notification_permission'"));
    expect(bootstrap, contains("invokeMethod<bool>('requestFirstLaunch')"));
    expect(
      bootstrap,
      contains('FirebaseMessaging.instance.requestPermission()'),
    );
    expect(bootstrap, contains('locationResponded = granted != null'));
    expect(bootstrap, isNot(contains('showFirstLaunchPermissionRationale')));
    expect(bootstrap, isNot(contains('Duration(milliseconds: 600)')));

    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android.permission.POST_NOTIFICATIONS'));
    expect(manifest, contains('android.permission.ACCESS_FINE_LOCATION'));
    expect(
      manifest,
      isNot(contains('android.permission.ACCESS_BACKGROUND_LOCATION')),
    );
    final activity = File(
      'android/app/src/main/kotlin/com/example/new_coffee/MainActivity.kt',
    ).readAsStringSync();
    expect(activity, contains('Manifest.permission.POST_NOTIFICATIONS'));
    expect(activity, contains('Manifest.permission.ACCESS_FINE_LOCATION'));
    expect(activity, contains('requestFirstLaunch'));
    expect(activity, contains('requestPermissions('));
    expect(activity, contains('onRequestPermissionsResult('));
    expect(
      activity.indexOf('if (requestCode == LOCATION_PERMISSION_REQUEST'),
      lessThan(
        activity.indexOf('requestCode == NOTIFICATION_PERMISSION_REQUEST'),
      ),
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
