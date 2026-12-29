import 'dart:async';

import 'package:geolocator/geolocator.dart';

/// Permission checks for customer location features.
///
/// Checking a cached location never opens an OS dialog. The request method is
/// called from the first-launch native permission flow or after an explicit
/// customer action, such as tapping “use my current location” in an address
/// form.
class LocationPermissionService {
  LocationPermissionService._();

  static Future<bool> hasPermission() async {
    final permission = await Geolocator.checkPermission();
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  static Future<LocationPermission> requestForUserIntent() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      try {
        permission = await Geolocator.requestPermission().timeout(
          const Duration(seconds: 30),
        );
      } on TimeoutException {
        // The plugin can lose the sheet's result ("without a valid Activity
        // instance" in logcat) and never complete its future, even though
        // the customer answered. Fall back to the system's own state so
        // callers waiting on this request are not hung forever.
        permission = await Geolocator.checkPermission();
      }
    }
    return permission;
  }
}
