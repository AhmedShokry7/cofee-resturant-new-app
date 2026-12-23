import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_inventory_draft.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_inventory_filters.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_inventory_item.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_inventory_material_option.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_inventory_metrics.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_stock_movement.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_stock_movement_draft.dart';
import 'package:admin_app/features/inventory/domain/entities/admin_stock_movement_metrics.dart';
import 'package:admin_app/features/inventory/domain/entities/inventory_category_mutation_outcome.dart';
import 'package:admin_app/features/inventory/domain/entities/inventory_material_save_outcome.dart';
import 'package:admin_app/features/inventory/domain/entities/inventory_movement_outcome.dart';
import 'package:admin_app/features/inventory/domain/entities/inventory_mutation_outcome.dart';
import 'package:admin_app/features/inventory/domain/repositories/inventory_repository.dart';

/// Raw-material inventory and its movement ledger.
class AdminInventoryRepository implements InventoryRepository {
  AdminInventoryRepository([this._client]);

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? SupabaseService.client;

  @override
  Future<AdminInventoryPage> loadPage({
    String? search,
    String? category,
    String? status,
    String? branchId,
    int page = 0,
    int pageSize = 10,
  }) async {
    final response = await _supabase.rpc(
      'admin_inventory_directory',
      params: {
        'p_search': _blankToNull(search),
        'p_category': _blankToNull(category),
        'p_status': _blankToNull(status),
        'p_branch_id': _blankToNull(branchId),
        'p_limit': pageSize,
        'p_offset': page * pageSize,
      },
    );
    final payload = _requireMap(response, 'admin_inventory_directory');
    _requireNumber(payload, 'total', 'admin_inventory_directory');
    final rows = _requireRows(
      payload['rows'],
      'admin_inventory_directory.rows',
      requiredFields: const <String>[
        'id',
        'name_ar',
        'unit',
        'unit_cost',
        'reorder_level',
        'quantity_on_hand',
        'stock_value',
        'status',
      ],
      numericFields: const <String>[
        'unit_cost',
        'reorder_level',
        'quantity_on_hand',
        'stock_value',
      ],
    );
    return AdminInventoryPage.fromJson(<String, dynamic>{
      ...payload,
      'rows': rows,
    });
  }

  @override
  Future<AdminInventoryMetrics> loadMetrics({String? branchId}) async {
    final response = await _supabase.rpc(
      'admin_inventory_metrics',
      params: {'p_branch_id': _blankToNull(branchId)},
    );
    final payload = _requireMap(response, 'admin_inventory_metrics');
    _requireNumbers(payload, const <String>[
      'total',
      'low',
      'out',
      'stock_value',
      'categories',
      'branches',
    ], 'admin_inventory_metrics');
    return AdminInventoryMetrics.fromJson(payload);
  }

  @override
  Future<AdminInventoryFilters> loadFilters() async {
    final response = await _supabase.rpc('admin_inventory_filters');
    final payload = _requireMap(response, 'admin_inventory_filters');
    _requireRows(
      payload['branches'],
      'admin_inventory_filters.branches',
      requiredFields: const <String>['id', 'code', 'name_ar', 'name_en'],
    );
    _requireRows(
      payload['categories'],
      'admin_inventory_filters.categories',
      requiredFields: const <String>['value', 'count'],
      numericFields: const <String>['count'],
    );
    return AdminInventoryFilters.fromJson(payload);
  }

  @override
  Future<InventoryCategoryMutationOutcome> createInventoryCategory(
    String name,
  ) => _mutateCategory('admin_create_inventory_category', {'p_name': name});

  @override
  Future<InventoryCategoryMutationOutcome> renameInventoryCategory({
    required String currentName,
    required String newName,
  }) => _mutateCategory('admin_rename_inventory_category', {
    'p_current_name': currentName,
    'p_new_name': newName,
  });

  @override
  Future<InventoryCategoryMutationOutcome> deleteInventoryCategory({
    required String name,
    String? reassignTo,
  }) => _mutateCategory('admin_delete_inventory_category', {
    'p_name': name,
    'p_reassign_to': reassignTo,
  });

