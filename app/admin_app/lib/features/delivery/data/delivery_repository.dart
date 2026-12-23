import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/delivery/domain/delivery_models.dart';

class DeliveryRepository {
  DeliveryRepository([SupabaseClient? client])
    : _client = client ?? SupabaseService.client;
  final SupabaseClient _client;

  Future<
    ({
      List<DeliveryOrder> orders,
      List<DeliveryRepresentative> representatives,
      List<DeliveryBranchSetting> settings,
    })
  >
  load() async {
    final raw = await _client.rpc('admin_delivery_center');
    if (raw is! Map) {
      throw const FormatException('Invalid delivery center response');
    }
    final data = Map<String, dynamic>.from(raw);
    final orders = _requiredRows(
      data['orders'],
      'admin_delivery_center.orders',
      const <String>[
        'id',
        'order_number',
        'branch_id',
        'status',
        'payment_status',
        'grand_total',
        'cash_due',
        'verified_paid',
        'verified_refunded',
      ],
    );
    for (var index = 0; index < orders.length; index++) {
      final path = 'admin_delivery_center.orders[$index]';
      _requiredText(orders[index], 'id', path);
      _requiredText(orders[index], 'order_number', path);
      _requiredText(orders[index], 'branch_id', path);
      _requiredText(orders[index], 'status', path);
      _requiredText(orders[index], 'payment_status', path);
      for (final field in const <String>[
        'grand_total',
        'cash_due',
        'verified_paid',
        'verified_refunded',
      ]) {
        _requiredNumber(orders[index], field, path);
      }
    }

    final representatives = _requiredRows(
      data['representatives'],
      'admin_delivery_center.representatives',
      const <String>[
        'id',
        'staff_id',
        'branch_id',
        'active',
        'availability',
        'capacity',
        'workload',
      ],
    );
    for (var index = 0; index < representatives.length; index++) {
      final path = 'admin_delivery_center.representatives[$index]';
      final row = representatives[index];
      for (final field in const <String>['id', 'staff_id', 'branch_id']) {
        _requiredText(row, field, path);
      }
      _requiredText(row, 'availability', path);
      _requiredBoolean(row, 'active', path);
      _requiredNumber(row, 'capacity', path);
      _requiredNumber(row, 'workload', path);
    }

    final settings = _requiredRows(
      data['settings'],
      'admin_delivery_center.settings',
      const <String>['branch_id', 'assignment_policy'],
    );
    for (var index = 0; index < settings.length; index++) {
      final path = 'admin_delivery_center.settings[$index]';
      _requiredText(settings[index], 'branch_id', path);
      _requiredText(settings[index], 'assignment_policy', path);
    }

    return (
      orders: orders.map(DeliveryOrder.new).toList(growable: false),
      representatives: representatives
          .map(DeliveryRepresentative.new)
          .toList(growable: false),
      settings: settings.map(DeliveryBranchSetting.new).toList(growable: false),
    );
  }

  Future<List<DeliveryStaffCandidate>> candidates() async {
    final raw = await _client.rpc('admin_delivery_staff_candidates');
    final rows = _requiredRows(
      raw,
      'admin_delivery_staff_candidates',
      const <String>['staff_id', 'branch_id', 'is_representative'],
    );
    for (var index = 0; index < rows.length; index++) {
      final path = 'admin_delivery_staff_candidates[$index]';
      _requiredText(rows[index], 'staff_id', path);
      _requiredText(rows[index], 'branch_id', path);
      _requiredBoolean(rows[index], 'is_representative', path);
    }
    return rows.map(DeliveryStaffCandidate.new).toList(growable: false);
  }

  Future<void> saveRepresentative({
    required String branchId,
    required String staffId,
    required bool active,
    required String availability,
    required int capacity,
    String notes = '',
  }) async {
    final response = await _client.rpc(
      'admin_delivery_save_representative',
      params: {
        'p_branch_id': branchId,
        'p_staff_id': staffId,
        'p_active': active,
        'p_availability': availability,
        'p_capacity': capacity,
        'p_notes': notes,
      },
    );
    final result = _requireMutationResponse(
      response,
      'admin_delivery_save_representative',
    );
    _requiredText(result, 'id', 'admin_delivery_save_representative');
  }

  Future<void> assign(String orderId, String staffId, {String? reason}) async {
    final response = await _client.rpc(
      'admin_delivery_assign_order',
      params: {
        'p_order_id': orderId,
        'p_staff_id': staffId,
        'p_reason': reason,
      },
    );
    _requireMutationResponse(response, 'admin_delivery_assign_order');
  }

