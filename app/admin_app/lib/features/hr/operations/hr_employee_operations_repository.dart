import 'package:admin_app/core/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class HrEmployeeOperationsRepository {
  Future<Map<String, dynamic>> load(String staffId);
  Future<void> createContract(Map<String, dynamic> values);
  Future<void> decideContract(String id, String decision, String note);
  Future<void> saveAsset(Map<String, dynamic> values);
  Future<void> assignAsset(Map<String, dynamic> values);
  Future<void> returnAsset(String assignmentId, DateTime date, String note);
}

class SupabaseHrEmployeeOperationsRepository
    implements HrEmployeeOperationsRepository {
  SupabaseHrEmployeeOperationsRepository({SupabaseClient? client})
    : _client = client ?? SupabaseService.client;
  final SupabaseClient _client;

  @override
  Future<Map<String, dynamic>> load(String staffId) async {
    final raw = await _client.rpc(
      'admin_hr_employee_operations',
      params: {'p_staff_id': staffId},
    );
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  @override
  Future<void> createContract(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_create_contract', params: values);
  }

  @override
  Future<void> decideContract(String id, String decision, String note) async {
    await _client.rpc(
      'admin_hr_decide_contract',
      params: {'p_id': id, 'p_decision': decision, 'p_note': note},
    );
  }

  @override
  Future<void> saveAsset(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_save_employee_asset', params: values);
  }

  @override
  Future<void> assignAsset(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_assign_employee_asset', params: values);
  }

  @override
  Future<void> returnAsset(
    String assignmentId,
    DateTime date,
    String note,
  ) async {
    final day =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    await _client.rpc(
      'admin_hr_return_employee_asset',
      params: {
        'p_assignment_id': assignmentId,
        'p_ends_on': day,
        'p_condition_note': note,
      },
    );
  }
}
