import 'dart:convert';
import 'dart:typed_data';

import 'package:admin_app/features/hr/payroll/domain/hr_payroll_models.dart';

abstract final class HrPayrollCsv {
  static Uint8List encode({
    required int year,
    required int month,
    required List<HrJson> statements,
    required bool arabic,
  }) {
    final headers = arabic
        ? [
            'اسم الموظف',
            'الرقم الوظيفي',
            'الراتب الأساسي',
            'البدلات',
            'الإضافات',
            'خصم الحضور',
            'خصم السلفة',
            'خصومات أخرى',
            'إجمالي الخصومات',
            'الإجمالي',
            'الصافي',
            'العملة',
            'نسخة الاحتساب',
          ]
        : [
            'Employee',
            'Employee number',
            'Basic salary',
            'Allowances',
            'Additions',
            'Attendance deduction',
            'Advance deduction',
            'Other deductions',
            'Total deductions',
            'Gross',
            'Net',
            'Currency',
            'Calculation version',
          ];
    final period = arabic ? 'فترة الرواتب' : 'Payroll period';
    final rows = <List<String>>[
      [period, '$year-${month.toString().padLeft(2, '0')}'],
      headers,
      for (final statement in statements)
        [
          _text(statement['staff_name']),
          _text(statement['employee_number']),
          _money(statement['basic_salary']),
          _money(statement['allowances_total']),
          _money(statement['additions_total']),
          _money(statement['attendance_deduction']),
          _money(statement['advance_deduction']),
          _money(statement['other_deductions']),
          _money(statement['deductions_total']),
          _money(statement['gross']),
          _money(statement['net']),
          _text(statement['currency_code']),
          _text(statement['calculation_version']),
        ],
    ];
    final csv = StringBuffer('\uFEFF');
    for (final row in rows) {
      csv
        ..write(row.map(_cell).join(','))
        ..write('\r\n');
    }
    return Uint8List.fromList(utf8.encode(csv.toString()));
  }

  static String _text(Object? value) => value == null ? '' : '$value';

  static String _money(Object? value) =>
      value is num ? value.toDouble().toStringAsFixed(2) : '0.00';

  static String _cell(String value) {
    final numeric = RegExp(r'^-?[0-9]+(?:\.[0-9]+)?$').hasMatch(value);
    final formula = RegExp(r'^[\s\uFEFF]*[=+@-]').hasMatch(value);
    final safe = formula && !numeric ? "'$value" : value;
    return '"${safe.replaceAll('"', '""')}"';
  }
}
