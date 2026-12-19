import 'dart:typed_data';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/services/product_excel_service.dart';

/// Reads and writes member point adjustments in a standard .xlsx workbook.
class LoyaltyPointsExcelService {
  LoyaltyPointsExcelService._();

  static List<String> get headers => AppLocale.instance.isArabic
      ? const <String>[
          'معرّف العميل',
          'اسم العميل',
          'رقم الهاتف',
          'البريد الإلكتروني',
          'رصيد النقاط الحالي',
          'إجمالي النقاط المكتسبة',
          'مستوى العضوية',
          'تعديل النقاط',
          'ملاحظة',
        ]
      : const <String>[
          'Customer ID',
          'Customer Name',
          'Phone Number',
          'Email',
          'Current Points Balance',
          'Lifetime Points Earned',
          'Membership Tier',
          'Points Adjustment',
          'Note',
        ];

  static Uint8List buildWorkbook(
    List<List<String>> rows, {
    String sheetName = 'Loyalty members',
  }) => ProductExcelService.buildWorkbook(rows, sheetName: sheetName);

  static List<List<String>> parseWorkbook(Uint8List bytes) =>
      ProductExcelService.parseWorkbook(bytes);
}
