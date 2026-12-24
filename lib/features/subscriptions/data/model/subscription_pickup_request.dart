import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';

class SubscriptionPickupLine {
  const SubscriptionPickupLine({
    required this.productId,
    required this.nameAr,
    required this.nameEn,
    required this.quantity,
    this.imageUrl,
  });
  final String productId, nameAr, nameEn;
  final int quantity;
  final String? imageUrl;
  String get name => AppLocale.instance.isArabic ? nameAr : nameEn;
  factory SubscriptionPickupLine.fromJson(Map<String, dynamic> row) =>
      SubscriptionPickupLine(
        productId: row['product_id'] as String,
        nameAr: row['name_ar'] as String,
        nameEn: row['name_en'] as String,
        quantity: (row['quantity'] as num).toInt(),
        imageUrl: row['image_url'] as String?,
      );
}

/// A fulfilment ticket funded by existing cups, never a second sale/payment.
class SubscriptionPickupRequest {
  const SubscriptionPickupRequest({
    required this.id,
    required this.number,
    required this.subscriptionId,
    required this.branchId,
    required this.branchNameAr,
    required this.branchNameEn,
    required this.pickupDate,
    required this.status,
    required this.quantity,
    required this.remainingCups,
    required this.reservedCups,
    required this.lines,
    required this.createdAt,
    this.note = '',
    this.pickupCode,
  });
  final String id, number, subscriptionId, branchId, branchNameAr, branchNameEn;
  final String pickupDate, status, note;
  final String? pickupCode;
  final int quantity, remainingCups, reservedCups;
  final DateTime createdAt;
  final List<SubscriptionPickupLine> lines;
  String get branchName =>
      AppLocale.instance.isArabic ? branchNameAr : branchNameEn;
  bool get canCancel => status == 'pending';
  bool get isOpen => !{'completed', 'cancelled'}.contains(status);
  String get statusLabel => switch (status) {
    'pending' => S.pickupRequestPending,
    'preparing' => S.pickupRequestPreparing,
    'ready' => S.pickupRequestReady,
    'completed' => S.pickupRequestCollected,
    'cancelled' => S.pickupRequestCancelled,
    _ => S.pickupRequestPending,
  };
  factory SubscriptionPickupRequest.fromJson(Map<String, dynamic> row) =>
      SubscriptionPickupRequest(
        id: row['id'] as String,
        number: row['request_number'] as String,
        subscriptionId: row['subscription_id'] as String,
        branchId: row['branch_id'] as String,
        branchNameAr: row['branch_name_ar'] as String,
        branchNameEn: row['branch_name_en'] as String,
        pickupDate: row['pickup_date'] as String,
        status: row['status'] as String,
        note: row['customer_note'] as String? ?? '',
        quantity: (row['quantity'] as num).toInt(),
        pickupCode: row['pickup_code'] as String?,
        remainingCups: (row['remaining_cups'] as num).toInt(),
        reservedCups: (row['cups_reserved'] as num).toInt(),
        createdAt: DateTime.parse(row['created_at'] as String),
        lines: [
          for (final value in row['lines'] as List)
            SubscriptionPickupLine.fromJson(
              Map<String, dynamic>.from(value as Map),
            ),
        ],
      );
}

class PendingSubscriptionPickup {
  const PendingSubscriptionPickup(this.key, this.body);
  final String key;
  final Map<String, dynamic> body;
}
