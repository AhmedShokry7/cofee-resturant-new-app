import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/core/services/supabase_service.dart';

abstract interface class HrObligationsRepository {
  Future<List<Map<String, dynamic>>> load();
  Future<List<Map<String, dynamic>>> loadStaff();
  Future<void> save(Map<String, dynamic> values);
}

class SupabaseHrObligationsRepository implements HrObligationsRepository {
  SupabaseHrObligationsRepository({SupabaseClient? client})
    : _client = client ?? SupabaseService.client;
  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> load() async =>
      _rows(await _client.rpc('admin_hr_employee_obligations'));

  @override
  Future<List<Map<String, dynamic>>> loadStaff() async =>
      _rows(await _client.rpc('admin_hr_obligation_staff'));

  @override
  Future<void> save(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_save_employee_obligation', params: values);
  }

  List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? value.whereType<Map>().map(Map<String, dynamic>.from).toList()
      : const [];
}
