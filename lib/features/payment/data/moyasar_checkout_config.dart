import 'package:new_coffee/core/config/moyasar_sandbox_public_config.dart';

abstract final class MoyasarCheckoutConfig {
  // Plain `flutter run` / `flutter build` commands do not read .env or the
  // generated dart-define file. Keep those builds useful by defaulting only to
  // the public Sandbox configuration. Production is available only when the
  // explicit production build workflow supplies a matching live key.
  static const buildEnvironment = String.fromEnvironment(
    'FLUTTER_BUILD_ENV',
    defaultValue: 'development',
  );
  static const stcPayEnabled = bool.fromEnvironment(
    'MOYASAR_STC_PAY_ENABLED',
    defaultValue: buildEnvironment == 'development',
  );
  static const enabledPaymentMethods = String.fromEnvironment(
    'MOYASAR_ENABLED_PAYMENT_METHODS',
    defaultValue: buildEnvironment == 'development'
        ? 'card,mada,stc_pay'
        : 'card,mada',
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
    defaultValue: true,
  );
  static const mode = String.fromEnvironment(
    'MOYASAR_MODE',
    defaultValue: 'sandbox',
  );
  static const publishableKey = String.fromEnvironment(
    'MOYASAR_PUBLISHABLE_KEY',
    defaultValue: MoyasarSandboxPublicConfig.publishableKey,
  );

  static bool get isConfigured =>
      enabled &&
      ((buildEnvironment == 'development' &&
              mode == 'sandbox' &&
              publishableKey.startsWith('pk_test_')) ||
          (buildEnvironment == 'production' &&
              mode == 'production' &&
              publishableKey.startsWith('pk_live_')));

  static bool isPaymentMethodEnabled(String code) => enabledPaymentMethods
      .split(',')
      .map((method) => method.trim().toLowerCase())
      .contains(code.trim().toLowerCase());
}
