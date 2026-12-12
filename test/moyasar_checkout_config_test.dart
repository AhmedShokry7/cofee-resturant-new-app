import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/payment/data/moyasar_checkout_config.dart';

void main() {
  test('payment is available only for a matching configured environment', () {
    const expected = bool.fromEnvironment('EXPECTED_MOYASAR_CONFIGURED');
    expect(MoyasarCheckoutConfig.isConfigured, expected);
  });
}
