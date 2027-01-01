import 'package:admin_app/core/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class HrHousingRepository {
  Future<List<Map<String, dynamic>>> load();
  Future<List<Map<String, dynamic>>> branches();
  Future<List<Map<String, dynamic>>> staff();
  Future<void> saveSite(Map<String, dynamic> values);
  Future<void> assign(Map<String, dynamic> values);
  Future<void> end(String occupancyId, DateTime date);
}

class SupabaseHrHousingRepository implements HrHousingRepository {
  SupabaseHrHousingRepository({SupabaseClient? client})
    : _client = client ?? SupabaseService.client;
  final SupabaseClient _client;
  List<Map<String, dynamic>> _rows(Object? raw) => raw is List
      ? raw.whereType<Map>().map(Map<String, dynamic>.from).toList()
      : const [];
  @override
  Future<List<Map<String, dynamic>>> load() async =>
      _rows(await _client.rpc('admin_hr_housing_overview'));
  @override
  Future<List<Map<String, dynamic>>> branches() async =>
      _rows(await _client.rpc('admin_hr_housing_branches'));
  @override
  Future<List<Map<String, dynamic>>> staff() async =>
      _rows(await _client.rpc('admin_hr_housing_staff'));
  @override
  Future<void> saveSite(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_save_housing_site', params: values);
  }

  @override
  Future<void> assign(Map<String, dynamic> values) async {
    await _client.rpc('admin_hr_assign_housing', params: values);
  }

  @override
  Future<void> end(String occupancyId, DateTime date) async {
    await _client.rpc(
      'admin_hr_end_housing_occupancy',
      params: {'p_id': occupancyId, 'p_ends_on': _day(date)},
    );
  }
}

String _day(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
