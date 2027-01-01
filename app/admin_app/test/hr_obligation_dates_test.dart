import 'package:admin_app/features/hr/obligations/hr_obligation_dates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('anchors the next cycle to the paid date when present', () {
    expect(
      nextObligationDueDate(
        dueDate: DateTime(2027, 1, 20),
        paidDate: DateTime(2027, 1, 31),
        coverageMonths: 1,
      ),
      DateTime(2027, 2, 28),
    );
  });

  test('uses the due date when payment date is missing', () {
    expect(
      nextObligationDueDate(dueDate: DateTime(2027, 1, 31), coverageMonths: 1),
      DateTime(2027, 2, 28),
    );
  });

  test('keeps leap day in a leap year and clamps a non-leap year', () {
    expect(
      nextObligationDueDate(dueDate: DateTime(2024, 2, 29), coverageMonths: 12),
      DateTime(2025, 2, 28),
    );
    expect(
      nextObligationDueDate(dueDate: DateTime(2024, 2, 29), coverageMonths: 48),
      DateTime(2028, 2, 29),
    );
  });

  test('rejects a cycle outside the configured coverage range', () {
    expect(
      () => nextObligationDueDate(
        dueDate: DateTime(2027, 1, 1),
        coverageMonths: 0,
      ),
      throwsArgumentError,
    );
  });
}
