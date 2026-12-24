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
    required this.quantity,
    required this.note,
    required this.lines,
  });
  final String id,
      number,
      branchId,
      branchAr,
      branchEn,
      status,
      pickupDate,
      note;
  final int quantity;
  final List<({String nameAr, String nameEn, int quantity})> lines;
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
        quantity: (row['quantity'] as num).toInt(),
        note: row['customer_note'] as String? ?? '',
        lines: [
          for (final line in row['lines'] as List)
            (
              nameAr: line['name_ar'] as String,
              nameEn: line['name_en'] as String,
              quantity: (line['quantity'] as num).toInt(),
            ),
        ],
      );
}
