import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/hr/employment_history/hr_employment_change.dart';
import 'package:admin_app/features/hr/employment_history/hr_employment_history_repository.dart';

class SupabaseHrEmploymentHistoryRepository
    implements HrEmploymentHistoryRepository {
  SupabaseHrEmploymentHistoryRepository([SupabaseClient? client])
    : _client = client ?? SupabaseService.client;

  final SupabaseClient _client;

  @override
  Future<List<HrEmploymentChange>> load(String staffId) async {
    final raw = await _client.rpc<Object?>(
      'admin_hr_employment_history',
      params: <String, dynamic>{'p_staff_id': staffId},
    );
    if (raw is! Map || raw['history'] is! List) {
      throw const FormatException('Invalid employment history');
    }
    return (raw['history'] as List)
        .map((row) {
          if (row is! Map) {
            throw const FormatException('Invalid employment history row');
          }
          return HrEmploymentChange.fromJson(Map<String, dynamic>.from(row));
        })
        .toList(growable: false);
  }
}
