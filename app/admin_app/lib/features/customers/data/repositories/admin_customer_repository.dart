import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/customers/customer_details_reader.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/services/admin_avatar_links.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer_page.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer_metrics.dart';
import 'package:admin_app/features/customers/domain/repositories/customer_repository.dart';
import 'package:admin_app/features/customers/presentation/models/customer_filter.dart';

class AdminCustomerRepository
    implements CustomerDetailsReader, CustomerRepository {
  AdminCustomerRepository([this._client]);

  final SupabaseClient? _client;
  bool? _directoryRpcAvailable;

  SupabaseClient get _supabase => _client ?? SupabaseService.client;

  @override
  Future<List<AdminCustomer>> loadCustomers() async {
    final response = await AdminAvatarLinks.signTree(
      await _supabase.rpc('admin_customers'),
      client: _supabase,
    );
    if (response is List) {
      return response
          .whereType<Map>()
          .map((row) => AdminCustomer.fromJson(Map<String, dynamic>.from(row)))
          .toList(growable: false);
    }
    return const <AdminCustomer>[];
  }

  /// Reads a complete filtered export in bounded server pages. The legacy
  /// full-list RPC remains the compatibility path until the directory RPC is
  /// deployed; normal export no longer depends on a single oversized response.
  @override
  Future<List<AdminCustomer>> loadCustomersForExport({
    required String search,
    required String filter,
  }) async {
    if (_directoryRpcAvailable == false) {
      return filterCustomers(
        await loadCustomers(),
        search: search,
        filter: CustomerFilter.values.firstWhere(
          (value) => value.name == filter,
          orElse: () => CustomerFilter.all,
        ),
      );
    }
    const pageSize = 100;
    final customers = <AdminCustomer>[];
    var offset = 0;
    int? expectedTotal;
    while (expectedTotal == null || offset < expectedTotal) {
      final page = await loadCustomerPage(
        search: search,
        filter: filter,
        limit: pageSize,
        offset: offset,
      );
      expectedTotal ??= page.total;
      if (page.rows.isEmpty && offset < expectedTotal) {
        throw StateError(
          'Customer export page ended before its reported total.',
        );
      }
      customers.addAll(page.rows);
      offset += page.rows.length;
      if (page.rows.length < pageSize) break;
    }
    if (customers.length != expectedTotal) {
      throw StateError('Customer export changed while pages were being read.');
    }
    return List<AdminCustomer>.unmodifiable(customers);
  }

  @override
  Future<AdminCustomerPage> loadCustomerPage({
    required String search,
    required String filter,
    required int limit,
    required int offset,
  }) async {
    if (_directoryRpcAvailable == false) {
      return _loadLegacyCustomerPage(
        search: search,
        filter: filter,
        limit: limit,
        offset: offset,
      );
    }
    try {
      final response = await AdminAvatarLinks.signTree(
        await _supabase.rpc(
          'admin_customer_directory',
          params: {
            'p_search': search.trim().isEmpty ? null : search.trim(),
            'p_filter': filter,
            'p_limit': limit.clamp(1, 100),
            'p_offset': offset < 0 ? 0 : offset,
          },
        ),
        client: _supabase,
      );
      return response is Map
          ? AdminCustomerPage.fromJson(Map<String, dynamic>.from(response))
          : const AdminCustomerPage();
    } on PostgrestException catch (error) {
      if (!_isMissingDirectoryRpc(error)) rethrow;
      _directoryRpcAvailable = false;
      return _loadLegacyCustomerPage(
        search: search,
        filter: filter,
        limit: limit,
        offset: offset,
      );
    }
  }

  Future<AdminCustomerPage> _loadLegacyCustomerPage({
    required String search,
    required String filter,
    required int limit,
    required int offset,
  }) async {
    final rows = filterCustomers(
      await loadCustomers(),
      search: search,
      filter: CustomerFilter.values.firstWhere(
        (value) => value.name == filter,
        orElse: () => CustomerFilter.all,
      ),
    );
    return AdminCustomerPage(
      rows: rows.skip(offset).take(limit.clamp(1, 100)).toList(growable: false),
      total: rows.length,
    );
  }

  bool _isMissingDirectoryRpc(PostgrestException error) =>
      error.code == '42883' ||
      error.code == 'PGRST202' ||
      error.code == '40414' ||
      (error.message.contains('Could not find the function') &&
          error.message.contains('admin_customer_directory'));

  @override
  Future<AdminCustomerMetrics> loadMetrics() async {
    final response = await _supabase.rpc('admin_customer_metrics');
    if (response is Map) {
      return AdminCustomerMetrics.fromJson(Map<String, dynamic>.from(response));
    }
    return AdminCustomerMetrics.empty;
  }

  @override
  Future<Map<String, dynamic>> loadCustomerDetails(String customerId) async {
    final response = await AdminAvatarLinks.signTree(
      await _supabase.rpc(
        'admin_customer_details',
        params: {'p_customer_id': customerId},
      ),
      client: _supabase,
    );
    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }
    // الدالة ترجع NULL على معرّف لا صفّ عميل له، فصف هنا كان يعرض بطاقة فارغة
    // كأنها حالة فراغ حقيقية. الرفض يستدعي مسار الفشل عند المنادِيَيْن: حوار
    // السجل وورقة الطلب.
    throw Exception(S.customerHistoryLoadFailed);
  }

  @override
  Future<void> updateCustomer(
    String customerId, {
    bool? isVip,
    bool? isBlacklisted,
    String? adminNotes,
  }) async {
    await _supabase.rpc(
      'admin_update_customer',
      params: {
        'p_customer_id': customerId,
        'p_is_vip': isVip,
        'p_is_blacklisted': isBlacklisted,
        'p_admin_notes': adminNotes,
      },
    );
  }
}
