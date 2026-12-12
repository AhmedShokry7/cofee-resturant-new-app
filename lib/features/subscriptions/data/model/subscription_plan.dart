import 'package:new_coffee/core/data/db_values.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';

class SubscriptionPlan {
  const SubscriptionPlan({
    required this.id,
    required this.code,
    required this.nameAr,
    required this.nameEn,
    this.descriptionAr,
    this.descriptionEn,
    required this.price,
    this.currencyCode = 'SAR',
    this.durationDays = 30,
    this.cupsPerCycle = 0,
    this.bonusType = 'none',
    this.bonusValue = 0,
    this.bonusExpiresWithCycle = true,
    this.rolloverCapCups = 0,
    this.renewalPolicy = 'manual',
    this.autoRenewSupported = false,
    this.allBranches = true,
    this.productScope = 'all',
    this.isActive = true,
    this.isForSale = true,
    this.imageUrl,
    this.branchIds = const [],
    this.productIds = const [],
  });

  final String id;
  final String code;
  final String nameAr;
  final String nameEn;
  final String? descriptionAr;
  final String? descriptionEn;
  final double price;
  final String currencyCode;
  final int durationDays;
  final int cupsPerCycle;
  final String bonusType;
  final double bonusValue;
  final bool bonusExpiresWithCycle;
  final int rolloverCapCups;
  final String renewalPolicy;
  final bool autoRenewSupported;
  final bool allBranches;
  final String productScope;
  final bool isActive;
  final bool isForSale;
  final String? imageUrl;
  final List<String> branchIds;
  final List<String> productIds;

  /// The name in the language the customer reads the app in, falling back to
  /// the other language when the CMS left that half of the row empty.
  String get name =>
      pickText((ar: nameAr, en: nameEn), isArabic: AppLocale.instance.isArabic);

  String get description => pickText((
    ar: descriptionAr ?? '',
    en: descriptionEn ?? '',
  ), isArabic: AppLocale.instance.isArabic);

  /// Whether the plan hands out an extra credit beside its cups.
  ///
  /// `'none'` is the column's word for "no bonus", so the comparison lives
  /// here and the page asks a question instead of matching a string.
  bool get offersBonus => bonusType != 'none';

  /// How the cycle ends, in the language the customer reads the app in.
  ///
  /// A policy this app has not been told about is shown as it arrived rather
  /// than renamed: an unknown value that reads as "Manual" would promise a
  /// customer they will not be charged again.
  String get renewalPolicyLabel => switch (renewalPolicy) {
    'auto' => S.renewalAutomatic,
    'manual' => S.renewalManual,
    _ => renewalPolicy,
  };

  String get productScopeLabel => switch (productScope) {
    'all' => S.allProducts,
    'selected' => S.selectedProducts,
    _ => productScope,
  };

  String get durationLabel => switch (durationDays) {
    1 => S.daily,
    7 => S.weekly,
    30 => S.monthly,
    365 => S.yearly,
    _ => S.daysCount(durationDays),
  };

  /// Whether the plan is served by a list of products it names.
  ///
  /// Only then is there a list worth reading from the repository.
  bool get coversSelectedProducts => productScope == 'selected';

  factory SubscriptionPlan.fromDatabase(Map<String, dynamic> row) {
    final map = Db.asMap(row);
    return SubscriptionPlan(
      id: Db.text(map['id']),
      code: Db.text(map['code']),
      nameAr: Db.text(map['name_ar']),
      nameEn: Db.text(map['name_en']),
      descriptionAr: Db.textOrNull(map['description_ar']),
      descriptionEn: Db.textOrNull(map['description_en']),
      price: Db.asDouble(map['price']),
      currencyCode: Db.text(map['currency_code'], 'SAR'),
      durationDays: Db.asInt(map['duration_days'], fallback: 30),
      cupsPerCycle: Db.asInt(map['cups_per_cycle']),
      bonusType: Db.text(map['bonus_type'], 'none'),
      bonusValue: Db.asDouble(map['bonus_value']),
      bonusExpiresWithCycle: Db.asBool(
        map['bonus_expires_with_cycle'],
        fallback: true,
      ),
      rolloverCapCups: Db.asInt(map['rollover_cap_cups']),
      renewalPolicy: Db.text(map['renewal_policy'], 'manual'),
      autoRenewSupported: Db.asBool(map['auto_renew_supported']),
      allBranches: Db.asBool(map['all_branches'], fallback: true),
      productScope: Db.text(map['product_scope'], 'all'),
      isActive: Db.asBool(map['is_active'], fallback: true),
      isForSale: Db.asBool(map['is_for_sale'], fallback: true),
      imageUrl: Db.textOrNull(map['image_url']),
      branchIds: _stringList(map['branch_ids']),
      productIds: _stringList(map['product_ids']),
    );
  }

  static List<String> _stringList(dynamic value) {
    if (value is List) {
      return [for (final item in value) item.toString()];
    }
    return const [];
  }
}
