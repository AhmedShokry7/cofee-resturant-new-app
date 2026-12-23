import 'package:flutter_map/flutter_map.dart';
import 'package:new_coffee/features/addresses/data/model/address_model.dart';

/// Optional display dependencies for the two address editors.
///
/// Production navigation can continue to pass an [AddressModel] directly.
/// Supplying a local tile provider lets visual and widget tests render the
/// actual map surface without calling a public tile server.
class AddressFormRouteArgs {
  const AddressFormRouteArgs({this.address, this.tileProvider});

  final AddressModel? address;
  final TileProvider? tileProvider;
}
