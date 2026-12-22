import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';
import 'hr_employee_case.dart';
import 'hr_employee_case_repository.dart';

class SupabaseHrEmployeeCaseRepository implements HrEmployeeCaseRepository {
  SupabaseHrEmployeeCaseRepository({this.client});

  final SupabaseClient? client;
  SupabaseClient get supabaseClient => client ?? SupabaseService.client;

  @override
  Future<HrEmployeeCaseHistory> load(String staffId) async {
    final raw = await supabaseClient.rpc(
      'admin_hr_employee_case_records',
      params: {'p_staff_id': staffId},
    );
    if (raw is! Map) throw const FormatException('Invalid employee case list');
    final rows = raw['records'] is List ? raw['records'] as List : const [];
    return HrEmployeeCaseHistory(
      requestedBy: raw['requested_by']?.toString(),
      records: rows
          .whereType<Map>()
          .map(
            (row) =>
                HrEmployeeCaseRecord.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<void> create({
    required String staffId,
    required String recordType,
    required DateTime recordedOn,
    required String title,
    required String details,
    String? sourceReference,
  }) async {
    await supabaseClient.rpc(
      'admin_hr_create_employee_case',
      params: {
        'p_staff_id': staffId,
        'p_record_type': recordType,
        'p_recorded_on': _date(recordedOn),
        'p_title': title.trim(),
        'p_details': details.trim(),
        'p_source_reference': sourceReference?.trim(),
      },
    );
  }

  @override
  Future<void> resolve({
    required String recordId,
    required String outcome,
    required String resolutionNote,
  }) async {
    await supabaseClient.rpc(
      'admin_hr_resolve_employee_case',
      params: {
        'p_record_id': recordId,
        'p_outcome': outcome,
        'p_resolution_note': resolutionNote.trim(),
      },
    );
  }

  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
