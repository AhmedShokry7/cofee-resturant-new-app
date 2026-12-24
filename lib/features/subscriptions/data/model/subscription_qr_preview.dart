import 'package:new_coffee/core/data/db_values.dart';
import 'package:new_coffee/core/locale/app_locale.dart';

/// What the cashier sees after verifying a customer's QR token, before any
/// cup is deducted. Read-only by construction: the server function behind it
/// (`preview_subscription_qr`) never writes, and the deduction itself still
/// goes through `consume_subscription_qr` with its own full checks.
class SubscriptionQrPreview {
  const SubscriptionQrPreview({
    required this.subscriptionId,
    this.planNameAr = '',
    this.planNameEn = '',
    this.customerName = '',
    this.availableCups = 0,
    this.cupsUsed = 0,
    this.cupsReserved = 0,
    this.cupsEntitled = 0,
    this.endsAt,
    this.tokenExpiresAt,
    this.productScope = 'all',
  });

  final String subscriptionId;
  final String planNameAr;
  final String planNameEn;
  final String customerName;
  final int availableCups;
  final int cupsUsed;
  final int cupsReserved;
  final int cupsEntitled;
  final DateTime? endsAt;
  final DateTime? tokenExpiresAt;
  final String productScope;

  String get planName => pickText((
    ar: planNameAr,
    en: planNameEn,
  ), isArabic: AppLocale.instance.isArabic);

  factory SubscriptionQrPreview.fromDatabase(Map<String, dynamic> row) {
    final map = Db.asMap(row);
    DateTime? parse(String key) {
      final value = Db.textOrNull(map[key]);
      return value == null ? null : DateTime.tryParse(value)?.toLocal();
    }

    return SubscriptionQrPreview(
      subscriptionId: Db.text(map['subscription_id']),
      planNameAr: Db.text(map['plan_name_ar']),
      planNameEn: Db.text(map['plan_name_en']),
      customerName: Db.text(map['customer_name']),
      availableCups: Db.asInt(map['available_cups']),
      cupsUsed: Db.asInt(map['cups_used']),
      cupsReserved: Db.asInt(map['cups_reserved']),
      cupsEntitled: Db.asInt(map['cups_entitled']),
      endsAt: parse('ends_at'),
      tokenExpiresAt: parse('token_expires_at'),
      productScope: Db.text(map['product_scope'], 'all'),
    );
  }
}
