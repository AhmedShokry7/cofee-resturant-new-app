import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/branches/domain/vat_number.dart';

void main() {
  group('VAT number normalization', () {
    test('normalizes English, Arabic, and Persian digits', () {
      expect(normalizeVatNumberInput('300000000000003'), '300000000000003');
      expect(normalizeVatNumberInput('٣٠٠٠٠٠٠٠٠٠٠٠٠٠٣'), '300000000000003');
      expect(normalizeVatNumberInput('۳۰۰۰۰۰۰۰۰۰۰۰۰۰۳'), '300000000000003');
    });

    test('removes edge whitespace and invisible bidi and zero-width marks', () {
      expect(
        normalizeVatNumberInput('\u00a0\u200f 300000000000003\u2069\u200b\n'),
        '300000000000003',
      );
    });

    test('does not truncate or discard non-invisible invalid content', () {
      expect(normalizeVatNumberInput('1300000000000003'), '1300000000000003');
      expect(normalizeVatNumberInput('30000000000000x3'), '30000000000000x3');
    });

    test('validates only the documented structure', () {
      expect(isStructurallyValidSaudiVatNumber('300000000000003'), isTrue);
      expect(isStructurallyValidSaudiVatNumber('30000000000003'), isFalse);
      expect(isStructurallyValidSaudiVatNumber('400000000000003'), isFalse);
      expect(isStructurallyValidSaudiVatNumber('300000000000004'), isFalse);
    });

    test('formatter retains incomplete edits and adjusts replacement selection', () {
      const formatter = VatNumberInputFormatter();
      final result = formatter.formatEditUpdate(
        const TextEditingValue(text: '3000'),
        const TextEditingValue(
          text: '٣٠٠٠',
          selection: TextSelection.collapsed(offset: 4),
        ),
      );
      expect(result.text, '3000');
      expect(result.selection, const TextSelection.collapsed(offset: 4));
      expect(
        formatter.formatEditUpdate(
          const TextEditingValue(),
          const TextEditingValue(
            text: ' 300000000000003\u200f ',
            selection: TextSelection.collapsed(offset: 18),
          ),
        ).text,
        '300000000000003',
      );
    });
  });
}
