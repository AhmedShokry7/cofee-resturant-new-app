import 'dart:convert';

import 'package:admin_app/features/customers/data/repositories/admin_customer_repository.dart';
import 'package:admin_app/features/staff/data/repositories/admin_staff_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('customer export retrieves complete results in bounded pages', () async {
    final offsets = <int>[];
    final client = SupabaseClient(
      'https://admin.test',
      'anon-key',
      httpClient: MockClient((request) async {
        final body = jsonDecode(request.body) as Map;
        final offset = body['p_offset'] as int;
        offsets.add(offset);
        final count = offset == 0 ? 100 : 3;
        final rows = List.generate(
          count,
          (index) => _customer(
            'c${offset + index}',
            'Customer ${offset + index}',
            true,
          ),
        );
        return _response(request, {'rows': rows, 'total': 103}, 200);
      }),
    );
    addTearDown(client.dispose);

    final exported = await AdminCustomerRepository(client)
        .loadCustomersForExport(search: '', filter: 'all');

    expect(exported, hasLength(103));
    expect(offsets, [0, 100]);
  });

  test('customer paging falls back only when the new RPC is absent', () async {
    final paths = <String>[];
    final client = SupabaseClient(
      'https://admin.test',
      'anon-key',
      httpClient: MockClient((request) async {
        paths.add(request.url.path);
        if (request.url.path.endsWith('/admin_customer_directory')) {
          return _response(request, {
            'code': 'PGRST202',
            'message':
                'Could not find the function public.admin_customer_directory',
          }, 404);
        }
        if (request.url.path.endsWith('/admin_customers')) {
          return _response(request, [
            _customer('a', 'Ahmed One', true),
            _customer('b', 'Ahmed Two', true),
            _customer('c', 'Sara Three', false),
          ], 200);
        }
        return _response(request, const [], 200);
      }),
    );
    addTearDown(client.dispose);
    final repository = AdminCustomerRepository(client);

    final first = await repository.loadCustomerPage(
      search: 'Ahmed',
      filter: 'buyers',
      limit: 1,
      offset: 0,
    );
    final second = await repository.loadCustomerPage(
      search: 'Ahmed',
      filter: 'buyers',
      limit: 1,
      offset: 1,
    );

    expect(first.total, 2);
    expect(first.rows.single.id, 'a');
    expect(second.rows.single.id, 'b');
    expect(
      paths.where((path) => path.endsWith('/admin_customer_directory')),
      hasLength(1),
    );
    expect(
      paths.where((path) => path.endsWith('/admin_customers')),
      hasLength(2),
    );
  });

  test('staff paging fallback preserves server authorization errors', () async {
    final client = SupabaseClient(
      'https://admin.test',
      'anon-key',
      httpClient: MockClient(
        (request) async => _response(request, {
          'code': '42501',
          'message': 'missing permission: admin.staff.read',
        }, 403),
      ),
    );
    addTearDown(client.dispose);
    final repository = AdminStaffRepository(client);

    await expectLater(
      repository.loadStaffPage(
        search: '',
        status: 'all',
        roleCodes: const [],
        permissionCodes: const [],
        statusCodes: const [],
        limit: 8,
        offset: 0,
      ),
      throwsA(isA<PostgrestException>()),
    );
  });
}

Map<String, dynamic> _customer(String id, String name, bool hasOrder) => {
  'id': id,
  'full_name': name,
  'email': '$id@example.test',
  'phone': null,
  'orders_count': hasOrder ? 1 : 0,
  'total_spent': hasOrder ? 12 : 0,
  'is_vip': false,
  'is_blacklisted': false,
};

http.Response _response(http.BaseRequest request, Object body, int status) =>
    http.Response(
      jsonEncode(body),
      status,
      request: request,
      headers: const {'content-type': 'application/json'},
    );
