import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Permissions are requested after the customer chooses the related feature,
/// never merely by opening Welcome or sign-in.
void main() {
  test('Welcome and sign-in do not show OS permission prompts on entry', () {
    for (final path in [
      'lib/features/welcome/presentation/views/welcome_view.dart',
      'lib/features/auth/presentation/views/auth_page.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(source, isNot(contains('requestOnFirstLaunch')));
      expect(source, isNot(contains('requestPermissionOnFirstLaunch')));
    }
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

  test('push permission remains on the in-app settings action', () {
    final source = File(
      'lib/features/notifications/data/services/push_service.dart',
    ).readAsStringSync();
    expect(source, isNot(contains('requestPermissionOnFirstLaunch')));
    final actionStart = source.indexOf('static Future<bool> setEnabled(');
    expect(actionStart, greaterThanOrEqualTo(0));
    expect(
      source.substring(actionStart),
      contains('FirebaseMessaging.instance.requestPermission()'),
    );
  });
}
