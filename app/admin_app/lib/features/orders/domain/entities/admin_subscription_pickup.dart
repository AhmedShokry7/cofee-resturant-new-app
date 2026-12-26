import 'package:admin_app/core/locale/app_locale.dart';

class AdminSubscriptionPickup {
  const AdminSubscriptionPickup({
    required this.id,
    required this.number,
    required this.branchId,
    required this.branchAr,
    required this.branchEn,
    required this.status,
    required this.pickupDate,
    this.createdAt,
    required this.quantity,
    required this.note,
    required this.lines,
    this.customerName = '',
    this.customerPhone = '',
    this.customerAvatarUrl,
  });
  final String id,
      number,
      branchId,
      branchAr,
      branchEn,
      status,
      pickupDate,
      note;
  final DateTime? createdAt;
  final String customerName, customerPhone;

  /// Signed display URL once the repository exchanged the stored private
  /// path; null when the customer has no photo (initials fallback).
  final String? customerAvatarUrl;
  final int quantity;
  final List<({String nameAr, String nameEn, int quantity, String? imageUrl})>
  lines;
  bool get isOpen => !{'completed', 'cancelled'}.contains(status);
  String get branchName => AppLocale.instance.isArabic ? branchAr : branchEn;
  factory AdminSubscriptionPickup.fromJson(Map<String, dynamic> row) =>
      AdminSubscriptionPickup(
        id: row['id'] as String,
        number: row['request_number'] as String,
        branchId: row['branch_id'] as String,
        branchAr: row['branch_name_ar'] as String,
        branchEn: row['branch_name_en'] as String,
        status: row['status'] as String,
        pickupDate: row['pickup_date'] as String,
        createdAt: DateTime.tryParse('${row['created_at'] ?? ''}'),
        quantity: (row['quantity'] as num).toInt(),
        note: row['customer_note'] as String? ?? '',
        customerName: row['customer_name'] as String? ?? '',
        customerPhone: row['customer_phone'] as String? ?? '',
        customerAvatarUrl:
            (row['customer_avatar_url'] as String?)?.trim().isNotEmpty == true
            ? (row['customer_avatar_url'] as String).trim()
            : null,
        lines: [
          for (final line in row['lines'] as List)
            (
              nameAr: line['name_ar'] as String,
              nameEn: line['name_en'] as String,
              quantity: (line['quantity'] as num).toInt(),
              imageUrl:
                  (line['image_url'] as String?)?.trim().isNotEmpty == true
                  ? (line['image_url'] as String).trim()
                  : null,
            ),
        ],
      );
}
