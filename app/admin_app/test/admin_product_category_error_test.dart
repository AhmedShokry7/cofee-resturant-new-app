import 'dart:convert';

import 'package:admin_app/core/catalog/admin_product_exception.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/catalog/data/repositories/admin_product_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class _PostgrestFailureClient extends http.BaseClient {
  _PostgrestFailureClient(this.message);

  final String message;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = jsonEncode({
      'code': 'P0001',
      'message': message,
      'details': null,
      'hint': null,
    });
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(body)),
      400,
      headers: const {'content-type': 'application/json'},
      request: request,
    );
  }
}

void main() {
  test('unknown category delete errors never retain Postgres text', () async {
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-publishable-key',
      httpClient: _PostgrestFailureClient('SENTINEL_PRIVATE_DATABASE_DETAIL'),
    );
    addTearDown(client.dispose);
    final repository = AdminProductRepository(client);

    await expectLater(
      repository.deleteCategory('category-1'),
      throwsA(
        isA<AdminProductException>().having(
          (error) => error.message,
          'safe message',
          S.actionFailedUnexpectedly,
        ),
      ),
    );
  });
}
