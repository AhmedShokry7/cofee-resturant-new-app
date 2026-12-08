import 'package:admin_app/core/locale/app_locale.dart';

class DeliveryOrder {
  const DeliveryOrder(this.json);
  final Map<String, dynamic> json;
  String get id => '${json['id'] ?? ''}';
  String get number => '${json['order_number'] ?? ''}';
  String get branch => _localizedBranch(json);
  String get customer => '${json['customer_name'] ?? ''}';
  String get phone => '${json['customer_phone'] ?? ''}';
  String? get representativeId => json['representative_id']?.toString();
  String? get assignmentId => json['assignment_id']?.toString();
  String get status => '${json['delivery_status'] ?? 'unassigned'}';
  bool get assigned => assignmentId != null;
  String get address {
    final value = json['address'];
    if (value is! Map) return '';
    return [
      value['label'],
      value['details'],
      value['city'],
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(', ');
  }

  String get location {
    final value = json['address'];
    if (value is! Map) return '';
    final latitude = value['latitude'];
    final longitude = value['longitude'];
    if (latitude == null || longitude == null) return '';
    return '$latitude, $longitude';
  }

  String get paymentMethod {
    final arabic = AppLocale.instance.isArabic;
    final preferred = json[arabic ? 'payment_method_ar' : 'payment_method_en'];
    final fallback = json[arabic ? 'payment_method_en' : 'payment_method_ar'];
    for (final value in [preferred, fallback]) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return '—';
  }

  String get paymentStatus => '${json['payment_status'] ?? ''}';
  double get verifiedPaid => _amount(json['verified_paid']);
  double get verifiedRefunded => _amount(json['verified_refunded']);
  double get totalAmount => _amount(json['grand_total']);
  double get outstanding =>
      (totalAmount - verifiedPaid).clamp(0, double.infinity);
  String get paymentDisplayState {
    if (!json.containsKey('payment_status') || paymentStatus.isEmpty) {
      return 'unknown';
    }
    if (paymentStatus == 'failed') return 'failed';
    if (verifiedRefunded > 0) {
      final refundedBase = verifiedPaid > 0 ? verifiedPaid : totalAmount;
      return refundedBase > 0 && verifiedRefunded >= refundedBase
          ? 'refunded'
          : 'partially_refunded';
    }
    if (paymentStatus == 'refunded') return 'refunded';
    if (paymentCode == 'cash' && outstanding > 0) return 'cash_on_delivery';
    if (totalAmount > 0 && verifiedPaid >= totalAmount) return 'paid';
    if (verifiedPaid > 0) return 'partially_paid';
    if (paymentStatus == 'pending') return 'pending';
    if (paymentStatus == 'unpaid') return 'unpaid';
    return 'unknown';
  }

  String get total => '${json['grand_total'] ?? ''}';
  double get cashDueAmount => _amount(json['cash_due']);
  double get cashCollectedAmount =>
      _amount(cashCollection?['collected_amount']);
  String get cashDue => '${json['cash_due'] ?? 0}';
  bool get hasCashDue =>
      (json['cash_due'] as num?)?.toDouble().compareTo(0) == 1;
  bool get cashCollectionRequired => paymentCode == 'cash' && hasCashDue;
  Map<String, dynamic>? get cashCollection => json['cash_collection'] is Map
      ? Map<String, dynamic>.from(json['cash_collection'] as Map)
      : null;
  String get cashCollectionStatus => '${cashCollection?['status'] ?? ''}';
  String get cashCollected => '${cashCollection?['collected_amount'] ?? ''}';
  String get cashCollectionReason =>
      '${cashCollection?['discrepancy_reason'] ?? ''}';
  String get readiness => '${json['status'] ?? ''}';
  String get deliveryNotes => '${json['customer_note'] ?? ''}';
  String get representativeName => '${json['representative_name'] ?? ''}';
  String get representativePhone => '${json['representative_phone'] ?? ''}';
  String get branchAddress => '${json['branch_address'] ?? ''}';
  String get paymentCode => '${json['payment_method_code'] ?? ''}';
  String? get mapsUrl {
    final coords = location.split(',');
    if (coords.length != 2) return null;
    final lat = double.tryParse(coords[0].trim());
    final lon = double.tryParse(coords[1].trim());
    if (lat == null ||
        lon == null ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180) {
      return null;
    }
    return 'https://www.google.com/maps/search/?api=1&query=$lat%2C$lon';
  }

  List<String> get priorRepresentatives {
    final rows = json['prior_assignments'];
    if (rows is! List) return const [];
    return rows
        .whereType<Map>()
        .map((row) => '${row['representative_name'] ?? ''}')
        .where((name) => name.isNotEmpty)
        .toList(growable: false);
  }

  List<Map<String, dynamic>> get deliveryEvents {
    final value = json['delivery_events'];
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }
}

class DeliveryRepresentative {
  const DeliveryRepresentative(this.json);
  final Map<String, dynamic> json;
  String get id => '${json['id']}';
  String get staffId => '${json['staff_id']}';
  String get name => '${json['full_name'] ?? ''}';
  String get phone => '${json['phone'] ?? ''}';
  String get branchId => '${json['branch_id']}';
  String get branch => _localizedBranch(json);
  String get availability => '${json['availability'] ?? 'offline'}';
  int get workload => (json['workload'] as num?)?.toInt() ?? 0;
  int get capacity => (json['capacity'] as num?)?.toInt() ?? 0;
  bool get active => json['active'] == true;
}

class DeliveryStaffCandidate {
  const DeliveryStaffCandidate(this.json);
  final Map<String, dynamic> json;
  String get staffId => '${json['staff_id']}';
  String get branchId => '${json['branch_id']}';
  String get branch => _localizedBranch(json);
  String get name => '${json['full_name'] ?? ''}';
  String get phone => '${json['phone'] ?? ''}';
  bool get exists => json['is_representative'] == true;
}

String _localizedBranch(Map<String, dynamic> json) {
  final arabic = AppLocale.instance.isArabic;
  final preferred = json[arabic ? 'branch_name_ar' : 'branch_name_en'];
  final fallback = json[arabic ? 'branch_name_en' : 'branch_name_ar'];
  for (final value in [preferred, fallback]) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return arabic ? 'اسم الفرع غير متاح' : 'Branch unavailable';
}

double _amount(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

class DeliveryBranchSetting {
  const DeliveryBranchSetting(this.json);
  final Map<String, dynamic> json;
  String get branchId => '${json['branch_id']}';
  String get branch => _localizedBranch(json);
  String get policy => '${json['assignment_policy'] ?? 'on_accept'}';
}
