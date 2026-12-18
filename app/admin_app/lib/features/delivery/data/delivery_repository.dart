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
    List<Map<String, dynamic>> rows(String key) => data[key] is List
        ? (data[key] as List)
              .whereType<Map>()
              .map((row) => Map<String, dynamic>.from(row))
              .toList()
        : const [];
    return (
      orders: rows('orders').map(DeliveryOrder.new).toList(growable: false),
      representatives: rows('representatives')
          .map(DeliveryRepresentative.new)
          .toList(growable: false),
      settings: rows('settings')
          .map(DeliveryBranchSetting.new)
          .toList(growable: false),
    );
  }

  Future<List<DeliveryStaffCandidate>> candidates() async {
    final raw = await _client.rpc('admin_delivery_staff_candidates');
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((row) => DeliveryStaffCandidate(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<void> saveRepresentative({
    required String branchId,
    required String staffId,
    required bool active,
    required String availability,
    required int capacity,
    String notes = '',
  }) async {
    await _client.rpc(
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
  }

  Future<void> assign(String orderId, String staffId, {String? reason}) async =>
      _client.rpc(
        'admin_delivery_assign_order',
        params: {
          'p_order_id': orderId,
          'p_staff_id': staffId,
          'p_reason': reason,
        },
      );

  Future<void> setStatus(
    String orderId,
    String status, {
    String? reason,
  }) async => _client.rpc(
    'admin_delivery_set_status',
    params: {'p_order_id': orderId, 'p_status': status, 'p_reason': reason},
  );

  Future<Map<String, dynamic>> confirmCashCollection(
    String orderId, {
    required double collectedAmount,
    String? discrepancyReason,
  }) async {
    final response = await _client.rpc(
      'admin_delivery_confirm_cash_collection',
      params: {
        'p_order_id': orderId,
        'p_collected_amount': collectedAmount,
        'p_discrepancy_reason': discrepancyReason,
      },
    );
    if (response is! Map) {
      throw const FormatException('Invalid cash collection response');
    }
    return Map<String, dynamic>.from(response);
  }

  Future<void> savePolicy(String branchId, String policy) async => _client.rpc(
    'admin_delivery_save_policy',
    params: {'p_branch_id': branchId, 'p_policy': policy},
  );

  Future<void> recordHandover(
    String orderId,
    String channel,
    String action,
  ) async => _client.rpc(
    'admin_delivery_record_handover',
    params: {'p_order_id': orderId, 'p_channel': channel, 'p_action': action},
  );
}
