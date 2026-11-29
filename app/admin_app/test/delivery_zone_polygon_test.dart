import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:admin_app/core/models/admin_delivery_zone.dart';
import 'package:admin_app/core/utils/delivery_zone_polygon.dart';

// Corners are written as (lng, lat) in the SQL tests; LatLng takes (lat, lng).
LatLng _p(double lng, double lat) => LatLng(lat, lng);

void main() {
  group('checkDeliveryZonePolygon', () {
    test('accepts a square, an L-shape and a triangle', () {
      expect(
        checkDeliveryZonePolygon([_p(0, 0), _p(4, 0), _p(4, 4), _p(0, 4)]),
        isNull,
      );
      expect(
        checkDeliveryZonePolygon([
          _p(0, 0),
          _p(4, 0),
          _p(4, 2),
          _p(2, 2),
          _p(2, 4),
          _p(0, 4),
        ]),
        isNull,
      );
      expect(checkDeliveryZonePolygon([_p(0, 0), _p(4, 0), _p(0, 4)]), isNull);
    });

    test('rejects fewer than three corners', () {
      expect(
        checkDeliveryZonePolygon([_p(0, 0), _p(1, 1)]),
        DeliveryZonePolygonIssue.tooFewCorners,
      );
    });

    test('rejects more corners than the server allows', () {
      final corners = [
        for (var i = 0; i <= kDeliveryZoneMaxCorners; i++)
          LatLng(
            30 +
                0.01 *
                    math.sin(2 * math.pi * i / (kDeliveryZoneMaxCorners + 1)),
            31 +
                0.01 *
                    math.cos(2 * math.pi * i / (kDeliveryZoneMaxCorners + 1)),
          ),
      ];
      expect(
        checkDeliveryZonePolygon(corners),
        DeliveryZonePolygonIssue.tooManyCorners,
      );
    });

    test('rejects a repeated corner next to another', () {
      expect(
        checkDeliveryZonePolygon([_p(0, 0), _p(0, 0), _p(4, 0), _p(0, 4)]),
        DeliveryZonePolygonIssue.repeatedCorner,
      );
    });

    test('rejects collinear corners with no area', () {
      expect(
        checkDeliveryZonePolygon([_p(0, 0), _p(1, 1), _p(2, 2)]),
        DeliveryZonePolygonIssue.zeroArea,
      );
    });

    test('rejects a self-crossing quadrilateral', () {
      expect(
        checkDeliveryZonePolygon([_p(0, 0), _p(4, 4), _p(4, 0), _p(0, 2)]),
        DeliveryZonePolygonIssue.selfIntersecting,
      );
    });

    test('rejects a corner that touches a non-adjacent edge', () {
      expect(
        checkDeliveryZonePolygon([
          _p(0, 0),
          _p(4, 0),
          _p(4, 4),
          _p(2, 0),
          _p(0, 4),
        ]),
        DeliveryZonePolygonIssue.selfIntersecting,
      );
    });
  });

  group('AdminDeliveryZone polygon JSON', () {
    test('serializes an explicitly closed GeoJSON ring', () {
      const zone = AdminDeliveryZone(
        id: '',
        nameAr: 'a',
        nameEn: 'a',
        deliveryFee: 0,
        minOrderAmount: 0,
        feeMethod: 'flat',
        polygon: [LatLng(0, 0), LatLng(0, 4), LatLng(4, 0)],
      );
      expect(zone.toPolygonGeoJson(), {
        'type': 'Polygon',
        'coordinates': [
          [
            [0.0, 0.0],
            [4.0, 0.0],
            [0.0, 4.0],
            [0.0, 0.0],
          ],
        ],
      });
    });

    test('round-trips through fromJson without the closing corner', () {
      final zone = AdminDeliveryZone.fromJson({
        'id': 'z1',
        'name_ar': 'a',
        'name_en': 'a',
        'fee_method': 'flat',
        'polygon': {
          'type': 'Polygon',
          'coordinates': [
            [
              [0.0, 0.0],
              [4.0, 0.0],
              [0.0, 4.0],
              [0.0, 0.0],
            ],
          ],
        },
        'priority': 7,
        'description': 'north',
      });
      expect(zone.isPolygon, isTrue);
      expect(zone.polygon, hasLength(3));
      expect(zone.priority, 7);
      expect(zone.description, 'north');
      expect(zone.toPolygonGeoJson()!['coordinates'], [
        [
          [0.0, 0.0],
          [4.0, 0.0],
          [0.0, 4.0],
          [0.0, 0.0],
        ],
      ]);
    });

    test('a radius zone has no polygon and defaults priority to 100', () {
      final zone = AdminDeliveryZone.fromJson({
        'id': 'z2',
        'fee_method': 'flat',
        'center_latitude': 30.0,
        'center_longitude': 31.0,
        'radius_km': 3,
      });
      expect(zone.isPolygon, isFalse);
      expect(zone.toPolygonGeoJson(), isNull);
      expect(zone.priority, 100);
    });
  });
}
