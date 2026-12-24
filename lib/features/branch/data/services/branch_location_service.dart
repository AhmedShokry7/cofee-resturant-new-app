import 'package:geolocator/geolocator.dart';
import 'package:new_coffee/features/location/data/services/location_permission_service.dart';

/// Location is used only when there is no active remembered branch.
class BranchLocationService {
  static Future<({double latitude, double longitude})?> locate() async {
    final permission = await LocationPermissionService.requestForUserIntent();
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      return null;
    }
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var position = await Geolocator.getLastKnownPosition();
    if (position == null ||
        DateTime.now().difference(position.timestamp).abs() >
            const Duration(minutes: 15)) {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
    }
    return (latitude: position.latitude, longitude: position.longitude);
  }
}
