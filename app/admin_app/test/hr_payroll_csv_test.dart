import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/features/hr/payroll/data/hr_payroll_csv.dart';

void main() {
  test('exports a period and payroll statement totals as safe CSV', () {
    final csv = utf8.decode(
      HrPayrollCsv.encode(
        year: 2026,
        month: 12,
        arabic: false,
        statements: const [
          {
            'staff_name': '=2+2',
            'employee_number': 'E-7',
            'basic_salary': 6000,
            'allowances_total': 500,
            'additions_total': 200,
            'attendance_deduction': 100,
            'advance_deduction': 300,
            'other_deductions': 50,
            'deductions_total': 450,
            'gross': 6700,
            'net': 6250,
            'currency_code': 'SAR',
            'calculation_version': 'hr-2',
          },
        ],
      ),
    );
    expect(
      HrPayrollCsv.encode(
        year: 2026,
        month: 12,
        arabic: false,
        statements: const [],
      ).take(3).toList(),
      [0xef, 0xbb, 0xbf],
    );
    expect(csv, startsWith('"Payroll period","2026-12"'));
    expect(csv, contains('"Employee","Employee number"'));
    expect(csv, contains('"\'=2+2","E-7"'));
    expect(csv, contains('"6000.00","500.00","200.00"'));
    expect(csv, contains('"450.00","6700.00","6250.00","SAR","hr-2"'));
  });

  test('uses Arabic labels for the current locale export', () {
    final csv = utf8.decode(
      HrPayrollCsv.encode(
        year: 2026,
        month: 1,
        statements: const [],
        arabic: true,
      ),
    );
    expect(csv, contains('"فترة الرواتب","2026-01"'));
    expect(csv, contains('"اسم الموظف","الرقم الوظيفي"'));
  });

  test(
    'rounds decimal text and numeric payloads without binary float drift',
    () {
      final csv = utf8.decode(
        HrPayrollCsv.encode(
          year: 2026,
          month: 2,
          arabic: false,
          statements: const [
            {
              'staff_name': 'Rounding fixture',
              'basic_salary': 1.005,
              'allowances_total': '2.675',
              'additions_total': -1.005,
              'currency_code': 'SAR',
            },
          ],
        ),
      );

      expect(csv, contains('"1.01","2.68","-1.01"'));
    },
  );
}
