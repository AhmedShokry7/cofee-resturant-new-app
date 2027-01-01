import 'package:admin_app/features/hr/schedules/data/supabase_hr_schedule_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/stub_supabase_client.dart';

void main() {
  test(
    'issues an overtime order with worker, branch, date, hours and reason',
    () async {
      final client = StubSupabaseFunctions();
      final repository = SupabaseHrScheduleRepository(supabaseClient: client);

      await repository.issueOvertimeAssignment(
        staffId: 'staff-1',
        branchId: 'branch-1',
        workDate: DateTime(2027, 1, 3),
        plannedHours: 2.5,
        reason: 'Cover the evening rush',
      );

      expect(client.events, ['rpc:admin_hr_issue_overtime_assignment']);
      expect(client.params['admin_hr_issue_overtime_assignment'], {
        'p_staff_id': 'staff-1',
        'p_branch_id': 'branch-1',
        'p_work_date': '2027-01-03',
        'p_planned_hours': 2.5,
        'p_reason': 'Cover the evening rush',
      });
    },
  );
}
