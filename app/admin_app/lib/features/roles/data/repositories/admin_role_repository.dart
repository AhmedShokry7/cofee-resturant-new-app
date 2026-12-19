import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/roles/data/models/admin_role.dart';
import 'package:admin_app/features/roles/domain/repositories/role_repository.dart';

class AdminRoleRepository implements RoleRepository {
  AdminRoleRepository([this._client]);

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? SupabaseService.client;

  @override
  Future<List<AdminRole>> loadRoles() async {
    final response = await _supabase.rpc('admin_roles');
    if (response is List) {
      return response
          .whereType<Map>()
          .map((row) => AdminRole.fromJson(Map<String, dynamic>.from(row)))
          .toList(growable: false);
    }
    return const <AdminRole>[];
  }

  @override
  Future<List<Map<String, dynamic>>> loadPermissions() async {
    final response = await _supabase.rpc('admin_permissions');
    if (response is List) {
      return response
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList(growable: false);
    }
    return const <Map<String, dynamic>>[];
  }

  @override
  Future<void> setRolePermission(
    String roleId,
    String code,
    bool granted,
  ) async {
    await _supabase.rpc(
      'admin_set_role_permission',
      params: {
        'p_role_id': roleId,
        'p_permission_code': code,
        'p_granted': granted,
      },
    );
  }

  @override
  Future<String> createRole({
    required String nameAr,
    required String nameEn,
    required String description,
    required List<String> permissionCodes,
  }) async {
    final response = await _supabase.rpc(
      'admin_create_role',
      params: {
        'p_name_ar': nameAr,
        'p_name_en': nameEn,
        'p_description': description,
        'p_permission_codes': permissionCodes,
      },
    );
    return '$response';
  }

  @override
  Future<void> updateRole({
    required String roleId,
    required String nameAr,
    required String nameEn,
    required String description,
    required List<String> permissionCodes,
  }) async {
    await _supabase.rpc(
      'admin_update_role',
      params: {
        'p_role_id': roleId,
        'p_name_ar': nameAr,
        'p_name_en': nameEn,
        'p_description': description,
        'p_permission_codes': permissionCodes,
      },
    );
  }

  @override
  Future<void> deleteRole(String roleId) async {
    await _supabase.rpc('admin_delete_role', params: {'p_role_id': roleId});
  }
}
