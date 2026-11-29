import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// أسباب رفض مضلع منطقة التوصيل. تطابق قواعد core.validate_zone_polygon في
/// قاعدة البيانات، والخادم هو المرجع النهائي؛ هذه الفحوص لإظهار الخطأ فورًا.
enum DeliveryZonePolygonIssue {
  tooFewCorners,
  tooManyCorners,
  repeatedCorner,
  zeroArea,
  selfIntersecting,
}

const int kDeliveryZoneMaxCorners = 200;

/// يفحص نقاط المضلع (بدون تكرار نقطة الإغلاق) ويُرجع أول مشكلة، أو null.
DeliveryZonePolygonIssue? checkDeliveryZonePolygon(List<LatLng> corners) {
  final n = corners.length;
  if (n < 3) return DeliveryZonePolygonIssue.tooFewCorners;
  if (n > kDeliveryZoneMaxCorners) {
    return DeliveryZonePolygonIssue.tooManyCorners;
  }
  for (var i = 0; i < n; i++) {
    final next = corners[(i + 1) % n];
    if (corners[i].latitude == next.latitude &&
        corners[i].longitude == next.longitude) {
      return DeliveryZonePolygonIssue.repeatedCorner;
    }
  }

  var doubledArea = 0.0;
  for (var i = 0; i < n; i++) {
    final a = corners[i];
    final b = corners[(i + 1) % n];
    doubledArea += a.longitude * b.latitude - b.longitude * a.latitude;
  }
  if (doubledArea == 0) return DeliveryZonePolygonIssue.zeroArea;

  for (var i = 0; i < n; i++) {
    for (var j = i + 2; j < n; j++) {
      if (i == 0 && j == n - 1) continue; // ضلعان متجاوران عند الزاوية
      if (_segmentsTouch(
        corners[i],
        corners[(i + 1) % n],
        corners[j],
        corners[(j + 1) % n],
      )) {
        return DeliveryZonePolygonIssue.selfIntersecting;
      }
    }
  }
  return null;
}

double _orientation(LatLng a, LatLng b, LatLng c) =>
    (b.longitude - a.longitude) * (c.latitude - a.latitude) -
    (b.latitude - a.latitude) * (c.longitude - a.longitude);

bool _segmentsTouch(LatLng a, LatLng b, LatLng c, LatLng d) {
  final o1 = _orientation(a, b, c);
  final o2 = _orientation(a, b, d);
  final o3 = _orientation(c, d, a);
  final o4 = _orientation(c, d, b);
  if (o1 == 0 && o2 == 0) {
    return _boxesOverlap(a, b, c, d);
  }
  return o1.sign * o2.sign <= 0 && o3.sign * o4.sign <= 0;
}

bool _boxesOverlap(LatLng a, LatLng b, LatLng c, LatLng d) {
  bool overlap(double p1, double p2, double q1, double q2) =>
      math.max(math.min(p1, p2), math.min(q1, q2)) <=
      math.min(math.max(p1, p2), math.max(q1, q2));
  return overlap(a.longitude, b.longitude, c.longitude, d.longitude) &&
      overlap(a.latitude, b.latitude, c.latitude, d.latitude);
}
