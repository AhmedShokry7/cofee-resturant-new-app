import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

/// Stable one-pixel tile for widget tests; it never contacts a map provider.
class NoNetworkTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      const AssetImage('assets/images/moon.png');
}
