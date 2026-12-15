import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/payment/data/moyasar_checkout_config.dart';
import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';

void main() {
  test('payment is available only for a matching configured environment', () {
    const expected = bool.fromEnvironment('EXPECTED_MOYASAR_CONFIGURED');
    expect(MoyasarCheckoutConfig.isConfigured, expected);
  });

  test(
    'checkout wallets remain unavailable when Moyasar is not configured',
    () {
      if (MoyasarCheckoutConfig.isConfigured) return;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      for (final code in const [
        'card',
        'mada',
        'apple_pay',
        'samsung_pay',
        'stc_pay',
        'google_pay',
        'sadad',
      ]) {
        expect(
          PaymentMethodModel(
            id: code,
            label: code,
            code: code,
            isOnline: true,
          ).isAvailableOnThisDevice,
          isFalse,
          reason: '$code must require configured Moyasar support',
        );
      }
      expect(
        const PaymentMethodModel(
          id: 'cash',
          label: 'Cash',
          code: 'cash',
        ).isAvailableOnThisDevice,
        isTrue,
      );
    },
  );

  test('sandbox build exposes only explicitly enabled card methods', () {
    if (!MoyasarCheckoutConfig.isConfigured) return;

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    for (final code in const ['card', 'mada']) {
      expect(MoyasarCheckoutConfig.isPaymentMethodEnabled(code), isTrue);
      expect(
        PaymentMethodModel(
          id: code,
          label: code,
          code: code,
          isOnline: true,
        ).isAvailableOnThisDevice,
        isTrue,
        reason: '$code should be selectable in the configured sandbox build',
      );
    }

    for (final code in const ['apple_pay', 'samsung_pay', 'stc_pay']) {
      expect(MoyasarCheckoutConfig.isPaymentMethodEnabled(code), isFalse);
      expect(
        PaymentMethodModel(
          id: code,
          label: code,
          code: code,
          isOnline: true,
        ).isAvailableOnThisDevice,
        isFalse,
        reason: '$code must stay unavailable until explicitly configured',
      );
    }
  });
}
