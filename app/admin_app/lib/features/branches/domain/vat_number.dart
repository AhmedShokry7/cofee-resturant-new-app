import 'package:flutter/services.dart';

/// Normalizes copied or typed VAT text without changing or truncating digits.
///
/// Arabic and Persian decimal digits become ASCII. Unicode whitespace at the
/// edges and invisible formatting characters are ignored; all other content is
/// retained so validation can report malformed input instead of hiding it.
String normalizeVatNumberInput(String value) {
  final normalized = StringBuffer();
  for (final rune in value.runes) {
    if (_isInvisibleFormattingCharacter(rune)) continue;
    if (_isWhitespace(rune)) {
      normalized.writeCharCode(rune);
      continue;
    }
    final digit = _decimalDigit(rune);
    normalized.write(digit == null ? String.fromCharCode(rune) : '$digit');
  }
  return normalized.toString().trim();
}

bool isStructurallyValidSaudiVatNumber(String value) =>
    RegExp(r'^3[0-9]{13}3$').hasMatch(normalizeVatNumberInput(value));

/// Accepts complete clipboard edits as well as ordinary incremental typing.
class VatNumberInputFormatter extends TextInputFormatter {
  const VatNumberInputFormatter({this.maxDigits = 15});

  final int maxDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = normalizeVatNumberInput(newValue.text);
    final digitCount = RegExp(r'[0-9]').allMatches(text).length;
    // Reject the whole edit that would exceed the limit. This blocks a 16th
    // typed digit and refuses an overlong paste without silently truncating it.
    if (digitCount > maxDigits) return oldValue;
    if (text == newValue.text) return newValue;
    final selection = newValue.selection;
    return newValue.copyWith(
      text: text,
      selection: TextSelection(
        baseOffset: _normalizedOffset(newValue.text, selection.baseOffset),
        extentOffset: _normalizedOffset(newValue.text, selection.extentOffset),
        affinity: selection.affinity,
        isDirectional: selection.isDirectional,
      ),
      composing: TextRange.empty,
    );
  }
}

int _normalizedOffset(String value, int offset) {
  if (offset < 0) return offset;
  final safeOffset = offset.clamp(0, value.length);
  return normalizeVatNumberInput(value.substring(0, safeOffset)).length;
}

int? _decimalDigit(int rune) {
  if (rune >= 0x30 && rune <= 0x39) return rune - 0x30;
  if (rune >= 0x0660 && rune <= 0x0669) return rune - 0x0660;
  if (rune >= 0x06F0 && rune <= 0x06F9) return rune - 0x06F0;
  return null;
}

bool _isWhitespace(int rune) =>
    rune == 0x20 ||
    (rune >= 0x09 && rune <= 0x0D) ||
    rune == 0x85 ||
    rune == 0xA0 ||
    rune == 0x1680 ||
    (rune >= 0x2000 && rune <= 0x200A) ||
    rune == 0x2028 ||
    rune == 0x2029 ||
    rune == 0x202F ||
    rune == 0x205F ||
    rune == 0x3000;

bool _isInvisibleFormattingCharacter(int rune) =>
    (rune >= 0x200B && rune <= 0x200F) ||
    (rune >= 0x202A && rune <= 0x202E) ||
    rune == 0x2060 ||
    (rune >= 0x2066 && rune <= 0x2069) ||
    rune == 0xFEFF;
