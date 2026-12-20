import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:new_coffee/core/constant/app_images.dart';
import 'package:new_coffee/features/payment/data/moyasar_checkout_config.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/data/db_values.dart';
import 'package:new_coffee/core/locale/app_locale.dart';

class PaymentMethodModel {
  const PaymentMethodModel({
    required this.id,
    required String label,
    IconData? icon,
    this.code,
    this.labelAr,
    this.labelEn,
    this.isOnline = false,
    this.requiresSavedCard = false,
    this.deviceEligible,
  }) : _legacyLabel = label,
       _legacyIcon = icon;

  final String id;
  final String? labelAr;
  final String? labelEn;

  /// Stable code from the database (`cash`, `card`, `apple_pay`, ...).
  final String? code;

  /// Whether this method takes an online payment. Cash on delivery is not.
  final bool isOnline;

  /// Whether the customer must have a saved card to use this method.
  final bool requiresSavedCard;

  /// A device-specific eligibility result, when a payment SDK exposes one.
  /// Null means the method has not needed an asynchronous eligibility check.
  final bool? deviceEligible;

  /// Whether this method is paid with a card, so a saved card can pay it.
  ///
  /// Cash is not a card, and a wallet (Apple Pay) is not charged through a
  /// stored card either. Rows without a code are legacy rows and are treated
  /// as a card, which is how they behaved before the code existed.
  bool get isCardMethod {
    if (!isOnline) return false;
    final value = (code ?? '').trim().toLowerCase();
    if (value.isEmpty) return true;
    return value == 'card' || value == 'mada';
  }

  final IconData? _legacyIcon;
  final String _legacyLabel;

  String get label {
    final localized = pickText((
      ar: labelAr ?? '',
      en: labelEn ?? '',
    ), isArabic: AppLocale.instance.isArabic);
    return localized.isEmpty ? _legacyLabel : localized;
  }

  /// Resolved from the database code. Legacy rows carry an icon instead.
  IconData get icon {
    final legacy = _legacyIcon;
    if (legacy != null) return legacy;
    return switch (code) {
      'cash' => AppIcons.deliveryTruck,
      'card' => AppIcons.creditCard,
      'apple_pay' => AppIcons.apple,
      'samsung_pay' || 'stc_pay' => AppIcons.smartphone,
      'mada' => AppIcons.creditCard,
      _ => AppIcons.creditCard,
    };
  }

  /// Brand artwork used in the payment method selector. Legacy methods may
  /// still rely on their [icon] when no stable database code is available.
  String? get iconAssetPath => switch (code?.trim().toLowerCase()) {
    'cash' || 'cash_on_delivery' || 'demo_cash' =>
      AppImages.paymentCashOnDelivery,
    'card' || 'demo_sandbox' => AppImages.paymentCard,
    'mada' => AppImages.paymentMada,
    'apple_pay' => AppImages.paymentApplePay,
    'samsung_pay' => AppImages.paymentSamsungPay,
    'stc_pay' => AppImages.paymentStcPay,
    _ => null,
  };

  /// Whether this method can be used on the device the app runs on.
  ///
  /// The database says which methods the shop offers; the device says which
  /// of them it can actually take. Apple Pay on Android is not something the
  /// customer can use, and offering it there only leads to a failed payment.
  bool get isAvailableOnThisDevice {
    final methodCode = code?.trim().toLowerCase() ?? '';
    switch (code) {
      case 'demo_cash':
      case 'demo_sandbox':
        return true;
      case 'pos':
        return false;
      case 'apple_pay':
        return MoyasarCheckoutConfig.isConfigured &&
            MoyasarCheckoutConfig.isPaymentMethodEnabled('apple_pay') &&
            !kIsWeb &&
            defaultTargetPlatform == TargetPlatform.iOS &&
            MoyasarCheckoutConfig.applePayMerchantId.isNotEmpty;
      case 'samsung_pay':
        return MoyasarCheckoutConfig.isConfigured &&
            MoyasarCheckoutConfig.isPaymentMethodEnabled('samsung_pay') &&
            !kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android &&
            MoyasarCheckoutConfig.samsungPayServiceId.isNotEmpty &&
            (deviceEligible ?? true);
      case 'stc_pay':
        return MoyasarCheckoutConfig.isConfigured &&
            MoyasarCheckoutConfig.isPaymentMethodEnabled('stc_pay') &&
            !kIsWeb &&
            MoyasarCheckoutConfig.stcPayEnabled &&
            (defaultTargetPlatform == TargetPlatform.iOS ||
                defaultTargetPlatform == TargetPlatform.android);
      case 'google_pay':
      case 'sadad':
      case 'sadad_bill':
        return false;
      default:
        return !isOnline ||
            (MoyasarCheckoutConfig.isConfigured &&
                isCardMethod &&
                MoyasarCheckoutConfig.isPaymentMethodEnabled(
                  methodCode.isEmpty ? 'card' : methodCode,
                ));
    }
  }

