import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/features/hr/dashboard/hr_dashboard_repository.dart';

import 'helpers/stub_supabase_client.dart';

void main() {
  test('counts only unreviewed weekly-rest items in selected branch', () async {
    final client = StubSupabaseFunctions(
      responses: {
        'admin_hr_dashboard': {
          'pending': {'leave_requests': 2},
        },
        'admin_hr_reference': {
          'branches': [
            {'id': 'branch-1'},
          ],
        },
        'admin_hr_weekly_rest_dashboard': [
          {'staff_id': 's1', 'week_start': '2026-12-14', 'reviewed_at': null},
          {
            'staff_id': 's2',
            'week_start': '2026-12-14',
            'reviewed_at': '2026-12-20T12:00:00Z',
          },
        ],
        'admin_hr_obligation_dashboard': {'overdue': 3, 'due_soon': 2},
      },
    );
    final result = await SupabaseHrDashboardRepository(client: client)
        .load(branchId: 'branch-1');
    final pending = result['pending'] as Map;

    expect(client.events, [
      'rpc:admin_hr_dashboard',
      'rpc:admin_hr_reference',
      'rpc:admin_hr_weekly_rest_dashboard',
      'rpc:admin_hr_obligation_dashboard',
    ]);
    expect(client.params['admin_hr_weekly_rest_dashboard'], {
      'p_branch_id': 'branch-1',
    });
    expect(client.params['admin_hr_obligation_dashboard'], {
      'p_as_of': null,
      'p_branch_id': 'branch-1',
    });
    expect(pending['leave_requests'], 2);
    expect(pending['weekly_rest_reviews'], 1);
    expect(pending['obligations_overdue'], 3);
    expect(pending['obligations_due_soon'], 2);
  });

  test(
    'treats missing permission or rollout RPC as no extra dashboard data',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_dashboard': {
            'pending': {'leave_requests': 1},
          },
          'admin_hr_reference': {'branches': []},
          'admin_hr_obligation_dashboard': {'overdue': 0, 'due_soon': 0},
        },
        errors: {
          'admin_hr_weekly_rest_dashboard': const PostgrestException(
            message: 'function unavailable',
            code: 'PGRST202',
          ),
          'admin_hr_obligation_dashboard': const PostgrestException(
            message: 'permission or function unavailable',
            code: '42501',
          ),
        },
      );
      final result = await SupabaseHrDashboardRepository(client: client).load();
      expect((result['pending'] as Map)['weekly_rest_reviews'], 0);
      expect(
        (result['pending'] as Map).containsKey('obligations_overdue'),
        isFalse,
      );
    },
  );

  test('does not hide an unexpected dashboard audit failure', () async {
    final client = StubSupabaseFunctions(
      responses: {
        'admin_hr_dashboard': {'pending': {}},
        'admin_hr_reference': {'branches': []},
      },
      errors: {
        'admin_hr_weekly_rest_dashboard': const PostgrestException(
          message: 'database unavailable',
          code: 'XX000',
        ),
      },
    );
    await expectLater(
      SupabaseHrDashboardRepository(client: client).load(),
      throwsA(isA<PostgrestException>()),
    );
  });

  test('does not hide an unexpected obligation summary failure', () async {
    final client = StubSupabaseFunctions(
      responses: {
        'admin_hr_dashboard': {'pending': {}},
        'admin_hr_reference': {'branches': []},
        'admin_hr_weekly_rest_dashboard': [],
      },
      errors: {
        'admin_hr_obligation_dashboard': const PostgrestException(
          message: 'database unavailable',
          code: 'XX000',
        ),
      },
    );
    await expectLater(
      SupabaseHrDashboardRepository(client: client).load(),
      throwsA(isA<PostgrestException>()),
    );
  });
}
