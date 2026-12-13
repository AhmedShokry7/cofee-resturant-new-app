import 'package:geolocator/geolocator.dart';

/// Permission checks for customer location features.
///
/// Checking a cached location never opens an OS dialog. The request method is
/// called only after an explicit customer action, such as tapping “use my
/// current location” in an address form.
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
      permission = await Geolocator.requestPermission();
    }
    return permission;
  }
}
