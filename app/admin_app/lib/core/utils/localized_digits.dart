import 'package:admin_app/core/locale/app_locale.dart';

String _convertDigits(String value, {required bool arabic}) {
  List<int>? output;
  final zero = arabic ? 0x30 : 0x660;
  final offset = arabic ? 0x630 : -0x630;
  for (var i = 0; i < value.length; i++) {
    final unit = value.codeUnitAt(i);
    final converted = unit >= zero && unit < zero + 10
        ? unit + offset
        : switch (unit) {
            0x2c when arabic => 0x66c,
            0x2e when arabic => 0x66b,
            0x25 when arabic => 0x66a,
            0x66c when !arabic => 0x2c,
            0x66b when !arabic => 0x2e,
            0x66a when !arabic => 0x25,
            _ => unit,
          };
    if (converted == unit) continue;
    output ??= value.codeUnits.toList(growable: false);
    output[i] = converted;
  }
  return output == null ? value : String.fromCharCodes(output);
}

/// Renders the digits in [value] with the numerals of the active language.
///
/// Arabic uses the Arabic-Indic numerals, while English keeps the Western
/// ones. Separators are converted too so a localised number never mixes
/// numeral styles.
String localizeDigits(String value) {
  if (!AppLocale.instance.isArabic) return value;
  return _convertDigits(value, arabic: true);
}

/// Converts Arabic-Indic numerals and separators back to Western ones so a
/// field accepts `١٢٣` and `١٫٥` exactly like `123` and `1.5`.
String normalizeDigits(String value) {
  return _convertDigits(value, arabic: false);
}

/// Reads a decimal typed in either language's digits.
///
/// `null` means the text was not a number at all, so the caller can refuse it
/// instead of writing a zero it never read — the same rule the catalogue price
/// and the delivery-fee fields already follow.
double? parseLocalizedNumber(String value) =>
    double.tryParse(normalizeDigits(value.trim()));

/// Reads a whole number typed in either language's digits; `null` when the
/// text is blank or not a number.
int? parseLocalizedInt(String value) =>
    int.tryParse(normalizeDigits(value.trim()));
