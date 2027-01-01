import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/hr/finance/domain/hr_saudi_overtime_calculator.dart';

void main() {
  test('uses actual hourly wage plus half the basic hourly wage', () {
    expect(
      HrSaudiOvertimeCalculator.amount(
        hours: 3,
        basicMonthlyWage: 4000,
        effectiveMonthlyWage: 6000,
      ),
      100,
    );
  });

  test('rounds the payable total to halalas after multiplication', () {
    expect(
      HrSaudiOvertimeCalculator.amount(
        hours: 1.5,
        basicMonthlyWage: 3500,
        effectiveMonthlyWage: 5200,
      ),
      43.44,
    );
  });

  test('rejects invalid hours and missing or negative wage inputs', () {
    expect(
      HrSaudiOvertimeCalculator.amount(
        hours: 0,
        basicMonthlyWage: 4000,
        effectiveMonthlyWage: 6000,
      ),
      isNull,
    );
    expect(
      HrSaudiOvertimeCalculator.amount(
        hours: double.infinity,
        basicMonthlyWage: 4000,
        effectiveMonthlyWage: 6000,
      ),
      isNull,
    );
    expect(
      HrSaudiOvertimeCalculator.amount(
        hours: 2,
        basicMonthlyWage: -1,
        effectiveMonthlyWage: 6000,
      ),
      isNull,
    );
  });
}
