import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

abstract final class SettlementCsv {
  static Uint8List encode(List<List<String>> rows) {
    String cell(String value) {
      final numeric = RegExp(r'^-?[0-9]+(?:\.[0-9]+)?$').hasMatch(value);
      final formula = RegExp(r'^[\s\uFEFF]*[=+@-]').hasMatch(value);
      final safe = formula && !numeric ? "'$value" : value;
      return '"${safe.replaceAll('"', '""')}"';
    }

    final output = StringBuffer('\uFEFF');
    for (final row in rows) {
      output.write(row.map(cell).join(','));
      output.write('\r\n');
    }
    return utf8.encode(output.toString());
  }

  static Future<void> save(List<List<String>> rows, String title) async {
    final date = DateTime.now().toIso8601String().split('T').first;
    await FilePicker.saveFile(
      dialogTitle: title,
      fileName: 'moyasar-settlements-$date.csv',
      bytes: encode(rows),
    );
  }
}