  Future<InventoryCategoryMutationOutcome> _mutateCategory(
    String function,
    Map<String, dynamic> params,
  ) async {
    try {
      final response = await _supabase.rpc(function, params: params);
      if (_isOk(response)) return InventoryCategoryMutationOutcome.success;
      return switch (_reason(response)) {
        'invalid_name' => InventoryCategoryMutationOutcome.invalidName,
        'duplicate_name' => InventoryCategoryMutationOutcome.duplicateName,
        'not_found' => InventoryCategoryMutationOutcome.notFound,
        'invalid_target' || 'reassignment_required' =>
          InventoryCategoryMutationOutcome.invalidTarget,
        _ => InventoryCategoryMutationOutcome.failed,
      };
    } on PostgrestException catch (error) {
      return error.code == '42501'
          ? InventoryCategoryMutationOutcome.permissionDenied
          : InventoryCategoryMutationOutcome.failed;
    } catch (_) {
      return InventoryCategoryMutationOutcome.failed;
    }
  }

  @override
  Future<List<AdminInventoryMaterialOption>> searchMaterials({
    String? search,
    String? branchId,
    int limit = 30,
  }) async {
    final response = await _supabase.rpc(
      'admin_inventory_material_options',
      params: {
        'p_search': _blankToNull(search),
        'p_branch_id': _blankToNull(branchId),
        'p_limit': limit,
      },
    );
    return _requireRows(
          response,
          'admin_inventory_material_options',
          requiredFields: const <String>[
            'id',
            'name_ar',
            'unit',
            'unit_cost',
            'reorder_level',
            'quantity_on_hand',
          ],
          numericFields: const <String>[
            'unit_cost',
            'reorder_level',
            'quantity_on_hand',
          ],
        )
        .map(
          (row) => AdminInventoryMaterialOption.fromJson(
            Map<String, dynamic>.from(row),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<InventoryMaterialSaveOutcome> saveMaterial(
    AdminInventoryDraft draft,
  ) async {
    try {
      final response = await _supabase.rpc(
        'admin_save_inventory_material',
        params: {'p_material': draft.toJson()},
      );
      if (_isOk(response)) return InventoryMaterialSaveOutcome.saved;
      return switch (_reason(response)) {
        'duplicate_sku' => InventoryMaterialSaveOutcome.duplicateSku,
        'invalid_name' => InventoryMaterialSaveOutcome.invalidName,
        'invalid_sku' => InventoryMaterialSaveOutcome.invalidSku,
        'invalid_category' => InventoryMaterialSaveOutcome.invalidCategory,
        'invalid_unit' => InventoryMaterialSaveOutcome.invalidUnit,
        'invalid_cost' => InventoryMaterialSaveOutcome.invalidCost,
        'invalid_reorder' => InventoryMaterialSaveOutcome.invalidReorder,
        'invalid_notes' => InventoryMaterialSaveOutcome.invalidNotes,
        'unit_locked' => InventoryMaterialSaveOutcome.unitLocked,
        'not_found' => InventoryMaterialSaveOutcome.notFound,
        _ => InventoryMaterialSaveOutcome.failed,
      };
    } on PostgrestException catch (error) {
      return error.code == '42501'
          ? InventoryMaterialSaveOutcome.permissionDenied
          : InventoryMaterialSaveOutcome.failed;
    } catch (_) {
      return InventoryMaterialSaveOutcome.failed;
    }
  }

  @override
  Future<InventoryMutationOutcome> deleteMaterial(String materialId) async {
    try {
      final response = await _supabase.rpc(
        'admin_delete_inventory_material',
        params: {'p_material_id': materialId},
      );
      if (_isOk(response)) return InventoryMutationOutcome.success;
      return switch (_reason(response)) {
        'not_found' => InventoryMutationOutcome.notFound,
        'has_movements' => InventoryMutationOutcome.hasMovements,
        'has_stock' => InventoryMutationOutcome.hasStock,
        'in_use' => InventoryMutationOutcome.inUse,
        _ => InventoryMutationOutcome.failed,
      };
    } on PostgrestException catch (error) {
      return error.code == '42501'
          ? InventoryMutationOutcome.permissionDenied
          : InventoryMutationOutcome.failed;
    } catch (_) {
      return InventoryMutationOutcome.failed;
    }
  }

  @override
  Future<InventoryMovementOutcome> recordMovement(
    AdminStockMovementDraft draft,
  ) async {
    try {
      final response = await _supabase.rpc(
        'admin_record_inventory_movement',
        params: {'p_movement': draft.toJson()},
      );
      if (_isOk(response)) return InventoryMovementOutcome.success;
      return switch (_reason(response)) {
        'material_not_found' => InventoryMovementOutcome.materialNotFound,
        'invalid_branch' => InventoryMovementOutcome.invalidBranch,
        'invalid_type' => InventoryMovementOutcome.invalidType,
        'invalid_quantity' => InventoryMovementOutcome.invalidQuantity,
        'invalid_cost' => InventoryMovementOutcome.invalidCost,
        'insufficient_stock' => InventoryMovementOutcome.insufficientStock,
        'no_change' => InventoryMovementOutcome.noChange,
        _ => InventoryMovementOutcome.failed,
      };
    } on PostgrestException catch (error) {
      return switch (error.code) {
        '42501' => InventoryMovementOutcome.permissionDenied,
        'P0002' => InventoryMovementOutcome.invalidBranch,
        _ => InventoryMovementOutcome.failed,
      };
    } catch (_) {
      return InventoryMovementOutcome.failed;
    }
  }

  @override
  Future<AdminStockMovementPage> loadMovements({
    String? search,
    String? type,
    String? period,
    String? branchId,
    int page = 0,
    int pageSize = 10,
  }) async {
    final response = await _supabase.rpc(
      'admin_stock_movement_directory',
      params: {
        'p_search': _blankToNull(search),
        'p_type': _blankToNull(type),
        'p_period': _blankToNull(period),
        'p_branch_id': _blankToNull(branchId),
        'p_limit': pageSize,
        'p_offset': page * pageSize,
      },
    );
    final payload = _requireMap(response, 'admin_stock_movement_directory');
    _requireNumber(payload, 'total', 'admin_stock_movement_directory');
    final rows = _requireRows(
      payload['rows'],
      'admin_stock_movement_directory.rows',
      requiredFields: const <String>[
        'id',
        'movement_type',
        'quantity_delta',
        'balance_after',
        'unit_cost',
        'movement_value',
        'material_id',
        'material_name_ar',
        'unit',
        'branch_id',
        'branch_code',
        'branch_name_ar',
      ],
      numericFields: const <String>[
        'id',
        'quantity_delta',
        'balance_after',
        'unit_cost',
        'movement_value',
      ],
    );
    return AdminStockMovementPage.fromJson(<String, dynamic>{
      ...payload,
      'rows': rows,
    });
  }

  @override
  Future<AdminStockMovementMetrics> loadMovementMetrics({
    String? branchId,
    String? period,
  }) async {
    final response = await _supabase.rpc(
      'admin_stock_movement_metrics',
      params: {
        'p_branch_id': _blankToNull(branchId),
        'p_period': _blankToNull(period),
      },
    );
    final payload = _requireMap(response, 'admin_stock_movement_metrics');
    _requireNumbers(payload, const <String>[
      'total',
      'receipts',
      'issues',
      'waste',
      'counts',
      'received_value',
      'issued_value',
      'waste_value',
      'actors',
    ], 'admin_stock_movement_metrics');
    return AdminStockMovementMetrics.fromJson(payload);
  }

  static bool _isOk(Object? response) =>
      response is Map && response['ok'] == true;

  static String _reason(Object? response) =>
      response is Map ? '${response['reason'] ?? ''}' : '';

  static String? _blankToNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static Map<String, dynamic> _requireMap(Object? value, String operation) {
    if (value is! Map || value.keys.any((key) => key is! String)) {
      throw FormatException('Unexpected $operation response');
    }
    return Map<String, dynamic>.from(value);
  }

  static List<Map<String, dynamic>> _requireRows(
    Object? value,
    String operation, {
    List<String> requiredFields = const <String>[],
    List<String> numericFields = const <String>[],
  }) {
    if (value is! List) throw FormatException('Unexpected $operation response');
    final rows = <Map<String, dynamic>>[];
    for (final row in value) {
      if (row is! Map || row.keys.any((key) => key is! String)) {
        throw FormatException('Unexpected $operation row response');
      }
      final mapped = Map<String, dynamic>.from(row);
      if (requiredFields.any((field) => !mapped.containsKey(field)) ||
          numericFields.any((field) => mapped[field] is! num)) {
        throw FormatException('Unexpected $operation row response');
      }
      rows.add(mapped);
    }
    return rows;
  }

  static void _requireNumber(
    Map<String, dynamic> payload,
    String field,
    String operation,
  ) {
    if (payload[field] is! num) {
      throw FormatException('Unexpected $operation.$field response');
    }
  }

  static void _requireNumbers(
    Map<String, dynamic> payload,
    List<String> fields,
    String operation,
  ) {
    for (final field in fields) {
      _requireNumber(payload, field, operation);
    }
  }
}
