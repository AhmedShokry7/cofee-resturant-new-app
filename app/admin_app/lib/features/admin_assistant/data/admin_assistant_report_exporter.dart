import 'dart:convert';
import 'dart:typed_data';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/services/excel_report_saver.dart';
import 'package:admin_app/core/services/app_pdf.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';

/// Exports only the bounded, server-projected result cards shown in a task.
/// Internal identifiers and direct customer contact details are excluded.
class AdminAssistantReportExporter {
  const AdminAssistantReportExporter._();

  static List<List<String>> rowsFor(List<Map<String, dynamic>> cards) {
    final arabic = AppLocale.instance.isArabic;
    final rows = <List<String>>[
      [
        arabic ? 'الأداة' : 'Tool',
        arabic ? 'القسم' : 'Section',
        arabic ? 'الحقل' : 'Field',
        arabic ? 'القيمة' : 'Value',
      ],
    ];
    for (final card in cards) {
      final tool = card['tool'] is String ? card['tool'] as String : 'report';
      final data = card['data'] is Map ? card['data'] as Map : const {};
      final metrics = data['metrics'];
      if (metrics is Map) {
        _appendMap(rows, tool, 'metrics', metrics);
      }
      for (final key in const [
        'rows',
        'products',
        'categories',
        'totals_by_currency',
      ]) {
        final values = data[key];
        if (values is! List) continue;
        for (var index = 0; index < values.length; index++) {
          final item = values[index];
          if (item is Map) {
            _appendMap(rows, tool, '$key ${index + 1}', item);
          }
        }
      }
    }
    return rows;
  }

  static void _appendMap(
    List<List<String>> rows,
    String tool,
    String section,
    Map values,
  ) {
    for (final entry in values.entries) {
      final key = entry.key;
      if (key is! String || _isPrivateKey(key)) continue;
      final value = entry.value;
      if (value == null || value is Map || value is List) continue;
      rows.add([tool, section, key, value.toString()]);
    }
  }

  static bool _isPrivateKey(String key) {
    final normalized = key.toLowerCase();
    return normalized == 'id' ||
        normalized.endsWith('_id') ||
        normalized.contains('email') ||
        normalized.contains('phone') ||
        normalized.contains('token') ||
        normalized.contains('address');
  }

  static Future<bool> save(List<Map<String, dynamic>> cards) {
    final arabic = AppLocale.instance.isArabic;
    return ExcelReportSaver.save(
      rows: rowsFor(cards),
      dialogTitle: arabic ? 'حفظ تقرير المساعد' : 'Save assistant report',
      baseName: arabic ? 'تقرير-المساعد' : 'assistant-report',
    );
  }

  static String csvFor(List<Map<String, dynamic>> cards) =>
      rowsFor(cards).map((row) => row.map(_csvCell).join(',')).join('\r\n');

  static String _csvCell(String raw) {
    final safe = RegExp(r'^[\s]*[=+\-@]').hasMatch(raw) ? "'$raw" : raw;
    return '"${safe.replaceAll('"', '""')}"';
  }

  static Future<bool> saveCsv(List<Map<String, dynamic>> cards) async {
    final arabic = AppLocale.instance.isArabic;
    final date = DateTime.now().toIso8601String().split('T').first;
    final content = '\uFEFF${csvFor(cards)}';
    final path = await FilePicker.saveFile(
      dialogTitle: arabic ? 'حفظ تقرير CSV' : 'Save CSV report',
      fileName: '${arabic ? 'تقرير-المساعد' : 'assistant-report'}-$date.csv',
      bytes: Uint8List.fromList(utf8.encode(content)),
    );
    return path != null;
  }

  static Future<Uint8List> pdfFor(List<Map<String, dynamic>> cards) async {
    final arabic = AppLocale.instance.isArabic;
    final rows = rowsFor(cards);
    final document = pw.Document(theme: await AppPdf.theme());
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(30),
        build: (_) => [
          pw.Text(
            arabic ? 'تقرير مساعد الإدارة' : 'Administration assistant report',
            style: pw.TextStyle(
              color: AppPdf.ink,
              fontSize: AppFontSizes.size18,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: AppSizes.px6),
          pw.Text(
            DateTime.now().toIso8601String().split('T').first,
            style: pw.TextStyle(
              color: AppPdf.muted,
              fontSize: AppFontSizes.size9,
            ),
          ),
          pw.SizedBox(height: AppSizes.px18),
          pw.TableHelper.fromTextArray(
            headers: rows.first,
            data: rows.skip(1).toList(),
            headerDecoration: pw.BoxDecoration(color: AppPdf.panel),
            headerStyle: pw.TextStyle(
              color: AppPdf.ink,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: pw.TextStyle(
              color: AppPdf.body,
              fontSize: AppFontSizes.size8,
            ),
            cellPadding: const pw.EdgeInsets.all(6),
            border: pw.TableBorder.all(color: AppPdf.hairline, width: 0.4),
          ),
        ],
      ),
    );
    return document.save();
  }

  static Future<bool> savePdf(List<Map<String, dynamic>> cards) async {
    final arabic = AppLocale.instance.isArabic;
    final date = DateTime.now().toIso8601String().split('T').first;
    final path = await FilePicker.saveFile(
      dialogTitle: arabic ? 'حفظ تقرير PDF' : 'Save PDF report',
      fileName: '${arabic ? 'تقرير-المساعد' : 'assistant-report'}-$date.pdf',
      bytes: await pdfFor(cards),
    );
    return path != null;
  }
}
