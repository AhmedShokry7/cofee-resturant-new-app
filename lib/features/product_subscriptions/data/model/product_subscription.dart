import 'package:new_coffee/core/data/db_values.dart';

class ProductSubscriptionItem {
  const ProductSubscriptionItem({
    required this.productId,
    required this.quantity,
    this.productNameAr,
    this.productNameEn,
    this.note,
    this.optionValueIds = const [],
  });
  final String productId;
  final int quantity;
  final String? productNameAr;
  final String? productNameEn;
  final String? note;
  final List<String> optionValueIds;
  factory ProductSubscriptionItem.fromJson(Map<String, dynamic> j) =>
      ProductSubscriptionItem(
        productId: Db.text(j['product_id']),
        quantity: Db.asInt(j['quantity'], fallback: 1),
        productNameAr: Db.textOrNull(j['product_name_ar']),
        productNameEn: Db.textOrNull(j['product_name_en']),
        note: Db.textOrNull(j['note']),
        optionValueIds: _optionIds(j['selected_options']),
      );

  static List<String> _optionIds(Object? raw) {
    if (raw is! Map) return const [];
    final ids = <String>{};
    for (final value in raw.values) {
      if (value is String && value.trim().isNotEmpty) ids.add(value.trim());
      if (value is List) {
        ids.addAll(
          value.whereType<String>().where((id) => id.trim().isNotEmpty),
        );
      }
    }
    return ids.toList()..sort();
  }
}

class ProductSubscriptionRun {
  const ProductSubscriptionRun({
    required this.id,
    required this.scheduledFor,
    this.status = 'pending',
    this.orderId,
    this.error,
  });

  final String id;
  final DateTime scheduledFor;
  final String status;
  final String? orderId;
  final String? error;

  factory ProductSubscriptionRun.fromJson(Map<String, dynamic> json) =>
      ProductSubscriptionRun(
        id: Db.text(json['id']),
        scheduledFor: Db.asDateTime(json['scheduled_for']),
        status: Db.text(json['status'], 'pending'),
        orderId: Db.textOrNull(json['order_id']),
        error: Db.textOrNull(json['error']),
      );
}

class ProductSubscription {
  const ProductSubscription({
    required this.id,
    required this.status,
    required this.frequency,
    this.intervalValue = 1,
    required this.branchId,
    this.branchNameAr,
    this.branchNameEn,
    this.name,
    this.nextRunAt,
    this.lastRunAt,
    this.fulfillmentType = 'pickup',
    this.deliveryAddressId,
    this.items = const [],
    this.pendingRuns = const [],
    this.runs = const [],
  });
  final String id;
  final String status;
  final String frequency;
  final int intervalValue;
  final String branchId;
  final String? branchNameAr;
  final String? branchNameEn;
  final String? name;
  final DateTime? nextRunAt;
  final DateTime? lastRunAt;
  final String fulfillmentType;
  final String? deliveryAddressId;
  final List<ProductSubscriptionItem> items;
  final List<ProductSubscriptionRun> pendingRuns;
  final List<ProductSubscriptionRun> runs;

  factory ProductSubscription.fromJson(Map<String, dynamic> j) {
    final rawItems = j['items'];
    final rawRuns = j['pending_runs'];
    final rawHistory = j['runs'];
    return ProductSubscription(
      id: Db.text(j['id']),
      status: Db.text(j['status'], 'active'),
      frequency: Db.text(j['recurrence_type'] ?? j['frequency'], 'weekly'),
      intervalValue: Db.asInt(j['interval_value'], fallback: 1),
      branchId: Db.text(j['branch_id']),
      branchNameAr: Db.textOrNull(j['branch_name_ar']),
      branchNameEn: Db.textOrNull(j['branch_name_en']),
      name: Db.textOrNull(j['name']),
      nextRunAt: Db.asDateTimeOrNull(j['next_run_at']),
      lastRunAt: Db.asDateTimeOrNull(j['last_run_at']),
      fulfillmentType: Db.text(j['fulfillment_type'], 'pickup'),
      deliveryAddressId: Db.textOrNull(j['delivery_address_id']),
      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map(
                  (e) => ProductSubscriptionItem.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .toList()
          : const [],
      pendingRuns: rawRuns is List
          ? rawRuns
                .whereType<Map>()
                .map(
                  (e) => ProductSubscriptionRun.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .toList()
          : const [],
      runs: rawHistory is List
          ? rawHistory
                .whereType<Map>()
                .map(
                  (e) => ProductSubscriptionRun.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .toList()
          : const [],
    );
  }
}
