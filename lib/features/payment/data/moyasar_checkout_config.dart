abstract final class MoyasarCheckoutConfig {
  // STC Pay is a core test payment method. Keep it available for normal
  // Flutter launches too; release/test scripts may still explicitly turn it
  // off by passing `--dart-define=MOYASAR_STC_PAY_ENABLED=false`.
  static const stcPayEnabled = bool.fromEnvironment(
    'MOYASAR_STC_PAY_ENABLED',
    defaultValue: true,
  );
  static const applePayMerchantId = String.fromEnvironment(
    'MOYASAR_APPLE_PAY_MERCHANT_ID',
  );
  static const samsungPayServiceId = String.fromEnvironment(
    'MOYASAR_SAMSUNG_PAY_SERVICE_ID',
  );
  static const merchantName = String.fromEnvironment(
    'MOYASAR_MERCHANT_NAME',
    defaultValue: 'Ghem & Sohob',
  );
  static const enabled = bool.fromEnvironment(
    'USE_MOYASAR',
    defaultValue: false,
  );
  static const mode = String.fromEnvironment('MOYASAR_MODE');
  static const publishableKey = String.fromEnvironment(
    'MOYASAR_PUBLISHABLE_KEY',
  );

  static bool get isConfigured => enabled &&
      ((mode == 'sandbox' && publishableKey.startsWith('pk_test_')) ||
       (mode == 'production' && publishableKey.startsWith('pk_live_')));
}
