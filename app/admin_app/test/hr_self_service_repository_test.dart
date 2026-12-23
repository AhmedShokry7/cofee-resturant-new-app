import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/features/hr/self_service/data/hr_self_service_repository.dart';

import 'helpers/stub_supabase_client.dart';

void main() {
  test(
    'loads branches, leave types and business time zone in one call',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_reference': {
            'branches': [
              {'id': 'branch-1'},
            ],
            'leave_types': [
              {'id': 'leave-1'},
            ],
            'settings': {'business_time_zone': 'Asia/Riyadh'},
          },
        },
      );
      final repository = SupabaseHrSelfServiceRepository(client: client);

      final reference = await repository.loadReference();

      expect(client.events, ['rpc:admin_hr_reference']);
      expect((reference['branches'] as List), hasLength(1));
      expect((reference['leave_types'] as List), hasLength(1));
      expect(
        (reference['settings'] as Map)['business_time_zone'],
        'Asia/Riyadh',
      );
    },
  );

  test('loads own request history through the scoped database RPC', () async {
    final client = StubSupabaseFunctions(
      responses: {
        'hr_my_requests': [
          {'id': 'leave-1', 'request_type': 'leave', 'status': 'pending'},
          {
            'id': 'correction-1',
            'request_type': 'attendance_correction',
            'status': 'approved',
          },
        ],
      },
    );
    final repository = SupabaseHrSelfServiceRepository(client: client);

    final requests = await repository.loadRequestHistory();

    expect(client.events, ['rpc:hr_my_requests']);
    expect(client.params.containsKey('hr_my_requests'), isFalse);
    expect(requests, hasLength(2));
    expect(requests.map((request) => request['request_type']), [
      'leave',
      'attendance_correction',
    ]);
  });

  test('treats an empty request history response as an empty list', () async {
    final repository = SupabaseHrSelfServiceRepository(
      client: StubSupabaseFunctions(responses: {'hr_my_requests': null}),
    );

    expect(await repository.loadRequestHistory(), isEmpty);
  });

  test(
    'loads only the employee attendance branches through its scoped RPC',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'hr_my_attendance_branches': [
            {'id': 'branch-1', 'name_en': 'Downtown'},
          ],
        },
      );
      final repository = SupabaseHrSelfServiceRepository(client: client);

      final branches = await repository.loadMyAttendanceBranches();

      expect(client.events, ['rpc:hr_my_attendance_branches']);
      expect(branches.single['id'], 'branch-1');
    },
  );

  test(
    'submits self correction as UTC using the configured business zone',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_request_attendance_correction': {'id': 'corr-1'},
        },
      );
      final repository = SupabaseHrSelfServiceRepository(client: client);

      await repository.requestAttendanceCorrection(
        staffId: 'staff-1',
        sessionId: 'session-1',
        clockInLocal: DateTime.utc(2026, 12, 20, 8),
        clockOutLocal: null,
        businessTimeZone: 'Asia/Riyadh',
        branchId: null,
        reason: 'Terminal unavailable',
      );

      expect(client.events, ['rpc:admin_hr_request_attendance_correction']);
      expect(client.params['admin_hr_request_attendance_correction'], {
        'p_staff_id': 'staff-1',
        'p_session_id': 'session-1',
        'p_clock_in': '2026-12-20 08:00:00 Asia/Riyadh',
        'p_clock_out': null,
        'p_reason': 'Terminal unavailable',
      });
    },
  );

  test(
    'submits a missing attendance request with an explicit branch',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'hr_request_missing_attendance': {'id': 'corr-2'},
        },
      );
      final repository = SupabaseHrSelfServiceRepository(client: client);

      await repository.requestAttendanceCorrection(
        staffId: 'staff-1',
        sessionId: null,
        clockInLocal: DateTime.utc(2026, 12, 20, 8),
        clockOutLocal: null,
        businessTimeZone: 'Asia/Riyadh',
        branchId: 'branch-2',
        reason: 'Missed clock-in',
      );

      expect(client.events, ['rpc:hr_request_missing_attendance']);
      expect(client.params['hr_request_missing_attendance'], {
        'p_branch_id': 'branch-2',
        'p_clock_in': '2026-12-20 08:00:00 Asia/Riyadh',
        'p_clock_out': null,
        'p_reason': 'Missed clock-in',
      });
    },
  );
}
