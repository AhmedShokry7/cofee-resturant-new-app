import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';

abstract interface class HrDashboardRepository {
  Future<Map<String, dynamic>> load({String? branchId});
}

class SupabaseHrDashboardRepository implements HrDashboardRepository {
  SupabaseHrDashboardRepository({this._client});
  final SupabaseClient? _client;
  SupabaseClient get client => _client ?? SupabaseService.client;

  @override
  Future<Map<String, dynamic>> load({String? branchId}) async {
    final results = await Future.wait<Object?>([
      client.rpc('admin_hr_dashboard', params: {'p_branch_id': branchId}),
      client.rpc('admin_hr_reference'),
    ]);
    final dashboard = _map(results.first);
    final reference = _map(results.last);
    Object? weeklyRestReviews;
    try {
      weeklyRestReviews = await client.rpc(
        'admin_hr_weekly_rest_dashboard',
        params: {'p_branch_id': branchId},
      );
    } on PostgrestException catch (error) {
      if (!{'42501', '42883', 'PGRST202'}.contains(error.code)) rethrow;
      weeklyRestReviews = const [];
    }
    Map<String, dynamic>? obligationSummary;
    try {
      obligationSummary = _map(
        await client.rpc(
          'admin_hr_obligation_dashboard',
          params: {'p_as_of': null, 'p_branch_id': branchId},
        ),
      );
    } on PostgrestException catch (error) {
      if (!{'42501', '42883', 'PGRST202'}.contains(error.code)) rethrow;
      obligationSummary = null;
    }
    final pending = _map(dashboard['pending']);
    final unreviewed = _rows(weeklyRestReviews)
        .where((row) => row['reviewed_at'] == null)
        .length;
    return {
      ...dashboard,
      'pending': {
        ...pending,
        'weekly_rest_reviews': unreviewed,
        if (obligationSummary != null) ...{
          'obligations_overdue': _count(obligationSummary['overdue']),
          'obligations_due_soon': _count(obligationSummary['due_soon']),
        },
      },
      '_branches': _rows(reference['branches']),
    };
  }

  int _count(Object? value) => value is num ? value.toInt() : 0;

  Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};

  List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? value
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList(growable: false)
      : const [];
}
