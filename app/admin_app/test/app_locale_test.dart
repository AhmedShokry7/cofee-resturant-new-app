import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppLocale.instance.debugSet(AppLanguage.english);
  });

  tearDown(() {
    AppLocale.instance.debugSet(AppLanguage.english);
  });

  test('initialize restores a saved language', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'admin_app_language': 'ar',
    });
    await AppLocale.instance.initialize();
    expect(AppLocale.instance.language, AppLanguage.arabic);
    expect(AppLocale.instance.textDirection, TextDirection.rtl);
  });

  test('setLanguage persists the selection', () async {
    await AppLocale.instance.setLanguage(AppLanguage.arabic);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('admin_app_language'), 'ar');
    expect(AppLocale.instance.isArabic, isTrue);

    await AppLocale.instance.setLanguage(AppLanguage.english);
    expect(preferences.getString('admin_app_language'), 'en');
  });

  test('Arabic interface copy uses masculine or neutral wording', () {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final visibleCopy = <String>[
      S.marketingHubSubtitle,
      S.marketingHeroTitle,
      S.marketingHeroDescription,
      S.marketingCampaignsEmptyDescription,
      S.marketingCouponsToolDescription,
      S.marketingLoyaltyToolDescription,
      S.marketingBannersToolDescription,
      S.marketingEmailToolDescription,
      S.marketingReviewsToolDescription,
      S.ordersDescription,
      S.staffDescription,
      S.cartsDescription,
      S.paymentsDescription,
      S.subscriptionsDescription,
      S.subscriptionsCreateSubtitle,
      S.subscriptionsCreatePlanHint,
      S.subscriptionsCreatePaymentHint,
      S.subscriptionPlansDescription,
      S.noSubscriptionPlans,
      S.subscriptionPlanDuplicateCode,
      S.subscriptionPlanInvalidData,
      S.subscriptionPlanInvalidNumber,
      S.subscriptionPlanInvalidPrice,
      S.subscriptionPlanProductsHint,
      S.subscriptionPlanProductsRequired,
      S.subscriptionPlanProductsSaveMissing,
      S.subscriptionPlanProductsSaveInvalid,
      S.loyaltyDescription,
      S.loyaltyProgramDialogIntro,
      S.loyaltyProgramPresetsLabel,
      S.loyaltyProgramPreviewAmountLabel,
      S.loyaltyProgramPreviewPending,
      S.loyaltyRewardTargetMissing,
      S.loyaltyRewardStockHint,
      S.loyaltyRewardStockHelp,
      S.loyaltyRewardInvalidPoints,
      S.loyaltyRewardInvalidStock,
      S.loyaltyRewardInvalidTarget,
      S.loyaltyRewardSaveFailed,
      S.loyaltyRewardActionFailed,
      S.loyaltyRewardDeleteConfirm,
      S.loyaltyRewardDeleteHasRedemptions,
      S.loyaltyLoadFailed,
      S.reviewsDescription,
      S.reviewsDistributionHint,
      S.reviewsDeleteFailed,
      S.reviewsToggleFailed,
      S.rolesDescription,
      S.permissionsDialogSubtitle,
      S.permissionSaveFailed,
      S.roleCreateSubtitle,
      S.roleEditSubtitle,
      S.roleSaveFailed,
      S.subscriptionPlanInvalidCode,
      S.subscriptionPlanInvalidCurrency,
    ];
    final feminineAddress = RegExp(
      r'خطّطي|تابعي|حوّلي|أنشئي|جهّزي|ابدئي|أضيفي|راجعي|اختاري|سجلي|أدخلي|حدّدي|حددي|اجعلي|اتركي|تحكمي|جرّبي|حاولي|احذفي|أوقفي|استخدمي',
    );

    expect(
      visibleCopy.where(feminineAddress.hasMatch),
      isEmpty,
      reason: 'Arabic UI copy should address users inclusively.',
    );
  });

  test('switching updates locale and text direction', () {
    AppLocale.instance.debugSet(AppLanguage.english);
    expect(AppLocale.instance.locale, const Locale('en'));
    expect(AppLocale.instance.textDirection, TextDirection.ltr);

    AppLocale.instance.debugSet(AppLanguage.arabic);
    expect(AppLocale.instance.locale, const Locale('ar'));
    expect(AppLocale.instance.textDirection, TextDirection.rtl);
  });
}
