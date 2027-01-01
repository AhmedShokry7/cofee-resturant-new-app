import 'package:flutter/foundation.dart';

import 'package:new_coffee/core/data/db_values.dart';

/// Explicit push consent for the two marketing purposes used by the sender.
///
/// A marketing consent is separate from the operating system permission, the
/// account push switch, and the notification category switches.
@immutable
class PushMarketingConsents {
  const PushMarketingConsents({
    this.promotions = false,
    this.loyaltyMarketing = false,
  });

  final bool promotions;
  final bool loyaltyMarketing;

  bool valueOf(PushMarketingPurpose purpose) => switch (purpose) {
    PushMarketingPurpose.promotions => promotions,
    PushMarketingPurpose.loyaltyMarketing => loyaltyMarketing,
  };

  PushMarketingConsents copyWith({bool? promotions, bool? loyaltyMarketing}) =>
      PushMarketingConsents(
        promotions: promotions ?? this.promotions,
        loyaltyMarketing: loyaltyMarketing ?? this.loyaltyMarketing,
      );

  factory PushMarketingConsents.fromRows(Object? value) {
    if (value is! List) return const PushMarketingConsents();
    var promotions = false;
    var loyaltyMarketing = false;
    for (final row in value.whereType<Map>()) {
      if (Db.text(row['channel']) != 'push' ||
          Db.text(row['status']) != 'granted') {
        continue;
      }
      switch (Db.text(row['purpose'])) {
        case 'promotions':
          promotions = true;
          break;
        case 'loyalty_marketing':
          loyaltyMarketing = true;
          break;
      }
    }
    return PushMarketingConsents(
      promotions: promotions,
      loyaltyMarketing: loyaltyMarketing,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PushMarketingConsents &&
      other.promotions == promotions &&
      other.loyaltyMarketing == loyaltyMarketing;

  @override
  int get hashCode => Object.hash(promotions, loyaltyMarketing);
}

enum PushMarketingPurpose {
  promotions('promotions'),
  loyaltyMarketing('loyalty_marketing');

  const PushMarketingPurpose(this.value);

  final String value;
}
