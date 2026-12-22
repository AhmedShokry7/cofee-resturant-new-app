import 'package:admin_app/core/locale/app_locale.dart';

abstract final class HrLeavePolicyStrings {
  static bool get _ar => AppLocale.instance.isArabic;

  static String get title => _ar ? 'سياسات الإجازات' : 'Leave policies';
  static String get help => _ar
      ? 'الإعدادات بلا قيم افتراضية. أرفق مرجع الشركة أو المصدر القانوني، ويجب أن يعتمد شخص آخر كل إصدار.'
      : 'No policy values are prefilled. Add the company or legal source; another person must approve each version.';
  static String get leaveType => _ar ? 'نوع الإجازة' : 'Leave type';
  static String get effectiveFrom => _ar ? 'ساري من' : 'Effective from';
  static String get effectiveTo => _ar ? 'ساري حتى' : 'Effective to';
  static String get noEndDate => _ar ? 'بلا تاريخ نهاية' : 'No end date';
  static String get annualEntitlement =>
      _ar ? 'الاستحقاق السنوي (أيام)' : 'Annual entitlement (days)';
  static String get accrualMethod => _ar ? 'طريقة الاستحقاق' : 'Accrual method';
  static String get annualUpfront => _ar ? 'دفعة سنوية' : 'Annual upfront';
  static String get serviceDayProrated =>
      _ar ? 'تناسب أيام الخدمة' : 'Prorate by service days';
  static String get manual => _ar ? 'إدخال يدوي' : 'Manual entry';
  static String get carryoverCap =>
      _ar ? 'الحد الأقصى للترحيل (أيام)' : 'Carryover cap (days)';
  static String get dayCountBasis =>
      _ar ? 'احتساب أيام الإجازة' : 'Leave day count';
  static String get calendarDays => _ar ? 'أيام تقويمية' : 'Calendar days';
  static String get publishedWorkdays =>
      _ar ? 'أيام الجداول المنشورة' : 'Published scheduled workdays';
  static String get sourceReference =>
      _ar ? 'مصدر السياسة أو مرجعها' : 'Policy source or reference';
  static String get sourceHelp => _ar
      ? 'مطلوب. أدخل رابط المستند أو معرّف سياسة الشركة المعتمدة.'
      : 'Required. Enter a document link or approved company policy identifier.';
  static String get note => _ar ? 'ملاحظة' : 'Note';
  static String get saveDraft => _ar ? 'حفظ كمسودة' : 'Save draft';
  static String get history => _ar ? 'إصدارات السياسة' : 'Policy versions';
  static String get historyEmpty => _ar
      ? 'لم تُعتمد أو تُجهز سياسة لهذا النوع.'
      : 'No policy versions have been prepared.';
  static String get draft => _ar ? 'مسودة' : 'Draft';
  static String get approved => _ar ? 'معتمدة' : 'Approved';
  static String get preparedBy => _ar ? 'أعدها' : 'Prepared by';
  static String get approvedBy => _ar ? 'اعتمدها' : 'Approved by';
  static String get approve => _ar ? 'اعتماد الإصدار' : 'Approve version';
  static String get makerCannotApprove => _ar
      ? 'يجب أن يعتمد الإصدار مستخدم آخر.'
      : 'A different user must approve this version.';
  static String get applyCurrentYear => _ar
      ? 'تطبيق الاستحقاق على السنة الحالية'
      : 'Apply accrual to current year';
  static String get applyHelp => _ar
      ? 'إجراء صريح وقابل للتدقيق. سيُحفظ الرصيد الموجود كما هو.'
      : 'Explicit and audited. Existing balances are preserved.';
  static String get accrualApplied =>
      _ar ? 'تم تطبيق الاستحقاق' : 'Accrual applied';
  static String accrualResult(int applied, int skipped) => _ar
      ? 'أضيف رصيد إلى $applied موظف؛ تُرك $skipped رصيد موجود دون تغيير.'
      : 'Balances added for $applied employees; $skipped existing balances were left unchanged.';
  static String get policyDraftSaved =>
      _ar ? 'حُفظت مسودة سياسة الإجازات.' : 'Leave policy draft saved.';
}
