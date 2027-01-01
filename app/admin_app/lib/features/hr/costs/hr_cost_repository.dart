import 'package:admin_app/core/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class HrCostRepository {
  Future<List<Map<String, dynamic>>> load(DateTime asOf);
}

class SupabaseHrCostRepository implements HrCostRepository {
  SupabaseHrCostRepository({SupabaseClient? client})
    : _client = client ?? SupabaseService.client;
  final SupabaseClient _client;
  @override
  Future<List<Map<String, dynamic>>> load(DateTime asOf) async {
    final day =
        '${asOf.year.toString().padLeft(4, '0')}-${asOf.month.toString().padLeft(2, '0')}-${asOf.day.toString().padLeft(2, '0')}';
    final raw = await _client.rpc(
      'admin_hr_employee_cost_planning',
      params: {'p_as_of': day},
    );
    return raw is List
        ? raw.whereType<Map>().map(Map<String, dynamic>.from).toList()
        : const [];
  }
}
