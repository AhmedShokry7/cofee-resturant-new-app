import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/websites/domain/customer_website.dart';
import 'package:admin_app/features/websites/domain/customer_website_repository.dart';

/// Reads the public security-invoker bridge for engagement.customer_websites.
/// The pending database migration must authorize customer_websites.read;
/// this client gate is only a UX boundary, with server RLS as authority.
class SupabaseCustomerWebsiteRepository implements CustomerWebsiteRepository {
  SupabaseCustomerWebsiteRepository([this._client]);

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? SupabaseService.client;

  @override
  Future<CustomerWebsitePage> loadPage({
    required int page,
    required int pageSize,
    required String search,
  }) async {
    final normalizedSearch = _safeSearch(search);
    var query = _supabase
        .from('customer_websites')
        .select(
          'id,user_id,title,description,contact_email,contact_phone,theme,created_at,updated_at',
        );
    if (normalizedSearch.isNotEmpty) {
      final pattern = '%$normalizedSearch%';
      query = query.or(
        'title.ilike.$pattern,contact_email.ilike.$pattern,contact_phone.ilike.$pattern',
      );
    }
    final response = await query
        .order('created_at', ascending: false)
        .range(page * pageSize, page * pageSize + pageSize - 1)
        .count(CountOption.exact);
    final rows = response.data as List;
    return CustomerWebsitePage(
      records: rows
          .map((row) => _fromJson(Map<String, dynamic>.from(row as Map)))
          .toList(growable: false),
      totalCount: response.count,
    );
  }

  static String _safeSearch(String value) => value
      .trim()
      .replaceAll(RegExp(r'[^a-zA-Z0-9\u0600-\u06FF@._+\- ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static CustomerWebsite _fromJson(Map<String, dynamic> json) =>
      CustomerWebsite(
        id: json['id']?.toString() ?? '',
        userId: json['user_id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        contactEmail: json['contact_email']?.toString() ?? '',
        contactPhone: json['contact_phone']?.toString() ?? '',
        theme: json['theme']?.toString() ?? '',
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
        updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
      );
}
