import 'package:admin_app/core/locale/app_locale.dart';

abstract final class HrSettlementPolicyStrings {
  static bool get _ar => AppLocale.instance.isArabic;

  static String get title =>
      _ar ? 'سياسة التسوية النهائية' : 'Final settlement policy';
  static String get help => _ar
      ? 'لا توجد معادلة افتراضية. وثّق قاعدة الشركة ومصدرها وعملتها، ثم اعتمد إصدارها مستخدم آخر.'
      : 'No formula is prefilled. Record the company rule, source and currency, then have another user approve the version.';
  static String get currency =>
      _ar ? 'العملة (رمز ISO)' : 'Currency (ISO code)';
  static String get rule =>
      _ar ? 'قاعدة الشركة المكتوبة' : 'Written company rule';
  static String get source =>
      _ar ? 'مصدر السياسة المعتمد' : 'Approved policy source';
  static String get saveDraft =>
      _ar ? 'حفظ إصدار كمسودة' : 'Save policy version';
  static String get noVersions =>
      _ar ? 'لا توجد إصدارات للسياسة.' : 'No policy versions exist.';
  static String get draft => _ar ? 'مسودة' : 'Draft';
  static String get approved => _ar ? 'معتمدة' : 'Approved';
  static String get approve => _ar ? 'اعتماد الإصدار' : 'Approve version';
  static String get makerCannotApprove => _ar
      ? 'يجب أن يعتمد هذا الإصدار مستخدم آخر.'
      : 'A different user must approve this version.';
  static String get draftSaved =>
      _ar ? 'حُفظت مسودة السياسة.' : 'Policy draft saved.';
}
