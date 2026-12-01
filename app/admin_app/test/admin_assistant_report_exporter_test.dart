import 'dart:convert';

import 'package:admin_app/features/admin_assistant/data/admin_assistant_report_exporter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'report export contains projected scalars and omits identifiers and PII',
    () {
      final rows = AdminAssistantReportExporter.rowsFor([
        {
          'tool': 'get_order_metrics',
          'data': {
            'metrics': {'orders': 12, 'branch_id': 'secret-branch'},
            'rows': [
              {
                'branch_name_en': 'Jeddah',
                'order_total': 345.5,
                'customer_email': 'private@example.com',
                'customer_id': 'private-id',
              },
            ],
          },
        },
      ]);

      expect(rows.first.length, 4);
      expect(rows.any((row) => row.contains('12')), isTrue);
      expect(rows.any((row) => row.contains('345.5')), isTrue);
      expect(rows.expand((row) => row).join(' '), isNot(contains('private')));
    },
  );

  test('CSV quotes cells and neutralizes spreadsheet formulas', () {
    final csv = AdminAssistantReportExporter.csvFor([
      {
        'tool': 'search_catalog',
        'data': {
          'rows': [
            {'name_en': '=HYPERLINK("https://bad")', 'price': 10},
          ],
        },
      },
    ]);

    expect(csv, contains('"\'=HYPERLINK(""https://bad"")"'));
    expect(csv, contains('"10"'));
  });

  test(
    'PDF export produces a real document from projected result values',
    () async {
      final bytes = await AdminAssistantReportExporter.pdfFor([
        {
          'tool': 'get_order_metrics',
          'data': {
            'metrics': {'orders': 12},
            'rows': [
              {'branch_name_ar': 'الرياض', 'order_total': 345.5},
            ],
          },
        },
      ]);
      expect(latin1.decode(bytes.take(5).toList()), '%PDF-');
      expect(bytes.length, greaterThan(1000));
    },
  );
}
