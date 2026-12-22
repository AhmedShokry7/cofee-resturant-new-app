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

  static String _money(Object? value) {
    final raw = value?.toString().trim() ?? '';
    final match = RegExp(r'^([+-]?)(\d+)(?:\.(\d*))?(?:[eE]([+-]?\d+))?$')
        .firstMatch(raw);
    if (match == null) return '0.00';

    final negative = match.group(1) == '-';
    final whole = match.group(2)!;
    final fraction = match.group(3) ?? '';
    final exponent = int.tryParse(match.group(4) ?? '0');
    if (exponent == null || exponent.abs() > 24) return '0.00';

    final digits = '$whole$fraction';
    final decimalPosition = whole.length + exponent;
    final expandedWhole = decimalPosition <= 0
        ? '0'
        : decimalPosition >= digits.length
        ? '$digits${List.filled(decimalPosition - digits.length, '0').join()}'
        : digits.substring(0, decimalPosition);
    final expandedFraction = decimalPosition <= 0
        ? '${List.filled(-decimalPosition, '0').join()}$digits'
        : decimalPosition >= digits.length
        ? ''
        : digits.substring(decimalPosition);

    final centsDigits = expandedFraction.padRight(3, '0');
    var cents =
        BigInt.parse(expandedWhole) * BigInt.from(100) +
        BigInt.parse(centsDigits.substring(0, 2));
    if (centsDigits.codeUnitAt(2) >= 53) cents += BigInt.one;

    final wholeCents = (cents ~/ BigInt.from(100)).toString();
    final fractionCents = (cents % BigInt.from(100)).toString().padLeft(2, '0');
    final sign = negative && cents != BigInt.zero ? '-' : '';
    return '$sign$wholeCents.$fractionCents';
  }

  static String _cell(String value) {
    final numeric = RegExp(r'^-?[0-9]+(?:\.[0-9]+)?$').hasMatch(value);
    final formula = RegExp(r'^[\s\uFEFF]*[=+@-]').hasMatch(value);
    final safe = formula && !numeric ? "'$value" : value;
    return '"${safe.replaceAll('"', '""')}"';
  }
}
