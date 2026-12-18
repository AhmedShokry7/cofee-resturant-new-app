import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/payment/data/model/card_brand.dart';

void main() {
  group('detectCardBrand', () {
    test('recognizes Mada prefixes before overlapping card networks', () {
      expect(detectCardBrand('4030 2400 0000 0000'), CardBrand.mada);
      expect(detectCardBrand('5200 5800 0000 0000'), CardBrand.mada);
    });

    test('recognizes supported international card brands', () {
      expect(detectCardBrand('4111 1111 1111 1111'), CardBrand.visa);
      expect(detectCardBrand('5555 5555 5555 4444'), CardBrand.mastercard);
      expect(detectCardBrand('3782 822463 10005'), CardBrand.amex);
      expect(detectCardBrand('6200 0000 0000 0000'), CardBrand.unionPay);
    });

    test('leaves an incomplete or unknown number unbranded', () {
      expect(detectCardBrand(''), CardBrand.unknown);
      expect(detectCardBrand('9999 9999'), CardBrand.unknown);
    });
  });
}
