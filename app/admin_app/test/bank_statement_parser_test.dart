import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/services/product_excel_service.dart';
import 'package:admin_app/features/payments/data/bank_statement_parser.dart';

void main() {
  test('CSV parser supports quoted commas, escaped quotes and newlines', () {
    expect(
      parseCsv(
        'date,description,amount\n2026-12-15,"قهوة, ""مميزة""\nسفري",12.50',
      ),
      [
        ['date', 'description', 'amount'],
        ['2026-12-15', 'قهوة, "مميزة"\nسفري', '12.50'],
      ],
    );
  });

  test(
    'Arabic column mapping and Arabic digit normalization are supported',
    () {
      final preview = BankStatementPreview.decode(
        fileName: 'statement.csv',
        bytes: Uint8List.fromList(
          utf8.encode(
            'تاريخ العملية,المرجع,الوصف,المبلغ,العملة\n2026-12-15,١٢٣,إيداع,١٢٫٣٤,SAR',
          ),
        ),
        defaultCurrency: 'SAR',
      );
      expect(preview.canImport, isTrue);
      expect(preview.mapping.amount, 3);
      expect(preview.rows.single.amountMinor, 1234);
    },
  );

  test(
    'XLSX statement preview applies the same validation and minor-unit rules',
    () {
      final workbook = ProductExcelService.buildWorkbook([
        ['Date', 'Reference', 'Description', 'Credit', 'Debit', 'Currency'],
        ['2026-12-15', 'BANK-77', 'Settlement deposit', '123.45', '', 'SAR'],
      ], sheetName: 'Statement');
      final preview = BankStatementPreview.decode(
        fileName: 'bank-statement.xlsx',
        bytes: workbook,
        defaultCurrency: 'SAR',
      );
      expect(preview.canImport, isTrue);
      expect(preview.rows.single.amountMinor, 12345);
    },
  );

  test('minor units are exact and reject nonzero excess precision', () {
    expect(parseMinorUnits('1,234.56', 'SAR'), 123456);
    expect(parseMinorUnits('(2.125)', 'KWD'), -2125);
    expect(() => parseMinorUnits('¥100', 'JPY'), throwsFormatException);
    expect(() => parseMinorUnits('1.001', 'SAR'), throwsFormatException);
  });

  test('ambiguous dates require an explicit order and invalid dates fail', () {
    expect(() => parseBankDate('03/04/2026'), throwsFormatException);
    expect(
      parseBankDate('03/04/2026', order: BankDateOrder.dayFirst),
      DateTime(2026, 4, 3),
    );
    expect(
      parseBankDate('03/04/2026', order: BankDateOrder.monthFirst),
      DateTime(2026, 3, 4),
    );
    expect(
      () => parseBankDate('31/02/2026', order: BankDateOrder.dayFirst),
      throwsFormatException,
    );
  });

  test('import preview marks repeated statement transactions before import', () {
    final preview = BankStatementPreview.decode(
      fileName: 'statement.csv',
      bytes: Uint8List.fromList(
        utf8.encode(
          'Date,Reference,Amount\n2026-12-15,REF-1,5.00\n2026-12-15,REF-1,5.00',
        ),
      ),
      defaultCurrency: 'SAR',
    );
    expect(preview.rows.first.duplicate, isFalse);
    expect(preview.rows.last.duplicate, isTrue);
    expect(preview.canImport, isTrue);
  });
}
