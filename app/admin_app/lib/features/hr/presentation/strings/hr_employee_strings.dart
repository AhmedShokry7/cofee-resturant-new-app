import 'package:admin_app/core/locale/app_locale.dart';

/// Temporary feature-owned vocabulary. The host shell can map these labels to
/// shared `S` entries without coupling this feature to Staff's identity copy.
abstract final class HrEmployeeStrings {
  static bool get _ar => AppLocale.instance.isArabic;

  static String get fileAction => _ar ? 'الملف الوظيفي' : 'Employment file';
  static String get fileTitle => _ar ? 'ملف الموظف' : 'Employee file';
  static String get overview => _ar ? 'نظرة عامة' : 'Overview';
  static String get employment => _ar ? 'العمل' : 'Employment';
  static String get employmentHistory =>
      _ar ? 'سجل العمل' : 'Employment history';
  static String get organization => _ar ? 'التنظيم' : 'Organization';
  static String get attendance => _ar ? 'الحضور' : 'Attendance';
  static String get leave => _ar ? 'الإجازات' : 'Leave';
  static String get payAndFinance => _ar ? 'الأجور والماليات' : 'Pay & finance';
  static String get performanceAndRelations =>
      _ar ? 'الأداء والعلاقات' : 'Performance & relations';
  static String get documents => _ar ? 'المستندات' : 'Documents';
  static String get operations => _ar ? 'العقود والعهد' : 'Contracts & assets';
  static String get documentsPrivateHelp => _ar
      ? 'مستندات خاصة بصلاحيات وصول محددة. الملفات المتاحة PDF أو JPEG أو PNG حتى 20 ميغابايت.'
      : 'Private documents with scoped access. PDF, JPEG or PNG files up to 20 MB.';
  static String get documentsRestricted => _ar
      ? 'لا تملك صلاحية عرض مستندات الموظف.'
      : 'You do not have permission to view employee documents.';
  static String get noDocuments =>
      _ar ? 'لا توجد مستندات محفوظة' : 'No documents have been saved';
  static String get uploadDocument => _ar ? 'رفع مستند' : 'Upload document';
  static String get documentType => _ar ? 'نوع المستند' : 'Document type';
  static String get documentContract => _ar ? 'عقد عمل' : 'Employment contract';
  static String get documentIdentity => _ar ? 'هوية' : 'Identity';
  static String get documentDeductionConsent =>
      _ar ? 'موافقة خطية على خصم' : 'Written deduction consent';
  static String get documentOvertimeConsent =>
      _ar ? 'موافقة العامل على ساعات إضافية' : 'Worker overtime consent';
  static String get documentDamageEvidence =>
      _ar ? 'دليل واقعة أو ضرر' : 'Incident or damage evidence';
  static String get documentArticle91NoticeDelivery =>
      _ar ? 'إثبات تسليم إشعار المادة 91' : 'Article 91 notice delivery proof';
  static String get documentCourtJudgment =>
      _ar ? 'حكم المحكمة العمالية' : 'Labor Court judgment';
  static String get documentRefundPayment =>
      _ar ? 'إثبات استرداد خصم' : 'Deduction refund payment proof';
  static String get documentQualification => _ar ? 'مؤهل' : 'Qualification';
  static String get documentMedical => _ar ? 'مستند طبي' : 'Medical document';
  static String get documentOther => _ar ? 'مستند آخر' : 'Other document';
  static String get documentTitle => _ar ? 'اسم المستند' : 'Document title';
  static String get documentSource =>
      _ar ? 'المرجع أو المصدر (اختياري)' : 'Reference or source (optional)';
  static String get documentExpiryOptional =>
      _ar ? 'إضافة تاريخ انتهاء اختياري' : 'Add optional expiry date';
  static String get documentExpires => _ar ? 'ينتهي في' : 'Expires';
  static String get documentVersion => _ar ? 'الإصدار' : 'Version';
  static String get documentUploadedBy => _ar ? 'رفعه' : 'Uploaded by';
  static String get documentActive => _ar ? 'ساري' : 'Active';
  static String get documentReady => _ar ? 'جاهز' : 'Ready';
  static String get documentSuperseded =>
      _ar ? 'إصدار سابق' : 'Previous version';
  static String get documentArchivedStatus => _ar ? 'مؤرشف' : 'Archived';
  static String get openDocument => _ar ? 'فتح المستند' : 'Open document';
  static String get archive => _ar ? 'أرشفة' : 'Archive';
  static String get archiveDocument =>
      _ar ? 'أرشفة المستند' : 'Archive document';
  static String get archiveDocumentHelp => _ar
      ? 'سيبقى المستند محفوظًا في سجل الملف ولن يظهر كإصدار ساري.'
      : 'The file stays in history and will no longer be the active version.';
  static String get documentUploaded =>
      _ar ? 'تم رفع المستند.' : 'Document uploaded.';
  static String get documentArchived =>
      _ar ? 'تمت أرشفة المستند.' : 'Document archived.';
  static String get documentUploadFailed =>
      _ar ? 'تعذر رفع المستند.' : 'Could not upload the document.';
  static String get documentOpenFailed =>
      _ar ? 'تعذر فتح المستند.' : 'Could not open the document.';
  static String get documentBytesUnavailable => _ar
      ? 'تعذر قراءة الملف المحدد. اختر الملف مرة أخرى.'
      : 'The selected file could not be read. Choose it again.';
  static String get editEmployment =>
      _ar ? 'تعديل بيانات العمل' : 'Edit employment';
  static String get save => _ar ? 'حفظ بيانات العمل' : 'Save employment';
  static String get saving => _ar ? 'جارٍ الحفظ…' : 'Saving…';
  static String get saved => _ar ? 'تم حفظ بيانات العمل' : 'Employment saved';
  static String get cancel => _ar ? 'إلغاء' : 'Cancel';
  static String get retry => _ar ? 'إعادة المحاولة' : 'Retry';
  static String get close => _ar ? 'إغلاق' : 'Close';
  static String get loading =>
      _ar ? 'جارٍ تحميل الملف الوظيفي…' : 'Loading employment file…';
  static String get loadFailed =>
      _ar ? 'تعذر تحميل الملف الوظيفي' : 'Could not load the employment file';
  static String get saveFailed =>
      _ar ? 'تعذر حفظ بيانات العمل' : 'Could not save employment';
  static String get noEmployment => _ar
      ? 'لا توجد بيانات عمل لهذا الحساب'
      : 'No employment record is available for this account';
  static String get noValue => _ar ? 'غير محدد' : 'Not set';
  static String get noRows => _ar ? 'لا توجد سجلات' : 'No records';
  static String get article99Title =>
      _ar ? 'مراجعة ساعات العمل حسب المادة 99' : 'Article 99 work-hour reviews';
  static String get article99Help => _ar
      ? 'لا يتغير حد الموظف إلا بعد توثيق نشاط المنشأة ومهمة الموظف ومصدر المراجعة. هذا سجل مراجعة إداري ولا يثبت الأهلية القانونية بذاته.'
      : 'A worker limit changes only after the establishment activity, employee job and review source are recorded. This is an HR review record, not independent proof of legal eligibility.';
  static String get article99Employee => _ar ? 'الموظف' : 'Employee';
  static String get article99DailyLimit => _ar ? 'الحد اليومي' : 'Daily limit';
  static String get article99SevenHours => _ar ? '7 ساعات' : '7 hours';
  static String get article99EightHours =>
      _ar ? '8 ساعات (الحد الأساسي)' : '8 hours (baseline)';
  static String get article99CurrentlyApplies =>
      _ar ? 'ساري على الوظيفة الحالية' : 'Applies to current job';
  static String get article99NeedsReview =>
      _ar ? 'تغيّر المسمى ويحتاج مراجعة' : 'Job title changed; review required';
  static String get article99NineHours => _ar ? '9 ساعات' : '9 hours';
  static String get article99JobTitle =>
      _ar ? 'المسمى الوظيفي الحالي' : 'Current job title';
  static String get article99EstablishmentActivity =>
      _ar ? 'النشاط المرخص للمنشأة' : 'Licensed establishment activity';
  static String get article99Source => _ar ? 'مصدر المراجعة' : 'Review source';
  static String get article99ConfirmActivity => _ar
      ? 'راجعت النشاط المرخص للمنشأة ومصدره'
      : 'I reviewed the licensed activity and its source';
  static String get article99ConfirmJob => _ar
      ? 'راجعت وظيفة الموظف ومصدر تصنيفه'
      : 'I reviewed the employee job and its classification source';
  static String get article99Save =>
      _ar ? 'حفظ مراجعة الموظف' : 'Save employee review';
  static String get article99Saved =>
      _ar ? 'تم حفظ مراجعة المادة 99' : 'Article 99 review saved';
  static String get article99Required => _ar
      ? 'اختر موظفًا وأكمل المسمى والنشاط والمصدر والتأكيدين'
      : 'Choose an employee and complete the job, activity, source and both confirmations';
  static String get article99NoEmployees => _ar
      ? 'لا يوجد موظفون ضمن نطاق صلاحيتك'
      : 'No employees are available in your access scope';
  static String get restricted => _ar
      ? 'لا تملك صلاحية عرض هذه البيانات'
      : 'You do not have permission to view this data';
  static String get accountStatus => _ar ? 'حالة الحساب' : 'Account status';
  static String get employmentStatus =>
      _ar ? 'الحالة الوظيفية' : 'Employment status';
  static String get fullName => _ar ? 'الاسم' : 'Name';
  static String get email => _ar ? 'البريد الإلكتروني' : 'Email';
  static String get employeeNumber => _ar ? 'الرقم الوظيفي' : 'Employee number';
  static String get department => _ar ? 'القسم' : 'Department';
  static String get jobTitle => _ar ? 'المسمى الوظيفي' : 'Job title';
  static String get employmentType => _ar ? 'نوع التوظيف' : 'Employment type';
  static String get hireDate => _ar ? 'تاريخ التعيين' : 'Hire date';
  static String get terminationDate =>
      _ar ? 'تاريخ انتهاء العمل' : 'Termination date';
  static String get phone => _ar ? 'رقم التواصل' : 'Phone';
  static String get emergencyName =>
      _ar ? 'اسم جهة اتصال الطوارئ' : 'Emergency contact name';
  static String get emergencyPhone =>
      _ar ? 'هاتف الطوارئ' : 'Emergency contact phone';
  static String get notes => _ar ? 'ملاحظات' : 'Notes';
  static String get branches => _ar ? 'الفروع' : 'Branches';
  static String get roles => _ar ? 'الأدوار' : 'Roles';
  static String get acceptedAt =>
      _ar ? 'تاريخ تفعيل الحساب' : 'Account accepted';
  static String get active => _ar ? 'نشط' : 'Active';
  static String get probation => _ar ? 'فترة تجربة' : 'Probation';
  static String get onLeave => _ar ? 'في إجازة' : 'On leave';
  static String get terminated => _ar ? 'منتهٍ' : 'Terminated';
  static String get fullTime => _ar ? 'دوام كامل' : 'Full time';
  static String get partTime => _ar ? 'دوام جزئي' : 'Part time';
  static String get contract => _ar ? 'عقد' : 'Contract';
  static String get invalidDate => _ar
      ? 'أدخل تاريخًا صحيحًا بصيغة YYYY-MM-DD'
      : 'Enter a valid date as YYYY-MM-DD';
  static String get terminationRequired => _ar
      ? 'أدخل تاريخ انتهاء العمل للحالة المنتهية'
      : 'A termination date is required for terminated employment';
  static String get terminationBeforeHire => _ar
      ? 'يجب ألا يسبق انتهاء العمل تاريخ التعيين'
      : 'Termination cannot be before the hire date';
  static String get code => _ar ? 'الرمز' : 'Code';
  static String get status => _ar ? 'الحالة' : 'Status';
  static String get date => _ar ? 'التاريخ' : 'Date';
  static String get amount => _ar ? 'المبلغ' : 'Amount';
  static String get reason => _ar ? 'السبب' : 'Reason';
  static String get salary => _ar ? 'الراتب' : 'Salary';
  static String get gross => _ar ? 'الإجمالي' : 'Gross';
  static String get deductions => _ar ? 'الخصومات' : 'Deductions';
  static String get net => _ar ? 'الصافي' : 'Net';
  static String get outstanding => _ar ? 'المتبقي' : 'Outstanding';
  static String get effectiveFrom => _ar ? 'ساري من' : 'Effective from';
  static String get effectiveTo => _ar ? 'ساري حتى' : 'Effective to';
  static String get historyEffectiveOn => _ar ? 'تاريخ الأثر' : 'Effective on';
  static String get historyRecorded => _ar ? 'سُجّل' : 'Recorded';
  static String get historyChangedBy => _ar ? 'عدّله' : 'Changed by';
  static String get historyChange =>
      _ar ? 'تغيير بيانات العمل' : 'Employment terms changed';
  static String get historyLoading =>
      _ar ? 'جارٍ تحميل سجل العمل…' : 'Loading employment history…';
  static String get historyLoadFailed => _ar
      ? 'تعذر تحميل سجل العمل. تحقق من الاتصال والصلاحية ثم أعد المحاولة.'
      : 'Could not load employment history. Check access and connection, then retry.';
  static String get historyEmpty => _ar
      ? 'لم تُسجّل تغييرات على بيانات العمل بعد.'
      : 'No employment term changes have been recorded yet.';
  static String get employmentEffectiveHelp => _ar
      ? 'يُسجّل هذا التاريخ كتاريخ سريان للتغيير. تُطبّق البيانات الحالية فور الحفظ؛ التواريخ المستقبلية غير متاحة.'
      : 'Records when the change took effect. Current details update on save; future effective dates are unavailable.';
  static String get futureEffectiveDate => _ar
      ? 'اختر تاريخ اليوم أو تاريخًا سابقًا. جدولة التغييرات المستقبلية غير متاحة.'
      : 'Choose today or an earlier date. Future changes cannot be scheduled yet.';

  static String historyFieldLabel(String key) => switch (key) {
    'employee_number' => employeeNumber,
    'department' => department,
    'job_title' => jobTitle,
    'employment_type' => employmentType,
    'employment_status' => employmentStatus,
    'hired_on' => hireDate,
    'terminated_on' => terminationDate,
    _ => key,
  };
}
