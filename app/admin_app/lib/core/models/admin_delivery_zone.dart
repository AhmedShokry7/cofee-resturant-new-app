import 'package:latlong2/latlong.dart';

class AdminDeliveryZone {
  const AdminDeliveryZone({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.deliveryFee,
    required this.minOrderAmount,
    this.estimatedMinutes,
    this.centerLatitude,
    this.centerLongitude,
    this.radiusKm,
    required this.feeMethod,
    this.feePerKm,
    this.maxDeliveryFee,
    this.freeDeliveryOver,
    this.isActive = true,
    this.polygon,
    this.priority = 100,
    this.description,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final double deliveryFee;
  final double minOrderAmount;
  final int? estimatedMinutes;
  final double? centerLatitude;
  final double? centerLongitude;
  final double? radiusKm;
  final String feeMethod;
  final double? feePerKm;
  final double? maxDeliveryFee;
  final double? freeDeliveryOver;
  final bool isActive;

  /// نقاط المنطقة المرسومة (بدون تكرار نقطة الإغلاق)، أو null للمنطقة الدائرية.
  final List<LatLng>? polygon;

  /// الأقل رقمًا يفوز عندما تغطي أكثر من منطقة للفرع نفس العنوان.
  final int priority;
  final String? description;

  bool get isPolygon => polygon != null;

  String nameFor(bool isArabic) => isArabic ? nameAr : nameEn;

  /// شكل GeoJSON الذي تقبله دالة admin_save_branch_delivery_zone، أو null.
  Map<String, dynamic>? toPolygonGeoJson() {
    final points = polygon;
    if (points == null || points.isEmpty) return null;
    final ring = <List<double>>[
      for (final point in points) [point.longitude, point.latitude],
      [points.first.longitude, points.first.latitude],
    ];
    return {
      'type': 'Polygon',
      'coordinates': [ring],
    };
  }

  AdminDeliveryZone copyWith({String? id, bool? isActive}) => AdminDeliveryZone(
    id: id ?? this.id,
    nameAr: nameAr,
    nameEn: nameEn,
    deliveryFee: deliveryFee,
    minOrderAmount: minOrderAmount,
    estimatedMinutes: estimatedMinutes,
    centerLatitude: centerLatitude,
    centerLongitude: centerLongitude,
    radiusKm: radiusKm,
    feeMethod: feeMethod,
    feePerKm: feePerKm,
    maxDeliveryFee: maxDeliveryFee,
    freeDeliveryOver: freeDeliveryOver,
    isActive: isActive ?? this.isActive,
    polygon: polygon,
    priority: priority,
    description: description,
  );

  factory AdminDeliveryZone.fromJson(Map<String, dynamic> json) {
    return AdminDeliveryZone(
      id: '${json['id'] ?? ''}',
      nameAr: '${json['name_ar'] ?? ''}',
      nameEn: '${json['name_en'] ?? ''}',
      deliveryFee: (json['delivery_fee'] as num?)?.toDouble() ?? 0,
      minOrderAmount: (json['min_order_amount'] as num?)?.toDouble() ?? 0,
      estimatedMinutes: (json['estimated_minutes'] as num?)?.toInt(),
      centerLatitude: (json['center_latitude'] as num?)?.toDouble(),
      centerLongitude: (json['center_longitude'] as num?)?.toDouble(),
      radiusKm: (json['radius_km'] as num?)?.toDouble(),
      feeMethod: '${json['fee_method'] ?? 'flat'}',
      feePerKm: (json['fee_per_km'] as num?)?.toDouble(),
      maxDeliveryFee: (json['max_delivery_fee'] as num?)?.toDouble(),
      freeDeliveryOver: (json['free_delivery_over'] as num?)?.toDouble(),
      isActive: json['is_active'] != false,
      polygon: _polygonFromGeoJson(json['polygon']),
      priority: (json['priority'] as num?)?.toInt() ?? 100,
      description: json['description'] as String?,
    );
  }
}

List<LatLng>? _polygonFromGeoJson(Object? raw) {
  if (raw is! Map) return null;
  final rings = raw['coordinates'];
  if (rings is! List || rings.isEmpty || rings.first is! List) return null;
  final points = <LatLng>[];
  for (final position in rings.first as List) {
    if (position is List &&
        position.length >= 2 &&
        position[0] is num &&
        position[1] is num) {
      points.add(
        LatLng(
          (position[1] as num).toDouble(),
          (position[0] as num).toDouble(),
        ),
      );
    }
  }
  // GeoJSON يكرر نقطة البداية في النهاية؛ نحذفها لأن الواجهة تعاملها ضمنيًا.
  if (points.length > 1 && points.first == points.last) points.removeLast();
  return points.isEmpty ? null : points;
}
