import 'package:admin_app/core/locale/app_locale.dart';

abstract final class HrFinanceStrings {
  static bool get _ar => AppLocale.instance.isArabic;
  static String get title =>
      _ar ? 'العمليات المالية للموظفين' : 'Employee finance';
  static String get subtitle => _ar
      ? 'السلف والتسويات وفروقات الصناديق ضمن الصلاحيات والنطاق.'
      : 'Advances, adjustments and cashier discrepancies within your access scope.';
  static String get advances => _ar ? 'السلف' : 'Advances';
  static String get adjustments => _ar ? 'التسويات' : 'Adjustments';
  static String get discrepancies =>
      _ar ? 'فروقات الصندوق' : 'Cash discrepancies';
  static String get all => _ar ? 'الكل' : 'All';
  static String get pending => _ar ? 'معلّق' : 'Pending';
  static String get approved => _ar ? 'معتمد' : 'Approved';
  static String get rejected => _ar ? 'مرفوض' : 'Rejected';
  static String get disbursed => _ar ? 'مصروف' : 'Disbursed';
  static String get settled => _ar ? 'مسدد' : 'Settled';
  static String get cancelled => _ar ? 'ملغى' : 'Cancelled';
  static String get reversed => _ar ? 'معكوس' : 'Reversed';
  static String get noRecords => _ar ? 'لا توجد سجلات' : 'No records';
  static String get employee => _ar ? 'الموظف' : 'Employee';
  static String get amount => _ar ? 'المبلغ' : 'Amount';
  static String get installment => _ar ? 'قسط الخصم' : 'Payroll installment';
  static String get outstanding => _ar ? 'المتبقي' : 'Outstanding';
  static String get settledAmount => _ar ? 'المسدد' : 'Recovered';
  static String get reason => _ar ? 'السبب' : 'Reason';
  static String get note => _ar ? 'ملاحظة المراجعة' : 'Review note';
  static String get evidence =>
      _ar ? 'الدليل أو المرجع' : 'Evidence or reference';
  static String get approve => _ar ? 'اعتماد' : 'Approve';
  static String get reject => _ar ? 'رفض' : 'Reject';
  static String get disburse => _ar ? 'تسجيل الصرف' : 'Record disbursement';
  static String get cancel => _ar ? 'إلغاء' : 'Cancel';
  static String get reverse => _ar ? 'عكس التسوية' : 'Reverse adjustment';
  static String get create => _ar ? 'إضافة تسوية' : 'Create adjustment';
  static String get save => _ar ? 'حفظ' : 'Save';
  static String get kind => _ar ? 'نوع التسوية' : 'Adjustment type';
  static String get allowance => _ar ? 'بدل' : 'Allowance';
  static String get bonus => _ar ? 'مكافأة' : 'Bonus';
  static String get commission => _ar ? 'عمولة' : 'Commission';
  static String get overtime => _ar ? 'عمل إضافي' : 'Overtime';
  static String get deduction => _ar ? 'خصم' : 'Deduction';
  static String get writtenConsent =>
      _ar ? 'موافقة خطية مرفقة' : 'Written consent attached';
  static String get selectConsentDocument => _ar
      ? 'اختر مستند الموافقة الخطية الساري'
      : 'Select the active written-consent document';
  static String get consentDocumentMissing => _ar
      ? 'ارفع مستند الموافقة من ملف الموظف أولًا'
      : 'Upload the signed consent from the employee file first';
  static String get consentDocumentNotActive => _ar
      ? 'لا يوجد مستند موافقة خطية ساري'
      : 'No active written-consent document';
  static String get consentLoadError => _ar
      ? 'تعذر تحميل مستندات الموافقة. أعد المحاولة قبل المتابعة.'
      : 'Could not load consent documents. Retry before continuing.';
  static String get overtimeAnnualHours => _ar
      ? 'الساعات المسجلة هذا العام: {used} من 720، والمتبقي {remaining} ساعة.'
      : 'Recorded this year: {used} of 720 hours; {remaining} hours remain.';
  static String get overtimeConsentRequired => _ar
      ? 'يتجاوز هذا الطلب السقف السنوي. أرفق موافقة العامل الخطية السارية من ملفه الوظيفي.'
      : 'This request exceeds the annual default. Attach the worker’s active written consent from their employee file.';
  static String get overtimeWorkerConsentActive => _ar
      ? 'العامل وافق على تجاوز السقف السنوي من خلال حسابه. ستُرفق موافقته بهذا الطلب.'
      : 'The worker consented to exceed the annual default in their own account. Their consent will be linked to this request.';
  static String get overtimeWorkerConsentRecorded => _ar
      ? 'موافقة العامل محفوظة من حسابه الشخصي'
      : 'Worker consent recorded from their own account';
  static String get overtimeConsentMissing => _ar
      ? 'لا توجد موافقة عامل سارية. ارفع المستند من الملف الوظيفي أولًا.'
      : 'No active worker consent is available. Upload it from the employee file first.';
  static String get overtimeUsageUnavailable => _ar
      ? 'تعذر التحقق من الساعات السنوية. أعد المحاولة قبل الحفظ.'
      : 'Could not verify annual hours. Retry before saving.';
  static String get overtimeAssignmentRequired => _ar
      ? 'يجب اختيار تكليف إلكتروني صادر للعامل في هذا اليوم قبل إدراج الساعات في الرواتب. أصدر التكليف من صفحة الجداول أولًا.'
      : 'Select an electronic assignment issued to this worker for this date before adding overtime to payroll. Issue it from Schedules first.';
  static String get overtimeAssignmentLoadError => _ar
      ? 'تعذر تحميل التكليفات لهذا العامل واليوم.'
      : 'Could not load assignments for this employee and date.';
  static String get overtimeAssignmentHoursExceeded => _ar
      ? 'لا يمكن إدراج ساعات أكثر من الساعات المحددة في التكليف.'
      : 'Recorded hours cannot exceed the hours in the assignment.';
  static String get overtimeAssignmentLabel =>
      _ar ? 'التكليف الصادر للعامل' : 'Employee-directed assignment';
  static String get overtimeAssignmentReceived => _ar ? 'مؤكد' : 'Confirmed';
  static String get overtimeAssignmentNotReceived =>
      _ar ? 'لم يؤكد بعد' : 'Not confirmed yet';
  static String get retry => _ar ? 'إعادة المحاولة' : 'Retry';
  static String get effectiveDate => _ar ? 'تاريخ السريان' : 'Effective date';
  static String get status => _ar ? 'الحالة' : 'Status';
  static String get claimed =>
      _ar ? 'أُدرجت في مسير رواتب' : 'Included in payroll';
  static String get branch => _ar ? 'الفرع' : 'Branch';
  static String get cashier => _ar ? 'أمين الصندوق' : 'Cashier';
  static String get attributedEmployee =>
      _ar ? 'الموظف المسؤول' : 'Attributed employee';
  static String get signedVariance => _ar ? 'فرق الصندوق' : 'Cash variance';
  static String get explain => _ar ? 'توضيح' : 'Explain';
  static String get reconcile =>
      _ar ? 'إحالة للمطابقة' : 'Require reconciliation';
  static String get confirm => _ar ? 'تأكيد المسؤولية' : 'Confirm attribution';
  static String get deduct => _ar ? 'اعتماد خصم' : 'Approve deduction';
  static String get workerAppeal => _ar ? 'اعتراض العامل' : 'Worker appeal';
  static String get reviewWorkerAppeal =>
      _ar ? 'مراجعة الاعتراض' : 'Review appeal';
  static String get workerAppealPending =>
      _ar ? 'بانتظار المراجعة' : 'Awaiting review';
  static String get workerAppealUpheld =>
      _ar ? 'تمت مراجعة الاعتراض' : 'Appeal reviewed';
  static String get courtJudgment =>
      _ar ? 'حكم المحكمة العمالية' : 'Labor Court judgment';
  static String get recordCourtJudgment =>
      _ar ? 'تسجيل الحكم' : 'Record court judgment';
  static String get employerCourtAward =>
      _ar ? 'المبلغ المحكوم به لصاحب العمل' : 'Amount awarded to employer';
  static String get courtJudgmentDate => _ar ? 'تاريخ الحكم' : 'Judgment date';
  static String get courtJudgmentDocument =>
      _ar ? 'مستند الحكم من ملف الموظف' : 'Court judgment in employee file';
  static String get courtJudgmentDocumentMissing => _ar
      ? 'ارفع مستند الحكم بنوع «حكم عمالي» في ملف الموظف أولًا.'
      : 'Upload a Labor Court judgment document to the employee file first.';
  static String get courtJudgmentSummary => _ar
      ? 'الخصم المدفوع، والمبلغ المحكوم به، والاسترداد المطلوب'
      : 'Paid deduction, court award and refund due';
  static String get courtRefundDue => _ar ? 'الاسترداد المستحق' : 'Refund due';
  static String get courtRefundPaid => _ar ? 'المسترد' : 'Refunded';
  static String get courtRefundDeadline =>
      _ar ? 'آخر موعد للاسترداد' : 'Refund deadline';
  static String get courtRefundOverdue => _ar
      ? 'تجاوز موعد الاسترداد المسجل؛ سجّل التحويل فور تنفيذه.'
      : 'Recorded refund deadline has passed; record the transfer once completed.';
  static String get recordRefundPayment =>
      _ar ? 'تسجيل تحويل الاسترداد' : 'Record refund transfer';
  static String get refundPaymentDocument =>
      _ar ? 'إثبات التحويل من ملف الموظف' : 'Transfer proof in employee file';
  static String get refundPaymentDocumentMissing => _ar
      ? 'ارفع إثبات التحويل بنوع «إثبات استرداد خصم» في ملف الموظف أولًا.'
      : 'Upload a deduction refund payment proof to the employee file first.';
  static String get paidOn => _ar ? 'تاريخ التحويل' : 'Transfer date';
  static String get courtCaseAlreadyRecorded =>
      _ar ? 'تم تسجيل الحكم بالفعل' : 'Court judgment already recorded';
  static String get article91Evidence => _ar
      ? 'دليل مسؤولية العامل (مرجع أو وصف الدليل)'
      : 'Evidence of worker responsibility (reference or description)';
  static String get article91EvidenceDocument => _ar
      ? 'مستند الدليل المرفق بملف الموظف'
      : 'Evidence document in the employee file';
  static String get article91EvidenceMissing => _ar
      ? 'ارفع مستند الواقعة من ملف الموظف أولًا'
      : 'Upload the incident evidence in the employee file first';
  static String get workerNotifiedAt =>
      _ar ? 'تاريخ إبلاغ العامل بالواقعة' : 'Date the worker was notified';
  static String get article91NoticeDeliveryMethod =>
      _ar ? 'وسيلة الإبلاغ الفعلية' : 'Actual notice delivery method';
  static String get article91NoticeDeliveryDocument => _ar
      ? 'إثبات تسليم الإشعار من ملف العامل'
      : 'Notice delivery proof from the employee file';
  static String get article91NoticeDeliveryMissing => _ar
      ? 'ارفع إثبات تسليم الإشعار في ملف العامل أولًا'
      : 'Upload notice delivery proof in the employee file first';
  static String get liabilityBasis =>
      _ar ? 'أساس المسؤولية' : 'Basis of liability';
  static String get workerNegligence =>
      _ar ? 'إهمال العامل' : 'Worker negligence';
  static String get instructionViolation =>
      _ar ? 'مخالفة تعليمات موثقة' : 'Documented instruction violation';
  static String get thirdPartyFault => _ar
      ? 'توجد مساهمة من طرف ثالث؛ لا تعتمد خصمًا على العامل'
      : 'A third party contributed; do not charge the worker';
  static String get forceMajeure => _ar
      ? 'الواقعة بسبب قوة قاهرة؛ لا تعتمد خصمًا على العامل'
      : 'Force majeure contributed; do not charge the worker';
  static String get article91ExcludedCause => _ar
      ? 'لا يمكن اعتماد الخصم مع وجود مساهمة لطرف ثالث أو قوة قاهرة.'
      : 'A worker deduction cannot be approved when a third party or force majeure contributed.';
  static String get article91NoticeHelp => _ar
      ? 'أبلغ العامل فعليًا قبل المتابعة، ثم سجّل التاريخ والوسيلة واربط إثبات التسليم المحفوظ في ملفه. لا يُحسب موعد التظلم هنا لعدم اعتماد تقويم أيام العمل والعطل؛ تأكيد العامل للاستلام دليل إضافي وليس موافقة على الخصم.'
      : 'Actually notify the worker first, then record the date and method and link delivery proof stored in their file. This screen does not calculate the grievance deadline because no working-day and holiday calendar is approved. The worker’s receipt acknowledgement is additional evidence, not agreement with the deduction.';
  static String get close => _ar ? 'إغلاق الحالة' : 'Close case';
  static String get selectEmployee => _ar ? 'اختر موظفًا' : 'Select employee';
  static String get required =>
      _ar ? 'هذا الحقل مطلوب' : 'This field is required';
  static String get invalidNumber =>
      _ar ? 'أدخل مبلغًا صالحًا' : 'Enter a valid amount';
  static String get currency => _ar ? 'ر.س' : 'SAR';
  static String statusName(String value) => switch (value) {
    'pending' || 'pending_review' => pending,
    'approved' || 'confirmed' || 'deduction_approved' => approved,
    'rejected' => rejected,
    'disbursed' => disbursed,
    'settled' => settled,
    'cancelled' => cancelled,
    'reversed' => reversed,
    'explained' => _ar ? 'موضح' : 'Explained',
    'reconciliation_required' =>
      _ar ? 'يتطلب مطابقة' : 'Reconciliation required',
    'closed' => _ar ? 'مغلق' : 'Closed',
    _ => value,
  };
  static String kindName(String value) => switch (value) {
    'allowance' => allowance,
    'bonus' => bonus,
    'commission' => commission,
    'overtime' => overtime,
    'deduction' => deduction,
    _ => value,
  };
}
