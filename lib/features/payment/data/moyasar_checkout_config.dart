abstract final class MoyasarCheckoutConfig {
  // Wallets stay disabled unless the build explicitly enables them and the
  // matching Moyasar configuration is present.
  static const stcPayEnabled = bool.fromEnvironment(
    'MOYASAR_STC_PAY_ENABLED',
    defaultValue: false,
  );
  static const enabledPaymentMethods = String.fromEnvironment(
    'MOYASAR_ENABLED_PAYMENT_METHODS',
    defaultValue: 'card,mada',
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

  static bool get isConfigured =>
      enabled &&
      ((mode == 'sandbox' && publishableKey.startsWith('pk_test_')) ||
          (mode == 'production' && publishableKey.startsWith('pk_live_')));

  static bool isPaymentMethodEnabled(String code) => enabledPaymentMethods
      .split(',')
      .map((method) => method.trim().toLowerCase())
      .contains(code.trim().toLowerCase());
}