  /// Whether this row can start a new payment form. A method configured for
  /// saved cards remains available to [selectSavedCard], but must not open a
  /// fresh-card form that bypasses the merchant's saved-card requirement.
  bool get canStartNewPayment => isAvailableOnThisDevice && !requiresSavedCard;

  /// Why the customer cannot start a new payment with this method. Saved-card
  /// methods are selected from their saved-card row instead of this list.
  String? get newPaymentUnavailableReason {
    if (!isAvailableOnThisDevice) return unavailableReason;
    if (!requiresSavedCard) return null;
    return AppLocale.instance.isArabic
        ? 'تتطلب هذه الطريقة بطاقة محفوظة. اختر بطاقة محفوظة أعلاه أو طريقة أخرى.'
        : 'This method requires a saved card. Select one above or choose another method.';
  }

  /// Why an active method is shown but cannot be selected in this build.
  String? get unavailableReason {
    if (isAvailableOnThisDevice) return null;
    final isArabic = AppLocale.instance.isArabic;
    switch (code) {
      case 'apple_pay':
        if (!MoyasarCheckoutConfig.isConfigured) {
          return isArabic
              ? 'الدفع الإلكتروني غير مفعّل في هذه النسخة.'
              : 'Online payments are not enabled in this build.';
        }
        if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
          return isArabic
              ? 'متاح على iPhone وiPad فقط.'
              : 'Available on iPhone and iPad only.';
        }
        return isArabic
            ? 'يلزم إعداد Merchant ID وشهادة Apple Pay.'
            : 'Apple Pay Merchant ID and certificate setup are required.';
      case 'samsung_pay':
        if (!MoyasarCheckoutConfig.isConfigured) {
          return isArabic
              ? 'الدفع الإلكتروني غير مفعّل في هذه النسخة.'
              : 'Online payments are not enabled in this build.';
        }
        if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
          return isArabic
              ? 'متاح على أجهزة Android فقط.'
              : 'Available on Android only.';
        }
        if (MoyasarCheckoutConfig.samsungPayServiceId.isEmpty) {
          return isArabic
              ? 'يلزم Service ID من Samsung Developer وتسجيل التطبيق.'
              : 'A Samsung Developer Service ID and app registration are required.';
        }
        return isArabic
            ? 'يلزم جهاز Samsung مؤهل ومحفظة Samsung مفعّلة.'
            : 'A supported Samsung device with Samsung Wallet is required.';
      case 'stc_pay':
        if (!MoyasarCheckoutConfig.isConfigured) {
          return isArabic
              ? 'الدفع الإلكتروني غير مفعّل في هذه النسخة.'
              : 'Online payments are not enabled in this build.';
        }
        return isArabic
            ? 'طريقة STC Pay غير مفعّلة في إعدادات هذه النسخة.'
            : 'STC Pay is not enabled in this build configuration.';
      case 'card':
      case 'mada':
        return isArabic
            ? 'الدفع الإلكتروني غير مفعّل في هذه النسخة.'
            : 'Online payments are not enabled in this build.';
      default:
        return isArabic
            ? 'طريقة الدفع غير متاحة على هذا الجهاز.'
            : 'This payment method is unavailable on this device.';
    }
  }

  PaymentMethodModel copyWith({bool? deviceEligible}) => PaymentMethodModel(
    id: id,
    label: _legacyLabel,
    icon: _legacyIcon,
    code: code,
    labelAr: labelAr,
    labelEn: labelEn,
    isOnline: isOnline,
    requiresSavedCard: requiresSavedCard,
    deviceEligible: deviceEligible ?? this.deviceEligible,
  );

  factory PaymentMethodModel.fromDatabase(Map<String, dynamic> json) {
    final map = Db.asMap(json);
    return PaymentMethodModel(
      id: Db.text(map['id']),
      label: Db.textOrNull(map['name_en']) ?? Db.text(map['name_ar']),
      labelAr: Db.textOrNull(map['name_ar']),
      labelEn: Db.textOrNull(map['name_en']),
      code: Db.text(map['code']),
      isOnline: Db.asBool(map['is_online']),
      requiresSavedCard: Db.asBool(map['requires_saved_card']),
    );
  }
}
