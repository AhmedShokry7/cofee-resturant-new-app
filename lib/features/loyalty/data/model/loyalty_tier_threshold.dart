import 'package:new_coffee/core/data/db_values.dart';
import 'package:new_coffee/core/locale/app_strings.dart';

class LoyaltyTierThreshold {
  const LoyaltyTierThreshold({
    required this.tier,
    required this.sortOrder,
    required this.minimumLifetimePoints,
  });

  final String tier;
  final int sortOrder;
  final int? minimumLifetimePoints;

  String get label => S.tierLabel(tier);

  factory LoyaltyTierThreshold.fromDatabase(Map<String, dynamic> row) =>
      LoyaltyTierThreshold(
        tier: Db.text(row['tier']),
        sortOrder: Db.asInt(row['sort_order']),
        minimumLifetimePoints: row['minimum_lifetime_points'] == null
            ? null
            : Db.asInt(row['minimum_lifetime_points']),
      );
}
