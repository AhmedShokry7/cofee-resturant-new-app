import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/payment/data/moyasar_checkout_config.dart';
import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';

void main() {
  test('payment is available only for a matching configured environment', () {
    const expected = bool.fromEnvironment(
      'EXPECTED_MOYASAR_CONFIGURED',
      defaultValue: true,
    );
    expect(MoyasarCheckoutConfig.isConfigured, expected);
  });

  test('plain Flutter builds use Sandbox Card, Mada, and STC Pay defaults', () {
    if (MoyasarCheckoutConfig.buildEnvironment != 'development') return;

    expect(MoyasarCheckoutConfig.mode, 'sandbox');
    expect(MoyasarCheckoutConfig.publishableKey, startsWith('pk_test_'));
    expect(MoyasarCheckoutConfig.publishableKey, isNot(startsWith('pk_live_')));
    expect(MoyasarCheckoutConfig.isPaymentMethodEnabled('card'), isTrue);
    expect(MoyasarCheckoutConfig.isPaymentMethodEnabled('mada'), isTrue);
    expect(MoyasarCheckoutConfig.stcPayEnabled, isTrue);
    expect(MoyasarCheckoutConfig.isPaymentMethodEnabled('stc_pay'), isTrue);
  });

  test('production never accepts the Sandbox fallback', () {
    if (MoyasarCheckoutConfig.buildEnvironment != 'production') return;
    if (MoyasarCheckoutConfig.mode == 'sandbox') {
      expect(MoyasarCheckoutConfig.isConfigured, isFalse);
      expect(MoyasarCheckoutConfig.publishableKey, startsWith('pk_test_'));
    }
  });

  test('production does not enable STC Pay without explicit opt-in', () {
    if (MoyasarCheckoutConfig.buildEnvironment != 'production' ||
        MoyasarCheckoutConfig.mode != 'production') {
      return;
    }
    expect(MoyasarCheckoutConfig.stcPayEnabled, isFalse);
    expect(MoyasarCheckoutConfig.isPaymentMethodEnabled('stc_pay'), isFalse);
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

  test('sandbox build exposes explicitly enabled payment methods', () {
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

    final stcPayEnabled =
        MoyasarCheckoutConfig.stcPayEnabled &&
        MoyasarCheckoutConfig.isPaymentMethodEnabled('stc_pay');
    expect(
      PaymentMethodModel(
        id: 'stc_pay',
        label: 'STC Pay',
        code: 'stc_pay',
        isOnline: true,
      ).isAvailableOnThisDevice,
      stcPayEnabled,
    );

    for (final code in const ['apple_pay', 'samsung_pay']) {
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
    if (stcPayEnabled) {
      expect(MoyasarCheckoutConfig.isPaymentMethodEnabled('stc_pay'), isTrue);
    }
  });
}
