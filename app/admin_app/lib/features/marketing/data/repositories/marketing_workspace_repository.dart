import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/carts/data/models/admin_cart.dart';

/// Server-backed data access for Marketing Cloud modules that sit alongside
/// the existing campaign lifecycle repository.
class MarketingWorkspaceRepository {
  MarketingWorkspaceRepository([this._client]);
  final SupabaseClient? _client;
  SupabaseClient get _db => _client ?? SupabaseService.client;

  Future<List<Map<String, dynamic>>> loadSegments() async =>
      _maps(await _db.schema('marketing').rpc('list_audience_segments'));

  Future<String> saveSegment({
    String? id,
    required String name,
    required String description,
    required Map<String, dynamic> definition,
  }) async {
    final result = await _db
        .schema('marketing')
        .rpc(
          'save_audience_segment',
          params: {
            'p_id': id,
            'p_name': name,
            'p_description': description,
            'p_definition': definition,
          },
        );
    return result.toString();
  }

  Future<int> previewSegment(Map<String, dynamic> definition) async {
    final result = await _db
        .schema('marketing')
        .rpc('preview_audience_segment', params: {'p_definition': definition});
    return (result as num).toInt();
  }

  Future<List<AdminCart>> loadAbandonedCarts() async =>
      _maps(await _db.schema('marketing').rpc('list_abandoned_carts'))
          .map(AdminCart.fromJson)
          .toList(growable: false);

  Future<List<Map<String, dynamic>>> loadProviderConnections() async {
    final rows = await _db
        .schema('marketing')
        .from('provider_connections')
        .select()
        .order('updated_at', ascending: false);
    return _maps(rows);
  }

  Future<List<Map<String, dynamic>>> loadWorkflows() async {
    final rows = await _db
        .schema('marketing')
        .from('workflows')
        .select(
          'id,name,description,template_code,status,current_version,updated_at',
        )
        .order('updated_at', ascending: false);
    return _maps(rows);
  }

  Future<Map<String, dynamic>> loadEventMetrics({
    DateTime? from,
    DateTime? to,
  }) async {
    final result = await _db
        .schema('marketing')
        .rpc(
          'analytics_summary',
          params: {
            'p_from': from?.toUtc().toIso8601String(),
            'p_to': to?.toUtc().toIso8601String(),
          },
        );
    if (result is Map) return Map<String, dynamic>.from(result);
    return const <String, dynamic>{};
  }

  List<Map<String, dynamic>> _maps(Object? value) {
    if (value is! List) return const [];
    return value.whereType<Map>().map(Map<String, dynamic>.from).toList();
  }
}
