class DeliveryOrder {
  const DeliveryOrder(this.json);
  final Map<String, dynamic> json;
  String get id => '${json['id'] ?? ''}';
  String get number => '${json['order_number'] ?? ''}';
  String get branch =>
      '${json['branch_name_en'] ?? json['branch_name_ar'] ?? ''}';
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

  String get paymentMethod =>
      '${json['payment_method_en'] ?? json['payment_method_ar'] ?? ''}';
  String get paymentStatus => '${json['payment_status'] ?? ''}';
  String get total => '${json['grand_total'] ?? ''}';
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
  String get branch =>
      '${json['branch_name_en'] ?? json['branch_name_ar'] ?? ''}';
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
  String get branch =>
      '${json['branch_name_en'] ?? json['branch_name_ar'] ?? ''}';
  String get name => '${json['full_name'] ?? ''}';
  String get phone => '${json['phone'] ?? ''}';
  bool get exists => json['is_representative'] == true;
}

class DeliveryBranchSetting {
  const DeliveryBranchSetting(this.json);
  final Map<String, dynamic> json;
  String get branchId => '${json['branch_id']}';
  String get branch =>
      '${json['branch_name_en'] ?? json['branch_name_ar'] ?? ''}';
  String get policy => '${json['assignment_policy'] ?? 'on_accept'}';
}
