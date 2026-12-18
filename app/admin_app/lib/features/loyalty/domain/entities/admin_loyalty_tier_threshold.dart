import 'package:admin_app/features/loyalty/domain/entities/loyalty_json.dart';

class AdminLoyaltyTierThreshold {
  const AdminLoyaltyTierThreshold({
    required this.tier,
    required this.sortOrder,
    required this.minimumLifetimePoints,
  });

  final String tier;
  final int sortOrder;
  final int? minimumLifetimePoints;

  factory AdminLoyaltyTierThreshold.fromJson(Map<String, dynamic> json) =>
      AdminLoyaltyTierThreshold(
        tier: '${json['tier'] ?? ''}',
        sortOrder: loyaltyInt(json['sort_order']),
        minimumLifetimePoints: json['minimum_lifetime_points'] == null
            ? null
            : loyaltyInt(json['minimum_lifetime_points']),
      );

  Map<String, dynamic> toJson() => {
    'tier': tier,
    'minimum_lifetime_points': minimumLifetimePoints,
  };
}
