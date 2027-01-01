import 'package:admin_app/core/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class HrTalentRepository {
  Future<Map<String, dynamic>> load({String? branchId});
  Future<void> saveRequisition(Map<String, dynamic> values);
  Future<void> setRequisitionStatus(String id, String status);
  Future<void> addCandidate(Map<String, dynamic> values);
  Future<void> moveCandidate(Map<String, dynamic> values);
  Future<void> saveOnboardingTask(Map<String, dynamic> values);
  Future<Map<String, dynamic>> loadOrganization({String? branchId});
  Future<void> saveOrganizationUnit(Map<String, dynamic> values);
  Future<void> saveOrganizationPosition(Map<String, dynamic> values);
  Future<void> assignOrganizationPosition(Map<String, dynamic> values);
}

class SupabaseHrTalentRepository implements HrTalentRepository {
  SupabaseHrTalentRepository({SupabaseClient? client})
    : _client = client ?? SupabaseService.client;
  final SupabaseClient _client;

  @override
  Future<Map<String, dynamic>> load({String? branchId}) async {
    final raw = await _client.rpc(
      'admin_hr_people_workspace',
      params: {'p_branch_id': branchId},
    );
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  @override
  Future<void> saveRequisition(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_save_requisition', params: values);
  }

  @override
  Future<void> setRequisitionStatus(String id, String status) async {
    await _client.rpc(
      'admin_hr_set_requisition_status',
      params: {'p_id': id, 'p_status': status},
    );
  }

  @override
  Future<void> addCandidate(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_add_candidate', params: values);
  }

  @override
  Future<void> moveCandidate(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_move_candidate', params: values);
  }

  @override
  Future<void> saveOnboardingTask(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_save_onboarding_task', params: values);
  }

  @override
  Future<Map<String, dynamic>> loadOrganization({String? branchId}) async {
    final raw = await _client.rpc(
      'admin_hr_organization_workspace',
      params: {'p_branch_id': branchId},
    );
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  @override
  Future<void> saveOrganizationUnit(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_save_org_unit', params: values);
  }

  @override
  Future<void> saveOrganizationPosition(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_save_org_position', params: values);
  }

  @override
  Future<void> assignOrganizationPosition(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_assign_org_position', params: values);
  }
}
