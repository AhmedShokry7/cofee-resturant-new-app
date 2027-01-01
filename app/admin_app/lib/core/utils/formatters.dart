import 'package:admin_app/core/utils/localized_digits.dart';

/// A price without the currency prefix.
///
/// The card shows the currency with its own mark, so the amount travels
/// without a currency code attached to it.
String formatAmount(num value) {
  final fixed = value.toDouble().toStringAsFixed(2);
  final point = fixed.indexOf('.');
  if (point < 0) return localizeDigits('${_groupDigits(fixed)}.00');
  if (point <= 3 || (point == 4 && fixed.startsWith('-'))) {
    return localizeDigits(fixed);
  }
  final whole = _groupDigits(fixed.substring(0, point));
  return localizeDigits('$whole${fixed.substring(point)}');
}

String formatCount(int value) => localizeDigits(_groupDigits('$value'));

/// زيادة أو خصم يُعرض فوق سعر أساس.
///
/// الصفر بلا علامة: حجم لا يضيف شيئًا فوق الأساس ليس «مجانًا +٠».
String formatDelta(num value) => value == 0
    ? formatAmount(0)
    : '${value > 0 ? '+' : '-'}${formatAmount(value.abs())}';

/// Percentage points written with the numerals of the active language, so
/// `4.8` reads `٤٫٨٪` in Arabic. A value within a hair of a whole number
/// drops its fraction, because the metric badge is too narrow for five digits.
String formatPercent(double value) {
  final rounded = value.roundToDouble();
  final text = (value - rounded).abs() < 0.05
      ? rounded.toInt().toString()
      : value.toStringAsFixed(1);
  return localizeDigits('$text%');
}

String formatDateTime(DateTime? value) {
  if (value == null) return '-';
  final local = value.toLocal();
  final date = '${local.year}-${_two(local.month)}-${_two(local.day)}';
  final time = '${_two(local.hour)}:${_two(local.minute)}';
  return localizeDigits('$date $time');
}

String _groupDigits(String digits) {
  final negative = digits.startsWith('-');
  final length = digits.length - (negative ? 1 : 0);
  if (length <= 3) return digits;
  final first = digits.length - ((length - 1) ~/ 3) * 3;
  final buffer = StringBuffer(digits.substring(0, first));
  for (var i = first; i < digits.length; i += 3) {
    buffer.write(',');
    buffer.write(digits.substring(i, i + 3));
  }
  return buffer.toString();
}

String _two(int value) => value.toString().padLeft(2, '0');
