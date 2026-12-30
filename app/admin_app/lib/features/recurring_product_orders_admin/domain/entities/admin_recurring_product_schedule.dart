class AdminRecurringProductItem {
  const AdminRecurringProductItem({
    required this.productId,
    required this.nameAr,
    required this.nameEn,
    required this.quantity,
    this.unitPrice,
    this.lineEstimate,
    this.available = true,
  });

  final String productId;
  final String nameAr;
  final String nameEn;
  final int quantity;
  final double? unitPrice;
  final double? lineEstimate;
  final bool available;

  factory AdminRecurringProductItem.fromJson(Map<String, dynamic> json) =>
      AdminRecurringProductItem(
        productId: json['product_id']?.toString() ?? '',
        nameAr: json['product_name_ar']?.toString() ?? '',
        nameEn: json['product_name_en']?.toString() ?? '',
        quantity: (json['quantity'] as num?)?.toInt() ?? 0,
        unitPrice: (json['unit_price'] as num?)?.toDouble(),
        lineEstimate: (json['line_estimate'] as num?)?.toDouble(),
        available: json['is_available'] != false,
      );
}

class AdminRecurringOccurrence {
  const AdminRecurringOccurrence({
    required this.id,
    required this.scheduledFor,
    required this.status,
    this.orderId,
    this.orderNumber,
  });

  final String id;
  final DateTime? scheduledFor;
  final String status;
  final String? orderId;
  final String? orderNumber;

  factory AdminRecurringOccurrence.fromJson(Map<String, dynamic> json) =>
      AdminRecurringOccurrence(
        id: json['id']?.toString() ?? '',
        scheduledFor: DateTime.tryParse(
          json['scheduled_for']?.toString() ?? '',
        ),
        status: json['status']?.toString() ?? 'unknown',
        orderId: json['order_id']?.toString(),
        orderNumber: json['order_number']?.toString(),
      );
}

class AdminRecurringProductSchedule {
  const AdminRecurringProductSchedule({
    required this.id,
    required this.status,
    required this.recurrenceType,
    required this.intervalValue,
    required this.branchId,
    required this.createdAt,
    this.name,
    this.customerName,
    this.customerPhone,
    this.branchNameAr,
    this.branchNameEn,
    this.nextRunAt,
    this.fulfillmentType = 'pickup',
    this.estimatedSubtotal = 0,
    this.estimatedTax = 0,
    this.estimatedDeliveryFee = 0,
    this.estimatedTotal = 0,
    this.pendingCount = 0,
    this.items = const [],
    this.occurrences = const [],
  });

  final String id;
  final String status;
  final String recurrenceType;
  final int intervalValue;
  final String branchId;
  final DateTime? createdAt;
  final String? name;
  final String? customerName;
  final String? customerPhone;
  final String? branchNameAr;
  final String? branchNameEn;
  final DateTime? nextRunAt;
  final String fulfillmentType;
  final double estimatedSubtotal;
  final double estimatedTax;
  final double estimatedDeliveryFee;
  final double estimatedTotal;
  final int pendingCount;
  final List<AdminRecurringProductItem> items;
  final List<AdminRecurringOccurrence> occurrences;

  factory AdminRecurringProductSchedule.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final rawRuns = json['runs'];
    final subtotal = (json['estimated_subtotal'] as num?)?.toDouble() ?? 0;
    final tax = (json['estimated_tax'] as num?)?.toDouble() ?? 0;
    final delivery = (json['estimated_delivery_fee'] as num?)?.toDouble() ?? 0;
    final total =
        (json['estimated_total'] as num?)?.toDouble() ??
        subtotal + tax + delivery;
    return AdminRecurringProductSchedule(
      id: json['id']?.toString() ?? '',
      status: json['status']?.toString() ?? 'unknown',
      recurrenceType: json['recurrence_type']?.toString() ?? 'weekly',
      intervalValue: (json['interval_value'] as num?)?.toInt() ?? 1,
      branchId: json['branch_id']?.toString() ?? '',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      name: json['name']?.toString(),
      customerName: json['customer_name']?.toString(),
      customerPhone: json['customer_phone']?.toString(),
      branchNameAr: json['branch_name_ar']?.toString(),
      branchNameEn: json['branch_name_en']?.toString(),
      nextRunAt: DateTime.tryParse(json['next_run_at']?.toString() ?? ''),
      fulfillmentType: json['fulfillment_type']?.toString() ?? 'pickup',
      estimatedSubtotal: subtotal,
      estimatedTax: tax,
      estimatedDeliveryFee: delivery,
      estimatedTotal: total,
      pendingCount: (json['pending_count'] as num?)?.toInt() ?? 0,
      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map(
                  (row) => AdminRecurringProductItem.fromJson(
                    Map<String, dynamic>.from(row),
                  ),
                )
                .toList(growable: false)
          : const [],
      occurrences: rawRuns is List
          ? rawRuns
                .whereType<Map>()
                .map(
                  (row) => AdminRecurringOccurrence.fromJson(
                    Map<String, dynamic>.from(row),
                  ),
                )
                .toList(growable: false)
          : const [],
    );
  }
}

class AdminRecurringProductSchedulePage {
  const AdminRecurringProductSchedulePage({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  final List<AdminRecurringProductSchedule> items;
  final int total;
  final int limit;
  final int offset;

  factory AdminRecurringProductSchedulePage.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawItems = json['items'];
    return AdminRecurringProductSchedulePage(
      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map(
                  (row) => AdminRecurringProductSchedule.fromJson(
                    Map<String, dynamic>.from(row),
                  ),
                )
                .toList(growable: false)
          : const [],
      total: (json['total'] as num?)?.toInt() ?? 0,
      limit: (json['limit'] as num?)?.toInt() ?? 25,
      offset: (json['offset'] as num?)?.toInt() ?? 0,
    );
  }
}
