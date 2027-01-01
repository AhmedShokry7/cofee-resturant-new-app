import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/features/hr/self_service/data/hr_self_service_repository.dart';

import 'helpers/stub_supabase_client.dart';

void main() {
  test(
    'records authenticated worker overtime consent and withdrawal',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'hr_my_overtime_consent': {
            'calendar_year': 2027,
            'used_hours': 720,
            'remaining_hours': 0,
            'consented': false,
          },
        },
      );
      final repository = SupabaseHrSelfServiceRepository(client: client);

      final status = await repository.loadMyOvertimeConsent();
      await repository.acceptOvertimeAbove720();
      await repository.revokeOvertimeAbove720Consent();

      expect(status['used_hours'], 720);
      expect(client.events, [
        'rpc:hr_my_overtime_consent',
        'rpc:hr_accept_overtime_above_720',
        'rpc:hr_revoke_overtime_above_720_consent',
      ]);
      expect(client.params['hr_my_overtime_consent'], {'p_year': null});
      expect(client.params['hr_accept_overtime_above_720'], {'p_year': null});
      expect(client.params['hr_revoke_overtime_above_720_consent'], {
        'p_year': null,
      });
    },
  );

  test('loads and acknowledges a worker-scoped overtime assignment', () async {
    final client = StubSupabaseFunctions(
      responses: {
        'hr_my_overtime_assignments': [
          {'id': 'assignment-1', 'work_date': '2027-01-03', 'received': false},
        ],
      },
    );
    final repository = SupabaseHrSelfServiceRepository(client: client);

    final assignments = await repository.loadMyOvertimeAssignments();
    await repository.acknowledgeOvertimeAssignment('assignment-1');

    expect(assignments.single['id'], 'assignment-1');
    expect(client.events, [
      'rpc:hr_my_overtime_assignments',
      'rpc:hr_acknowledge_overtime_assignment',
    ]);
    expect(client.params['hr_acknowledge_overtime_assignment'], {
      'p_assignment_id': 'assignment-1',
    });
  });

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

  test(
    'shows the recorded Article 91 delivery method on the worker notice',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'hr_my_damage_deductions': [
            {'source_id': 'notice-1', 'adjustment_id': 'adjustment-1'},
          ],
          'hr_my_damage_court_refunds': null,
          'hr_my_article91_notices': [
            {
              'discrepancy_id': 'notice-1',
              'delivery_method': 'In-person signed receipt',
              'acknowledged_at': null,
            },
          ],
        },
      );
      final repository = SupabaseHrSelfServiceRepository(client: client);

      final deductions = await repository.loadMyDamageDeductions();

      expect(
        deductions.single['notice_delivery_method'],
        'In-person signed receipt',
      );
      expect(client.events, [
        'rpc:hr_my_damage_deductions',
        'rpc:hr_my_damage_court_refunds',
        'rpc:hr_my_article91_notices',
      ]);
    },
  );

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

  test('records the worker break freedom response with the end RPC', () async {
    final client = StubSupabaseFunctions(
      responses: {
        'hr_break_end': {'id': 'session-1'},
      },
    );
    final repository = SupabaseHrSelfServiceRepository(client: client);

    await repository.endBreak(workerFree: false);

    expect(client.events, ['rpc:hr_break_end']);
    expect(client.params['hr_break_end'], {'p_worker_free': false});
  });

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
