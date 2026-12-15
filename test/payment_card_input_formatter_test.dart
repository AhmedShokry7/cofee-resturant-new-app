import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/payment/data/model/card_brand.dart';
import 'package:new_coffee/features/payment/presentation/formatters/card_input_formatters.dart';

void main() {
  test('normalizes Arabic-Indic and Persian digits to ASCII', () {
    expect(normalizePaymentDigits('٤٢٤٢ ۴۲۴۲'), '42424242');
  });

  test('formats normalized digits with groups of four', () {
    const oldValue = TextEditingValue.empty;
    final formatted = CardNumberInputFormatter().formatEditUpdate(
      oldValue,
      const TextEditingValue(text: '٤٢٤٢٤٢٤٢٤٢٤٢٤٢٤٢'),
    );
    expect(formatted.text, '4242 4242 4242 4242');
  });

  test('normalizes Arabic expiry and CVV input', () {
    final expiry = ExpiryDateInputFormatter().formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(text: '١٢٣٠'),
    );
    final cvv = PaymentDigitsOnlyInputFormatter().formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(text: '۱۲۳'),
    );
    expect(expiry.text, '12/30');
    expect(cvv.text, '123');
  });

  test('accepts supported network lengths and Luhn numbers', () {
    expect(hasSupportedCardNumberLength('4242424242424242'), isTrue);
    expect(passesCardNumberChecksum('4242424242424242'), isTrue);
    expect(hasSupportedCardNumberLength('424242424242424'), isFalse);
    expect(passesCardNumberChecksum('4242424242424243'), isFalse);
  });

  test('keeps unknown network detection separate from provider validation', () {
    expect(hasSupportedCardNumberLength('9999999999999999'), isTrue);
  });
}