  Future<void> setStatus(
    String orderId,
    String status, {
    String? reason,
  }) async {
    final response = await _client.rpc(
      'admin_delivery_set_status',
      params: {'p_order_id': orderId, 'p_status': status, 'p_reason': reason},
    );
    _requireMutationResponse(response, 'admin_delivery_set_status');
  }

  Future<Map<String, dynamic>> confirmCashCollection(
    String orderId, {
    required double collectedAmount,
    String? discrepancyReason,
  }) async {
    if (!collectedAmount.isFinite ||
        collectedAmount < 0 ||
        collectedAmount > 9999999999.99) {
      throw const FormatException('Invalid cash collection amount');
    }
    final response = await _client.rpc(
      'admin_delivery_confirm_cash_collection',
      params: {
        'p_order_id': orderId,
        'p_collected_amount': collectedAmount,
        'p_discrepancy_reason': discrepancyReason,
      },
    );
    final result = _requireMutationResponse(
      response,
      'admin_delivery_confirm_cash_collection',
    );
    _requiredText(
      result,
      'collection_id',
      'admin_delivery_confirm_cash_collection',
    );
    final status = _requiredText(
      result,
      'status',
      'admin_delivery_confirm_cash_collection',
    );
    if (!const <String>{'collected', 'short', 'over'}.contains(status)) {
      throw const FormatException('Invalid cash collection status');
    }
    if (result['duplicate'] == true) return result;

    final expected = _requiredNumber(
      result,
      'expected_amount',
      'admin_delivery_confirm_cash_collection',
    );
    final collected = _requiredNumber(
      result,
      'collected_amount',
      'admin_delivery_confirm_cash_collection',
    );
    if (expected <= 0 ||
        collected < 0 ||
        collected > 9999999999.99 ||
        (collected - collectedAmount).abs() > 0.005) {
      throw const FormatException('Invalid cash collection amounts');
    }
    final expectedStatus = collected < expected - 0.005
        ? 'short'
        : collected > expected + 0.005
        ? 'over'
        : 'collected';
    if (status != expectedStatus) {
      throw const FormatException('Cash collection result does not match');
    }
    return result;
  }

  Future<void> savePolicy(String branchId, String policy) async {
    final response = await _client.rpc(
      'admin_delivery_save_policy',
      params: {'p_branch_id': branchId, 'p_policy': policy},
    );
    _requireMutationResponse(response, 'admin_delivery_save_policy');
  }

  Future<void> recordHandover(
    String orderId,
    String channel,
    String action,
  ) async {
    final response = await _client.rpc(
      'admin_delivery_record_handover',
      params: {'p_order_id': orderId, 'p_channel': channel, 'p_action': action},
    );
    _requireMutationResponse(response, 'admin_delivery_record_handover');
  }

  static Map<String, dynamic> _requireMutationResponse(
    Object? value,
    String rpc,
  ) {
    if (value is! Map || value.keys.any((key) => key is! String)) {
      throw FormatException('Invalid $rpc mutation response');
    }
    final result = Map<String, dynamic>.from(value);
    if (result['ok'] != true) {
      throw FormatException('$rpc did not confirm the mutation');
    }
    for (final field in const <String>['duplicate', 'unchanged']) {
      if (result.containsKey(field) && result[field] is! bool) {
        throw FormatException('Invalid $rpc.$field');
      }
    }
    return result;
  }

  static List<Map<String, dynamic>> _requiredRows(
    Object? value,
    String path,
    List<String> requiredFields,
  ) {
    if (value is! List) throw FormatException('Invalid $path response');
    final rows = <Map<String, dynamic>>[];
    for (var index = 0; index < value.length; index++) {
      final raw = value[index];
      final rowPath = '$path[$index]';
      if (raw is! Map || raw.keys.any((key) => key is! String)) {
        throw FormatException('Invalid $rowPath row');
      }
      final row = Map<String, dynamic>.from(raw);
      for (final field in requiredFields) {
        if (!row.containsKey(field)) {
          throw FormatException('Missing $rowPath.$field');
        }
      }
      rows.add(row);
    }
    return rows;
  }

  static String _requiredText(
    Map<String, dynamic> row,
    String field,
    String path,
  ) {
    final value = row[field];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Invalid $path.$field');
    }
    return value;
  }

  static double _requiredNumber(
    Map<String, dynamic> row,
    String field,
    String path,
  ) {
    final value = row[field];
    if (value is! num || !value.isFinite) {
      throw FormatException('Invalid $path.$field');
    }
    return value.toDouble();
  }

  static void _requiredBoolean(
    Map<String, dynamic> row,
    String field,
    String path,
  ) {
    if (row[field] is! bool) {
      throw FormatException('Invalid $path.$field');
    }
  }
}
