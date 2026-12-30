import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/recurring_product_orders_admin/domain/entities/admin_recurring_product_schedule.dart';

class AdminRecurringProductOrderRepository {
  AdminRecurringProductOrderRepository([this._client]);

  final SupabaseClient? _client;
  SupabaseClient get _db => _client ?? SupabaseService.client;

  Future<List<Map<String, dynamic>>> branches() async {
    final response = await _db.rpc(
      'admin_customer_product_subscription_branches',
    );
    if (response is! List) return const [];
    return response
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  Future<AdminRecurringProductSchedulePage> list({
    String? search,
    String? branchId,
    String? status,
    DateTime? from,
    DateTime? to,
    int limit = 25,
    int offset = 0,
  }) async {
    final response = await _db.rpc(
      'admin_list_customer_product_subscription_workspace',
      params: {
        'p_search': search?.trim().isEmpty == true ? null : search?.trim(),
        'p_branch_id': branchId,
        'p_status': status,
        'p_from': from?.toUtc().toIso8601String(),
        'p_to': to?.toUtc().toIso8601String(),
        'p_limit': limit,
        'p_offset': offset,
      },
    );
    if (response is! Map) {
      throw StateError('Recurring order schedules were not returned.');
    }
    return AdminRecurringProductSchedulePage.fromJson(
      Map<String, dynamic>.from(response),
    );
  }

  Future<bool> setStatus(String id, String status) async =>
      await _db.rpc(
        'admin_set_customer_product_subscription_status',
        params: {'p_id': id, 'p_status': status},
      ) ==
      true;
}
