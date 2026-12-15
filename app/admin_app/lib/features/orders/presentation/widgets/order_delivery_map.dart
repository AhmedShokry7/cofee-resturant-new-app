import 'package:admin_app/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_delivery_estimate.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_delivery_markers.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_distance_calculator.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

class OrderDeliveryMap extends StatelessWidget {
  const OrderDeliveryMap({
    super.key,
    required this.latitude,
    required this.longitude,
    this.branchLatitude,
    this.branchLongitude,
  });

  final double latitude, longitude;
  final double? branchLatitude, branchLongitude;

  @override
  Widget build(BuildContext context) {
    final delivery = LatLng(latitude, longitude);
    final branch = branchLatitude == null || branchLongitude == null
        ? null
        : LatLng(branchLatitude!, branchLongitude!);
    final distance = branch == null
        ? null
        : OrderDistanceCalculator.kilometers(
            branch.latitude,
            branch.longitude,
            delivery.latitude,
            delivery.longitude,
          );
    final height = (MediaQuery.sizeOf(context).height * .35)
        .clamp(220.0, 340.0)
        .toDouble();
    return AdminSectionCard(
      title: S.deliveryLocation,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: SizedBox(
              height: height,
              child: FlutterMap(
                options: MapOptions(initialCenter: delivery, initialZoom: 13),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'admin_app',
                  ),
                  if (branch != null)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: [branch, delivery],
                          strokeWidth: 3,
                          color: AppColor.adminAccent,
                        ),
                      ],
                    ),
                  OrderDeliveryMarkers(branch: branch, delivery: delivery),
                  SafeArea(
                    child: SimpleAttributionLayer(
                      builder: (_) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('flutter_map | © '),
                          const Text(
                            'OpenStreetMap contributors',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: AppFontSizes.size10),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          OrderDeliveryEstimate(distanceKm: distance),
        ],
      ),
    );
  }
}
