import 'package:admin_app/features/hr/obligations/hr_obligation_summary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('summarizes due and overdue obligations in exact cents', () {
    final result = HrObligationSummary.fromRows([
      {
        'due_on': '2026-12-30',
        'status': 'planned',
        'expected_amount': '650.10',
      },
      {
        'due_on': '2027-01-20',
        'status': 'payment_pending',
        'expected_amount': '500',
        'confirmed_amount': '420.25',
      },
      {
        'due_on': '2027-03-01',
        'status': 'planned',
        'expected_amount': '1250.50',
      },
      {'due_on': '2027-01-10', 'status': 'paid', 'paid_amount': '10000'},
    ], DateTime(2026, 12, 31));
    expect(result.overdue, 1);
    expect(result.next30, 2);
    expect(result.cents30, 107035);
    expect(result.next90, 3);
    expect(result.cents90, 232085);
  });

  test('counts date-only obligation days without time-zone DST drift', () {
    final today = DateTime(2026, 3, 8);
    expect(daysUntilObligation(DateTime(2026, 3, 7), today), -1);
    expect(daysUntilObligation(DateTime(2026, 3, 8, 23), today), 0);
    expect(daysUntilObligation(DateTime(2026, 3, 9), today), 1);
  });
}
