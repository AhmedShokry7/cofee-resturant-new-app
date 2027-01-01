import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/utils/localized_digits.dart';

/// Every user-visible admin string in one place.
///
/// Each getter reads the current [AppLocale] at build time, so toggling the
/// language rebuilds the whole tree and every label flips together.
class S {
  S._();
  static String get orderPartialRefund =>
      _ar ? 'استرداد جزئي' : 'Partial refund';
  static String get orderPartialRefundAmount =>
      _ar ? 'المبلغ (ر.س)' : 'Amount (SAR)';
  static String get orderPartialRefundConfirm => _ar
      ? 'سيتم رد هذا المبلغ فقط إلى وسيلة الدفع. سيبقى الطلب مفتوحًا.'
      : 'Only this amount will be returned to the payment method. The order stays open.';
  static String get orderPartialRefundSuccess =>
      _ar ? 'تم تأكيد الاسترداد الجزئي' : 'Partial refund confirmed';
  static String get orderPartialRefundInvalid => _ar
      ? 'أدخل مبلغًا صحيحًا أقل من الرصيد المتبقي'
      : 'Enter a valid amount below the remaining balance';
  static String get moyasarRecoveryTitle =>
      _ar ? 'موثوقية مدفوعات مويسر' : 'Moyasar recovery';
  static String get paymentControlCenterTitle =>
      _ar ? 'مركز التحكم بالمدفوعات' : 'Payment Control Center';
  static String get paymentControlOverview => _ar ? 'نظرة عامة' : 'Overview';
  static String get paymentControlTransactions =>
      _ar ? 'المعاملات' : 'Transactions';
  static String get paymentControlMethods =>
      _ar ? 'طرق الدفع' : 'Payment methods';
  static String get paymentControlMerchant =>
      _ar ? 'إعداد التاجر' : 'Merchant configuration';
  static String get paymentControlRefunds =>
      _ar ? 'الاستردادات والاعتمادات' : 'Refunds and approvals';
  static String get paymentControlRecovery =>
      _ar ? 'الاسترداد والمطابقة' : 'Recovery and reconciliation';
  static String get paymentControlSettlements =>
      _ar ? 'التسويات' : 'Settlements';
  static String get paymentControlBankReconciliation =>
      _ar ? 'مطابقة كشوف البنك' : 'Bank reconciliation';
  static String get paymentControlOperations =>
      _ar ? 'الويبهوك والمهام' : 'Webhooks and workers';
  static String get paymentControlReports =>
      _ar ? 'التقارير المالية' : 'Financial reports';
  static String get paymentControlSettings =>
      _ar ? 'الإعدادات والأمان' : 'Settings and security';
  static String get paymentControlAudit =>
      _ar ? 'سجل التدقيق' : 'Audit history';
  static String get paymentControlInvoices =>
      _ar ? 'الفواتير الضريبية' : 'Tax invoices';
  static String get paymentControlSandbox => _ar ? 'اختبار' : 'Sandbox';
  static String get paymentControlLive => _ar ? 'مباشر' : 'Live';
  static String get paymentControlUnknown => _ar ? 'غير معروف' : 'Unknown';
  static String get paymentControlConfigured => _ar ? 'مهيأ' : 'Configured';
  static String get paymentControlEnabled => _ar ? 'مفعّل' : 'Enabled';
  static String get paymentControlVerified => _ar ? 'تم التحقق' : 'Verified';
  static String get paymentControlUnavailable =>
      _ar ? 'غير متاح' : 'Unavailable';
  static String get paymentControlFinancialActivity =>
      _ar ? 'الحركة المالية' : 'Financial activity';
  static String get paymentControlTransactionsCount =>
      _ar ? 'المعاملات' : 'Transactions';
  static String get paymentControlRefundsCount =>
      _ar ? 'عمليات الاسترداد' : 'Refunds';
  static String get paymentControlSettlementsCount =>
      _ar ? 'التسويات' : 'Settlements';
  static String get paymentControlOpenIssues =>
      _ar ? 'حالات تحتاج متابعة' : 'Open issues';
  static String get paymentControlEnvironment =>
      _ar ? 'بيئة الدفع' : 'Payment environment';
  static String get paymentControlCredentialStatus =>
      _ar ? 'حالة بيانات الاعتماد' : 'Credential status';
  static String get paymentControlMethodsMismatch => _ar
      ? 'تعارض في إعداد طريقة الدفع'
      : 'Payment method configuration mismatch';
  static String get paymentControlDatabaseAvailability =>
      _ar ? 'الإتاحة في قاعدة البيانات' : 'Database availability';
  static String get paymentControlServerAvailability =>
      _ar ? 'مهيأ على الخادم' : 'Server configured';
  static String get paymentControlOperational =>
      _ar ? 'الحالة التشغيلية' : 'Operational status';
  static String get paymentControlMerchantVerification =>
      _ar ? 'تحقق التاجر' : 'Merchant verified';
  static String get paymentControlMethodPrerequisites =>
      _ar ? 'متطلبات التفعيل' : 'Activation requirements';
  static String get paymentControlConfigurationVerifiedAt =>
      _ar ? 'آخر تحقق من الإعدادات' : 'Configuration last verified';
  static String get paymentControlWebhookReceipts =>
      _ar ? 'إشعارات الويبهوك المستلمة' : 'Webhook receipts';
  static String get paymentControlWebhookFailures =>
      _ar ? 'إشعارات الويبهوك الفاشلة' : 'Webhook failures';
  static String get paymentControlDuplicates =>
      _ar ? 'الإشعارات المكررة' : 'Duplicates';
  static String get paymentControlNotificationsPending =>
      _ar ? 'إشعارات العملاء المعلقة' : 'Customer notifications pending';
  static String get paymentControlWorkerHealth =>
      _ar ? 'حالة المهمة' : 'Worker health';
  static String get paymentControlWorkerHealthy => _ar ? 'سليم' : 'Healthy';
  static String get paymentControlWorkerRunning =>
      _ar ? 'قيد التشغيل' : 'Running';
  static String get paymentControlWorkerPending =>
      _ar ? 'قيد الانتظار' : 'Pending';
  static String get paymentControlWorkerDelayed => _ar ? 'متأخر' : 'Delayed';
  static String get paymentControlWorkerFailed => _ar ? 'فشل' : 'Failed';
  static String get paymentControlWorkerDisabled => _ar ? 'معطل' : 'Disabled';
  static String get paymentControlWorkerUnknown =>
      _ar ? 'الحالة غير معروفة' : 'Unknown';
  static String get paymentControlLastSuccess =>
      _ar ? 'آخر نجاح' : 'Last success';
  static String get paymentControlNextRun =>
      _ar ? 'التشغيل المتوقع' : 'Next expected run';
  static String get paymentControlWebhookHealth =>
      _ar ? 'صحة الويبهوك' : 'Webhook health';
  static String get paymentControlWebhookAuthentication =>
      _ar ? 'مصادقة الويبهوك' : 'Webhook authentication';
  static String get paymentControlAuthenticated =>
      _ar ? 'موثّق' : 'Authenticated';
  static String get paymentControlSuspension =>
      _ar ? 'إيقاف الدفع الإلكتروني' : 'Suspend electronic payments';
  static String get paymentControlResume =>
      _ar ? 'استئناف الدفع الإلكتروني' : 'Resume electronic payments';
  static String get paymentControlSuspensionReason => _ar
      ? 'سبب إلزامي للإيقاف أو الاستئناف'
      : 'Reason required for suspension or resumption';
  static String get paymentControlSuspensionConfirm => _ar
      ? 'تأكيد تغيير حالة الدفع الإلكتروني'
      : 'Confirm electronic payment state change';
  static String get paymentControlCashUnaffected => _ar
      ? 'لا يؤثر هذا الإعداد في الدفع النقدي.'
      : 'This setting does not affect cash payments.';
  static String get paymentControlInFlightRemain => _ar
      ? 'لن تُلغى المحاولات التي أُنشئت بالفعل؛ تستمر معالجتها والتحقق منها دون إعادة إرسال تلقائي.'
      : 'Attempts already issued are not cancelled; they continue through verification without automatic resubmission.';
  static String get paymentControlNoData =>
      _ar ? 'لا توجد بيانات متاحة' : 'No data available';
  static String get paymentControlLoadFailed => _ar
      ? 'تعذر تحميل حالة مركز الدفع'
      : 'Could not load Payment Control status';
  static String get paymentControlRetry => _ar ? 'إعادة المحاولة' : 'Retry';
  static String get paymentControlEnable => _ar ? 'تفعيل' : 'Enable';
  static String get paymentControlDisable => _ar ? 'تعطيل' : 'Disable';
  static String get paymentControlConfirm => _ar ? 'تأكيد' : 'Confirm';
  static String get paymentControlCancel => _ar ? 'إلغاء' : 'Cancel';
  static String get paymentControlReason =>
      _ar ? 'السبب (إلزامي)' : 'Reason (required)';
  static String get paymentControlMerchantCapabilities =>
      _ar ? 'قدرات التاجر' : 'Merchant capabilities';
  static String get paymentControlNotVerified =>
      _ar ? 'لم يتم التحقق' : 'Not verified';
  static String get paymentControlWebhookConfigured =>
      _ar ? 'سر الويبهوك مضبوط' : 'Webhook secret configured';
  static String get paymentControlAuditTitle =>
      _ar ? 'سجل التحكم' : 'Control audit';
  static String get paymentControlAuditEmpty =>
      _ar ? 'لا توجد تغييرات مسجلة' : 'No control changes recorded';
  static String get paymentControlActor => _ar ? 'المنفذ' : 'Changed by';
  static String get paymentControlSuspended =>
      _ar ? 'الدفع الإلكتروني متوقف' : 'Electronic payments are suspended';
  static String get paymentControlActive =>
      _ar ? 'الدفع الإلكتروني متاح' : 'Electronic payments are available';
  static String get paymentControlPrerequisiteMissing => _ar
      ? 'يتطلب التفعيل توافق إعداد الخادم وقاعدة البيانات وبيئة التاجر.'
      : 'Enablement requires matching server, database and merchant environment configuration.';
  static String get paymentControlGlobalPermissionRequired => _ar
      ? 'تتطلب هذه المعلومات صلاحية عرض إعدادات الدفع العامة.'
      : 'Viewing this information requires global payment configuration permission.';
  static String get paymentControlWebhookHistory =>
      _ar ? 'سجل إشعارات الويبهوك' : 'Webhook receipt history';
  static String get paymentControlNotificationSettings =>
      _ar ? 'إعدادات إشعارات الدفع' : 'Payment notification settings';
  static String get paymentControlNotificationActivation =>
      _ar ? 'تفعيل الإشعارات' : 'Notification activation';
  static String get paymentControlNotificationEventCount =>
      _ar ? 'أحداث مسجلة' : 'Recorded events';
  static String get paymentControlNotificationDeliveryCount =>
      _ar ? 'محاولات تسليم مسجلة' : 'Recorded delivery rows';
  static String get paymentControlNotActivated =>
      _ar ? 'غير مفعّلة' : 'Not activated';
  static String get paymentControlActivated => _ar ? 'مفعّلة' : 'Activated';
  static String get paymentControlReadiness =>
      _ar ? 'جاهزية الدفع' : 'Payment readiness';
  static String get paymentControlSandboxReadiness =>
      _ar ? 'إعداد بيئة الاختبار' : 'Sandbox runtime configuration';
  static String get paymentControlMethodsReady =>
      _ar ? 'طرق دفع متوافقة' : 'Compatible payment methods';
  static String get paymentControlReadinessBlocked =>
      _ar ? 'غير جاهز' : 'Blocked';
  static String get paymentControlBankAcceptancePending => _ar
      ? 'مطابقة كشف بنكي خارجي مطلوبة قبل القبول المالي النهائي.'
      : 'External bank statement matching is required for final financial acceptance.';
  static String get paymentControlProviderAcceptancePending => _ar
      ? 'قدرات التاجر تحتاج تحققًا مستقلًا.'
      : 'Merchant capabilities require independent verification.';
  static String paymentControlWebhookEvent(String value) => switch (value) {
    'payment_paid' => _ar ? 'تم الدفع' : 'Payment received',
    'payment_failed' => _ar ? 'فشل الدفع' : 'Payment failed',
    'payment_refunded' => _ar ? 'تم الاسترداد' : 'Payment refunded',
    _ => _ar ? 'إشعار آخر' : 'Other event',
  };
  static String get paymentControlProcessingSuccess =>
      _ar ? 'تمت المعالجة' : 'Processed';
  static String get paymentControlProcessingIgnored =>
      _ar ? 'تم التجاهل' : 'Ignored';
  static String get paymentControlProcessingRejected =>
      _ar ? 'مرفوض' : 'Rejected';
  static String get paymentControlProcessingFailed => _ar ? 'فشل' : 'Failed';
  static String get paymentControlProcessingPending =>
      _ar ? 'قيد المعالجة' : 'Processing';
  static String get paymentControlReconciliationVerified =>
      _ar ? 'تمت المطابقة' : 'Verified';
  static String get paymentControlReconciliationDiscrepancy =>
      _ar ? 'يوجد اختلاف' : 'Discrepancy';
  static String get paymentControlReconciliationUnknown =>
      _ar ? 'غير معروف' : 'Unknown';
  static String paymentControlWebhookFailureClass(
    String? value,
  ) => switch (value) {
    'provider_unavailable' =>
      _ar ? 'تعذر الاتصال بمزود الدفع' : 'Provider unavailable',
    'payment_mismatch' => _ar ? 'بيانات الدفع غير متطابقة' : 'Payment mismatch',
    'storage_unavailable' => _ar ? 'تعذر حفظ الحالة' : 'Storage unavailable',
    'processing_error' => _ar ? 'تعذرت معالجة الإشعار' : 'Processing error',
    _ => '',
  };
  static String get paymentControlSaved =>
      _ar ? 'تم حفظ الإعداد' : 'Setting saved';
  static String get paymentControlSaveFailed => _ar
      ? 'تعذر حفظ الإعداد. حدّث الحالة قبل المحاولة.'
      : 'Could not save. Refresh status before retrying.';
  static String get paymentControlLiveDisabled =>
      _ar ? 'تفعيل الدفع المباشر معطل' : 'Live payment activation is disabled';
  static String get paymentControlRuntimeUnavailable => _ar
      ? 'إعداد تشغيل مويسر غير متاح من هذه الخدمة'
      : 'Moyasar runtime configuration is unavailable from this service';
  static String get paymentControlMethodCard => _ar ? 'بطاقة' : 'Card';
  static String get paymentControlMethodMada => 'mada';
  static String get paymentControlMethodApplePay =>
      _ar ? 'Apple Pay' : 'Apple Pay';
  static String get paymentControlMethodSamsungPay =>
      _ar ? 'Samsung Pay' : 'Samsung Pay';
  static String get paymentControlMethodStcPay => 'STC Pay';
  static String paymentControlMethodName(String code) => switch (code) {
    'card' => paymentControlMethodCard,
    'mada' => paymentControlMethodMada,
    'apple_pay' => paymentControlMethodApplePay,
    'samsung_pay' => paymentControlMethodSamsungPay,
    'stc_pay' => paymentControlMethodStcPay,
    _ => code,
  };
  static String get moyasarRecoveryDescription => _ar
      ? 'المدفوعات غير المحسومة والطلبات المدفوعة غير المكتملة والفروقات والمبالغ المستردة المعلقة'
      : 'Unresolved payments, paid orders awaiting finalization, discrepancies, and pending refunds';
  static String get moyasarRecoveryLoadFailed => _ar
      ? 'تعذر تحميل حالات الدفع المعلقة'
      : 'Could not load payment recovery cases';
  static String get moyasarRecoveryEmpty =>
      _ar ? 'لا توجد حالات دفع معلقة' : 'No unresolved payments';
  static String get moyasarRecoveryOrder => _ar ? 'الطلب' : 'Order';
  static String get moyasarAllCases => _ar ? 'كل الحالات' : 'All cases';
  static String get moyasarSettlementReport => _ar ? 'التسويات' : 'Settlements';
  static String get moyasarSettlementEmpty =>
      _ar ? 'لا توجد تسويات مسجلة' : 'No settlements recorded';
  static String get moyasarSettlementExport =>
      _ar ? 'تصدير التسويات' : 'Export settlements';
  static String get moyasarSettlementId =>
      _ar ? 'رقم التسوية' : 'Settlement ID';
  static String get moyasarPaymentId => _ar ? 'رقم الدفع' : 'Payment ID';
  static String get moyasarLineType => _ar ? 'نوع القيد' : 'Line type';
  static String get moyasarGross => _ar ? 'الإجمالي' : 'Gross';
  static String get moyasarNet => _ar ? 'صافي التسوية' : 'Settlement net';
  static String get moyasarFee => _ar ? 'الرسوم' : 'Fee';
  static String get moyasarTax => _ar ? 'الضريبة' : 'Tax';
  static String get moyasarIssues => _ar ? 'الفروقات' : 'Issues';
  static String get moyasarRequestRecheck =>
      _ar ? 'طلب إعادة فحص' : 'Request recheck';
  static String get moyasarRecheckQueued =>
      _ar ? 'تم تسجيل طلب إعادة الفحص' : 'Recheck requested';
  static String get moyasarRecheckFailed =>
      _ar ? 'تعذر طلب إعادة الفحص' : 'Could not request recheck';
  static String get moyasarUnsettled =>
      _ar ? 'مدفوعات بلا تسوية' : 'Payments without settlement';
  static String get moyasarUnsettledEmpty => _ar
      ? 'لا توجد مدفوعات قديمة بلا تسوية'
      : 'No older payments without settlement';
  static String moyasarRecoveryKind(String kind) => switch (kind) {
    'paid_unfinalized' =>
      _ar ? 'مدفوع ولم يكتمل الطلب' : 'Paid, order not finalized',
    'refund_unconfirmed' =>
      _ar ? 'استرداد غير محسوم' : 'Refund outcome unknown',
    'refund_finalization_failed' =>
      _ar ? 'تم الاسترداد والإلغاء معلق' : 'Refunded, cancellation pending',
    'reconciliation_discrepancy' =>
      _ar ? 'فرق في المطابقة' : 'Reconciliation discrepancy',
    _ => _ar ? 'دفع غير محسوم' : 'Payment outcome unresolved',
  };
  static String get pickupScheduleTitle =>
      _ar ? 'جدولة الاستلام' : 'Pickup schedule';
  static String get pickupChooseBranch => _ar
      ? 'اختر الفرع لعرض أيام وأوقات الاستلام المتاحة.'
      : 'Choose a branch to view its pickup days and times.';
  static String get pickupScheduleIntro => _ar
      ? 'حدد أيام وأوقات الاستلام المتاحة للعملاء، مع مدة الموعد والسعة ووقت التجهيز.'
      : 'Set the days and pickup times customers can book, along with slot length, capacity, and preparation time.';
  static String pickupBranchHours(String opens, String closes) => _ar
      ? 'ساعات الفرع المسجلة: $opens – $closes'
      : 'Branch hours on record: $opens – $closes';
  static String get pickupBranchHoursNotSet => _ar
      ? 'لم تُسجل ساعات عمل للفرع بعد.'
      : 'No branch opening hours are recorded yet.';
  static String get pickupBranchHoursHelp => _ar
      ? 'ستظهر ساعات الفرع هنا كمرجع عند إضافة فترات الاستلام.'
      : 'Branch hours appear here as a reference when you add pickup windows.';
  static String get pickupTimeZoneHelp => _ar
      ? 'تُحسب المواعيد وتُعرض للعميل حسب توقيت هذا الفرع.'
      : 'Pickup times are calculated and shown to customers in this branch’s time zone.';
  static String get pickupWindowHelp => _ar
      ? 'اختر أيام الاستلام. يمكنك تطبيق الفترة نفسها على عدة أيام، وتُستخدم ساعات الفرع كبداية للأوقات.'
      : 'Choose pickup days. Apply the same window to several days, using the branch hours as starting times.';
  static String get pickupSameWindowDaysHelp => _ar
      ? 'حدد كل الأيام التي ينطبق عليها نفس وقت الاستلام والسعة.'
      : 'Select every day that shares these pickup times and capacity.';
  static String get pickupChooseAtLeastOneDay => _ar
      ? 'اختر يوم استلام واحدًا على الأقل.'
      : 'Select at least one pickup day.';
  static String get pickupWindowOverlap => _ar
      ? 'توجد فترة متداخلة في أحد الأيام المختارة. عدّل الأيام أو الأوقات ثم حاول مجددًا.'
      : 'A saved window overlaps on one of the selected days. Change the days or times and try again.';
  static String get pickupWindowEmptyTitle =>
      _ar ? 'لم تُضف فترات استلام بعد' : 'No pickup windows yet';
  static String get pickupWindowEmptyBody => _ar
      ? 'اختر يومًا أو عدة أيام وحدد وقت البداية والنهاية. ستظهر المواعيد للعملاء بعد الحفظ.'
      : 'Choose one or more days and set the opening and closing times. Customers can book once saved.';
  static String get pickupExceptionsHelp => _ar
      ? 'سجّل إغلاقًا في يوم محدد أو ساعات تختلف عن الجدول الأسبوعي.'
      : 'Record a one-day closure or hours that differ from the weekly schedule.';
  static String get pickupExceptionEmptyTitle =>
      _ar ? 'لا توجد إجازات أو استثناءات' : 'No closures or exceptions';
  static String get pickupExceptionEmptyBody => _ar
      ? 'استخدم هذا القسم لتغيير الاستلام في تاريخ محدد فقط.'
      : 'Use this section to change pickup availability for a specific date.';
  static String get reservationCancellationPolicy =>
      _ar ? 'مهلة إلغاء الحجوزات' : 'Reservation cancellation cutoff';
  static String get tableCancellationCutoffHours => _ar
      ? 'مهلة إلغاء الطاولة (بالساعات)'
      : 'Table cancellation cutoff (hours)';
  static String get eventCancellationCutoffHours => _ar
      ? 'مهلة إلغاء المناسبة (بالساعات)'
      : 'Event cancellation cutoff (hours)';
  static String get reservationPolicyHoursHint => _ar
      ? 'من 0 إلى 168 ساعة. صفر يسمح بالإلغاء حتى بداية الموعد.'
      : 'Enter 0–168. Zero allows cancellation until the reservation starts.';
  static String get reservationPolicyLoadFailed => _ar
      ? 'تعذر تحميل إعدادات مهلة الإلغاء'
      : 'Could not load cancellation settings';
  static String get reservationPolicySaveFailed =>
      _ar ? 'تعذر حفظ مهلة الإلغاء' : 'Could not save cancellation settings';
  static String get reservationPolicyInvalid => _ar
      ? 'أدخل عدد ساعات صحيحًا بين 0 و168'
      : 'Enter a valid number from 0 to 168 hours';
  static String get reservationPolicyPermissionDenied => _ar
      ? 'ليس لديك صلاحية لتعديل هذا الإعداد'
      : 'You cannot change this setting';
  static String get pickupAddWindow => _ar ? 'إضافة فترة' : 'Add window';
  static String get pickupWindows =>
      _ar ? 'فترات الاستلام الأسبوعية' : 'Weekly pickup windows';
  static String get pickupExceptions =>
      _ar ? 'الإجازات والاستثناءات' : 'Closures and exceptions';
  static String get pickupNoSchedule =>
      _ar ? 'لا توجد فترات معرفة' : 'No windows configured';
  static String get pickupEditWindow => _ar ? 'تعديل فترة' : 'Edit window';
  static String get pickupWeekdayField => _ar ? 'يوم الاستلام' : 'Pickup day';
  static String get pickupOpensAt => _ar ? 'وقت البداية' : 'Starts at';
  static String get pickupClosesAt => _ar ? 'وقت النهاية' : 'Ends at';
  static String get pickupSlotDuration =>
      _ar ? 'مدة الموعد (دقيقة)' : 'Slot length (minutes)';
  static String get pickupCapacityPerSlot =>
      _ar ? 'السعة لكل موعد' : 'Capacity per slot';
  static String get pickupPreparationTime =>
      _ar ? 'وقت التجهيز (دقيقة)' : 'Preparation time (minutes)';
  static String get pickupWindowActiveHelp => _ar
      ? 'الفترة المفعلة فقط تظهر للعملاء.'
      : 'Only active windows are shown to customers.';
  static String pickupWindowSummary(int slot, int capacity, int prep) => _ar
      ? 'الموعد $slot دقيقة • حتى $capacity طلبات • تجهيز $prep دقيقة'
      : '$slot min per slot • up to $capacity orders • $prep min prep';
  static String pickupExceptionSummary(int slot, int capacity) => _ar
      ? '$slot دقيقة لكل موعد • حتى $capacity طلبات'
      : '$slot min per slot • up to $capacity orders';
  static String get pickupExceptionDate =>
      _ar ? 'تاريخ الاستثناء' : 'Exception date';
  static String get pickupCloseForDate =>
      _ar ? 'إغلاق الاستلام في هذا اليوم' : 'Close pickup for this date';
  static String get pickupInvalidWindow => _ar
      ? 'راجع اليوم والأوقات والسعة، ثم حاول الحفظ مرة أخرى.'
      : 'Check the day, times, and capacity, then try saving again.';
  static String get pickupSave => _ar ? 'حفظ' : 'Save';
  static String get pickupSaveFailed =>
      _ar ? 'تعذر حفظ إعدادات الاستلام' : 'Could not save pickup settings';
  static String get pickupTimeZone => _ar
      ? 'المنطقة الزمنية (مثال: Asia/Riyadh)'
      : 'Time zone (for example: Asia/Riyadh)';
  static String get scheduledPickup =>
      _ar ? 'موعد الاستلام' : 'Scheduled pickup';
  static String get orderScheduledPickup =>
      _ar ? 'استلام مجدول' : 'Scheduled pickup';
  static String get orderTypeScheduled => _ar ? 'مجدول' : 'Scheduled';
  static String get orderTypeSubscription => _ar ? 'اشتراك' : 'Subscription';
  static String get orderTypeRegular => _ar ? 'عادي' : 'Regular';
  static String get pickupDelete => _ar ? 'حذف' : 'Delete';
  static String get pickupClosed => _ar ? 'مغلق' : 'Closed';
  static String get pickupOpenOverride =>
      _ar ? 'ساعات استثنائية' : 'Special hours';
  static String get pickupAddException =>
      _ar ? 'إضافة إجازة أو استثناء' : 'Add closure or exception';
  static String pickupWeekday(int day) => _ar
      ? [
          'الأحد',
          'الاثنين',
          'الثلاثاء',
          'الأربعاء',
          'الخميس',
          'الجمعة',
          'السبت',
        ][day]
      : [
          'Sunday',
          'Monday',
          'Tuesday',
          'Wednesday',
          'Thursday',
          'Friday',
          'Saturday',
        ][day];
  static String get accountDeletionRequests =>
      _ar ? 'طلبات حذف الحسابات' : 'Account deletion requests';
  static String get noAccountDeletionRequests =>
      _ar ? 'لا توجد طلبات معلقة' : 'No pending requests';
  static String get processDeletion =>
      _ar ? 'معالجة الحذف' : 'Process deletion';
  static String get rejectDeletion => _ar ? 'رفض الطلب' : 'Reject request';
  static String get deletionProcessing => _ar
      ? 'جارٍ تعطيل الحساب وإخفاء بياناته الشخصية'
      : 'Revoking account access and anonymizing profile';
  static String get deletionCompleted => _ar
      ? 'اكتملت المعالجة مع الاحتفاظ بسجل الطلبات'
      : 'Completed; order records retained';
  static String get deletionFailed => _ar
      ? 'فشلت المعالجة؛ الطلب سيظل متاحًا لإعادة المحاولة'
      : 'Processing failed; request remains retryable';
  static String get issueTitle => _ar ? 'مشكلة في الطلب' : 'Order issue';
  static String get issueNew => _ar ? 'عندي مشكلة في الطلب' : 'Report an issue';
  static String get issueMissing => _ar ? 'صنف ناقص' : 'Missing item';
  static String get issueIncorrect => _ar ? 'صنف غير صحيح' : 'Incorrect item';
  static String get issueDelay => _ar ? 'الطلب متأخر' : 'Delayed order';
  static String get issueOther => _ar ? 'مشكلة أخرى' : 'Other issue';
  static String get issueNotes => _ar ? 'تفاصيل المشكلة' : 'Issue details';
  static String get issueEntire => _ar ? 'الطلب بالكامل' : 'Entire order';
  static String get issuePhoto => _ar ? 'إرفاق صورة' : 'Attach photo';
  static String get issuePhotoReady =>
      _ar ? 'تم إرفاق الصورة' : 'Photo attached';
  static String get issuePhotoLarge =>
      _ar ? 'اختر صورة أصغر' : 'Choose a smaller photo';
  static String get issuePending =>
      _ar ? 'بانتظار رد الفرع' : 'Awaiting branch reply';
  static String get issueReply => _ar ? 'رد الفرع' : 'Branch reply';
  static String get issueRetry => _ar
      ? 'تعذر تنفيذ العملية. حاول مرة أخرى.'
      : 'Could not complete this action. Try again.';
  static String get issueSend => _ar ? 'إرسال' : 'Send';

  static String get studioTitle =>
      _ar ? 'استوديو تطبيق العميل' : 'Customer App Studio';
  static String get studioUnsaved => _ar ? 'غير محفوظة' : 'Unsaved';
  static String get studioSaved => _ar ? 'محفوظة' : 'Saved';
  static String get studioPreview => _ar ? 'معاينة' : 'Preview';
  static String get studioEdit => _ar ? 'تحرير' : 'Edit';
  static String get studioArchives => _ar ? 'الأرشيف' : 'Archives';
  static String get studioSchedule => _ar ? 'جدولة النشر' : 'Schedule';
  static String get studioIdentity => _ar ? 'هوية التطبيق' : 'App identity';
  static String get studioUnavailable =>
      _ar ? 'غير متاح في النسخة الحالية' : 'Unavailable in this version';

  static bool get _ar => AppLocale.instance.isArabic;

  static String get appName => _ar ? 'غيم وسحب' : 'Ghem & Sohob';
  static String get admin => _ar ? 'الإدارة' : 'Admin';

  // ---------- Sidebar ----------
  static String get signOut => _ar ? 'تسجيل الخروج' : 'Sign out';
  static String get owner => _ar ? 'المالك' : 'Owner';
  static String get staff => _ar ? 'موظف' : 'Staff';

  // ---------- Destinations ----------
  static String get dashboard => _ar ? 'لوحة التحكم' : 'Dashboard';
  static String get orders => _ar ? 'الطلبات' : 'Orders';
  static String get subscriptionPickupRequests =>
      _ar ? 'طلبات الاشتراكات' : 'Subscription pickups';
  static String get subscriptionPickupCovered => _ar
      ? 'تجهيز من رصيد اشتراك قائم — لا يوجد تحصيل جديد'
      : 'Fulfilment from existing subscription credits — no new collection';
  static String get subscriptionPickupEmpty => _ar
      ? 'لا توجد طلبات اشتراكات في هذه القائمة'
      : 'No subscription pickups in this view';
  static String get subscriptionPickupError => _ar
      ? 'تعذّر تحديث طلبات الاشتراكات. أعد المحاولة.'
      : 'Could not update subscription pickups. Please retry.';
  static String get subscriptionPickupStart =>
      _ar ? 'بدء التحضير' : 'Start preparing';
  static String get subscriptionPickupReady =>
      _ar ? 'جاهز للاستلام' : 'Ready for pickup';
  static String get subscriptionPickupCollect =>
      _ar ? 'تأكيد التسليم' : 'Confirm collection';
  static String get subscriptionPickupCode => _ar
      ? 'أدخل كود الطلب أو رقم QR الاشتراك الظاهر لدى العميل'
      : 'Enter the request code or the customer’s subscription QR number';
  static String get subscriptionPickupWrongCode => _ar
      ? 'كود الاستلام غير صحيح. لم يتم الخصم.'
      : 'The pickup code is incorrect. No credits were used.';
  static String get subscriptionPickupConfirm => _ar ? 'تأكيد' : 'Confirm';
  static String get subscriptionPickupLoading =>
      _ar ? 'جارٍ التحميل…' : 'Loading…';
  static String get subscriptionPickupCancelConfirm => _ar
      ? 'إلغاء طلب التجهيز وإعادة الرصيد المحجوز للعميل؟'
      : 'Cancel this preparation request and release the customer’s reserved credits?';
  static String subscriptionPickupStatus(String status) => switch (status) {
    'pending' => _ar ? 'جديد' : 'New',
    'preparing' => _ar ? 'جارٍ التحضير' : 'Preparing',
    'ready' => _ar ? 'جاهز للاستلام' : 'Ready for pickup',
    'completed' => _ar ? 'تم التسليم والخصم' : 'Collected and credits used',
    'cancelled' => _ar ? 'ملغى — أعيد الرصيد' : 'Cancelled — credits released',
    _ => status,
  };
  static String get ordersDescription => _ar
      ? 'تابع جميع طلبات متجرك من مكان واحد.'
      : 'Review orders, update their status, and track paid revenue.';
  static String get orderDetails => _ar ? 'تفاصيل الطلب' : 'Order details';
  static String get back => _ar ? 'رجوع' : 'Back';
  static String get allOrders => _ar ? 'إجمالي الطلبات' : 'Total orders';
  static String get orderRevenue => _ar ? 'إجمالي المبيعات' : 'Total sales';
  static String get orderShipped => _ar ? 'تم الشحن' : 'Shipped';
  static String get orderWaitingPreparation =>
      _ar ? 'بانتظار التجهيز' : 'Awaiting preparation';
  static String get orderNewOrders => _ar ? 'طلبات جديدة' : 'new orders';
  static String get orderTrendNew => _ar ? 'جديد' : 'New';
  static String get ordersAll => _ar ? 'الكل' : 'All';
  static String get ordersPreparing => _ar ? 'قيد التجهيز' : 'Processing';
  static String get ordersFilter => _ar ? 'تصفية' : 'Filter';
  static String get ordersStatus => _ar ? 'الحالة' : 'Status';
  static String get ordersBranch => _ar ? 'الفرع' : 'Branch';
  static String get ordersRetry => _ar ? 'إعادة المحاولة' : 'Retry';
  static String get ordersAdd => _ar ? 'إضافة' : 'Add';
  static String get ordersBranchLocationUnavailable =>
      _ar ? 'موقع الفرع غير متاح' : 'Branch location is unavailable';
  static String get ordersSearch => _ar ? 'بحث' : 'Search';
  static String get ordersCancel => _ar ? 'إلغاء' : 'Cancel';
  static String get ordersExportExcel => _ar ? 'تصدير' : 'Export';
  static String get ordersExporting => _ar ? 'جارٍ التصدير' : 'Exporting';
  static String get ordersExportSuccess =>
      _ar ? 'تم تصدير الطلبات بنجاح' : 'Orders exported successfully';
  static String get ordersUnknownCustomer =>
      _ar ? 'عميل غير معروف' : 'Unknown customer';
  static String get ordersCustomerHistory =>
      _ar ? 'طلبات العميل السابقة' : 'Customer order history';
  static String get ordersNoPreviousOrders =>
      _ar ? 'لا توجد طلبات سابقة' : 'No previous orders';
  static String get ordersItems => _ar ? 'المنتج' : 'Product';
  static String get ordersAddProduct => _ar ? 'إضافة منتج' : 'Add product';
  static String get ordersNoProductsFound =>
      _ar ? 'لا توجد منتجات مطابقة' : 'No matching products';
  static String get ordersToday => _ar ? 'اليوم' : 'Today';
  static String get ordersYesterday => _ar ? 'أمس' : 'Yesterday';
  static String ordersRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count طلبًا'
      : 'Showing $from–$to of $count orders';
  static String get unknownOrderStatus =>
      _ar ? 'حالة غير معروفة' : 'Unknown status';
  static String get unknownPaymentStatus =>
      _ar ? 'حالة دفع غير معروفة' : 'Unknown payment status';
  static String get unknownFulfillment =>
      _ar ? 'نوع طلب غير معروف' : 'Unknown order type';
  static String get ordersLoadFailed => _ar
      ? 'تعذر تحميل الطلبات. حاول مرة أخرى.'
      : 'Orders could not be loaded. Please try again.';

  /// فشل قراءة الكتالوج داخل شاشة الطلب، وهي غير قائمة الطلبات نفسها.
  static String get ordersCatalogLoadFailed => _ar
      ? 'تعذر تحميل المنتجات. حاول مرة أخرى.'
      : 'Products could not be loaded. Please try again.';
  static String get orderActionFailed => _ar
      ? 'تعذر تحديث الطلب. حاول مرة أخرى.'
      : 'The order could not be updated. Please try again.';
  static String get orderStatusClosed => _ar
      ? 'لا توجد حالة تالية مسموحة لهذا الطلب.'
      : 'No further status is allowed for this order.';
  // refusals that orders.* RPCs name exactly; adminErrorMessage keys off the
  // database phrase, so each phrase keeps one sentence here (190, 191, 200).
  static String get orderRefusalStock => _ar
      ? 'المخزون الحالي لا يكفي هذه الكمية.'
      : 'The current stock is not enough for this quantity.';
  static String get orderRefusalBranch => _ar
      ? 'لا تدير فرع هذا الطلب، فلا تنفع هذه الكتابة.'
      : 'You do not manage this branch, so this change is refused.';
  static String get orderRefusalRefunded => _ar
      ? 'أُعيد مبلغ هذا الطلب، فلم يعد قابلاً للتعديل.'
      : 'This order was refunded and can no longer be edited.';
  static String get orderRefusalNotEditable => _ar
      ? 'لم يعد هذا الطلب قابلاً للتعديل في حالته الحالية.'
      : 'This order can no longer be edited in its current status.';
  static String get orderRefusalItemGone => _ar
      ? 'لم يُوجد هذا السطر في الطلب. حدّث الصفحة.'
      : 'That line is not in the order any more. Refresh the page.';
  static String get orderRefusalProductUnavailable => _ar
      ? 'هذا المنتج غير متوفر في فرع الطلب.'
      : 'This product is not available in the order branch.';
  static String get orderRefusalTransition => _ar
      ? 'الحالة الحالية للطلب لا تسمح بهذا التغيير.'
      : 'The current status of this order does not allow that change.';
  static String get orderRefusalCancelClosed => _ar
      ? 'لم يعد بالإمكان إلغاء الطلب في حالته الحالية.'
      : 'This order can no longer be cancelled in its current status.';
  static String get orderRefusalPaidCancel => _ar
      ? 'لا يمكن إلغاء طلب مدفوع قبل رد المبلغ للعميل. نفّذ الاسترداد أولًا، ثم ألغِ الطلب.'
      : 'A paid order cannot be cancelled before its payment is refunded. Refund it first, then cancel the order.';
  static String get orderRefundAndCancel =>
      _ar ? 'رد المبلغ وإلغاء الطلب' : 'Refund and cancel order';
  static String get orderCounterRefund =>
      _ar ? 'رد المبلغ من الكاشير وإلغاء الطلب' : 'Counter refund and cancel';
  static String get orderMoyasarRefund =>
      _ar ? 'استرداد عبر Moyasar وإلغاء الطلب' : 'Moyasar refund and cancel';
  static String get orderCounterRefundConfirm => _ar
      ? 'تأكد من تسليم المبلغ للعميل عند الكاشير. سيُسجل الرد في النظام ثم يُلغى الطلب.'
      : 'Confirm that you returned the money to the customer at the counter. The refund will be recorded and the order cancelled.';
  static String get orderMoyasarRefundConfirm => _ar
      ? 'سيُسترد المبلغ إلكترونيًا عبر Moyasar. بعد تأكيد بوابة الدفع سيُلغى الطلب.'
      : 'The payment will be refunded electronically through Moyasar. The order will be cancelled after provider confirmation.';
  static String get orderRefundAndCancelConfirm => _ar
      ? 'للدفع الإلكتروني سيُعاد المبلغ عبر بوابة الدفع. وللدفع عند الكاشير، أكّد بعد تسليم المبلغ للعميل. بعد تسجيل الاسترداد سيُلغى الطلب ويُعاد المخزون. هل تريد المتابعة؟'
      : 'Online payments are refunded through the payment provider. For counter payments, confirm only after handing the money back to the customer. The refund will be recorded and the order cancelled. Continue?';
  static String get orderRefundConfirmAction =>
      _ar ? 'تأكيد الاسترداد' : 'Confirm refund';
  static String get orderRefundFailed => _ar
      ? 'تعذر تأكيد الاسترداد أو إلغاء الطلب. راجع سجل الاسترداد قبل إعادة المحاولة.'
      : 'The refund or cancellation could not be confirmed. Check the refund record before retrying.';
  static String get orderRefundServiceNotUpdated => _ar
      ? 'خدمة الاسترداد لم يصلها التحديث بعد. أعد نشر دالة الاسترداد ثم حاول مجددًا.'
      : 'The refund service is still on the old version. Deploy the refund function update before retrying.';
  static String get orderRefundSetupFailed => _ar
      ? 'تعذر قراءة معاملة الدفع. تأكد من طريقة الدفع وحالة الطلب.'
      : 'Could not read the payment transaction. Check the payment method and order status.';
  static String get orderRefundNotEligible => _ar
      ? 'حالة الطلب أو سجل الدفع الحالي لا يسمح بالاسترداد. حدّث الطلب وراجع حالته.'
      : 'The current order or payment state does not allow a refund. Refresh the order and check its status.';
  static String get orderCounterRefundFailed => _ar
      ? 'تعذر تسجيل رد المبلغ عند الكاشير، ولم يكتمل إلغاء الطلب. راجع سجل الاسترداد.'
      : 'Could not record the counter refund, so the order was not cancelled. Check the refund record.';
  static String get orderRefundReservationFailed => _ar
      ? 'تعذر بدء الاسترداد أو يوجد استرداد قيد المراجعة. راجع سجل الاسترداد قبل المحاولة مجددًا.'
      : 'Could not start the refund, or another refund is pending. Check the refund record before retrying.';
  static String get orderProviderRefundRecordFailed => _ar
      ? 'تعذر تسجيل نتيجة بوابة الدفع. قد يكون المبلغ استُرد؛ راجع سجل الاسترداد قبل أي محاولة أخرى.'
      : 'Could not record the payment provider result. The money may have been refunded; check the refund record before retrying.';
  static String get orderRefundRecordedCancelFailed => _ar
      ? 'تم تسجيل الاسترداد لكن تعذر إلغاء الطلب. راجع حالة الطلب وسجل الاسترداد ثم أعد الإلغاء فقط.'
      : 'The refund was recorded but the order could not be cancelled. Check both records, then retry cancellation only.';
  static String get orderRefundPending => _ar
      ? 'نتيجة الاسترداد غير مؤكدة بعد. لا تعاود المحاولة قبل مراجعة سجل الاسترداد.'
      : 'The refund result is still unconfirmed. Check the refund record before retrying.';
  static String get orderRefundMethodMismatch => _ar
      ? 'طريقة الاسترداد لا تطابق معاملة الدفع المسجلة لهذا الطلب. حدّث بيانات الدفع وحاول من الزر المناسب.'
      : 'The selected refund path does not match this order’s recorded payment. Refresh the order and use its matching refund action.';
  static String get orderRefusalAlready => _ar
      ? 'الطلب في هذه الحالة بالفعل.'
      : 'The order is already in that status.';
  static String get orderExportFailed => _ar
      ? 'تعذر تصدير الطلبات. حاول مرة أخرى.'
      : 'Orders could not be exported. Please try again.';
  static String get orderItemsLabel => _ar ? 'العناصر' : 'Items';
  static String get customerIdLabel => _ar ? 'رقم العميل' : 'Customer ID';
  static String get customerPhoneLabel => _ar ? 'الهاتف' : 'Phone';
  static String get customerEmailLabel => _ar ? 'البريد الإلكتروني' : 'Email';
  static String get customerAddressLabel => _ar ? 'العنوان' : 'Address';
  static String get customerContactUnavailable =>
      _ar ? 'لا تتوفر بيانات الاتصال.' : 'No contact details are available.';
  static String get customerHistoryLoadFailed => _ar
      ? 'تعذر تحميل سجل طلبات العميل.'
      : 'Customer order history could not be loaded.';
  static String get olderOrder => _ar ? 'طلب أقدم' : 'Older order';
  static String get newerOrder => _ar ? 'طلب أحدث' : 'Newer order';
  static String get orderNotFound =>
      _ar ? 'لم يعد هذا الطلب متاحًا.' : 'This order is no longer available.';
  static String get previousPage => _ar ? 'الصفحة السابقة' : 'Previous page';
  static String get nextPage => _ar ? 'الصفحة التالية' : 'Next page';
  static String get viewOrder =>
      _ar ? 'عرض تفاصيل الطلب' : 'View order details';
  static String get products => _ar ? 'المنتجات' : 'Products';
  static String get categories => _ar ? 'التصنيفات' : 'Categories';
  static String get inventory => _ar ? 'المخزون' : 'Inventory';
  static String get customers => _ar ? 'العملاء' : 'Customers';
  static String get staffLabel => _ar ? 'الموظفون' : 'Staff';
  static String get role => _ar ? 'الدور' : 'Role';
  static String get settings => _ar ? 'الإعدادات' : 'Settings';

  // ---------- App bar ----------
  static String get search => _ar ? 'بحث' : 'Search';
  static String get language => _ar ? 'اللغة' : 'Language';
  static String get theme => _ar ? 'المظهر' : 'Theme';
  static String get menu => _ar ? 'القائمة' : 'Menu';
  static String get expandNavigation =>
      _ar ? 'توسيع التنقل' : 'Expand navigation';
  static String get collapseNavigation =>
      _ar ? 'طيّ التنقل' : 'Collapse navigation';
  static String get clearSearch => _ar ? 'مسح البحث' : 'Clear search';

  // ---------- Per-page search hints ----------
  static String get searchDashboardHint =>
      _ar ? 'ابحث في الطلبات والعملاء...' : 'Search orders and customers...';
  static String get searchOrdersHint => _ar
      ? 'ابحث برقم الطلب أو العميل...'
      : 'Search by order number or customer...';
  static String get searchProductsHint =>
      _ar ? 'ابحث عن منتج...' : 'Search products...';
  static String get searchCategoriesHint =>
      _ar ? 'ابحث عن تصنيف...' : 'Search categories...';
  static String get searchInventoryHint =>
      _ar ? 'ابحث في المخزون...' : 'Search inventory...';
  static String get searchCustomersHint =>
      _ar ? 'ابحث عن عميل...' : 'Search customers...';
  static String get searchStaffHint =>
      _ar ? 'ابحث عن موظف...' : 'Search staff...';
  static String get searchSettingsHint =>
      _ar ? 'ابحث في الإعدادات...' : 'Search settings...';
  static String get searchDefaultHint => _ar ? 'ابحث...' : 'Search...';

  // ---------- Dashboard ----------
  static String get welcomeBack => _ar ? 'مرحبًا بعودتك' : 'Welcome back';
  static String welcomeBackName(String name) =>
      _ar ? 'مرحبًا بعودتك، $name.' : 'Welcome back, $name.';
  static String get todayOrders => _ar ? 'طلبات اليوم' : "Today's orders";
  static String get todayRevenue => _ar ? 'إيرادات اليوم' : "Today's revenue";
  static String get activeOrders => _ar ? 'الطلبات النشطة' : 'Active orders';
  static String get activeProducts =>
      _ar ? 'المنتجات النشطة' : 'Active products';
  static String get customersLabel => _ar ? 'العملاء' : 'Customers';
  static String get activeBranches => _ar ? 'الفروع النشطة' : 'Active branches';
  static String get recentOrders => _ar ? 'أحدث الطلبات' : 'Recent orders';
  static String get noOrdersYet =>
      _ar ? 'لا توجد طلبات بعد.' : 'No orders yet.';
  static String get refresh => _ar ? 'تحديث' : 'Refresh';
  static String get dashboardAverageOrderValue =>
      _ar ? 'متوسط قيمة الطلب' : 'Average order value';
  static String dashboardYesterday(String value) =>
      _ar ? 'أمس: $value' : 'yesterday: $value';

  /// أساس النسبة الشهري مطبوعًا تحتها: شارة تقول «+١٨٪» بلا رقم تُقارَن به
  /// تترك الأدمن يخمّن من أي نقطة قُيست.
  static String dashboardLastMonth(String value) =>
      _ar ? 'الشهر الماضي: $value' : 'last month: $value';

  /// أساسٌ غير شهرين: عدّاد العملاء كله يُقارَن بما كان قبل الشهر الحالي، لا
  /// بما كان فيه — واللفظ يقول ذلك بدل أن يوهم بمقارنة شهر بشهر.
  static String dashboardBeforeThisMonth(String value) =>
      _ar ? 'قبل هذا الشهر: $value' : 'before this month: $value';
  static String get dashboardNewOrders =>
      _ar ? 'الطلبات الجديدة' : 'New orders';
  static String get dashboardTotalSales =>
      _ar ? 'إجمالي المبيعات' : 'Total sales';

  /// البلاطة التي لا أساس لها تُشرح بمن تُعَدّ منه، لا بنسبة لا وجود لها.
  static String get dashboardAllCustomersCaption =>
      _ar ? 'كل من سجّل في المتجر' : 'Everyone registered in the store';
  static String get dashboardOpenWorkCaption =>
      _ar ? 'لم تكتمل ولم تُلغَ' : 'Neither completed nor cancelled';
  static String get dashboardNothingMatches => _ar
      ? 'لا شيء في اللوحة يطابق البحث.'
      : 'Nothing on the dashboard matches the search.';
  static String get dashboardGreeting => _ar ? 'أهلًا بك' : 'Welcome back';
  static String get dashboardWeeklyGrowth =>
      _ar ? 'عن الأسبوع الماضي' : 'vs last week';
  static String get dashboardTargetTitle =>
      _ar ? 'هدف الشهر' : 'Monthly target';
  static String get dashboardTargetEmpty =>
      _ar ? 'لم يُحدَّد هدف لهذا الشهر بعد.' : 'No target for this month yet.';
  static String get dashboardTargetEmptyHint => _ar
      ? 'حدّد هدفًا ليظهر تقدّمك أمامك كل يوم.'
      : 'Set one to follow your progress every day.';
  static String get dashboardTargetSet => _ar ? 'تحديد الهدف' : 'Set target';
  static String get dashboardTargetEdit => _ar ? 'تعديل الهدف' : 'Edit target';
  static String get dashboardTargetReached =>
      _ar ? 'تم بلوغ الهدف هذا الشهر.' : 'Target reached this month.';
  static String get dashboardTargetField =>
      _ar ? 'المبلغ المستهدف' : 'Target amount';
  static String get dashboardTargetHint => '0';
  static String get dashboardTargetInvalid =>
      _ar ? 'أدخل مبلغًا أكبر من صفر.' : 'Enter an amount greater than zero.';

  /// الحد الذي ترفض به `admin_set_revenue_target` الرقم (`22003`)؛ يُقال هنا
  /// بصيغة مفهومة بدل استثناء القاعدة الخام.
  static String get dashboardTargetTooLarge => _ar
      ? 'الهدف يجب ألا يتجاوز ١٠٠٬٠٠٠٬٠٠٠.'
      : 'The target must not exceed 100,000,000.';
  static String get dashboardTargetSaved =>
      _ar ? 'حُفظ هدف الشهر.' : 'Monthly target saved.';
  static String get dashboardRangeWeek => _ar ? '7 أيام' : '7 days';
  static String get dashboardRangeMonth => _ar ? '30 يومًا' : '30 days';
  static String get dashboardSalesEmpty =>
      _ar ? 'لا مبيعات في هذه الفترة.' : 'No sales in this period.';
  static String get dashboardChannelsEmpty =>
      _ar ? 'لا طلبات في آخر 30 يومًا.' : 'No orders in the last 30 days.';
  static String get dashboardVsLastMonth =>
      _ar ? 'عن الشهر الماضي' : 'vs last month';
  static String get dashboardAnonymousCustomer =>
      _ar ? 'عميل غير مسجَّل' : 'Unregistered customer';
  static String get noDashboardMetrics => _ar
      ? 'دورك لا يتضمن مقاييس لوحة التحكم.'
      : 'Your role does not include dashboard metrics.';
  static String get couldNotLoadDashboard =>
      _ar ? 'تعذر تحميل لوحة التحكم' : 'Could not load dashboard';
  static String get tryAgain => _ar ? 'حاول مرة أخرى' : 'Try again';

  // ---------- Dashboard board ----------
  /// الترحيب بوقت يومه: «صباح» و«مساء» كلمتان مختلفتان في اللغتين، فالاختيار
  /// مكانه العرض حسب الساعة لا نصّ واحد يُطبع مساءً فيقول صباحًا.
  static String dashboardMorningGreeting(String name) =>
      _ar ? 'صباح الخير، $name' : 'Good morning, $name';
  static String dashboardEveningGreeting(String name) =>
      _ar ? 'مساء الخير، $name' : 'Good evening, $name';
  static String dashboardGreetingCaption(String date) => _ar
      ? 'إليك ملخص أداء متجرك اليوم، $date.'
      : "Here is your store's performance today, $date.";
  static String get dashboardGrowthHeadline =>
      _ar ? 'متجرك ينمو بشكل جميل!' : 'Your store is growing nicely!';

  /// الجملة تُبنى من قطعتين حول النسبة، لا من نصّ واحد: الرقم وحده يُلَوَّن،
  /// فلو كانت الجملة سلسلة واحدة لكان لون النسبة كسرًا للنصّ أو حشوًا فيه.
  static String get dashboardGrowthUp =>
      _ar ? 'مبيعاتك ارتفعت' : 'Sales are up';
  static String get dashboardGrowthKeepGoing => _ar
      ? 'استمر، أنت على الطريق الصحيح.'
      : 'Keep going — you are on the right track.';
  static String get dashboardTargetCardTitle =>
      _ar ? 'هدف هذا الشهر' : 'This month\u2019s target';
  static String get dashboardTargetCardSubtitle =>
      _ar ? 'خطوة بخطوة نحو هدفك' : 'One step at a time toward your goal';
  static String get dashboardOfTarget => _ar ? 'من الهدف' : 'of target';
  static String get dashboardCurrentSales =>
      _ar ? 'المبيعات الحالية' : 'Current sales';
  static String get dashboardRemainingToTarget =>
      _ar ? 'يتبقّى لبلوغ الهدف' : 'Left to reach the target';
  static String get dashboardSalesOverviewTitle =>
      _ar ? 'نظرة على المبيعات' : 'Sales overview';
  static String get dashboardSalesOverviewSubtitle => _ar
      ? 'تابع أداء متجرك خلال الفترة المحددة'
      : 'Follow your store across the selected period';
  static String get dashboardVsPreviousPeriod =>
      _ar ? 'مقارنة بالفترة السابقة' : 'vs the previous period';
  static String get dashboardSalesLegend => _ar ? 'المبيعات' : 'Sales';
  static String get dashboardSetupTitle =>
      _ar ? 'خطوات البداية' : 'Getting started';
  static String get dashboardSetupSubtitle =>
      _ar ? 'جهّز متجرك بخطوات بسيطة' : 'Prepare your store in simple steps';
  static String get dashboardSetupDone => _ar ? 'اكتمل' : 'Done';
  static String get dashboardSetupFirstProduct =>
      _ar ? 'أضف أول منتج' : 'Add your first product';
  static String get dashboardSetupBranchImage =>
      _ar ? 'أضف صورة للفرع' : 'Add a branch photo';
  static String get dashboardSetupRevenueTarget =>
      _ar ? 'حدّد هدف الشهر' : 'Set the monthly target';
  static String get dashboardSetupFirstOrder =>
      _ar ? 'استقبل أول طلب' : 'Receive your first order';
  static String get dashboardRecentOrdersSubtitle =>
      _ar ? 'تابع حالة الطلبات الأخيرة' : 'Follow the latest order states';
  static String get dashboardViewAllOrders =>
      _ar ? 'عرض كل الطلبات' : 'View all orders';
  static String get dashboardViewAllProducts =>
      _ar ? 'كل المنتجات' : 'All products';
  static String get dashboardChannelsTitle =>
      _ar ? 'قنوات البيع' : 'Sales channels';
  static String get dashboardChannelsSubtitle =>
      _ar ? 'مبيعاتك حسب القناة' : 'Your sales by channel';
  static String get dashboardBestSellersTitle =>
      _ar ? 'المنتجات الأكثر مبيعًا' : 'Best selling products';
  static String get dashboardBestSellersSubtitle =>
      _ar ? 'أفضل المنتجات أداءً هذا الأسبوع' : 'Top performers this week';
  static String dashboardPiecesSold(int count) =>
      _ar ? '$count قطعة مباعة' : '$count sold';

  // ---------- Coming soon ----------
  static String get comingSoon => _ar ? 'قريبًا' : 'Coming soon';

  // ---------- Auth / login ----------
  static String get staffSignIn =>
      _ar ? 'تسجيل دخول الموظفين' : 'Staff sign in';
  static String get staffSignInSubtitle => _ar
      ? 'استخدم حساب الموظف الخاص بك للوصول إلى لوحة التحكم.'
      : 'Use your staff account to access the dashboard.';
  static String get email => _ar ? 'البريد الإلكتروني' : 'Email';
  static String get password => _ar ? 'كلمة المرور' : 'Password';
  static String get emailHint => 'name@company.com';
  static String get passwordHint => '••••••••';
  static String get showPassword => _ar ? 'إظهار كلمة المرور' : 'Show password';
  static String get hidePassword => _ar ? 'إخفاء كلمة المرور' : 'Hide password';
  static String get signIn => _ar ? 'تسجيل الدخول' : 'Sign in';
  static String get emailRequired =>
      _ar ? 'البريد الإلكتروني مطلوب.' : 'Email is required.';
  static String get validEmail =>
      _ar ? 'أدخل بريدًا إلكترونيًا صحيحًا.' : 'Enter a valid email.';
  static String get passwordRequired =>
      _ar ? 'كلمة المرور مطلوبة.' : 'Password is required.';
  static String get signInFailed => _ar
      ? 'فشل تسجيل الدخول. حاول مرة أخرى.'
      : 'Sign in failed. Please try again.';
  static String get invalidCredentials =>
      _ar ? 'بيانات الدخول غير صحيحة.' : 'Invalid email or password.';
  static String get notActiveStaff => _ar
      ? 'هذا الحساب ليس موظفًا نشطًا.'
      : 'This account is not an active staff member.';
  static String get supabaseNotConfigured => _ar
      ? 'إعدادات Supabase غير مكتملة. تحقق من إعدادات التطبيق.'
      : 'Supabase is not configured. Check the admin app configuration.';
  static String get unableToSignIn => _ar
      ? 'تعذر تسجيل الدخول. حاول مرة أخرى.'
      : 'Unable to sign in. Please try again.';
  static String get manageBrandSubtitle => _ar
      ? 'أدر الطلبات والقائمة والفروع والموظفين في مكان واحد.'
      : 'Manage orders, catalog, branches and staff in one place.';

  // ---------- Accepting a staff invitation (migration 210) ----------
  static String get invitationEntry => _ar
      ? 'لديك رمز دعوة لموظف؟ اقبلها'
      : 'Have a staff invitation code? Accept it';
  static String get invitationAcceptTitle =>
      _ar ? 'قبول دعوة موظف' : 'Accept a staff invitation';
  static String get invitationCodeLabel => _ar ? 'رمز الدعوة' : 'Invite code';
  static String get invitationCodeHint =>
      _ar ? 'الرمز الذي أرسله لك المدير.' : 'The code your manager sent you.';
  static String get invitationCheck => _ar ? 'تحقّق' : 'Check';
  static String get invitationChecking =>
      _ar ? 'جارٍ التحقق من الرمز…' : 'Checking the code…';
  static String get invitationSubmitting =>
      _ar ? 'جارٍ إنشاء الحساب…' : 'Creating the account…';
  static String get invitationAcceptedIntro => _ar
      ? 'هذه الدعوة على وشك أن تعمل موظفًا بالحساب التالي:'
      : 'This invitation is about to make the following account a staff member:';
  static String get invitationRoleLabel => _ar ? 'الدور' : 'Role';
  static String get invitationBranchLabel => _ar ? 'الفرع' : 'Branch';
  static String get invitationAllBranches => _ar ? 'كل الفروع' : 'All branches';
  static String get invitationChoosePassword =>
      _ar ? 'اختر كلمة مرور لحسابك' : 'Choose a password for your account';
  static String get invitationAcceptSubmit =>
      _ar ? 'قبول الدعوة' : 'Accept invitation';
  static String get invitationIncompleteLink => _ar
      ? 'رابط الدعوة غير مكتمل. افتح الرابط كاملاً أو أدخل رمز القبول.'
      : 'This invitation link is incomplete. Open the full link or enter its acceptance code.';
  static String get invitationUnknown =>
      _ar ? 'هذا الرمز غير معروف.' : 'That code is not known.';
  static String get invitationNetworkFailure => _ar
      ? 'تعذر الاتصال بخدمة التحقق. تحقق من الإنترنت وحاول مجدداً.'
      : 'Could not connect to invitation verification. Check your connection and try again.';
  static String get invitationServiceFailure => _ar
      ? 'تعذر التحقق من الدعوة الآن. حاول مجدداً لاحقاً.'
      : 'Invitation verification is temporarily unavailable. Please try again later.';
  static String get invitationInvalidLink => _ar
      ? 'رابط الدعوة غير صالح. تحقق من الرابط الكامل.'
      : 'This invitation link is invalid. Check that you have the complete link.';
  static String get invitationLinkCopied =>
      _ar ? 'تم نسخ رابط الدعوة' : 'Invitation link copied';
  static String get invitationAlreadyAccepted =>
      _ar ? 'استُخدم هذا الرمز من قبل.' : 'This code has already been used.';
  static String get invitationCancelled =>
      _ar ? 'سحب المدير هذه الدعوة.' : 'Your manager withdrew this invitation.';
  static String get invitationExpired =>
      _ar ? 'انتهت صلاحية هذه الدعوة.' : 'This invitation has expired.';
  static String get invitationEmailMismatch => _ar
      ? 'البريد الذي تدخل به لا يطابق البريد المدعو.'
      : 'The account you are using is not the invited email.';
  static String get invitationAlreadyStaff => _ar
      ? 'هذا البريد موظف بالفعل في الدليل.'
      : 'This email is already a staff account.';
  static String get invitationCustomerHistory => _ar
      ? 'هذا الحساب عليه طلبات عميل، فلا يقلبه النظام إلى موظف.'
      : 'This account has customer orders, so it cannot become staff.';
  static String get invitationConfirmationNeeded => _ar
      ? 'أرسلنا كود تأكيد إلى بريدك. اكتبه هنا لإكمال القبول.'
      : 'We sent a confirmation code to your email. Enter it here to finish accepting.';
  static String get invitationConfirmationCodeLabel =>
      _ar ? 'كود تأكيد البريد' : 'Email confirmation code';
  static String get invitationConfirmationCodeHint => _ar
      ? 'الكود المكوّن من 8 أرقام الذي وصل إلى بريدك.'
      : 'The 8-digit code sent to your email.';
  static String get invitationConfirmEmailSubmit =>
      _ar ? 'تأكيد البريد وقبول الدعوة' : 'Confirm email and accept';
  static String get invitationConfirmationCodeInvalid => _ar
      ? 'كود التأكيد غير صحيح أو انتهت صلاحيته. تحقق من البريد وحاول مجددًا.'
      : 'The confirmation code is wrong or expired. Check your email and try again.';
  static String get invitationConfirmationCodeRequired => _ar
      ? 'اكتب كود تأكيد البريد أولًا.'
      : 'Enter the email confirmation code first.';
  static String get invitationWeakPassword => _ar
      ? 'كلمة المرور أضعف مما يطلبه النظام.'
      : 'That password is weaker than the system requires.';
  static String get invitationFailed => _ar
      ? 'تعذّر التحقق من الدعوة الآن.'
      : 'The invitation could not be checked right now.';
  static String get invitationCodeRequired =>
      _ar ? 'اكتب رمز الدعوة أولًا.' : 'Enter the invitation code first.';

  // ---------- Account with no accessible area ----------
  static String get noAccessTitle =>
      _ar ? 'حساب بلا صلاحيات' : 'Account with no permissions';
  static String get noAccessMessage => _ar
      ? 'لا يوجد قسم مسموح لهذا الحساب. اطلب من المالك إسناد صلاحية إلى دورك.'
      : 'This account may not open any area. Ask the owner to give your role a permission.';

  // ---------- Sign out dialog ----------
  static String get signOutTitle => _ar ? 'تسجيل الخروج' : 'Sign out';
  static String get signOutMessage => _ar
      ? 'هل أنت متأكد أنك تريد تسجيل الخروج؟'
      : 'Are you sure you want to sign out?';
  static String get cancel => _ar ? 'إلغاء' : 'Cancel';

  // ---------- Catalog ----------
  static String get all => _ar ? 'الكل' : 'All';

  // Actions
  static String get addCategory => _ar ? 'إضافة تصنيف' : 'Add category';
  static String get editCategory => _ar ? 'تعديل التصنيف' : 'Edit category';
  static String get addProduct => _ar ? 'إضافة منتج' : 'Add product';
  static String get editProduct => _ar ? 'تعديل المنتج' : 'Edit product';
  static String get save => _ar ? 'حفظ' : 'Save';
  static String get edit => _ar ? 'تعديل' : 'Edit';
  static String get delete => _ar ? 'حذف' : 'Delete';
  static String get confirmDeletionTitle =>
      _ar ? 'تأكيد الحذف' : 'Confirm deletion';
  static String get archive => _ar ? 'أرشفة' : 'Archive';
  static String get restore => _ar ? 'استعادة' : 'Restore';

  // Fields
  static String get image => _ar ? 'الصورة' : 'Image';
  static String get name => _ar ? 'الاسم' : 'Name';
  static String get nameAr => _ar ? 'الاسم بالعربية' : 'Name (Arabic)';
  static String get nameEn => _ar ? 'الاسم بالإنجليزية' : 'Name (English)';
  static String get slug => _ar ? 'الرابط' : 'Slug';
  static String get category => _ar ? 'التصنيف' : 'Category';
  static String get categoryFilter => _ar ? 'تصنيف المنتج' : 'Product category';
  static String get sku => _ar ? 'كود المنتج' : 'SKU';
  static String get price => _ar ? 'السعر' : 'Price';
  static String get compareAtPrice =>
      _ar ? 'السعر المقارن' : 'Compare at price';
  static String get prepMinutes => _ar ? 'دقيقة التحضير' : 'Prep minutes';
  static String get featured => _ar ? 'مميز' : 'Featured';
  static String get isFeatured => _ar ? 'منتج مميز' : 'Featured product';
  static String get status => _ar ? 'الحالة' : 'Status';
  static String get active => _ar ? 'مفعل' : 'Active';
  static String get inactive => _ar ? 'معطل' : 'Inactive';
  static String get archived => _ar ? 'مؤرشف' : 'Archived';
  static String get actions => _ar ? 'عمليات' : 'Actions';
  static String get iconKey => _ar ? 'مفتاح الأيقونة' : 'Icon key';
  static String get imageUrl => _ar ? 'رابط الصورة' : 'Image URL';
  static String get descriptionAr =>
      _ar ? 'الوصف بالعربية' : 'Description (Arabic)';
  static String get descriptionEn =>
      _ar ? 'الوصف بالإنجليزية' : 'Description (English)';
  static String get sortOrder => _ar ? 'ترتيب العرض' : 'Sort order';
  static String get isActive => _ar ? 'مفعل' : 'Active';
  static String get parent => _ar ? 'التصنيف الأم' : 'Parent category';

  // Validation
  static String get requiredField =>
      _ar ? 'هذا الحقل مطلوب' : 'This field is required';
  static String get invalidPrice => _ar ? 'سعر غير صالح' : 'Invalid price';
  static String get invalidNumber => _ar ? 'رقم غير صالح' : 'Invalid number';
  static String get compareAtMustBeHigher => _ar
      ? 'يجب أن يكون السعر المقارن أعلى من السعر الأساسي'
      : 'Compare-at price must be higher than the base price';

  // Empty states
  static String get noCategoriesFound =>
      _ar ? 'لا توجد تصنيفات مطابقة' : 'No categories found';
  static String get noCategoriesYet =>
      _ar ? 'لا توجد تصنيفات بعد.' : 'No categories yet.';
  static String get noProductsFound =>
      _ar ? 'لا توجد منتجات مطابقة' : 'No products found';

  // Messages
  static String get saved => _ar ? 'تم الحفظ' : 'Saved';
  static String get saving => _ar ? 'جارٍ الحفظ' : 'Saving';
  static String get deleted => _ar ? 'تم الحذف' : 'Deleted';
  static String get couldNotLoadCategories =>
      _ar ? 'تعذر تحميل التصنيفات' : 'Could not load categories';
  static String get couldNotLoadProducts =>
      _ar ? 'تعذر تحميل المنتجات' : 'Could not load products';

  static String categoriesCount(int count) => count == 1
      ? _ar
            ? 'تصنيف واحد'
            : '1 category'
      : _ar
      ? '$count تصنيفات'
      : '$count categories';

  static String productsCount(int count) => count == 1
      ? _ar
            ? 'منتج واحد'
            : '1 product'
      : _ar
      ? '$count منتجات'
      : '$count products';

  static String deleteCategoryConfirm(String name) => _ar
      ? 'هل أنت متأكد أنك تريد حذف التصنيف "$name"؟ ستصبح المنتجات المرتبطة به بلا تصنيف.'
      : 'Are you sure you want to delete the category "$name"? Its products will become uncategorized.';

  static String deleteProductConfirm(String name) => _ar
      ? 'هل أنت متأكد أنك تريد حذف المنتج "$name"؟'
      : 'Are you sure you want to delete the product "$name"?';

  // ---------- Customers ----------
  static String get customersDescription => _ar
      ? 'تعرّف على عملائك وابنِ معهم علاقات أقوى.'
      : 'Know your customers and build stronger relationships.';
  static String get customersSearchHint =>
      _ar ? 'ابحث بالاسم أو البريد الإلكتروني' : 'Search by name or email';
  static String get customersExport => _ar ? 'تصدير' : 'Export';
  static String get customersExporting => _ar ? 'جارٍ التصدير' : 'Exporting';
  static String get customersExportSuccess =>
      _ar ? 'تم تصدير العملاء بنجاح' : 'Customers exported successfully';
  static String get customersExportFailed => _ar
      ? 'تعذر تصدير العملاء. حاول مرة أخرى.'
      : 'Customers could not be exported. Please try again.';
  static String get customersFilter => _ar ? 'تصفية' : 'Filter';
  static String get customersFilterAll => _ar ? 'كل العملاء' : 'All customers';
  static String get customersFilterVip => _ar ? 'عملاء VIP' : 'VIP customers';
  static String get customersFilterBlacklisted =>
      _ar ? 'قائمة الحظر' : 'Blacklisted';
  static String get customersFilterBuyers =>
      _ar ? 'لديهم طلبات' : 'With orders';
  static String get customersFilterNoOrders =>
      _ar ? 'بدون طلبات' : 'Without orders';
  static String get customersClearFilter =>
      _ar ? 'مسح عوامل التصفية' : 'Clear filters';
  static String get customersAverageSpend =>
      _ar ? 'متوسط إنفاق العميل' : 'Average customer spend';
  static String get customersRepeatRate =>
      _ar ? 'معدل تكرار الشراء' : 'Repeat purchase rate';
  static String get customersNewThisMonth =>
      _ar ? 'عملاء جدد هذا الشهر' : 'New customers this month';
  static String get customersTotal =>
      _ar ? 'إجمالي العملاء' : 'Total customers';
  static String get customersJoinDate => _ar ? 'تاريخ الانضمام' : 'Join date';
  static String get customersNoLastOrder => _ar ? 'لا يوجد' : 'None';
  static String get customersNoMatches =>
      _ar ? 'لا توجد نتائج مطابقة.' : 'No matching customers.';
  static String get customersSelectAll => _ar ? 'تحديد الكل' : 'Select all';
  static String customersRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count عميلًا'
      : 'Showing $from–$to of $count customers';
  static String customerOrdersValue(int count) {
    if (count == 1) return _ar ? 'طلب واحد' : '1 order';
    return _ar ? '$count طلبات' : '$count orders';
  }

  static String get today => _ar ? 'اليوم' : 'Today';
  static String get tomorrow => _ar ? 'غدًا' : 'Tomorrow';
  static String get yesterday => _ar ? 'أمس' : 'Yesterday';
  static String get yes => _ar ? 'نعم' : 'Yes';
  static String get no => _ar ? 'لا' : 'No';
  static String get customerDetails =>
      _ar ? 'تفاصيل العميل' : 'Customer details';
  static String get adminHelpTooltip => _ar ? 'مساعدة' : 'Help';
  static String get customerManagement =>
      _ar ? 'إدارة العميل' : 'Customer management';
  static String get customerDefaultAddress => _ar ? 'افتراضي' : 'Default';
  static String get customerSaveFailed => _ar
      ? 'تعذر حفظ بيانات العميل. حاول مرة أخرى.'
      : 'Customer details could not be saved. Please try again.';
  static String get subscriptionStarts => _ar ? 'تبدأ' : 'Starts';
  static String get subscriptionEnds => _ar ? 'تنتهي' : 'Ends';
  static String get subscriptionCups => _ar ? 'الأكواب' : 'Cups';
  static String get noCustomersFound =>
      _ar ? 'لا يوجد عملاء بعد' : 'No customers yet';
  static String get customerName => _ar ? 'اسم العميل' : 'Customer name';
  static String get emailAddress => _ar ? 'البريد الإلكتروني' : 'Email';
  static String get ordersCountLabel => _ar ? 'عدد الطلبات' : 'Orders';
  static String get totalSpent => _ar ? 'إجمالي الإنفاق' : 'Total spent';
  static String get lastOrder => _ar ? 'آخر طلب' : 'Last order';
  static String get editCustomerTitle => _ar ? 'تعديل العميل' : 'Edit customer';
  static String get fullName => _ar ? 'الاسم الكامل' : 'Full name';

  static String customersCount(int count) => count == 1
      ? _ar
            ? 'عميل واحد'
            : '1 customer'
      : _ar
      ? '$count عملاء'
      : '$count customers';

  // ---------- Inventory ----------
  static String get noInventoryItems =>
      _ar ? 'لا توجد أصناف في المخزون' : 'No inventory items';
  static String get productName => _ar ? 'اسم المنتج' : 'Product';
  static String get currentStock => _ar ? 'المخزون الحالي' : 'Current stock';
  static String get minStock => _ar ? 'الحد الأدنى' : 'Min stock';
  static String get unit => _ar ? 'الوحدة' : 'Unit';
  static String get lowStock => _ar ? 'منخفض' : 'Low';
  static String get inStock => _ar ? 'متوفر' : 'In stock';
  static String get editStockTitle => _ar ? 'تعديل المخزون' : 'Edit stock';

  static String inventoryCount(int count) => count == 1
      ? _ar
            ? 'صنف واحد'
            : '1 item'
      : _ar
      ? '$count أصناف'
      : '$count items';

  static String lowStockCount(int count) => count == 1
      ? _ar
            ? 'صنف منخفض'
            : '1 low stock item'
      : _ar
      ? '$count أصناف منخفضة'
      : '$count low stock items';

  // ---------- Orders ----------
  static String get noOrdersFound =>
      _ar ? 'لا توجد طلبات بعد' : 'No orders yet';
  static String get orderNumber => _ar ? 'رقم الطلب' : 'Order number';
  static String get customer => _ar ? 'العميل' : 'Customer';
  static String get total => _ar ? 'الإجمالي' : 'Total';
  static String get fulfillmentType => _ar ? 'نوع الطلب' : 'Order type';
  static String get orderSubscriptionPreorder =>
      _ar ? 'طلب مسبق من الاشتراك' : 'Subscription pre-order';
  static String get orderPaidBySubscription =>
      _ar ? 'مدفوع من رصيد الاشتراك' : 'Paid from subscription credits';
  static String get orderPaidBySubscriptionShort =>
      _ar ? 'مدفوع بالاشتراك' : 'Subscription paid';
  static String get orderSubscriptionRequest =>
      _ar ? 'طلب اشتراك' : 'Subscription order';
  static String get subscriptionPlanLabel => _ar ? 'الباقة' : 'Plan';
  static String get subscriptionIdLabel =>
      _ar ? 'رقم الاشتراك' : 'Subscription ID';
  static String get subscriptionPreorderQuantity =>
      _ar ? 'كمية منتجات الاشتراك' : 'Subscription products';
  static String get subscriptionConsumptionStatus =>
      _ar ? 'حالة رصيد الاشتراك' : 'Subscription balance status';
  static String get subscriptionConsumptionReserved =>
      _ar ? 'محجوز' : 'Reserved';
  static String get subscriptionConsumptionFinalized =>
      _ar ? 'مستهلك' : 'Consumed';
  static String get subscriptionConsumptionReleased =>
      _ar ? 'محرر' : 'Released';
  static String get date => _ar ? 'التاريخ' : 'Date';
  static String get statusPending => _ar ? 'قيد الانتظار' : 'Pending';
  static String get statusConfirmed => _ar ? 'مؤكد' : 'Confirmed';
  static String get statusPreparing => _ar ? 'قيد التحضير' : 'Preparing';
  static String get statusReady => _ar ? 'جاهز' : 'Ready';
  static String get statusOutForDelivery =>
      _ar ? 'في الطريق للتوصيل' : 'Out for delivery';
  static String get statusCompleted => _ar ? 'مكتمل' : 'Completed';
  static String get statusCancelled => _ar ? 'ملغي' : 'Cancelled';

  static String orderStatusLabel(String status) => switch (status) {
    'pending' => statusPending,
    'confirmed' => statusConfirmed,
    'preparing' => statusPreparing,
    'ready' => statusReady,
    'out_for_delivery' => statusOutForDelivery,
    'completed' => statusCompleted,
    'cancelled' => statusCancelled,
    _ => status,
  };

  // ---------- Staff ----------
  static String get staffDescription => _ar
      ? 'تابع فريق العمل وأدوارهم وصلاحياتهم من مكان واحد.'
      : 'Manage your team, their roles and permissions in one place.';
  static String get noStaffFound =>
      _ar ? 'لا يوجد موظفون بعد.' : 'No staff members yet.';
  static String get staffNoMatches => _ar
      ? 'لا يوجد موظفون مطابقون لهذا البحث.'
      : 'No staff members match this search.';
  static String get staffEmptyFilter =>
      _ar ? 'لا يوجد موظفون بهذه الحالة.' : 'No staff members in this status.';
  static String get staffFilterAll => _ar ? 'كل الموظفين' : 'All staff';
  static String get staffFilterActive => _ar ? 'النشطون' : 'Active';
  static String get staffFilterInvited => _ar ? 'دعوات معلّقة' : 'Invited';
  static String get staffFilterSuspended => _ar ? 'الموقوفون' : 'Suspended';
  static String get staffStatusInvited => _ar ? 'دعوة معلّقة' : 'Invited';
  static String get staffStatusSuspended => _ar ? 'موقوف' : 'Suspended';
  static String get staffMetricTotal => _ar ? 'إجمالي الفريق' : 'Team members';
  static String get staffMetricActive => _ar ? 'أعضاء نشطون' : 'Active members';
  static String get staffMetricInvited =>
      _ar ? 'دعوات معلّقة' : 'Pending invites';
  static String get staffMetricSuspended =>
      _ar ? 'أعضاء موقوفون' : 'Suspended members';
  static String get staffMemberColumn => _ar ? 'الموظف' : 'Staff member';
  static String get staffJoined => _ar ? 'تاريخ الانضمام' : 'Joined';
  static String get staffNoRoles => _ar ? 'بدون دور' : 'No roles';
  static String get staffFilter => _ar ? 'تصفية الموظفين' : 'Filter staff';
  static String get staffManagePermissions =>
      _ar ? 'إدارة الصلاحيات' : 'Manage permissions';
  static String get staffViewPermissions =>
      _ar ? 'عرض الصلاحيات' : 'View permissions';
  static String staffRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count موظفًا'
      : 'Showing $from–$to of $count staff members';
  static String staffPermissionsCount(int count) => count == 1
      ? _ar
            ? 'صلاحية واحدة'
            : '1 permission'
      : _ar
      ? '$count صلاحيات'
      : '$count permissions';
  static String get staffName => _ar ? 'اسم الموظف' : 'Staff name';
  static String get roleColumn => _ar ? 'الدور' : 'Role';
  static String get roleManager => _ar ? 'مدير' : 'Manager';
  static String get roleBranchManager => _ar ? 'مدير فرع' : 'Branch manager';
  static String get roleCashier => _ar ? 'كاشير' : 'Cashier';
  static String get activeStatus => _ar ? 'نشط' : 'Active';
  static String get inactiveStatus => _ar ? 'غير نشط' : 'Inactive';
  static String get editStaffTitle => _ar ? 'تعديل الموظف' : 'Edit staff';
  static String get staffEditSubtitle => _ar
      ? 'الاسم والبريد والحالة وصورة الحساب'
      : 'Name, email, status and the account picture';
  static String get roleHint =>
      _ar ? 'الدور (owner/staff/manager)' : 'Role (owner/staff/manager)';

  // ---------- Staff profile editing (migration 209) ----------
  static String get staffPicture => _ar ? 'صورة الموظف' : 'Staff picture';
  static String get staffChangePicture =>
      _ar ? 'تغيير الصورة' : 'Change picture';
  static String get staffEdited =>
      _ar ? 'تم حفظ بيانات الموظف' : 'Staff details saved';
  static String get staffEditSelfStatus => _ar
      ? 'لا يمكنك تغيير حالة حسابك الذي تدخل به اللوحة.'
      : 'You cannot change the status of the account you are signed in with.';
  static String get staffEditInvalidName => _ar
      ? 'اكتب اسمًا لا يقل عن حرفين.'
      : 'Enter a name of at least two letters.';
  static String get staffEditInvalidEmail => _ar
      ? 'صيغة البريد الإلكتروني غير صحيحة.'
      : 'That email address is not valid.';
  static String get staffEditDuplicateEmail => _ar
      ? 'هذا البريد مستخدم مع موظف آخر.'
      : 'Another staff account already uses this email.';
  static String get staffEditInvalidStatus => _ar
      ? 'حالة غير معروفة لهذا الموظف.'
      : 'That status is not known for a staff account.';
  static String get staffEditInvalidPath => _ar
      ? 'مسار الصورة لا يطابق مجلد هذا الموظف.'
      : 'That picture path is not inside this staff account folder.';
  static String get staffEditPermissionDenied => _ar
      ? 'لا تملك صلاحية تعديل هذا الموظف.'
      : 'You are not allowed to edit this staff account.';
  static String get staffEditFailed => _ar
      ? 'تعذّر حفظ بيانات الموظف.'
      : 'The staff details could not be saved.';
  static String get staffPictureLoadFailed => _ar
      ? 'تعذّر رفع صورة الموظف.'
      : 'The staff picture could not be uploaded.';

  // ---------- Staff invitations (migration 210) ----------
  static String get inviteStaff => _ar ? 'دعوة موظف' : 'Invite staff';
  static String get staffInvitations =>
      _ar ? 'الدعوات المرسلة' : 'Sent invitations';
  static String get staffInviteTitle =>
      _ar ? 'دعوة موظف جديد' : 'Invite a new staff member';
  static String get staffInviteDescription => _ar
      ? 'تُنشأ الدعوة باسم وبريد ودور، ويُرسل رابط قبول آمن إلى بريد الموظف.'
      : 'Create an invitation with a name, email and role; a secure acceptance link is sent to the employee.';
  static String get staffInviteName => _ar ? 'اسم الموظف' : 'Staff name';
  static String get staffInviteEmail => _ar ? 'بريد الموظف' : 'Staff email';
  static String get staffInviteRole => _ar ? 'الدور' : 'Role';
  static String get staffInviteBranch => _ar ? 'الفرع' : 'Branch';
  static String get staffInviteAllBranches =>
      _ar ? 'كل الفروع' : 'All branches';
  static String get staffInviteSend => _ar ? 'إرسال الدعوة' : 'Send invite';
  static String get staffInvited =>
      _ar ? 'تم إنشاء الدعوة' : 'The invitation was created';
  static String get staffInviteCodeTitle =>
      _ar ? 'رمز القبول' : 'Acceptance code';
  static String get staffInviteCodeHint => _ar
      ? 'أرسل هذا الرمز إلى الموظف؛ يُستخدم مرة واحدة ويبقى ساريًا سبعة أيام.'
      : 'Send this code to the employee. It works once and stays valid for seven days.';
  static String get staffInviteCodeCopy => _ar ? 'نسخ الرمز' : 'Copy code';
  static String get staffInviteCodeCopied =>
      _ar ? 'تم نسخ الرمز' : 'The code was copied';
  static String get staffInviteLinkCopy =>
      _ar ? 'نسخ رابط الدعوة' : 'Copy invitation link';
  static String get staffInviteLinkCopied =>
      _ar ? 'تم نسخ رابط الدعوة' : 'Invitation link copied';
  static String get staffInviteEmailSent => _ar
      ? 'أُرسلت رسالة الدعوة إلى بريد الموظف.'
      : 'The invitation email was sent to the employee.';
  static String get staffInviteEmailDeliveryFailed => _ar
      ? 'تعذّر إرسال البريد. استخدم زر نسخ الرابط لإرساله للموظف يدويًا.'
      : 'Email could not be sent. Use Copy invitation link to share it manually.';
  static String get staffInviteLinkUnavailable => _ar
      ? 'رابط التطبيق غير مُعدّ؛ لا يمكن إنشاء رابط الدعوة.'
      : 'The app link is not configured, so an invitation link cannot be created.';
  static String get staffNoInvitations =>
      _ar ? 'لا دعوات مُرسلة بعد.' : 'No invitations have been sent yet.';
  static String get staffInvitationPending =>
      _ar ? 'بانتظار القبول' : 'Awaiting';
  static String get staffInvitationAccepted => _ar ? 'قُبلت' : 'Accepted';
  static String get staffInvitationCancelled => _ar ? 'مُلغاة' : 'Cancelled';
  static String get staffInvitationExpired => _ar ? 'منتهية' : 'Expired';
  static String get staffInvitationCancel =>
      _ar ? 'سحب الدعوة' : 'Withdraw invite';
  static String get staffInvitationCancelledDone =>
      _ar ? 'تم سحب الدعوة' : 'The invitation was withdrawn';
  static String get staffInvitationDelete =>
      _ar ? 'حذف الدعوة' : 'Delete invite';
  static String staffInvitationDeleteConfirm(String name) => _ar
      ? 'سيُحذف سجل دعوة $name نهائيًا. إذا كانت مقبولة فلن يتأثر حساب الموظف.'
      : 'The invitation record for $name will be deleted permanently. If accepted, the staff account will remain.';
  static String get staffInvitationDeleted =>
      _ar ? 'تم حذف سجل الدعوة.' : 'The invitation record was deleted.';
  static String get staffRemove => _ar ? 'حذف الموظف' : 'Remove staff';
  static String staffRemoveConfirm(String name) => _ar
      ? 'سيُوقَف دخول $name إلى لوحة التحكم، مع الاحتفاظ بسجلاته التشغيلية والمالية.'
      : 'This removes $name’s dashboard access while keeping their operational and payroll history.';
  static String get staffRemoved =>
      _ar ? 'تم إيقاف دخول الموظف.' : 'Staff access was removed.';
  static String get staffInvitationExpiresOn => _ar ? 'تنتهي في' : 'Expires';
  static String get staffInviteLoadingOptions =>
      _ar ? 'جارٍ تحميل الأدوار والفروع…' : 'Loading roles and branches…';
  static String get staffInviteNoOptions => _ar
      ? 'لا توجد أدوار أو فروع يمكن لهذه الحساب أن يعرضها.'
      : 'This account has no roles or branches it may offer.';

  static String get staffInvitePermissionDenied => _ar
      ? 'لا تملك صلاحية إرسال دعوات الموظفين.'
      : 'You are not allowed to send staff invitations.';
  static String get staffInviteUnknownRole =>
      _ar ? 'هذا الدور غير موجود.' : 'That role does not exist.';
  static String get staffInviteOwnerOnly => _ar
      ? 'دور المالك لا يمنحه إلا المالك.'
      : 'Only an owner may hand out the owner role.';
  static String get staffInviteNotYourBranch => _ar
      ? 'هذا الفرع خارج نطاق صلاحياتك.'
      : 'That branch is outside your scope.';
  static String get staffInviteUnknownBranch =>
      _ar ? 'هذا الفرع غير موجود.' : 'That branch does not exist.';
  static String get staffInviteAlreadyInvited => _ar
      ? 'هناك دعوة حيّة لهذا البريد بالفعل.'
      : 'This email already has a live invitation.';
  static String get staffInviteAlreadyStaff => _ar
      ? 'هذا البريد موظف بالفعل في الدليل.'
      : 'This email is already a staff account.';
  static String get staffInviteNotFound =>
      _ar ? 'هذه الدعوة لم تعد موجودة.' : 'This invitation no longer exists.';
  static String get staffInviteNotPending => _ar
      ? 'لا يمكن سحب دعوة استُخدمت أو انتهت.'
      : 'An invitation that was used or has expired cannot be withdrawn.';
  static String get staffInviteFailed =>
      _ar ? 'تعذّر إرسال الدعوة.' : 'The invitation could not be sent.';

  static String staffCount(int count) => count == 1
      ? _ar
            ? 'موظف واحد'
            : '1 staff member'
      : _ar
      ? '$count موظفين'
      : '$count staff members';

  static String activeStaffCount(int count) => count == 1
      ? _ar
            ? 'موظف نشط'
            : '1 active staff member'
      : _ar
      ? '$count موظفين نشطين'
      : '$count active staff members';

  static String deleteOrderConfirm(String orderNumber) => _ar
      ? 'هل أنت متأكد أنك تريد حذف الطلب "$orderNumber"؟'
      : 'Are you sure you want to delete the order "$orderNumber"?';

  // ---------- Load errors ----------
  static String get couldNotLoadCustomers =>
      _ar ? 'تعذر تحميل العملاء' : 'Could not load customers';
  static String get couldNotLoadInventory =>
      _ar ? 'تعذر تحميل المخزون' : 'Could not load inventory';
  static String get inventorySummaryRefreshFailed => _ar
      ? 'تعذر تحديث ملخص المخزون؛ قد تبقى آخر أرقام تم تحميلها ظاهرة'
      : 'Could not refresh inventory summary; previously loaded values may remain visible';
  static String get movementSummaryRefreshFailed => _ar
      ? 'تعذر تحديث ملخص الحركات؛ قد تبقى آخر أرقام تم تحميلها ظاهرة'
      : 'Could not refresh movement summary; previously loaded values may remain visible';
  static String get couldNotLoadOrders =>
      _ar ? 'تعذر تحميل الطلبات' : 'Could not load orders';
  static String get couldNotLoadStaff =>
      _ar ? 'تعذر تحميل الموظفين' : 'Could not load staff';

  // ---------- Settings ----------
  static String get preferences => _ar ? 'التفضيلات' : 'Preferences';
  static String get changePassword =>
      _ar ? 'تغيير كلمة المرور' : 'Change password';
  static String get currentPassword =>
      _ar ? 'كلمة المرور الحالية' : 'Current password';
  static String get newPassword => _ar ? 'كلمة المرور الجديدة' : 'New password';
  static String get confirmNewPassword =>
      _ar ? 'تأكيد كلمة المرور الجديدة' : 'Confirm new password';
  static String get themeSystem => _ar ? 'النظام' : 'System';
  static String get themeLight => _ar ? 'فاتح' : 'Light';
  static String get themeDark => _ar ? 'داكن' : 'Dark';
  static String get appearance => _ar ? 'المظهر والخطوط' : 'Appearance & fonts';
  static String get searchAppearanceHint =>
      _ar ? 'ابحث في المظهر والخطوط' : 'Search appearance and fonts';
  static String get appearanceSubtitle => _ar
      ? 'اختار الوضع والخط اللي يناسبك، والتغيير بيتطبق على اللوحة كلها فورًا.'
      : 'Pick the mode and font you prefer. Changes apply across the dashboard instantly.';
  static String get appearanceModeTitle => _ar ? 'وضع الألوان' : 'Color mode';
  static String get appearanceFontTitle => _ar ? 'نوع الخط' : 'Font';
  static String get appearanceFontSample =>
      _ar ? 'أهلاً بك في لوحة التحكم 123' : 'Welcome to the dashboard 123';
  static String get arabicLabel => _ar ? 'العربية' : 'Arabic';
  static String get englishLabel => _ar ? 'الإنجليزية' : 'English';
  static String get statusActive => _ar ? 'نشط' : 'Active';
  static String get more => _ar ? 'المزيد' : 'More';
  static String get viewTable => _ar ? 'عرض كجدول' : 'Table view';
  static String get viewCards => _ar ? 'عرض ككروت' : 'Card view';
  static String get sectionManagement => _ar ? 'الإدارة' : 'Management';
  static String get sectionSettings =>
      _ar ? 'الإعدادات العامة' : 'General settings';
  static String get sectionOperations => _ar ? 'العمليات' : 'Operations';
  static String get sectionPeople =>
      _ar ? 'الأشخاص والفروع' : 'People and branches';
  static String get sectionBranchesDelivery =>
      _ar ? 'الفروع والتوصيل' : 'Branches & delivery';
  static String get sectionHr => _ar ? 'الموارد البشرية' : 'Human resources';
  static String get hrWorkspaceOverview => _ar ? 'نظرة عامة' : 'Overview';
  static String get hrWorkspaceEmployees => _ar ? 'الموظفون' : 'Employees';
  static String get hrWorkspaceTime =>
      _ar ? 'الدوام والورديات' : 'Time & Attendance';
  static String get hrWorkspaceLeave => _ar ? 'الإجازات' : 'Leave Management';
  static String get hrWorkspacePayrollFinance =>
      _ar ? 'الرواتب والشؤون المالية' : 'Payroll & Finance';
  static String get hrWorkspaceApprovals =>
      _ar ? 'الطلبات والموافقات' : 'Requests & Approvals';
  static String get hrWorkspaceSettings =>
      _ar ? 'الإعدادات والسياسات' : 'Settings & Policies';
  static String get hrNotificationCenter =>
      _ar ? 'مركز تنبيهات الموارد البشرية' : 'HR notifications';
  static String get hrNotificationSubtitle => _ar
      ? 'راجع التنبيهات الخاصة بك واضبط تذكيرات فريقك.'
      : 'Review your alerts and configure team reminders.';
  static String get hrEmployeesSubtitle => _ar
      ? 'ملفات الموظفين وحالات العمل والحساب ضمن الفروع المصرح بها.'
      : 'Employee records and separate employment and account status within your branch scope.';
  static String get hrAllDepartments => _ar ? 'كل الأقسام' : 'All departments';
  static String get hrAllJobTitles => _ar ? 'كل المسميات' : 'All job titles';
  static String get hrApprovalInboxSubtitle => _ar
      ? 'راجع الطلبات التي تتطلب إجراءً من صلاحياتك.'
      : 'Review requests that need action within your permissions.';
  static String get hrApprovalInboxEmpty => _ar
      ? 'لا توجد طلبات معلقة ضمن صلاحياتك.'
      : 'There are no pending requests within your permissions.';
  static String get hrApprovalOpenRequest =>
      _ar ? 'فتح للمراجعة' : 'Open to review';
  static String get hrApprovalLeave => _ar ? 'طلب إجازة' : 'Leave request';
  static String get hrApprovalAttendance =>
      _ar ? 'تصحيح حضور' : 'Attendance correction';
  static String get hrApprovalAdvance => _ar ? 'طلب سلفة' : 'Salary advance';
  static String get hrApprovalAdjustment =>
      _ar ? 'تسوية مالية' : 'Financial adjustment';
  static String get hrApprovalDiscrepancy =>
      _ar ? 'فرق صندوق' : 'Cash discrepancy';
  static String get hrApprovalPayroll =>
      _ar ? 'اعتماد مسير' : 'Payroll approval';
  static String get hrApprovalOffboarding =>
      _ar ? 'مهمة إنهاء خدمة' : 'Offboarding task';
  static String get hrOffboardingManagerReview =>
      _ar ? 'مراجعة المدير' : 'Manager review';
  static String get hrOffboardingHrReview =>
      _ar ? 'مراجعة الموارد البشرية' : 'HR review';
  static String get hrOffboardingFinanceReview =>
      _ar ? 'مراجعة مالية' : 'Finance review';
  static String get hrOffboardingObligations =>
      _ar ? 'العهد والالتزامات' : 'Assets and obligations';
  static String get hrOffboardingSettlement =>
      _ar ? 'التسوية النهائية' : 'Final settlement';
  static String get hrOffboardingAccess =>
      _ar ? 'تعليق الوصول' : 'Access suspension';
  static String get hrPendingStatus => _ar ? 'معلق' : 'Pending';
  static String get hrAttendance => _ar ? 'الحضور والانصراف' : 'Attendance';
  static String get hrAttendanceSubtitle => _ar
      ? 'سجلات الدوام وطلبات تصحيح الحضور ضمن نطاق صلاحيتك.'
      : 'Attendance sessions and correction requests within your scope.';
  static String get hrMissingClockOut =>
      _ar ? 'انصراف مفقود (> ١٦ ساعة)' : 'Missing clock-out (>16h)';
  static String get hrAttendanceDate => _ar ? 'التاريخ' : 'Date';
  static String get hrAttendanceRange =>
      _ar ? 'فترة الحضور' : 'Attendance period';
  static String get hrCurrentValue => _ar ? 'القيمة الحالية' : 'Current value';
  static String get hrProposedValue => _ar ? 'المقترح' : 'Proposed';
  static String get hrCorrectionUnchanged => _ar ? 'بدون تغيير' : 'No change';
  static String get hrNotRecorded => _ar ? 'لم يُسجل' : 'Not recorded';
  static String get hrNoExistingSession =>
      _ar ? 'لا يوجد سجل سابق' : 'No existing record';
  static String get hrNotProvided => _ar ? 'لم يُحدد' : 'Not provided';
  static String get hrAttendanceLoading => _ar
      ? 'جارٍ تحميل سجلات الفترة المحددة…'
      : 'Loading attendance for this period…';
  static String get hrCorrectionRequestedBy =>
      _ar ? 'مقدم الطلب' : 'Requested by';
  static String get hrReviewing => _ar ? 'جارٍ تنفيذ المراجعة' : 'Reviewing';
  static String get hrNoAttendanceMatches => _ar
      ? 'لا توجد سجلات حضور مطابقة للبحث.'
      : 'No attendance sessions match your search.';
  static String get hrCorrectionsScopeHint => _ar
      ? 'كل طلبات التصحيح وسجلات الحضور اليدوية المعلقة ضمن نطاق صلاحيتك. اعتماد الطلب يطبّق التغيير ويحدّث سجل الحضور؛ هذه القائمة لا تتأثر بفترة السجلات.'
      : 'Pending corrections and manual attendance entries in your scope. Approval applies the change; this queue is not affected by the session filters.';
  static String hrCorrectionReviewPrompt(
    String employee,
    bool approve, {
    bool newRecord = false,
  }) => _ar
      ? approve
            ? newRecord
                  ? 'سيُضاف سجل حضور جديد للموظف $employee.'
                  : 'سيُعتمد التعديل المقترح لسجل $employee.'
            : newRecord
            ? 'سيُرفض طلب إضافة الحضور للموظف $employee.'
            : 'سيُرفض طلب تصحيح الدوام المقدم للموظف $employee.'
      : approve
      ? newRecord
            ? 'A new attendance record for $employee will be added.'
            : 'The proposed change to $employee’s attendance record will be applied.'
      : newRecord
      ? 'The request to add attendance for $employee will be rejected.'
      : 'The attendance correction request for $employee will be rejected.';
  static String get hrSchedules => _ar ? 'الجداول والورديات' : 'Schedules';
  static String get hrSchedulesSubtitle => _ar
      ? 'أدر ورديات الموظفين وانشرها ليظهر جدول كل موظف في خدماتي الوظيفية.'
      : 'Manage employee shifts and publish them to each employee’s My HR page.';
  static String get hrScheduleLeaveConflict =>
      _ar ? 'تتداخل مع إجازة معتمدة' : 'Overlaps approved leave';
  static String get hrApplyRamadanLimit => _ar
      ? 'تطبيق حد ساعات رمضان على هذه الورديات'
      : 'Apply Ramadan work-hour limits to these shifts';
  static String get hrScheduleStandard =>
      _ar ? 'معيار ساعات العمل المعتمد' : 'Adopted work-hours standard';
  static String get hrApplyRamadanLimitHelp => _ar
      ? 'للعاملين الذين ينطبق عليهم نص المادة 98. اختر معيار المنشأة: 6 ساعات يوميًا أو 36 أسبوعيًا. لا تحدد الانطباق بناءً على الجنسية، وراجع الاستثناءات النظامية قبل التطبيق.'
      : 'For workers covered by Article 98. Choose the establishment standard: 6 hours per day or 36 per week. Do not infer applicability from nationality; review statutory exceptions before applying.';
  static String get hrRamadanDailyStandard =>
      _ar ? 'المعيار اليومي · 6 ساعات' : 'Daily standard · 6 hours';
  static String get hrRamadanWeeklyStandard =>
      _ar ? 'المعيار الأسبوعي · 36 ساعة' : 'Weekly standard · 36 hours';
  static String get hrRamadanLimitBadge =>
      _ar ? 'حد رمضان مفعّل' : 'Ramadan limit applied';
  static String get hrShiftStart => _ar ? 'بداية الوردية' : 'Shift starts';
  static String get hrShiftEnd => _ar ? 'نهاية الوردية' : 'Shift ends';
  static String get hrBreakMinutes =>
      _ar ? 'الاستراحة بالدقائق' : 'Break minutes';
  static String get hrScheduleBreakRule => _ar
      ? 'حد التواجد في مقر العمل ١١ ساعة يوميًا. يوزّع النظام الاستراحات بعد كل ٥ ساعات عمل متصلة، بحد أدنى ٣٠ دقيقة لكل استراحة مطلوبة.'
      : 'Workplace presence is capped at 11 hours per day. The system places at least 30 minutes of break after each five hours of continuous work.';
  static String get hrScheduleNote => _ar ? 'ملاحظة الجدول' : 'Schedule note';
  static String get hrCreateSchedule => _ar ? 'إضافة وردية' : 'Add shift';
  static String get hrCreateOneOffShift =>
      _ar ? 'إضافة وردية ليوم محدد' : 'Add one-off shift';
  static String get hrOneOffShiftHelp => _ar
      ? 'هذه الشاشة لإضافة وردية واحدة بتاريخ ووقت محددين. للجدول الأسبوعي المتكرر، استخدم «تطبيق نموذج الدوام» وحدد فترة سريانه.'
      : 'Use this form for one shift on a specific date and time. For a repeating weekly schedule, apply a work pattern and set its effective dates.';
  static String get hrCreateRecurringSchedule =>
      _ar ? 'إنشاء جدول متكرر' : 'Create recurring schedule';
  static String get hrRecurringScheduleHelp => _ar
      ? 'اختر الموظفين وأيام العمل والفترة. ينشئ النظام وردية مستقلة لكل موظف ولكل يوم. إذا وجد تداخلًا فلن يحفظ أي وردية من العملية.'
      : 'Choose employees, workdays, and a date range. Each employee and day gets an editable shift. Any overlap cancels the whole batch.';
  static String get hrSchedulePatterns =>
      _ar ? 'نماذج الدوام' : 'Work patterns';
  static String get hrSchedulePatternsHelp => _ar
      ? 'احفظ ساعات وأيام الوردية مرة واحدة، ثم أعد استخدام النموذج عند إسناده للموظفين.'
      : 'Save shift days and hours once, then reuse the pattern when assigning employees.';
  static String get hrCreateSchedulePattern =>
      _ar ? 'إضافة نموذج دوام' : 'Add work pattern';
  static String get hrEditSchedulePattern =>
      _ar ? 'تعديل نموذج الدوام' : 'Edit work pattern';
  static String get hrSchedulePatternName =>
      _ar ? 'اسم النموذج' : 'Pattern name';
  static String get hrSchedulePattern => _ar ? 'نموذج الدوام' : 'Work pattern';
  static String get hrPatternShiftTime => _ar ? 'وقت الوردية' : 'Shift time';
  static String get hrBreakDuration => _ar ? 'مدة الاستراحة' : 'Break duration';
  static String hrMinutesValue(int minutes) =>
      _ar ? '$minutes دقيقة' : '$minutes minutes';
  static String get hrAssignSchedulePattern =>
      _ar ? 'تطبيق نموذج الدوام' : 'Apply work pattern';
  static String get hrAssignSchedulePatternTitle => _ar
      ? 'تطبيق نموذج الدوام على الموظفين'
      : 'Apply work pattern to employees';
  static String get hrAssignPatternHelp => _ar
      ? 'اختر نموذجًا والموظفين وفترة السريان. ينشئ النظام وردية لكل يوم عمل داخل الفترة.'
      : 'Choose a saved pattern, employees, and its effective dates. The system creates one shift for each workday in the range.';
  static String get hrScheduleBranchHelp => _ar
      ? 'اختر الفرع الذي ستُسجَّل عليه الورديات. كل عملية تطبيق تخص فرعًا واحدًا؛ ويمكنك تطبيق النموذج مرة أخرى لفرع آخر.'
      : 'Choose where these shifts will be recorded. Each application uses one branch; apply the pattern again for another branch.';
  static String get hrEffectiveTo => _ar ? 'يسري حتى' : 'Effective to';
  static String get hrEffectivePeriod =>
      _ar ? 'فترة تطبيق النموذج' : 'Pattern effective period';
  static String get hrEffectivePeriodHelp => _ar
      ? 'ينشئ النظام الورديات في أيام النموذج الواقعة بين هذين التاريخين.'
      : 'Shifts are generated for the pattern workdays between these dates.';
  static String get hrNoSchedulePatterns =>
      _ar ? 'لم تحفظ نماذج دوام بعد.' : 'No work patterns have been saved yet.';
  static String get hrNoSchedulePatternsForBranch => _ar
      ? 'لا يوجد نموذج دوام لهذا الفرع. أضف نموذجًا من زر نماذج الدوام أولًا.'
      : 'There is no work pattern for this branch. Add one from Work patterns first.';
  static String get hrNoSchedulableEmployees => _ar
      ? 'لا يوجد موظفون نشطون متاحون لإضافة وردية لهم. أضف موظفًا أو فعّل حسابه أولًا.'
      : 'There are no active employees available for scheduling. Add an employee or activate their account first.';
  static String get hrNoActiveBranchesForSchedule => _ar
      ? 'لا يوجد فرع نشط متاح لإنشاء الورديات.'
      : 'There is no active branch available for scheduling.';
  static String hrSchedulePatternDays(String days) =>
      _ar ? 'أيام الدوام في النموذج: $days' : 'Pattern workdays: $days';
  static String get hrScheduleTemplateRequired => _ar
      ? 'اكتب اسم النموذج، واختر الفرع وأيام دوام واحدة على الأقل.'
      : 'Enter a pattern name, choose a branch, and select at least one workday.';
  static String get hrScheduleTemplateSaveFailed => _ar
      ? 'تعذر حفظ نموذج الدوام. راجع البيانات والصلاحيات ثم أعد المحاولة.'
      : 'Could not save the work pattern. Check the details and permissions, then retry.';
  static String get hrArchiveSchedulePattern =>
      _ar ? 'أرشفة نموذج الدوام' : 'Archive work pattern';
  static String hrArchiveSchedulePatternConfirm(String name) => _ar
      ? 'سيتم إخفاء "$name" من النماذج المتاحة للإسناد. الورديات المنشأة سابقًا ستبقى كما هي.'
      : '“$name” will no longer be available for new assignments. Existing shifts will stay as they are.';
  static String get hrScheduleEmployees => _ar ? 'الموظفون' : 'Employees';
  static String hrScheduleSelectedEmployees(int count) =>
      _ar ? 'تم اختيار $count موظف' : '$count employees selected';
  static String get hrScheduleSelectVisible =>
      _ar ? 'تحديد نتائج البحث' : 'Select visible';
  static String get hrScheduleNoEmployees =>
      _ar ? 'لا يوجد موظفون مطابقون للبحث.' : 'No employees match this search.';
  static String get hrScheduleWeekdays => _ar ? 'أيام العمل' : 'Workdays';
  static String get hrWeekdayMonday => _ar ? 'الاثنين' : 'Mon';
  static String get hrWeekdayTuesday => _ar ? 'الثلاثاء' : 'Tue';
  static String get hrWeekdayWednesday => _ar ? 'الأربعاء' : 'Wed';
  static String get hrWeekdayThursday => _ar ? 'الخميس' : 'Thu';
  static String get hrWeekdayFriday => _ar ? 'الجمعة' : 'Fri';
  static String get hrWeekdaySaturday => _ar ? 'السبت' : 'Sat';
  static String get hrWeekdaySunday => _ar ? 'الأحد' : 'Sun';
  static String hrSchedulePlannedCount(int count) => _ar
      ? 'سيتم إنشاء $count وردية في قاعدة بيانات الموارد البشرية.'
      : '$count shifts will be created in the HR database.';
  static String get hrScheduleRequiredSelections => _ar
      ? 'اختر الفرع وموظفًا واحدًا على الأقل ويوم عمل واحدًا على الأقل.'
      : 'Choose a branch, at least one employee, and at least one workday.';
  static String get hrScheduleBatchLimit => _ar
      ? 'الجدول يجب أن ينشئ من ١ إلى ٥٠٠ وردية. قلل الموظفين أو الأيام أو الفترة.'
      : 'A schedule must create 1–500 shifts. Reduce employees, workdays, or range.';
  static String get hrScheduleEmployeeLimit => _ar
      ? 'الحد الأقصى ٥٠ موظفًا في العملية الواحدة.'
      : 'A single operation can include up to 50 employees.';
  static String hrScheduleBulkSaved(int count) => _ar
      ? 'تم إنشاء $count وردية وحفظها.'
      : '$count shifts were created and saved.';
  static String get hrScheduleBulkFailed => _ar
      ? 'تعذر إنشاء الجدول. راجع التداخلات والبيانات ثم أعد المحاولة.'
      : 'Could not create the schedule. Check for conflicts and try again.';
  static String get hrScheduleWeeklyRestRequired => _ar
      ? 'تعذر نشر الوردية: يجب أن تتوفر فترة راحة أسبوعية متصلة لا تقل عن ٢٤ ساعة.'
      : 'Shift not published: provide at least 24 consecutive hours of weekly rest.';
  static String get hrWeeklyRestRule => _ar
      ? 'الجمعة أصل الراحة الأسبوعية المدفوعة، ويجوز استبدالها لبعض العاملين بعد إبلاغ مكتب العمل. يجب توفير راحة متصلة لا تقل عن ٢٤ ساعة أسبوعيًا.'
      : 'Friday is the default paid weekly rest period. It may be substituted for some staff after notifying the Labour Office. Provide at least 24 consecutive hours each week.';
  static String get hrWeeklyRestViolationTitle =>
      _ar ? 'مراجعة الراحة الأسبوعية الفعلية' : 'Review actual weekly rest';
  static String get hrWeeklyRestAlertsTitle =>
      _ar ? 'تنبيهات الراحة الأسبوعية الجديدة' : 'New weekly rest alerts';
  static String get hrStaffAlertMarkRead => _ar ? 'تم الاطلاع' : 'Mark as read';
  static String hrWeeklyRestViolationMessage(String employee, String date) =>
      _ar
      ? 'لم يظهر في حضور $employee للأسبوع الذي يبدأ $date توقف متصل عن العمل لمدة ٢٤ ساعة. راجع السجلات والظروف قبل اتخاذ أي إجراء.'
      : 'Recorded attendance for $employee in the week starting $date contains no 24-hour rest interval. Review the records and circumstances before taking action.';
  static String hrWeeklyRestReviewStatus(String reviewer, String note) => _ar
      ? 'تمت المراجعة بواسطة $reviewer: $note'
      : 'Reviewed by $reviewer: $note';
  static String get hrWeeklyRestReviewAction =>
      _ar ? 'تسجيل المراجعة' : 'Record review';
  static String get hrWeeklyRestReviewTitle =>
      _ar ? 'مراجعة الراحة الأسبوعية' : 'Weekly rest review';
  static String get hrWeeklyRestReviewHint => _ar
      ? 'اكتب ما راجعته والخطوة التالية. هذا السجل توثيق مراجعة وليس حكمًا نظاميًا.'
      : 'Record what you reviewed and the next step. This is a review record, not a legal finding.';
  static String get hrWeeklyRestReviewNoteRequired => _ar
      ? 'أدخل ملاحظة مراجعة لا تقل عن ١٠ أحرف.'
      : 'Enter a review note of at least 10 characters.';
  static String get hrWeeklyRestReviewSaveFailed => _ar
      ? 'تعذر حفظ المراجعة. حدّث الصفحة وحاول مرة أخرى.'
      : 'Could not save the review. Refresh and try again.';
  static String get hrWeeklyRestSubstitutionsTitle =>
      _ar ? 'أيام الراحة البديلة المسجلة' : 'Recorded substitute rest days';
  static String get hrWeeklyRestSubstitutionAction =>
      _ar ? 'تسجيل يوم بديل عن الجمعة' : 'Record a Friday substitute';
  static String get hrWeeklyRestSubstitutionTitle =>
      _ar ? 'توثيق استبدال يوم الجمعة' : 'Record a Friday substitution';
  static String get hrWeeklyRestSubstitutionHint => _ar
      ? 'يتطلب ذلك تاريخ ورقم إشعار مكتب العمل ومستند الإشعار في ملف الموظف. تبقى الراحة الأسبوعية المدفوعة لمدة ٢٤ ساعة متصلة مطلوبة.'
      : 'Record the Labour Office notice date, reference and employee-file evidence. The paid 24-hour consecutive weekly-rest requirement still applies.';
  static String get hrWeeklyRestSubstitutionEmployee =>
      _ar ? 'الموظف' : 'Employee';
  static String get hrWeeklyRestSubstitutionBranch => _ar ? 'الفرع' : 'Branch';
  static String get hrWeeklyRestSubstitutionDay =>
      _ar ? 'يوم الراحة البديل' : 'Substitute rest day';
  static String get hrWeeklyRestSubstitutionEffectiveFrom =>
      _ar ? 'ساري من تاريخ' : 'Effective from';
  static String get hrWeeklyRestSubstitutionNotifiedOn =>
      _ar ? 'تاريخ إبلاغ مكتب العمل' : 'Labour Office notice date';
  static String get hrWeeklyRestSubstitutionReference =>
      _ar ? 'رقم مرجع الإشعار' : 'Notice reference';
  static String get hrWeeklyRestSubstitutionDocument =>
      _ar ? 'مستند الإشعار في ملف الموظف' : 'Employee-file notice document';
  static String get hrWeeklyRestSubstitutionNoDocument => _ar
      ? 'لا يوجد مستند إشعار نشط لهذا الموظف'
      : 'No active notice document is registered for this employee';
  static String get hrWeeklyRestSubstitutionReligiousDuty => _ar
      ? 'تم ترتيب تمكين الموظف من واجباته الدينية'
      : 'Arrangements enable the employee to perform religious duties';
  static String get hrWeeklyRestSubstitutionSave =>
      _ar ? 'حفظ التوثيق' : 'Save record';
  static String get hrWeeklyRestSubstitutionSaved => _ar
      ? 'تم حفظ توثيق يوم الراحة البديل'
      : 'Substitute rest day evidence saved';
  static String get hrWeeklyRestSubstitutionEndAction =>
      _ar ? 'إنهاء السريان' : 'End effective period';
  static String get hrWeeklyRestSubstitutionEndConfirm => _ar
      ? 'إنهاء توثيق يوم الراحة البديل في التاريخ المحدد؟'
      : 'End this substitute rest-day record on the selected date?';
  static String get hrWeeklyRestSubstitutionEnded => _ar
      ? 'تم إنهاء سريان توثيق يوم الراحة البديل'
      : 'Substitute rest-day period ended';
  static String get hrWeeklyRestSubstitutionSaveFailed => _ar
      ? 'تعذر حفظ التوثيق. تحقق من نطاق الفرع ومستند الموظف وتواريخ الإشعار.'
      : 'Could not save the record. Check branch scope, employee evidence and notice dates.';
  static String hrWeeklyRestSubstitutionWeekday(int weekday) =>
      switch (weekday) {
        1 => _ar ? 'الاثنين' : 'Monday',
        2 => _ar ? 'الثلاثاء' : 'Tuesday',
        3 => _ar ? 'الأربعاء' : 'Wednesday',
        4 => _ar ? 'الخميس' : 'Thursday',
        6 => _ar ? 'السبت' : 'Saturday',
        7 => _ar ? 'الأحد' : 'Sunday',
        _ => _ar ? 'غير محدد' : 'Unspecified',
      };
  static String get hrActualBreakAuditTitle => _ar
      ? 'ملاحظات تحتاج مراجعة في الاستراحات الفعلية'
      : 'Actual break records need review';
  static String hrActualBreakAuditMessage(
    String employee,
    String date,
    String reason,
  ) => _ar
      ? '$employee · $date · $reason. هذه إشارة للمراجعة وليست حكماً نظامياً.'
      : '$employee · $date · $reason. This is a review flag, not a legal finding.';
  static String hrActualBreakReason(String code) => switch (code) {
    'presence_over_eleven_hours' =>
      _ar ? 'تجاوز التواجد ١١ ساعة' : 'Presence exceeded 11 hours',
    'presence_over_twelve_hours' =>
      _ar
          ? 'تجاوز التواجد ١٢ ساعة (سجل قديم)'
          : 'Presence exceeded 12 hours (legacy record)',
    'break_end_missing' =>
      _ar ? 'وقت نهاية الاستراحة غير مسجل' : 'Break end time is missing',
    'required_break_missing' =>
      _ar ? 'الاستراحة المطلوبة غير مسجلة' : 'Required break is not recorded',
    'required_break_under_thirty_minutes' =>
      _ar
          ? 'الاستراحة المسجلة أقل من ٣٠ دقيقة'
          : 'Recorded break is under 30 minutes',
    'continuous_work_exceeds_five_hours' =>
      _ar ? 'تجاوز العمل المتصل ٥ ساعات' : 'Continuous work exceeded 5 hours',
    'worker_freedom_unverified' =>
      _ar
          ? 'لم تسجل إفادة العامل عن حرية الاستراحة'
          : 'Worker freedom response was not recorded',
    'worker_reported_not_free' =>
      _ar
          ? 'أفاد العامل بأنه لم يكن حراً خلال الاستراحة'
          : 'Worker reported not being free during the break',
    _ => _ar ? 'سجل الاستراحة يحتاج مراجعة' : 'Break record needs review',
  };
  static String get hrActualWorkHoursAuditTitle =>
      _ar ? 'مراجعة ساعات الحضور المسجلة' : 'Review recorded attendance hours';
  static String hrActualWorkHoursAuditSummary(int count) => _ar
      ? 'تجاوزات مسجلة تحتاج مراجعة: ${localizeDigits('$count')}'
      : 'Recorded overages to review: $count';
  static String get hrActualWorkHoursPolicyMissing => _ar
      ? 'سجّل أساس ساعات العمل اليومي أو الأسبوعي في إعدادات الموارد البشرية لبدء هذه المراجعة.'
      : 'Set the daily or weekly work-hour basis in HR settings to run this review.';
  static String get hrActualWorkHoursScopeNote => _ar
      ? 'تعرض هذه المراجعة الساعات المسجلة المكتملة ضمن نطاق الفروع المتاح لك فقط. عدم ظهور تجاوز لا يثبت اكتمال السجلات أو الامتثال، والنتيجة ليست احتسابًا للعمل الإضافي أو مسير الرواتب.'
      : 'This review uses completed records only within your accessible branch scope. No listed overage does not prove records are complete or compliant; this is not an overtime or payroll calculation.';
  static String hrActualWorkHoursOverage(
    String employee,
    String date,
    int minutes,
    int limit,
    String basis,
  ) {
    final period = basis == 'weekly'
        ? (_ar ? 'الأسبوع' : 'week')
        : (_ar ? 'اليوم' : 'day');
    final recorded = (minutes / 60).toStringAsFixed(2);
    final allowed = (limit / 60).toStringAsFixed(0);
    return _ar
        ? '$employee · $period ابتداءً من $date · المسجل ${localizeDigits(recorded)} ساعة، والأساس ${localizeDigits(allowed)} ساعة. راجع سجل الحضور والسياسة والمستندات قبل أي إجراء.'
        : '$employee · $period starting $date · ${recorded}h recorded against the ${allowed}h basis. Review attendance, policy and evidence before taking action.';
  }

  static String get hrActualBreakSegmentsTitle =>
      _ar ? 'فترات الاستراحة الفعلية' : 'Actual break intervals';
  static String hrActualBreakCount(int count) => _ar
      ? '${localizeDigits('$count')} استراحة'
      : '${localizeDigits('$count')} break(s)';
  static String get hrActualBreakFreedomYes =>
      _ar ? 'العامل أفاد أنه كان حراً' : 'Worker reported being free';
  static String get hrActualBreakFreedomNo =>
      _ar ? 'العامل أفاد بأنه لم يكن حراً' : 'Worker reported not being free';
  static String get hrActualBreakFreedomUnknown => _ar
      ? 'لا توجد إفادة مسجلة عن حرية العامل'
      : 'No worker freedom response is recorded';
  static String get hrScheduleBreakPlanAutoHelp => _ar
      ? 'تُوزّع الاستراحات تلقائيًا بحيث لا تتجاوز أي فترة عمل متصل ٥ ساعات. كل استراحة مطلوبة لا تقل عن ٣٠ دقيقة، ويكون وقتها خارج سيطرة صاحب العمل ولا يُلزم العامل بالبقاء في الموقع.'
      : 'Breaks are placed automatically so no continuous work block exceeds 5 hours. Each required break is at least 30 minutes and is free time outside the employer’s control; the worker does not have to remain at the workplace.';
  static String get hrScheduleBreakPlanLabel =>
      _ar ? 'مواعيد الاستراحات' : 'Break times';
  static String hrScheduleBreakAt(String time, int duration) => _ar
      ? '$time لمدة ${localizeDigits('$duration')} دقيقة'
      : '$time for ${localizeDigits('$duration')} min';
  static String hrScheduleBreakPlan(List<String> items) => _ar
      ? 'الاستراحات المجدولة: ${items.join('، ')}'
      : 'Scheduled breaks: ${items.join(', ')}';
  static String get hrEditSchedule => _ar ? 'تعديل الوردية' : 'Edit shift';
  static String get hrPublishSchedule => _ar ? 'نشر' : 'Publish';
  static String get hrCancelSchedule => _ar ? 'إلغاء الوردية' : 'Cancel shift';
  static String get hrScheduleDraft => _ar ? 'مسودة' : 'Draft';
  static String get hrSchedulePublished => _ar ? 'منشورة' : 'Published';
  static String get hrScheduleCancelled => _ar ? 'ملغاة' : 'Cancelled';
  static String get hrScheduleNoRows =>
      _ar ? 'لا توجد ورديات لهذه الفترة.' : 'No shifts in this period.';
  static String get hrScheduleEmployeeSearchHint =>
      _ar ? 'ابحث باسم الموظف أو الفرع' : 'Search employee or branch';
  static String get hrScheduleNoEmployeeSearchResults => _ar
      ? 'لا يوجد موظف مطابق للبحث ضمن الفترة المحددة.'
      : 'No employee matches this search in the selected period.';
  static String hrScheduleEmployeeShiftCount(int count) =>
      _ar ? '$count وردية' : '$count shifts';
  static String hrScheduleEmployeeResultCount(int count) =>
      _ar ? '$count موظف في النتائج' : '$count employees in results';
  static String hrSchedulePageLabel(int page, int total) =>
      _ar ? 'صفحة $page من $total' : 'Page $page of $total';
  static String get hrSchedulePreviousPage => _ar ? 'السابق' : 'Previous';
  static String get hrScheduleNextPage => _ar ? 'التالي' : 'Next';
  static String hrScheduleShowRemainingShifts(int count) =>
      _ar ? 'عرض باقي الورديات ($count)' : 'Show remaining shifts ($count)';
  static String get hrScheduleShowFewerShifts => _ar ? 'عرض أقل' : 'Show fewer';
  static String get hrAllSchedules => _ar ? 'كل الحالات' : 'All statuses';
  static String get hrScheduleNoFilterRows => _ar
      ? 'لا توجد ورديات بهذه الحالة ضمن الفترة المحددة.'
      : 'No shifts with this status in the selected period.';
  static String get hrScheduleMetricTotal =>
      _ar ? 'إجمالي الورديات' : 'All shifts';
  static String hrScheduleDayCount(int count) =>
      _ar ? '$count وردية' : '$count shifts';
  static String get hrScheduleEmployeePickerRequired => _ar
      ? 'تحتاج صلاحية عرض ملفات الموظفين لاختيار موظف وإسناد الوردية.'
      : 'Employee file access is required to assign a shift.';
  static String get hrScheduleRange => _ar ? 'فترة الجدول' : 'Schedule range';
  static String get hrScheduleInvalidRange => _ar
      ? 'الفترة غير صالحة أو تتجاوز ٦٣ يومًا.'
      : 'Invalid range; schedules are limited to 63 days.';
  static String get hrScheduleSaved => _ar ? 'تم حفظ الوردية.' : 'Shift saved.';
  static String get hrBreakInvalid =>
      _ar ? 'مدة الاستراحة غير صالحة.' : 'Invalid break length.';
  static String get hrScheduleInvalidTimes => _ar
      ? 'وقت نهاية الوردية يجب أن يكون بعد بدايتها.'
      : 'Shift end must be after its start.';
  static String get hrLeaveRequests => _ar ? 'الإجازات' : 'Leave';
  static String get hrPayroll => _ar ? 'مسير الرواتب' : 'Payroll';
  static String get hrDashboard =>
      _ar ? 'لوحة الموارد البشرية' : 'HR dashboard';
  static String get hrReports => _ar ? 'تقارير الموارد البشرية' : 'HR reports';
  static String get hrDashboardSubtitle => _ar
      ? 'مؤشرات الموارد البشرية والمهام المعلقة ضمن صلاحياتك.'
      : 'HR metrics and pending work within your permissions.';
  static String get hrDashboardOpenRelated =>
      _ar ? 'فتح الوجهة المرتبطة' : 'Open related destination';
  static String get hrPeopleOverview =>
      _ar ? 'ملخص الموظفين' : 'People overview';
  static String get hrPeopleStatusChartSubtitle => _ar
      ? 'توزيع الموظفين حسب الحالة الوظيفية.'
      : 'Employees grouped by employment status.';
  static String get hrAttendanceOverview =>
      _ar ? 'ملخص الحضور اليوم' : 'Today’s attendance';
  static String get hrAttendanceChartSubtitle => _ar
      ? 'مقارنة أعداد الحضور والورديات لهذا اليوم.'
      : 'Compare today’s attendance and shift counts.';
  static String get hrPendingOverview => _ar ? 'مهام معلقة' : 'Pending work';
  static String get hrPendingChartSubtitle => _ar
      ? 'الأعداد الحالية للطلبات والسجلات التي تحتاج إلى مراجعة.'
      : 'Current counts of requests and records that need review.';
  static String get hrFinanceOverview =>
      _ar ? 'الملخص المالي' : 'Finance overview';
  static String get hrAttendanceOverviewSubtitle => _ar
      ? 'راجع سجلات الدوام وطلبات التصحيح، وأرسل تسجيلًا يدويًا للمراجعة عند الحاجة.'
      : 'Review attendance sessions and correction requests, and submit a manual entry for review when needed.';
  static String get hrDashboardBranchHint => _ar
      ? 'اختر الفرع لعرض مؤشرات فريقه.'
      : 'Choose a branch to view its team metrics.';
  static String get hrAttendanceFilters =>
      _ar ? 'الفترة والفرع' : 'Period and branch';
  static String get hrAttendanceFiltersHelp => _ar
      ? 'تُطبق هذه الخيارات على السجلات فقط. تعرض الصفحة آخر ٧ أيام عند فتحها.'
      : 'These filters apply to sessions only. The page opens on the latest seven days.';
  static String get hrAttendanceEntryServiceUnavailable => _ar
      ? 'التسجيل اليدوي غير مفعّل في قاعدة البيانات الحالية. ما زال عرض السجلات ومراجعة الطلبات متاحين.'
      : 'Manual attendance entry is not enabled in the current database. Viewing sessions and reviewing requests are still available.';
  static String get hrAttendanceEntryStaffLoadFailed => _ar
      ? 'تعذر تحميل الموظفين لإضافة سجل يدوي. حدّث الصفحة وحاول مرة أخرى.'
      : 'Could not load employees for a manual record. Refresh the page and try again.';
  static String get hrAttendanceEntryTitle =>
      _ar ? 'تسجيل حضور يدوي' : 'Add attendance';
  static String get hrAttendanceEntryHelp => _ar
      ? 'أدخل الموظف والفرع والوردية والسبب. تُفسر الأوقات حسب المنطقة الزمنية المعتمدة للمنشأة. سيصل الطلب للمراجعة، ولن يتغير سجل الحضور قبل الاعتماد.'
      : 'Enter the employee, branch, shift times, and reason. Times use the business time zone. The request goes to review; attendance changes only after approval.';
  static String get hrAttendanceEntryTime =>
      _ar ? 'تاريخ ووقت الوردية' : 'Shift date and time';
  static String get hrAttendanceNewRecord =>
      _ar ? 'إضافة سجل جديد' : 'New record';
  static String get hrAttendanceEntryOvernightHint => _ar
      ? 'وقت الانصراف اختياري. اتركه فارغًا لوردية مفتوحة؛ وإذا كان الانصراف بعد منتصف الليل اختر وقتًا أسبق من الحضور.'
      : 'Clock-out is optional. Leave it blank for an open shift; for a shift ending after midnight, choose a clock-out time earlier than clock-in.';
  static String get hrAttendanceEntryReasonHint => _ar
      ? 'مثال: تعذر تسجيل الموظف للحضور من التطبيق.'
      : 'For example: the employee could not clock in from the app.';
  static String get hrAttendanceEntryReasonRequired => _ar
      ? 'اكتب سبب إضافة سجل الحضور.'
      : 'Enter a reason for adding this attendance record.';
  static String get hrAttendanceEntryBranchRequired =>
      _ar ? 'اختر فرعًا للموظف.' : 'Choose one of the employee’s branches.';
  static String get hrAttendanceEntryClockInRequired =>
      _ar ? 'اختر وقت تسجيل الحضور.' : 'Choose a clock-in time.';
  static String get hrAttendanceEntryFailed => _ar
      ? 'تعذر إرسال طلب الحضور. راجع البيانات وحاول مرة أخرى.'
      : 'Could not submit the attendance request. Check the details and try again.';
  static String get hrAttendanceEntryRequested => _ar
      ? 'تم إرسال سجل الحضور إلى قائمة المراجعة.'
      : 'Attendance entry sent to the review queue.';
  static String get hrAttendanceEntrySubmit =>
      _ar ? 'إرسال للمراجعة' : 'Send for review';
  static String get hrAttendanceEntrySubmitting =>
      _ar ? 'جارٍ الإرسال' : 'Sending';
  static String get hrAttendanceEntryOptional => _ar ? 'اختياري' : 'optional';
  static String get hrAttendanceEntryChooseTime =>
      _ar ? 'اختر الوقت' : 'choose time';
  static String get hrAttendanceNoStaffAvailable => _ar
      ? 'لا يوجد موظفون وفروع متاحون ضمن نطاق صلاحيتك لإضافة حضور.'
      : 'No employees and branches are available in your attendance scope.';
  static String get hrLateSessions => _ar ? 'حالات تأخير' : 'Late arrivals';
  static String get hrAttendanceClosed => _ar ? 'انتهى الدوام' : 'Completed';
  static String get hrTotalEmployees =>
      _ar ? 'إجمالي الموظفين' : 'Total employees';
  static String get hrActiveEmployees => _ar ? 'على رأس العمل' : 'Active';
  static String get hrProbationEmployees => _ar ? 'فترة التجربة' : 'Probation';
  static String get hrOnLeaveEmployees => _ar ? 'في إجازة' : 'On leave';
  static String get hrTerminatedEmployees =>
      _ar ? 'منتهية خدمتهم' : 'Terminated';
  static String get hrScheduledToday =>
      _ar ? 'مجدولون اليوم' : 'Scheduled today';
  static String get hrPresentToday => _ar ? 'حضروا اليوم' : 'Present today';
  static String get hrOpenAttendance =>
      _ar ? 'سجلات دوام مفتوحة' : 'Open sessions';
  static String get hrLateToday => _ar ? 'متأخرون اليوم' : 'Late today';
  static String get hrPendingLeave =>
      _ar ? 'طلبات إجازة معلقة' : 'Pending leave';
  static String get hrPendingCorrections =>
      _ar ? 'تصحيحات حضور معلقة' : 'Pending corrections';
  static String get hrWeeklyRestReviewsPending =>
      _ar ? 'مراجعات الراحة الأسبوعية' : 'Weekly rest reviews';
  static String get hrObligationsOverdue =>
      _ar ? 'التزامات متأخرة السداد' : 'Overdue obligations';
  static String get hrObligationsDueSoon =>
      _ar ? 'التزامات خلال 30 يومًا' : 'Obligations due within 30 days';
  static String get hrPendingAdvances => _ar ? 'سلف معلقة' : 'Pending advances';
  static String get hrPendingAdjustments =>
      _ar ? 'تسويات معلقة' : 'Pending adjustments';
  static String get hrPendingDiscrepancies =>
      _ar ? 'فروقات تحتاج مراجعة' : 'Discrepancies to review';
  static String get hrOutstandingAdvances =>
      _ar ? 'رصيد السلف القائم' : 'Outstanding advances';
  static String get hrOpenDiscrepancies =>
      _ar ? 'فروقات مفتوحة' : 'Open discrepancies';
  static String get hrOpenDiscrepancyAmount =>
      _ar ? 'قيمة الفروقات المفتوحة' : 'Open discrepancy amount';
  static String get hrPayrollCurrentPeriod =>
      _ar ? 'مسير الفترة الحالية' : 'Current payroll run';
  static String get hrNoPayrollRun =>
      _ar ? 'لم يُنشأ مسير للفترة الحالية' : 'No run for the current period';
  static String get hrPayrollPeriod => _ar ? 'الفترة' : 'Period';
  static String get hrPayrollStatus => _ar ? 'حالة المسير' : 'Run status';
  static String get hrPayrollStatements =>
      _ar ? 'عدد كشوف الرواتب' : 'Statements';
  static String get hrPayrollNetTotal => _ar ? 'صافي الرواتب' : 'Net payroll';
  static String get hrDashboardNoMetrics => _ar
      ? 'لا تتوفر مؤشرات للعرض بالصلاحيات الحالية.'
      : 'No metrics are available for your current permissions.';
  static String get hrFinance =>
      _ar ? 'السلف والتسويات' : 'Advances & adjustments';
  static String get hrOffboarding => _ar ? 'إنهاء الخدمة' : 'Offboarding';
  static String get hrSettings =>
      _ar ? 'إعدادات الموارد البشرية' : 'HR settings';
  static String get hrTalent =>
      _ar ? 'التوظيف والتجهيز' : 'Talent & onboarding';
  static String get hrTimeZone =>
      _ar ? 'المنطقة الزمنية' : 'Business time zone';
  static String get hrLateGrace =>
      _ar ? 'سماح التأخير (دقيقة)' : 'Late grace (minutes)';
  static String get hrLateMinuteRate =>
      _ar ? 'معدل خصم دقيقة التأخير' : 'Late minute rate';
  static String get hrEarlyMinuteRate =>
      _ar ? 'معدل خصم الانصراف المبكر' : 'Early leave rate';
  static String get hrAbsenceDayRate =>
      _ar ? 'معدل خصم يوم الغياب' : 'Absence day rate';
  static String get hrUnpaidLeaveRate =>
      _ar ? 'معدل الإجازة غير المدفوعة' : 'Unpaid leave day rate';
  static String get hrCashierDeductions => _ar
      ? 'السماح بخصومات فروقات الصندوق'
      : 'Allow cashier discrepancy deductions';
  static String get hrDeductionCap =>
      _ar ? 'الحد الأقصى للخصم من الراتب (%)' : 'Maximum salary deduction (%)';
  static String get hrSettingsSave => _ar ? 'حفظ الإعدادات' : 'Save settings';
  static String get hrSettingsSaved =>
      _ar ? 'تم حفظ إعدادات الموارد البشرية.' : 'HR settings saved.';
  static String get hrStandardWorkHourPolicy =>
      _ar ? 'معيار ساعات العمل الاعتيادي' : 'Standard work-hour basis';
  static String get hrStandardWorkHourPolicyHelp => _ar
      ? 'اختر المعيار المعتمد في لائحة المنشأة: يومي بحد أقصى 8 ساعات فعلية، أو أسبوعي بحد أقصى 48 ساعة. يلزم تسجيل المعيار قبل نشر الجداول. يمكن لمراجعة فردية موثقة حسب المادة 99 تغيير الحد اليومي لذلك الموظف فقط.'
      : 'Choose the basis adopted by the establishment: daily up to 8 actual hours, or weekly up to 48. Record the basis before publishing schedules. A documented employee-specific Article 99 review may change only that worker daily limit.';
  static String get hrWorkHourDaily =>
      _ar ? 'المعيار اليومي (8 ساعات)' : 'Daily basis (8 hours)';
  static String get hrWorkHourWeekly =>
      _ar ? 'المعيار الأسبوعي (48 ساعة)' : 'Weekly basis (48 hours)';
  static String get hrWorkHourPolicyReference =>
      _ar ? 'مرجع لائحة/سياسة المنشأة' : 'Establishment policy reference';
  static String get hrWorkHourPolicyEffectiveOn =>
      _ar ? 'تاريخ سريان المعيار' : 'Policy effective date';
  static String get hrWorkHourPolicySave =>
      _ar ? 'حفظ معيار ساعات العمل' : 'Save work-hour basis';
  static String get hrWorkHourPolicySaved => _ar
      ? 'تم حفظ معيار ساعات العمل. ستُرفض الجداول المنشورة التي تتجاوزه.'
      : 'Work-hour basis saved. Published schedules that exceed it will be rejected.';
  static String get hrWorkHourPolicyRequired => _ar
      ? 'اختر المعيار وأدخل مرجع السياسة.'
      : 'Choose a work-hour basis and enter its policy reference.';
  static String get hrArticle99RequiresDailyBasis => _ar
      ? 'يجب اختيار المعيار اليومي للمنشأة قبل تسجيل مراجعات المادة 99 الفردية.'
      : 'Choose the establishment daily basis before recording individual Article 99 reviews.';
  static String get hrAttendancePolicyHelp => _ar
      ? 'تؤثر المنطقة الزمنية وفترة السماح في مقارنة أوقات الدوام مع الجدول.'
      : 'The time zone and grace period control how clock times are compared with schedules.';
  static String get hrPayrollPolicy =>
      _ar ? 'مدخلات الرواتب' : 'Payroll inputs';
  static String get hrPayrollPolicyHelp => _ar
      ? 'تُستخدم المعدلات التالية في احتساب الرواتب حسب السياسة الحالية. اترك المعدل المخفي فارغًا للحفاظ على قيمته.'
      : 'These rates feed payroll under the current policy. Leave a protected rate blank to keep its current value.';
  static String get hrLeavePolicy => _ar ? 'سياسة الإجازات' : 'Leave policy';
  static String get hrLeavePolicyHelp => _ar
      ? 'معدل الإجازة غير المدفوعة هو مدخل حالي لاحتساب الرواتب.'
      : 'The unpaid leave rate is an existing input to payroll calculations.';
  static String get hrCashierPolicy =>
      _ar ? 'سياسة فروقات الصندوق' : 'Cashier discrepancy policy';
  static String get hrCashierPolicyHelp => _ar
      ? 'عند السماح بالخصم، يجب أن يكون الحد الأقصى أكبر من صفر. تبقى الموافقة والسجل التدقيقي مطلوبين.'
      : 'When deductions are enabled, the cap must be above zero. Review approval and audit recording remain required.';
  static String get hrBusinessTimeZoneHelp => _ar
      ? 'مثال: Asia/Riyadh. يتحقق الخادم من اسم المنطقة الزمنية عند الحفظ.'
      : 'Example: Asia/Riyadh. The server validates the time-zone name when you save.';
  static String get hrRateUnitHelp => _ar
      ? 'اترك الحقل فارغًا إذا لم تظهر القيمة؛ سيحافظ الحفظ على القيمة الحالية.'
      : 'If the value is hidden, leave this field blank to preserve the current setting.';
  static String get hrHiddenPolicyKeep => _ar
      ? 'اتركه فارغًا للإبقاء على القيمة الحالية؛ عرض القيمة يتطلب صلاحية مالية.'
      : 'Leave blank to keep the current value; viewing it requires a finance permission.';
  static String get hrProrationPolicy => _ar
      ? 'سياسة تقسيط الراتب للفترات الجزئية'
      : 'Partial-period payroll policy';
  static String get hrProrationPolicyHelp => _ar
      ? 'اختر طريقة التقسيط وحدد شهر السريان وأرفق مرجعًا معتمدًا من الشركة. تحفظ السياسة كمسودة ولا تدخل الحساب حتى يوافق عليها مسؤول آخر.'
      : 'Choose a proration method, effective month, and an approved company source. The rule stays a draft until another authorized manager approves it.';
  static String get hrProrationMethod =>
      _ar ? 'طريقة التقسيط' : 'Proration method';
  static String get hrProrationCalendarDays =>
      _ar ? 'أيام التقويم في الشهر' : 'Calendar days in month';
  static String get hrProrationFixed30 =>
      _ar ? 'شهر ثابت من 30 يومًا' : 'Fixed 30-day month';
  static String get hrPolicyEffectiveFrom => _ar ? 'يسري من' : 'Effective from';
  static String get hrPolicyEffectiveTo =>
      _ar ? 'يسري حتى' : 'Effective through';
  static String get hrPolicyNoEndDate =>
      _ar ? 'دون تاريخ انتهاء' : 'No end date';
  static String get hrPolicyClearEndDate =>
      _ar ? 'إزالة تاريخ الانتهاء' : 'Clear end date';
  static String get hrPolicySourceReference =>
      _ar ? 'مرجع سياسة الشركة' : 'Company policy source';
  static String get hrPolicySourceHelp => _ar
      ? 'أدخل رقم وثيقة داخلية أو مرجعًا موثقًا. لا تفعّل قاعدة قانونية غير معتمدة.'
      : 'Enter an internal policy document or documented source. Do not activate an unapproved legal rule.';
  static String get hrPolicySourceRequired =>
      _ar ? 'مرجع السياسة مطلوب.' : 'A policy source reference is required.';
  static String get hrPolicyNote => _ar ? 'ملاحظة' : 'Note';
  static String get hrPolicySaveDraft =>
      _ar ? 'حفظ كمسودة للمراجعة' : 'Save draft for review';
  static String get hrPolicyDraftSaved =>
      _ar ? 'حُفظت مسودة السياسة.' : 'Policy draft saved.';
  static String get hrPolicyHistory =>
      _ar ? 'سجل إصدارات السياسة' : 'Policy version history';
  static String get hrPolicyHistoryEmpty => _ar
      ? 'لا توجد إصدارات حتى الآن. لن تُطبق طريقة تقسيط قبل اعتمادها.'
      : 'There are no policy versions yet. No proration method will apply until one is approved.';
  static String get hrPolicyHistoryUnavailable => _ar
      ? 'تعذر تحميل سجل السياسة. تحقق من اتصال الخادم وصلاحية الإعدادات.'
      : 'Policy history could not load. Check the server connection and settings permission.';
  static String get hrPolicyVersion => _ar ? 'الإصدار' : 'Version';
  static String get hrPolicyDraft => _ar ? 'مسودة' : 'Draft';
  static String get hrPolicyApprovedStatus => _ar ? 'معتمد' : 'Approved';
  static String get hrPolicyPreparedBy => _ar ? 'أعدها' : 'Prepared by';
  static String get hrPolicyApprovedBy => _ar ? 'اعتمدها' : 'Approved by';
  static String get hrPolicyApprove =>
      _ar ? 'اعتماد الإصدار' : 'Approve version';
  static String get hrPolicyApproved =>
      _ar ? 'تم اعتماد السياسة.' : 'Policy approved.';
  static String get hrPolicyMakerCannotApprove => _ar
      ? 'تتطلب المسودة اعتماد مسؤول آخر غير مُعدّها.'
      : 'A different manager must approve this draft.';
  static String get hrCompensation => _ar ? 'التعويضات' : 'Compensation';
  static String get hrObligations =>
      _ar ? 'التزامات الموظفين' : 'Employee obligations';
  static String get hrEmployeeCosts =>
      _ar ? 'تكلفة الموظفين' : 'Employee costs';
  static String get hrHousing => _ar ? 'سكن الموظفين' : 'Employee housing';
  static String get hrCompensationSubtitle => _ar
      ? 'إدارة الرواتب والبدلات بتاريخ سريان مع الاحتفاظ بسجل التغييرات.'
      : 'Manage effective-dated salary and allowances while preserving history.';
  static String get hrChooseEmployee => _ar ? 'اختر الموظف' : 'Choose employee';
  static String get hrCurrentCompensation =>
      _ar ? 'التعويض الحالي' : 'Current compensation';
  static String get hrCompensationHistory =>
      _ar ? 'سجل التعويضات' : 'Compensation history';
  static String get hrBasicSalary => _ar ? 'الراتب الأساسي' : 'Basic salary';
  static String get hrHousingAllowance =>
      _ar ? 'بدل السكن' : 'Housing allowance';
  static String get hrTransportAllowance =>
      _ar ? 'بدل النقل' : 'Transport allowance';
  static String get hrOtherAllowance => _ar ? 'بدلات أخرى' : 'Other allowance';
  static String get hrEffectiveFrom => _ar ? 'ساري من' : 'Effective from';
  static String get hrCurrency => _ar ? 'العملة' : 'Currency';
  static String get hrCompensationNote => _ar ? 'سبب التغيير' : 'Change reason';
  static String get hrSaveCompensation => _ar ? 'حفظ التغيير' : 'Save change';
  static String get hrCompensationSaved => _ar
      ? 'تم حفظ التغيير مع الاحتفاظ بالسجل.'
      : 'Compensation saved with history preserved.';
  static String get hrNoCompensation =>
      _ar ? 'لا توجد بيانات تعويضات.' : 'No compensation records.';
  static String get hrEmployeeRequired =>
      _ar ? 'اختر موظفًا أولًا.' : 'Choose an employee first.';
  static String get hrAmountInvalid => _ar
      ? 'أدخل مبلغًا صحيحًا غير سالب.'
      : 'Enter a valid non-negative amount.';
  static String get hrEffectiveDateDuplicateOrBackdated => _ar
      ? 'تاريخ السريان لا يجوز أن يتعارض مع سجل سابق.'
      : 'The effective date conflicts with an existing record.';
  static String get hrAttendanceSessions =>
      _ar ? 'سجلات الحضور' : 'Attendance sessions';
  static String get hrAttendanceCorrections =>
      _ar ? 'طلبات التصحيح والإضافة' : 'Corrections and additions';
  static String get hrFromDate => _ar ? 'من تاريخ' : 'From date';
  static String get hrToDate => _ar ? 'إلى تاريخ' : 'To date';
  static String get hrAllBranches =>
      _ar ? 'كل الفروع المسموح بها' : 'All allowed branches';
  static String get hrEmployeeName => _ar ? 'الموظف' : 'Employee';
  static String get hrBranch => _ar ? 'الفرع' : 'Branch';
  static String get hrBranches => _ar ? 'الفروع' : 'Branches';
  static String get hrClockIn => _ar ? 'تسجيل الحضور' : 'Clock in';
  static String get hrClockOut => _ar ? 'تسجيل الانصراف' : 'Clock out';
  static String get hrSelfService => _ar ? 'خدماتي الوظيفية' : 'My HR';
  static String get hrSelfServiceHelp => _ar
      ? 'تابع وردياتك المنشورة، وقدّم طلبات الإجازة، وسجّل حضورك وانصرافك من مكان واحد.'
      : 'View published shifts, request leave, and manage attendance from one place.';
  static String get hrSelfOvertimeConsentTitle => _ar
      ? 'موافقتك على ساعات إضافية تتجاوز السقف السنوي'
      : 'Your annual overtime consent';
  static String hrSelfOvertimeConsentBalance(
    String year,
    String used,
    String remaining,
  ) => _ar
      ? 'ساعاتك المسجلة في $year: $used من 720، والمتبقي $remaining ساعة.'
      : 'Your recorded hours in $year: $used of 720; $remaining hours remain.';
  static String get hrSelfOvertimeConsentExplanation => _ar
      ? 'يمكنك الموافقة على تكليفات قد تجعل مجموع الإضافي السنوي يتجاوز 720 ساعة. تبقى أجور الساعات المستحقة واجبة، ويظل التكليف خاضعًا للحدود النظامية الأخرى. يمكنك سحب الموافقة للساعات المستقبلية.'
      : 'You may consent to assignments that could take your annual overtime above 720 hours. Earned overtime pay remains due and other statutory limits still apply. You can withdraw consent for future hours.';
  static String get hrSelfOvertimeConsentAccepted => _ar
      ? 'وافقت على احتمال تجاوز 720 ساعة إضافية خلال هذه السنة.'
      : 'You consented to the possibility of exceeding 720 overtime hours this year.';
  static String get hrSelfOvertimeConsentAccept => _ar
      ? 'أوافق على تجاوز السقف عند الحاجة'
      : 'I consent to exceed the default if needed';
  static String get hrSelfOvertimeConsentRevoke => _ar
      ? 'سحب الموافقة للساعات القادمة'
      : 'Withdraw consent for future hours';
  static String get hrSelfOvertimeConsentConfirmTitle =>
      _ar ? 'تأكيد موافقة العمل الإضافي' : 'Confirm overtime consent';
  static String get hrSelfOvertimeConsentConfirm => _ar
      ? 'هل تؤكد موافقتك على تكليفات قد تتجاوز مجموع 720 ساعة إضافية خلال السنة الحالية؟ سيُحفظ وقت موافقتك من حسابك. يمكنك سحبها للساعات المستقبلية، ولا يلغي ذلك ساعات عمل أو أجورًا مستحقة سابقًا.'
      : 'Do you consent to assignments that may take your total above 720 overtime hours this year? The system will record your account and the time. You may withdraw for future hours; withdrawal does not erase prior work or wages owed.';
  static String get hrSelfOvertimeConsentRevokeConfirm => _ar
      ? 'سيمنع سحب الموافقة استخدام موافقتك للتكليفات المستقبلية فوق السقف. لن يمس ذلك الساعات المسجلة أو الأجور المستحقة سابقًا.'
      : 'Withdrawal prevents this consent from authorizing future assignments above the default. It does not change recorded hours or wages already owed.';
  static String get hrSelfOvertimeConsentError => _ar
      ? 'تعذر حفظ موافقتك. أعد المحاولة.'
      : 'Could not save your overtime consent. Try again.';
  static String get hrSelfOvertimeConsentLoadError => _ar
      ? 'تعذر تحميل حالة الموافقة السنوية.'
      : 'Could not load your annual consent status.';
  static String get hrSelfOvertimeAssignmentsTitle =>
      _ar ? 'تكليفات العمل الإضافي' : 'Overtime assignments';
  static String get hrSelfOvertimeAssignmentsHelp => _ar
      ? 'تظهر هنا التكليفات الإلكترونية الموجّهة إليك مع يوم العمل وعدد الساعات.'
      : 'Electronic assignments addressed to you appear here with the work date and hours.';
  static String get hrSelfOvertimeAssignmentsEmpty => _ar
      ? 'لا توجد تكليفات عمل إضافي مسجلة لك.'
      : 'You have no recorded overtime assignments.';
  static String get hrSelfOvertimeAssignmentReceived =>
      _ar ? 'تم تأكيد الاستلام' : 'Receipt confirmed';
  static String get hrSelfOvertimeAssignmentDate =>
      _ar ? 'يوم التكليف' : 'Assignment date';
  static String get hrSelfOvertimeAssignmentHours =>
      _ar ? 'الساعات المحددة' : 'Assigned hours';
  static String get hrSelfOvertimeAssignmentReason =>
      _ar ? 'سبب التكليف' : 'Assignment reason';
  static String get hrSelfOvertimeAssignmentAcknowledge =>
      _ar ? 'تأكيد الاستلام' : 'Confirm receipt';
  static String get hrSelfOvertimeAssignmentReceiptHelp => _ar
      ? 'تأكيد الاستلام يثبت وصول التكليف إلى حسابك فقط، ولا يُعد موافقة على الساعات أو تنازلًا عن أي حق.'
      : 'Receipt only confirms that the assignment reached your account. It is not consent to the hours or a waiver of any right.';
  static String get hrSelfOvertimeAssignmentError => _ar
      ? 'تعذر تأكيد استلام التكليف. أعد المحاولة.'
      : 'Could not confirm assignment receipt. Try again.';
  static String get hrOvertimeAssignmentAction =>
      _ar ? 'إصدار تكليف عمل إضافي' : 'Issue overtime assignment';
  static String get hrOvertimeAssignmentTitle =>
      _ar ? 'تكليف عمل إضافي للعامل' : 'Assign overtime to an employee';
  static String get hrOvertimeAssignmentHelp => _ar
      ? 'يُرسل هذا التكليف إلكترونيًا إلى خدمات العامل ويحدد يوم العمل والساعات. تأكيد الاستلام لا يعني الموافقة على الساعات.'
      : 'This electronic assignment appears in the employee’s HR self-service with its work date and hours. Receipt does not mean consent to the hours.';
  static String get hrOvertimeAssignmentHours =>
      _ar ? 'الساعات الإضافية المحددة' : 'Assigned overtime hours';
  static String get hrOvertimeAssignmentReason =>
      _ar ? 'سبب التكليف' : 'Assignment reason';
  static String get hrOvertimeAssignmentSaved => _ar
      ? 'صدر التكليف وأصبح متاحًا للعامل'
      : 'Assignment issued to the employee';
  static String get hrOvertimeAssignmentSaveFailed => _ar
      ? 'تعذر إصدار التكليف. تحقق من صلاحية إدارة الجداول ونطاق الفرع.'
      : 'Could not issue the assignment. Check schedule-management permission and branch scope.';
  static String get hrSelfCurrentStatus =>
      _ar ? 'حالة دوامك الآن' : 'Your current work status';
  static String get hrSelfAttendanceHistory =>
      _ar ? 'سجل الحضور' : 'Attendance history';
  static String get hrSelfHowItWorks =>
      _ar ? 'طريقة الاستخدام' : 'How it works';
  static String get hrSelfChooseBranch =>
      _ar ? 'اختر فرع تسجيل الحضور' : 'Choose your clock-in branch';
  static String get hrSelfNoBranchAvailable => _ar
      ? 'لا يوجد فرع متاح ضمن صلاحيات حسابك. اطلب من المسؤول ضبط نطاق الفروع.'
      : 'No branch is available in your access scope. Ask an administrator to set your branch access.';
  static String get hrSelfNotClockedIn =>
      _ar ? 'لم تسجل الحضور بعد' : 'You have not clocked in';
  static String get hrSelfWorking => _ar ? 'على رأس العمل' : 'Working';
  static String get hrSelfOnBreak => _ar ? 'في استراحة' : 'On break';
  static String get hrSelfStartBreak => _ar ? 'بدء الاستراحة' : 'Start break';
  static String get hrSelfEndBreak => _ar ? 'إنهاء الاستراحة' : 'End break';
  static String get hrSelfClockOutConfirm => _ar
      ? 'سيُسجّل النظام وقت الانصراف الآن. هل تريد المتابعة؟'
      : 'The server will record your clock-out time now. Continue?';
  static String get hrSelfClockInSaved =>
      _ar ? 'تم تسجيل حضورك.' : 'Your clock-in was recorded.';
  static String get hrSelfClockOutSaved =>
      _ar ? 'تم تسجيل انصرافك.' : 'Your clock-out was recorded.';
  static String get hrSelfBreakStarted =>
      _ar ? 'بدأت الاستراحة.' : 'Your break has started.';
  static String get hrSelfBreakEnded =>
      _ar ? 'انتهت الاستراحة.' : 'Your break has ended.';
  static String get hrSelfBreakFreedomTitle =>
      _ar ? 'كيف كانت الاستراحة؟' : 'How was your break?';
  static String get hrSelfBreakFreedomPrompt => _ar
      ? 'سجّل تجربتك الفعلية: هل كنت حراً في استخدام وقت الاستراحة لنفسك دون تكليف بعمل؟ تُحفظ إجابتك مع وقت التسجيل للمراجعة.'
      : 'Record your actual experience: were you free to use the break for yourself without being directed to work? Your response is saved with its timestamp for review.';
  static String get hrSelfBreakFreedomYes =>
      _ar ? 'نعم، كنت حراً' : 'Yes, I was free';
  static String get hrSelfBreakFreedomNo =>
      _ar ? 'لا، لم أكن حراً' : 'No, I was not free';
  static String hrSelfBreakSegment(int number, String start, String end) => _ar
      ? 'الاستراحة ${localizeDigits('$number')}: $start — $end'
      : 'Break ${localizeDigits('$number')}: $start — $end';
  static String get hrSelfBreakFreedomNotRecorded => _ar
      ? 'لم تسجل إجابة العامل عن حرية الاستراحة'
      : 'Worker freedom response was not recorded';
  static String get hrSelfBreakFreedomReportedNo => _ar
      ? 'أفاد العامل بأنه لم يكن حراً خلال الاستراحة'
      : 'Worker reported not being free during the break';
  static String get hrSelfBreakOpen => _ar ? 'مستمرة' : 'In progress';
  static String get hrSelfStepChooseBranch => _ar
      ? 'اختر الفرع ثم اضغط تسجيل الحضور.'
      : 'Choose a branch, then tap Clock in.';
  static String get hrSelfStepManageBreaks => _ar
      ? 'ابدأ الاستراحة وأنهِها من نفس الصفحة.'
      : 'Start and end your break from this page.';
  static String get hrSelfStepClockOut => _ar
      ? 'اضغط تسجيل الانصراف عند انتهاء دوامك.'
      : 'Tap Clock out when your shift ends.';
  static String get hrSelfLeave => _ar ? 'إجازاتي' : 'My leave';
  static String get hrSelfRequests => _ar ? 'طلباتي' : 'Requests';
  static String get hrSelfAttendance => _ar ? 'حضوري' : 'My attendance';
  static String get hrSelfPayslips => _ar ? 'كشوف رواتبي' : 'My payslips';
  static String get hrSelfOvertime => _ar ? 'الإضافي' : 'Overtime';
  static String get hrSelfSchedules => _ar ? 'جدولي' : 'My schedule';
  static String get hrSelfEmployment => _ar ? 'عملي' : 'My work';
  static String get hrSelfContracts => _ar ? 'العقود' : 'Contracts';
  static String get hrSelfAssets => _ar ? 'العهد' : 'Assigned assets';
  static String get hrSelfDocuments => _ar ? 'وثائقي' : 'My documents';
  static String get hrSelfOrganization =>
      _ar ? 'المسمى والقسم' : 'Role and department';
  static String get hrSelfContactDetails =>
      _ar ? 'بيانات التواصل' : 'Contact details';
  static String get hrSelfPhone => _ar ? 'رقم الهاتف' : 'Phone number';
  static String get hrSelfEmergencyName =>
      _ar ? 'اسم جهة اتصال الطوارئ' : 'Emergency contact name';
  static String get hrSelfEmergencyPhone =>
      _ar ? 'هاتف جهة اتصال الطوارئ' : 'Emergency contact phone';
  static String get hrSelfEditContact =>
      _ar ? 'تعديل بيانات التواصل' : 'Edit contact details';
  static String get hrSelfContactSaved =>
      _ar ? 'تم تحديث بيانات التواصل' : 'Contact details updated';
  static String get hrSelfInvalidPhone => _ar
      ? 'أدخل رقماً صحيحاً أو اترك الحقل فارغاً'
      : 'Enter a valid phone number or leave it blank';
  static String get hrSelfNameTooLong => _ar
      ? 'يجب ألا يتجاوز الاسم ١٢٠ حرفاً'
      : 'Name must be 120 characters or fewer';
  static String get hrSelfSaveFailed => _ar
      ? 'تعذر حفظ التغييرات. حاول مرة أخرى.'
      : 'Could not save changes. Try again.';
  static String get hrSelfCurrent => _ar ? 'حتى الآن' : 'Present';
  static String get hrSelfRevisions =>
      _ar ? 'تعديلات سابقة' : 'Prior revisions';
  static String get hrSelfOpenDocument => _ar ? 'فتح المستند' : 'Open document';
  static String get hrSelfNoWorkRecords => _ar
      ? 'لا توجد بيانات وظيفية مسجلة بعد'
      : 'No employment records available yet';
  static String get hrSelfDocumentError =>
      _ar ? 'تعذر فتح المستند الخاص.' : 'Could not open the private document.';
  static String get hrSelfNoSchedules =>
      _ar ? 'لا توجد ورديات منشورة قادمة' : 'No upcoming published shifts';
  static String get hrSelfScheduleHelp => _ar
      ? 'تعرض هذه القائمة وردياتك المنشورة خلال الثلاثين يومًا القادمة.'
      : 'Your published shifts for the next 30 days appear here.';
  static String get hrSelfShiftStatus => _ar ? 'حالة الوردية' : 'Shift status';
  static String get hrSelfLeaveHelp => _ar
      ? 'قدّم طلب الإجازة هنا وتابع حالته بعد مراجعة الموارد البشرية.'
      : 'Request leave here and follow its status after HR review.';
  static String get hrSelfRequestLeave => _ar ? 'طلب إجازة' : 'Request leave';
  static String get hrSelfLeaveType => _ar ? 'نوع الإجازة' : 'Leave type';
  static String get hrSelfStartDate => _ar ? 'من تاريخ' : 'Start date';
  static String get hrSelfEndDate => _ar ? 'إلى تاريخ' : 'End date';
  static String get hrSelfReason =>
      _ar ? 'السبب (اختياري)' : 'Reason (optional)';
  static String get hrSelfDocumentUploadUnavailable => _ar
      ? 'يتطلب هذا النوع رفع مستند خاص. الرفع الآمن غير متاح هنا؛ تواصل مع الموارد البشرية.'
      : 'This leave type requires a private document upload. Secure upload is unavailable here; contact HR.';
  static String get hrSelfAttachDocument => _ar
      ? 'إرفاق مستند داعم (PDF أو صورة)'
      : 'Attach supporting document (PDF or image)';
  static String get hrSelfDocumentAttached =>
      _ar ? 'تم إرفاق المستند الخاص' : 'Private document attached';
  static String get hrSelfSubmit => _ar ? 'إرسال الطلب' : 'Submit request';
  static String get hrSelfLeaveSubmitted =>
      _ar ? 'تم إرسال طلب الإجازة للمراجعة.' : 'Leave request sent for review.';
  static String get hrSelfLeaveCancelled =>
      _ar ? 'تم إلغاء طلب الإجازة.' : 'Leave request cancelled.';
  static String get hrSelfCancel => _ar ? 'إلغاء الطلب' : 'Cancel request';
  static String get hrSelfCancelConfirm => _ar
      ? 'هل تريد إلغاء طلب الإجازة؟ ستُطبق قواعد الأهلية الحالية.'
      : 'Cancel this leave request? Existing eligibility rules will be applied.';
  static String get hrSelfNoRequests =>
      _ar ? 'لا توجد طلبات إجازة' : 'No leave requests yet';
  static String get hrSelfNoLeaveTypes => _ar
      ? 'لا توجد أنواع إجازة مفعّلة حاليًا. تواصل مع الموارد البشرية.'
      : 'No active leave types are available. Contact HR.';
  static String get hrSelfDays => _ar ? 'يوم' : 'days';
  static String get hrSelfNoLeaveBalances =>
      _ar ? 'لا توجد أرصدة إجازات مفعّلة' : 'No tracked leave balances';
  static String get hrSelfDaysRemaining => _ar ? 'يوم متبقٍ' : 'days remaining';
  static String get hrSelfBalanceNotConfigured => _ar
      ? 'لم يتم إعداد الرصيد لهذه السنة'
      : 'Balance not configured for this year';
  static String get hrSelfNoAttendance => _ar
      ? 'لا توجد سجلات حضور في الفترة الحالية'
      : 'No attendance records in this period';
  static String get hrSelfNoPayslips =>
      _ar ? 'لا توجد كشوف رواتب معتمدة بعد' : 'No approved payslips yet';
  static String get hrSelfWorkedHours =>
      _ar ? 'الساعات الفعلية' : 'Actual hours';
  static String get hrSelfScheduledHours =>
      _ar ? 'الساعات المجدولة' : 'Scheduled hours';
  static String get hrSelfLateness => _ar ? 'دقائق التأخير' : 'Late minutes';
  static String get hrSelfClockOpen =>
      _ar ? 'لم يتم تسجيل الانصراف' : 'Clock-out missing';
  static String get hrSelfRequestCorrection =>
      _ar ? 'طلب تصحيح' : 'Request correction';
  static String get hrSelfCorrectionHistory =>
      _ar ? 'طلبات تصحيح الحضور' : 'Attendance correction requests';
  static String get hrSelfRequestHistory =>
      _ar ? 'سجل الطلبات' : 'Request history';
  static String get hrSelfRequestHistoryHelp => _ar
      ? 'تابع طلبات الإجازة وتصحيح الحضور وحالات مراجعتها.'
      : 'Follow your leave and attendance correction requests and their review status.';
  static String get hrSelfNoRequestHistory =>
      _ar ? 'لا توجد طلبات حتى الآن' : 'No requests yet';
  static String get hrSelfRequestHistoryError =>
      _ar ? 'تعذر تحميل سجل الطلبات.' : 'Could not load request history.';
  static String get hrSelfDamageDeductions =>
      _ar ? 'خصومات العهدة' : 'Custody damage deductions';
  static String get hrSelfDamageAppeal =>
      _ar ? 'تقديم اعتراض داخلي' : 'Request internal review';
  static String get hrSelfDamageAppealHelp => _ar
      ? 'يمكنك تسجيل اعتراضك هنا ليوقف الخصم من المسيرات المستقبلية لحين المراجعة. الاعتراض داخل التطبيق لا يرفع دعوى للمحكمة العمالية. مهلة التظلم النظامية 15 يوم عمل من تاريخ إبلاغك؛ تحقق من التقويم الرسمي.'
      : 'Record a concern here to hold future payroll deductions while it is reviewed. This in-app request does not file a Labor Court case. The statutory grievance deadline is 15 working days from notice; check the official calendar.';
  static String get hrSelfDamageAppealReason =>
      _ar ? 'سبب الاعتراض' : 'Reason for the appeal';
  static String get hrSelfDamageAppealPending =>
      _ar ? 'بانتظار مراجعة مستقلة' : 'Awaiting independent review';
  static String get hrSelfDamageAppealUpheld =>
      _ar ? 'تمت مراجعة الخصم' : 'Employer review completed';
  static String get hrSelfDamageAppealWithdrawn =>
      _ar ? 'سُحب الاعتراض' : 'Appeal withdrawn';
  static String get hrSelfDamageCourtDecided =>
      _ar ? 'تم تسجيل حكم المحكمة العمالية' : 'Labor Court judgment recorded';
  static String get hrSelfDamageCourtAward =>
      _ar ? 'المبلغ المحكوم به لصاحب العمل' : 'Amount awarded to employer';
  static String get hrSelfDamageRefundDue =>
      _ar ? 'مبلغ الاسترداد المستحق' : 'Refund due';
  static String get hrSelfDamageRefundPaid =>
      _ar ? 'مبلغ الاسترداد المسجل' : 'Refund recorded as paid';
  static String get hrSelfDamageRefundDeadline =>
      _ar ? 'موعد الاسترداد النظامي' : 'Statutory refund deadline';
  static String get hrSelfDamageRefundOverdue => _ar
      ? 'تجاوز موعد الاسترداد المسجل'
      : 'Recorded refund deadline has passed';
  static String get hrSelfDamageNoDeductions =>
      _ar ? 'لا توجد خصومات أضرار مسجلة' : 'No damage deductions recorded';
  static String get hrSelfDamageDeductionsError =>
      _ar ? 'تعذر تحميل خصومات العهدة.' : 'Could not load damage deductions.';
  static String get hrSelfDamageNotifiedAt =>
      _ar ? 'تاريخ الإبلاغ' : 'Date notified';
  static String get hrSelfDamageNoticeDeliveryMethod =>
      _ar ? 'وسيلة الإبلاغ المسجلة' : 'Recorded notice delivery method';
  static String get hrSelfDamageNoticeReceipt =>
      _ar ? 'تأكيد استلام الإشعار' : 'Confirm notice receipt';
  static String get hrSelfDamageNoticeReceived =>
      _ar ? 'تم تأكيد استلام الإشعار' : 'Notice receipt confirmed';
  static String get hrSelfDamageReceiptOnly => _ar
      ? 'هذا التأكيد يثبت استلام الإشعار فقط، ولا يعني الموافقة على الخصم أو الإقرار بالمسؤولية.'
      : 'This confirms receipt only. It does not mean you agree with the deduction or accept liability.';
  static String get hrSelfDamageNoticeBranch => _ar ? 'الفرع' : 'Branch';
  static String get hrSelfDamageNoticeEvidence =>
      _ar ? 'ملخص الأدلة المسجلة' : 'Recorded evidence summary';
  static String get hrSelfDamageClaimed =>
      _ar ? 'أُدرج في مسير' : 'Included in payroll';
  static String get hrSelfLeaveRequestType =>
      _ar ? 'طلب إجازة' : 'Leave request';
  static String get hrSelfCreatedAt => _ar ? 'تاريخ التقديم' : 'Submitted';
  static String get hrSelfReviewedAt => _ar ? 'تاريخ المراجعة' : 'Reviewed';
  static String get hrSelfReviewNote => _ar ? 'ملاحظة المراجعة' : 'Review note';
  static String get hrSelfNoCorrections =>
      _ar ? 'لا توجد طلبات تصحيح حضور' : 'No attendance correction requests';
  static String get hrSelfCorrectionTime =>
      _ar ? 'الوقت المقترح' : 'Proposed time';
  static String get hrSelfCorrectionHelp => _ar
      ? 'أرسل الوقت المصحح للمراجعة. لن يتغير سجل الحضور حتى يعتمد مسؤول مستقل الطلب.'
      : 'Submit corrected times for review. Attendance changes only after an independent manager approves the request.';
  static String get hrSelfCorrectionTimeZone =>
      _ar ? 'المنطقة الزمنية للعمل' : 'Business time zone';
  static String get hrSelfCorrectionBranch =>
      _ar ? 'فرع الحضور' : 'Attendance branch';
  static String get hrSelfCorrectionBranchRequired => _ar
      ? 'اختر الفرع الذي حدث فيه الحضور.'
      : 'Choose the branch where attendance occurred.';
  static String get hrSelfNoAttendanceBranch => _ar
      ? 'لا يوجد فرع مرتبط بحسابك لطلب سجل حضور مفقود.'
      : 'No branch is assigned to your account for a missing attendance request.';
  static String get hrSelfAttendanceBranchesError => _ar
      ? 'تعذر تحميل فروع الحضور. حدّث الصفحة ثم حاول مجددًا.'
      : 'Could not load your attendance branches. Refresh and try again.';
  static String get hrSelfCorrectionReason =>
      _ar ? 'سبب التصحيح' : 'Reason for correction';
  static String get hrSelfCorrectionReasonRequired =>
      _ar ? 'اكتب سبب التصحيح.' : 'Enter a reason for the correction.';
  static String get hrSelfCorrectionCurrent =>
      _ar ? 'المسجل حاليًا' : 'Currently recorded';
  static String get hrSelfCorrectionChooseTime =>
      _ar ? 'اختيار التاريخ والوقت' : 'Choose date and time';
  static String get hrSelfCorrectionSetTime =>
      _ar ? 'تحديد وقت الانصراف' : 'Set clock-out time';
  static String get hrSelfCorrectionNoChange => _ar
      ? 'غيّر وقتًا واحدًا على الأقل قبل الإرسال.'
      : 'Change at least one time before submitting.';
  static String get hrSelfCorrectionOrderInvalid => _ar
      ? 'يجب أن يكون وقت الانصراف بعد وقت الحضور.'
      : 'Clock-out must be later than clock-in.';
  static String get hrSelfCorrectionTimeZoneUnavailable => _ar
      ? 'تعذر التحقق من المنطقة الزمنية للعمل. حدّث الصفحة أو تواصل مع الموارد البشرية.'
      : 'The business time zone is unavailable. Refresh or contact HR.';
  static String get hrSelfCorrectionSubmit =>
      _ar ? 'إرسال للمراجعة' : 'Submit for review';
  static String get hrSelfMissingAttendance =>
      _ar ? 'طلب إضافة سجل حضور مفقود' : 'Request missing attendance';
  static String get hrSelfEditClockIn =>
      _ar ? 'تعديل وقت الحضور' : 'Edit clock-in';
  static String get hrSelfEditClockOut =>
      _ar ? 'تعديل وقت الانصراف' : 'Edit clock-out';
  static String get hrSelfLoadError => _ar
      ? 'تعذر تحميل بياناتك الوظيفية'
      : 'Could not load your HR information';
  static String get hrSelfActionError => _ar
      ? 'تعذر تنفيذ الإجراء. تحقق من صلاحية الطلب وحاول مجددًا.'
      : 'Could not complete the action. Check request eligibility and try again.';
  static String get hrApprovedStatus => _ar ? 'معتمد' : 'Approved';
  static String get hrRejectedStatus => _ar ? 'مرفوض' : 'Rejected';
  static String get hrWorkedHours => _ar ? 'ساعات العمل' : 'Worked time';
  static String get hrLateMinutes => _ar ? 'التأخير (دقيقة)' : 'Late (minutes)';
  static String get hrEarlyMinutes =>
      _ar ? 'الانصراف المبكر (دقيقة)' : 'Early leave (minutes)';
  static String get hrCorrectionReason =>
      _ar ? 'سبب التصحيح' : 'Correction reason';
  static String get hrReviewNote => _ar ? 'ملاحظة المراجعة' : 'Review note';
  static String get hrReviewedBy => _ar ? 'راجع الطلب' : 'Reviewed by';
  static String get hrApprove => _ar ? 'اعتماد' : 'Approve';
  static String get hrReject => _ar ? 'رفض' : 'Reject';
  static String get hrCorrectionReviewed =>
      _ar ? 'تمت مراجعة الطلب' : 'Request reviewed';
  static String get hrRequestCorrection =>
      _ar ? 'طلب تصحيح' : 'Request correction';
  static String get hrCorrectionRequested =>
      _ar ? 'أُرسل طلب التصحيح للمراجعة' : 'Correction request sent for review';
  static String get hrSelectCorrectionTime =>
      _ar ? 'اختر الوقت المراد تصحيحه' : 'Choose the time to correct';
  static String get hrCorrectionNeedsChange => _ar
      ? 'اختر وقتًا واحدًا على الأقل واكتب السبب.'
      : 'Select at least one time and enter a reason.';
  static String get hrNoAttendance => _ar
      ? 'لا توجد سجلات حضور لهذه الفترة.'
      : 'No attendance sessions for this period.';
  static String get hrNoCorrections =>
      _ar ? 'لا توجد طلبات تصحيح معلقة.' : 'No pending correction requests.';
  static String get hrNoCorrectionHistory => _ar
      ? 'لا توجد طلبات تصحيح في هذا العرض.'
      : 'No correction requests in this view.';
  static String get hrAllCorrections => _ar ? 'كل الطلبات' : 'All requests';
  static String get hrCorrectionCancelled => _ar ? 'ملغى' : 'Cancelled';
  static String get hrDateRangeInvalid =>
      _ar ? 'نطاق التاريخ غير صالح.' : 'The date range is invalid.';
  static String get sectionContent =>
      _ar ? 'المحتوى والإعدادات' : 'Content and settings';
  static String get sectionGrowth =>
      _ar ? 'النمو والتفاعل' : 'Growth and engagement';

  // ---------- Feature placeholders ----------
  static String get featureNotBuilt => _ar
      ? 'هذه الميزة موجودة في قاعدة البيانات لكنها لم تُبنَ بعد في لوحة التحكم.'
      : 'This feature exists in the database but is not built in the dashboard yet.';
  static String get databaseTables =>
      _ar ? 'جداول قاعدة البيانات' : 'Database tables';
  static String get noDatabaseTables =>
      _ar ? 'لا توجد جداول مرتبطة مباشرة.' : 'No directly related tables.';

  static String get bundles => _ar ? 'الباقات' : 'Bundles';
  static String get branchPricing => _ar ? 'تسعير الفروع' : 'Branch pricing';
  static String get carts => _ar ? 'سلة المشتريات' : 'Carts';
  static String get cartsDescription => _ar
      ? 'تابع سلال العملاء النشطة والمتروكة من مكان واحد.'
      : 'Review active and abandoned customer carts in one place.';
  static String get cartsMetricEligible =>
      _ar ? 'سلال مؤهلة' : 'Eligible carts';
  static String get cartsMetricActive => _ar ? 'سلال نشطة' : 'Active carts';
  static String get cartsMetricAbandoned =>
      _ar ? 'سلال متروكة' : 'Abandoned carts';
  static String get cartsMetricValue => _ar ? 'قيمة السلال' : 'Cart value';
  static String cartsRowsLabel(int from, int to, int count) =>
      _ar ? 'عرض $from–$to من $count سلة' : 'Showing $from–$to of $count carts';
  static String get stockMovements => _ar ? 'حركة المخزون' : 'Stock movements';
  static String get payments => _ar ? 'المدفوعات' : 'Payments';
  static String get paymentsDescription => _ar
      ? 'تابع كل عمليات الدفع وحالاتها من مكان واحد.'
      : 'Review every payment transaction and its status in one place.';
  static String get paymentsExport => _ar ? 'تصدير' : 'Export';
  static String get paymentsPrint => _ar ? 'طباعة' : 'Print';
  static String get paymentPrintOne =>
      _ar ? 'طباعة هذه العملية' : 'Print this payment';
  static String get paymentsExportSuccess =>
      _ar ? 'تم تصدير المدفوعات بنجاح' : 'Payments exported successfully';
  static String get paymentsExportFailed => _ar
      ? 'تعذر تصدير المدفوعات. حاول مرة أخرى.'
      : 'Payments could not be exported. Please try again.';
  static String get paymentsPrintFailed => _ar
      ? 'تعذر فتح نافذة الطباعة. حاول مرة أخرى.'
      : 'The print dialog could not be opened. Please try again.';

  static String get financeInvoices => _ar ? 'الفواتير' : 'Invoices';
  static String get financeInvoiceRegister =>
      _ar ? 'سجل الفواتير' : 'Invoice register';
  static String get financeInvoicesDescription => _ar
      ? 'راجع الفواتير الضريبية المرتبطة بالطلبات، وابحث عن تفاصيلها ونزّل مستنداتها.'
      : 'Review order invoices, inspect their details, and download available documents.';
  static String get financeDescription => _ar
      ? 'تابع الفواتير والضريبة وإعداداتها من مكان واحد.'
      : 'Review invoices, tax summaries, and tax settings in one place.';
  static String get financeInvoiceCount => _ar ? 'عدد الفواتير' : 'Invoices';
  static String get financeInvoiceGrossTotal =>
      _ar ? 'إجمالي الفواتير' : 'Invoice total';
  static String get financeInvoiceVatTotal =>
      _ar ? 'إجمالي الضريبة' : 'Total VAT';
  static String get financeInvoiceDocumentsReady =>
      _ar ? 'مستندات جاهزة' : 'Documents ready';
  static String get financeFromDate => _ar ? 'من' : 'From';
  static String get financeUntilDate => _ar ? 'إلى' : 'To';
  static String get financeOrderNumber => _ar ? 'رقم الطلب' : 'Order number';
  static String get financeInvoiceType => _ar ? 'نوع الفاتورة' : 'Invoice type';
  static String get financeSimplifiedInvoice =>
      _ar ? 'فاتورة مبسطة' : 'Simplified invoice';
  static String get financeReceiptInvoice => _ar ? 'إيصال' : 'Receipt';
  static String get financeInvoiceIssued => _ar ? 'صادرة' : 'Issued';
  static String get financeDocument => _ar ? 'المستند' : 'Document';
  static String get financeDocumentReady => _ar ? 'جاهز' : 'Ready';
  static String get financeDocumentPending => _ar ? 'قيد التجهيز' : 'Pending';
  static String get financeDocumentFailed => _ar ? 'تعذر التجهيز' : 'Failed';
  static String get financeInvoiceDetails =>
      _ar ? 'تفاصيل الفاتورة' : 'Invoice details';
  static String get financeSeller => _ar ? 'بيانات البائع' : 'Seller details';
  static String get financeBuyer => _ar ? 'بيانات العميل' : 'Customer details';
  static String get financeItems => _ar ? 'الأصناف' : 'Items';
  static String get financeQuantity => _ar ? 'الكمية' : 'Qty';
  static String get financeUnitPrice => _ar ? 'سعر الوحدة' : 'Unit price';
  static String get financeLineTotal => _ar ? 'الإجمالي' : 'Line total';
  static String get financeDiscountTotal => _ar ? 'إجمالي الخصم' : 'Discount';
  static String get financeDeliveryFee => _ar ? 'رسوم التوصيل' : 'Delivery fee';
  static String get financeNoInvoiceMatches => _ar
      ? 'لا توجد فواتير مطابقة للبحث والفلاتر الحالية.'
      : 'No invoices match the current search and filters.';
  static String get financeInvoiceExport =>
      _ar ? 'تصدير الفواتير' : 'Export invoices';
  static String get financeTaxSummary => _ar ? 'ملخص الضريبة' : 'Tax summary';
  static String get financeTaxSummaryDescription => _ar
      ? 'نظرة واضحة على المبيعات والضريبة والاستردادات حسب الفترة والفرع.'
      : 'A clear view of sales, VAT, and refunds by period and branch.';
  static String get financeInvoicesByBranch =>
      _ar ? 'الفواتير حسب الفرع' : 'Invoices by branch';
  static String get financeGrossSales =>
      _ar ? 'إجمالي المبيعات' : 'Gross sales';
  static String get financePaidOrderValue =>
      _ar ? 'قيمة الطلبات المدفوعة' : 'Paid order value';
  static String get financeSuccessfulRefunds =>
      _ar ? 'المبالغ المستردة' : 'Successful refunds';
  static String get financeTaxTreatment =>
      _ar ? 'المعاملة الضريبية' : 'Tax treatment';
  static String get financeEditTaxSettings =>
      _ar ? 'تعديل الإعدادات' : 'Edit settings';
  static String get financeTaxSettingsDescription => _ar
      ? 'راجع حالة التسجيل ونسبة الضريبة وطريقة احتسابها قبل حفظ التغييرات.'
      : 'Review registration, tax rate, and calculation options before saving.';
  static String get financeTaxSettings =>
      _ar ? 'إعدادات الضريبة' : 'Tax settings';
  static String get financeRegistrationStatus =>
      _ar ? 'حالة التسجيل الضريبي' : 'Registration status';
  static String get financeRegistered => _ar ? 'مسجل' : 'Registered';
  static String get financeNotRegistered => _ar ? 'غير مسجل' : 'Not registered';
  static String get financeUnconfigured => _ar ? 'غير مهيأ' : 'Unconfigured';
  static String get financeTaxRate => _ar ? 'نسبة الضريبة (%)' : 'Tax rate (%)';
  static String get financeTaxIncluded =>
      _ar ? 'الأسعار تشمل الضريبة' : 'Prices include tax';
  static String get financeDeliveryTaxable =>
      _ar ? 'رسوم التوصيل خاضعة للضريبة' : 'Delivery fee is taxable';
  static String get financeSave => _ar ? 'حفظ الإعدادات' : 'Save settings';
  static String get financePeriod => _ar ? 'الفترة' : 'Period';
  static String get financeBranch => _ar ? 'الفرع' : 'Branch';
  static String get financeAllBranches => _ar ? 'كل الفروع' : 'All branches';
  static String get financeInvoiceNumber =>
      _ar ? 'رقم الفاتورة' : 'Invoice number';
  static String get financeStatus => _ar ? 'الحالة' : 'Status';
  static String get financeDate => _ar ? 'التاريخ' : 'Date';
  static String get financeSubtotal => _ar ? 'المجموع قبل الضريبة' : 'Subtotal';
  static String get financeVat => _ar ? 'ضريبة القيمة المضافة' : 'VAT';
  static String get financeTotal => _ar ? 'الإجمالي' : 'Total';
  static String get financeSearch =>
      _ar ? 'بحث في الفواتير' : 'Search invoices';
  static String get financeNoInvoices =>
      _ar ? 'لا توجد فواتير في هذه الفترة.' : 'No invoices in this period.';
  static String get financeLoadFailed => _ar
      ? 'تعذر تحميل البيانات المالية.'
      : 'Finance data could not be loaded.';
  static String get financeDownloadInvoice =>
      _ar ? 'تنزيل الفاتورة' : 'Download invoice';
  static String get financeDownloadXml =>
      _ar ? 'تنزيل XML المعتمد' : 'Download authoritative XML';
  static String get financeInvoiceUnavailable => _ar
      ? 'ملف الفاتورة غير متاح حاليًا. أعد المحاولة.'
      : 'Invoice document is unavailable. Please retry.';
  static String get financeReconciliation =>
      _ar ? 'مطابقة الطلبات والفواتير' : 'Order and invoice reconciliation';
  static String get financePaidOrders =>
      _ar ? 'الطلبات المدفوعة' : 'Paid orders';
  static String get financeMissingInvoices =>
      _ar ? 'فواتير مفقودة' : 'Missing invoices';
  static String get financePaymentMismatches =>
      _ar ? 'اختلافات الدفع' : 'Payment mismatches';
  static String get financeDocumentsUnavailable =>
      _ar ? 'ملفات غير جاهزة' : 'Documents not ready';
  static String get financeRefundReconciliation =>
      _ar ? 'مطابقة المبالغ المستردة' : 'Refund reconciliation';
  static String get financeRefundRequested => _ar ? 'المطلوب' : 'Requested';
  static String get financeRefundConfirmed => _ar ? 'المؤكد' : 'Confirmed';
  static String get financeRefundPending => _ar ? 'معلق' : 'Pending';
  static String get financeRefundFailed => _ar ? 'فاشل' : 'Failed';
  static String get financeFullRefunds => _ar ? 'استرداد كامل' : 'Full refunds';
  static String get financePartialRefunds =>
      _ar ? 'استرداد جزئي' : 'Partial refunds';
  static String get financeRefundable =>
      _ar ? 'المتبقي للاسترداد' : 'Remaining refundable';
  static String get financeAdjustments =>
      _ar ? 'الإشعارات الدائنة والمدينة' : 'Credit and debit notes';
  static String get financeCreditNotes => _ar ? 'دائن' : 'Credit';
  static String get financeDebitNotes => _ar ? 'مدين' : 'Debit';
  static String get financeTaxableBase =>
      _ar ? 'الوعاء الضريبي' : 'Taxable base';
  static String get financeNetSales => _ar ? 'صافي المبيعات' : 'Net sales';
  static String get financeSaved =>
      _ar ? 'تم حفظ إعدادات الضريبة.' : 'Tax settings saved.';
  static String get financeExport => _ar ? 'تصدير الملخص' : 'Export summary';
  static String get taxProductAssignments =>
      _ar ? 'تصنيفات ضريبة المنتجات' : 'Product tax classifications';
  static String get taxProductAssignmentsDescription => _ar
      ? 'راجع تصنيف كل منتج، وعاين أثر التغيير قبل اعتماده.'
      : 'Review product tax categories and preview changes before approval.';
  static String get taxSubscriptionInvoicingTitle =>
      _ar ? 'الفوترة الضريبية للاشتراكات' : 'Subscription tax invoicing';
  static String get taxSubscriptionInvoicingBlocked => _ar
      ? 'دفع الاشتراكات ما زال في مسار مستقل ولا يصدر مستند ZATCA تلقائيًا. يلزم اعتماد الحدث الضريبي وربط الفاتورة والاسترداد قبل تشغيل الخطط المدفوعة.'
      : 'Subscription payments still use a separate flow and do not issue a ZATCA document automatically. Approve the taxable event and connect invoice and refund handling before enabling paid plans.';
  static String get taxCategory => _ar ? 'فئة الضريبة' : 'Tax category';
  static String get taxCategoryStandard =>
      _ar ? 'النسبة الأساسية' : 'Standard rated';
  static String get taxCategoryZeroRated => _ar ? 'نسبة صفرية' : 'Zero rated';
  static String get taxCategoryExempt => _ar ? 'معفى' : 'Exempt';
  static String get taxCategoryOutOfScope =>
      _ar ? 'خارج النطاق' : 'Out of scope';
  static String get taxLegalReasonCode =>
      _ar ? 'السبب النظامي' : 'Legal reason';
  static String get taxLegalReasonDetails =>
      _ar ? 'تفاصيل المستند المؤيد' : 'Supporting legal details';
  static String get taxEffectiveDate =>
      _ar ? 'تاريخ السريان' : 'Effective date';
  static String get taxSelectProducts => _ar
      ? 'حدد المنتجات التي ستتلقى هذا التصنيف'
      : 'Select products for this classification';
  static String get taxOwnerApprovalWarning => _ar
      ? 'يتطلب التصنيف الصفري أو المعفى أو خارج النطاق اعتماد المالك والتحقق من السبب النظامي.'
      : 'Zero-rated, exempt, and out-of-scope changes require owner approval and a valid legal reason.';
  static String get taxPreview => _ar ? 'معاينة التغيير' : 'Preview change';
  static String taxPreviewReady(String count) => _ar
      ? 'المعاينة جاهزة لـ $count منتج. سيُسجل التغيير بتاريخ السريان المحدد.'
      : 'Preview ready for $count products. The change will be recorded with the selected effective date.';
  static String get taxConfirmAssignment =>
      _ar ? 'اعتماد التصنيف' : 'Confirm classification';
  static String get taxProductsUnavailable => _ar
      ? 'قائمة تصنيفات المنتجات غير متاحة. تحقق من ترحيل النظام وصلاحيات الحساب.'
      : 'Product classifications are unavailable. Check the migration and your account permissions.';
  static String get taxAssignmentPreviewFailed => _ar
      ? 'تعذرت معاينة التصنيف. راجع السبب والتاريخ وصلاحياتك.'
      : 'Could not preview the classification. Check its reason, effective date, and your permissions.';
  static String get taxAssignmentConfirmFailed => _ar
      ? 'لم يُحفظ التصنيف. أعد المعاينة لأن إعدادات المنتجات ربما تغيرت.'
      : 'Classification was not saved. Preview again because product settings may have changed.';
  static String get taxAssignmentSaved =>
      _ar ? 'تم حفظ تصنيفات المنتجات.' : 'Product tax classifications saved.';

  static String get paymentsPrintTitle =>
      _ar ? 'كشف المدفوعات' : 'Payments statement';
  static String get paymentsPrintGeneratedAt =>
      _ar ? 'تاريخ الطباعة' : 'Printed at';
  static String get paymentsPrintCollected =>
      _ar ? 'إجمالي المبالغ المحصّلة' : 'Collected total';
  static String paymentsPrintCount(int count) =>
      _ar ? 'عدد العمليات: $count' : 'Transactions: $count';
  static String get paymentReceiptTitle =>
      _ar ? 'إيصال دفع' : 'Payment receipt';
  static String get paymentReceiptDetails =>
      _ar ? 'تفاصيل العملية' : 'Transaction details';
  static String get paymentTransactionNumber =>
      _ar ? 'رقم العملية' : 'Transaction number';
  static String get paymentCardHolder => _ar ? 'حامل البطاقة' : 'Card holder';
  static String get createdAt => _ar ? 'تاريخ الإنشاء' : 'Created at';

  // ---------- Subscriptions ----------
  static String get subscriptionsDescription => _ar
      ? 'تابع الباقات المدفوعة وسجل استخدامها من مكان واحد.'
      : 'Track paid customer packages and usage in one place.';
  static String get subscriptionsCreateAction =>
      _ar ? 'اشتراك جديد' : 'New subscription';
  static String get paidSubscriptionPackages =>
      _ar ? 'باقات الاشتراك المدفوعة' : 'Paid subscription packages';
  static String get recurringProductOrders =>
      _ar ? 'طلبات المنتجات المتكررة' : 'Recurring product orders';
  static String get recurringProductOrdersDescription => _ar
      ? 'تابع جداول طلبات العملاء ومواعيد تأكيدها؛ القيم المعروضة تقديرية وليست إيرادًا.'
      : 'Manage customer order schedules and confirmation windows. Displayed values are estimates, not revenue.';
  static String get recurringSearchHint => _ar
      ? 'ابحث بالعميل أو الهاتف أو الفرع أو المنتج أو الجدول...'
      : 'Search customer, phone, branch, product, or schedule...';
  static String get recurringAllBranches =>
      _ar ? 'كل الفروع المصرح بها' : 'All authorized branches';
  static String get recurringAllStatuses => _ar ? 'كل الحالات' : 'All statuses';
  static String get recurringActive => _ar ? 'نشط' : 'Active';
  static String get recurringPaused => _ar ? 'متوقف مؤقتًا' : 'Paused';
  static String get recurringCancelled => _ar ? 'ملغى' : 'Cancelled';
  static String get recurringExpired => _ar ? 'منتهي' : 'Expired';
  static String get recurringNew =>
      _ar ? 'جديد خلال 7 أيام' : 'Created in 7 days';
  static String get recurringUpcoming => _ar ? 'الموعد القادم' : 'Upcoming';
  static String get recurringAwaitingConfirmation =>
      _ar ? 'بانتظار تأكيد العميل' : 'Awaiting customer confirmation';
  static String get recurringConfirmed =>
      _ar ? 'طلبات مؤكدة' : 'Confirmed orders';
  static String get recurringSkipped =>
      _ar ? 'مواعيد متخطاة' : 'Skipped occurrences';
  static String get recurringCustomer => _ar ? 'العميل' : 'Customer';
  static String get recurringBranch => _ar ? 'الفرع' : 'Branch';
  static String get recurringProducts =>
      _ar ? 'المنتجات والكميات' : 'Products and quantities';
  static String get recurringEstimatedOrderValue =>
      _ar ? 'القيمة التقديرية للطلب' : 'Estimated order value';
  static String get recurringSubtotal => _ar ? 'المجموع الفرعي' : 'Subtotal';
  static String get recurringTax => _ar ? 'الضريبة' : 'Tax';
  static String get recurringEstimatedNotRevenue => _ar
      ? 'تقدير لكل مرة فقط؛ لا يُحتسب إيرادًا قبل checkout والدفع.'
      : 'Per occurrence estimate only; it is not revenue before checkout and payment.';
  static String get recurringFrequency => _ar ? 'التكرار' : 'Recurrence';
  static String get recurringNextOccurrence =>
      _ar ? 'الموعد القادم' : 'Next occurrence';
  static String get recurringCreatedAt => _ar ? 'تاريخ الإنشاء' : 'Created';
  static String get recurringOccurrences => _ar ? 'المواعيد' : 'Occurrences';
  static String get recurringMetricSchedules =>
      _ar ? 'جداول في الصفحة' : 'Schedules on page';
  static String get recurringMetricActive =>
      _ar ? 'جداول نشطة' : 'Active schedules';
  static String get recurringMetricAwaiting =>
      _ar ? 'طلبات بانتظار التأكيد' : 'Awaiting confirmations';
  static String get recurringMetricUnavailableProducts =>
      _ar ? 'منتجات غير متاحة' : 'Unavailable products';
  static String get recurringMetricsPageScope =>
      _ar ? 'من الصفحة الحالية' : 'On the current page';
  static String get recurringNoSchedules =>
      _ar ? 'لا توجد جداول طلبات' : 'No recurring schedules';
  static String get recurringNoMatches => _ar
      ? 'لا توجد جداول مطابقة للبحث والتصفية.'
      : 'No schedules match your search and filters.';
  static String get recurringLoadFailed =>
      _ar ? 'تعذر تحميل جداول الطلبات' : 'Could not load recurring schedules';
  static String get recurringDateCreatedFilter =>
      _ar ? 'تاريخ إنشاء الجداول' : 'Schedule creation date';
  static String get recurringChooseDates =>
      _ar ? 'اختيار فترة' : 'Choose date range';
  static String recurringRowsLabel(int first, int last, int total) => _ar
      ? 'عرض $first–$last من $total جدولًا'
      : 'Showing $first–$last of $total schedules';
  static String get recurringPreviousPage => _ar ? 'السابق' : 'Previous';
  static String get recurringNextPage => _ar ? 'التالي' : 'Next';
  static String get recurringDetails =>
      _ar ? 'تفاصيل جدول الطلب' : 'Schedule details';
  static String get recurringPause => _ar ? 'إيقاف مؤقت' : 'Pause';
  static String get recurringResume => _ar ? 'استئناف' : 'Resume';
  static String get recurringCancel => _ar ? 'إلغاء الجدول' : 'Cancel schedule';
  static String get recurringConfirmCancel => _ar
      ? 'هل تريد إلغاء هذا الجدول؟ لن تُنشأ مواعيد جديدة.'
      : 'Cancel this schedule? No new occurrences will be created.';
  static String get recurringStatusUpdated =>
      _ar ? 'تم تحديث حالة الجدول' : 'Schedule status updated';
  static String get recurringStatusUpdateFailed =>
      _ar ? 'تعذر تحديث حالة الجدول' : 'Could not update schedule status';
  static String get recurringAwaiting =>
      _ar ? 'بانتظار التأكيد' : 'Awaiting confirmation';
  static String get recurringOrderNumber => _ar ? 'رقم الطلب' : 'Order';
  static String get recurringUnknown => _ar ? 'غير متاح' : 'Unavailable';
  static String get recurringPhone => _ar ? 'الهاتف' : 'Phone';
  static String get recurringDelivery => _ar ? 'توصيل' : 'Delivery';
  static String get recurringPickup => _ar ? 'استلام' : 'Pickup';
  static String get recurringFailed => _ar ? 'تعذر إتمامها' : 'Failed';
  static String get recurringPriceCurrent =>
      _ar ? 'السعر الحالي للفرع' : 'Current branch price';
  static String get recurringProductUnavailable => _ar
      ? 'المنتج غير متاح حاليًا لهذا الفرع'
      : 'Product is currently unavailable at this branch';
  static String recurringInterval(int count, String recurrence) {
    if (_ar) {
      final unit = switch (recurrence) {
        'daily' => 'يوم',
        'monthly' => 'شهر',
        _ => 'أسبوع',
      };
      return 'كل $count $unit';
    }
    final unit = switch (recurrence) {
      'daily' => count == 1 ? 'day' : 'days',
      'monthly' => count == 1 ? 'month' : 'months',
      _ => count == 1 ? 'week' : 'weeks',
    };
    return 'Every $count $unit';
  }

  static String get subscriptionsCreateTitle =>
      _ar ? 'إنشاء اشتراك للعميل' : 'Create a customer subscription';
  static String get subscriptionsCreateSubtitle => _ar
      ? 'اختر العميل والباقة وسجّل المبلغ المستلم لتفعيل الاشتراك فورًا.'
      : 'Choose a customer and plan, then record the payment received to activate the subscription.';
  static String get subscriptionsCreateCustomer => _ar ? 'العميل' : 'Customer';
  static String get subscriptionsCreateSearchCustomer =>
      _ar ? 'البحث عن عميل' : 'Search customers';
  static String get subscriptionsCreateSearchHint =>
      _ar ? 'الاسم أو الهاتف أو البريد' : 'Name, phone, or email';
  static String get subscriptionsCreateNoCustomers => _ar
      ? 'لا يوجد عملاء مسجلون للاختيار.'
      : 'No registered customers are available.';
  static String get subscriptionsCreateNoCustomerMatches =>
      _ar ? 'لا يوجد عميل مطابق للبحث.' : 'No customers match this search.';
  static String get subscriptionsCreatePlan => _ar ? 'الباقة' : 'Plan';
  static String get subscriptionsCreatePlanHint =>
      _ar ? 'اختر باقة معروضة للبيع' : 'Choose a plan on sale';
  static String get subscriptionsCreateNoPlans => _ar
      ? 'لا توجد باقات نشطة ومعروضة للبيع.'
      : 'There are no active plans on sale.';
  static String subscriptionsCreatePlanSummary(String duration, String cups) =>
      _ar
      ? 'المدة: $duration · الأكواب المشمولة: $cups'
      : 'Duration: $duration · Included cups: $cups';
  static String get subscriptionsCashPaymentMethod =>
      _ar ? 'الدفع نقدي' : 'Cash payment';
  static String get subscriptionsCreatePaymentMethod =>
      _ar ? 'طريقة الدفع' : 'Payment method';
  static String get subscriptionsCreatePaymentHint =>
      _ar ? 'اختر طريقة استلام المبلغ' : 'Choose how the payment was received';
  static String get subscriptionsCreateNoPaymentMethods => _ar
      ? 'لا توجد طرق دفع نشطة. حدّث إعدادات الدفع أولًا.'
      : 'No active payment methods are available. Update payment settings first.';
  static String get subscriptionsCreateConfirmPayment => _ar
      ? 'أؤكد استلام كامل مبلغ الباقة من العميل'
      : 'I confirm the customer paid the full plan amount';
  static String get subscriptionsCreateConfirmPaymentHint => _ar
      ? 'سيُسجل المبلغ كدفعة مستلمة بهذه الطريقة ويُفعّل الاشتراك فورًا.'
      : 'The payment will be recorded under this method and the subscription activated immediately.';
  static String get subscriptionsCreateFreePlanHint => _ar
      ? 'هذه الباقة مجانية؛ سيُفعّل الاشتراك دون تسجيل دفعة.'
      : 'This plan is free; the subscription will be activated without a payment transaction.';
  static String get subscriptionsCreateSaving =>
      _ar ? 'جارٍ التفعيل...' : 'Activating...';
  static String get subscriptionsCreateSuccess => _ar
      ? 'تم إنشاء الاشتراك وتفعيله للعميل.'
      : 'The subscription was created and activated.';
  static String get subscriptionsCreateFailed => _ar
      ? 'تعذر إنشاء الاشتراك. حاول مرة أخرى.'
      : 'The subscription could not be created. Please try again.';
  static String get subscriptionsCreateDatabaseNeedsUpdate => _ar
      ? 'ميزة إنشاء الاشتراك غير مفعّلة في قاعدة البيانات. طبّق تحديث قاعدة البيانات ثم أعد المحاولة.'
      : 'Subscription creation is not enabled in the database. Apply the database update, then try again.';
  static String get subscriptionsCreateCustomerUnavailable => _ar
      ? 'العميل غير متاح أو لم يعد مؤهلًا للاشتراك.'
      : 'The customer is unavailable or is no longer eligible.';
  static String get subscriptionsCreatePlanUnavailable => _ar
      ? 'الباقة لم تعد متاحة للبيع. حدّث الاختيار.'
      : 'The plan is no longer available for sale. Refresh your selection.';
  static String get subscriptionsCreatePaymentUnavailable => _ar
      ? 'طريقة الدفع غير متاحة أو لم تعد نشطة.'
      : 'The payment method is unavailable or inactive.';
  static String get subscriptionsCreateConflict => _ar
      ? 'تعذر التحقق من نتيجة المحاولة السابقة. أعد تحميل الصفحة قبل المحاولة مجددًا.'
      : 'The previous attempt could not be verified. Refresh the page before trying again.';
  static String get subscriptionsCreateInvalid => _ar
      ? 'تحقق من بيانات الاشتراك وحاول مرة أخرى.'
      : 'Check the subscription details and try again.';
  static String get subscriptionsActiveMetric =>
      _ar ? 'اشتراكات نشطة' : 'Active subscriptions';
  static String get subscriptionsExpiringSoonMetric =>
      _ar ? 'تنتهي خلال 7 أيام' : 'Expiring in 7 days';
  static String get subscriptionsPendingMetric =>
      _ar ? 'بانتظار الدفع' : 'Pending payment';
  static String get subscriptionsActiveCustomersMetric =>
      _ar ? 'عملاء نشطون' : 'Active customers';
  static String get subscriptionsFilter =>
      _ar ? 'تصفية الاشتراكات' : 'Filter subscriptions';
  static String get subscriptionsFilterAll =>
      _ar ? 'كل الاشتراكات' : 'All subscriptions';
  static String get subscriptionsFilterActive => _ar ? 'النشطة' : 'Active';
  static String get subscriptionsFilterExpiringSoon =>
      _ar ? 'تنتهي قريبًا' : 'Expiring soon';
  static String get subscriptionsFilterPending =>
      _ar ? 'بانتظار الدفع' : 'Pending payment';
  static String get subscriptionsFilterExpired => _ar ? 'المنتهية' : 'Expired';
  static String get subscriptionsFilterCancelled =>
      _ar ? 'الملغاة' : 'Cancelled';
  static String get subscriptionsNoMatches => _ar
      ? 'لا توجد اشتراكات مطابقة لهذا البحث أو التصفية.'
      : 'No subscriptions match this search or filter.';
  static String subscriptionsRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count اشتراكًا'
      : 'Showing $from–$to of $count subscriptions';
  static String get subscriptionsColumnCustomer => _ar ? 'العميل' : 'Customer';
  static String get subscriptionsColumnPlan => _ar ? 'الخطة' : 'Plan';
  static String get subscriptionsColumnCups => _ar ? 'الأكواب' : 'Cups';
  static String get subscriptionsColumnPeriod => _ar ? 'الفترة' : 'Period';
  static String get subscriptionsColumnLastUsed =>
      _ar ? 'آخر استخدام' : 'Last used';
  static String get subscriptionsColumnAutoRenew =>
      _ar ? 'التجديد' : 'Auto renew';
  static String get subscriptionsAutoRenew =>
      _ar ? 'التجديد التلقائي' : 'Auto renew';
  static String get subscriptionsPlanFallback =>
      _ar ? 'اشتراك' : 'Subscription';
  static String get subscriptionsViewAction =>
      _ar ? 'عرض التفاصيل' : 'View details';
  static String get subscriptionsDetailsTitle =>
      _ar ? 'تفاصيل الاشتراك' : 'Subscription details';
  static String get subscriptionsPlanSection => _ar ? 'الخطة' : 'Plan';
  static String get subscriptionsPlanCode => _ar ? 'كود الخطة' : 'Plan code';
  static String get subscriptionsPlanPrice => _ar ? 'سعر الخطة' : 'Plan price';
  static String get subscriptionsPlanDurationLabel =>
      _ar ? 'مدة الخطة' : 'Plan duration';
  static String subscriptionsPlanDuration(int days) => _ar
      ? (days == 1 ? 'يوم واحد' : '$days يومًا')
      : (days == 1 ? '1 day' : '$days days');
  static String get subscriptionsPeriodSection =>
      _ar ? 'الفترة والدفع' : 'Period and payment';
  static String get subscriptionsPaymentReference =>
      _ar ? 'مرجع الدفع' : 'Payment reference';
  static String get subscriptionsPaymentMethod =>
      _ar ? 'طريقة الدفع' : 'Payment method';
  static String get subscriptionsBonusBalance =>
      _ar ? 'رصيد المكافآت' : 'Bonus balance';
  static String get subscriptionsBonusUntil =>
      _ar ? 'تنتهي المكافآت' : 'Bonus expiry';
  static String get subscriptionsCupsEntitled => _ar ? 'المشمولة' : 'Entitled';
  static String get subscriptionsCupsUsed => _ar ? 'المستخدمة' : 'Used';
  static String get subscriptionsCupsCarried =>
      _ar ? 'المرحّلة' : 'Carried over';
  static String get subscriptionsCupsReserved => _ar ? 'المحجوزة' : 'Reserved';
  static String get subscriptionsCupsRemaining =>
      _ar ? 'المتبقية' : 'Remaining';
  static String get subscriptionsNotStartedYet =>
      _ar ? 'لم يبدأ بعد' : 'Not started yet';
  static String get subscriptionsDaysRemainingLabel =>
      _ar ? 'الأيام المتبقية' : 'Days remaining';
  static String get subscriptionsUsageRedemptions =>
      _ar ? 'مرات الاستخدام' : 'Redemptions';
  static String subscriptionsDaysRemaining(int days) => _ar
      ? (days == 1 ? 'يوم واحد متبقٍ' : '$days يومًا متبقيًا')
      : (days == 1 ? '1 day left' : '$days days left');
  static String subscriptionsUsageCountLabel(int count) => _ar
      ? (count == 1
            ? 'سجل الاستخدام (عملية واحدة)'
            : 'سجل الاستخدام ($count عمليات)')
      : (count == 1
            ? 'Usage history (1 redemption)'
            : 'Usage history ($count redemptions)');
  static String subscriptionsUsageLimited(int shown, int total) => _ar
      ? 'يتم عرض أحدث $shown من إجمالي $total عملية استخدام.'
      : 'Showing the latest $shown of $total redemptions.';
  static String get subscriptionsNoUsage => _ar
      ? 'لم يُستخدم هذا الاشتراك بعد.'
      : 'This subscription has not been used yet.';
  static String get subscriptionsUsageLoadFailed => _ar
      ? 'تعذر تحميل سجل استخدام الاشتراك.'
      : 'The subscription usage history could not be loaded.';
  static String get subscriptionsUsageMethodQr => _ar ? 'رمز QR' : 'QR code';
  static String get subscriptionsUsageMethodAppOrder =>
      _ar ? 'طلب عبر التطبيق' : 'App order';
  static String get subscriptionsUsageMethodManual =>
      _ar ? 'تسجيل يدوي' : 'Manual entry';
  static String subscriptionsCupsRedeemed(int quantity) => _ar
      ? (quantity == 1 ? 'كوب واحد' : '$quantity أكواب')
      : (quantity == 1 ? '1 cup' : '$quantity cups');
  static String get subscriptionStatusExpiringSoon =>
      _ar ? 'تنتهي قريبًا' : 'Expiring soon';
  static String get subscriptionStatusPendingPayment =>
      _ar ? 'بانتظار الدفع' : 'Pending payment';
  static String get subscriptionStatusExpired => _ar ? 'منتهي' : 'Expired';
  static String get subscriptionsCancelAction =>
      _ar ? 'إلغاء الاشتراك' : 'Cancel subscription';
  static String get subscriptionsRemoveAction =>
      _ar ? 'إزالة من القائمة' : 'Remove from list';
  static String get subscriptionsRemoveTitle =>
      _ar ? 'إزالة الاشتراك من القائمة؟' : 'Remove subscription from the list?';
  static String get subscriptionsRemoveMessage => _ar
      ? 'سيُخفى الاشتراك من قائمة الإدارة مع الاحتفاظ بسجل الدفع والاستخدام للتدقيق. إذا كان نشطًا فسيتوقف فورًا، ولن يستفيد العميل من الأكواب المتبقية. هذا الإجراء لا يسترد المبلغ المدفوع.'
      : 'The subscription will be hidden from the admin list while payment and usage history are retained for audit. If active, it stops immediately and remaining cups can no longer be used. This does not refund the payment.';
  static String get subscriptionsRemovePendingMessage => _ar
      ? 'سيُخفى طلب الاشتراك المعلق من القائمة مع الاحتفاظ بسجل التدقيق. لا يشمل ذلك استردادًا ماليًا.'
      : 'The pending subscription will be hidden from the list with its audit history retained. This does not issue a refund.';
  static String get subscriptionsRemoveConfirm =>
      _ar ? 'نعم، إزالة' : 'Yes, remove';
  static String get subscriptionsRemoveSuccess => _ar
      ? 'تمت إزالة الاشتراك من القائمة.'
      : 'Subscription removed from the list.';
  static String get subscriptionsRemoveReserved => _ar
      ? 'لا يمكن الإزالة الآن لوجود أكواب محجوزة. أنهِ الطلبات أو ألغِها ثم حاول مرة أخرى.'
      : 'This subscription has reserved cups. Finish or cancel those orders before removing it.';
  static String get subscriptionsRemoveNotFound => _ar
      ? 'لم يعد هذا الاشتراك موجودًا.'
      : 'This subscription no longer exists.';
  static String get subscriptionsRemoveFailed => _ar
      ? 'تعذرت إزالة الاشتراك من القائمة. حاول مرة أخرى.'
      : 'The subscription could not be removed from the list. Please try again.';
  static String get subscriptionsCancelTitle =>
      _ar ? 'إلغاء الاشتراك؟' : 'Cancel this subscription?';
  static String get subscriptionsCancelMessage => _ar
      ? 'سيتوقف الاشتراك فورًا ولن يستطيع العميل استخدام الأكواب المتبقية. لا يمكن التراجع عن هذا الإجراء.'
      : 'The subscription stops immediately and the customer can no longer use the remaining cups. This cannot be undone.';
  static String get subscriptionsCancelPendingMessage => _ar
      ? 'سيتم إغلاق طلب الاشتراك المعلق. لم تُصدر أي أكواب لهذا الاشتراك بعد.'
      : 'The pending subscription request will be closed. No cups have been issued for it yet.';
  static String get subscriptionsCancelConfirm =>
      _ar ? 'نعم، إلغاء الاشتراك' : 'Yes, cancel subscription';
  static String get subscriptionsCancelKeep =>
      _ar ? 'الاحتفاظ بالاشتراك' : 'Keep subscription';
  static String get subscriptionsCancelledSuccess =>
      _ar ? 'تم إلغاء الاشتراك.' : 'The subscription was cancelled.';
  static String get subscriptionsCancelNotAllowed => _ar
      ? 'لا يمكن إلغاء هذا الاشتراك في حالته الحالية.'
      : 'This subscription cannot be cancelled in its current state.';
  static String get subscriptionsCancelReserved => _ar
      ? 'هناك أكواب محجوزة لطلبات قيد التنفيذ. أنهِ الطلبات أو ألغِها ثم حاول مرة أخرى.'
      : 'Cups are reserved for orders in progress. Finish or cancel those orders, then try again.';
  static String get subscriptionsCancelNotFound => _ar
      ? 'لم يعد هذا الاشتراك موجودًا.'
      : 'This subscription no longer exists.';
  static String get subscriptionsCancelFailed => _ar
      ? 'تعذر إلغاء الاشتراك. حاول مرة أخرى.'
      : 'The subscription could not be cancelled. Please try again.';
  static String get subscriptionsCancelBusy =>
      _ar ? 'جارٍ الإلغاء...' : 'Cancelling...';

  // ---------- Subscription plans ----------
  static String get subscriptionPlansDescription => _ar
      ? 'أنشئ باقات الاشتراك وعدّل أسعارها ومزاياها ثم اعرضها للعملاء.'
      : 'Create subscription plans, adjust their pricing and perks, then publish them to customers.';
  static String get subscriptionPlansTotalMetric =>
      _ar ? 'إجمالي الباقات' : 'Total plans';
  static String get subscriptionPlansOnSaleMetric =>
      _ar ? 'معروضة للبيع' : 'On sale';
  static String get subscriptionPlansActiveSubscribersMetric =>
      _ar ? 'مشتركون نشطون' : 'Active subscribers';
  static String get subscriptionPlansAutoRenewMetric =>
      _ar ? 'تدعم التجديد التلقائي' : 'Auto renew supported';
  static String get subscriptionPlansFilter =>
      _ar ? 'تصفية الباقات' : 'Filter plans';
  static String get subscriptionPlansFilterAll =>
      _ar ? 'كل الباقات' : 'All plans';
  static String get subscriptionPlansFilterOnSale =>
      _ar ? 'معروضة للبيع' : 'On sale';
  static String get subscriptionPlansFilterHidden =>
      _ar ? 'غير معروضة' : 'Not on sale';
  static String get subscriptionPlansFilterPaused => _ar ? 'موقوفة' : 'Paused';
  static String get subscriptionPlansNoMatches => _ar
      ? 'لا توجد باقات مطابقة لهذا البحث أو التصفية.'
      : 'No plans match this search or filter.';
  static String get noSubscriptionPlans => _ar
      ? 'لا توجد باقات اشتراك بعد. أضف أول باقة ليتمكن العملاء من الاشتراك.'
      : 'There are no subscription plans yet. Add the first plan so customers can subscribe.';
  static String subscriptionPlansRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count باقة'
      : 'Showing $from–$to of $count plans';
  static String get subscriptionPlansColumnPlan => _ar ? 'الباقة' : 'Plan';
  static String get subscriptionPlansColumnPrice => _ar ? 'السعر' : 'Price';
  static String get subscriptionPlansColumnDuration =>
      _ar ? 'المدة' : 'Duration';
  static String get subscriptionPlansColumnCups => _ar ? 'الأكواب' : 'Cups';
  static String get subscriptionPlansColumnProducts =>
      _ar ? 'المنتجات' : 'Products';
  static String get subscriptionPlansColumnBonus => _ar ? 'المكافأة' : 'Bonus';
  static String get subscriptionPlansColumnRenewal =>
      _ar ? 'التجديد' : 'Renewal';
  static String get subscriptionPlansColumnSubscribers =>
      _ar ? 'المشتركون' : 'Subscribers';
  static String get subscriptionPlanAddAction =>
      _ar ? 'إضافة باقة' : 'Add plan';
  static String get subscriptionPlanAddTitle =>
      _ar ? 'إضافة باقة اشتراك' : 'Add subscription plan';
  static String get subscriptionPlanEditTitle =>
      _ar ? 'تعديل باقة الاشتراك' : 'Edit subscription plan';
  static String get subscriptionPlanEditAction =>
      _ar ? 'تعديل الباقة' : 'Edit plan';
  static String get subscriptionPlanSaveAction =>
      _ar ? 'حفظ الباقة' : 'Save plan';
  static String get subscriptionPlanSaving =>
      _ar ? 'جارٍ الحفظ...' : 'Saving...';
  static String get subscriptionPlanSaved =>
      _ar ? 'تم حفظ الباقة.' : 'The plan was saved.';
  static String get subscriptionPlanSaveFailed => _ar
      ? 'تعذر حفظ الباقة. حاول مرة أخرى.'
      : 'The plan could not be saved. Please try again.';
  static String get subscriptionPlanDuplicateCode => _ar
      ? 'هذا الكود مستخدم في باقة أخرى. اختر كودًا مختلفًا.'
      : 'This code is already used by another plan. Choose a different code.';
  static String get subscriptionPlanInvalidData => _ar
      ? 'تعذر حفظ البيانات. راجع الحقول وحاول مرة أخرى.'
      : 'The data could not be saved. Review the fields and try again.';
  static String get subscriptionPlanNotFound =>
      _ar ? 'لم تعد هذه الباقة موجودة.' : 'This plan no longer exists.';
  static String get subscriptionPlanActivate =>
      _ar ? 'تفعيل الباقة' : 'Activate plan';
  static String get subscriptionPlanPause =>
      _ar ? 'إيقاف الباقة' : 'Pause plan';
  static String get subscriptionPlanActivated =>
      _ar ? 'تم تفعيل الباقة.' : 'The plan was activated.';
  static String get subscriptionPlanPaused =>
      _ar ? 'تم إيقاف الباقة.' : 'The plan was paused.';
  static String get subscriptionPlanToggleFailed => _ar
      ? 'تعذر تحديث حالة الباقة. حاول مرة أخرى.'
      : 'The plan status could not be updated. Please try again.';
  static String get subscriptionPlanStatusOnSale => _ar ? 'معروضة' : 'On sale';
  static String get subscriptionPlanStatusHidden =>
      _ar ? 'غير معروضة' : 'Not on sale';
  static String get subscriptionPlanStatusPaused => _ar ? 'موقوفة' : 'Paused';
  static String get subscriptionPlanIdentitySection =>
      _ar ? 'بيانات الباقة' : 'Plan details';
  static String get subscriptionPlanNameAr =>
      _ar ? 'الاسم بالعربية' : 'Arabic name';
  static String get subscriptionPlanNameEn =>
      _ar ? 'الاسم بالإنجليزية' : 'English name';
  static String get subscriptionPlanCodeLabel => _ar ? 'الكود' : 'Code';
  static String get subscriptionPlanCodeHint =>
      _ar ? 'مثال: GOLD' : 'e.g. GOLD';
  static String get subscriptionPlanDescriptionAr =>
      _ar ? 'الوصف بالعربية' : 'Arabic description';
  static String get subscriptionPlanDescriptionEn =>
      _ar ? 'الوصف بالإنجليزية' : 'English description';
  static String get subscriptionPlanPricingSection =>
      _ar ? 'السعر والمدة' : 'Price and duration';
  static String get subscriptionPlanPriceLabel => _ar ? 'السعر' : 'Price';
  static String get subscriptionPlanCurrencyLabel =>
      _ar ? 'العملة' : 'Currency';
  static String get subscriptionPlanDurationDays =>
      _ar ? 'المدة بالأيام' : 'Duration in days';
  static String get subscriptionPlanPeriodQuickSelect =>
      _ar ? 'اختيار سريع للمدة' : 'Quick duration';
  static String get subscriptionPlanCupsLabel =>
      _ar ? 'الأكواب في الدورة' : 'Cups per cycle';
  static String get subscriptionPlanRolloverLabel =>
      _ar ? 'حد ترحيل الأكواب' : 'Rollover cap';
  static String get subscriptionPlanPriceHelp => _ar
      ? 'السعر المقترح يُحسب من أسعار المنتجات وكمياتها، ويمكنك تعديله يدويًا.'
      : 'The suggested price is calculated from product prices and quantities. You can edit it.';
  static String get subscriptionPlanDurationHelp => _ar
      ? 'مدة كل دورة اشتراك بالأيام. تحدد تاريخ نهاية الدورة.'
      : 'Length of each subscription cycle in days. This determines the cycle end date.';
  static String get subscriptionPlanCycleCupsHelp => _ar
      ? 'هذا رصيد أكواب واحد مشترك لكل المنتجات المؤهلة، وليس عددًا مستقلًا لكل منتج. يُخصم كوب واحد لكل وحدة عند تأكيد الاستبدال.'
      : 'This is one shared cup balance across all eligible products, not a separate allowance per product. One cup is deducted per unit when redemption is confirmed.';
  static String get subscriptionPlanRolloverHelp => _ar
      ? 'أقصى عدد من الأكواب غير المستخدمة التي يمكن ترحيلها إلى الدورة التالية؛ الصفر يعني عدم ترحيل أكواب.'
      : 'Maximum unused cups carried into the next cycle; zero means no cups carry over.';
  static String get subscriptionPlanBonusHelp => _ar
      ? 'تُسجل قيمة المكافأة في رصيد الاشتراك بحسب النوع المحدد. لا تغيّر عدد الأكواب؛ تحقق من طريقة استخدام رصيد المكافأة قبل ضبطه.'
      : 'The bonus value is recorded in the subscription balance using the selected type. It does not change cup count; verify how the bonus balance is used before configuring it.';
  static String get subscriptionPlanBonusExpiryHelp => _ar
      ? 'عند التفعيل ينتهي رصيد المكافأة مع نهاية دورة الاشتراك.'
      : 'When enabled, the bonus balance expires at the end of the subscription cycle.';
  static String get subscriptionPlanAutoRenewSupportHelp => _ar
      ? 'هذا يتيح إظهار خيار التجديد للعميل حيثما كان مدعومًا، لكنه لا ينفذ تحصيلًا أو تجديدًا تلقائيًا مجدولًا.'
      : 'This allows the customer renewal option where supported; it does not charge or schedule an automatic renewal.';
  static String get subscriptionPlanRenewalHelp => _ar
      ? 'هذا يحدد سياسة الباقة ودعمها فقط. لا ينفذ هذا الإعداد تحصيلًا أو تجديدًا تلقائيًا مجدولًا.'
      : 'This records the plan policy and support only. It does not itself charge or schedule an automatic renewal.';
  static String get subscriptionPlanProductScopeHelp => _ar
      ? 'عند اختيار منتجات محددة، يتحول مجموع كمياتها تلقائيًا إلى رصيد الأكواب للدورة. يمكن استهلاك الرصيد من أي منتج في القائمة، ويُخصم كوب لكل وحدة.'
      : 'For selected products, their total quantities automatically set the cycle cup balance. The shared balance can be used on any listed product, with one cup deducted per unit.';
  static String get subscriptionPlanBranchScopeHelp => _ar
      ? 'نطاق الفروع المعروض هنا للقراءة فقط؛ لا يمكن تغيير الفروع من هذا النموذج.'
      : 'The branch scope shown here is read-only; branches cannot be changed in this form.';
  static String get subscriptionPlanBenefitsSection =>
      _ar ? 'المزايا والتجديد' : 'Perks and renewal';
  static String get subscriptionPlanBonusType =>
      _ar ? 'نوع المكافأة' : 'Bonus type';
  static String get subscriptionPlanBonusNone => _ar ? 'بدون' : 'None';
  static String get subscriptionPlanBonusPercent => _ar ? 'نسبة' : 'Percent';
  static String get subscriptionPlanBonusFixed =>
      _ar ? 'مبلغ ثابت' : 'Fixed amount';
  static String get subscriptionPlanBonusPoints => _ar ? 'نقاط' : 'Points';
  static String get subscriptionPlanBonusValue =>
      _ar ? 'قيمة المكافأة' : 'Bonus value';
  static String get subscriptionPlanBonusExpires =>
      _ar ? 'تنتهي المكافأة مع الدورة' : 'Bonus expires with the cycle';
  static String get subscriptionPlanRenewalPolicy =>
      _ar ? 'طريقة التجديد' : 'Renewal policy';
  static String get subscriptionPlanRenewalManual => _ar ? 'يدوي' : 'Manual';
  static String get subscriptionPlanRenewalAuto => _ar ? 'تلقائي' : 'Automatic';
  static String get subscriptionPlanAutoRenewSupported =>
      _ar ? 'تدعم التجديد التلقائي' : 'Supports auto renew';
  static String get subscriptionPlanVisibilitySection =>
      _ar ? 'العرض للعملاء' : 'Customer visibility';
  static String get subscriptionPlanActiveLabel =>
      _ar ? 'الباقة مفعّلة' : 'Plan is active';
  static String get subscriptionPlanForSaleLabel =>
      _ar ? 'معروضة للبيع للعملاء' : 'Available for sale';
  static String get subscriptionPlanActiveHint => _ar
      ? 'عند الإيقاف تختفي الباقة من التطبيق ولا تُقبل اشتراكات جديدة.'
      : 'A paused plan disappears from the app and accepts no new subscriptions.';
  static String get subscriptionPlanForSaleHint => _ar
      ? 'عند إخفائها تبقى الاشتراكات الحالية كما هي.'
      : 'Hiding the plan keeps existing subscriptions untouched.';
  static String get subscriptionPlanRequired =>
      _ar ? 'هذا الحقل مطلوب.' : 'This field is required.';
  static String get subscriptionPlanInvalidCode => _ar
      ? 'استخدم حروفًا إنجليزية أو أرقامًا أو - أو _ فقط (حرفان على الأقل).'
      : 'Use English letters, digits, - or _ only (at least two characters).';
  static String get subscriptionPlanInvalidNumber =>
      _ar ? 'أدخل رقمًا صحيحًا.' : 'Enter a valid number.';
  static String get subscriptionPlanInvalidCurrency => _ar
      ? 'استخدم رمز عملة من ٣ حروف مثل SAR.'
      : 'Use a 3-letter currency code such as SAR.';
  static String get subscriptionPlanInvalidPrice =>
      _ar ? 'أدخل سعرًا صحيحًا.' : 'Enter a valid price.';
  static String get subscriptionPlanInvalidDays => _ar
      ? 'يجب أن تكون المدة يومًا واحدًا على الأقل.'
      : 'The duration must be at least one day.';
  static String subscriptionPlanSubscribersValue(String total, String active) =>
      _ar
      ? '$total مشترك · $active نشط'
      : '$total subscribers · $active active';
  static String subscriptionPlanActiveCount(String active) =>
      _ar ? '$active نشط' : '$active active';
  static String subscriptionPlanRolloverValue(String cups) =>
      _ar ? 'ترحيل حتى $cups أكواب' : 'Roll over up to $cups cups';
  static String get subscriptionPlanPointsUnit => _ar ? 'نقطة' : 'points';
  static String get subscriptionPlanAllBranches =>
      _ar ? 'كل الفروع' : 'All branches';
  static String get subscriptionPlanSelectedBranches =>
      _ar ? 'فروع محددة' : 'Selected branches';
  static String get subscriptionPlanAllProducts =>
      _ar ? 'كل المنتجات' : 'All products';
  static String get subscriptionPlanSelectedProducts =>
      _ar ? 'منتجات محددة' : 'Selected products';
  static String get subscriptionPlanProductsSection =>
      _ar ? 'منتجات الباقة' : 'Plan products';
  static String get subscriptionPlanProductsHint => _ar
      ? 'حدّد المنتجات التي يمكن استبدال أكواب الباقة بها، أو اتركها لتشمل كل منتجات القائمة.'
      : 'Choose which products plan cups can be redeemed against, or keep every menu product.';
  static String get subscriptionPlanProductsAllHint => _ar
      ? 'رصيد الأكواب واحد للباقة كلها، ويُستخدم مع أي منتج متاح؛ كوب واحد لكل وحدة.'
      : 'The cup balance is shared by the whole plan and can be used for any available product; one cup per unit.';
  static String get subscriptionPlanProductsSelectedHint => _ar
      ? 'حدد الأصناف وكمياتها داخل الباقة. إجمالي الكميات هو رصيد الأكواب المتاح في كل دورة، ويُخصم كوب واحد لكل وحدة مستهلكة.'
      : 'Set each included product and its quantity. Their total becomes the cups available each cycle; one cup is deducted per unit used.';
  static String subscriptionPlanPackageCupTotal(int count) => _ar
      ? 'إجمالي رصيد الدورة: $count كوب'
      : 'Total cycle balance: $count cups';
  static String subscriptionPlanProductsSelectedCount(int count) =>
      _ar ? 'محدد: $count' : 'Selected: $count';
  static String get subscriptionPlanProductsChoose =>
      _ar ? 'اختيار المنتجات' : 'Choose products';
  static String get subscriptionPlanProductsChange =>
      _ar ? 'تعديل الاختيار' : 'Change selection';
  static String get subscriptionPlanProductsNoneSelected =>
      _ar ? 'لم يتم اختيار منتجات بعد.' : 'No products selected yet.';
  static String get subscriptionPlanProductsRequired => _ar
      ? 'اختر منتجًا واحدًا على الأقل، أو اجعل الباقة تشمل كل المنتجات.'
      : 'Choose at least one product, or include all products.';
  static String get subscriptionPlanProductsLoading =>
      _ar ? 'جارٍ تحميل المنتجات...' : 'Loading products...';
  static String get subscriptionPlanProductsLoadFailed =>
      _ar ? 'تعذر تحميل المنتجات.' : 'Products could not be loaded.';
  static String get subscriptionPlanProductsEmptyCatalog => _ar
      ? 'لا توجد منتجات في الكتالوج بعد.'
      : 'There are no products in the catalog yet.';
  static String get subscriptionPlanProductsSaveMissing => _ar
      ? 'أضف منتجًا واحدًا على الأقل للباقة.'
      : 'Add at least one product to the plan.';
  static String get subscriptionPlanProductsSaveInvalid => _ar
      ? 'تعذر حفظ المنتجات المحددة. حدّث القائمة وحاول مرة أخرى.'
      : 'The selected products could not be saved. Refresh and try again.';
  static String get subscriptionPlanProductPickerTitle =>
      _ar ? 'اختيار منتجات الباقة' : 'Select plan products';
  static String subscriptionPlanProductPickerSelected(int count) =>
      _ar ? 'تم اختيار $count' : '$count selected';
  static String get subscriptionPlanProductPickerApply =>
      _ar ? 'تأكيد الاختيار' : 'Apply selection';
  static String get subscriptionPlanProductInactive =>
      _ar ? 'غير نشط' : 'Inactive';
  static String get subscriptionPlanProductRemove =>
      _ar ? 'إزالة من الباقة' : 'Remove from plan';
  static String get subscriptionPlanProductQuantity => _ar ? 'الكمية' : 'Qty';
  static String get subscriptionPlanDecreaseQuantity =>
      _ar ? 'تقليل الكمية' : 'Decrease quantity';
  static String get subscriptionPlanIncreaseQuantity =>
      _ar ? 'زيادة الكمية' : 'Increase quantity';

  // ---------- Loyalty ----------
  static String get loyaltyDescription => _ar
      ? 'حوّل منتجات المتجر إلى مكافآت بنقاط، وتابع أرصدة العملاء وحركات النقاط من مكان واحد.'
      : 'Turn catalog products into point rewards, and follow every member balance and points movement in one place.';
  static String get loyaltyAddReward => _ar ? 'إضافة مكافأة' : 'Add reward';
  static String get loyaltyMetricMembers =>
      _ar ? 'أعضاء البرنامج' : 'Loyalty members';
  static String get loyaltyMetricPointsOutstanding =>
      _ar ? 'نقاط لدى العملاء' : 'Customer points';
  static String get loyaltyMetricRedemptions =>
      _ar ? 'عمليات الاستبدال' : 'Redemptions';
  static String get loyaltyMetricActiveRewards =>
      _ar ? 'مكافآت نشطة' : 'Active rewards';
  static String get loyaltyProgramTitle =>
      _ar ? 'برنامج كسب النقاط' : 'Points earning program';
  static String get loyaltyProgramNoRule => _ar
      ? 'لا توجد قواعد ولاء معرّفة بعد.'
      : 'No loyalty rules are defined yet.';
  static String get loyaltyProgramEarnRateLabel =>
      _ar ? 'معدل الكسب' : 'Earning rate';
  static String get loyaltyProgramPointValueLabel =>
      _ar ? 'قيمة مرجعية للنقطة' : 'Point value (reference only)';
  static String get loyaltyProgramValidityLabel =>
      _ar ? 'الصلاحية' : 'Validity';
  static String get loyaltyProgramOngoing => _ar ? 'ساري' : 'Ongoing';
  static String get loyaltyProgramScheduled => _ar ? 'مجدول' : 'Scheduled';
  static String get loyaltyProgramExpired => _ar ? 'منتهي' : 'Expired';
  static String loyaltyProgramEarnRate(String points, String amount) => _ar
      ? '$points نقطة لكل $amount ${S.currency}'
      : '$points points per $amount ${S.currency}';
  static String loyaltyProgramPointValue(String amount) =>
      _ar ? '$amount ${S.currency} للنقطة' : '$amount ${S.currency} per point';
  static String loyaltyProgramEndsOn(String date) =>
      _ar ? 'ينتهي في $date' : 'Ends $date';
  static String get loyaltyProgramEdit =>
      _ar ? 'تعديل البرنامج' : 'Edit program';
  static String get loyaltyProgramSetup =>
      _ar ? 'إعداد البرنامج' : 'Set up program';
  static String get loyaltyProgramEditTooltip =>
      _ar ? 'تعديل برنامج النقاط' : 'Edit points program';
  static String get loyaltyProgramDialogTitle =>
      _ar ? 'برنامج كسب النقاط' : 'Points earning program';
  static String get loyaltyProgramDialogIntro => _ar
      ? 'تحكّم في معدل كسب النقاط وقيمة النقطة، وعاين العائد قبل تفعيل البرنامج أو حفظ التغييرات.'
      : 'Control the points earning rate and point value, then preview the return before activating the program or saving changes.';
  static String get loyaltyProgramRateField =>
      _ar ? 'نقاط لكل ريال' : 'Points per SAR';
  static String get loyaltyProgramRateHint => _ar ? 'مثال: ١' : 'For example 1';
  static String get loyaltyProgramRateHelp => _ar
      ? 'تُضرب قيمة المنتجات بعد الخصم في هذا المعدل، ثم تُقرّب النقاط إلى الأسفل. لا تشمل الضريبة أو التوصيل.'
      : 'The discounted merchandise subtotal is multiplied by this rate, then rounded down to whole points. Tax and delivery are excluded.';
  static String get loyaltyProgramRateTooltip => _ar
      ? 'معدل الكسب ينطبق على الطلبات الجديدة فقط. الإلغاء يعكس النقاط المكتسبة للطلب.'
      : 'The earning rate applies to new orders only. Cancelling an order reverses its earned points.';
  static String get loyaltyProgramPresetsLabel => _ar
      ? 'معدلات سريعة — أو أدخل أي قيمة مخصصة'
      : 'Quick rates — or enter any custom value';
  static String loyaltyProgramPreset(double rate) => _ar
      ? '${loyaltyRateLabel(rate)} نقطة / ريال'
      : '${loyaltyRateLabel(rate)} pts / SAR';
  static String loyaltyRateLabel(double rate) {
    final text = rate == rate.roundToDouble()
        ? rate.toStringAsFixed(0)
        : rate
              .toStringAsFixed(4)
              .replaceFirst(RegExp(r'0+$'), '')
              .replaceFirst(RegExp(r'\.$'), '');
    return text;
  }

  static String get loyaltyProgramPreviewAmountLabel =>
      _ar ? 'جرّب قيمة طلب مختلفة' : 'Try a different order amount';
  static String get loyaltyProgramPreviewAmountHint =>
      _ar ? 'مثال: ١٠٠' : 'e.g. 100';
  static String loyaltyProgramPreviewReturn(String percent) => _ar
      ? 'تقدير مرجعي فقط: $percent٪ من الطلب، وليس خصمًا نقديًا مطبقًا'
      : 'Reference estimate only: $percent% of the order, not an applied cash discount';
  static String get loyaltyProgramChangeImpact => _ar
      ? 'تُحسب النقاط على قيمة المنتجات بعد الخصم وقبل الضريبة والتوصيل، وتُقرّب إلى الأسفل. التغيير يطبّق على الطلبات الجديدة فقط؛ لا تتغير الأرصدة والطلبات السابقة.'
      : 'Points use the discounted merchandise subtotal before tax and delivery, rounded down. Changes affect new orders only; existing balances and past orders are unchanged.';
  static String get loyaltyProgramValueField =>
      _ar ? 'قيمة النقطة (${S.currency})' : 'Point value (${S.currency})';
  static String get loyaltyProgramValueHint =>
      _ar ? 'مثال: ٠٫٠٥' : 'For example 0.05';
  static String get loyaltyProgramValueHelp => _ar
      ? 'قيمة مرجعية للنقطة. لا تُستخدم حاليًا لحساب خصم نقدي؛ الاستبدال الفعلي يستخدم تكلفة نقاط ثابتة لكل مكافأة.'
      : 'A reference value only. It is not currently used to calculate a cash discount; redemption uses each reward’s fixed points cost.';
  static String get loyaltyProgramValueTooltip => _ar
      ? 'تغيير القيمة لا يغيّر استبدال المكافآت الحالي؛ لكل مكافأة تكلفة نقاط ثابتة.'
      : 'Changing this value does not change current reward redemption; each reward has a fixed points cost.';
  static String get loyaltyProgramPreviewTitle =>
      _ar ? 'معاينة مباشرة' : 'Live preview';
  static String loyaltyProgramPreviewEarn(String amount, String points) => _ar
      ? 'طلب بقيمة $amount يكسب $points نقطة'
      : 'An order of $amount earns $points points';
  static String loyaltyProgramPreviewWorth(String points, String amount) => _ar
      ? '$points نقطة — قيمة مرجعية $amount، وليست مبلغ استرداد نقدي'
      : '$points points — reference value $amount, not a cash redemption amount';
  static String get loyaltyProgramPreviewPending => _ar
      ? 'أدخل قيمة طلب موجبة لعرض النقاط المكتسبة.'
      : 'Enter a positive order amount to preview the points earned.';
  static String get loyaltyProgramInvalidPreviewAmount => _ar
      ? 'أدخل قيمة موجبة لا تتجاوز ١٬٠٠٠٬٠٠٠.'
      : 'Enter a positive amount no greater than 1,000,000.';
  static String get loyaltyProgramActiveTitle =>
      _ar ? 'البرنامج مفعّل' : 'Program is active';
  static String get loyaltyProgramActiveHelp => _ar
      ? 'عند الإيقاف يتوقف كسب النقاط من الطلبات الجديدة مع بقاء أرصدة العملاء.'
      : 'Turning the program off stops new orders from earning points while keeping every balance.';
  static String get loyaltyProgramSaveAction =>
      _ar ? 'حفظ البرنامج' : 'Save program';
  static String get loyaltyProgramSaving => _ar ? 'جارٍ الحفظ...' : 'Saving...';
  static String get loyaltyProgramSaved =>
      _ar ? 'تم تحديث برنامج النقاط.' : 'The points program was updated.';
  static String get loyaltyProgramInvalidRate => _ar
      ? 'أدخل معدلًا أكبر من صفر وحتى ١٠٠٠، وبحد أقصى ٤ منازل عشرية.'
      : 'Enter a rate greater than zero and up to 1000, with at most 4 decimal places.';
  static String get loyaltyProgramInvalidValue => _ar
      ? 'أدخل قيمة من صفر إلى ١٠٠٠، وبحد أقصى منزلتين عشريتين.'
      : 'Enter a value from 0 to 1000, with at most 2 decimal places.';
  static String get loyaltyProgramNotFound => _ar
      ? 'لم يعد برنامج النقاط موجودًا. حدّث الصفحة وحاول مرة أخرى.'
      : 'The points program no longer exists. Refresh and try again.';
  static String get loyaltyProgramSaveFailed => _ar
      ? 'تعذر حفظ برنامج النقاط. حاول مرة أخرى.'
      : 'The points program could not be saved. Please try again.';
  static String get loyaltyTabRewards => _ar ? 'المكافآت' : 'Rewards';
  static String get loyaltyTabMembers => _ar ? 'الأعضاء' : 'Members';
  static String get loyaltyTabActivity =>
      _ar ? 'سجل الحركات' : 'Points activity';
  static String get loyaltyRewardsSearchHint => _ar
      ? 'ابحث باسم المنتج أو الباقة أو الاشتراك...'
      : 'Search by product, bundle or plan...';
  static String get loyaltyMembersSearchHint => _ar
      ? 'ابحث بالاسم أو البريد أو الهاتف...'
      : 'Search by name, email or phone...';
  static String get loyaltyActivitySearchHint =>
      _ar ? 'ابحث في حركات النقاط...' : 'Search points movements...';
  static String get loyaltyExcelImportHint => _ar
      ? 'صدّر قائمة الأعضاء، وعدّل عمود «رصيد النقاط الحالي» ثم ارفع الملف. سيضبط النظام الرصيد ويسجّل فرق التغيير. إعادة رفع الملف نفسه لا تكرر التعديل. عرّف العميل بالمعرّف أو الهاتف أو البريد الإلكتروني.'
      : 'Export the members, edit “Current Points Balance”, then upload the file. The system sets each balance and records the difference. Uploading the same file again will not repeat the change. Identify each member by ID, phone or email.';
  static String get loyaltyExcelIdentifierRequired => _ar
      ? 'أضف عمود معرّف العميل أو رقم الهاتف أو البريد الإلكتروني.'
      : 'Include a Customer ID, Phone Number or Email column.';
  static String get loyaltyExcelInvalidBalance => _ar
      ? 'أدخل رصيد نقاط صحيحًا من صفر إلى ١٬٠٠٠٬٠٠٠.'
      : 'Enter a whole points balance from 0 to 1,000,000.';
  static String get loyaltyExcelMemberNotFound => _ar
      ? 'لم يتم العثور على عضو الولاء المطابق.'
      : 'No matching loyalty member was found.';
  static String get loyaltyExcelAmbiguousMember => _ar
      ? 'بيانات العميل تطابق أكثر من عضو.'
      : 'The customer details match more than one member.';
  static String get loyaltyExcelIdentityMismatch => _ar
      ? 'معرّف العميل ورقم الهاتف أو البريد لا تخص العضو نفسه.'
      : 'The ID, phone number or email do not belong to the same member.';
  static String get loyaltyExcelDuplicateMember => _ar
      ? 'العضو مكرر في الملف؛ اترك له صفًا واحدًا فقط.'
      : 'This member appears more than once. Keep only one row for this member.';
  static String get loyaltyExcelNoteTooLong => _ar
      ? 'الملاحظة يجب ألا تتجاوز ٥٠٠ حرف.'
      : 'The note must be no longer than 500 characters.';
  static String get loyaltyExcelAdjustmentFailed => _ar
      ? 'تعذر تحديث رصيد النقاط.'
      : 'The points balance could not be updated.';
  static String get loyaltyExcelUpdatedCount =>
      _ar ? 'أرصدة تم تحديثها' : 'Balances updated';
  static String get loyaltyExcelUnchangedCount =>
      _ar ? 'أرصدة كما هي' : 'Balances unchanged';
  static String get loyaltyExcelFailedCount =>
      _ar ? 'صفوف لم تُحفظ' : 'Rows not applied';
  static String get loyaltyExcelImportNote =>
      _ar ? 'تحديث رصيد من Excel' : 'Points balance imported from Excel';
  static String get loyaltyRewardFilter =>
      _ar ? 'تصفية المكافآت' : 'Filter rewards';
  static String get loyaltyRewardFilterAll =>
      _ar ? 'كل المكافآت' : 'All rewards';
  static String get loyaltyRewardFilterActive => _ar ? 'نشطة' : 'Active';
  static String get loyaltyRewardFilterPaused => _ar ? 'متوقفة' : 'Paused';
  static String get loyaltyRewardFilterOutOfStock =>
      _ar ? 'نفدت الكمية' : 'Out of stock';
  static String get loyaltyMemberFilter =>
      _ar ? 'تصفية الأعضاء' : 'Filter members';
  static String get loyaltyMemberFilterAll =>
      _ar ? 'كل الأعضاء' : 'All members';
  static String get loyaltyMemberFilterWithPoints =>
      _ar ? 'لديهم نقاط' : 'With points';
  static String get loyaltyMemberFilterNoPoints =>
      _ar ? 'بدون نقاط' : 'No points';
  static String get loyaltyActivityFilter =>
      _ar ? 'تصفية الحركات' : 'Filter activity';
  static String get loyaltyActivityFilterAll =>
      _ar ? 'كل الحركات' : 'All activity';
  static String get loyaltyActivityReasonEarn =>
      _ar ? 'نقاط من طلب' : 'Earned on order';
  static String get loyaltyActivityReasonRedeem =>
      _ar ? 'استبدال مكافأة' : 'Reward redemption';
  static String get loyaltyActivityReasonAdjustment =>
      _ar ? 'تعديل يدوي' : 'Manual adjustment';
  static String get loyaltyActivityReasonExpire =>
      _ar ? 'نقاط منتهية' : 'Points expired';
  static String get loyaltyActivityReasonRefund => _ar ? 'استرداد' : 'Refund';
  static String get loyaltyActivityReasonOther =>
      _ar ? 'حركة نقاط' : 'Points movement';
  static String get loyaltyNoRewards => _ar
      ? 'لا توجد مكافآت بعد. أضف أول منتج أو باقة أو اشتراك ليصبح قابلًا للاستبدال بالنقاط.'
      : 'No rewards yet. Add the first product, bundle or plan customers can redeem with points.';
  static String get loyaltyNoRewardsMatches => _ar
      ? 'لا توجد مكافآت مطابقة لهذا البحث أو التصفية.'
      : 'No rewards match this search or filter.';
  static String get loyaltyNoMembers =>
      _ar ? 'لا يوجد أعضاء في برنامج الولاء بعد.' : 'No loyalty members yet.';
  static String get loyaltyNoMembersMatches => _ar
      ? 'لا يوجد أعضاء مطابقون لهذا البحث أو التصفية.'
      : 'No members match this search or filter.';
  static String get loyaltyNoActivity =>
      _ar ? 'لا توجد حركات نقاط بعد.' : 'No points activity yet.';
  static String get loyaltyNoActivityMatches => _ar
      ? 'لا توجد حركات مطابقة لهذا البحث أو التصفية.'
      : 'No activity matches this search or filter.';
  static String loyaltyRowsRewards(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count مكافأة'
      : 'Showing $from–$to of $count rewards';
  static String loyaltyRowsMembers(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count عضوًا'
      : 'Showing $from–$to of $count members';
  static String loyaltyRowsActivity(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count حركة'
      : 'Showing $from–$to of $count movements';
  static String loyaltyPoints(int points) => _ar
      ? (points == 1 ? 'نقطة واحدة' : '$points نقطة')
      : (points == 1 ? '1 point' : '$points points');
  static String loyaltyPointsEarned(int points) =>
      _ar ? '+$points نقطة' : '+$points points';
  static String loyaltyPointsSpent(int points) =>
      _ar ? '−$points نقطة' : '−$points points';
  static String get loyaltyPointUnit => _ar ? 'نقطة' : 'pts';
  static String get loyaltyRewardCouponTag => _ar ? 'مكافأة' : 'Reward';
  static String get loyaltyRewardCouponCost =>
      _ar ? 'تكلفة الاستبدال' : 'Redemption cost';
  static String get loyaltyRewardStockUnlimited =>
      _ar ? 'كمية غير محدودة' : 'Unlimited quantity';
  static String loyaltyRewardStockRemaining(int count) => _ar
      ? (count == 1 ? 'متاحة مرة واحدة' : 'متبقي $count')
      : (count == 1 ? '1 redemption left' : '$count redemptions left');
  static String get loyaltyRewardOutOfStock =>
      _ar ? 'نفدت الكمية' : 'Out of stock';
  static String loyaltyRewardRedemptions(int count) => _ar
      ? (count == 1 ? 'استُبدلت مرة واحدة' : 'استُبدلت $count مرات')
      : (count == 1 ? 'Redeemed once' : 'Redeemed $count times');
  static String get loyaltyRewardNeverRedeemed =>
      _ar ? 'لم تُستبدل بعد' : 'Never redeemed';
  static String get loyaltyRewardPaused => _ar ? 'متوقفة' : 'Paused';
  static String get loyaltyRewardActiveLabel => _ar ? 'نشطة' : 'Active';
  static String get loyaltyRewardUnavailable =>
      _ar ? 'الهدف غير متاح' : 'Target unavailable';
  static String get loyaltyRewardMenuTooltip =>
      _ar ? 'خيارات المكافأة' : 'Reward options';
  static String get loyaltyRewardEdit => _ar ? 'تعديل المكافأة' : 'Edit reward';
  static String get loyaltyRewardPause =>
      _ar ? 'إيقاف المكافأة' : 'Pause reward';
  static String get loyaltyRewardActivate =>
      _ar ? 'تفعيل المكافأة' : 'Activate reward';
  static String get loyaltyRewardDelete =>
      _ar ? 'حذف المكافأة' : 'Delete reward';
  static String get loyaltyRewardBasePriceLabel =>
      _ar ? 'سعر الهدف' : 'Target price';
  static String get loyaltyRewardStockLabel => _ar ? 'المخزون' : 'Stock';
  static String get loyaltyRewardDialogAddTitle =>
      _ar ? 'مكافأة جديدة' : 'New reward';
  static String get loyaltyRewardDialogEditTitle =>
      _ar ? 'تعديل المكافأة' : 'Edit reward';
  static String get loyaltyRewardTargetSection =>
      _ar ? 'نوع المكافأة والهدف' : 'Reward type and target';
  static String get loyaltyRewardTypeProduct => _ar ? 'منتج' : 'Product';
  static String get loyaltyRewardTypeBundle => _ar ? 'باقة' : 'Bundle';
  static String get loyaltyRewardTypePlan => _ar ? 'اشتراك' : 'Subscription';
  static String get loyaltyRewardProductHint => _ar
      ? 'يستبدل العميل هذا المنتج من تطبيق العميل مقابل النقاط المحددة.'
      : 'Customers redeem this product from the client app for the points you set.';
  static String get loyaltyRewardBundleHint => _ar
      ? 'يستبدل العميل الباقة كاملة وتُضاف منتجاتها إلى سلة الفرع مقابل النقاط المحددة.'
      : 'Customers redeem the whole bundle and its products are added to the branch cart for the points you set.';
  static String get loyaltyRewardPlanHint => _ar
      ? 'تُفعّل للعميل دورة اشتراك جديدة في هذا الاشتراك مقابل النقاط المحددة.'
      : 'Customers start a new cycle of this subscription plan for the points you set.';
  static String get loyaltyRewardTargetChoose =>
      _ar ? 'اختيار الهدف' : 'Choose target';
  static String get loyaltyRewardTargetChange =>
      _ar ? 'تغيير الهدف' : 'Change target';
  static String get loyaltyRewardTargetMissing =>
      _ar ? 'اختر هدفًا للمكافأة.' : 'Choose a target for this reward.';
  static String get loyaltyRewardTargetPickerTitle =>
      _ar ? 'اختيار هدف المكافأة' : 'Choose reward target';
  static String get loyaltyRewardTargetSearchHint =>
      _ar ? 'ابحث بالاسم أو الكود...' : 'Search by name or code...';
  static String loyaltyRewardTargetAlreadyRewardPoints(int points) =>
      _ar ? 'مكافأة موجودة بـ $points نقطة' : 'Reward exists at $points points';
  static String get loyaltyRewardProductArchived =>
      _ar ? 'منتج مؤرشف' : 'Archived product';
  static String get loyaltyRewardPointsSection =>
      _ar ? 'النقاط والمخزون' : 'Points and stock';
  static String get loyaltyRewardPointsLabel =>
      _ar ? 'تكلفة المكافأة بالنقاط' : 'Reward cost in points';
  static String get loyaltyRewardPointsHint =>
      _ar ? 'مثال: 100' : 'For example 100';
  static String get loyaltyRewardPointsHelp => _ar
      ? 'عدد النقاط التي تُخصم من العميل عند استبدال المكافأة. هذه تكلفة ثابتة ولا تُحسب من قيمة النقطة في إعداد البرنامج.'
      : 'Points deducted when the reward is redeemed. This is a fixed cost, not calculated from the program point value.';
  static String get loyaltyRewardStockLabelOptional =>
      _ar ? 'الكمية المتاحة (اختياري)' : 'Available quantity (optional)';
  static String get loyaltyRewardStockHint => _ar
      ? 'اتركه فارغًا لكمية غير محدودة'
      : 'Leave empty for unlimited quantity';
  static String get loyaltyRewardStockHelp => _ar
      ? 'حدّد عدد مرات الاستبدال المتاحة، أو اتركه فارغًا بلا حد.'
      : 'Limit how many times the reward can be redeemed, or leave it empty for no limit.';
  static String get loyaltyRewardPointsTooltip => _ar
      ? 'تُخصم هذه النقاط عند تأكيد استبدال المكافأة، ولا تعتمد على قيمة النقطة المرجعية.'
      : 'These points are deducted when the reward is redeemed and do not use the reference point value.';
  static String get loyaltyRewardStockTooltip => _ar
      ? 'الكمية اختيارية: اتركها فارغة لعدم تطبيق حد للمخزون.'
      : 'Stock is optional: leave it blank for no redemption limit.';
  static String get loyaltyRewardActiveTitle =>
      _ar ? 'المكافأة متاحة للعملاء' : 'Reward is available to customers';
  static String get loyaltyRewardActiveHelp => _ar
      ? 'عند الإيقاف تبقى المكافأة محفوظة ولا تظهر للعملاء.'
      : 'Pausing keeps the reward saved but hides it from customers.';
  static String get loyaltyRewardSaveAction =>
      _ar ? 'حفظ المكافأة' : 'Save reward';
  static String get loyaltyRewardSaving => _ar ? 'جارٍ الحفظ...' : 'Saving...';
  static String get loyaltyRewardSaved =>
      _ar ? 'تم حفظ المكافأة.' : 'The reward was saved.';
  static String get loyaltyRewardDeleted =>
      _ar ? 'تم حذف المكافأة.' : 'The reward was deleted.';
  static String get loyaltyRewardActivated =>
      _ar ? 'تم تفعيل المكافأة.' : 'The reward was activated.';
  static String get loyaltyRewardPausedSuccess =>
      _ar ? 'تم إيقاف المكافأة.' : 'The reward was paused.';
  static String get loyaltyRewardInvalidPoints => _ar
      ? 'أدخل عدد نقاط أكبر من صفر.'
      : 'Enter a points cost greater than zero.';
  static String get loyaltyRewardInvalidStock => _ar
      ? 'أدخل كمية صحيحة (صفر أو أكثر) أو اتركها فارغة.'
      : 'Enter a valid quantity (zero or more), or leave it empty.';
  static String get loyaltyRewardDuplicateTarget => _ar
      ? 'هذا الهدف مضاف إلى مكافأة أخرى بالفعل. عدّل المكافأة الحالية بدلًا من إضافة أخرى.'
      : 'This target already belongs to another reward. Edit that reward instead of adding a duplicate.';
  static String get loyaltyRewardInvalidTarget => _ar
      ? 'الهدف المحدد غير متاح. اختر هدفًا آخر.'
      : 'The selected target is unavailable. Choose another target.';
  static String get loyaltyRewardNotFound =>
      _ar ? 'لم تعد هذه المكافأة موجودة.' : 'This reward no longer exists.';
  static String get loyaltyRewardSaveFailed => _ar
      ? 'تعذر حفظ المكافأة. حاول مرة أخرى.'
      : 'The reward could not be saved. Please try again.';
  static String get loyaltyRewardActionFailed => _ar
      ? 'تعذر تحديث المكافأة. حاول مرة أخرى.'
      : 'The reward could not be updated. Please try again.';
  static String get loyaltyRewardDeleteTitle =>
      _ar ? 'حذف المكافأة؟' : 'Delete this reward?';
  static String loyaltyRewardDeleteMessage(String name) => _ar
      ? 'سيتم حذف "$name" من كتالوج المكافآت. يمكنك التراجع خلال ١٠ ثوانٍ من ظهور التنبيه.'
      : '"$name" will be removed from the rewards catalogue. You can undo within 10 seconds from the notification.';
  static String get loyaltyRewardDeleteConfirm =>
      _ar ? 'نعم، احذف المكافأة' : 'Yes, delete reward';
  static String get loyaltyRewardDeleteKeep =>
      _ar ? 'الاحتفاظ بالمكافأة' : 'Keep reward';
  static String get loyaltyRewardDeleteHasRedemptions => _ar
      ? 'لا يمكن حذف مكافأة استُبدلت من قبل. أوقفها بدلًا من ذلك للحفاظ على سجل العملاء.'
      : 'A reward that has been redeemed cannot be deleted. Pause it instead to keep the customer history.';
  static String get loyaltyRewardTargetUnavailableCannotActivate => _ar
      ? 'لا يمكن تفعيل مكافأة لهدف غير متاح.'
      : 'A reward for an unavailable target cannot be activated.';
  static String get loyaltyLoadFailed => _ar
      ? 'تعذر تحميل بيانات الولاء. حاول مرة أخرى.'
      : 'Loyalty data could not be loaded. Please try again.';
  static String get loyaltyProductsLoadFailed => _ar
      ? 'تعذر تحميل قائمة الأهداف.'
      : 'The target list could not be loaded.';
  static String get loyaltyProductsEmpty => _ar
      ? 'لا توجد منتجات أو باقات أو اشتراكات متاحة لإضافتها كمكافأة.'
      : 'There are no products, bundles or plans available to add as a reward.';
  static String get loyaltyNoTargetsFound =>
      _ar ? 'لا توجد نتائج مطابقة.' : 'No matching targets.';
  static String get loyaltyReadOnly => _ar
      ? 'لديك صلاحية عرض فقط لبيانات الولاء.'
      : 'You have view-only access to loyalty.';
  static String loyaltyActivityShowingNewest(int shown, int total) => _ar
      ? 'يتم عرض أحدث $shown من إجمالي $total حركة.'
      : 'Showing the newest $shown of $total movements.';
  static String get loyaltyMemberColumn => _ar ? 'العضو' : 'Member';
  static String get loyaltyBalanceColumn => _ar ? 'الرصيد' : 'Balance';
  static String get loyaltyLifetimeColumn =>
      _ar ? 'إجمالي المكتسب' : 'Lifetime';
  static String get loyaltyTierColumn => _ar ? 'المستوى' : 'Tier';
  static String get loyaltyLastActivityColumn =>
      _ar ? 'آخر نشاط' : 'Last activity';
  static String get loyaltyRedemptionsColumn =>
      _ar ? 'الاستبدالات' : 'Redemptions';
  static String get loyaltyMovementColumn => _ar ? 'الحركة' : 'Movement';
  static String get loyaltyPointsColumn => _ar ? 'النقاط' : 'Points';
  static String get loyaltyReasonColumn => _ar ? 'السبب' : 'Reason';
  static String get loyaltyReferenceColumn => _ar ? 'المرجع' : 'Reference';
  static String get loyaltyBalanceAfterColumn =>
      _ar ? 'الرصيد بعد' : 'Balance after';
  static String get loyaltyDateColumn => _ar ? 'التاريخ' : 'Date';
  static String get loyaltyTierBronze => _ar ? 'برونزي' : 'Bronze';
  static String get loyaltyTierSilver => _ar ? 'فضي' : 'Silver';
  static String get loyaltyTierGold => _ar ? 'ذهبي' : 'Gold';
  static String get loyaltyTierPlatinum => _ar ? 'بلاتيني' : 'Platinum';
  static String get loyaltyTierSettingsTitle =>
      _ar ? 'مستويات العضوية' : 'Membership tiers';
  static String get loyaltyTierSettingsDescription => _ar
      ? 'حدد الحد الأدنى من النقاط التراكمية للوصول إلى كل مستوى. تُحدّث مستويات الأعضاء تلقائيًا.'
      : 'Set the lifetime points required for each tier. Member tiers update automatically.';
  static String get loyaltyTierSettingsEdit =>
      _ar ? 'تعديل المستويات' : 'Edit tiers';
  static String get loyaltyTierMinimumPoints =>
      _ar ? 'النقاط التراكمية المطلوبة' : 'Lifetime points required';
  static String get loyaltyTierMinimumPointsHint =>
      _ar ? 'مثال: ٥٠٠' : 'For example 500';
  static String get loyaltyTierBronzeStartsAtZero =>
      _ar ? 'يبدأ من صفر نقطة' : 'Starts at 0 points';
  static String get loyaltyTierNotConfigured => _ar ? 'غير محدد' : 'Not set';
  static String get loyaltyTierSave => _ar ? 'حفظ المستويات' : 'Save tiers';
  static String get loyaltyTierSaved =>
      _ar ? 'تم حفظ مستويات العضوية' : 'Membership tiers saved';
  static String get loyaltyTierSaveFailed => _ar
      ? 'تعذر حفظ مستويات العضوية. حاول مرة أخرى.'
      : 'Could not save membership tiers. Please try again.';
  static String get loyaltyTierInvalidThresholds => _ar
      ? 'أدخل حدودًا صحيحة ومتزايدة لكل مستوى.'
      : 'Enter valid, increasing thresholds for every tier.';
  static String get loyaltyTierThresholdValidation => _ar
      ? 'يجب أن يكون حد كل مستوى أكبر من المستوى السابق.'
      : 'Each tier threshold must be higher than the previous tier.';
  static String loyaltyOrderReference(String number) =>
      _ar ? 'طلب #$number' : 'Order #$number';
  static String loyaltyRewardReference(String name) =>
      _ar ? 'مكافأة: $name' : 'Reward: $name';
  static String get loyaltyNoReference => '—';
  static String loyaltyCupsCount(int count) => _ar
      ? (count == 1 ? 'كوب واحد' : '$count أكواب')
      : (count == 1 ? '1 cup' : '$count cups');

  static String get couponsDescription => _ar
      ? 'أنشئ حملات خصم واضبط شروطها وتابع أداءها من مكان واحد.'
      : 'Build discount campaigns, control their rules and track performance in one place.';
  static String get couponsNew => _ar ? 'كوبون جديد' : 'New coupon';
  static String get couponsReadOnly => _ar
      ? 'لديك صلاحية العرض فقط، وإدارة الكوبونات تحتاج صلاحية الإعدادات.'
      : 'View-only access. Managing coupons requires the settings permission.';
  static String get couponsLoadFailed => _ar
      ? 'تعذر تحميل الكوبونات. حاول مرة أخرى.'
      : 'Coupons could not be loaded. Please try again.';
  static String get couponsMetricActive =>
      _ar ? 'كوبونات تعمل الآن' : 'Live coupons';
  static String get couponsMetricExpiring =>
      _ar ? 'تنتهي خلال 7 أيام' : 'Expiring in 7 days';
  static String get couponsMetricRedemptions =>
      _ar ? 'مرات الاستخدام' : 'Redemptions';
  static String get couponsMetricDiscountGiven =>
      _ar ? 'قيمة الخصومات' : 'Discounts given';
  static String get couponsMetricActiveHint =>
      _ar ? 'متاحة للعملاء الآن' : 'Available to customers now';
  static String get couponsMetricExpiringHint =>
      _ar ? 'تحتاج مراجعة قريبة' : 'Needs a quick review';
  static String get couponsMetricRedemptionsHint =>
      _ar ? 'إجمالي استخدامات الكوبونات' : 'Across all coupons';
  static String get couponsMetricDiscountGivenHint =>
      _ar ? 'ما وفّره العملاء' : 'Saved by customers';
  static String get couponsStatusActive => _ar ? 'نشط' : 'Active';
  static String get couponsStatusExpiringSoon =>
      _ar ? 'ينتهي قريبًا' : 'Expiring soon';
  static String get couponsStatusScheduled => _ar ? 'مجدول' : 'Scheduled';
  static String get couponsStatusExhausted =>
      _ar ? 'اكتمل استخدامه' : 'Exhausted';
  static String get couponsStatusExpired => _ar ? 'منتهي' : 'Expired';
  static String get couponsStatusPaused => _ar ? 'متوقف' : 'Paused';
  static String get couponsFilter => _ar ? 'تصفية الكوبونات' : 'Filter coupons';
  static String get couponsFilterAll => _ar ? 'كل الكوبونات' : 'All coupons';
  static String get couponsSearchHint => _ar
      ? 'ابحث بالكود أو الاسم أو التصنيف…'
      : 'Search by code, title or category…';
  static String couponsFilterOption(String label, int count) =>
      '$label ($count)';
  static String get couponsTableCoupon => _ar ? 'الكوبون' : 'Coupon';
  static String get couponsTableDiscount => _ar ? 'الخصم' : 'Discount';
  static String get couponsTableScope => _ar ? 'نطاق التطبيق' : 'Applies to';
  static String get couponsTableUsage => _ar ? 'الاستخدام' : 'Usage';
  static String get couponsTableGiven => _ar ? 'الخصم الممنوح' : 'Given';
  static String get couponsTableWindow => _ar ? 'الصلاحية' : 'Validity';
  static String get couponsTableStatus => _ar ? 'الحالة' : 'Status';
  static String get couponsEmpty =>
      _ar ? 'لا توجد كوبونات بعد' : 'No coupons yet';
  static String get couponsEmptyHint => _ar
      ? 'أنشئ أول كوبون لجذب العملاء وزيادة الطلبات.'
      : 'Create your first coupon to attract customers and increase orders.';
  static String get couponsNoMatches => _ar
      ? 'لا توجد كوبونات مطابقة للبحث أو التصفية.'
      : 'No coupons match your search or filter.';
  static String get couponsCopyCode => _ar ? 'نسخ الكود' : 'Copy code';
  static String get couponsCodeCopied =>
      _ar ? 'تم نسخ كود الكوبون.' : 'Coupon code copied.';
  static String get couponsMenuTooltip =>
      _ar ? 'خيارات الكوبون' : 'Coupon actions';
  static String get couponsEdit => _ar ? 'تعديل الكوبون' : 'Edit coupon';
  static String get couponsPause => _ar ? 'إيقاف مؤقت' : 'Pause';
  static String get couponsActivate => _ar ? 'تفعيل' : 'Activate';
  static String get couponsDelete => _ar ? 'حذف' : 'Delete';
  static String get couponsDeleteTitle =>
      _ar ? 'حذف الكوبون؟' : 'Delete coupon?';
  static String couponsDeleteMessage(String code) => _ar
      ? 'سيتم حذف الكوبون «$code» نهائيًا. يمكنك التراجع خلال ١٠ ثوانٍ من ظهور التنبيه.'
      : 'The coupon “$code” will be permanently deleted. You can undo within 10 seconds from the notification.';
  static String get couponsDeleteConfirm =>
      _ar ? 'حذف نهائي' : 'Delete permanently';
  static String get couponsDeleteHasRedemptions => _ar
      ? 'لا يمكن حذف كوبون استُخدم من قبل. أوقفه مؤقتًا للحفاظ على سجل الاستخدام.'
      : 'A coupon that has been redeemed cannot be deleted. Pause it to keep its history.';
  static String get couponsDeleteFailed => _ar
      ? 'تعذر حذف الكوبون. حاول مرة أخرى.'
      : 'The coupon could not be deleted. Please try again.';
  static String get couponsToggleFailed => _ar
      ? 'تعذر تحديث حالة الكوبون. حاول مرة أخرى.'
      : 'The coupon status could not be updated. Please try again.';
  static String couponsPausedToast(String code) =>
      _ar ? 'تم إيقاف «$code» مؤقتًا.' : '“$code” is now paused.';
  static String couponsActivatedToast(String code) =>
      _ar ? 'تم تفعيل «$code».' : '“$code” is now active.';
  static String couponsDeletedToast(String code) =>
      _ar ? 'تم حذف «$code».' : '“$code” was deleted.';
  static String get couponsNotFound =>
      _ar ? 'هذا الكوبون لم يعد موجودًا.' : 'This coupon no longer exists.';
  static String get couponsUnlimited => _ar ? 'بلا حد' : 'Unlimited';
  static String couponsPercentOff(String value) =>
      _ar ? 'خصم $value%' : '$value% off';
  static String couponsAmountOff(String value) =>
      _ar ? 'خصم $value' : '$value off';
  static String couponsMaxDiscount(String value) =>
      _ar ? 'حتى $value' : 'Up to $value';
  static String couponsMinOrder(String value) =>
      _ar ? 'الحد الأدنى للطلب $value' : 'Min. order $value';
  static String get couponsScopeAll => _ar ? 'كل المنتجات' : 'All products';
  static String get couponsScopeAllHint =>
      _ar ? 'ينطبق على كل منتجات المتجر' : 'Applies to the whole menu';
  static String couponsScopeCategories(int count) => _ar
      ? (count == 1 ? 'تصنيف واحد' : '$count تصنيفات')
      : (count == 1 ? '1 category' : '$count categories');
  static String couponsScopeProducts(int count) => _ar
      ? (count == 1 ? 'منتج واحد' : '$count منتجات')
      : (count == 1 ? '1 product' : '$count products');
  static String couponsUsageUsed(int count) => _ar
      ? (count == 1 ? 'استخدام واحد' : '$count استخدامات')
      : (count == 1 ? '1 use' : '$count uses');
  static String couponsUsageOf(int used, int limit) =>
      _ar ? '$used من $limit' : '$used of $limit';
  static String couponsRemaining(int count) =>
      _ar ? 'متبقي $count' : '$count left';
  static String couponsPerCustomer(int count) => _ar
      ? (count == 1 ? 'مرة واحدة لكل عميل' : '$count مرات لكل عميل')
      : (count == 1 ? 'Once per customer' : '$count per customer');
  static String get couponsNeverRedeemed =>
      _ar ? 'لم يُستخدم بعد' : 'Never redeemed';
  static String couponsLastUsed(String date) =>
      _ar ? 'آخر استخدام $date' : 'Last used $date';
  static String couponsUsedCount(int count) => _ar
      ? (count == 1 ? 'استخدام واحد' : '$count استخدامات')
      : (count == 1 ? '1 use' : '$count uses');
  static String get couponsNoEndDate =>
      _ar ? 'بلا تاريخ انتهاء' : 'No end date';
  static String couponsEndsOn(String date) =>
      _ar ? 'ينتهي $date' : 'Ends $date';
  static String couponsStartsOn(String date) =>
      _ar ? 'يبدأ $date' : 'Starts $date';
  static String get couponsExpiresToday => _ar ? 'ينتهي اليوم' : 'Ends today';
  static String get couponsExpiresTomorrow =>
      _ar ? 'ينتهي غدًا' : 'Ends tomorrow';
  static String couponsExpiresInDays(int days) =>
      _ar ? 'ينتهي خلال $days يوم' : 'Ends in $days days';
  static String couponsExpiredOn(String date) =>
      _ar ? 'انتهى $date' : 'Ended $date';
  static String couponsScheduledFor(String date) =>
      _ar ? 'يبدأ $date' : 'Starts $date';
  static String couponsWindowRange(String start, String end) =>
      _ar ? 'من $start إلى $end' : '$start → $end';
  static String couponsRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count كوبونًا'
      : 'Showing $from–$to of $count coupons';
  static String get couponsEditorCreate =>
      _ar ? 'إنشاء كوبون جديد' : 'Create a new coupon';
  static String get couponsEditorEdit =>
      _ar ? 'تعديل بيانات الكوبون' : 'Edit coupon details';
  static String get couponsEditorIntro => _ar
      ? 'اضبط التفاصيل وشروط الاستخدام، وستظهر المعاينة كما يراها العميل.'
      : 'Set the details and conditions; the preview shows exactly what customers see.';
  static String get couponsSectionIdentity =>
      _ar ? 'بيانات الكوبون' : 'Coupon details';
  static String get couponsSectionDiscount =>
      _ar ? 'قيمة الخصم' : 'Discount value';
  static String get couponsSectionScope => _ar ? 'نطاق التطبيق' : 'Applies to';
  static String get couponsSectionLimits =>
      _ar ? 'حدود الاستخدام' : 'Usage limits';
  static String get couponsSectionSchedule =>
      _ar ? 'جدولة الكوبون' : 'Schedule';
  static String get couponsCodeLabel => _ar ? 'كود الكوبون' : 'Coupon code';
  static String get couponsCodeHint =>
      _ar ? 'مثال: RAMADAN25' : 'e.g. RAMADAN25';
  static String get couponsCodeHelp => _ar
      ? 'من 3 إلى 32 حرفًا: حروف إنجليزية وأرقام وشرطة أو شرطة سفلية.'
      : '3–32 characters: letters, numbers, hyphen or underscore.';
  static String get couponsCodeGenerate => _ar ? 'توليد كود' : 'Generate code';
  static String get couponsTitleAr => _ar ? 'الاسم بالعربية' : 'Arabic title';
  static String get couponsTitleEn =>
      _ar ? 'الاسم بالإنجليزية' : 'English title';
  static String get couponsDescriptionAr =>
      _ar ? 'الوصف بالعربية (اختياري)' : 'Arabic description (optional)';
  static String get couponsDescriptionEn =>
      _ar ? 'الوصف بالإنجليزية (اختياري)' : 'English description (optional)';
  static String get couponsDiscountTypePercentage =>
      _ar ? 'نسبة مئوية' : 'Percentage';
  static String get couponsDiscountTypeFixed =>
      _ar ? 'مبلغ ثابت' : 'Fixed amount';
  static String get couponsDiscountValue =>
      _ar ? 'قيمة الخصم' : 'Discount value';
  static String get couponsMaxDiscountLabel =>
      _ar ? 'أقصى خصم (اختياري)' : 'Maximum discount (optional)';
  static String get couponsMaxDiscountHelp => _ar
      ? 'يحدّ الخصم النسبي بقيمة معينة.'
      : 'Caps a percentage discount at a set amount.';
  static String get couponsMinOrderLabel =>
      _ar ? 'أقل قيمة للطلب' : 'Minimum order';
  static String get couponsMinOrderHelp => _ar
      ? 'اتركه صفرًا ليُطبق على أي طلب.'
      : 'Leave at zero to apply to any order.';
  static String get couponsUsageLimitLabel =>
      _ar ? 'حد الاستخدام الإجمالي' : 'Total usage limit';
  static String get couponsUsageLimitHelp => _ar
      ? 'اتركه فارغًا ليصبح عدد الاستخدامات غير محدود.'
      : 'Leave empty to allow unlimited uses.';
  static String get couponsPerCustomerLabel =>
      _ar ? 'الحد لكل عميل' : 'Limit per customer';
  static String get couponsPerCustomerHelp => _ar
      ? 'أقصى عدد مرات يستطيع العميل الواحد استخدام الكوبون.'
      : 'The maximum number of times one customer can redeem it.';
  static String get couponsStartsAt => _ar ? 'يبدأ في' : 'Starts at';
  static String get couponsEndsAt => _ar ? 'ينتهي في' : 'Ends at';
  static String get couponsPickDate => _ar ? 'اختيار التاريخ' : 'Pick a date';
  static String get couponsClearDate => _ar ? 'مسح التاريخ' : 'Clear date';
  static String get couponsDateUnset => _ar ? 'غير محدد' : 'Not set';
  static String get couponsScopeCategoryOption =>
      _ar ? 'تصنيفات محددة' : 'Specific categories';
  static String get couponsScopeProductOption =>
      _ar ? 'منتجات محددة' : 'Specific products';
  static String get couponsChooseCategories =>
      _ar ? 'اختيار التصنيفات' : 'Choose categories';
  static String get couponsChooseProducts =>
      _ar ? 'اختيار المنتجات' : 'Choose products';
  static String get couponsChangeSelection =>
      _ar ? 'تغيير الاختيار' : 'Change selection';
  static String couponsSelectedCount(int count) =>
      _ar ? 'تم اختيار $count' : '$count selected';
  static String get couponsNoSelection =>
      _ar ? 'لم يتم اختيار أي عنصر بعد' : 'Nothing selected yet';
  static String get couponsPreviewTitle =>
      _ar ? 'معاينة العميل' : 'Customer preview';
  static String get couponsPreviewHint => _ar
      ? 'هكذا يظهر الكوبون في تطبيق العملاء.'
      : 'This is how the coupon appears in the customer app.';
  static String get couponsPreviewNoTitle =>
      _ar ? 'اسم الكوبون' : 'Coupon title';
  static String get couponsPreviewNoCode => 'CODE';
  static String get couponsPreviewDiscountLabel => _ar ? 'خصم' : 'OFF';
  static String get couponsScopeAllShort => _ar ? 'كل المتجر' : 'Entire store';
  static String get couponsScopeCategoriesShort =>
      _ar ? 'تصنيفات' : 'Categories';
  static String get couponsScopeProductsShort => _ar ? 'منتجات' : 'Products';
  static String get couponsSave => _ar ? 'حفظ الكوبون' : 'Save coupon';
  static String get couponsSaving => _ar ? 'جارٍ الحفظ...' : 'Saving...';
  static String get couponsSaveFailed => _ar
      ? 'تعذر حفظ الكوبون. حاول مرة أخرى.'
      : 'The coupon could not be saved. Please try again.';
  static String get couponsCreated =>
      _ar ? 'تم إنشاء الكوبون بنجاح.' : 'Coupon created.';
  static String get couponsUpdated =>
      _ar ? 'تم تحديث الكوبون بنجاح.' : 'Coupon updated.';
  static String get couponsActiveTitle =>
      _ar ? 'تشغيل الكوبون فورًا' : 'Make the coupon live';
  static String get couponsActiveHelp => _ar
      ? 'يمكن إيقافه مؤقتًا في أي وقت دون فقدان سجله.'
      : 'You can pause it anytime without losing its history.';
  static String get couponsErrorCode => _ar
      ? 'أدخل كودًا صحيحًا من 3 إلى 32 حرفًا.'
      : 'Enter a valid code of 3–32 characters.';
  static String get couponsErrorTitleAr =>
      _ar ? 'الاسم بالعربية مطلوب.' : 'Arabic title is required.';
  static String get couponsErrorTitleEn =>
      _ar ? 'الاسم بالإنجليزية مطلوب.' : 'English title is required.';
  static String get couponsErrorDiscount =>
      _ar ? 'أدخل قيمة خصم صحيحة.' : 'Enter a valid discount value.';
  static String get couponsErrorPercentage =>
      _ar ? 'نسبة الخصم يجب ألا تتجاوز 100%.' : 'Percentage cannot exceed 100.';
  static String get couponsErrorMaxDiscount => _ar
      ? 'أقصى خصم يجب أن يكون أكبر من صفر.'
      : 'Maximum discount must be greater than zero.';
  static String get couponsErrorMinOrder =>
      _ar ? 'أقل قيمة للطلب غير صحيحة.' : 'Minimum order is invalid.';
  static String get couponsErrorLimit =>
      _ar ? 'حدود الاستخدام غير صحيحة.' : 'Usage limits are invalid.';
  static String get couponsErrorPerCustomer => _ar
      ? 'الحد لكل عميل لا يمكن أن يزيد على الحد الإجمالي.'
      : 'The per-customer limit cannot exceed the total limit.';
  static String get couponsErrorWindow => _ar
      ? 'تاريخ الانتهاء يجب أن يكون بعد تاريخ البداية.'
      : 'The end date must be after the start date.';
  static String get couponsErrorScope =>
      _ar ? 'اختر عنصرًا واحدًا على الأقل.' : 'Choose at least one item.';
  static String get couponsErrorDuplicate => _ar
      ? 'هذا الكود مستخدم بالفعل. اختر كودًا آخر.'
      : 'This code is already in use. Choose another.';
  static String get couponsErrorNotFound =>
      _ar ? 'هذا الكوبون لم يعد موجودًا.' : 'This coupon no longer exists.';
  static String get couponsErrorPayload =>
      _ar ? 'تعذر حفظ البيانات. راجع الحقول.' : 'The data could not be saved.';
  static String get couponsErrorNumber =>
      _ar ? 'أدخل رقمًا صحيحًا.' : 'Enter a valid number.';
  static String get couponsPickerCategoriesTitle =>
      _ar ? 'اختيار التصنيفات' : 'Choose categories';
  static String get couponsPickerProductsTitle =>
      _ar ? 'اختيار المنتجات' : 'Choose products';
  static String get couponsPickerSearchCategories =>
      _ar ? 'ابحث في التصنيفات...' : 'Search categories...';
  static String get couponsPickerSearchProducts =>
      _ar ? 'ابحث باسم المنتج أو SKU...' : 'Search by product or SKU...';
  static String get couponsPickerEmpty =>
      _ar ? 'لا توجد عناصر متاحة.' : 'No items available.';
  static String get couponsPickerNoMatches =>
      _ar ? 'لا توجد نتائج مطابقة.' : 'No matches.';
  static String get couponsPickerSelectAll => _ar ? 'تحديد الكل' : 'Select all';
  static String get couponsPickerClear => _ar ? 'إلغاء التحديد' : 'Clear';
  static String get couponsPickerApply =>
      _ar ? 'تأكيد الاختيار' : 'Apply selection';
  static String get couponsInactive => _ar ? 'غير نشط' : 'Inactive';
  static String get couponsArchived => _ar ? 'مؤرشف' : 'Archived';

  // ---------- Reviews ----------
  static String get reviewsDescription => _ar
      ? 'راجع آراء العملاء وتقييماتهم، وتابع رضا العملاء، وتحكّم في ظهور كل تقييم على المتجر.'
      : 'Read customer feedback, track satisfaction, and control what appears in the storefront.';
  static String get reviewsReadOnly => _ar
      ? 'يمكنك عرض التقييمات فقط. تحتاج صلاحية مراجعة التقييمات للنشر أو الإخفاء أو الحذف.'
      : 'You can view reviews only. Publishing, hiding, or deleting requires the reviews moderation permission.';
  static String get reviewsMetricAverage =>
      _ar ? 'متوسط التقييم' : 'Average rating';
  static String get reviewsMetricTotal =>
      _ar ? 'إجمالي التقييمات' : 'Total reviews';
  static String reviewsMetricTotalHint(int published, int hidden) => _ar
      ? 'منشورة $published • مخفية $hidden'
      : '$published published • $hidden hidden';
  static String get reviewsMetricLow => _ar ? 'تقييمات منخفضة' : 'Low ratings';
  static String get reviewsMetricLowHint =>
      _ar ? 'نجمتان أو أقل' : 'Two stars or fewer';
  static String get reviewsMetricHidden =>
      _ar ? 'تقييمات مخفية' : 'Hidden reviews';
  static String get reviewsMetricHiddenHint =>
      _ar ? 'لا تظهر في المتجر' : 'Not shown in the store';
  static String reviewsBasedOn(int count) =>
      _ar ? 'بناءً على $count تقييم' : 'Based on $count reviews';
  static String get reviewsPublished => _ar ? 'منشور' : 'Published';
  static String get reviewsHidden => _ar ? 'مخفي' : 'Hidden';
  static String reviewsSatisfactionChip(String percent) =>
      _ar ? 'رضا العملاء $percent' : '$percent satisfaction';
  static String reviewsVerifiedCount(int count) =>
      _ar ? '$count شراء موثّق' : '$count verified purchases';
  static String reviewsThisMonthCount(int count) =>
      _ar ? '$count هذا الشهر' : '$count this month';
  static String get reviewsDistribution =>
      _ar ? 'توزيع التقييمات' : 'Rating distribution';
  static String get reviewsDistributionHint => _ar
      ? 'اختر عدد النجوم لتصفية القائمة'
      : 'Select a star row to filter the list';
  static String reviewsFilterByStars(int rating) =>
      _ar ? 'عرض تقييمات $rating نجوم' : 'Show $rating-star reviews';
  static String reviewsStarsCount(int rating) {
    if (_ar) return rating == 1 ? 'نجمة واحدة' : '$rating نجوم';
    return rating == 1 ? '1 star' : '$rating stars';
  }

  static String get reviewsFilter => _ar ? 'تصفية' : 'Filter';
  static String get reviewsFilterAll => _ar ? 'الكل' : 'All reviews';
  static String get reviewsFilterPublished => _ar ? 'منشورة' : 'Published';
  static String get reviewsFilterHidden => _ar ? 'مخفية' : 'Hidden';
  static String get reviewsFilterLow => _ar ? 'منخفضة' : 'Low ratings';
  static String get reviewsFilterVerified => _ar ? 'موثّقة' : 'Verified';
  static String reviewsFilterOption(String label, int count) =>
      '$label ($count)';
  static String get reviewsTableReview => _ar ? 'التقييم' : 'Review';
  static String get reviewsTableProduct => _ar ? 'المنتج' : 'Product';
  static String get reviewsTableCustomer => _ar ? 'العميل' : 'Customer';
  static String get reviewsTablePurchase => _ar ? 'الشراء' : 'Purchase';
  static String get reviewsTableDate => _ar ? 'التاريخ' : 'Date';
  static String get reviewsTableStatus => _ar ? 'الحالة' : 'Status';
  static String get reviewsEmpty =>
      _ar ? 'لا توجد تقييمات بعد' : 'No reviews yet';
  static String get reviewsEmptyHint => _ar
      ? 'ستظهر هنا تقييمات العملاء فور إضافتها من المتجر.'
      : 'Customer reviews will appear here as soon as they are submitted.';
  static String get reviewsNoMatches =>
      _ar ? 'لا توجد تقييمات مطابقة' : 'No matching reviews';
  static String get reviewsUntitled =>
      _ar ? 'تقييم بدون عنوان' : 'Untitled review';
  static String get reviewsAnonymous => _ar ? 'عميل' : 'Customer';
  static String get reviewsVerified => _ar ? 'شراء موثّق' : 'Verified purchase';
  static String get reviewsUnverified => _ar ? 'بدون شراء' : 'Unverified';
  static String reviewsOrderNumber(String number) =>
      _ar ? 'طلب $number' : 'Order $number';
  static String get reviewsNoOrder =>
      _ar ? 'غير مرتبط بطلب' : 'No order linked';
  static String reviewsSku(String sku) => _ar ? 'رمز المنتج $sku' : 'SKU $sku';
  static String get reviewsMenuTooltip =>
      _ar ? 'خيارات التقييم' : 'Review actions';
  static String get reviewsViewDetails => _ar ? 'عرض التفاصيل' : 'View details';
  static String get reviewsPublish => _ar ? 'نشر التقييم' : 'Publish review';
  static String get reviewsHide => _ar ? 'إخفاء التقييم' : 'Hide review';
  static String get reviewsDelete => _ar ? 'حذف التقييم' : 'Delete review';
  static String get reviewsDeleteTitle => _ar ? 'حذف التقييم' : 'Delete review';
  static String reviewsDeleteMessage(String name) => _ar
      ? 'سيتم حذف تقييم $name نهائيًا. يمكنك التراجع خلال ١٠ ثوانٍ من ظهور التنبيه. هل تريد المتابعة؟'
      : 'The review by $name will be permanently deleted. You can undo within 10 seconds from the notification. Continue?';
  static String get reviewsDeleteConfirm => _ar ? 'حذف نهائي' : 'Delete';
  static String get reviewsDeleteFailed => _ar
      ? 'تعذر حذف التقييم. حاول مرة أخرى.'
      : 'The review could not be deleted. Please try again.';
  static String get reviewsToggleFailed => _ar
      ? 'تعذر تحديث حالة التقييم. حاول مرة أخرى.'
      : 'The review status could not be updated. Please try again.';
  static String reviewsPublishedToast(String name) =>
      _ar ? 'تم نشر تقييم $name.' : 'The review by $name is now published.';
  static String reviewsHiddenToast(String name) =>
      _ar ? 'تم إخفاء تقييم $name.' : 'The review by $name is now hidden.';
  static String reviewsDeletedToast(String name) =>
      _ar ? 'تم حذف تقييم $name.' : 'The review by $name was deleted.';
  static String get reviewsNotFound =>
      _ar ? 'هذا التقييم لم يعد موجودًا.' : 'This review no longer exists.';
  static String get reviewsDetailsTitle =>
      _ar ? 'تفاصيل التقييم' : 'Review details';
  static String reviewsDetailsSubtitle(String product) =>
      _ar ? 'تقييم على $product' : 'Review for $product';
  static String get reviewsDetailsComment => _ar ? 'نص التقييم' : 'Review text';
  static String get reviewsDetailsNoComment => _ar
      ? 'لم يكتب العميل نصًا لهذا التقييم.'
      : 'The customer did not write any text for this review.';
  static String get reviewsDetailsProduct => _ar ? 'المنتج' : 'Product';
  static String get reviewsDetailsCustomer => _ar ? 'العميل' : 'Customer';
  static String get reviewsDetailsPurchase => _ar ? 'عملية الشراء' : 'Purchase';
  static String get reviewsDetailsCreated =>
      _ar ? 'تاريخ الإضافة' : 'Submitted';
  static String get reviewsDetailsUpdated => _ar ? 'آخر تحديث' : 'Last updated';
  static String get reviewsDetailsNoOrder => _ar
      ? 'لم يُربط هذا التقييم بطلب، لذا يظهر كتقييم غير موثّق.'
      : 'This review is not linked to an order, so it appears as unverified.';
  static String get reviewsClearRating =>
      _ar ? 'إزالة تصفية النجوم' : 'Clear the star filter';
  static String reviewsRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count تقييمًا'
      : 'Showing $from–$to of $count reviews';

  // Notifications -----------------------------------------------------------
  static String get notificationsDescription => _ar
      ? 'تابع كل إشعارات العملاء، وأنشئ حملات جديدة، وتأكد من وصولها إلى الهواتف عبر Firebase وإلى صناديق البريد عبر دالة الإرسال.'
      : 'Follow every customer notification, compose new campaigns, and verify that they reach phones through Firebase and mailboxes through the send function.';
  static String get notificationsReadOnly => _ar
      ? 'لديك صلاحية العرض فقط. إنشاء الإشعارات أو حذفها أو تغيير حالة القراءة يتطلب صلاحيات الإدارة.'
      : 'You can view notifications only. Composing, deleting, or changing read state requires admin permissions.';
  static String get notificationsCompose =>
      _ar ? 'إشعار جديد' : 'New notification';

  static String get notificationsMetricTotal =>
      _ar ? 'إجمالي الإشعارات' : 'Total notifications';
  static String notificationsMetricTotalHint(int today) =>
      _ar ? '$today اليوم' : '$today today';
  static String get notificationsMetricUnread => _ar ? 'غير مقروءة' : 'Unread';
  static String notificationsMetricUnreadHint(String percent) =>
      _ar ? '$percent% من الإجمالي' : '$percent% of all';
  static String get notificationsMetricAdminSent =>
      _ar ? 'أرسلتها الإدارة' : 'Sent by admins';
  static String notificationsMetricAdminSentHint(int campaigns) => _ar
      ? '$campaigns حملة'
      : campaigns == 1
      ? '1 campaign'
      : '$campaigns campaigns';
  static String get notificationsMetricPushRate =>
      _ar ? 'نجاح الإرسال للهاتف' : 'Push delivery rate';
  static String notificationsMetricPushHint(
    int sent,
    int failed,
    int skipped,
    int invalidToken,
  ) => _ar
      ? '$sent ناجح • $failed فاشل • $skipped تخطّى • $invalidToken رمز جهاز غير صالح خلال 30 يومًا'
      : '$sent delivered • $failed failed • $skipped skipped • $invalidToken dead device tokens in 30 days';
  static String get notificationsMetricNoPush =>
      _ar ? 'لا توجد محاولات' : 'No attempts yet';

  static String get notificationsPushHealthTitle =>
      _ar ? 'حالة إرسال الإشعارات' : 'Push delivery health';
  static String get notificationsPushHealthSubtitle => _ar
      ? 'فحص سلسلة الإرسال من قاعدة البيانات إلى Firebase Cloud Messaging.'
      : 'Checks the delivery chain from the database to Firebase Cloud Messaging.';
  static String get notificationsPushHealthy =>
      _ar ? 'جاهز للإرسال' : 'Ready to send';
  static String get notificationsPushWarning =>
      _ar ? 'يحتاج مراجعة' : 'Needs attention';
  static String get notificationsPushError => _ar ? 'غير مكتمل' : 'Incomplete';
  static String get notificationsPushRecheck =>
      _ar ? 'فحص مرة أخرى' : 'Check again';
  static String get notificationsPushSetup =>
      _ar ? 'دليل الإعداد' : 'Setup guide';
  static String get notificationsPushCheckVault =>
      _ar ? 'خزنة الأسرار' : 'Secrets vault';
  static String get notificationsPushCheckSecret =>
      _ar ? 'مفتاح الويب هوك' : 'Webhook secret';
  static String get notificationsPushCheckPgNet =>
      _ar ? 'امتداد pg_net' : 'pg_net extension';
  static String get notificationsPushCheckTrigger =>
      _ar ? 'مشغّل الإرسال' : 'Dispatch trigger';
  static String get notificationsPushCheckUrl =>
      _ar ? 'رابط دالة الإرسال' : 'Function URL';
  static String get notificationsPushCheckOk => _ar ? 'متصل' : 'Ready';
  static String get notificationsPushCheckMissing =>
      _ar ? 'غير مهيأ' : 'Missing';
  static String notificationsPushReachable(int count) =>
      _ar ? '$count عميل قابل للوصول' : '$count reachable customers';
  static String notificationsPushOptIn(int count) =>
      _ar ? '$count مفعّل للإشعارات' : '$count opted in';
  static String notificationsPushDevices(int android, int ios) =>
      _ar ? '$android أندرويد • $ios آيفون' : '$android Android • $ios iOS';
  static String notificationsPushLastSuccess(String date) =>
      _ar ? 'آخر نجاح: $date' : 'Last success: $date';
  static String notificationsPushLastWebhook(String status) =>
      _ar ? 'آخر استجابة: $status' : 'Last response: $status';
  static String get notificationsPushNoAttempts =>
      _ar ? 'لم تُسجل محاولات إرسال بعد.' : 'No push attempts recorded yet.';
  static String get notificationsPushLastError =>
      _ar ? 'آخر خطأ مسجل' : 'Last recorded error';
  static String get notificationsDeliveryFailure => _ar
      ? 'تعذّر تسليم الإشعار. راجع حالة الإرسال والإعدادات.'
      : 'Notification delivery failed. Check delivery status and setup.';
  static String get notificationsReasonNoDevice => _ar
      ? 'لا يوجد جهاز مسجل لهذا الحساب.'
      : 'No device is registered for this account.';
  static String get notificationsReasonPushDisabled => _ar
      ? 'إشعارات الهاتف متوقفة في إعدادات الحساب.'
      : 'Push notifications are turned off in account settings.';
  static String get notificationsReasonTypeDisabled => _ar
      ? 'هذا النوع من الإشعارات متوقف في إعدادات الحساب.'
      : 'This notification type is turned off in account settings.';
  static String get notificationsReasonChannelNotTargeted => _ar
      ? 'الحملة لم تستهدف قناة الهاتف.'
      : 'The campaign did not target the push channel.';
  static String get notificationsReasonConsentRequired => _ar
      ? 'لم تُمنح موافقة التسويق عبر إشعارات الهاتف.'
      : 'Marketing permission for push notifications was not granted.';
  static String get notificationsReasonConsentRevoked => _ar
      ? 'سُحبت موافقة التسويق قبل الإرسال.'
      : 'Marketing permission was withdrawn before delivery.';
  static String get notificationsReasonServiceMissing => _ar
      ? 'إعداد مزود الإشعارات غير مكتمل.'
      : 'The push provider is not configured.';
  static String get notificationsReasonInternal => _ar
      ? 'تعذر على خدمة الإشعارات إكمال المحاولة.'
      : 'The push service could not complete the attempt.';
  static String get notificationsReasonProvider => _ar
      ? 'رفض مزود الإشعارات محاولة التسليم.'
      : 'The push provider rejected the delivery attempt.';
  static String get notificationsCampaignDeliveryDetails =>
      _ar ? 'تفاصيل المستلمين' : 'Recipient details';
  static String get notificationsCampaignDeliverySearch => _ar
      ? 'ابحث بالاسم أو البريد أو رقم الجوال'
      : 'Search name, email, or phone';
  static String get notificationsCampaignDeliveryEmpty =>
      _ar ? 'لا يوجد مستلم مطابق للبحث.' : 'No matching recipients.';
  static String get notificationsCampaignDeliveryLoadFailed => _ar
      ? 'تعذر تحميل نتائج الإرسال. حاول مرة أخرى.'
      : 'Could not load delivery results. Please try again.';
  static String get notificationsCampaignDeliveryShowMore =>
      _ar ? 'عرض مستلمين إضافيين' : 'Show more recipients';
  static String get notificationsCampaignDeliveryNoReport => _ar
      ? 'لا يوجد سجل لمحاولة إرسال Push.'
      : 'No push delivery report was recorded.';
  static String get notificationsPushWebhookFailure => _ar
      ? 'أبلغ مسار إرسال الإشعارات عن تعذّر الطلب.'
      : 'The notification webhook request failed.';
  static String get notificationsPushNoReachable => _ar
      ? 'لا يوجد عميل لديه جهاز مسجل ومفعّل للإشعارات، لذلك لن يصل Push حتى يسجل العملاء أجهزتهم.'
      : 'No customer has a registered device with push enabled, so nothing will arrive until customers register their devices.';
  static String notificationsPushHttpError(int status) => _ar
      ? 'استجابة غير ناجحة من دالة الإرسال (HTTP $status).'
      : 'The send function returned an unsuccessful response (HTTP $status).';
  static String get notificationsPushSecretHint => _ar
      ? 'أضف مفتاح push_webhook_secret في Vault.'
      : 'Add push_webhook_secret to the Vault.';
  static String get notificationsPushFunctionHint => _ar
      ? 'انشر دالة send-push واضبط رابطها في إعدادات التطبيق.'
      : 'Deploy the send-push function and set its URL in app settings.';

  static String get notificationsEmailTitle =>
      _ar ? 'قناة البريد الإلكتروني' : 'Email channel';
  static String get notificationsChannelsTitle =>
      _ar ? 'قنوات الإشعارات' : 'Notification channels';
  static String get notificationsChannelsSubtitle => _ar
      ? 'اضغط على القناة لعرض حالتها وتفاصيل محاولات الإرسال.'
      : 'Open a channel to view its health and delivery details.';
  static String get notificationsEmailSubtitle => _ar
      ? 'تصل رسائل البريد إلى العميل عبر دالة send-email ومقدّم البريد، وهي منفصلة تمامًا عن إشعارات الهاتف.'
      : 'Mail reaches the customer through the send-email function and the mail provider, entirely apart from phone pushes.';
  static String get notificationsEmailReady =>
      _ar ? 'جاهزة للإرسال' : 'Ready to send';
  static String get notificationsEmailIdle =>
      _ar ? 'لم تُجرَّب بعد' : 'Not tried yet';
  static String get notificationsEmailBlocked =>
      _ar ? 'مرفوضة من المقدّم' : 'Refused by the provider';
  static String get notificationsEmailNoTarget =>
      _ar ? 'لا عميل قابل للبريد' : 'Nobody to mail';
  static String notificationsEmailOptIn(int count) =>
      _ar ? '$count عميل فعّل القناة' : '$count opted in';
  static String notificationsEmailReachable(int count) =>
      _ar ? '$count عنوان جاهز' : '$count mailable addresses';
  static String notificationsEmailAttempts(int sent, int failed, int skipped) =>
      _ar
      ? '$sent ناجح • $failed مرفوض • $skipped تخطّى خلال 30 يومًا'
      : '$sent sent • $failed refused • $skipped skipped in 30 days';
  static String notificationsEmailRate(String rate) =>
      _ar ? 'نسبة الوصول: $rate' : 'Delivery rate: $rate';
  static String get notificationsEmailFailure => _ar
      ? 'تعذّر تسليم أحدث رسالة بريد.'
      : 'The latest email delivery failed.';
  static String get notificationsEmailNoTargetHint => _ar
      ? 'لم يفعّل أي عميل قناة البريد، أو أن عميلًا مفعّلًا لا يملك بريدًا مسجلًا. يفتح العميل القناة من «إعدادات الإشعارات» في تطبيقه.'
      : 'No customer has the mail channel on, or the opted-in customers have no address on file. Customers open the channel from Notification settings in their own app.';
  static String get notificationsEmailNoAttempts => _ar
      ? 'لم تُسجل محاولات إرسال بالبريد بعد.'
      : 'No mail attempts recorded yet.';
  static String get notificationsComposeMailBlocked => _ar
      ? 'قناة البريد مرفوضة من المقدّم حاليًا: سيصل هذا الإشعار إلى الهواتف فقط حتى يتحقّق المقدّم من نطاق الإرسال.'
      : 'The mail channel is refused by the provider right now: this notification reaches phones only, until the sending domain is verified.';

  static String get notificationsSetupTitle =>
      _ar ? 'إعداد إرسال الإشعارات' : 'Set up push delivery';
  static String get notificationsSetupSubtitle => _ar
      ? 'أكمل الخطوات التالية مرة واحدة لكل مشروع Supabase.'
      : 'Complete these steps once for each Supabase project.';
  static String get notificationsSetupIntro => _ar
      ? 'الإشعارات داخل التطبيق تعمل دائمًا. لكي يصل Push إلى الهاتف، يجب أن تتصل قاعدة البيانات بدالة send-push، وأن تمتلك الدالة حساب خدمة Firebase.'
      : 'In-app notifications always work. For a push to reach a phone, the database must reach the send-push function and the function must hold a Firebase service account.';
  static String get notificationsSetupStep1Title =>
      _ar ? '1. اضبط أسرار Vault' : '1. Set the Vault secrets';
  static String get notificationsSetupStep1Body => _ar
      ? 'أنشئ مفتاحًا سريًا قويًا وشاركه بين قاعدة البيانات ودالة الإرسال.'
      : 'Create a strong random secret and share it between the database and the send function.';
  static String get notificationsSetupStep2Title =>
      _ar ? '2. سجّل رابط الدالة' : '2. Register the function URL';
  static String get notificationsSetupStep2Body => _ar
      ? 'احفظ عنوان دالة send-push في إعدادات التطبيق حتى يعرف المشغّل أين يرسل.'
      : 'Store the send-push URL in app settings so the trigger knows where to post.';
  static String get notificationsSetupStep3Title => _ar
      ? '3. انشر الدالة وأسرارها'
      : '3. Deploy the function and its secrets';
  static String get notificationsSetupStep3Body => _ar
      ? 'استخدم نفس المفتاح في PUSH_WEBHOOK_SECRET، وأضف حساب خدمة Firebase في FIREBASE_SERVICE_ACCOUNT.'
      : 'Use the same secret for PUSH_WEBHOOK_SECRET and add the Firebase service account as FIREBASE_SERVICE_ACCOUNT.';
  static String get notificationsSetupStep4Title =>
      _ar ? '4. تحقق من الجاهزية' : '4. Verify readiness';
  static String get notificationsSetupStep4Body => _ar
      ? 'بعد كل خطوة ارجع إلى هذه الصفحة واضغط «فحص مرة أخرى». سيتحول المؤشر إلى جاهز عندما تكتمل السلسلة.'
      : 'After each step, return here and press "Check again". The indicator turns ready once the chain is complete.';
  static String get notificationsSetupNote => _ar
      ? 'لا تضع حساب الخدمة أو المفتاح السري داخل تطبيق الإدارة؛ يبقيان في Vault وأسرار Supabase فقط.'
      : 'Never put the service account or webhook secret inside the admin app; they belong in the Vault and Supabase secrets only.';
  static String get notificationsSetupCopied =>
      _ar ? 'تم نسخ الأمر' : 'Command copied';
  static String get notificationsSetupCopy =>
      _ar ? 'نسخ الأمر' : 'Copy command';

  static String get notificationsFilterType => _ar ? 'النوع' : 'Type';
  static String get notificationsFilterRead => _ar ? 'القراءة' : 'Read state';
  static String get notificationsFilterPush => _ar ? 'الإرسال' : 'Push';
  static String get notificationsFilterCampaign => _ar ? 'المصدر' : 'Source';
  static String get notificationsFilterAllCampaigns =>
      _ar ? 'كل المصادر' : 'All sources';
  static String get notificationsFilterCampaignsOnly =>
      _ar ? 'الحملات' : 'Campaigns';
  static String get notificationsFilterAutomaticOnly =>
      _ar ? 'التلقائية' : 'Automatic';
  static String get notificationsFilterDate => _ar ? 'التاريخ' : 'Date';
  static String notificationsFilterDateRange(String from, String to) =>
      '$from – $to';
  static String get notificationsFilterAllTypes =>
      _ar ? 'كل الأنواع' : 'All types';
  static String get notificationsFilterAllRead =>
      _ar ? 'كل الإشعارات' : 'All notifications';
  static String get notificationsFilterUnread => _ar ? 'غير مقروء' : 'Unread';
  static String get notificationsFilterReadOnly => _ar ? 'مقروء' : 'Read';
  static String get notificationsFilterAllPush =>
      _ar ? 'كل حالات الإرسال' : 'All push states';
  static String get notificationsFilterSent => _ar ? 'وصلت' : 'Delivered';
  static String get notificationsFilterFailed => _ar ? 'فشلت' : 'Failed';
  static String get notificationsFilterSkipped => _ar ? 'تم تخطيها' : 'Skipped';
  static String get notificationsFilterNoPush =>
      _ar ? 'بدون إرسال' : 'Not attempted';
  static String notificationsFilterOption(String label, int count) =>
      _ar ? '$label ($count)' : '$label ($count)';

  static String get notificationsTableNotification =>
      _ar ? 'الإشعار' : 'Notification';
  static String get notificationsTableCustomer =>
      _ar ? 'المستلمون' : 'Recipients';
  static String get notificationsTableType => _ar ? 'النوع' : 'Type';
  static String get notificationsTableSource => _ar ? 'المصدر' : 'Source';
  static String get notificationsTableDate => _ar ? 'التاريخ' : 'Date';
  static String get notificationsTableRead => _ar ? 'القراءة' : 'Read';
  static String get notificationsTablePush => _ar ? 'الإرسال' : 'Push';
  static String get notificationsMenuTooltip =>
      _ar ? 'إجراءات الإشعار' : 'Notification actions';

  static String get notificationsRead => _ar ? 'مقروء' : 'Read';
  static String get notificationsUnread => _ar ? 'غير مقروء' : 'Unread';
  static String get notificationsPushSent => _ar ? 'وصل' : 'Delivered';
  static String get notificationsPushFailed => _ar ? 'فشل' : 'Failed';
  static String get notificationsPushSkipped => _ar ? 'تم التخطي' : 'Skipped';
  static String get notificationsPushPartial =>
      _ar ? 'وصل جزئيًا' : 'Partially delivered';
  static String get notificationsPushNone => _ar ? 'لم يُرسل' : 'Not sent';
  static String get notificationsUntitled =>
      _ar ? 'إشعار بدون عنوان' : 'Untitled notification';
  static String get notificationsNoBody =>
      _ar ? 'لا يوجد نص لهذا الإشعار.' : 'This notification has no body.';

  static String get notificationsTypeOrder => _ar ? 'الطلبات' : 'Orders';
  static String get notificationsTypePromo => _ar ? 'عروض' : 'Promotions';
  static String get notificationsTypeSystem => _ar ? 'النظام' : 'System';
  static String get notificationsTypeLoyalty => _ar ? 'الولاء' : 'Loyalty';
  static String get notificationsTypeSubscription =>
      _ar ? 'الاشتراكات' : 'Subscriptions';

  static String get notificationsSourceAutomatic =>
      _ar ? 'تلقائي' : 'Automatic';
  static String get notificationsSourceCampaign =>
      _ar ? 'حملة إدارية' : 'Admin campaign';
  static String get notificationsAudienceAll =>
      _ar ? 'كل العملاء' : 'All customers';
  static String get notificationsAudiencePushEnabled =>
      _ar ? 'مفعّلو الإشعارات' : 'Push enabled';
  static String get notificationsAudienceHasDevice =>
      _ar ? 'لديهم أجهزة' : 'Has a device';
  static String get notificationsAudienceCustomer =>
      _ar ? 'عميل محدد' : 'Specific customer';

  static String get notificationsEmpty =>
      _ar ? 'لا توجد إشعارات بعد' : 'No notifications yet';
  static String get notificationsEmptyHint => _ar
      ? 'ستظهر هنا إشعارات الطلبات والولاء والاشتراكات، وأي حملة ترسلها من هذه الصفحة.'
      : 'Order, loyalty and subscription notifications, plus every campaign you send, will appear here.';
  static String get notificationsNoMatches =>
      _ar ? 'لا توجد إشعارات مطابقة' : 'No matching notifications';
  static String notificationsRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count إشعارًا'
      : 'Showing $from–$to of $count notifications';

  static String get notificationsViewDetails =>
      _ar ? 'عرض التفاصيل' : 'View details';
  static String get notificationsMarkRead =>
      _ar ? 'تحديد كمقروء' : 'Mark as read';
  static String get notificationsMarkUnread =>
      _ar ? 'تحديد كغير مقروء' : 'Mark as unread';
  static String get notificationsResend =>
      _ar ? 'إعادة إرسال Push' : 'Resend push';
  static String get notificationsDelete =>
      _ar ? 'حذف الإشعار' : 'Delete notification';
  static String get notificationsDeleteTitle =>
      _ar ? 'حذف الإشعار' : 'Delete notification';
  static String notificationsDeleteMessage(String customer) => _ar
      ? 'سيُحذف هذا الإشعار نهائيًا من حساب $customer. يمكنك التراجع خلال ١٠ ثوانٍ من ظهور التنبيه.'
      : 'This notification will be permanently removed from $customer\'s account. You can undo within 10 seconds from the notification.';
  static String get notificationsDeleteConfirm => _ar ? 'حذف نهائي' : 'Delete';
  static String get notificationsDeleteFailed => _ar
      ? 'تعذر حذف الإشعار. حاول مرة أخرى.'
      : 'The notification could not be deleted. Please try again.';
  static String get notificationsDeletedToast =>
      _ar ? 'تم حذف الإشعار.' : 'The notification was deleted.';
  static String get notificationsSelectRow =>
      _ar ? 'تحديد الإشعار' : 'Select notification';
  static String get notificationsSelectPage =>
      _ar ? 'تحديد الصفحة' : 'Select this page';
  static String get notificationsSelectAllMatching =>
      _ar ? 'تحديد الكل المطابق للفلاتر' : 'Select all matching filters';
  static String get notificationsClearSelection =>
      _ar ? 'مسح التحديد' : 'Clear selection';
  static String get notificationsBulkDelete =>
      _ar ? 'حذف المحدد' : 'Delete selected';
  static String notificationsBulkSelectedCount(int count) =>
      _ar ? 'تم تحديد $count إشعار' : '$count selected';
  static String get notificationsBulkScopePage =>
      _ar ? 'التحديد على هذه الصفحة فقط' : 'Selection covers this page only';
  static String get notificationsBulkScopeAllMatching => _ar
      ? 'التحديد يشمل كل النتائج المطابقة للفلاتر في كل الصفحات'
      : 'Selection covers all results matching the filters across every page';
  static String get notificationsBulkDeleteTitle =>
      _ar ? 'حذف الإشعارات المحددة' : 'Delete selected notifications';
  static String notificationsBulkDeleteMessage(int count) => _ar
      ? 'سيُحذف $count إشعار نهائيًا من سجل الإشعارات ومن صندوق وارد العميل، وستُحذف سجلات تسليمها المرتبطة بها. يمكنك التراجع خلال ١٠ ثوانٍ من ظهور التنبيه، ولا يُستدعى أي إشعار وصل بالفعل إلى جهاز العميل أو بريده الإلكتروني. القوالب وسجلات الحملات نفسها لن تُحذف.'
      : 'This will permanently delete $count notification(s) from the notification history and the customer inbox, along with their delivery logs. You can undo within 10 seconds from the notification, and it will not recall any push or email already delivered to a device. Templates and campaign records themselves are not deleted.';
  static String get notificationsBulkDeleteConfirm =>
      _ar ? 'حذف نهائي' : 'Delete permanently';
  static String notificationsBulkDeletedToast(int count) =>
      _ar ? 'تم حذف $count إشعار.' : '$count notification(s) deleted.';
  static String notificationsBulkPartial(int deleted, int failed) => _ar
      ? 'تم حذف $deleted إشعار، وبقي $failed محددًا للمحاولة مرة أخرى.'
      : '$deleted deleted; $failed remain selected so you can retry.';
  static String get notificationsBulkFailed => _ar
      ? 'تعذر حذف الإشعارات المحددة. لم يُحذف شيء، وبقي تحديدها. حاول مرة أخرى.'
      : 'The selected notifications could not be deleted. Nothing was removed and the selection was kept. Please try again.';
  static String get notificationsBulkTooMany => _ar
      ? 'عدد النتائج المطابقة كبير جدًا لتحديدها دفعة واحدة (الحد 1000). ضيّق الفلاتر ثم أعد المحاولة.'
      : 'Too many matching results to select at once (limit 1000). Narrow the filters and try again.';
  static String get notificationsBulkNoMatching => _ar
      ? 'لا توجد إشعارات قابلة للحذف مطابقة للفلاتر الحالية.'
      : 'No deletable notifications match the current filters.';
  static String get notificationsBulkProtected => _ar
      ? 'بعض المحددات مرتبطة بحملة ولا يمكن حذفها من هنا، وبقيت محددة.'
      : 'Some selected rows are linked to a campaign and cannot be deleted here; they remain selected.';
  static String get notificationsNotFound => _ar
      ? 'هذا الإشعار لم يعد موجودًا.'
      : 'This notification no longer exists.';
  static String get notificationsToggleFailed => _ar
      ? 'تعذر تحديث حالة القراءة. حاول مرة أخرى.'
      : 'The read state could not be updated. Please try again.';
  static String get notificationsMarkedReadToast =>
      _ar ? 'تم تحديد الإشعار كمقروء.' : 'The notification was marked as read.';
  static String get notificationsMarkedUnreadToast => _ar
      ? 'تم تحديد الإشعار كغير مقروء.'
      : 'The notification was marked as unread.';
  static String get notificationsResendQueued => _ar
      ? 'تمت جدولة إعادة إرسال الإشعار إلى خدمة الدفع.'
      : 'The push was queued again for delivery.';
  static String get notificationsResendNotConfigured => _ar
      ? 'خدمة الدفع غير مهيأة، لذلك لم تُجدول إعادة الإرسال. راجع حالة الإرسال بالأعلى.'
      : 'Push delivery is not configured, so nothing was queued. Review the delivery health above.';
  static String get notificationsResendFailed => _ar
      ? 'تعذرت إعادة إرسال الإشعار. حاول مرة أخرى.'
      : 'The notification could not be resent. Please try again.';

  static String notificationsSendSuccess(int recipients, int pushReady) => _ar
      ? 'تم إرسال الإشعار إلى $recipients عميل، منهم $pushReady جاهز للاستلام عبر الدفع.'
      : 'Sent to $recipients customers; $pushReady of them are ready to receive the push.';
  static String get notificationsSendNoRecipients => _ar
      ? 'لا يوجد عملاء مطابقون لهذا الجمهور أو النوع. عدّل الجمهور أو النوع.'
      : 'No customers match this audience and type. Adjust the audience or type.';
  static String get notificationsSendCustomerNotFound => _ar
      ? 'العميل المحدد لم يعد موجودًا. اختر عميلًا آخر.'
      : 'The selected customer no longer exists. Choose another customer.';
  static String get notificationsSendFailed => _ar
      ? 'تعذر إرسال الإشعار. حاول مرة أخرى.'
      : 'The notification could not be sent. Please try again.';

  static String get notificationsDetailsTitle =>
      _ar ? 'تفاصيل الإشعار' : 'Notification details';
  static String notificationsDetailsSubtitle(String customer) =>
      _ar ? 'موجّه إلى $customer' : 'Addressed to $customer';
  static String get notificationsDetailsContent => _ar ? 'المحتوى' : 'Content';
  static String get notificationsDetailsArabic => _ar ? 'العربية' : 'Arabic';
  static String get notificationsDetailsEnglish =>
      _ar ? 'الإنجليزية' : 'English';
  static String get notificationsDetailsCustomer => _ar ? 'العميل' : 'Customer';
  static String get notificationsDetailsCampaign => _ar ? 'الحملة' : 'Campaign';
  static String get notificationsDetailsPush =>
      _ar ? 'حالة الإرسال للهاتف' : 'Push delivery';
  static String get notificationsDetailsEmail =>
      _ar ? 'حالة البريد الإلكتروني' : 'Email delivery';
  static String notificationsCampaignRecipients(int count) =>
      _ar ? '$count مستلم' : '$count recipients';
  static String notificationsCampaignRead(int count) =>
      _ar ? 'قُرئت: $count' : 'Read: $count';
  static String notificationsCampaignUnread(int count) =>
      _ar ? 'غير مقروءة: $count' : 'Unread: $count';
  static String notificationsCampaignEmail(int sent, int failed, int skipped) =>
      _ar
      ? 'البريد: $sent ناجح، $failed فشل، $skipped متخطى'
      : 'Email: $sent sent, $failed failed, $skipped skipped';
  static String get notificationsDetailsPayload =>
      _ar ? 'بيانات إضافية' : 'Payload';
  static String get notificationsDetailsNoPayload => _ar
      ? 'لا توجد بيانات إضافية مرتبطة بهذا الإشعار.'
      : 'This notification has no extra payload.';
  static String get notificationsDetailsAuto => _ar
      ? 'أُنشئ تلقائيًا من أحداث النظام، وليس من حملة إدارية.'
      : 'Created automatically from system activity, not from an admin campaign.';
  static String notificationsDetailsRecipients(int count) =>
      _ar ? 'عدد مستلمي الحملة: $count' : 'Campaign recipients: $count';
  static String notificationsDetailsDelivered(int count) =>
      _ar ? 'تم التسليم: $count' : 'Delivered: $count';
  static String notificationsDetailsFailed(int count) =>
      _ar ? 'فشل: $count' : 'Failed: $count';
  static String notificationsDetailsInvalid(int count) =>
      _ar ? 'رموز غير صالحة: $count' : 'Invalid tokens: $count';
  static String notificationsDetailsSkipped(int count) =>
      _ar ? 'تم التخطي: $count' : 'Skipped: $count';
  static String notificationsDetailsLastAttempt(String date) =>
      _ar ? 'آخر محاولة: $date' : 'Last attempt: $date';
  static String get notificationsDetailsNoAttempt => _ar
      ? 'لم تُسجل محاولة إرسال لهذا الإشعار. قد يكون العميل لم يسجل جهازًا أو أن الإشعار أُنشئ قبل تهيئة الدفع.'
      : 'No push attempt was recorded. The customer may have no registered device, or the notification predates push setup.';
  static String get notificationsDetailsLastError =>
      _ar ? 'آخر خطأ' : 'Last error';
  static String get notificationsDetailsCreated => _ar ? 'أُنشئ في' : 'Created';
  static String get notificationsDetailsReadAt => _ar ? 'قُرئ في' : 'Read at';
  static String get notificationsDetailsNeverRead =>
      _ar ? 'لم يُقرأ بعد' : 'Not read yet';
  static String get notificationsDetailsRelated =>
      _ar ? 'الكيان المرتبط' : 'Related entity';
  static String get notificationsRelatedOrder => _ar ? 'طلب' : 'Order';
  static String get notificationsRelatedLoyalty => _ar ? 'الولاء' : 'Loyalty';
  static String get notificationsRelatedSubscription =>
      _ar ? 'اشتراك' : 'Subscription';
  static String get notificationsRelatedSystem => _ar ? 'النظام' : 'System';
  static String get notificationsDetailsResendHint => _ar
      ? 'إعادة الإرسال تنشئ محاولة Push جديدة لنفس السجل، بدون إنشاء إشعار مكرر.'
      : 'Resending queues a new push attempt for the same record without creating a duplicate notification.';

  static String get notificationsComposeTitle =>
      _ar ? 'إنشاء إشعار جديد' : 'Compose a notification';
  static String get notificationsComposeSubtitle => _ar
      ? 'يُنشأ سجل لكل عميل داخل التطبيق، ويُرسل Push لمن فعّل الإشعارات، وبريد إلكتروني لمن فعّل قناة البريد من إعداداته.'
      : 'One in-app record is created per customer, a push is sent to everyone who enabled notifications, and mail to everyone who enabled the mail channel.';
  static String get notificationsComposeType =>
      _ar ? 'نوع الإشعار' : 'Notification type';
  static String get notificationsComposeAudience =>
      _ar ? 'الجمهور' : 'Audience';
  static String get notificationsComposeTitleAr =>
      _ar ? 'العنوان بالعربية' : 'Title in Arabic';
  static String get notificationsComposeTitleEn =>
      _ar ? 'العنوان بالإنجليزية' : 'Title in English';
  static String get notificationsComposeBodyAr =>
      _ar ? 'النص بالعربية' : 'Body in Arabic';
  static String get notificationsComposeBodyEn =>
      _ar ? 'النص بالإنجليزية' : 'Body in English';
  static String get notificationsComposeImage =>
      _ar ? 'صورة الإشعار' : 'Notification image';
  static String get notificationsComposeImageHint => _ar
      ? 'اختيارية، وتُحفظ في مجلد الصور العام. يظهر الرسم في الإشعار على الأجهزة التي تدعمه، ولا يمنع إرسال النص إذا تعذّر تحميلها.'
      : 'Optional, stored in the public images folder. Devices that support a picture in a notification show it; a message without one still sends.';
  static String get notificationsComposeImageChange =>
      _ar ? 'تغيير الصورة' : 'Change image';

  static String get notificationsComposeDestination =>
      _ar ? 'تفتح عند اللمس' : 'Opens on tap';
  static String get notificationsComposeDestinationHint => _ar
      ? 'شاشات التطبيق المسجلة فقط؛ لا يمكن كتابة مسار مخصص.'
      : 'Only screens the app already registers; a custom path cannot be typed.';
  static String get notificationsDestinationNone =>
      _ar ? 'بدون شاشة' : 'No screen';
  static String get notificationsDestinationOffers => _ar ? 'العروض' : 'Offers';
  static String get notificationsDestinationOrders =>
      _ar ? 'طلباتي' : 'My orders';
  static String get notificationsDestinationLoyalty =>
      _ar ? 'نقاط الولاء' : 'Loyalty';
  static String get notificationsDestinationSubscription =>
      _ar ? 'الاشتراك' : 'Subscription';
  static String get notificationsDestinationNotifications =>
      _ar ? 'الإشعارات' : 'Notifications';
  static String get notificationsComposeCustomer =>
      _ar ? 'العميل المستهدف' : 'Target customer';
  static String get notificationsComposeCustomerSearch => _ar
      ? 'ابحث بالاسم أو البريد أو الهاتف...'
      : 'Search by name, email, or phone...';
  static String get notificationsComposeCustomerRequired => _ar
      ? 'اختر العميل الذي سيستلم الإشعار.'
      : 'Choose the customer who will receive the notification.';
  static String get notificationsComposeNoCustomers =>
      _ar ? 'لا يوجد عملاء مطابقون.' : 'No customers match this search.';
  static String get notificationsComposeCustomersFailed =>
      _ar ? 'تعذر تحميل العملاء.' : 'Customers could not be loaded.';
  static String get notificationsComposePushReady =>
      _ar ? 'Push مفعّل' : 'Push ready';
  static String get notificationsComposePushOff =>
      _ar ? 'بدون Push' : 'No push';
  static String get notificationsComposeEstimate =>
      _ar ? 'الوصول المتوقع' : 'Expected reach';
  static String notificationsComposeEstimateValue(int count) => _ar
      ? '$count عميل'
      : count == 1
      ? '1 customer'
      : '$count customers';
  static String notificationsComposeEstimatePush(int count) => _ar
      ? '$count منهم جاهز لاستلام Push'
      : '$count of them can receive a push';
  static String get notificationsComposeEstimateFailed => _ar
      ? 'تعذر حساب عدد العملاء.'
      : 'The audience size could not be calculated.';
  static String get notificationsComposeEstimateLoading =>
      _ar ? 'جارٍ الحساب...' : 'Calculating...';
  static String get notificationsComposeSelectCustomerFirst => _ar
      ? 'اختر عميلًا لعرض عدد المستلمين.'
      : 'Choose a customer to see the expected reach.';
  static String get notificationsComposeSend =>
      _ar ? 'إرسال الإشعار' : 'Send notification';
  static String get notificationsComposeSending =>
      _ar ? 'جارٍ الإرسال...' : 'Sending...';
  static String get notificationsComposeMassTitle =>
      _ar ? 'إرسال إلى جمهور كبير' : 'Sending to a large audience';
  static String notificationsComposeMassMessage(int count, int pushReady) => _ar
      ? 'سيُنشأ سجل إشعار داخل التطبيق لـ $count عميلًا، ويُرسل Push لـ $pushReady منهم. لا يمكن سحب الإشعار من جهاز وصل إليه.'
      : 'This creates an in-app record for $count customers and a push for $pushReady of them. A notification cannot be taken back from a device that received it.';
  static String get notificationsComposeMassUnknown => _ar
      ? 'لم يُحسب عدد العملاء الذين سيصلهم الإشعار. سيُنشأ سجل لكل عميل مؤهل، ويُرسل Push لمن فعّل الإشعارات.'
      : 'The number of customers this reaches has not been counted. Every eligible customer gets a record, and everyone with push enabled gets one.';
  static String get notificationsComposeMassConfirm =>
      _ar ? 'متابعة الإرسال' : 'Continue and send';
  static String get notificationsComposePreview => _ar ? 'المعاينة' : 'Preview';
  static String get notificationsComposePreviewHint => _ar
      ? 'كما سيظهر في التطبيق بلغة الواجهة الحالية.'
      : 'How it will appear in the app in the current language.';
  static String get notificationsComposePreviewDeviceNote => _ar
      ? 'هذه معاينة للنص داخل اللوحة؛ نظام التشغيل قد يعرض الإشعار بشكل مختلف، والصورة تظهر حيث يدعم الجهاز عرضها.'
      : 'This is the dashboard preview. The operating system may render the notification differently, and the picture shows only where the device supports it.';
  static String get notificationsComposePreviewEmptyTitle =>
      _ar ? 'عنوان الإشعار' : 'Notification title';
  static String get notificationsComposePreviewEmptyBody =>
      _ar ? 'سيظهر نص الإشعار هنا.' : 'The notification body appears here.';
  static String get notificationsComposePreviewNow => _ar ? 'الآن' : 'Now';
  static String get notificationsComposeTooLongTitle => _ar
      ? 'العنوان أطول من 160 حرفًا.'
      : 'The title is longer than 160 characters.';
  static String get notificationsComposeTooLongBody => _ar
      ? 'النص أطول من 1000 حرف.'
      : 'The body is longer than 1000 characters.';

  static String get savedCards => _ar ? 'البطاقات المحفوظة' : 'Saved cards';
  static String get addresses => _ar ? 'العناوين' : 'Addresses';
  static String get rolesAndPermissions =>
      _ar ? 'الأدوار والصلاحيات' : 'Roles and permissions';
  static String get rolesDescription => _ar
      ? 'حدّد صلاحيات كل دور في فريقك، وتحكّم في الوصول لكل قسم.'
      : 'Define what each team role can access across the dashboard.';
  static String get rolesMetricTotal => _ar ? 'إجمالي الأدوار' : 'Total roles';
  static String get rolesMetricSystem => _ar ? 'أدوار النظام' : 'System roles';
  static String get rolesMetricCustom => _ar ? 'أدوار مخصصة' : 'Custom roles';
  static String get rolesMetricPermissions =>
      _ar ? 'صلاحيات ممنوحة' : 'Assigned permissions';
  static String get rolesFilterAll => _ar ? 'كل الأدوار' : 'All roles';
  static String get rolesFilterSystem => _ar ? 'أدوار النظام' : 'System roles';
  static String get rolesFilterCustom => _ar ? 'أدوار مخصصة' : 'Custom roles';
  static String get rolesNoMatches =>
      _ar ? 'لا توجد أدوار مطابقة لهذا البحث.' : 'No roles match this search.';
  static String get rolesEmptyFilter =>
      _ar ? 'لا توجد أدوار بهذا النوع.' : 'No roles of this type.';
  static String get rolesTableRole => _ar ? 'الدور' : 'Role';
  static String get rolesTableType => _ar ? 'النوع' : 'Type';
  static String get rolesTablePermissions => _ar ? 'الصلاحيات' : 'Permissions';
  static String get roleCode => _ar ? 'الكود' : 'Code';
  static String get roleCustom => _ar ? 'مخصص' : 'Custom';
  static String get rolesFilter => _ar ? 'تصفية الأدوار' : 'Filter roles';
  static String rolesRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count دورًا'
      : 'Showing $from–$to of $count roles';
  static String get roleNoPermissions =>
      _ar ? 'لا توجد صلاحيات ممنوحة' : 'No permissions granted';
  static String get roleViewPermissions =>
      _ar ? 'عرض الصلاحيات' : 'View permissions';
  static String rolePermissionsCount(int count) => count == 1
      ? _ar
            ? 'صلاحية واحدة'
            : '1 permission'
      : _ar
      ? '$count صلاحيات'
      : '$count permissions';
  static String permissionsFor(String name) =>
      _ar ? 'صلاحيات $name' : 'Permissions for $name';
  static String get permissionsDialogSubtitle => _ar
      ? 'حدّد ما يستطيع هذا الدور أو الموظف الوصول إليه.'
      : 'Choose what this role or staff member can access.';
  static String get permissionsSearchHint =>
      _ar ? 'ابحث عن صلاحية...' : 'Search permissions...';
  static String get permissionsNoMatches =>
      _ar ? 'لا توجد صلاحيات مطابقة.' : 'No matching permissions.';
  static String permissionsGrantedCount(int count) =>
      _ar ? 'الممنوح: $count' : 'Granted: $count';
  static String get permissionsReadOnly => _ar
      ? 'لديك صلاحية العرض فقط، ولا يمكنك تعديل الصلاحيات.'
      : 'You have view-only access and cannot change permissions.';
  static String get permissionsLoadFailed => _ar
      ? 'تعذر تحميل قائمة الصلاحيات.'
      : 'Could not load the permission catalogue.';
  static String get permissionSaveFailed => _ar
      ? 'تعذر حفظ الصلاحية. حاول مرة أخرى.'
      : 'The permission could not be saved. Please try again.';
  static String get createRole => _ar ? 'إنشاء دور' : 'Create role';
  static String get editRole => _ar ? 'تعديل الدور' : 'Edit role';
  static String get roleCreateTitle => _ar ? 'دور جديد' : 'New role';
  static String get roleEditTitle => _ar ? 'تعديل الدور' : 'Edit role';
  static String get roleCreateSubtitle => _ar
      ? 'سمّ الدور واختر الصلاحيات التي يحتاجها.'
      : 'Name the role and choose the permissions it needs.';
  static String get roleEditSubtitle => _ar
      ? 'حدّث الاسم والوصف والصلاحيات.'
      : 'Update the name, description and permissions.';
  static String get roleNameAr => _ar ? 'الاسم بالعربية' : 'Arabic name';
  static String get roleNameEn => _ar ? 'الاسم بالإنجليزية' : 'English name';
  static String get roleNameEnHint =>
      _ar ? 'اختياري، يُستخدم إن لم يُكتب' : 'Optional, falls back to Arabic';
  static String get roleDescriptionLabel => _ar ? 'الوصف' : 'Description';
  static String get roleDescriptionHint => _ar
      ? 'ماذا يفعل هذا الدور؟ (اختياري)'
      : 'What does this role do? (optional)';
  static String get roleNameRequired =>
      _ar ? 'اسم الدور بالعربية مطلوب.' : 'The Arabic role name is required.';
  static String get roleSystemIdentityLocked => _ar
      ? 'اسم دور النظام ووصفه غير قابلين للتعديل، ويمكن تعديل صلاحياته فقط.'
      : 'A system role\'s name and description are fixed; only its permissions can change.';
  static String get roleOwnerReadOnly => _ar
      ? 'دور المالك يملك كل الصلاحيات ضمنيًا ولا يمكن تعديله.'
      : 'The owner role implicitly holds every permission and cannot be edited.';
  static String get roleCreated => _ar ? 'تم إنشاء الدور.' : 'Role created.';
  static String get roleUpdated => _ar ? 'تم تحديث الدور.' : 'Role updated.';
  static String get deleteRole => _ar ? 'حذف الدور' : 'Delete role';
  static String get roleDeleted => _ar ? 'تم حذف الدور.' : 'Role deleted.';
  static String get roleDeleteFailed => _ar
      ? 'تعذر حذف الدور. حاول مرة أخرى.'
      : 'The role could not be deleted. Try again.';
  static String get roleSystemDeleteBlocked =>
      _ar ? 'لا يمكن حذف أدوار النظام.' : 'System roles cannot be deleted.';
  static String get roleAssignedDeleteBlocked => _ar
      ? 'لا يمكن حذف هذا الدور لأنه معيّن لموظف. غيّر دور الموظف أولاً.'
      : 'This role is assigned to a staff member. Reassign the staff member first.';
  static String get roleSaveFailed => _ar
      ? 'تعذر حفظ الدور. راجع البيانات وحاول مرة أخرى.'
      : 'The role could not be saved. Review the details and try again.';
  static String permissionsSelectedCount(int count) =>
      _ar ? 'المحدد: $count' : 'Selected: $count';
  static String get permissionsSelectAll => _ar ? 'تحديد الكل' : 'Select all';
  static String get permissionsClearAll => _ar ? 'مسح الكل' : 'Clear all';
  static String get permissionsOwnerOnly => _ar
      ? 'هذه الصلاحية يملكها المالك فقط ولا يمكن تعديلها.'
      : 'Only the owner can change this permission.';
  static String get permissionsCannotGrant => _ar
      ? 'لا تملك هذه الصلاحية، فلا يمكنك منحها.'
      : 'You do not hold this permission, so you cannot grant it.';
  static String get auditLog => _ar ? 'سجل التدقيق' : 'Audit log';
  static String get auditLogDescription => _ar
      ? 'تابع كل عملية مهمة في متجرك: من قام بها، وأين، وما الذي تغيّر.'
      : 'Follow every important change in your store: who made it, where, and what changed.';
  static String get auditRefresh => _ar ? 'تحديث' : 'Refresh';
  static String get auditFilterDomain =>
      _ar ? 'تصفية حسب القسم' : 'Filter by area';
  static String get auditFilterAllDomains => _ar ? 'كل الأقسام' : 'All areas';
  static String get auditFilterCritical =>
      _ar ? 'الحساسة فقط' : 'Sensitive only';
  static String get auditSearchHint => _ar
      ? 'ابحث في الأحداث أو المنفّذ أو الفرع'
      : 'Search events, staff or branch';

  static String get auditMetricTotal => _ar ? 'إجمالي الأحداث' : 'Total events';
  static String auditMetricTotalHint(int week) =>
      _ar ? '$week حدثًا خلال آخر 7 أيام' : '$week events in the last 7 days';
  static String get auditMetricToday => _ar ? 'أحداث اليوم' : 'Today';
  static String auditMetricTodayHint(String latest) =>
      _ar ? 'آخر حدث: $latest' : 'Last event: $latest';
  static String get auditMetricCritical =>
      _ar ? 'أحداث حساسة' : 'Sensitive events';
  static String auditMetricCriticalHint(int total) =>
      _ar ? 'الإجمالي: $total' : 'All time: $total';
  static String auditMetricCriticalWeekHint(int week) =>
      _ar ? 'خلال آخر 7 أيام: $week' : 'Last 7 days: $week';
  static String get auditMetricActors =>
      _ar ? 'الموظفون النشطون' : 'Active staff';
  static String auditMetricActorsHint(int branches) =>
      _ar ? 'على $branches من الفروع' : 'Across $branches branches';
  static String get auditMetricNoActivity =>
      _ar ? 'لا نشاط بعد' : 'No activity yet';

  static String get auditEmpty =>
      _ar ? 'لا توجد أحداث مسجلة بعد.' : 'No activity recorded yet.';
  static String get auditEmptyHint => _ar
      ? 'ستظهر هنا كل عمليات الإنشاء والتعديل والحذف التي يقوم بها فريقك.'
      : 'Creations, edits and deletions made by your team will appear here.';
  static String get auditNoMatches =>
      _ar ? 'لا توجد أحداث مطابقة للبحث.' : 'No activity matches your search.';
  static String auditRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من أصل $count حدثًا'
      : 'Showing $from–$to of $count events';

  static String get auditTableEvent => _ar ? 'الحدث' : 'Event';
  static String get auditTableActor => _ar ? 'المنفّذ' : 'Performed by';
  static String get auditTableBranch => _ar ? 'الفرع' : 'Branch';
  static String get auditTableTime => _ar ? 'الوقت' : 'Time';
  static String get auditTableSensitivity => _ar ? 'الحساسية' : 'Sensitivity';
  static String get auditOpenDetails => _ar ? 'عرض التفاصيل' : 'View details';
  static String get auditCriticalBadge => _ar ? 'حساس' : 'Sensitive';
  static String get auditNormalBadge => _ar ? 'عادي' : 'Normal';
  static String get auditSystemActor => _ar ? 'النظام' : 'System';
  static String get auditUnknownActor => _ar ? 'غير معروف' : 'Unknown';
  static String get auditStaffRole => _ar ? 'موظف' : 'Staff';
  static String get auditUnknownAction =>
      _ar ? 'نشاط غير مصنّف' : 'Uncategorized activity';

  static String get auditDetailsTitle => _ar ? 'تفاصيل الحدث' : 'Event details';
  static String auditDetailsSubtitle(int id) =>
      _ar ? 'رقم الحدث #$id' : 'Event #$id';
  static String get auditDetailsActor => _ar ? 'المنفّذ' : 'Performed by';
  static String get auditDetailsWhen => _ar ? 'وقت الحدث' : 'When';
  static String get auditDetailsBranch => _ar ? 'الفرع' : 'Branch';
  static String get auditDetailsEntity => _ar ? 'العنصر' : 'Item';
  static String get auditDetailsEntityId => _ar ? 'معرّف العنصر' : 'Item ID';
  static String get auditDetailsNoBranch =>
      _ar ? 'غير مرتبط بفرع' : 'Not linked to a branch';
  static String get auditDetailsChanges =>
      _ar ? 'ما الذي تغيّر؟' : 'What changed?';
  static String get auditDetailsNoChanges => _ar
      ? 'لا توجد تفاصيل تغييرات مسجلة لهذا الحدث.'
      : 'No change details were recorded for this event.';
  static String get auditDetailsBefore => _ar ? 'قبل' : 'Before';
  static String get auditDetailsAfter => _ar ? 'بعد' : 'After';
  static String get auditDetailsTechnical =>
      _ar ? 'البيانات التقنية' : 'Technical data';
  static String get auditDetailsActionCode =>
      _ar ? 'كود العملية' : 'Action code';
  static String get auditDetailsEntityType => _ar ? 'نوع العنصر' : 'Item type';
  static String get auditDetailsRawValues =>
      _ar ? 'القيم الخام (JSON)' : 'Raw values (JSON)';
  static String get auditDetailsClose => _ar ? 'إغلاق' : 'Close';
  static String auditDetailsChangedFields(int count) =>
      _ar ? '$count تغييرات مسجلة' : '$count recorded changes';
  static String get auditDetailsNoValue => _ar ? '—' : '—';

  static String get auditValueHasImage => _ar ? 'توجد صورة' : 'Image set';
  static String get auditValueNoImage => _ar ? 'بدون صورة' : 'No image';
  static String get auditValueQueued => _ar ? 'تمت الجدولة' : 'Queued';
  static String get auditValueNotQueued =>
      _ar ? 'لم تتم الجدولة' : 'Not queued';
  static String get auditValueRead => _ar ? 'مقروء' : 'Read';
  static String get auditValueUnread => _ar ? 'غير مقروء' : 'Unread';
  static String auditSelectedCount(int count) =>
      _ar ? '$count عناصر محددة' : '$count selected items';
  static String get auditValueEmptyList => _ar ? 'لا عناصر' : 'No items';
  static String get auditValueTypePromo => _ar ? 'عرض ترويجي' : 'Promotion';
  static String get auditValueTypeSystem => _ar ? 'نظام' : 'System';
  static String get auditValueTypeLoyalty => _ar ? 'ولاء' : 'Loyalty';
  static String get auditValueTypeSubscription =>
      _ar ? 'اشتراك' : 'Subscription';
  static String get auditValueTypeOrder => _ar ? 'حالة طلب' : 'Order status';
  static String get auditValueAudienceAll =>
      _ar ? 'كل العملاء' : 'All customers';
  static String get auditValueAudiencePush =>
      _ar ? 'مفعّلو الإشعارات' : 'Push-enabled customers';
  static String get auditValueAudienceDevice =>
      _ar ? 'أصحاب الأجهزة' : 'Customers with devices';
  static String get auditValueAudienceCustomer =>
      _ar ? 'عميل محدد' : 'One customer';
  static String get auditValueAppliesAll =>
      _ar ? 'كل المنتجات' : 'All products';
  static String get auditValueAppliesCategory =>
      _ar ? 'تصنيفات محددة' : 'Specific categories';
  static String get auditValueAppliesProduct =>
      _ar ? 'منتجات محددة' : 'Specific products';
  static String get auditValueDiscountPercentage =>
      _ar ? 'نسبة مئوية' : 'Percentage';
  static String get auditValueDiscountFixed =>
      _ar ? 'مبلغ ثابت' : 'Fixed amount';
  static String get auditValueStockRestock => _ar ? 'توريد' : 'Restock';
  static String get auditValueStockAdjustment =>
      _ar ? 'تسوية جرد' : 'Adjustment';
  static String get auditValueStockWaste => _ar ? 'تالف' : 'Waste';
  static String get auditValueStockReturn => _ar ? 'مرتجع' : 'Return';

  static String get auditDomainCore =>
      _ar ? 'الفروع والإعدادات' : 'Branches & settings';
  static String get auditDomainOrders => _ar ? 'الطلبات' : 'Orders';
  static String get auditDomainCatalog => _ar ? 'المنتجات' : 'Catalog';
  static String get auditDomainMarketing =>
      _ar ? 'التسويق والعروض' : 'Marketing';
  static String get auditDomainLoyalty => _ar ? 'الولاء والنقاط' : 'Loyalty';
  static String get auditDomainSubscriptions =>
      _ar ? 'الاشتراكات' : 'Subscriptions';
  static String get auditDomainEngagement =>
      _ar ? 'الإشعارات والتقييمات' : 'Notifications & reviews';
  static String get auditDomainInventory => _ar ? 'المخزون' : 'Inventory';
  static String get auditDomainStaff => _ar ? 'فريق العمل' : 'Staff';
  static String get auditDomainPayments => _ar ? 'المدفوعات' : 'Payments';
  static String get auditDomainSecurity =>
      _ar ? 'الأمان والصلاحيات' : 'Security';
  static String get auditDomainOther => _ar ? 'أخرى' : 'Other';

  static String get auditEntityBranch => _ar ? 'فرع' : 'Branch';
  static String get auditEntityCoupon => _ar ? 'كوبون' : 'Coupon';
  static String get auditEntityReward => _ar ? 'مكافأة' : 'Reward';
  static String get auditEntityRule => _ar ? 'قاعدة نقاط' : 'Points rule';
  static String get auditEntityReview => _ar ? 'تقييم' : 'Review';
  static String get auditEntityNotification => _ar ? 'إشعار' : 'Notification';
  static String get auditEntityCampaign =>
      _ar ? 'حملة إشعارات' : 'Notification campaign';
  static String get auditEntityOrder => _ar ? 'طلب' : 'Order';
  static String get auditEntityStock => _ar ? 'مخزون' : 'Stock';
  static String get auditEntityStaff => _ar ? 'موظف' : 'Staff member';
  static String get auditEntityOther => _ar ? 'عنصر' : 'Item';

  static String get auditActionBranchCreate =>
      _ar ? 'إنشاء فرع' : 'Branch created';
  static String get auditActionBranchUpdate =>
      _ar ? 'تعديل بيانات فرع' : 'Branch updated';
  static String get auditActionBranchDelete =>
      _ar ? 'حذف فرع' : 'Branch deleted';
  static String get auditActionBranchActivate =>
      _ar ? 'تفعيل فرع' : 'Branch activated';
  static String get auditActionBranchDeactivate =>
      _ar ? 'إيقاف فرع' : 'Branch deactivated';
  static String get auditActionBranchImage =>
      _ar ? 'تحديث صورة فرع' : 'Branch image updated';
  static String get auditActionCouponCreate =>
      _ar ? 'إنشاء كوبون' : 'Coupon created';
  static String get auditActionCouponUpdate =>
      _ar ? 'تعديل كوبون' : 'Coupon updated';
  static String get auditActionCouponDelete =>
      _ar ? 'حذف كوبون' : 'Coupon deleted';
  static String get auditActionCouponActivate =>
      _ar ? 'تفعيل كوبون' : 'Coupon activated';
  static String get auditActionCouponPause =>
      _ar ? 'إيقاف كوبون مؤقتًا' : 'Coupon paused';
  static String get auditActionRewardCreate =>
      _ar ? 'إنشاء مكافأة' : 'Reward created';
  static String get auditActionRewardUpdate =>
      _ar ? 'تعديل مكافأة' : 'Reward updated';
  static String get auditActionRewardDelete =>
      _ar ? 'حذف مكافأة' : 'Reward deleted';
  static String get auditActionRewardActivate =>
      _ar ? 'تفعيل مكافأة' : 'Reward activated';
  static String get auditActionRewardPause =>
      _ar ? 'إيقاف مكافأة مؤقتًا' : 'Reward paused';
  static String get auditActionRuleCreate =>
      _ar ? 'إنشاء قاعدة نقاط' : 'Points rule created';
  static String get auditActionRuleUpdate =>
      _ar ? 'تعديل قاعدة نقاط' : 'Points rule updated';
  static String get auditActionReviewPublish =>
      _ar ? 'نشر تقييم' : 'Review published';
  static String get auditActionReviewHide =>
      _ar ? 'إخفاء تقييم' : 'Review hidden';
  static String get auditActionReviewDelete =>
      _ar ? 'حذف تقييم' : 'Review deleted';
  static String get auditActionNotificationSend =>
      _ar ? 'إرسال إشعار' : 'Notification sent';
  static String get auditActionNotificationResend =>
      _ar ? 'إعادة إرسال إشعار' : 'Notification resent';
  static String get auditActionNotificationRead =>
      _ar ? 'تغيير حالة قراءة إشعار' : 'Notification read state changed';
  static String get auditActionNotificationDelete =>
      _ar ? 'حذف إشعار' : 'Notification deleted';
  static String get auditActionOrderStatus =>
      _ar ? 'تحديث حالة طلب' : 'Order status updated';
  static String get auditActionStockAdjust =>
      _ar ? 'تعديل المخزون' : 'Stock adjusted';
  static String get auditActionStaffProvision =>
      _ar ? 'إضافة موظف' : 'Staff member added';

  static String get auditFieldCode => _ar ? 'الكود' : 'Code';
  static String get auditFieldNameAr => _ar ? 'الاسم بالعربية' : 'Arabic name';
  static String get auditFieldNameEn =>
      _ar ? 'الاسم بالإنجليزية' : 'English name';
  static String get auditFieldTitleAr =>
      _ar ? 'العنوان بالعربية' : 'Arabic title';
  static String get auditFieldTitleEn =>
      _ar ? 'العنوان بالإنجليزية' : 'English title';
  static String get auditFieldDescriptionAr =>
      _ar ? 'الوصف بالعربية' : 'Arabic description';
  static String get auditFieldDescriptionEn =>
      _ar ? 'الوصف بالإنجليزية' : 'English description';
  static String get auditFieldBody => _ar ? 'نص الرسالة' : 'Message body';
  static String get auditFieldAddressAr =>
      _ar ? 'العنوان بالعربية' : 'Arabic address';
  static String get auditFieldAddressEn =>
      _ar ? 'العنوان بالإنجليزية' : 'English address';
  static String get auditFieldCity => _ar ? 'المدينة' : 'City';
  static String get auditFieldDistrict => _ar ? 'الحي' : 'District';
  static String get auditFieldPhone => _ar ? 'الهاتف' : 'Phone';
  static String get auditFieldLatitude => _ar ? 'خط العرض' : 'Latitude';
  static String get auditFieldLongitude => _ar ? 'خط الطول' : 'Longitude';
  static String get auditFieldOpensAt => _ar ? 'وقت الفتح' : 'Opening time';
  static String get auditFieldClosesAt => _ar ? 'وقت الإغلاق' : 'Closing time';
  static String get auditFieldDiscountType =>
      _ar ? 'نوع الخصم' : 'Discount type';
  static String get auditFieldDiscountValue =>
      _ar ? 'قيمة الخصم' : 'Discount value';
  static String get auditFieldMaxDiscount =>
      _ar ? 'أقصى خصم' : 'Maximum discount';
  static String get auditFieldMinOrder =>
      _ar ? 'الحد الأدنى للطلب' : 'Minimum order';
  static String get auditFieldAppliesTo =>
      _ar ? 'نطاق الكوبون' : 'Coupon scope';
  static String get auditFieldUsageLimit =>
      _ar ? 'حد الاستخدام' : 'Usage limit';
  static String get auditFieldPerUser =>
      _ar ? 'حد الاستخدام للعميل' : 'Limit per customer';
  static String get auditFieldStartsAt => _ar ? 'تاريخ البداية' : 'Start date';
  static String get auditFieldEndsAt => _ar ? 'تاريخ الانتهاء' : 'End date';
  static String get auditFieldCategories =>
      _ar ? 'التصنيفات المحددة' : 'Selected categories';
  static String get auditFieldProducts =>
      _ar ? 'المنتجات المحددة' : 'Selected products';
  static String get auditFieldProduct => _ar ? 'المنتج' : 'Product';
  static String get auditFieldPointsCost =>
      _ar ? 'تكلفة النقاط' : 'Points cost';
  static String get auditFieldStockAvailable =>
      _ar ? 'المخزون المتاح' : 'Available stock';
  static String get auditFieldPublished => _ar ? 'حالة النشر' : 'Publish state';
  static String get auditFieldRead => _ar ? 'حالة القراءة' : 'Read state';
  static String get auditFieldType => _ar ? 'النوع' : 'Type';
  static String get auditFieldAudience => _ar ? 'الجمهور' : 'Audience';
  static String get auditFieldAudienceUser =>
      _ar ? 'العميل المستهدف' : 'Target customer';
  static String get auditFieldRecipients =>
      _ar ? 'عدد المستلمين' : 'Recipients';
  static String get auditFieldQueued => _ar ? 'حالة الإرسال' : 'Delivery state';
  static String get auditFieldUser => _ar ? 'المستخدم' : 'User';
  static String get auditFieldPointsRate =>
      _ar ? 'النقاط لكل ريال' : 'Points per riyal';
  static String get auditFieldPointValue => _ar ? 'قيمة النقطة' : 'Point value';
  static String get auditFieldBranch => _ar ? 'الفرع' : 'Branch';
  static String get auditFieldDelta => _ar ? 'كمية التعديل' : 'Quantity change';
  static String get auditFieldReason => _ar ? 'السبب' : 'Reason';
  static String get auditFieldResult => _ar ? 'النتيجة' : 'Result';
  static String get auditFieldRating => _ar ? 'التقييم' : 'Rating';
  static String get auditFieldComment => _ar ? 'التعليق' : 'Comment';
  static String get auditFieldNote => _ar ? 'ملاحظة' : 'Note';
  static String get auditFieldOther => _ar ? 'حقل إضافي' : 'Additional field';

  static String get branches => _ar ? 'الفروع' : 'Branches';
  static String get deliveryZones => _ar ? 'مناطق التوصيل' : 'Delivery zones';
  static String get content => _ar ? 'المحتوى' : 'Content';

  static String get contentDescription => _ar
      ? 'إدارة المستندات القانونية والأسئلة الشائعة. تُدار شرائح البداية من المحرر البصري.'
      : 'Manage legal documents and FAQs. Onboarding slides are managed in the Visual Editor.';

  static String get contentLegalDocuments =>
      _ar ? 'المستندات القانونية' : 'Legal documents';

  static String get contentFaqItems => _ar ? 'الأسئلة الشائعة' : 'FAQs';

  static String get contentOnboardingSlides =>
      _ar ? 'شرائح التعريف' : 'Onboarding slides';

  static String get contentCreate => _ar ? 'إضافة محتوى' : 'Add content';
  static String get contentCreateLegal =>
      _ar ? 'إضافة مستند قانوني' : 'Add legal document';
  static String get contentCreateFaq => _ar ? 'إضافة سؤال' : 'Add FAQ';
  static String get contentCreateSlide => _ar ? 'إضافة شريحة' : 'Add slide';
  static String get contentEdit => _ar ? 'تعديل المحتوى' : 'Edit content';
  static String get contentSave => _ar ? 'حفظ المحتوى' : 'Save content';
  static String get contentDelete => _ar ? 'حذف المحتوى' : 'Delete content';
  static String get contentDeleteTitle =>
      _ar ? 'تأكيد الحذف' : 'Confirm deletion';
  static String contentDeleteMessage(String title) => _ar
      ? 'هل تريد حذف "$title"؟ يمكنك التراجع خلال ١٠ ثوانٍ من ظهور التنبيه.'
      : 'Delete "$title"? You can undo within 10 seconds from the notification.';
  static String get contentLoadFailed =>
      _ar ? 'تعذر تحميل المحتوى.' : 'Could not load content.';
  static String get contentActionFailed =>
      _ar ? 'تعذر حفظ تغيير المحتوى.' : 'Could not save the content change.';
  static String get contentSaveSucceeded =>
      _ar ? 'تم حفظ المحتوى.' : 'Content saved.';
  static String get contentDeleteSucceeded =>
      _ar ? 'تم حذف المحتوى.' : 'Content deleted.';
  static String get contentNoItems => _ar
      ? 'لا يوجد محتوى في هذا القسم.'
      : 'There is no content in this section.';
  static String get contentNoSearchResults =>
      _ar ? 'لا توجد نتائج مطابقة.' : 'No matching content.';
  static String get contentStarterPreview =>
      _ar ? 'افتراضي تطبيق العميل' : 'Customer app default';
  static String get contentStarterNotice => _ar
      ? 'هذه النصوص الافتراضية التي يعرضها تطبيق العميل حاليًا. احفظ المجموعة كاملة في المحتوى لإدارتها من هنا.'
      : 'These are the starter texts currently shown by the Customer app. Save the full set to CMS to manage them here.';
  static String get contentPublishStarter =>
      _ar ? 'حفظ الافتراضيات في المحتوى' : 'Save defaults to CMS';
  static String get contentOnboardingManagedByVisualEditor => _ar
      ? 'شرائح البداية الفعلية تُدار من المحرر البصري. عند عدم وجود تصميم منشور، يعرض التطبيق الشرائح المضمنة فيه.'
      : 'Customer onboarding slides are managed in the Visual Editor. The app uses its built-in slides until a design is published.';
  static String get contentOpenVisualEditor =>
      _ar ? 'فتح المحرر البصري' : 'Open Visual Editor';
  static String get contentSlug => _ar ? 'المعرّف المختصر' : 'Slug';
  static String get contentTitleArabic =>
      _ar ? 'العنوان بالعربية' : 'Arabic title';
  static String get contentTitleEnglish =>
      _ar ? 'العنوان بالإنجليزية' : 'English title';
  static String get contentBodyArabic => _ar ? 'النص بالعربية' : 'Arabic text';
  static String get contentBodyEnglish =>
      _ar ? 'النص بالإنجليزية' : 'English text';
  static String get contentVersion => _ar ? 'الإصدار' : 'Version';
  static String get contentCategory => _ar ? 'الفئة' : 'Category';
  static String get contentQuestionArabic =>
      _ar ? 'السؤال بالعربية' : 'Arabic question';
  static String get contentQuestionEnglish =>
      _ar ? 'السؤال بالإنجليزية' : 'English question';
  static String get contentAnswerArabic =>
      _ar ? 'الإجابة بالعربية' : 'Arabic answer';
  static String get contentAnswerEnglish =>
      _ar ? 'الإجابة بالإنجليزية' : 'English answer';
  static String get contentImageUrl => _ar ? 'رابط الصورة' : 'Image URL';
  static String get contentSortOrder => _ar ? 'ترتيب العرض' : 'Display order';
  static String get contentPublished =>
      _ar ? 'منشور للعملاء' : 'Published to customers';
  static String get contentActive =>
      _ar ? 'نشط للعملاء' : 'Active for customers';
  static String get contentRequiredField =>
      _ar ? 'هذا الحقل مطلوب.' : 'This field is required.';
  static String get contentInvalidSlug => _ar
      ? 'استخدم أحرفًا إنجليزية صغيرة وشرطة سفلية فقط.'
      : 'Use lowercase English letters and underscores only.';
  static String get contentInvalidImageUrl => _ar
      ? 'أدخل رابط صورة صالحًا يبدأ بـ http أو https.'
      : 'Enter a valid http or https image URL.';
  static String get contentInvalidSortOrder =>
      _ar ? 'أدخل رقم ترتيب صحيحًا.' : 'Enter a valid display order.';
  static String get contentStatusPublished => _ar ? 'منشور' : 'Published';
  static String get contentStatusDraft => _ar ? 'مسودة' : 'Draft';
  static String get contentStatusActive => _ar ? 'نشط' : 'Active';
  static String get contentStatusInactive => _ar ? 'غير نشط' : 'Inactive';
  static String get appSettings => _ar ? 'إعدادات التطبيق' : 'App settings';
  static String get coupons => _ar ? 'الكوبونات' : 'Coupons';
  static String get studioNoMatches =>
      _ar ? 'لا توجد نتائج مطابقة' : 'No matching results';
  static String studioJsonLine(int line) =>
      _ar ? 'خطأ في صيغة JSON عند السطر $line' : 'Invalid JSON on line $line';
  static String get studioFormat => _ar ? 'تنسيق' : 'Format';
  static String get studioPreviewJson =>
      _ar ? 'تطبيق على المعاينة' : 'Apply to preview';
  static String get studioInvalidJson =>
      _ar ? 'تحقق من صيغة JSON' : 'Check the JSON syntax';
  static String get studioObjectRequired => _ar
      ? 'يجب أن يكون المحتوى كائن JSON.'
      : 'The design must be a JSON object.';
  static String get studioInvalidDesign =>
      _ar ? 'ملف التصميم غير صالح' : 'Invalid design file';
  static String get studioApplyFailed => _ar
      ? 'تعذر تطبيق التصميم. حاول مجددًا.'
      : 'Could not apply the design. Try again.';
  static String get studioRolePrimary => _ar ? 'اللون الأساسي' : 'Primary';
  static String get studioRoleSecondary => _ar ? 'اللون الثانوي' : 'Secondary';
  static String get studioRoleBackground => _ar ? 'خلفية الصفحة' : 'Background';
  static String get studioRoleSurface => _ar ? 'سطح البطاقات' : 'Card surface';
  static String get studioRoleTextPrimary => _ar ? 'النص الرئيسي' : 'Main text';
  static String get studioRoleTextSecondary =>
      _ar ? 'النص الثانوي' : 'Secondary text';
  static String get studioRoleBorder =>
      _ar ? visualEditorBorderAndFieldText : 'Borders and fields';
  static String get studioRoleSuccess => _ar ? 'النجاح' : 'Success';
  static String get studioRoleError => _ar ? 'الخطأ' : 'Error';
  static String get studioRoleDisabled => _ar ? 'المعطّل' : 'Disabled';
  static String get colorHistory =>
      _ar ? 'ألوان استخدمتها مؤخرًا' : 'Recently used';
  static String get editorBanner => _ar ? 'بانر' : 'Banner';
  static String get manualBannerTarget =>
      _ar ? 'إدخال معرّف الوجهة يدويًا' : 'Enter target ID manually';
  static String get unlistedBannerTarget =>
      _ar ? 'وجهة خارج القائمة' : 'Unlisted target';
  static String get banners => _ar ? 'البانرات' : 'Banners';
  static String get loyalty => _ar ? 'الولاء والنقاط' : 'Loyalty and points';
  static String get subscriptions => _ar ? 'الاشتراكات' : 'Subscriptions';
  static String get subscriptionPlans =>
      _ar ? 'باقات الاشتراكات' : 'Subscription plans';
  static String get subscriptionPlanImageSection =>
      _ar ? 'صورة الباقة' : 'Plan image';
  static String get subscriptionPlanImageEmpty =>
      _ar ? 'لم تُضف صورة لهذه الباقة' : 'No image has been added to this plan';
  static String get subscriptionPlanImageDescription => _ar
      ? 'تظهر هذه الصورة لعملاء التطبيق في تفاصيل الباقة.'
      : 'This image is shown to customers in the plan details.';
  static String get subscriptionPlanImageEdit =>
      _ar ? 'تغيير الصورة' : 'Change image';
  static String get reviews => _ar ? 'التقييمات' : 'Reviews';
  static String get notifications => _ar ? 'الإشعارات' : 'Notifications';
  static String get favorites => _ar ? 'المفضلة' : 'Favorites';
  static String get customerWebsites =>
      _ar ? 'مواقع العملاء' : 'Customer websites';
  static String get customerWebsitesDescription => _ar
      ? 'عرض إعدادات المواقع وبيانات التواصل التي أرسلها العملاء.'
      : 'View customer submitted website settings and contact details.';
  static String get websitesLoadFailed =>
      _ar ? 'تعذر تحميل مواقع العملاء.' : 'Could not load customer websites.';
  static String get websitesEmpty =>
      _ar ? 'لا توجد مواقع عملاء مطابقة.' : 'No matching customer websites.';
  static String get websiteUntitled =>
      _ar ? 'موقع بلا عنوان' : 'Untitled website';
  static String get websiteCustomerId => _ar ? 'معرّف العميل' : 'Customer ID';
  static String get websiteTheme => _ar ? 'القالب' : 'Theme';
  static String get websitePhone => _ar ? 'الهاتف' : 'Phone';
  static String get websiteNotAvailable => _ar ? 'غير متوفر' : 'Not provided';
  static String websitesRowsLabel(int from, int to, int count) =>
      _ar ? '$from–$to من $count موقع' : '$from–$to of $count websites';
  static String get aiKnowledge =>
      _ar ? 'معرفة المساعد الذكي' : 'Assistant knowledge';
  static String get adminAssistantTitle =>
      _ar ? 'المساعد الذكي' : 'AI assistant';
  static String get adminAssistantSubtitle =>
      _ar ? 'محادثة سريعة' : 'Quick chat';
  static String get adminAssistantOpen =>
      _ar ? 'افتح المساعد الذكي' : 'Open AI assistant';
  static List<String> get adminAssistantHints => _ar
      ? const [
          'اسألني عن مبيعات اليوم',
          'ما الطلبات الجديدة؟',
          'ما المنتجات الأكثر مبيعًا؟',
          'هل توجد مواد منخفضة المخزون؟',
          'قارن مبيعات هذا الأسبوع بالأسبوع الماضي',
        ]
      : const [
          'Ask me about today’s sales',
          'What are the new orders?',
          'Which products sell best?',
          'Is any stock running low?',
          'Compare this week’s sales with last week',
        ];
  static String get adminAssistantScopeNotice => _ar
      ? 'اسأل عن المنتجات والطلبات والعملاء والمبيعات والمخزون. أستخدم البيانات التي تسمح بها صلاحياتك وفروعك، وأعرض عليك أي تغيير لمراجعته قبل التأكيد.'
      : 'Ask about products, orders, customers, sales, and stock. I use data allowed by your permissions and branches, and show changes for review before confirmation.';
  static String get adminAssistantWelcome => _ar
      ? 'أهلًا! اسألني بطريقتك عن شغل الكافيه. أقدر أبحث في بيانات النظام، وأراجع معك أي عملية قبل تنفيذها.'
      : 'Hi! Ask naturally about cafe operations. I can look up system data and review an action with you before it runs.';
  static String get adminAssistantInputHint =>
      _ar ? 'اكتب رسالتك...' : 'Message the assistant...';
  static String get adminAssistantSend => _ar ? 'إرسال' : 'Send';
  static String get adminAssistantFailure => _ar
      ? 'حدثت مشكلة أثناء الاتصال. حاول مرة أخرى.'
      : 'There was a connection problem. Please try again.';
  static String get adminAssistantProviderFailure => _ar
      ? 'خدمة الذكاء الاصطناعي غير متاحة حاليًا. راجع إعداد مزوّد الذكاء الاصطناعي ومفتاحه من مركز المعرفة.'
      : 'The AI service is unavailable. Check the provider and API key in AI Knowledge settings.';
  static String get adminAssistantSessionFailure => _ar
      ? 'انتهت جلسة الدخول. سجّل الدخول مرة أخرى ثم أعد المحاولة.'
      : 'Your session has expired. Sign in again and retry.';
  static String get aiKnowledgeSubtitle => _ar
      ? 'إعداد مزوّد الذكاء الاصطناعي، أسلوب الرد، ومعلومات الكافيه التي يعتمد عليها المساعد.'
      : 'Configure the AI provider, response style, and the café knowledge used by the assistant.';
  static String get aiKnowledgeSettingsTab =>
      _ar ? 'الاتصال والإعدادات' : 'Connection & settings';
  static String get aiKnowledgeArticlesTab =>
      _ar ? 'مقالات المعرفة' : 'Knowledge articles';
  static String get aiKnowledgeRepliesTab =>
      _ar ? 'أسلوب الردود' : 'Response behavior';
  static String get aiKnowledgeSettingsHint =>
      _ar ? 'النموذج والمفاتيح وحالة التشغيل' : 'Model, keys and running state';
  static String get aiKnowledgeArticlesNavHint => _ar
      ? 'ما يعرفه المساعد عن الكافيه وخدماته'
      : 'What the assistant knows about the café';
  static String get aiKnowledgeRepliesNavHint => _ar
      ? 'طريقة كلام المساعد وأمثلة جاهزة'
      : 'How the assistant talks, with ready examples';
  static String get aiKnowledgeFreeTier => _ar ? 'مجاني بحدود' : 'Free tier';
  static String get aiKnowledgePaidTier => _ar ? 'مدفوع' : 'Paid';
  static String get aiKnowledgeCustomTier =>
      _ar ? 'مزود مخصص' : 'Custom provider';
  static String get aiKnowledgeSuggestedModels =>
      _ar ? 'نماذج مقترحة' : 'Suggested models';
  static String get aiKnowledgeEnableTitle =>
      _ar ? 'تشغيل المساعد' : 'Assistant on';
  static String get aiKnowledgeEnableHint => _ar
      ? 'أوقفه مؤقتًا دون حذف الإعدادات'
      : 'Pause it without deleting settings';
  static String get aiKnowledgeArticleInactive => _ar ? 'موقوف' : 'Paused';
  static String get aiKnowledgeReady =>
      _ar ? 'المساعد جاهز للإعداد الحالي' : 'Assistant configuration is ready';
  static String get aiKnowledgeStatus =>
      _ar ? 'حالة المساعد' : 'Assistant status';
  static String get aiKnowledgeNeedsSetup =>
      _ar ? 'أكمل إعداد المساعد' : 'Finish assistant setup';
  static String get aiKnowledgeProviderTitle =>
      _ar ? 'مزود الذكاء الاصطناعي' : 'AI provider';
  static String get aiKnowledgeProviderHint => _ar
      ? 'اضبط مفتاحًا مستقلًا لتطبيق العملاء وآخر للوحة الإدارة، واختر القنوات التي تستخدمهما. تُحفظ المفاتيح في خزنة الخادم ولا تظهر بعد الحفظ.'
      : 'Set separate keys for customer responses and the admin dashboard, then choose which channels use them. Keys are stored in the server vault and never shown again.';
  static String get aiKnowledgeProvider => _ar ? 'المزود' : 'Provider';
  static String get aiKnowledgeModel => _ar ? 'اسم النموذج' : 'Model name';
  static String get aiKnowledgeChannelModelHint => _ar
      ? 'حدد مزودًا ونموذجًا مستقلين لهذه القناة. تُستخدم إعداداتهما مع مفتاح API الخاص بها.'
      : 'Choose a provider and model for this channel. They are used with its own API key.';
  static String get aiKnowledgeBaseUrl =>
      _ar ? 'الرابط الأساسي للمزود' : 'Provider base URL';
  static String get aiKnowledgeApiKey => _ar ? 'مفتاح API' : 'API key';
  static String get aiKnowledgeApiKeyHint =>
      _ar ? 'أدخل مفتاح المزود' : 'Enter the provider key';
  static String get aiKnowledgeKeyReplaceHint => _ar
      ? 'اتركه فارغًا للاحتفاظ بالمفتاح الحالي'
      : 'Leave blank to keep the current key';
  static String get aiKnowledgeKeyConfigured =>
      _ar ? 'المفتاح محفوظ بأمان' : 'Key is stored securely';
  static String get aiKnowledgeKeyMissing => _ar
      ? 'لم يُضف مفتاح لهذا القسم بعد'
      : 'No key has been added for this channel';
  static String get aiKnowledgeLegacyKeyMissing =>
      _ar ? 'لم يُضف مفتاح للمزود بعد' : 'No provider key has been added';
  static String get aiKnowledgeKeysTitle =>
      _ar ? 'مفاتيح المزود' : 'Provider keys';
  static String get aiKnowledgeKeySecurityNote => _ar
      ? 'يُحفظ كل مفتاح على الخادم في خزنة آمنة ولا يمكن عرضه بعد الحفظ. ترك الحقل فارغًا يحتفظ بالمفتاح الحالي. عند تفعيل استخدام مفتاح القناة وعدم ضبطه، لن يُستخدم مفتاح بديل.'
      : 'Each key is stored server-side in a secure vault and cannot be viewed again. Leave a field blank to keep its current key. If a channel is set to use its key but none is configured, no other key is used as a fallback.';
  static String get aiKnowledgeCustomerChannel =>
      _ar ? 'تطبيق العملاء' : 'Customer app';
  static String get aiKnowledgeAdminChannel =>
      _ar ? 'لوحة الإدارة' : 'Admin dashboard';
  static String get aiKnowledgeUseCustomerKey => _ar
      ? 'استخدم مفتاح هذا القسم لردود العملاء'
      : 'Use this key for customer responses';
  static String get aiKnowledgeUseAdminKey => _ar
      ? 'استخدم مفتاح هذا القسم لردود لوحة الإدارة'
      : 'Use this key for admin dashboard responses';
  static String get aiKnowledgeCustomerKeyHint => _ar
      ? 'عند إيقافه، يستخدم تطبيق العملاء المزودات العامة المضبوطة على الخادم.'
      : 'When off, customer responses use server-configured shared providers.';
  static String get aiKnowledgeAdminKeyHint => _ar
      ? 'عند إيقافه، تستخدم لوحة الإدارة المزودات العامة المضبوطة على الخادم.'
      : 'When off, admin responses use server-configured shared providers.';
  static String get aiKnowledgeTestKey => _ar ? 'اختبار المفتاح' : 'Test key';
  static String get aiKnowledgeTestTools =>
      _ar ? 'اختبار استدعاء الأدوات' : 'Test tool calling';
  static String get aiKnowledgeToolTestSucceeded => _ar
      ? 'أعاد النموذج استدعاء أداة أصليًا. لم تُنفذ أي عملية تجارية.'
      : 'The model returned a native tool call. No business action was executed.';
  static String get aiKnowledgeKeyTestSucceeded => _ar
      ? 'المفتاح اتصل بالمزود بنجاح.'
      : 'The key connected to the provider successfully.';
  static String get aiKnowledgeKeyTestFailed => _ar
      ? 'فشل اختبار المفتاح أو إعدادات المزود. راجع المزود والنموذج والرابط.'
      : 'The key or provider settings could not be verified. Check the provider, model, and URL.';

  /// Maps the server's key-test failure code to the cause the admin can act on.
  static String aiKnowledgeKeyTestReason(String code) {
    switch (code) {
      case 'provider_rejected_key':
        return _ar
            ? 'المزود رفض المفتاح. تأكد إن المفتاح منسوخ كامل وإنه شغال ومفعّل للنموذج.'
            : 'The provider rejected the key. Make sure it is copied in full and active for this model.';
      case 'provider_model_unavailable':
        return _ar
            ? 'النموذج المكتوب غير متاح عند المزود. راجع اسم النموذج.'
            : 'The model is not available at the provider. Check the model name.';
      case 'provider_unavailable':
        return _ar
            ? 'خدمة المزود مشغولة حاليًا، والمفتاح لم يُرفض. جرّب بعد دقائق.'
            : 'The provider is busy right now and the key was not rejected. Try again in a few minutes.';
      case 'provider_rate_limited':
        return _ar
            ? 'وصلت لحد الاستخدام المسموح عند المزود. جرّب بعد قليل.'
            : 'The provider usage limit was reached. Try again shortly.';
      case 'provider_test_rate_limited':
        return _ar
            ? 'وصلت لحد اختبارات المساعد المسموح به. جرّب لاحقًا.'
            : 'The assistant test limit was reached. Try again later.';
      case 'provider_test_quota_unavailable':
        return _ar
            ? 'تعذر التحقق من حد الاختبارات الآن. جرّب بعد قليل.'
            : 'The test usage limit could not be checked. Try again shortly.';
      case 'provider_timeout':
        return _ar
            ? 'المزود تأخر في الرد. جرّب مرة تانية.'
            : 'The provider took too long to respond. Try again.';
      case 'provider_unreachable':
        return _ar
            ? 'تعذر الوصول إلى رابط المزود. راجع الرابط.'
            : 'The provider URL could not be reached. Check the URL.';
      case 'provider_empty_response':
      case 'provider_settings_rejected':
        return _ar
            ? 'المزود رفض الطلب أو رجع ردًا فارغًا. راجع النموذج والرابط.'
            : 'The provider rejected the request or sent an empty reply. Check the model and URL.';
      case 'invalid_provider_settings':
        return _ar
            ? 'إعدادات المزود غير صالحة. الرابط لازم يكون https عام.'
            : 'The provider settings are invalid. The URL must be a public https address.';
      case 'native_tool_calling_unavailable':
        return _ar
            ? 'لم يُرجع النموذج استدعاء أداة أصليًا. اختر نموذجًا يدعم الأدوات أو راجع إعدادات المزود.'
            : 'The model did not return a native tool call. Choose a tool-capable model or review provider settings.';
      default:
        return aiKnowledgeKeyTestFailed;
    }
  }

  static String get aiUsageTitle => _ar
      ? 'استهلاك المساعد خلال آخر 30 يومًا'
      : 'Assistant usage · last 30 days';
  static String get aiUsageSubtitle => _ar
      ? 'طلبات ناجحة ورموز الاستخدام التي أبلغ عنها المزود فقط.'
      : 'Successful requests and token usage reported by the provider only.';
  static String get aiUsageNoData => _ar
      ? 'لا توجد بيانات استهلاك مسجلة بعد. تُسجّل البيانات بعد تطبيق ترحيل قياس الاستخدام.'
      : 'No usage has been recorded yet. Usage appears after the telemetry migration is applied.';
  static String get aiUsageUnavailable => _ar
      ? 'تعذر تحميل الاستهلاك. تأكد من تطبيق ترحيل قياس الاستخدام وتحديث صلاحيات قاعدة البيانات.'
      : 'Usage could not be loaded. Apply the usage telemetry migration and refresh database permissions.';
  static String get aiUsageOpenBillingDashboard =>
      _ar ? 'فتح لوحة فواتير المزود' : 'Open provider billing dashboard';
  static String get aiUsageDashboardCouldNotOpen => _ar
      ? 'تعذر فتح لوحة المزود. افتحها من المتصفح.'
      : 'Could not open the provider dashboard. Open it in your browser.';
  static String get aiUsageBillingNote => _ar
      ? 'هذه أرقام استخدام وليست رصيدًا ماليًا. رصيد الفوترة والتكلفة الفعلية يظهران في لوحة حساب المزود.'
      : 'Usage is not a monetary balance. Billing balance and actual cost are available in the provider dashboard.';
  static String get aiUsageRequests => _ar ? 'الطلبات' : 'Requests';
  static String get aiUsageReported =>
      _ar ? 'طلبات معها بيانات رموز' : 'Requests with token data';
  static String get aiUsagePromptTokens =>
      _ar ? 'رموز الإدخال' : 'Input tokens';
  static String get aiUsageCompletionTokens =>
      _ar ? 'رموز الإخراج' : 'Output tokens';
  static String get aiUsageTotalTokens =>
      _ar ? 'إجمالي الرموز' : 'Total tokens';
  static String get aiKnowledgeBehaviorTitle =>
      _ar ? 'طريقة عمل المساعد' : 'Assistant behavior';
  static String get aiKnowledgeBehaviorHint => _ar
      ? 'اكتب تعليمات واضحة لما يقوله المساعد، وحدد نبرة الرد وطوله والرد الاحتياطي.'
      : 'Set clear instructions, response tone and length, and the fallback reply.';
  static String get aiKnowledgeTone => _ar ? 'نبرة الرد' : 'Response tone';
  static String get aiKnowledgeReplyLength =>
      _ar ? 'الحد الأقصى لطول الرد' : 'Maximum reply length';
  static String get aiKnowledgeSystemPrompt =>
      _ar ? 'تعليمات المساعد الأساسية' : 'Assistant instructions';
  static String get aiKnowledgeFallbackReply =>
      _ar ? 'الرد عند تعذر الإجابة' : 'Fallback reply';
  static String get aiKnowledgeSaveSettings =>
      _ar ? 'حفظ إعدادات المساعد' : 'Save assistant settings';
  static String get aiKnowledgeSaved =>
      _ar ? 'تم حفظ إعدادات المساعد' : 'Assistant settings saved';
  static String get aiKnowledgeArticleSaved =>
      _ar ? 'تم حفظ المقال' : 'Article saved';
  static String get aiKnowledgeAddArticle =>
      _ar ? 'إضافة معلومة' : 'Add knowledge';
  static String get aiKnowledgeEditArticle =>
      _ar ? 'تعديل المعلومة' : 'Edit knowledge';
  static String get aiKnowledgeDeleteTitle =>
      _ar ? 'حذف المعلومة؟' : 'Delete this article?';
  static String get aiKnowledgeArticlesHint => _ar
      ? 'مقالات معتمدة يعتمد عليها المساعد في الأسئلة عن الكافيه وخدماته.'
      : 'Approved articles that ground answers about the café and its services.';
  static String get aiKnowledgeNoArticles =>
      _ar ? 'لا توجد مقالات معرفة بعد' : 'No knowledge articles yet';
  static String get aiKnowledgeArticlesCount => _ar ? 'معلومة' : 'articles';
  static String get aiKnowledgeRepliesTitle =>
      _ar ? 'تخصيص ردود المساعد' : 'Customize assistant replies';
  static String get aiKnowledgeRepliesHint => _ar
      ? 'هذه التعليمات تغيّر طريقة صياغة الرد، أما الأسعار والتوفر فتأتي من بيانات المتجر.'
      : 'These settings guide phrasing; prices and availability still come from live store data.';
  static String get aiKnowledgeExamplesTitle =>
      _ar ? 'أمثلة الردود' : 'Reply examples';
  static String get aiKnowledgeExamplesHint => _ar
      ? 'أمثلة عربية تساعد المساعد على الالتزام بصوت علامتك التجارية.'
      : 'Arabic examples help the assistant follow your brand voice.';
  static String get aiKnowledgeExamplesNotice => _ar
      ? 'إدارة أمثلة الردود ستُربط بمكتبة أنماط المحادثة في قاعدة البيانات.'
      : 'Reply examples will be connected to the conversation pattern library.';
  static String get aiKnowledgeAddExample =>
      _ar ? 'إضافة مثال رد' : 'Add reply example';
  static String get aiKnowledgeEditExample =>
      _ar ? 'تعديل مثال الرد' : 'Edit reply example';
  static String get aiKnowledgeExampleSaved =>
      _ar ? 'تم حفظ مثال الرد' : 'Reply example saved';
  static String get aiKnowledgeNoExamples =>
      _ar ? 'لا توجد أمثلة رد مخصصة' : 'No custom reply examples yet';
  static String get aiKnowledgeIntent => _ar ? 'نوع الموقف' : 'Intent';
  static String get aiKnowledgeQuestionAr =>
      _ar ? 'مثال سؤال بالعربية' : 'Example question in Arabic';
  static String get aiKnowledgeQuestionEn =>
      _ar ? 'مثال سؤال بالإنجليزية' : 'Example question in English';
  static String get aiKnowledgeExampleReplyAr =>
      _ar ? 'الرد المقترح بالعربية' : 'Suggested reply in Arabic';
  static String get aiKnowledgeExampleReplyEn =>
      _ar ? 'الرد المقترح بالإنجليزية' : 'Suggested reply in English';
  static String get aiKnowledgePinExample =>
      _ar ? 'تثبيت المثال في مكتبة الردود' : 'Pin this reply example';
  static String get aiKnowledgeRequiredFields => _ar
      ? 'أكمل الحقول المطلوبة قبل الحفظ.'
      : 'Complete all required fields before saving.';
  static String get aiKnowledgeSlug =>
      _ar ? 'معرّف المقال بالإنجليزية' : 'Article slug';
  static String get aiKnowledgeCategory => _ar ? 'التصنيف' : 'Category';
  static String get aiKnowledgeTitleAr =>
      _ar ? 'العنوان بالعربية' : 'Arabic title';
  static String get aiKnowledgeTitleEn =>
      _ar ? 'العنوان بالإنجليزية' : 'English title';
  static String get aiKnowledgeBodyAr =>
      _ar ? 'المحتوى بالعربية' : 'Arabic content';
  static String get aiKnowledgeBodyEn =>
      _ar ? 'المحتوى بالإنجليزية' : 'English content';
  static String get aiKnowledgeKeywords => _ar
      ? 'كلمات مفتاحية، افصل بينها بفاصلة'
      : 'Keywords, separated by commas';
  static String get aiKnowledgeArticleActive =>
      _ar ? 'مفعّل ويستخدمه المساعد' : 'Active and available to the assistant';
  static String get aiProviderGemini => 'Google Gemini';
  static String get aiProviderGroq => 'Groq';
  static String get aiProviderOpenRouter => 'OpenRouter';
  static String get aiProviderOpenAI => 'OpenAI';
  static String get aiProviderCustom =>
      _ar ? 'مزود متوافق مع OpenAI' : 'OpenAI-compatible provider';
  static String get aiToneFriendly => _ar ? 'ودودة' : 'Friendly';
  static String get aiToneProfessional => _ar ? 'احترافية' : 'Professional';
  static String get aiToneCasual => _ar ? 'مصرية بسيطة' : 'Casual';

  static String get searchBundlesHint =>
      _ar ? 'ابحث في الباقات...' : 'Search bundles...';
  static String get searchPricingHint =>
      _ar ? 'ابحث في التسعير...' : 'Search pricing...';
  static String get searchCartsHint =>
      _ar ? 'ابحث في السلال...' : 'Search carts...';
  static String get searchStockMovementsHint =>
      _ar ? 'ابحث في حركة المخزون...' : 'Search stock movements...';
  static String get searchPaymentsHint =>
      _ar ? 'ابحث في المدفوعات...' : 'Search payments...';
  static String get searchSavedCardsHint =>
      _ar ? 'ابحث في البطاقات المحفوظة...' : 'Search saved cards...';
  static String get searchAddressesHint =>
      _ar ? 'ابحث في العناوين...' : 'Search addresses...';
  static String get searchRolesHint =>
      _ar ? 'ابحث في الأدوار...' : 'Search roles...';
  static String get searchAuditLogHint =>
      _ar ? 'ابحث في سجل التدقيق...' : 'Search the audit log...';
  static String get searchBranchesHint =>
      _ar ? 'ابحث في الفروع...' : 'Search branches...';
  static String get searchDeliveryZonesHint =>
      _ar ? 'ابحث في مناطق التوصيل...' : 'Search delivery zones...';
  static String get searchContentHint =>
      _ar ? 'ابحث في المحتوى...' : 'Search content...';
  static String get searchAppSettingsHint =>
      _ar ? 'ابحث في الإعدادات...' : 'Search settings...';
  static String get splashManagement =>
      _ar ? 'إدارة شاشة البداية' : 'Splash screen';
  static String get splashManagementSearchHint =>
      _ar ? 'ابحث في إعدادات شاشة البداية...' : 'Search splash settings...';
  static String splashCopy(String arabic, String english) =>
      _ar ? arabic : english;
  static String get searchCouponsHint =>
      _ar ? 'ابحث في الكوبونات...' : 'Search coupons...';
  static String get searchBannersHint =>
      _ar ? 'ابحث في البانرات...' : 'Search banners...';
  static String get searchLoyaltyHint =>
      _ar ? 'ابحث في الولاء...' : 'Search loyalty...';
  static String get searchSubscriptionsHint =>
      _ar ? 'ابحث في الاشتراكات...' : 'Search subscriptions...';
  static String get searchSubscriptionPlansHint =>
      _ar ? 'ابحث باسم الباقة أو الكود...' : 'Search plans by name or code...';
  static String get searchReviewsHint =>
      _ar ? 'ابحث في التقييمات...' : 'Search reviews...';
  static String get searchNotificationsHint =>
      _ar ? 'ابحث في الإشعارات...' : 'Search notifications...';
  static String get searchFavoritesHint =>
      _ar ? 'ابحث في المفضلة...' : 'Search favorites...';
  static String get searchWebsitesHint =>
      _ar ? 'ابحث في مواقع العملاء...' : 'Search websites...';
  static String get searchAiKnowledgeHint =>
      _ar ? 'ابحث في معرفة المساعد...' : 'Search assistant knowledge...';
  static String get newBadge => _ar ? 'جديد' : 'New';
  static String get changeImage => _ar ? 'تغيير الصورة' : 'Change image';
  static String get addImageOrVideo =>
      _ar ? 'إضافة صورة' : 'Add image or video';
  static String get selectProductCategory =>
      _ar ? 'اختر تصنيف المنتج' : 'Choose a product category';
  static String get selectLocalCategory =>
      _ar ? 'اختر تصنيف محلي' : 'Choose a local category';
  static String get localCategory => _ar ? 'تصنيف محلي' : 'Local category';
  static String get languageCode => 'AR';
  static String get currency => _ar ? 'ر.س' : 'SAR';
  static String get currencyCode => _ar ? 'العملة' : 'Currency';
  static String get amount => _ar ? 'المبلغ' : 'Amount';
  static String get productData => _ar ? 'بيانات المنتج' : 'Product data';
  static String get categoryData => _ar ? 'بيانات التصنيف' : 'Category data';
  static String get optionsAndQuantity =>
      _ar ? 'الخيارات والكمية' : 'Options and quantity';
  static String get addCategoryShort => _ar ? 'أضف تصنيفًا' : 'Add category';

  // ---------- Raw inventory ----------
  static String get inventorySubtitle => _ar
      ? 'المواد الخام وحدود إعادة الطلب وقيمة المخزون في كل فرع'
      : 'Raw materials, reorder levels and stock value across branches';
  static String get stockMovementsSubtitle => _ar
      ? 'سجل الاستلام والصرف والهالك والجرد مع الرصيد بعد كل حركة'
      : 'Receipts, issues, waste and counts with the balance after every movement';
  static String get addRawMaterial =>
      _ar ? 'مادة خام جديدة' : 'New raw material';
  static String get editRawMaterial =>
      _ar ? 'تعديل المادة الخام' : 'Edit raw material';
  static String get rawMaterialSearchHint =>
      _ar ? 'ابحث بالاسم أو الكود...' : 'Search by name or SKU...';
  static String get inventoryReadOnly => _ar
      ? 'لديك صلاحية عرض المخزون فقط. تواصل مع المالك لتسجيل الحركات أو تعديل المواد.'
      : 'You can view inventory only. Ask the owner to record movements or edit materials.';
  static String get rawMaterialsEmpty =>
      _ar ? 'لا توجد مواد خام بعد' : 'No raw materials yet';
  static String get rawMaterialsEmptyHint => _ar
      ? 'أضف أول مادة خام مثل حبوب البن أو الحليب أو الأكواب لبدء متابعة المخزون.'
      : 'Add your first raw material, such as coffee beans, milk or cups, to start tracking stock.';
  static String get rawMaterialsNoMatches =>
      _ar ? 'لا توجد مواد مطابقة' : 'No materials match';
  static String get rawMaterialsNoMatchesHint => _ar
      ? 'جرّب كلمة بحث أخرى أو أزل عوامل التصفية.'
      : 'Try another search or clear the filters.';
  static String get inventoryMetricTotal => _ar ? 'إجمالي المواد' : 'Materials';
  static String get inventoryMetricValue =>
      _ar ? 'قيمة المخزون' : 'Stock value';
  static String get inventoryMetricLow => _ar ? 'تحت حد الطلب' : 'Low stock';
  static String get inventoryMetricOut =>
      _ar ? 'نافد من المخزون' : 'Out of stock';
  static String inventoryMetricTotalHint(int categories, int branches) => _ar
      ? '$categories تصنيف • $branches فرع'
      : '$categories categories • $branches branches';
  static String get inventoryMetricValueHint =>
      _ar ? 'بسعر تكلفة آخر شراء' : 'At latest purchase cost';
  static String get inventoryMetricLowHint =>
      _ar ? 'تحتاج إعادة طلب' : 'Need reordering';
  static String inventoryMetricMovementHint(String latest) =>
      _ar ? 'آخر حركة: $latest' : 'Last movement: $latest';
  static String get inventoryMetricNoMovement =>
      _ar ? 'لا توجد حركات بعد' : 'No movements yet';
  static String get inventoryStatusOut => _ar ? 'نافد' : 'Out';
  static String get inventoryFilterStatus =>
      _ar ? 'حالة المخزون' : 'Stock status';
  static String get inventoryFilterAllStatuses =>
      _ar ? 'كل الحالات' : 'All statuses';
  static String get inventoryFilterAllCategories =>
      _ar ? 'كل التصنيفات' : 'All categories';
  static String get inventoryFilterAllBranches =>
      _ar ? 'كل الفروع' : 'All branches';
  static String get inventoryTableMaterial => _ar ? 'المادة' : 'Material';
  static String get inventoryTableOnHand => _ar ? 'المتوفر' : 'On hand';
  static String get inventoryTableReorder => _ar ? 'حد الطلب' : 'Reorder at';
  static String get inventoryTableValue => _ar ? 'القيمة' : 'Value';
  static String get inventoryTableLastMovement =>
      _ar ? 'آخر حركة' : 'Last movement';
  static String inventoryRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count مادة'
      : 'Showing $from–$to of $count materials';
  static String get inventoryNoMovement =>
      _ar ? 'لم تُسجل حركة' : 'No movements yet';
  static String get inventoryNoCategory => _ar ? 'بدون تصنيف' : 'Uncategorised';
  static String get inventoryCategories =>
      _ar ? 'تصنيفات المخزون' : 'Inventory Categories';
  static String get inventoryAllCategories =>
      _ar ? 'كل التصنيفات' : 'All categories';
  static String get inventoryCategoryAdd =>
      _ar ? 'إضافة تصنيف' : 'Add category';
  static String get inventoryCategoryEdit =>
      _ar ? 'تعديل التصنيف' : 'Edit category';
  static String get inventoryCategoryDelete =>
      _ar ? 'حذف التصنيف' : 'Delete category';
  static String get inventoryCategoryName =>
      _ar ? 'اسم التصنيف' : 'Category name';
  static String get inventoryCategoryNameRequired =>
      _ar ? 'اكتب اسم التصنيف.' : 'Enter a category name.';
  static String get inventoryCategoryNameInvalid => _ar
      ? 'اسم التصنيف يجب أن يكون من 1 إلى 80 حرفًا.'
      : 'Category name must be between 1 and 80 characters.';
  static String get inventoryCategoryDuplicate =>
      _ar ? 'هذا التصنيف موجود بالفعل.' : 'This category already exists.';
  static String get inventoryCategorySaveFailed => _ar
      ? 'تعذر حفظ التصنيف. حاول مرة أخرى.'
      : 'Could not save the category. Try again.';
  static String get inventoryCategoryPermissionDenied => _ar
      ? 'ليس لديك صلاحية إدارة تصنيفات المخزون.'
      : 'You cannot manage inventory categories.';
  static String get inventoryCategoryDeleteConfirm => _ar
      ? 'سيتم حذف التصنيف. المواد المرتبطة به ستُنقل إلى التصنيف المحدد أدناه.'
      : 'This category will be deleted. Its materials will move to the category selected below.';
  static String get inventoryCategoryReassignTo =>
      _ar ? 'نقل المواد إلى' : 'Move materials to';
  static String get inventoryCategoryUncategorised =>
      _ar ? 'بدون تصنيف' : 'Uncategorised';
  static String get inventoryCategoryReassignRequired => _ar
      ? 'اختر تصنيفًا بديلًا أو «بدون تصنيف» لنقل المواد قبل الحذف.'
      : 'Choose another category or “Uncategorised” to move materials before deleting.';
  static String inventoryCategoryCount(String count) =>
      _ar ? 'عدد المواد: $count' : '$count materials';
  static String get materialDeleted =>
      _ar ? 'تم حذف المادة الخام' : 'Raw material deleted';
  static String get materialCreated =>
      _ar ? 'تمت إضافة المادة الخام' : 'Raw material added';
  static String get materialUpdated =>
      _ar ? 'تم تحديث المادة الخام' : 'Raw material updated';
  static String get materialDeleteTitle =>
      _ar ? 'حذف المادة الخام' : 'Delete raw material';
  static String materialDeleteMessage(String name) => _ar
      ? 'سيتم حذف «$name» نهائيًا. يمكنك التراجع خلال ١٠ ثوانٍ من ظهور التنبيه.'
      : '“$name” will be deleted permanently. You can undo within 10 seconds from the notification.';
  static String get materialSku => _ar ? 'كود المادة (SKU)' : 'Material SKU';
  static String get materialSkuHint =>
      _ar ? 'اختياري، مثال: BEANS-ARABICA' : 'Optional, e.g. BEANS-ARABICA';
  static String get materialCategoryHint => _ar
      ? 'مثال: حبوب البن، ألبان، تغليف'
      : 'e.g. Coffee beans, Dairy, Packaging';
  static String get materialUnitCost => _ar ? 'تكلفة الوحدة' : 'Unit cost';
  static String get materialUnitCostHint =>
      _ar ? 'تكلفة آخر شراء للوحدة' : 'Latest purchase cost per unit';
  static String get materialReorderLevel =>
      _ar ? 'حد إعادة الطلب' : 'Reorder level';
  static String get materialReorderHint => _ar
      ? 'ننبّهك عند وصول المخزون إلى هذا الحد'
      : 'You are alerted when stock reaches this level';
  static String get materialNotes => _ar ? 'ملاحظات' : 'Notes';
  static String get materialNotesHint => _ar
      ? 'ملاحظات داخلية عن التوريد أو التخزين'
      : 'Internal notes about supply or storage';
  static String get materialIdentity =>
      _ar ? 'بيانات المادة' : 'Material details';
  static String get materialUnitOfMeasure =>
      _ar ? 'وحدة القياس' : 'Unit of measure';
  static String get materialUnitLocked => _ar
      ? 'لا يمكن تغيير الوحدة بعد تسجيل حركات على هذه المادة.'
      : 'The unit cannot change after movements are recorded for this material.';
  static String get materialNeedsName =>
      _ar ? 'اكتب اسم المادة بالعربية' : 'Enter the Arabic material name';
  static String get materialNeedsCategory =>
      _ar ? 'اختر تصنيفًا للمادة الخام' : 'Choose a raw-material category';
  static String get materialSaveDuplicateSku =>
      _ar ? 'كود المادة مستخدم بالفعل' : 'This SKU is already used';
  static String get materialSaveInvalidSku => _ar
      ? 'الكود يجب أن يبدأ بحرف أو رقم، ويحتوي على حروف إنجليزية وأرقام ورموز . _ - فقط (حتى 40 حرفًا).'
      : 'The SKU must start with a letter or digit and may contain A–Z, 0–9, dot, underscore or hyphen (up to 40 characters).';
  static String get materialSaveInvalidCategory => _ar
      ? 'التصنيف أطول من المسموح (80 حرفًا)'
      : 'The category is longer than 80 characters';
  static String get materialSaveInvalidUnit =>
      _ar ? 'اختر وحدة قياس صحيحة' : 'Choose a valid unit of measure';
  static String get materialSaveInvalidCost =>
      _ar ? 'تكلفة الوحدة غير صحيحة' : 'The unit cost is invalid';
  static String get materialSaveInvalidReorder =>
      _ar ? 'حد إعادة الطلب غير صحيح' : 'The reorder level is invalid';
  static String get materialSaveInvalidNotes =>
      _ar ? 'الملاحظات أطول من المسموح' : 'The notes are too long';
  static String get materialSaveUnitLocked => _ar
      ? 'لا يمكن تغيير الوحدة بعد تسجيل حركات'
      : 'The unit is locked after movements are recorded';
  static String get materialSaveNotFound =>
      _ar ? 'المادة غير موجودة' : 'The material no longer exists';
  static String get materialSavePermissionDenied => _ar
      ? 'ليس لديك صلاحية تعديل المواد الخام'
      : 'You cannot edit raw materials';
  static String get materialSaveFailed => _ar
      ? 'تعذر حفظ المادة الخام، حاول مرة أخرى'
      : 'Could not save the raw material. Try again.';
  static String get materialDeleteBlockedMovements => _ar
      ? 'لا يمكن حذف مادة لها حركات مسجلة'
      : 'A material with recorded movements cannot be deleted';
  static String get materialDeleteBlockedStock => _ar
      ? 'لا يمكن حذف مادة ما زال لها مخزون'
      : 'A material with stock on hand cannot be deleted';
  static String get materialDeleteInUse =>
      _ar ? 'المادة مستخدمة في وصفة أو باقة' : 'The material is in use';
  static String get materialMutationFailed => _ar
      ? 'تعذر تنفيذ الإجراء، حاول مرة أخرى'
      : 'The action could not be completed. Try again.';
  static String get stockMovementAction =>
      _ar ? 'تسجيل حركة' : 'Record movement';
  static String get stockMovementTitle =>
      _ar ? 'تسجيل حركة مخزون' : 'Record stock movement';
  static String get stockMovementSubtitle =>
      _ar ? 'استلام أو صرف أو هالك أو جرد' : 'Receipt, issue, waste or count';
  static String get movementReceipt => _ar ? 'استلام' : 'Receipt';
  static String get movementIssue => _ar ? 'صرف' : 'Issue';
  static String get movementWaste => _ar ? 'هالك' : 'Waste';
  static String get movementCount => _ar ? 'جرد' : 'Count';
  static String get movementTypeLabel => _ar ? 'نوع الحركة' : 'Movement type';
  static String get movementBranch => _ar ? 'الفرع' : 'Branch';
  static String get movementMaterial => _ar ? 'المادة الخام' : 'Raw material';
  static String get movementMaterialSearch => _ar
      ? 'ابحث عن مادة بالاسم أو الكود...'
      : 'Search materials by name or SKU...';
  static String get movementNoMaterials =>
      _ar ? 'لا توجد مواد خام مطابقة' : 'No matching raw materials';
  static String get movementQuantity => _ar ? 'الكمية' : 'Quantity';
  static String get movementCountedQuantity =>
      _ar ? 'الكمية بعد الجرد' : 'Counted quantity';
  static String get movementQuantityHint =>
      _ar ? 'أدخل الكمية' : 'Enter the quantity';
  static String get movementUnitCost =>
      _ar ? 'تكلفة الوحدة (اختياري)' : 'Unit cost (optional)';
  static String get movementReferenceHint =>
      _ar ? 'رقم الفاتورة أو طلب الشراء' : 'Invoice or purchase order number';
  static String get movementNoteHint =>
      _ar ? 'سبب الحركة أو أي تفاصيل إضافية' : 'Reason or extra details';
  static String get movementCurrentStock =>
      _ar ? 'المخزون الحالي' : 'Current stock';
  static String get movementSelectBranch =>
      _ar ? 'اختر الفرع أولًا' : 'Choose a branch first';
  static String get movementNeedsBranch =>
      _ar ? 'اختر الفرع' : 'Choose a branch';
  static String get movementNeedsMaterial =>
      _ar ? 'اختر المادة الخام' : 'Choose a raw material';

  /// أي حقل كمية يطلب رقمًا أكبر من صفر: حركة مخزون أو إضافة منتج لطلب.
  static String get needsPositiveQuantity =>
      _ar ? 'أدخل كمية أكبر من صفر' : 'Enter a quantity greater than zero';
  static String get movementInvalidCost =>
      _ar ? 'تكلفة الوحدة غير صحيحة' : 'The unit cost is invalid';

  /// `invalid_type` في ١٧٣: نوعٌ خارج receipt/issue/waste/count، لا وحدة قياس.
  static String get movementInvalidType =>
      _ar ? 'نوع الحركة غير صحيح' : 'The movement type is not valid';
  static String get movementInsufficientStock => _ar
      ? 'الكمية أكبر من المخزون المتاح'
      : 'The quantity is larger than the stock on hand';
  static String get movementNoChange => _ar
      ? 'الكمية المطابقة للرصيد الحالي لا تسجل حركة'
      : 'A count equal to the current balance records no change';
  static String get movementInvalidBranch => _ar
      ? 'الفرع غير متاح لحسابك'
      : 'This branch is not available to your account';
  static String get movementMaterialNotFound =>
      _ar ? 'المادة غير موجودة أو تم حذفها' : 'The material no longer exists';
  static String get movementPermissionDenied => _ar
      ? 'ليس لديك صلاحية تسجيل حركات المخزون'
      : 'You cannot record stock movements';
  static String get movementFailed => _ar
      ? 'تعذر تسجيل الحركة، حاول مرة أخرى'
      : 'Could not record the movement. Try again.';
  static String get movementRecorded =>
      _ar ? 'تم تسجيل حركة المخزون' : 'Stock movement recorded';
  static String get movementNoBranches =>
      _ar ? 'لا توجد فروع متاحة لحسابك' : 'No branches are available';
  static String get movementSave => _ar ? 'تسجيل الحركة' : 'Record movement';
  static String get movementSaving => _ar ? 'جارٍ التسجيل...' : 'Recording...';
  static String get stockMovementsMetricTotal =>
      _ar ? 'إجمالي الحركات' : 'Movements';
  static String get stockMovementsMetricReceipts =>
      _ar ? 'حركات الاستلام' : 'Receipts';
  static String get stockMovementsMetricIssues =>
      _ar ? 'حركات الصرف' : 'Issues';
  static String get stockMovementsMetricWaste => _ar ? 'الهالك' : 'Waste';
  static String stockMovementsMetricTotalHint(int counts, int actors) =>
      _ar ? '$counts جرد • $actors منفذ' : '$counts counts • $actors people';
  static String stockMovementsMetricReceiptsHint(String value) =>
      _ar ? 'بقيمة $value' : 'Worth $value';
  static String stockMovementsMetricIssuesHint(String value) =>
      _ar ? 'بقيمة $value' : 'Worth $value';
  static String stockMovementsMetricWasteHint(String value) =>
      _ar ? 'خسارة $value' : '$value lost';
  static String get stockMovementsMetricNoActivity =>
      _ar ? 'لا توجد حركات في الفترة' : 'No movements in this period';
  static String get stockPeriodLabel => _ar ? 'الفترة' : 'Period';
  static String get stockPeriodAll => _ar ? 'كل الفترات' : 'All time';
  static String get stockPeriodWeek => _ar ? 'آخر 7 أيام' : 'Last 7 days';
  static String get stockPeriodMonth => _ar ? 'آخر 30 يومًا' : 'Last 30 days';
  static String get stockMovementTypeFilter =>
      _ar ? 'نوع الحركة' : 'Movement type';
  static String get stockMovementAllTypes => _ar ? 'كل الأنواع' : 'All types';
  static String get stockMovementsTableMovement => _ar ? 'الحركة' : 'Movement';
  static String get stockMovementsTableBranch => _ar ? 'الفرع' : 'Branch';
  static String get stockMovementsTableQuantity => _ar ? 'التغيير' : 'Change';
  static String get stockMovementsTableBalance =>
      _ar ? 'الرصيد بعد' : 'Balance after';
  static String get stockMovementsTableValue => _ar ? 'القيمة' : 'Value';
  static String get stockMovementsTableActor => _ar ? 'المنفذ' : 'Recorded by';
  static String stockMovementsRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count حركة'
      : 'Showing $from–$to of $count movements';
  static String get stockMovementsEmpty =>
      _ar ? 'لا توجد حركات مخزون' : 'No stock movements yet';
  static String get stockMovementsEmptyHint => _ar
      ? 'ابدأ بتسجيل استلام أو صرف لأول مادة خام.'
      : 'Start by recording a receipt or issue for a raw material.';
  static String get stockMovementsNoMatches =>
      _ar ? 'لا توجد حركات مطابقة' : 'No movements match';
  static String get stockMovementsNoMatchesHint => _ar
      ? 'جرّب تغيير النوع أو الفترة أو مسح عوامل التصفية.'
      : 'Try another type or period, or clear the filters.';
  static String get stockMovementDetailsTitle =>
      _ar ? 'تفاصيل الحركة' : 'Movement details';
  static String get stockMovementSystemActor => _ar ? 'النظام' : 'System';
  static String get stockMovementNoReference =>
      _ar ? 'بدون مرجع' : 'No reference';
  static String get stockMovementQuantityChange =>
      _ar ? 'مقدار التغيير' : 'Quantity change';
  static String get stockMovementBalanceAfter =>
      _ar ? 'الرصيد بعد الحركة' : 'Balance after';
  static String get stockMovementValue =>
      _ar ? 'قيمة الحركة' : 'Movement value';
  static String get stockMovementDateTime =>
      _ar ? 'التاريخ والوقت' : 'Date and time';
  static String get stockMovementUnitCost => _ar ? 'تكلفة الوحدة' : 'Unit cost';
  static String get stockMovementsSearchHint =>
      _ar ? 'ابحث بالمادة أو المرجع...' : 'Search by material or reference...';
  static String get stockMovementsReadOnly => _ar
      ? 'لديك صلاحية عرض حركات المخزون فقط. تواصل مع المالك لتسجيل الحركات.'
      : 'You can view stock movements only. Ask the owner to record movements.';
  static String get stockMovementNote => _ar ? 'ملاحظة' : 'Note';
  static String get stockMovementNoNote => _ar ? 'لا توجد ملاحظة' : 'No note';
  static String get inventoryUnitKg => _ar ? 'كجم' : 'kg';
  static String get inventoryUnitGram => _ar ? 'جم' : 'g';
  static String get inventoryUnitLiter => _ar ? 'لتر' : 'L';
  static String get inventoryUnitMilliliter => _ar ? 'مل' : 'mL';
  static String get inventoryUnitPiece => _ar ? 'قطعة' : 'pc';
  static String get inventoryUnitPack => _ar ? 'عبوة' : 'pack';
  static String get inventoryUnitBox => _ar ? 'كرتونة' : 'box';
  static String get inventoryUnitBag => _ar ? 'كيس' : 'bag';
  static String get inventoryUnitBottle => _ar ? 'زجاجة' : 'bottle';
  static String get inventoryUnitCan => _ar ? 'علبة' : 'can';
  static String get auditActionMaterialCreate =>
      _ar ? 'إضافة مادة خام' : 'Raw material added';
  static String get auditActionMaterialUpdate =>
      _ar ? 'تعديل مادة خام' : 'Raw material updated';
  static String get auditActionMaterialDelete =>
      _ar ? 'حذف مادة خام' : 'Raw material deleted';
  static String get auditEntityMaterial => _ar ? 'مادة خام' : 'Raw material';
  static String get auditFieldSku => _ar ? 'كود المادة' : 'SKU';
  static String get auditFieldUnit => _ar ? 'وحدة القياس' : 'Unit';
  static String get auditFieldUnitCost => _ar ? 'تكلفة الوحدة' : 'Unit cost';
  static String get auditFieldReorderLevel =>
      _ar ? 'حد إعادة الطلب' : 'Reorder level';
  static String get auditFieldMaterial => _ar ? 'المادة' : 'Material';
  static String get auditFieldQuantity => _ar ? 'الكمية' : 'Quantity';
  static String get auditFieldBalance => _ar ? 'الرصيد' : 'Balance';
  static String get auditFieldReference => _ar ? 'المرجع' : 'Reference';
  static String get auditValueStockReceipt => _ar ? 'استلام' : 'Receipt';
  static String get auditValueStockIssue => _ar ? 'صرف' : 'Issue';
  static String get auditValueStockCount => _ar ? 'جرد' : 'Count';
  static String get auditActionKitchenTicketUpdate =>
      _ar ? 'تحديث تذكرة مطبخ' : 'Kitchen ticket updated';
  static String get auditActionKitchenItemUpdate =>
      _ar ? 'تحديث صنف في المطبخ' : 'Kitchen item updated';
  static String get auditDomainKitchen => _ar ? 'المطبخ' : 'Kitchen';
  static String get auditEntityKitchenTicket =>
      _ar ? 'تذكرة مطبخ' : 'Kitchen ticket';
  static String get auditFieldItem => _ar ? 'الصنف' : 'Item';

  // ---------- Kitchen ----------
  static String get kitchen => _ar ? 'المطبخ' : 'Kitchen';
  static String get kitchenSubtitle => _ar
      ? 'شاشة مباشرة تصل إليها الطلبات لحظة طلبها، من التحضير حتى التسليم.'
      : 'A live screen that receives every order the moment it is placed, from preparation to handoff.';
  static String get searchKitchenHint => _ar
      ? 'ابحث برقم الطلب أو العميل أو الصنف...'
      : 'Search by order, customer or item...';
  static String get kitchenLive => _ar ? 'مباشر' : 'Live';
  static String get kitchenConnecting => _ar ? 'جارٍ الاتصال' : 'Connecting';
  static String get kitchenReconnecting =>
      _ar ? 'إعادة الاتصال' : 'Reconnecting';
  static String get kitchenRealtimeUnavailable =>
      _ar ? 'التحديث المباشر غير متاح' : 'Live updates unavailable';
  static String get kitchenReadOnly => _ar
      ? 'لديك صلاحية مشاهدة المطبخ فقط. تواصل مع المالك لبدء التحضير أو تسليم الطلبات.'
      : 'You can view the kitchen only. Ask the owner to start or complete tickets.';
  static String get kitchenUpdatedNow => _ar ? 'محدّث الآن' : 'Updated now';
  static String kitchenUpdatedAt(String time) =>
      _ar ? 'آخر تحديث $time' : 'Updated $time';
  static String kitchenCompletedTodayValue(int count) =>
      _ar ? '$count مكتمل اليوم' : '$count completed today';
  static String get kitchenColumnQueued => _ar ? 'طلبات جديدة' : 'New orders';
  static String get kitchenColumnPreparing => _ar ? 'قيد التحضير' : 'Preparing';
  static String get kitchenColumnReady =>
      _ar ? 'جاهزة للتسليم' : 'Ready to serve';
  static String get kitchenColumnCompleted => _ar ? 'تم التسليم' : 'Handed off';
  static String get kitchenEmptyColumn =>
      _ar ? 'لا توجد طلبات هنا' : 'No tickets here';
  static String get kitchenEmptyTitle =>
      _ar ? 'المطبخ هادئ الآن' : 'The kitchen is all caught up';
  static String get kitchenEmptyHint => _ar
      ? 'ستظهر الطلبات الجديدة هنا لحظة وصولها.'
      : 'New orders appear here the moment they arrive.';
  static String get kitchenNoMatches =>
      _ar ? 'لا توجد طلبات مطابقة' : 'No matching tickets';
  static String get kitchenNoMatchesHint => _ar
      ? 'جرّب رقم طلب آخر أو غيّر الفرع.'
      : 'Try another order number or switch the branch.';
  static String get kitchenAllBranches => _ar ? 'كل الفروع' : 'All branches';
  static String get kitchenFilterBranch =>
      _ar ? 'تصفية حسب الفرع' : 'Filter by branch';
  static String get kitchenMetricQueued => _ar ? 'في الانتظار' : 'Waiting';
  static String get kitchenMetricPreparing => _ar ? 'قيد التحضير' : 'Preparing';
  static String get kitchenMetricReady =>
      _ar ? 'جاهز للتسليم' : 'Ready to serve';
  static String get kitchenMetricLate => _ar ? 'متأخرة' : 'Late';
  static String get kitchenMetricQueuedHint =>
      _ar ? 'بانتظار بدء التحضير' : 'Waiting to start';
  static String get kitchenMetricPreparingHint =>
      _ar ? 'على شاشة المطبخ الآن' : 'On the kitchen screen now';
  static String get kitchenMetricReadyHint =>
      _ar ? 'بانتظار التسليم' : 'Waiting for handoff';
  static String get kitchenMetricLateHint =>
      _ar ? 'أكثر من 15 دقيقة' : 'Older than 15 minutes';
  static String kitchenOldestWait(int minutes) =>
      _ar ? 'أقدم طلب منذ $minutes د' : 'Oldest waiting ${minutes}m';
  static String kitchenAveragePrep(int minutes) =>
      _ar ? 'متوسط التحضير $minutes د' : 'Average prep ${minutes}m';
  static String get kitchenSourceOnline => _ar ? 'أونلاين' : 'Online';
  static String get kitchenSourcePos => _ar ? 'نقطة البيع' : 'POS';
  static String kitchenTable(String number) =>
      _ar ? 'طاولة $number' : 'Table $number';
  static String get kitchenWalkIn => _ar ? 'عميل مباشر' : 'Walk-in';
  static String get kitchenStatusQueued => _ar ? 'جديدة' : 'New';
  static String get kitchenStatusCompleted => _ar ? 'تم التسليم' : 'Handed off';
  static String get kitchenItemPending => _ar ? 'بانتظار البدء' : 'Not started';
  static String get kitchenItemReady => _ar ? 'جاهز' : 'Ready';
  static String kitchenItemsProgress(int ready, int total) =>
      _ar ? '$ready من $total جاهز' : '$ready of $total ready';
  static String get kitchenItemMarkReady =>
      _ar ? 'تحديد الصنف كجاهز' : 'Mark item as ready';
  static String get kitchenItemMarkPending =>
      _ar ? 'إلغاء جاهزية الصنف' : 'Mark item as not ready';
  static String get kitchenNoItems => _ar ? 'لا توجد أصناف' : 'No items';
  static String get kitchenCustomerNote =>
      _ar ? 'ملاحظة العميل' : 'Customer note';
  static String get kitchenStart => _ar ? 'بدء التحضير' : 'Start preparing';
  static String get kitchenMarkReady => _ar ? 'جاهز للتسليم' : 'Mark ready';
  static String get kitchenComplete => _ar ? 'تم التسليم' : 'Complete';
  static String get kitchenRecall => _ar ? 'استرجاع' : 'Recall';
  static String get kitchenRecallHint =>
      _ar ? 'إعادة الطلب إلى قيد التحضير' : 'Return the ticket to preparation';
  static String get kitchenNow => _ar ? 'الآن' : 'now';
  static String kitchenElapsedMinutes(int minutes) =>
      _ar ? '$minutes د' : '${minutes}m';
  static String kitchenElapsedHours(int hours, int minutes) => minutes <= 0
      ? (_ar ? '$hours س' : '${hours}h')
      : (_ar ? '$hours س $minutes د' : '${hours}h ${minutes}m');
  static String get kitchenLate => _ar ? 'متأخر' : 'Late';
  static String kitchenHandedOffAt(String time) =>
      _ar ? 'سُلّم $time' : 'Handed off $time';
  static String get kitchenTicketStarted =>
      _ar ? 'بدأ تحضير الطلب' : 'Preparation started';
  static String get kitchenTicketReadyMessage =>
      _ar ? 'الطلب جاهز للتسليم' : 'Order is ready';
  static String get kitchenTicketCompletedMessage =>
      _ar ? 'تم تسليم الطلب' : 'Order handed off';
  static String get kitchenTicketRecalledMessage =>
      _ar ? 'تم استرجاع الطلب إلى التحضير' : 'Ticket returned to preparation';
  static String get kitchenActionFailed => _ar
      ? 'تعذر تحديث الطلب. حاول مرة أخرى.'
      : 'The ticket could not be updated. Try again.';
  static String get kitchenPermissionDenied => _ar
      ? 'ليست لديك صلاحية إدارة المطبخ.'
      : 'You do not have permission to manage the kitchen.';
  static String get kitchenTicketNotFoundMessage =>
      _ar ? 'لم يعد هذا الطلب موجودًا.' : 'This ticket no longer exists.';
  static String get kitchenInvalidTransitionMessage => _ar
      ? 'تغيّرت حالة الطلب. حدّث اللوحة وحاول مرة أخرى.'
      : 'The ticket changed. Refresh the board and try again.';
  static String get kitchenLoadFailed => _ar
      ? 'تعذر تحميل شاشة المطبخ. حاول مرة أخرى.'
      : 'The kitchen board could not be loaded. Try again.';
  static String get kitchenBoardDenied => _ar
      ? 'ليست لديك صلاحية عرض شاشة المطبخ.'
      : 'You do not have permission to view the kitchen board.';

  // ---------- Dining floor: tables, rooms and reservations ----------
  static String get tables => _ar ? 'الصالة والطاولات' : 'Tables & rooms';
  static String get tablesSubtitle => _ar
      ? 'رتّب الطاولات والغرف الخاصة، وسجّل حجوزات الضيوف، وتابع الإشغال لحظة بلحظة.'
      : 'Arrange tables and private rooms, book guests and follow occupancy live.';
  static String get eventRequests => _ar ? 'طلبات المناسبات' : 'Event requests';
  static String get reservations => _ar ? 'الحجوزات' : 'Reservations';
  static String get reservationsSubtitle => _ar
      ? 'تابع حجوزات الطاولات والغرف وطلبات المناسبات من مكان واحد.'
      : 'Review table, room and event bookings in one place.';
  static String get reservationsSpaces =>
      _ar ? 'الطاولات والغرف' : 'Tables & rooms';
  static String get reservationsEvents => _ar ? 'المناسبات' : 'Events';
  static String get reservationsNewRequests =>
      _ar ? 'طلبات حجوزات جديدة' : 'New table requests';
  static String get reservationsApproved =>
      _ar ? 'حجوزات الطاولات والغرف' : 'Approved bookings';
  static String get reservationsHistory => _ar ? 'الأرشيف' : 'History';
  static String get reservationsNoNewRequests => _ar
      ? 'لا توجد طلبات حجوزات جديدة بانتظار المراجعة.'
      : 'No new table or room requests need review.';
  static String get reservationsNoApproved => _ar
      ? 'لا توجد حجوزات طاولات أو غرف موافق عليها.'
      : 'No approved table or room bookings.';
  static String get reservationsNoHistory => _ar
      ? 'لا توجد حجوزات سابقة في الأرشيف.'
      : 'No previous bookings in the archive.';
  static String get eventRequestsSubtitle => _ar
      ? 'راجع طلبات الحجز للمناسبات، وأرسل عرض السعر والموعد المقترح للعميل.'
      : 'Review event booking requests and send the price and time to the customer.';
  static String get eventRequestsEmpty => _ar
      ? 'لا توجد طلبات مناسبات بانتظار المراجعة.'
      : 'No event requests are waiting for review.';
  static String get eventRequestsLoadFailed => _ar
      ? 'تعذر تحميل طلبات المناسبات. تحقق من الاتصال وصلاحية الحساب ثم أعد المحاولة.'
      : 'Event requests could not be loaded. Check the connection and account access, then try again.';
  static String get customerReservationsLoadFailed => _ar
      ? 'تعذر تحميل حجوزات العملاء. تحقق من اتصال قاعدة البيانات وصلاحية الحساب ثم أعد المحاولة.'
      : 'Customer bookings could not be loaded. Check the database connection and account access, then try again.';
  static String get eventRequestsReview =>
      _ar ? 'طلبات المراجعة' : 'Review requests';
  static String get eventRequestsUpcoming =>
      _ar ? 'مناسبات مؤكدة وقريبة' : 'Confirmed & upcoming';
  static String get eventRequestsUpcomingEmpty => _ar
      ? 'لا توجد مناسبات مؤكدة قادمة حاليًا.'
      : 'No confirmed upcoming events.';
  static String get eventRequestsArchive => _ar ? 'الأرشيف' : 'Archive';
  static String get eventRequestsArchiveEmpty => _ar
      ? 'لا توجد مناسبات سابقة أو طلبات مغلقة.'
      : 'No past events or closed requests.';
  static String get eventGuests => _ar ? 'ضيف' : 'guests';
  static String get eventSpace => _ar ? 'المكان' : 'Space';
  static String get eventBudget => _ar ? 'الميزانية' : 'Budget';
  static String get eventServices => _ar ? 'الخدمات' : 'Services';
  static String get eventCustomerNote =>
      _ar ? 'ملاحظة العميل' : 'Customer note';
  static String get eventNotAvailable => _ar ? 'غير متاح' : 'Unavailable';
  static String get eventBirthday => _ar ? 'عيد ميلاد' : 'Birthday';
  static String get eventGraduation => _ar ? 'حفل تخرج' : 'Graduation';
  static String get eventFamilyGathering =>
      _ar ? 'تجمع عائلي' : 'Family gathering';
  static String get eventSpecialOccasion =>
      _ar ? 'مناسبة خاصة' : 'Special occasion';
  static String get eventPrivateRoom => _ar ? 'غرفة خاصة' : 'Private room';
  static String get eventTable => _ar ? 'طاولة' : 'Table';
  static String get eventRoomOrTable => _ar ? 'غرفة أو طاولة' : 'Room or table';
  static String get eventDateTitle => _ar ? 'موعد المناسبة' : 'Event date';
  static String get eventOfferedDate => _ar ? 'الموعد المعروض' : 'Offered date';
  static String get eventRequestedDate =>
      _ar ? 'الموعد المطلوب' : 'Requested date';
  static String get eventDetailsTitle =>
      _ar ? 'تفاصيل المناسبة' : 'Event details';
  static String get eventGuestCount => _ar ? 'عدد الضيوف' : 'Guest count';
  static String get eventRequestedSpaceType =>
      _ar ? 'نوع المكان المطلوب' : 'Requested space type';
  static String get eventCustomerDetails =>
      _ar ? 'بيانات العميل' : 'Customer details';
  static String get eventCustomerName => _ar ? 'اسم العميل' : 'Customer name';
  static String get eventPhone => _ar ? 'رقم الهاتف' : 'Phone number';
  static String get eventBranch => _ar ? 'الفرع' : 'Branch';
  static String get eventOfferDetails => _ar ? 'العرض' : 'Offer';
  static String get eventOfferAmount => _ar ? 'قيمة العرض' : 'Offer amount';
  static String get eventOfferExpiry => _ar ? 'صلاحية العرض' : 'Offer expiry';
  static String get eventNoOfferSent =>
      _ar ? 'لم يُرسل عرض بعد' : 'No offer sent yet';
  static String get eventNoSpacePhoto =>
      _ar ? 'لا توجد صورة لهذا المكان' : 'No photo for this space';
  static String eventOfferedSpaces(int count) => _ar
      ? 'الأماكن المعروضة على العميل ($count)'
      : 'Spaces offered to customer ($count)';
  static String get eventRequestedServices =>
      _ar ? 'الخدمات المطلوبة' : 'Requested services';
  static String get eventOfferNote => _ar ? 'ملاحظة العرض' : 'Offer note';
  static String get eventSubmittedAt =>
      _ar ? 'تاريخ تقديم الطلب' : 'Request submitted';
  static String get eventQuote => _ar ? 'العرض' : 'Offer';
  static String get eventWaitingCustomer =>
      _ar ? 'بانتظار رد العميل' : 'Awaiting customer response';
  static String get eventPrepareForUpcoming =>
      _ar ? 'جهّز للمناسبة القادمة' : 'Prepare for this upcoming event';
  static String get eventStartsSoon => _ar ? 'قرب الموعد' : 'Starting soon';
  static String eventTimeRemaining(int hours, int minutes) => _ar
      ? hours > 0
            ? 'متبقي $hours س و$minutes د'
            : 'متبقي $minutes دقيقة'
      : hours > 0
      ? '$hours h $minutes min left'
      : '$minutes min left';
  static String get eventRequestsReadOnly => _ar
      ? 'يمكنك عرض الطلبات، لكن الرد عليها يتطلب صلاحية إدارة الطاولات.'
      : 'You can view requests, but replying needs the manage-tables permission.';
  static String get eventRejectTitle =>
      _ar ? 'رفض طلب المناسبة' : 'Decline event request';
  static String get eventRejectBody => _ar
      ? 'اكتب سبب الرفض ليظهر للعميل مع إشعار الرفض.'
      : 'Enter a reason to share with the customer in the rejection notice.';
  static String get eventRejectionReason =>
      _ar ? 'سبب الرفض' : 'Rejection reason';
  static String get eventRejectionReasonHint => _ar
      ? 'مثال: المكان غير متاح في الموعد المطلوب'
      : 'For example: The space is unavailable at the requested time';
  static String get eventRequestRejected => _ar
      ? 'تم رفض الطلب وإبلاغ العميل بالسبب.'
      : 'Request declined; the customer was notified.';
  static String get eventRequestRejectFailed => _ar
      ? 'تعذر رفض الطلب. حاول مرة أخرى.'
      : 'Could not decline the request. Try again.';
  static String get eventDeleteBody => _ar
      ? 'سيُحذف الطلب ويصل للعميل إشعار. إذا كان مرتبطًا بحجز مؤكد فسيبقى الحجز محفوظًا.'
      : 'The request will be removed and the customer notified. Any linked confirmed reservation will remain.';
  static String get tablesReadOnly => _ar
      ? 'يمكنك عرض الصالة والحجوزات، لكن التعديل يتطلب صلاحية إدارة الطاولات.'
      : 'You can view the floor and bookings, but changes need the manage-tables permission.';
  static String get tablesMetricTotal =>
      _ar ? 'إجمالي الطاولات' : 'Total tables';
  static String get tablesMetricTotalHint =>
      _ar ? 'طاولات وغرف نشطة' : 'Active tables and rooms';
  static String get tablesMetricAvailable => _ar ? 'متاحة' : 'Available';
  static String get tablesMetricAvailableHint =>
      _ar ? 'جاهزة لاستقبال الضيوف' : 'Ready for guests';
  static String get tablesMetricOccupied => _ar ? 'مشغولة' : 'Occupied';
  static String get tablesMetricOccupiedHint =>
      _ar ? 'عليها طلبات مفتوحة' : 'With open orders';
  static String get tablesMetricReserved => _ar ? 'محجوزة' : 'Reserved';
  static String get tablesMetricReservedHint =>
      _ar ? 'محجوزة أو جالسون الآن' : 'Booked or seated now';
  static String get tablesMetricTodayReservations =>
      _ar ? 'حجوزات اليوم' : "Today's bookings";
  static String get tablesMetricTodayReservationsHint =>
      _ar ? 'مؤكدة وجالسة' : 'Confirmed and seated';
  static String get tablesSearchHint => _ar
      ? 'ابحث باسم الطاولة أو الضيف أو رقم الطلب'
      : 'Search by table, guest or order number';
  static String get tablesFilterArea => _ar ? 'المنطقة' : 'Area';
  static String get tablesAreaAll => _ar ? 'كل المناطق' : 'All areas';
  static String get tablesAreaHall => _ar ? 'الصالة' : 'Hall';
  static String get tablesAreaTerrace => _ar ? 'التراس' : 'Terrace';
  static String get tablesAreaPrivateRoom => _ar ? 'غرف خاصة' : 'Private rooms';
  static String get tablesAreaOther => _ar ? 'أخرى' : 'Other';
  static String get tablesFilterBranch =>
      _ar ? 'تصفية حسب الفرع' : 'Filter by branch';
  static String get tablesViewTables => _ar ? 'الطاولات' : 'Tables';
  static String get tablesViewReservations => _ar ? 'الحجوزات' : 'Bookings';
  static String tablesCount(int count) =>
      _ar ? '$count طاولة' : (count == 1 ? '1 table' : '$count tables');
  static String tablesReservationsCount(int count) =>
      _ar ? '$count حجز' : (count == 1 ? '1 booking' : '$count bookings');
  static String get addTable => _ar ? 'إضافة طاولة' : 'Add table';
  static String get editTable => _ar ? 'تعديل الطاولة' : 'Edit table';
  static String get addReservation => _ar ? 'حجز جديد' : 'New booking';
  static String get editReservation => _ar ? 'تعديل الحجز' : 'Edit booking';
  static String get tablesEmptyTitle =>
      _ar ? 'لا توجد طاولات بعد' : 'No tables yet';
  static String get tablesEmptyHint => _ar
      ? 'أضف أول طاولة أو غرفة خاصة لتبدأ إدارة الصالة.'
      : 'Add the first table or private room to start running the floor.';
  static String get tablesNoMatches =>
      _ar ? 'لا توجد طاولة مطابقة' : 'No matching table';
  static String get tablesNoMatchesHint => _ar
      ? 'جرّب اسمًا آخر أو امسح عوامل التصفية.'
      : 'Try another name or clear the filters.';
  static String get tablesReservationsEmpty =>
      _ar ? 'لا توجد حجوزات' : 'No bookings';
  static String get tablesReservationsEmptyHint => _ar
      ? 'سجّل حجز ضيف جديد وسيظهر هنا مع حالته.'
      : 'Create a guest booking and it will appear here with its status.';
  static String get tablesReservationsNoMatches =>
      _ar ? 'لا توجد حجوزات مطابقة' : 'No matching bookings';
  static String get tablesReservationsNoMatchesHint => _ar
      ? 'جرّب اسمًا أو رقمًا آخر، أو غيّر المنطقة.'
      : 'Try another name or number, or change the area.';
  static String get tablesPanelTitle => _ar ? 'الحجوزات' : 'Bookings';
  static String get tablesPanelSubtitle =>
      _ar ? 'اليوم والقادمة' : 'Today and upcoming';
  static String get tablesNoOpenReservations =>
      _ar ? 'لا توجد حجوزات قادمة' : 'No upcoming bookings';
  static String get tablesNoOpenReservationsHint => _ar
      ? 'ستظهر هنا حجوزات اليوم والأيام القادمة.'
      : "Today's and upcoming bookings will appear here.";
  static String get tablesReservationHistory =>
      _ar ? 'سجل اليوم' : "Today's history";
  static String get tablesReservationNoHistory =>
      _ar ? 'لا يوجد سجل منتهٍ اليوم' : 'No finished bookings today';
  static String tableCapacity(int count) =>
      _ar ? 'تتسع لـ $count' : 'Seats $count';
  static String tableGuests(int count) =>
      _ar ? '$count ضيوف' : (count == 1 ? '1 guest' : '$count guests');
  static String tableStatusReservedAt(String time) =>
      _ar ? 'محجوزة $time' : 'Booked $time';
  static String tableNextReservation(String time) =>
      _ar ? 'الحجز القادم $time' : 'Next booking $time';
  static String tableOrderOpen(String number) =>
      _ar ? 'طلب #$number مفتوح' : 'Order #$number open';
  static String get tableStatusAvailable => _ar ? 'متاحة' : 'Available';
  static String get tableStatusReserved => _ar ? 'محجوزة' : 'Reserved';
  static String get tableStatusSeated => _ar ? 'جالسون' : 'Seated';
  static String get tableStatusOccupied => _ar ? 'مشغولة' : 'Occupied';
  static String get tableStatusInactive => _ar ? 'متوقفة' : 'Inactive';
  static String get tableMenuTooltip =>
      _ar ? 'خيارات الطاولة' : 'Table options';
  static String get tableBookAction => _ar ? 'حجز' : 'Book';
  static String get tableOpenReservation => _ar ? 'فتح الحجز' : 'Open booking';
  static String get tableDeactivate =>
      _ar ? 'إيقاف الطاولة' : 'Deactivate table';
  static String get tableActivate => _ar ? 'تفعيل الطاولة' : 'Activate table';
  static String tableDeactivateQuestion(String name) => _ar
      ? 'إيقاف «$name» سيخفيها من نقطة البيع. هل تريد المتابعة؟'
      : 'Deactivating “$name” hides it from the point of sale. Continue?';
  static String tableDeleteQuestion(String name) => _ar
      ? 'حذف «$name» نهائيًا؟ يمكنك التراجع خلال ١٠ ثوانٍ من ظهور التنبيه.'
      : 'Delete “$name” permanently? You can undo within 10 seconds from the notification.';
  static String get tableDeleteTitle => _ar ? 'حذف الطاولة' : 'Delete table';
  static String get tableDeactivateTitle =>
      _ar ? 'إيقاف الطاولة' : 'Deactivate table';
  static String get tableInUseMessage => _ar
      ? 'الطاولة عليها طلب أو حجز نشط. أنهِ الطلب أو الحجز أولًا.'
      : 'The table has an open order or active booking. Finish it first.';
  static String get tableHasHistoryMessage => _ar
      ? 'لا يمكن حذف طاولة لها سجل طلبات أو حجوزات. أوقفها بدلًا من ذلك.'
      : 'A table with order or booking history cannot be deleted. Deactivate it instead.';
  static String get tableNotFoundMessage =>
      _ar ? 'لم تعد هذه الطاولة موجودة.' : 'This table no longer exists.';
  static String get tableMutationFailed => _ar
      ? 'تعذر تحديث الطاولة. حاول مرة أخرى.'
      : 'The table could not be updated. Try again.';
  static String get tableName => _ar ? 'اسم الطاولة' : 'Table name';
  static String get tableNameHint =>
      _ar ? 'مثال: T1 أو غرفة 2' : 'e.g. T1 or Room 2';
  static String get tableNameRequired =>
      _ar ? 'اسم الطاولة مطلوب.' : 'The table name is required.';
  static String get tableArea => _ar ? 'المنطقة' : 'Area';
  static String get tableCapacityField =>
      _ar ? 'السعة (عدد الضيوف)' : 'Capacity (guests)';
  static String get tableCapacityRange =>
      _ar ? 'من 1 إلى 40 ضيفًا.' : 'Between 1 and 40 guests.';
  static String get tableSortOrder => _ar ? 'ترتيب العرض' : 'Display order';
  static String get tableNote => _ar ? 'ملاحظة (اختياري)' : 'Note (optional)';
  static String get tableNoteHint =>
      _ar ? 'مثال: قريبة من النافذة' : 'e.g. near the window';
  static String get tableActiveLabel =>
      _ar ? 'الطاولة مفعّلة في نقطة البيع' : 'Table is active at the POS';
  static String get tableEditorSubtitle => _ar
      ? 'حدّد اسم الطاولة ومنطقتها وسعتها.'
      : 'Set the table name, area and capacity.';
  static String get tableCreated => _ar ? 'تمت إضافة الطاولة.' : 'Table added.';
  static String get tableUpdated =>
      _ar ? 'تم تحديث الطاولة.' : 'Table updated.';
  static String get tableActivated =>
      _ar ? 'تم تفعيل الطاولة.' : 'Table activated.';
  static String get tableDeactivated =>
      _ar ? 'تم إيقاف الطاولة.' : 'Table deactivated.';
  static String get tableDeleted => _ar ? 'تم حذف الطاولة.' : 'Table deleted.';
  static String get tableSaveFailed => _ar
      ? 'تعذر حفظ الطاولة. تحقق من البيانات وحاول مرة أخرى.'
      : 'The table could not be saved. Check the details and try again.';
  static String get tableDuplicateName => _ar
      ? 'يوجد طاولة أخرى بالاسم نفسه في هذا الفرع.'
      : 'Another table in this branch already uses that name.';
  static String get tablePermissionDenied => _ar
      ? 'ليست لديك صلاحية إدارة الطاولات.'
      : 'You do not have permission to manage tables.';
  static String get reservationGuestName => _ar ? 'اسم الضيف' : 'Guest name';
  static String get reservationGuestNameHint =>
      _ar ? 'مثال: أحمد محمد' : 'e.g. Ahmed Mohamed';
  static String get reservationGuestNameRequired =>
      _ar ? 'اسم الضيف مطلوب.' : 'The guest name is required.';
  static String get reservationPhone => _ar ? 'رقم الهاتف' : 'Phone number';
  static String get reservationPhoneHint =>
      _ar ? 'اختياري، 05xxxxxxxx' : 'Optional, 05xxxxxxxx';
  static String get reservationParty => _ar ? 'عدد الضيوف' : 'Guests';
  static String get reservationPartyRange =>
      _ar ? 'من 1 إلى 40 ضيفًا.' : 'Between 1 and 40 guests.';
  static String get reservationDate => _ar ? 'التاريخ' : 'Date';
  static String get reservationTime => _ar ? 'الوقت' : 'Time';
  static String get reservationDuration => _ar ? 'المدة' : 'Duration';
  static String get reservationTable => _ar ? 'الطاولة' : 'Table';
  static String get reservationTableRequired =>
      _ar ? 'اختر طاولة للحجز.' : 'Choose a table for the booking.';
  static String get reservationNote => _ar ? 'ملاحظة' : 'Note';
  static String get reservationNoteHint =>
      _ar ? 'مناسبة أو طلبات خاصة' : 'Occasion or special requests';
  static String get reservationEditorSubtitle => _ar
      ? 'سجّل بيانات الضيف وموعد الحجز والطاولة.'
      : 'Record the guest, the time and the table.';
  static String get reservationDateRequired =>
      _ar ? 'اختر تاريخ الحجز.' : 'Choose the booking date.';
  static String get reservationTimeRequired =>
      _ar ? 'اختر وقت الحجز.' : 'Choose the booking time.';
  static String get reservationDatePast =>
      _ar ? 'لا يمكن حجز وقت في الماضي.' : 'A booking cannot be in the past.';
  static String get reservationCreated =>
      _ar ? 'تم تسجيل الحجز.' : 'Booking created.';
  static String get reservationUpdated =>
      _ar ? 'تم تحديث الحجز.' : 'Booking updated.';
  static String get reservationOverlap => _ar
      ? 'هذا الوقت يتعارض مع حجز آخر على الطاولة.'
      : 'That time overlaps another booking on the table.';
  static String get reservationPartyTooLarge => _ar
      ? 'عدد الضيوف أكبر من سعة الطاولة.'
      : 'The party is larger than the table capacity.';
  static String get reservationClosed => _ar
      ? 'لا يمكن تعديل حجز مكتمل أو ملغي.'
      : 'A completed or cancelled booking cannot be edited.';
  static String get reservationSeatedTableLocked => _ar
      ? 'لا يمكن نقل حجز جالس إلى طاولة أخرى.'
      : 'A seated booking cannot move to another table.';
  static String get reservationInvalidTime =>
      _ar ? 'اختر وقتًا صالحًا للحجز.' : 'Choose a valid booking time.';
  static String get reservationInvalidParty => _ar
      ? 'عدد الضيوف غير صالح: من 1 إلى 40 ضيفًا.'
      : 'Invalid party size: between 1 and 40 guests.';
  static String get reservationTableUnavailable => _ar
      ? 'هذه الطاولة غير متاحة للحجز.'
      : 'That table is not available for booking.';
  static String get reservationSaveFailed => _ar
      ? 'تعذر حفظ الحجز. تحقق من البيانات وحاول مرة أخرى.'
      : 'The booking could not be saved. Check the details and try again.';
  static String get reservationNotFound =>
      _ar ? 'لم يعد هذا الحجز موجودًا.' : 'This booking no longer exists.';
  static String get reservationStatusInvalid => _ar
      ? 'لا يمكن تنفيذ هذا الإجراء على حالة الحجز الحالية.'
      : 'That action is not possible from the current booking status.';
  static String get reservationTableBusy => _ar
      ? 'الطاولة مشغولة بطلب مفتوح. أنهِ الطلب أولًا.'
      : 'The table has an open order. Finish the order first.';
  static String get reservationActionFailed => _ar
      ? 'تعذر تحديث الحجز. حاول مرة أخرى.'
      : 'The booking could not be updated. Try again.';
  static String get reservationSeat => _ar ? 'تسجيل الجلوس' : 'Seat guest';
  static String get reservationComplete =>
      _ar ? 'إنهاء الحجز' : 'Complete booking';
  static String get reservationCancel => _ar ? 'إلغاء الحجز' : 'Cancel booking';
  static String get reservationNoShow => _ar ? 'لم يحضر' : 'No-show';
  static String get reservationSeatTitle =>
      _ar ? 'تسجيل جلوس الضيف' : 'Seat the guest';
  static String reservationSeatQuestion(String name, String table) => _ar
      ? 'تسجيل جلوس $name على طاولة $table؟'
      : 'Seat $name at table $table?';
  static String get reservationCompleteTitle =>
      _ar ? 'إنهاء الحجز' : 'Complete the booking';
  static String reservationCompleteQuestion(String name) => _ar
      ? 'إنهاء حجز $name وتحرير الطاولة؟'
      : 'Complete $name’s booking and free the table?';
  static String get reservationCancelTitle =>
      _ar ? 'إلغاء الحجز' : 'Cancel the booking';
  static String reservationCancelQuestion(String name) => _ar
      ? 'إلغاء حجز $name؟ سيُحرر الموعد للضيوف الآخرين.'
      : 'Cancel $name’s booking? The slot will open for other guests.';
  static String get reservationNoShowTitle =>
      _ar ? 'تسجيل عدم الحضور' : 'Record a no-show';
  static String reservationNoShowQuestion(String name) => _ar
      ? 'تسجيل عدم حضور $name وإلغاء الحجز؟'
      : 'Record $name as a no-show and cancel the booking?';
  static String get reservationSeatedToast =>
      _ar ? 'تم تسجيل جلوس الضيف.' : 'The guest is seated.';
  static String get reservationCompletedToast =>
      _ar ? 'تم إنهاء الحجز.' : 'Booking completed.';
  static String get reservationCancelledToast =>
      _ar ? 'تم إلغاء الحجز.' : 'Booking cancelled.';
  static String get reservationNoShowToast =>
      _ar ? 'تم تسجيل عدم الحضور.' : 'No-show recorded.';
  static String get reservationSeatTooEarly => _ar
      ? 'لا يمكن تسجيل الجلوس قبل موعد الحجز بأكثر من ساعتين.'
      : 'A guest cannot be seated more than two hours before the booking.';
  static String get reservationStatusConfirmed => _ar ? 'مؤكد' : 'Confirmed';
  static String get reservationStatusPending =>
      _ar ? 'بانتظار المراجعة' : 'Needs review';
  static String get reservationStatusApproved => _ar ? 'مقبول' : 'Approved';
  static String get reservationStatusRejected => _ar ? 'مرفوض' : 'Rejected';
  static String get reservationStatusSeated => _ar ? 'جالس' : 'Seated';
  static String get reservationStatusCompleted => _ar ? 'مكتمل' : 'Completed';
  static String get reservationStatusCancelled => _ar ? 'ملغي' : 'Cancelled';
  static String get reservationStatusNoShow => _ar ? 'لم يحضر' : 'No-show';
  static String get customerReservationRequests =>
      _ar ? 'طلبات حجز العملاء' : 'Customer booking requests';
  static String get customerReservationNoPending => _ar
      ? 'لا توجد طلبات حجز بانتظار المراجعة.'
      : 'No customer bookings need review.';
  static String get customerReservationConfirm =>
      _ar ? 'تأكيد الحجز' : 'Confirm booking';
  static String get customerReservationConfirmQuestion => _ar
      ? 'سيتم حجز المكان التالي للعميل:'
      : 'This space will be reserved for the customer:';
  static String get customerReservationReject =>
      _ar ? 'رفض الطلب' : 'Reject request';
  static String get customerReservationRejectConfirm =>
      _ar ? 'هل تريد رفض طلب الحجز ده؟' : 'Reject this booking request?';
  static String get customerReservationUnassigned =>
      _ar ? 'لم يتم اختيار طاولة أو غرفة' : 'No table or room selected';
  static String get customerReservationChooseSpace => _ar
      ? 'اختر طاولة أو غرفة لتأكيد الحجز.'
      : 'Choose a table or room to confirm this booking.';
  static String get customerReservationNoSpaceAvailable => _ar
      ? 'لا توجد طاولة أو غرفة مناسبة لهذا الطلب.'
      : 'No suitable table or room is available for this request.';
  static String get customerReservationConfirmSpace =>
      _ar ? 'المكان الذي سيُحجز' : 'Space to reserve';
  static String get customerReservationTypeTable =>
      _ar ? 'حجز طاولة' : 'Table booking';
  static String get customerReservationTypeRoom =>
      _ar ? 'حجز غرفة' : 'Room booking';
  static String get customerReservationWhen =>
      _ar ? 'موعد الحجز' : 'Booking time';
  static String get customerReservationKind =>
      _ar ? 'نوع الحجز' : 'Booking type';
  static String get customerReservationSpace => _ar ? 'المكان' : 'Space';
  static String get customerReservationConfirmed =>
      _ar ? 'تم تأكيد حجز العميل.' : 'Customer booking confirmed.';
  static String get customerReservationRejected =>
      _ar ? 'تم رفض طلب الحجز.' : 'Booking request rejected.';
  static String get customerReservationReviewFailed => _ar
      ? 'تعذر تحديث طلب الحجز. حدّث القائمة وحاول مرة أخرى.'
      : 'Could not update the booking request. Refresh and try again.';
  static String tableReservationFor(String table) =>
      _ar ? 'طاولة $table' : 'Table $table';
  static String reservationTimeRange(String start, String end) =>
      '$start – $end';
  static String reservationOrderLinked(String number) =>
      _ar ? 'طلب #$number' : 'Order #$number';
  static String get reservationOrderAttached =>
      _ar ? 'مرتبط بطلب مفتوح' : 'Linked to an open order';
  static String get reservationMenuTooltip =>
      _ar ? 'خيارات الحجز' : 'Booking options';
  static String get reservationDuration30 => _ar ? '30 دقيقة' : '30 minutes';
  static String get reservationDuration60 => _ar ? 'ساعة' : '1 hour';
  static String get reservationDuration90 => _ar ? 'ساعة ونصف' : '1.5 hours';
  static String get reservationDuration120 => _ar ? 'ساعتان' : '2 hours';
  static String get reservationDuration180 => _ar ? '3 ساعات' : '3 hours';
  static String reservationDurationMinutes(int minutes) =>
      _ar ? '$minutes دقيقة' : '$minutes minutes';
  static String get tablesLoadFailed =>
      _ar ? 'تعذر تحميل الصالة.' : 'The floor could not be loaded.';
  static String get tablesPermissionDenied => _ar
      ? 'ليست لديك صلاحية عرض الصالة والطاولات.'
      : 'You do not have permission to view the floor.';
  static String get tablesNoBranch => _ar
      ? 'لا يوجد فرع متاح لعرض الصالة.'
      : 'No branch is available for the floor.';

  // ---------- Point of sale ----------
  static String get pos => _ar ? 'نقطة البيع' : 'Point of sale';
  static String get posSubtitle => _ar
      ? 'سجّل طلبات الكاشير وأرسلها إلى المطبخ فورًا.'
      : 'Take counter orders and send them to the kitchen instantly.';
  static String get posSearchHint =>
      _ar ? 'ابحث باسم الصنف أو الكود' : 'Search by name or SKU';
  static String get posAllCategories => _ar ? 'كل الأصناف' : 'All products';
  static String get posFilterCategory =>
      _ar ? 'تصفية بالأقسام' : 'Filter by category';
  static String get posNoMenuTitle =>
      _ar ? 'لا توجد أصناف متاحة' : 'No products available';
  static String get posNoMenuHint => _ar
      ? 'أضف أصنافًا نشطة إلى الكتالوج واربطها بهذا الفرع لتبدأ البيع.'
      : 'Add active products to the catalog and price them for this branch to start selling.';
  static String get posNoMatches =>
      _ar ? 'لا يوجد صنف مطابق' : 'No matching product';
  static String get posNoMatchesHint => _ar
      ? 'جرّب كلمة أخرى أو امسح البحث.'
      : 'Try another word or clear the search.';
  static String get posSoldOut => _ar ? 'نفدت الكمية' : 'Sold out';
  static String get posUnavailable => _ar ? 'غير متاح' : 'Unavailable';
  static String posInCart(int count) =>
      _ar ? 'في السلة: $count' : 'In cart: $count';
  static String posStockRemaining(int count) =>
      _ar ? 'المتبقي: $count' : 'Left: $count';
  static String posDiscountLabel(String percent) =>
      _ar ? 'خصم $percent٪' : '$percent% off';
  static String get posAddToCart => _ar ? 'أضف إلى السلة' : 'Add to cart';
  static String get posAddedToCart =>
      _ar ? 'تمت الإضافة إلى السلة' : 'Added to the cart';
  static String get posCartTitle => _ar ? 'الطلب الحالي' : 'Current order';
  static String get posCartEmptyTitle =>
      _ar ? 'السلة فارغة' : 'The cart is empty';
  static String get posCartEmptyHint => _ar
      ? 'اختر صنفًا من القائمة لبدء طلب جديد.'
      : 'Pick a product from the menu to start a new order.';
  static String get posClearCart => _ar ? 'تفريغ' : 'Clear';
  static String get posClearCartQuestion =>
      _ar ? 'هل تريد تفريغ السلة بالكامل؟' : 'Remove everything from the cart?';
  static String get posRemove => _ar ? 'حذف' : 'Remove';
  static String get posIncreaseQuantity =>
      _ar ? 'زيادة الكمية' : 'Increase quantity';
  static String get posDecreaseQuantity =>
      _ar ? 'تقليل الكمية' : 'Decrease quantity';
  static String get posItemNote => _ar ? 'ملاحظة الصنف' : 'Item note';
  static String get posItemNoteHint => _ar ? 'مثال: بدون سكر' : 'e.g. no sugar';
  static String get posOrderNote => _ar ? 'ملاحظة الطلب' : 'Order note';
  static String get posOrderNoteHint =>
      _ar ? 'أي تعليمات للمطبخ أو الكاشير' : 'Any instructions for the kitchen';
  static String get posFulfillment => _ar ? 'نوع الطلب' : 'Fulfillment';
  static String get posDineIn => _ar ? 'داخل الفرع' : 'Dine in';
  static String get posPickup => _ar ? 'استلام من الفرع' : 'Pickup';
  static String get posTable => _ar ? 'الطاولة' : 'Table';
  static String get posTableHint =>
      _ar ? 'اختر طاولة من الصالة' : 'Pick a table from the floor';
  static String get posTableOptionalHint => _ar
      ? 'اختياري: اختر الطاولة إن كان الطلب داخل الصالة.'
      : 'Optional: pick the table when the order is served in the hall.';
  static String get posChooseTable => _ar ? 'اختيار الطاولة' : 'Choose a table';
  static String get posChangeTable => _ar ? 'تغيير' : 'Change';
  static String get posTablePickerTitle =>
      _ar ? 'اختر طاولة' : 'Choose a table';
  static String get posTablePickerSubtitle => _ar
      ? 'الطاولات الفعلية لهذا الفرع وحالتها الآن.'
      : "This branch's real tables and their live status.";
  static String get posTableSearchHint =>
      _ar ? 'ابحث باسم الطاولة' : 'Search by table name';
  static String get posRefreshTables =>
      _ar ? 'تحديث الطاولات' : 'Refresh tables';
  static String get posNoTables =>
      _ar ? 'لا توجد طاولات في هذا الفرع' : 'No tables at this branch';
  static String get posNoTablesHint => _ar
      ? 'أضف الطاولات والغرف من صفحة الصالة والطاولات.'
      : 'Add tables and rooms from the Tables & rooms page.';
  static String get posNoAvailableTables =>
      _ar ? 'لا توجد طاولات متاحة الآن' : 'No tables are free right now';
  static String get posNoAvailableTablesHint => _ar
      ? 'كل الطاولات مشغولة أو محجوزة. يمكنك تسجيل جلوس ضيف محجوز من البطاقة.'
      : 'Every table is occupied or booked. You can seat a booked guest from their card.';
  static String get posNoTableMatches =>
      _ar ? 'لا توجد طاولات بهذا الاسم' : 'No tables match this search';
  static String get posNoTableMatchesHint => _ar
      ? 'جرّب اسمًا آخر أو امسح البحث.'
      : 'Try another name or clear the search.';
  static String get posTableSeatedHint => _ar
      ? 'الضيف جالس، يمكنك فتح الطلب الآن.'
      : 'The guest is seated — you can open their order.';
  static String get posClearTable => _ar ? 'إزالة الطاولة' : 'Remove table';
  static String get posTablesLoadFailed => _ar
      ? 'تعذر تحميل طاولات الفرع.'
      : 'The branch tables could not be loaded.';
  static String get posTableUnavailableCheckout => _ar
      ? 'الطاولة لم تعد متاحة. اختر طاولة أخرى.'
      : 'The table is no longer available. Choose another table.';
  static String posTableOrderOpen(String number) =>
      _ar ? 'طلب #$number' : 'Order #$number';
  static String posTableReservedFor(String name, String time) =>
      _ar ? '$name • $time' : '$name • $time';
  static String get posTableOccupiedHint =>
      _ar ? 'عليها طلب مفتوح' : 'Has an open order';
  static String get posSeatGuestToast =>
      _ar ? 'تم تسجيل جلوس الضيف.' : 'The guest is seated.';
  static String get posSeatGuestFailed =>
      _ar ? 'تعذر تسجيل جلوس الضيف.' : 'The guest could not be seated.';
  static String get posTableSelectedHint => _ar
      ? 'سيُربط الطلب بهذه الطاولة ويظهر على الفاتورة.'
      : 'The order will be linked to this table and shown on the receipt.';
  static String get posSelectTableFirst => _ar
      ? 'اختر طاولة قبل تأكيد الطلب.'
      : 'Choose a table before confirming the order.';

  static String get posPayment => _ar ? 'طريقة الدفع' : 'Payment method';
  static String get posCheckoutSubtitle => _ar
      ? 'راجع الإجمالي وأدخل المبلغ المستلم.'
      : 'Review the total and enter the amount received.';
  static String get posOrderSummary => _ar ? 'ملخص الطلب' : 'Order summary';
  static String get posExactAmount => _ar ? 'المبلغ بالضبط' : 'Exact amount';
  static String get posClearAmount => _ar ? 'مسح المبلغ' : 'Clear amount';
  static String get posBackspaceAmount => _ar ? 'حذف آخر رقم' : 'Backspace';
  static String get posPayCash => _ar ? 'كاش' : 'Cash';
  static String get posPayCard => _ar ? 'شبكة' : 'Card';
  static String get posPaySplit => _ar ? 'كاش + شبكة' : 'Cash + card';
  static String get posSplitHint => _ar
      ? 'أدخل أحد المبلغين وسيُحسب الآخر تلقائيًا من إجمالي الفاتورة.'
      : 'Enter either amount; the other is calculated from the order total.';
  static String get posSplitCashLabel => _ar ? 'المدفوع كاش' : 'Cash portion';
  static String get posSplitCardLabel => _ar ? 'المدفوع شبكة' : 'Card portion';
  static String get posSplitAmountRequired => _ar
      ? 'المبلغ المدفوع كاش يجب أن يكون أكبر من صفر.'
      : 'The cash portion must be greater than zero.';
  static String get posSplitCardRequired => _ar
      ? 'المبلغ المدفوع شبكة يجب أن يكون أكبر من صفر.'
      : 'The card portion must be greater than zero.';
  static String get posSplitUnavailable => _ar
      ? 'الدفع المختلط يحتاج توفر طريقتي كاش وشبكة.'
      : 'Split payment needs both cash and card methods.';
  static String get posSplitInvalidMessage => _ar
      ? 'راجع مبلغ الدفع المختلط قبل تأكيد الطلب.'
      : 'Review the split payment before confirming the order.';
  static String get posSubtotal => _ar ? 'المجموع الفرعي' : 'Subtotal';
  static String get posBeforeDiscount =>
      _ar ? 'الإجمالي قبل الخصم' : 'Total before discount';
  static String get posDiscount => _ar ? 'الخصم' : 'Discount';
  static String get posAfterDiscount =>
      _ar ? 'الإجمالي بعد الخصم' : 'Total after discount';
  static String get posTax => _ar ? 'الضريبة' : 'Tax';
  static String get posVatIncluded =>
      _ar ? 'ضريبة القيمة المضافة (مشمولة)' : 'VAT (included)';
  static String get posTaxIncludedNote =>
      _ar ? 'الأسعار شاملة ضريبة القيمة المضافة.' : 'Prices include VAT.';
  static String get posTotal => _ar ? 'الإجمالي' : 'Total';
  static String get posPlaceOrder => _ar ? 'تأكيد الطلب' : 'Confirm order';
  static String get posHoldOrder => _ar ? 'تعليق الطلب' : 'Hold order';
  static String get posHeldOrders => _ar ? 'الطلبات المعلقة' : 'Held orders';
  static String posHeldOrdersCount(int count) =>
      _ar ? 'معلقة ($count)' : 'Held ($count)';
  static String get posHeldOrdersSubtitle => _ar
      ? 'استرجع أي طلب معلق لإكماله أو احذفه.'
      : 'Resume a held order to complete it or discard it.';
  static String posHeldOrderLabel(int number) =>
      _ar ? 'طلب معلق #$number' : 'Held order #$number';
  static String get posResumeOrder => _ar ? 'استرجاع الطلب' : 'Resume';
  static String get posDiscardHeldOrder =>
      _ar ? 'حذف الطلب المعلق' : 'Discard held order';
  static String get posOrderHeldToast =>
      _ar ? 'تم تعليق الطلب.' : 'Order held.';
  static String get posOrderResumedToast =>
      _ar ? 'تم استرجاع الطلب المعلق.' : 'Held order resumed.';
  static String get posNoHeldOrders =>
      _ar ? 'لا توجد طلبات معلقة' : 'No held orders';
  static String get posCashReceivedLabel =>
      _ar ? 'المبلغ المدفوع' : 'Cash received';
  static String get posAmountReceivedLabel =>
      _ar ? 'المبلغ المستلم' : 'Amount received';
  static String get posCashChangeLabel => _ar ? 'الباقي للعميل' : 'Change due';
  static String get posCashRemainingLabel =>
      _ar ? 'المتبقي على العميل' : 'Remaining due';
  static String get posKitchenReceiptNote => _ar
      ? 'الطلب ظهر الآن في شاشة المطبخ.'
      : 'The order is now on the kitchen screen.';
  static String get posPlacingOrder =>
      _ar ? 'جارٍ إرسال الطلب...' : 'Placing order...';
  static String get posOrderSent =>
      _ar ? 'وصل الطلب إلى المطبخ.' : 'The order reached the kitchen.';
  static String get posReceiptTitle =>
      _ar ? 'تم تسجيل الطلب' : 'Order recorded';
  static String get posReceiptSubtitle => _ar
      ? 'أُرسل الطلب إلى المطبخ ويمكنك طباعة الإيصال الآن.'
      : 'The order is in the kitchen. You can print the receipt now.';
  static String get posReceiptPaymentMethod =>
      _ar ? 'طريقة الدفع' : 'Payment method';
  static String get posReceiptTime => _ar ? 'الوقت' : 'Time';
  static String get posPrintReceipt => _ar ? 'طباعة الإيصال' : 'Print receipt';
  static String get posShareReceipt => _ar ? 'مشاركة الإيصال' : 'Share receipt';
  static String get posReceiptDocumentTitle => _ar ? 'إيصال' : 'Receipt';
  static String get companyInvoice => _ar ? 'فاتورة شركة' : 'Company invoice';
  static String get zatcaTitle =>
      _ar ? 'إدارة الفوترة الإلكترونية' : 'ZATCA e-invoicing';
  static String get zatcaSubtitle => _ar
      ? 'الفروع، وحدات التوليد، الفواتير وحالة الربط'
      : 'Branches, generation units, invoices and connection health';
  static String get zatcaBranch => _ar ? 'الفرع' : 'Branch';
  static String get zatcaReadiness =>
      _ar ? 'جاهزية الربط' : 'Integration readiness';
  static String get zatcaConnected => _ar ? 'متصل' : 'Connected';
  static String get zatcaReady => _ar ? 'جاهز للإعداد' : 'Ready to configure';
  static String get zatcaSetupRequired =>
      _ar ? 'أكمل بيانات المنشأة' : 'Complete establishment profile';
  static String get zatcaReadyDetails => _ar
      ? 'الوحدة النشطة ترسل المستندات لهذا الفرع.'
      : 'The active solution unit submits this branch’s documents.';
  static String get zatcaCompleteProfile => _ar
      ? 'أكمل بيانات التسجيل والعنوان الوطني قبل بدء الربط.'
      : 'Complete tax registration and national address before onboarding.';
  static String get zatcaStart => _ar ? 'بدء الإعداد' : 'Start setup';
  static String get zatcaRenew => _ar ? 'تجديد الشهادة' : 'Renew certificate';
  static String get zatcaEstablishment =>
      _ar ? 'بيانات الفرع المسجلة' : 'Registered branch profile';
  static String get zatcaVat =>
      _ar ? 'رقم التسجيل الضريبي' : 'VAT registration number';
  static String get zatcaCommercialRegistration =>
      _ar ? 'السجل التجاري' : 'Commercial registration';
  static String get zatcaBusinessActivity =>
      _ar ? 'النشاط التجاري' : 'Business activity';
  static String get zatcaSolutionUnit =>
      _ar ? 'وحدة التوليد الإلكترونية' : 'Electronic generation solution unit';
  static String get zatcaNoUnit => _ar
      ? 'لا توجد وحدة مسجلة لهذا الفرع.'
      : 'No solution unit is registered for this branch.';
  static String get zatcaRegisterUnit => _ar ? 'تسجيل وحدة' : 'Register unit';
  static String get zatcaCommonName =>
      _ar ? 'اسم وحدة الحل' : 'Solution unit name';
  static String get zatcaSerialNumber =>
      _ar ? 'الرقم التسلسلي للجهاز أو الحل' : 'Solution or device serial';
  static String get zatcaOrganizationUnit =>
      _ar ? 'اسم الوحدة التنظيمية' : 'Organization unit';
  static String get zatcaCertificateExpiry =>
      _ar ? 'انتهاء الشهادة' : 'Certificate expiry';
  static String get zatcaLastCommunication =>
      _ar ? 'آخر اتصال ناجح' : 'Last successful communication';
  static String get zatcaCounter => _ar ? 'عداد المستندات' : 'Document counter';
  static String get zatcaDevices =>
      _ar ? 'أجهزة نقاط البيع المرتبطة' : 'Bound POS devices';
  static String get zatcaDeviceBindingHelp => _ar
      ? 'يمكن لخدمة الفوترة المركزية ربط عدة أجهزة نقاط بيع. لا ينشئ كل جهاز شهادة مستقلة.'
      : 'A shared invoicing service can serve multiple POS devices. A certificate is not created for every register.';
  static String get zatcaBindDevice =>
      _ar ? 'ربط جهاز نقاط بيع' : 'Bind POS device';
  static String get zatcaSetDefault =>
      _ar ? 'تعيين كوحدة افتراضية' : 'Set as default';
  static String get zatcaRecordRevocation =>
      _ar ? 'تسجيل إلغاء الشهادة' : 'Record certificate revocation';
  static String get zatcaReason => _ar ? 'سبب الإلغاء' : 'Revocation reason';
  static String get zatcaRevocationHelp => _ar
      ? 'ألغِ الشهادة في بوابة فاتورة أولًا، ثم سجّل الإلغاء هنا. سيُعطّل إرسال هذه الوحدة.'
      : 'Revoke the certificate in FATOORA first, then record it here. This disables submissions from the unit.';
  static String get zatcaRevocationPhrase =>
      _ar ? 'اكتب REVOKED IN FATOORA' : 'Type REVOKED IN FATOORA';
  static String get zatcaProductionBlocked => _ar
      ? 'تفعيل الإنتاج مقفل في هذه النسخة.'
      : 'Production activation is blocked in this release.';
  static String get zatcaDeviceReference =>
      _ar ? 'معرّف الجهاز' : 'Device reference';
  static String get zatcaEnvironment =>
      _ar ? 'بيئة الهيئة' : 'ZATCA environment';
  static String get zatcaDeveloper =>
      _ar ? 'بوابة المطورين' : 'Developer sandbox';
  static String get zatcaSimulation => _ar ? 'المحاكاة' : 'Simulation';
  static String get zatcaSimulationOwnerOnly => _ar
      ? 'بدء المحاكاة يتطلب صلاحية المالك، ويمنع إصدار فواتير بيع حقيقية على هذا الفرع.'
      : 'Simulation requires the owner role and blocks live invoice issuance for this branch.';
  static String get zatcaSimulationReady =>
      _ar ? 'بيئة محاكاة معزولة' : 'Isolated simulation environment';
  static String get zatcaProduction => _ar ? 'الإنتاج' : 'Production';
  static String get zatcaProductionOwnerOnly => _ar
      ? 'تفعيل الإنتاج مقفل في هذه النسخة.'
      : 'Production activation is blocked in this release.';
  static String get zatcaOtp =>
      _ar ? 'رمز التفعيل لمرة واحدة' : 'One-time password';
  static String get zatcaSandboxOtpHelp => _ar
      ? 'رمز بوابة المطورين التجريبية هو 123345.'
      : 'The developer sandbox OTP is 123345.';
  static String get zatcaOtpHelp => _ar
      ? 'استخرجه من بوابة فاتورة للبيئة المختارة. لا يتم حفظه.'
      : 'Generate it in the selected FATOORA portal. It is never stored.';
  static String get zatcaProductionPhrase => _ar
      ? 'اكتب ONBOARD PRODUCTION لتأكيد تشغيل الإنتاج.'
      : 'Type ONBOARD PRODUCTION to confirm production onboarding.';
  static String get zatcaSerialHelp => _ar
      ? 'الصيغة: 1-الحل|2-الإصدار|3-الرقم'
      : 'Format: 1-solution|2-model|3-serial';
  static String get zatcaWarning =>
      _ar ? 'تحذيرات التحقق' : 'Validation warnings';
  static String get zatcaErrors => _ar ? 'أخطاء التحقق' : 'Validation errors';
  static String get zatcaDownloadPdf =>
      _ar ? 'فتح الفاتورة الآمنة' : 'Open signed PDF';
  static String get zatcaRetry => _ar ? 'إعادة محاولة آمنة' : 'Safe retry';
  static String get zatcaInvoiceManagement =>
      _ar ? 'المستندات المرسلة' : 'Submitted documents';
  static String get zatcaPending => _ar ? 'قيد الإرسال' : 'Pending';
  static String get zatcaReported => _ar ? 'تم الإبلاغ' : 'Reported';
  static String get zatcaCleared => _ar ? 'تمت الموافقة' : 'Cleared';
  static String get zatcaNeedsReview => _ar ? 'تحتاج مراجعة' : 'Needs review';
  static String get zatcaNoInvoices =>
      _ar ? 'لا توجد فواتير مرحّلة حتى الآن.' : 'No submitted invoices yet.';
  static String get zatcaSubscriptionsTitle =>
      _ar ? 'فوترة الاشتراكات' : 'Subscription invoicing';
  static String get zatcaSubscriptionsHelp => _ar
      ? 'أضف سياسة ضريبية لكل فرع وبيئة ونوع حدث. لا يصدر النظام فاتورة مدفوعة قبل اعتماد المالك ومرجع المراجع الضريبي.'
      : 'Set a tax policy for each branch, environment and event. Paid cycles stay blocked until the owner approves it with a tax-adviser reference.';
  static String get zatcaSubscriptionAddPolicy =>
      _ar ? 'إضافة سياسة اشتراك' : 'Add subscription policy';
  static String get zatcaSubscriptionPlan => _ar ? 'الباقة' : 'Plan';
  static String get zatcaSubscriptionEvent => _ar ? 'الحدث' : 'Event';
  static String get zatcaSubscriptionCategory =>
      _ar ? 'فئة الضريبة' : 'Tax category';
  static String get zatcaSubscriptionRate => _ar ? 'النسبة' : 'Rate';
  static String get zatcaSubscriptionIncluded =>
      _ar ? 'السعر يشمل الضريبة' : 'Price includes tax';
  static String get zatcaSubscriptionExclusive =>
      _ar ? 'السعر قبل الضريبة' : 'Price excludes tax';
  static String get zatcaSubscriptionReasonCode =>
      _ar ? 'رمز سبب المعاملة' : 'Tax reason code';
  static String get zatcaSubscriptionReasonText =>
      _ar ? 'وصف سبب المعاملة' : 'Tax reason description';
  static String get zatcaSubscriptionSaveDraft =>
      _ar ? 'حفظ كمسودة' : 'Save draft';
  static String get zatcaSubscriptionAdvisorReference =>
      _ar ? 'مرجع اعتماد المستشار الضريبي' : 'Tax-adviser approval reference';
  static String get zatcaSubscriptionApprove =>
      _ar ? 'اعتماد المالك' : 'Owner approve';
  static String get zatcaSubscriptionApprovalNeeded => _ar
      ? 'يلزم اعتماد المالك مع مرجع المراجع الضريبي.'
      : 'Owner approval and a tax-adviser reference are required.';
  static String get zatcaSubscriptionEvents =>
      _ar ? 'أحداث الفوترة' : 'Fiscal events';
  static String get zatcaSubscriptionRetry =>
      _ar ? 'إعادة فحص الحدث' : 'Recheck event';
  static String get zatcaSubscriptionNoPlans =>
      _ar ? 'لا توجد باقات اشتراك نشطة.' : 'No active subscription plans.';
  static String get zatcaSubscriptionLoadFailed => _ar
      ? 'تعذر تحميل إعدادات فواتير الاشتراك.'
      : 'Could not load subscription invoice setup.';
  static String get zatcaSubscriptionActionFailed => _ar
      ? 'تعذر تنفيذ العملية. تحقق من صلاحيات الفرع والبيانات.'
      : 'Action failed. Check branch permissions and the entered values.';
  static String get zatcaOnboarded =>
      _ar ? 'اكتمل الربط' : 'Onboarding complete';
  static String get zatcaCompliance => _ar ? 'الامتثال' : 'Compliance';
  static String get zatcaCompliancePending =>
      _ar ? 'فحوص الامتثال جارية' : 'Compliance checks running';
  static String get zatcaRejected => _ar ? 'مرفوض' : 'Rejected';
  static String get zatcaRenewalDue => _ar ? 'تجديد مطلوب' : 'Renewal due';
  static String get zatcaCertificateValid => _ar ? 'سارية' : 'Valid';
  static String get zatcaCertificateExpiring =>
      _ar ? 'تنتهي قريبًا' : 'Expiring soon';
  static String get zatcaCertificateExpired => _ar ? 'منتهية' : 'Expired';
  static String get zatcaCertificateMissing =>
      _ar ? 'لا توجد شهادة' : 'No certificate';
  static String get zatcaOpenXml =>
      _ar ? 'عرض XML المؤرشف' : 'View archived XML';
  static String get zatcaHistory =>
      _ar ? 'سجل التدقيق والإرسال' : 'Submission and audit history';
  static String get zatcaNoHistory =>
      _ar ? 'لا توجد أحداث مسجلة.' : 'No events recorded.';
  static String get zatcaAuditEvent => _ar ? 'حدث' : 'Event';
  static String get zatcaOtpInvalid =>
      _ar ? 'أدخل رمزًا من ستة أرقام.' : 'Enter a six-digit OTP.';
  static String get zatcaInvalidCr => _ar
      ? 'أدخل رقم سجل تجاري من عشرة أرقام.'
      : 'Enter a ten-digit commercial registration number.';
  static String get zatcaXmlUnavailable =>
      _ar ? 'ملف XML غير متاح بعد.' : 'The XML archive is not available yet.';
  static String get zatcaCreditNote => _ar ? 'إشعار دائن' : 'Credit note';
  static String get zatcaDebitNote => _ar ? 'إشعار مدين' : 'Debit note';
  static String get zatcaIssueDebitNote =>
      _ar ? 'إصدار إشعار مدين' : 'Issue debit note';
  static String get zatcaDebitNoteHelp => _ar
      ? 'أدخل الإجمالي شامل الضريبة ومبلغ الضريبة الذي اعتمده المحاسب. يدعم الإصدار الحالي الفواتير القياسية بنسبة ١٥٪ وبعملة الريال السعودي.'
      : 'Enter the gross amount and accountant-confirmed VAT. Current issuance supports standard-rated 15% SAR invoices.';
  static String get zatcaGrossAmount =>
      _ar ? 'الإجمالي شامل الضريبة' : 'Gross amount including VAT';
  static String get zatcaVatAmount =>
      _ar ? 'مبلغ ضريبة القيمة المضافة' : 'VAT amount';
  static String get zatcaInvalidAmount => _ar
      ? 'أدخل مبلغًا موجبًا بحد أقصى منزلتين عشريتين.'
      : 'Enter a positive amount with at most two decimal places.';
  static String get zatcaDebitNoteIssued =>
      _ar ? 'تم إنشاء الإشعار المدين' : 'Debit note created';
  static String get zatcaStandardInvoice =>
      _ar ? 'فاتورة ضريبية' : 'Standard tax invoice';
  static String get zatcaRevoked => _ar ? 'ملغاة' : 'Revoked';
  static String get zatcaNotConfigured => _ar ? 'غير مهيأ' : 'Not configured';
  static String get zatcaSending => _ar ? 'جارٍ الإرسال' : 'Sending';
  static String get zatcaReview => _ar ? 'مراجعة مطلوبة' : 'Review required';
  static String get zatcaMissing => _ar ? 'غير مضاف' : 'Not provided';
  static String get zatcaNever =>
      _ar ? 'لم يتصل بعد' : 'No successful connection yet';
  static String get zatcaLoadFailed =>
      _ar ? 'تعذر تحميل بيانات ربط زاتكا.' : 'Could not load ZATCA workspace.';
  static String get zatcaNoBranches => _ar
      ? 'لا توجد فروع ضمن صلاحياتك.'
      : 'No branches are available in your scope.';
  static String get zatcaOnboardingFailed => _ar
      ? 'تعذر إكمال الربط. راجع بيانات الوحدة وصلاحياتها.'
      : 'Onboarding failed. Check the unit configuration and permissions.';
  static String get zatcaSaveFailed =>
      _ar ? 'تعذر حفظ بيانات الفرع.' : 'Could not save branch profile.';
  static String get companyPending => _ar
      ? 'تم تسجيل البيع. انتظر اعتماد الفاتورة ثم أعد محاولة الطباعة دون تكرار البيع.'
      : 'Sale recorded. Retry printing after clearance without repeating the sale.';
  static String get invoiceTestOnly => _ar ? 'اختبار فقط' : 'Test only';
  static String get companyName =>
      _ar ? 'اسم الشركة القانوني' : 'Registered company name';
  static String get companyStreet => _ar ? 'الشارع' : 'Street';
  static String get companyDistrict => _ar ? 'الحي' : 'District';
  static String get companyCity => _ar ? 'المدينة' : 'City';
  static String get companyBuilding => _ar ? 'رقم المبنى' : 'Building number';
  static String get companyExtra => _ar ? 'الرقم الإضافي' : 'Additional number';
  static String get companyPostal => _ar ? 'الرمز البريدي' : 'Postal code';
  static String get companyAddress =>
      _ar ? 'العنوان الوطني السعودي' : 'Saudi national address';
  static String get companyRequired => _ar ? 'هذا الحقل مطلوب' : 'Required';
  static String get companyInvalidVat => _ar
      ? 'أدخل 15 رقمًا تبدأ وتنتهي بـ 3'
      : 'Enter 15 digits starting and ending in 3';
  static String companyDigits(int n) =>
      _ar ? 'أدخل $n أرقام' : 'Enter $n digits';
  static String get companyRemove => _ar ? 'إزالة الشركة' : 'Remove company';
  static String get posTaxInvoiceTitle =>
      _ar ? 'فاتورة ضريبية مبسطة' : 'Simplified tax invoice';
  static String get posTaxInvoiceTitleAlt =>
      _ar ? 'Simplified tax invoice' : 'فاتورة ضريبية مبسطة';
  static String get posReceiptThanks => _ar ? 'شكرًا لزيارتكم' : 'Thank you';
  static String get posItems => _ar ? 'الأصناف' : 'Items';
  static String get posPrice => _ar ? 'السعر' : 'Price';
  static String get posReceiptPrintFailed =>
      _ar ? 'تعذر فتح نافذة الطباعة.' : 'Could not open the print window.';
  static String get posReceiptShareFailed =>
      _ar ? 'تعذرت مشاركة الإيصال.' : 'Could not share the receipt.';
  static String get posNewOrder => _ar ? 'طلب جديد' : 'New order';
  static String get posSeller => _ar ? 'البائع' : 'Seller';
  static String get posSellerAddress => _ar ? 'عنوان البائع' : 'Seller address';
  static String get posSellerVatNumber => _ar ? 'الرقم الضريبي' : 'VAT number';
  static String get posInvoiceNumber => _ar ? 'رقم الفاتورة' : 'Invoice number';
  static String get posReceiptNumber => _ar ? 'رقم الإيصال' : 'Receipt number';
  static String get posInvoiceDateTime =>
      _ar ? 'تاريخ ووقت الفاتورة' : 'Invoice date and time';
  static String get posTaxableAmount =>
      _ar ? 'المبلغ الخاضع للضريبة' : 'Taxable amount';
  static String get posVatAmount =>
      _ar ? 'مبلغ ضريبة القيمة المضافة' : 'VAT amount';
  static String get posVatRate =>
      _ar ? 'نسبة ضريبة القيمة المضافة' : 'VAT rate';
  static String posVatRateValue(String rate) =>
      _ar ? 'ضريبة القيمة المضافة ($rate%)' : 'VAT ($rate%)';
  static String get posInvoiceQrCaption => _ar
      ? 'رمز التحقق الإلكتروني (QR) — امسحه للتحقق من الفاتورة.'
      : 'Electronic verification QR — scan to verify the invoice.';
  static String get posTaxInvoiceBadge => _ar ? 'فاتورة ضريبية' : 'Tax invoice';
  static String get posTaxInvoiceCompliance => _ar
      ? 'فاتورة ضريبية مبسطة وفق متطلبات هيئة الزكاة والضريبة والجمارك — المرحلة الأولى.'
      : 'Simplified tax invoice meeting ZATCA Phase 1 requirements.';
  static String get posVatNumberMissing => _ar
      ? 'لا يمكن إصدار فاتورة ضريبية قبل تسجيل الرقم الضريبي واسم البائع القانوني للفرع. أضفهما من صفحة الفروع ثم أعد المحاولة.'
      : 'A tax invoice cannot be issued before the branch VAT number and legal seller name are registered. Add them from the branches page and try again.';
  static String get posTaxInvoiceNotIssued =>
      _ar ? 'لم تُطبع الفاتورة الضريبية' : 'Tax invoice not printed';
  static String get posPaymentRequired =>
      _ar ? 'اختر طريقة الدفع أولًا.' : 'Choose a payment method first.';
  static String get posCashShortMessage => _ar
      ? 'أدخل المبلغ المستلم من العميل ليغطي الإجمالي قبل تأكيد الطلب.'
      : 'Enter the cash received to cover the total before confirming.';
  static String get posBranchMissing => _ar
      ? 'لا يوجد فرع متاح لنقطة البيع.'
      : 'No branch is available for the point of sale.';
  static String get posEmptyCartMessage => _ar
      ? 'أضف صنفًا واحدًا على الأقل إلى السلة.'
      : 'Add at least one product to the cart.';
  static String get posPermissionDenied => _ar
      ? 'ليست لديك صلاحية استخدام نقطة البيع.'
      : 'You do not have permission to use the point of sale.';
  static String get posStockUnavailable => _ar
      ? 'الكمية المطلوبة أكبر من المخزون المتاح. راجع السلة.'
      : 'The requested quantity is more than the available stock. Review the cart.';
  static String get posProductUnavailable => _ar
      ? 'أحد الأصناف لم يعد متاحًا لهذا الفرع. حدّث القائمة.'
      : 'A product is no longer available at this branch. Refresh the menu.';
  static String get posBranchUnavailable => _ar
      ? 'الفرع لم يعد متاحًا. حدّث الصفحة.'
      : 'The branch is no longer available. Refresh the page.';
  static String get posPaymentUnavailable => _ar
      ? 'طريقة الدفع لم تعد متاحة. اختر طريقة أخرى.'
      : 'That payment method is no longer available. Choose another.';
  static String get posInvalidOrder => _ar
      ? 'تعذر قبول الطلب. راجع البيانات وحاول مرة أخرى.'
      : 'The order was rejected. Review it and try again.';
  static String get posConflict => _ar
      ? 'تعارض الطلب مع محاولة سابقة. حاول مرة أخرى.'
      : 'The order conflicted with a previous attempt. Try again.';
  static String get posCheckoutFailed => _ar
      ? 'تعذر إرسال الطلب. حاول مرة أخرى.'
      : 'The order could not be sent. Try again.';
  static String get posLoadFailed => _ar
      ? 'تعذر تحميل قائمة نقطة البيع.'
      : 'Could not load the point-of-sale menu.';
  static String get posNoBranchTitle =>
      _ar ? 'لا يوجد فرع مهيأ' : 'No branch configured';
  static String get posNoBranchHint => _ar
      ? 'أضف فرعًا نشطًا أولًا لتشغيل نقطة البيع.'
      : 'Add an active branch before using the point of sale.';
  static String get posOptionsTitle => _ar ? 'خيارات الصنف' : 'Product options';
  static String get posOptionsHint => _ar
      ? 'اختر الخيارات المناسبة قبل الإضافة.'
      : 'Choose the right options before adding.';
  static String get posRequiredBadge => _ar ? 'مطلوب' : 'Required';
  static String get posOptionalBadge => _ar ? 'اختياري' : 'Optional';
  static String get posSelectRequiredOptions => _ar
      ? 'أكمل الخيارات المطلوبة أولًا.'
      : 'Complete the required options first.';
  static String get posSelectOne => _ar ? 'اختر خيارًا واحدًا' : 'Choose one';
  static String posSelectUpTo(int max) =>
      _ar ? 'حتى $max اختيارات' : 'Up to $max choices';
  static String get posQuantity => _ar ? 'الكمية' : 'Quantity';
  static String posCartCount(int count) =>
      _ar ? 'السلة ($count)' : 'Cart ($count)';
  static String get posViewCart => _ar ? 'عرض السلة' : 'View cart';
  static String get posCustomer => _ar ? 'العميل' : 'Customer';
  static String get posCustomerTitle =>
      _ar ? 'اختيار العميل' : 'Select a customer';
  static String get posCustomerSubtitle => _ar
      ? 'ابحث عن عميل مسجل أو أضف عميلًا جديدًا للطلب.'
      : 'Search a registered customer or add a new one to this order.';
  static String get posCustomerSearchHint => _ar
      ? 'ابحث بالاسم أو رقم الهاتف أو البريد'
      : 'Search by name, phone or email';
  static String get posCustomerNone => _ar ? 'بدون عميل' : 'No customer';
  static String get posCustomerNoneHint => _ar
      ? 'الطلب غير مرتبط بعميل مسجل.'
      : 'The order is not linked to a customer.';
  static String get posCustomerChoose =>
      _ar ? 'اختيار / إضافة' : 'Select / add';
  static String get posCustomerChange => _ar ? 'تغيير' : 'Change';
  static String get posCustomerRemove =>
      _ar ? 'إزالة العميل' : 'Remove customer';
  static String get posCustomerRegistered =>
      _ar ? 'عميل مسجل' : 'Registered customer';
  static String get posCustomerWalkIn =>
      _ar ? 'عميل نقطة البيع' : 'Counter customer';
  static String get posCustomerVip => _ar ? 'VIP' : 'VIP';
  static String posCustomerOrders(int count) =>
      _ar ? '$count طلب' : '$count orders';
  static String get posCustomerSearchTab => _ar ? 'بحث' : 'Search';
  static String get posCustomerAddTab => _ar ? 'عميل جديد' : 'New customer';
  static String get posCustomerName => _ar ? 'اسم العميل' : 'Customer name';
  static String get posCustomerNameHint =>
      _ar ? 'مثال: أحمد محمد' : 'e.g. Ahmed Mohamed';
  static String get posCustomerPhone => _ar ? 'رقم الهاتف' : 'Phone number';
  static String get posCustomerPhoneHint =>
      _ar ? 'اختياري، 05xxxxxxxx' : 'Optional, 05xxxxxxxx';
  static String get localSaudiPhoneExample => _ar ? '05xxxxxxxx' : '05xxxxxxxx';
  static String get posCustomerEmail =>
      _ar ? 'البريد الإلكتروني' : 'Email address';
  static String get posCustomerEmailHint => _ar ? 'اختياري' : 'Optional';
  static String get posCustomerNote =>
      _ar ? 'ملاحظة عن العميل' : 'Customer note';
  static String get posCustomerNoteHint =>
      _ar ? 'تفضيلات أو ملاحظات للفريق' : 'Preferences or notes for the team';
  static String get posCustomerNameRequired =>
      _ar ? 'اسم العميل مطلوب.' : 'The customer name is required.';
  static String get posCustomerSave =>
      _ar ? 'حفظ واختيار العميل' : 'Save and select';
  static String get posCustomerSaving => _ar ? 'جارٍ الحفظ...' : 'Saving...';
  static String get posCustomerNoResults =>
      _ar ? 'لا يوجد عميل مطابق' : 'No matching customer';
  static String get posCustomerNoResultsHint => _ar
      ? 'جرّب رقمًا أو اسمًا آخر، أو أضف عميلًا جديدًا.'
      : 'Try another name or number, or add a new customer.';
  static String get posCustomerEmpty =>
      _ar ? 'لا يوجد عملاء بعد' : 'No customers yet';
  static String get posCustomerEmptyHint => _ar
      ? 'أضف أول عميل من نقطة البيع لربط الطلبات به.'
      : 'Add the first counter customer to link orders to them.';
  static String get posCustomerLoadFailed =>
      _ar ? 'تعذر تحميل العملاء.' : 'Could not load customers.';
  static String get posCustomerPermissionDenied => _ar
      ? 'ليست لديك صلاحية الوصول إلى العملاء.'
      : 'You do not have permission to access customers.';
  static String get posCustomerInvalid => _ar
      ? 'تحقق من بيانات العميل وحاول مرة أخرى.'
      : 'Check the customer details and try again.';
  static String get posCustomerCreateFailed =>
      _ar ? 'تعذر حفظ العميل.' : 'Could not save the customer.';
  static String get posCustomerReused => _ar
      ? 'يوجد عميل بهذا الرقم بالفعل، تم اختياره.'
      : 'A customer with this phone already exists and was selected.';
  static String get posCustomerUnavailable => _ar
      ? 'لم يعد العميل المحدد متاحًا. اختر عميلًا آخر أو أزله.'
      : 'The selected customer is no longer available. Choose another or remove them.';
  static String get posCustomerWalkInHint => _ar
      ? 'عميل الكاشير يُحفظ في سجل نقطة البيع ولا يملك حسابًا في التطبيق.'
      : 'A counter customer is saved in the POS directory without an app account.';
  static String posPrepMinutes(int minutes) =>
      _ar ? 'خلال $minutes دقيقة' : 'Ready in $minutes min';
  static String posPrepTimeShort(int minutes) =>
      _ar ? '$minutes د' : '$minutes min';

  // ---------- POS cashier shifts ----------
  static String get posShift => _ar ? 'وردية الكاشير' : 'Cashier shift';
  static String get posShiftActive => _ar ? 'الوردية مفتوحة' : 'Shift open';
  static String get posShiftClosed => _ar ? 'الدرج مقفل' : 'Drawer closed';
  static String get posShiftUnavailableShort =>
      _ar ? 'غير متاحة' : 'Unavailable';
  static String posShiftSince(String time) =>
      _ar ? 'مفتوحة منذ $time' : 'Open since $time';
  static String get posShiftUnknownHint => _ar
      ? 'تعذر قراءة حالة الوردية. يمكنك متابعة البيع وسيتم التحقق من الدرج عند تأكيد الطلب.'
      : 'The shift status could not be read. You can keep selling; the drawer is checked when the order is confirmed.';
  static String get posShiftTitle =>
      _ar ? 'وردية الكاشير والدرج' : 'Cashier shift & drawer';
  static String get posShiftSubtitle => _ar
      ? 'متابعة مبيعات الوردية وحركة النقد وتقفيل الدرج.'
      : 'Track this shift\u2019s sales, cash movements and drawer close.';
  static String get posShiftOpenedBy => _ar ? 'فتحها' : 'Opened by';
  static String get posShiftClosedBy => _ar ? 'أقفلها' : 'Closed by';
  static String get posShiftOpenedAt => _ar ? 'وقت الفتح' : 'Opened at';
  static String get posShiftClosedAt => _ar ? 'وقت الإقفال' : 'Closed at';
  static String get posShiftOpeningFloat =>
      _ar ? 'رصيد البداية' : 'Opening float';
  static String get posShiftCashSales => _ar ? 'مبيعات نقدية' : 'Cash sales';
  static String get posShiftCardSales => _ar ? 'مبيعات بطاقة' : 'Card sales';
  static String get posShiftSalesTotal =>
      _ar ? 'إجمالي المبيعات' : 'Sales total';
  static String get posShiftOrders => _ar ? 'عدد الطلبات' : 'Orders';
  static String get posShiftCashIn => _ar ? 'نقد وارد' : 'Cash in';
  static String get posShiftCashOut => _ar ? 'نقد صادر' : 'Cash out';
  static String get posShiftExpectedCash =>
      _ar ? 'النقد المتوقع في الدرج' : 'Expected cash';
  static String get posShiftCountedCash =>
      _ar ? 'النقد المعدود' : 'Counted cash';
  static String get posShiftVariance => _ar ? 'الفرق' : 'Variance';
  static String get posShiftShort => _ar ? 'عجز' : 'Short';
  static String get posShiftOver => _ar ? 'زيادة' : 'Over';
  static String get posShiftBalanced => _ar ? 'مطابق' : 'Balanced';
  static String get posShiftRecordMovement =>
      _ar ? 'تسجيل حركة نقدية' : 'Record cash movement';
  static String get posShiftCashInAction => _ar ? 'إيداع نقدي' : 'Cash in';
  static String get posShiftCashOutAction => _ar ? 'سحب نقدي' : 'Cash out';
  static String get posShiftMovementKind =>
      _ar ? 'نوع الحركة' : 'Movement type';
  static String get posShiftMovementAmount => _ar ? 'المبلغ' : 'Amount';
  static String get posShiftMovementReason => _ar ? 'السبب' : 'Reason';
  static String get posShiftMovementReasonHint => _ar
      ? 'مثال: فكة للدرج، شراء مستلزمات، إيداع بنكي'
      : 'e.g. drawer change, supplies, bank deposit';
  static String get posShiftMovementSave =>
      _ar ? 'تسجيل الحركة' : 'Record movement';
  static String get posShiftMovements => _ar ? 'حركات النقد' : 'Cash movements';
  static String get posShiftNoMovements => _ar
      ? 'لا توجد حركات نقدية في هذه الوردية.'
      : 'No cash movements in this shift.';
  static String get posShiftNetCash =>
      _ar ? 'صافي حركة النقد' : 'Net cash movement';
  static String get posShiftCloseDrawer => _ar ? 'تقفيل الدرج' : 'Close drawer';
  static String get posShiftCloseTitle =>
      _ar ? 'تقفيل الوردية والدرج' : 'Close shift & drawer';
  static String get posShiftCloseSubtitle => _ar
      ? 'عدّ النقد الفعلي في الدرج وأدخل المبلغ لإقفال الوردية.'
      : 'Count the actual drawer cash and enter it to close the shift.';
  static String get posShiftCountPrompt =>
      _ar ? 'النقد المعدود' : 'Counted cash';
  static String get posShiftCountHint => _ar
      ? 'أدخل المبلغ الفعلي الموجود في الدرج.'
      : 'Enter the actual cash in the drawer.';
  static String get posShiftCloseNote => _ar ? 'ملاحظة الإقفال' : 'Close note';
  static String get posShiftCloseNoteHint => _ar
      ? 'اختياري: اشرح أي فرق في الدرج.'
      : 'Optional: explain any drawer difference.';
  static String get posShiftConfirmClose =>
      _ar ? 'تأكيد التقفيل' : 'Confirm close';
  static String get posShiftClosing => _ar ? 'جارٍ التقفيل...' : 'Closing...';
  static String get posShiftVarianceHint => _ar
      ? 'أدخل النقد المعدود لعرض الفرق.'
      : 'Enter the counted cash to see the variance.';
  static String get posShiftVarianceShort =>
      _ar ? 'يوجد عجز في الدرج.' : 'The drawer is short.';
  static String get posShiftVarianceOver =>
      _ar ? 'يوجد زيادة في الدرج.' : 'The drawer is over.';
  static String get posShiftVarianceBalanced => _ar
      ? 'الدرج مطابق للنقد المتوقع.'
      : 'The drawer matches the expected cash.';
  static String get posShiftRequiredMessage => _ar
      ? 'افتح وردية الكاشير أولًا لإتمام البيع.'
      : 'Open a cashier shift before checkout.';
  static String get posShiftPermissionDenied => _ar
      ? 'ليست لديك صلاحية إدارة ورديات الكاشير.'
      : 'You do not have permission to manage cashier shifts.';
  static String get posShiftNotFound =>
      _ar ? 'وردية الكاشير غير موجودة.' : 'The cashier shift was not found.';
  static String get posShiftAlreadyClosed =>
      _ar ? 'الوردية مقفلة بالفعل.' : 'The shift is already closed.';
  static String get posShiftInsufficientDrawerCash => _ar
      ? 'لا يمكن سحب نقد أكثر من المتاح في الدرج.'
      : 'You cannot withdraw more cash than the drawer holds.';
  static String get posShiftInvalid => _ar
      ? 'تحقق من بيانات الوردية وحاول مرة أخرى.'
      : 'Check the shift details and try again.';
  static String get posShiftFailed =>
      _ar ? 'تعذر إكمال عملية الوردية.' : 'The shift operation failed.';
  static String get posShiftLoadFailed =>
      _ar ? 'تعذر تحميل حالة الوردية.' : 'Could not load the shift.';
  static String get posShiftOpenTitle =>
      _ar ? 'فتح وردية جديدة' : 'Open a new shift';
  static String get posShiftOpenSubtitle => _ar
      ? 'أدخل رصيد النقد الافتتاحي في الدرج ثم ابدأ البيع.'
      : 'Enter the drawer opening cash, then start selling.';
  static String get posShiftOpeningFloatHint => '0.00';
  static String get posShiftOpenConfirm => _ar ? 'فتح الوردية' : 'Open shift';
  static String get posShiftOpening => _ar ? 'جارٍ الفتح...' : 'Opening...';
  static String get posShiftNote => _ar ? 'ملاحظة' : 'Note';
  static String get posShiftOpenNoteHint => _ar
      ? 'اختياري: رقم الدرج أو ملاحظة بداية اليوم.'
      : 'Optional: drawer number or start-of-day note.';
  static String get posShiftCashier => _ar ? 'صاحب الوردية' : 'Shift cashier';
  static String get posShiftCashierSelf =>
      _ar ? 'أنت (الموظف الحالي)' : 'Yourself (current staff)';
  static String get posShiftCashierLoading =>
      _ar ? 'جارٍ تحميل موظفي الفرع...' : 'Loading the branch staff...';
  static String get posShiftCashierLoadFailed => _ar
      ? 'تعذر تحميل موظفي الفرع، وستُفتح الوردية باسمك.'
      : 'Could not load the branch staff; the shift will open in your name.';
  static String get posShiftOpenedToast =>
      _ar ? 'تم فتح وردية الكاشير.' : 'Cashier shift opened.';
  static String get posShiftAlreadyOpenToast => _ar
      ? 'توجد وردية مفتوحة بالفعل لهذا الفرع.'
      : 'A shift is already open for this branch.';
  static String get posShiftMovementSaved =>
      _ar ? 'تم تسجيل الحركة النقدية.' : 'Cash movement recorded.';
  static String get posShiftClosedToast =>
      _ar ? 'تم تقفيل الوردية.' : 'Shift closed.';
  static String get posShiftHistory => _ar ? 'ورديات سابقة' : 'Shift history';
  static String get posShiftHistoryEmpty =>
      _ar ? 'لا توجد ورديات مقفلة بعد.' : 'No closed shifts yet.';
  static String get posShiftHistoryEmptyHint => _ar
      ? 'ستظهر الورديات هنا بعد تقفيل أول درج.'
      : 'Shifts appear here after the first drawer close.';
  static String get posShiftHistoryLoadFailed =>
      _ar ? 'تعذر تحميل سجل الورديات.' : 'Could not load the shift history.';
  static String get posShiftLoadMore => _ar ? 'تحميل المزيد' : 'Load more';
  static String get posShiftReport => _ar ? 'تقرير الوردية' : 'Shift report';
  static String get posShiftReportZ => _ar ? 'تقرير Z' : 'Z report';
  static String get posShiftStatusOpen => _ar ? 'مفتوحة' : 'Open';
  static String get posShiftStatusClosed => _ar ? 'مقفلة' : 'Closed';
  static String get posShiftNoActive => _ar
      ? 'لا توجد وردية مفتوحة. افتح الدرج لبدء البيع.'
      : 'No shift is open. Open the drawer to start selling.';
  static String get posShiftCashDrawer => _ar ? 'درج النقد' : 'Cash drawer';
  static String get posShiftFrom => _ar ? 'من' : 'From';
  static String get posShiftTo => _ar ? 'إلى' : 'To';
  static String get posShiftTotal => _ar ? 'الإجمالي' : 'Total';
  static String get posShiftDifference =>
      _ar ? 'الفرق في الدرج' : 'Drawer variance';
  static String get posShiftOpenAction => _ar ? 'فتح الدرج' : 'Open drawer';
  static String get posShiftOpenHint => _ar
      ? 'ابدأ الوردية برصيد الدرج الافتتاحي.'
      : 'Start the shift with the drawer float.';
  static String get posShiftDetails => _ar ? 'تفاصيل الوردية' : 'Shift details';
  static String get posShiftShowHistory =>
      _ar ? 'عرض الورديات السابقة' : 'View shift history';

  // ---------- Brand panel ----------
  static String get brandTitle => _ar
      ? 'نظام إدارة متكامل للمقاهي والمطاعم'
      : 'A complete management system for cafes and restaurants';
  static String get brandDescription => _ar
      ? 'تابع الطلبات والمخزون والعملاء والموظفين والتقارير من لوحة تحكم واحدة بتصميم احترافي وسريع الاستجابة.'
      : 'Track orders, inventory, customers and staff from a single professional dashboard that adapts to every screen.';
  static String get add => _ar ? 'إضافة' : 'Add';
  static String get addBanner => _ar ? 'إضافة بانر' : 'Add banner';
  static String get addBranch => _ar ? 'إضافة فرع' : 'Add branch';
  static String get addBundle => _ar ? 'إضافة باقة' : 'Add bundle';
  static String get addDeliveryZone =>
      _ar ? 'إضافة منطقة توصيل' : 'Add delivery zone';
  static String get addImage => _ar ? 'إضافة صورة' : 'Add image';
  static String get addZone => _ar ? 'إضافة منطقة' : 'Add zone';
  static String get adjustments => _ar ? 'التعديلات' : 'Adjustments';
  static String get allergens => _ar ? 'مسببات الحساسية' : 'Allergens';
  static String get allStatuses => _ar ? 'كل الحالات' : 'All statuses';
  static String get applyToAllImages =>
      _ar ? 'تطبيق على كل الصور' : 'Apply to all images';
  static String get applyToAllImagesConfirm => _ar
      ? 'هل تريد تطبيق هذه التعديلات على كل الصور؟'
      : 'Apply these changes to every image?';
  static String get applyToThisImage =>
      _ar ? 'تطبيق على هذه الصورة' : 'Apply to this image';
  static String get beforeAfter => _ar ? 'قبل وبعد' : 'Before and after';
  static String get vip => 'VIP';
  static String get blacklist => _ar ? 'قائمة الحظر' : 'Blacklist';
  static String get adminNotes => _ar ? 'ملاحظات الإدارة' : 'Admin notes';
  static String get registeredAt => _ar ? 'تاريخ التسجيل' : 'Registered at';
  static String get customerAddressesLabel =>
      _ar ? 'عناوين العميل' : 'Customer addresses';
  static String get customerOrdersLabel =>
      _ar ? 'طلبات العميل' : 'Customer orders';
  static String get customerSubscriptionsLabel =>
      _ar ? 'اشتراكات العميل' : 'Customer subscriptions';
  static String get customerLoyaltyLabel =>
      _ar ? 'ولاء العميل' : 'Customer loyalty';
  static String get customerNoLoyaltyTransactions => _ar
      ? 'لا توجد حركات ولاء لهذا العميل بعد'
      : 'No loyalty activity for this customer yet';
  static String get customerActiveSubscriptions =>
      _ar ? 'اشتراكات نشطة' : 'Active subscriptions';
  static String get customerRemainingCups => _ar ? 'المتبقي' : 'Remaining';
  static String get branchAddress => _ar ? 'عنوان الفرع' : 'Branch address';
  static String get mapPlaceSearchTitle =>
      _ar ? 'ابحث عن مكان' : 'Find a place';
  static String get mapPlaceSearchHint =>
      _ar ? 'اكتب اسم المكان أو العنوان' : 'Type a place name or address';
  static String get mapPlaceSearchAction => _ar ? 'بحث' : 'Search';
  static String get mapPlaceSearchHelp => _ar
      ? 'اكتب المكان واضغط بحث، ثم اختر نتيجة لوضع العلامة على الخريطة.'
      : 'Enter a place and press Search, then choose a result to place the marker.';
  static String get mapPlaceSearchPolygonHelp => _ar
      ? 'ابحث عن المكان لتوسيط الخريطة عليه، ثم اضغط عليها لإضافة نقطة للمنطقة.'
      : 'Search to center the map on a place, then tap the map to add a zone point.';
  static String get mapPlaceSearchEmptyQuery =>
      _ar ? 'اكتب اسم المكان أولًا.' : 'Enter a place name first.';
  static String get mapPlaceSearchNoResults =>
      _ar ? 'لم نعثر على مكان بهذا الاسم.' : 'No places found for this search.';
  static String get mapPlaceSearchFailed => _ar
      ? 'تعذر البحث عن المكان. تحقق من الاتصال وحاول مجددًا.'
      : 'Could not search for that place. Check your connection and try again.';
  static String get branchCode => _ar ? 'رمز الفرع' : 'Branch code';
  static String get branchDeliveryDescription =>
      _ar ? 'إعدادات توصيل الفرع' : 'Branch delivery settings';
  static String get branchLabel => _ar ? 'الفرع' : 'Branch';
  static String get branchLocationNeeded => _ar
      ? 'حدد موقع الفرع على الخريطة.'
      : 'Set the branch location on the map.';
  static String get branchLocationUnavailable => _ar
      ? 'تعذر تحديد موقع الفرع.'
      : 'The branch location could not be determined.';
  static String get branchNeedsCode =>
      _ar ? 'أدخل كود الفرع.' : 'Enter a branch code.';
  static String get branchNeedsName =>
      _ar ? 'أدخل اسم الفرع.' : 'Enter a branch name.';
  static String get branchPhone => _ar ? 'هاتف الفرع' : 'Branch phone';
  static String get branchesDescription => _ar
      ? 'أنشئ الفروع وتحكم في مواقعها وساعات العمل والتوصيل والتسعير من مكان واحد.'
      : 'Create branches and control their locations, opening hours, delivery coverage and pricing from one place.';
  static String get branchesReadOnly => _ar
      ? 'لديك صلاحية العرض فقط، ولا يمكنك تعديل الفروع.'
      : 'You have view-only access and cannot change branches.';
  static String get branchesFilterAll => _ar ? 'كل الفروع' : 'All branches';
  static String get branchesFilterNeedsSetup =>
      _ar ? 'تحتاج إعداد' : 'Needs setup';
  static String get branchesFilterLabel =>
      _ar ? 'تصفية الفروع' : 'Filter branches';
  static String get branchesTableBranch => _ar ? 'الفرع' : 'Branch';
  static String get branchesTableContact => _ar ? 'التواصل' : 'Contact';
  static String get branchesTableOperations => _ar ? 'العمليات' : 'Operations';
  static String get branchesTableCoverage => _ar ? 'التغطية' : 'Coverage';
  static String get branchesTableStatus => _ar ? 'الحالة' : 'Status';
  static String get branchesMetricTotal =>
      _ar ? 'إجمالي الفروع' : 'Total branches';
  static String get branchesMetricOrders =>
      _ar ? 'طلبات آخر ٣٠ يومًا' : 'Orders in the last 30 days';
  static String get branchesMetricZones =>
      _ar ? 'مناطق التوصيل النشطة' : 'Active delivery zones';
  static String get branchesMetricsFailed => _ar
      ? 'تعذّر تحميل مؤشرات الفروع، والأرقام المعروضة من آخر تحميل ناجح.'
      : 'Branch metrics could not be loaded; the numbers shown are from the last good load.';
  static String get branchesNoMatches => _ar
      ? 'لا توجد فروع مطابقة للبحث أو الفلتر.'
      : 'No branches match the search or filter.';
  static String get branchesNoMatchesHint => _ar
      ? 'جرّب اسمًا أو كودًا آخر، أو امسح الفلاتر.'
      : 'Try another name or code, or clear the filters.';
  static String get branchesEmptyHint => _ar
      ? 'أضف أول فرع لتظهر هنا مؤشراته التشغيلية.'
      : 'Add your first branch to see its operational numbers here.';
  static String get branchesNoOrders =>
      _ar ? 'لا توجد طلبات بعد' : 'No orders yet';
  static String get branchesMissingLocation =>
      _ar ? 'الموقع ناقص' : 'Missing location';
  static String get branchesNoCoverage => _ar ? 'لا توجد تغطية' : 'No coverage';
  static String get branchesNoPhone => _ar ? 'لا يوجد هاتف' : 'No phone';
  static String get branchesHoursNotSet =>
      _ar ? 'ساعات العمل غير محددة' : 'Hours not set';
  static String get branchesStaff => _ar ? 'الموظفون' : 'Staff';
  static String get branchesZones => _ar ? 'مناطق التوصيل' : 'Delivery zones';
  static String get branchesOrdersShort => _ar ? 'طلب' : 'orders';
  static String get branchesStaffShort => _ar ? 'موظف' : 'staff';
  static String get branchesZonesShort => _ar ? 'منطقة' : 'zones';
  static String get branchesMetricActive =>
      _ar ? 'الفروع النشطة' : 'Active branches';
  static String get branchesMetricOrdersCaption =>
      _ar ? 'بدون الطلبات الملغاة' : 'Excluding cancelled orders';
  static String get branchesMetricZonesCaption =>
      _ar ? 'مرتبطة بالفروع النشطة' : 'Linked to active branches';
  static String get branchesNeedsSetupTitle =>
      _ar ? 'فروع تحتاج إعداد' : 'Branches needing setup';
  static String get branchesNeedsSetupHint => _ar
      ? 'أكمل موقع الفرع أو اربطه بمنطقة توصيل ليستقبل الطلبات.'
      : 'Set the branch location or link a delivery zone so it can receive orders.';
  static String get branchesSetupAction =>
      _ar ? 'عرض الفروع' : 'Review branches';
  static String get branchesLastOrder => _ar ? 'آخر طلب' : 'Last order';
  static String get branchesMenuTooltip =>
      _ar ? 'إجراءات الفرع' : 'Branch actions';
  static String get branchesImageAction =>
      _ar ? 'صورة الفرع' : 'Branch picture';
  static String get branchActivate => _ar ? 'تفعيل الفرع' : 'Activate branch';
  static String get branchDeactivate =>
      _ar ? 'إيقاف الفرع' : 'Deactivate branch';
  static String get branchDeactivateTitle =>
      _ar ? 'إيقاف الفرع' : 'Deactivate branch';
  static String get branchDeleteTitle => _ar ? 'حذف الفرع' : 'Delete branch';
  static String get branchClearLocation =>
      _ar ? 'إزالة الموقع' : 'Clear location';
  static String get branchLocation =>
      _ar ? 'الموقع على الخريطة' : 'Location on the map';
  static String get branchHoursHint =>
      _ar ? 'مثال: 09:00' : 'For example: 09:00';
  static String get branchCreated =>
      _ar ? 'تم إنشاء الفرع.' : 'The branch was created.';
  static String get branchUpdated =>
      _ar ? 'تم تحديث الفرع.' : 'The branch was updated.';
  static String get branchDeleted =>
      _ar ? 'تم حذف الفرع.' : 'The branch was deleted.';
  static String get branchActivated =>
      _ar ? 'تم تفعيل الفرع.' : 'The branch is now active.';
  static String get branchDeactivated =>
      _ar ? 'تم إيقاف الفرع.' : 'The branch is now inactive.';
  static String get branchSaveFailed => _ar
      ? 'تعذر حفظ الفرع. حاول مرة أخرى.'
      : 'The branch could not be saved. Please try again.';
  static String get branchSaveDuplicateCode => _ar
      ? 'كود الفرع مستخدم بالفعل. اختر كودًا آخر.'
      : 'That branch code is already in use. Choose another one.';
  static String get branchSaveInvalidCode => _ar
      ? 'رمز الفرع غير صالح. استخدم من ١ إلى ٢٤ خانة من الحروف الإنجليزية أو الأرقام أو - أو _.'
      : 'Invalid branch code. Use 1–24 English letters, numbers, hyphens or underscores.';
  static String get branchNeedsAddress =>
      _ar ? 'أدخل عنوان الفرع.' : 'Enter the branch address.';
  static String get branchInvalidHours => _ar
      ? 'حدد ساعتي الفتح والإغلاق معًا، على أن تسبق الفتح الإغلاق.'
      : 'Set both opening and closing times, with opening before closing.';
  static String get branchInvalidLocation => _ar
      ? 'أدخل خط عرض وخط طول صحيحين، أو اتركهما فارغين.'
      : 'Enter a valid latitude and longitude, or leave both empty.';
  static String get branchInvalidVatNumber => _ar
      ? 'الرقم الضريبي يجب أن يكون ١٥ رقمًا يبدأ وينتهي بالرقم ٣.'
      : 'The VAT number must be 15 digits starting and ending with 3.';
  static String get branchInvalidLegalName => _ar
      ? 'اسم البائع القانوني طويل جدًا (الحد ٢٠٠ حرف).'
      : 'The legal seller name is too long (200 characters max).';
  static String get branchTaxInvoiceSection =>
      _ar ? 'بيانات الفاتورة الضريبية' : 'Tax invoice details';
  static String get branchLegalName =>
      _ar ? 'الاسم القانوني للبائع' : 'Legal seller name';
  static String get branchVatNumber =>
      _ar ? 'الرقم الضريبي (VAT)' : 'VAT number';
  static String get branchTaxInvoiceHint => _ar
      ? 'تُطبع هذه البيانات على فاتورة الزكاة والدخل ورمز QR. اتركها فارغة إن لم تكن متاحة بعد.'
      : 'These details appear on the ZATCA tax invoice and its QR code. Leave them empty if not available yet.';
  static String get branchNoBrand => _ar
      ? 'لا توجد علامة تجارية مرتبطة بالنظام.'
      : 'No brand is configured for this store.';
  static String get branchNotFound => _ar
      ? 'الفرع غير موجود. حدّث الصفحة وحاول مرة أخرى.'
      : 'The branch no longer exists. Refresh the page and try again.';
  static String get branchPermissionDenied => _ar
      ? 'ليس لديك صلاحية لتعديل الفروع.'
      : 'You do not have permission to change branches.';
  static String get branchHasOrders => _ar
      ? 'لا يمكن حذف فرع له طلبات. أوقفه بدلًا من حذفه.'
      : 'A branch with orders cannot be deleted. Deactivate it instead.';
  static String get branchHasUsage => _ar
      ? 'لا يمكن حذف فرع له سجل استخدام اشتراكات. أوقفه بدلًا من حذفه.'
      : 'A branch with subscription usage cannot be deleted. Deactivate it instead.';
  static String get branchHasStaff => _ar
      ? 'لا يمكن حذف فرع مسند إليه موظفون. انقل الموظفين أولًا.'
      : 'A branch with assigned staff cannot be deleted. Move the staff first.';
  static String get branchLastActive => _ar
      ? 'لا يمكن إيقاف أو حذف آخر فرع نشط.'
      : 'The last active branch cannot be deactivated or deleted.';
  static String get branchInUse => _ar
      ? 'الفرع مرتبط ببيانات تشغيلية ولا يمكن حذفه.'
      : 'The branch is linked to operational data and cannot be deleted.';
  static String get branchInvalidImageUrl => _ar
      ? 'رابط الصورة يجب أن يبدأ بـ http أو https.'
      : 'The image URL must start with http or https.';
  static String get branchMutationFailed => _ar
      ? 'تعذر تنفيذ العملية. حاول مرة أخرى.'
      : 'The action could not be completed. Please try again.';
  static String get brightness => _ar ? 'السطوع' : 'Brightness';
  static String get calories => _ar ? 'السعرات الحرارية' : 'Calories';
  static String get cartDetailsTitle => _ar ? 'تفاصيل السلة' : 'Cart details';
  static String get cartStatusAbandoned => _ar ? 'سلة متروكة' : 'Abandoned';
  static String get cartStatusActive => _ar ? 'سلة نشطة' : 'Active';
  static String get centerLatitude => _ar ? 'خط عرض المركز' : 'Center latitude';
  static String get centerLongitude =>
      _ar ? 'خط طول المركز' : 'Center longitude';
  static String get changePaymentStatus =>
      _ar ? 'تغيير حالة الدفع' : 'Change payment status';
  static String get changeStatus =>
      _ar ? 'تغيير حالة الطلب' : 'Change order status';
  static String get clearFilters => _ar ? 'مسح عوامل التصفية' : 'Clear filters';
  static String get clearSelection => _ar ? 'مسح التحديد' : 'Clear selection';
  static String get close => _ar ? 'إغلاق' : 'Close';
  static String get closesAt => _ar ? 'وقت الإغلاق' : 'Closes at';
  static String get contrast => _ar ? 'التباين' : 'Contrast';
  static String get couldNotSaveProduct => _ar
      ? 'تعذر حفظ المنتج. حاول مرة أخرى.'
      : 'The product could not be saved. Please try again.';
  static String get createdCategories =>
      _ar ? 'التصنيفات المُنشأة' : 'Categories created';
  static String get createdProducts =>
      _ar ? 'المنتجات المُنشأة' : 'Products created';
  static String get customerInfoTitle =>
      _ar ? 'بيانات العميل' : 'Customer details';
  static String get deleteImage => _ar ? 'حذف الصورة' : 'Delete image';
  static String get deleteImageConfirm =>
      _ar ? 'هل تريد حذف هذه الصورة؟' : 'Delete this image?';
  static String get deleteSelectedProducts =>
      _ar ? 'حذف المنتجات المحددة' : 'Delete selected products';
  static String get deliveryDistance => _ar ? 'المسافة' : 'Distance';
  static String get deliveryFee => _ar ? 'رسوم التوصيل' : 'Delivery fee';
  static String get deliveryFeeAmount =>
      _ar ? 'قيمة رسوم التوصيل' : 'Delivery fee amount';
  static String get deliveryFeeMethod =>
      _ar ? 'طريقة حساب رسوم التوصيل' : 'Delivery fee method';
  static String get deliveryFeePerKm =>
      _ar ? 'رسوم التوصيل لكل كيلومتر' : 'Delivery fee per kilometer';
  static String get deliveryLocation =>
      _ar ? 'موقع التوصيل' : 'Delivery location';
  static String get deliveryRadiusKm =>
      _ar ? 'نطاق التوصيل (كم)' : 'Delivery radius (km)';
  static String get directDistanceFeeHint => _ar
      ? 'تُحسب الرسوم حسب المسافة المباشرة بين الفرع وعنوان التوصيل.'
      : 'The fee is based on the direct distance between the branch and the delivery address.';
  static String get discount => _ar ? 'الخصم' : 'Discount';
  static String get discountEndDate =>
      _ar ? 'تاريخ انتهاء الخصم' : 'Discount end date';
  static String get discountPercentage =>
      _ar ? 'نسبة الخصم' : 'Discount percentage';
  static String get discountStartDate =>
      _ar ? 'تاريخ بدء الخصم' : 'Discount start date';
  static String get discountStatusActive => _ar ? 'ساري' : 'Active';
  static String get discountStatusExpired => _ar ? 'منتهي' : 'Expired';
  static String get discountStatusNotActive => _ar ? 'غير مفعّل' : 'Inactive';
  static String get discountStatusScheduled => _ar ? 'مجدول' : 'Scheduled';
  static String get downloadSampleFile =>
      _ar ? 'تنزيل ملف نموذجي' : 'Download sample file';
  static String get downloadSampleFileHint => _ar
      ? 'نزّل الملف النموذجي واملأه ثم ارفعه مرة أخرى.'
      : 'Download the sample file, fill it in, then upload it again.';
  static String get editBanner => _ar ? 'تعديل البانر' : 'Edit banner';
  static String get editBranch => _ar ? 'تعديل الفرع' : 'Edit branch';
  static String get editBranchLocation =>
      _ar ? 'تعديل موقع الفرع' : 'Edit branch location';
  static String get editBundle => _ar ? 'تعديل الباقة' : 'Edit bundle';
  static String get editImage => _ar ? 'تعديل الصورة' : 'Edit image';
  static String get editZone => _ar ? 'تعديل المنطقة' : 'Edit zone';
  static String get estimatedDelivery =>
      _ar ? 'وقت التوصيل المتوقع' : 'Estimated delivery';
  static String get estimatedDeliveryMinutes =>
      _ar ? 'وقت التوصيل المتوقع (دقيقة)' : 'Estimated delivery (minutes)';
  static String get exportExcel => _ar ? 'تصدير Excel' : 'Export Excel';
  static String get exporting => _ar ? 'جارٍ التصدير' : 'Exporting';
  static String get exportSuccess =>
      _ar ? 'تم التصدير بنجاح' : 'Exported successfully';
  static String get exposure => _ar ? 'التعريض' : 'Exposure';
  static String get failedProducts =>
      _ar ? 'منتجات فشل حفظها' : 'Products that failed to save';
  static String get feePerKilometer =>
      _ar ? 'الرسوم لكل كيلومتر' : 'Fee per kilometer';
  static String get filters => _ar ? 'عوامل التصفية' : 'Filters';
  static String get filterAction => _ar ? 'تصفية' : 'Filter';
  static String get fixedDeliveryFee =>
      _ar ? 'رسوم توصيل ثابتة' : 'Fixed delivery fee';
  static String get flipHorizontal => _ar ? 'قلب أفقي' : 'Flip horizontally';
  static String get flipVertical => _ar ? 'قلب رأسي' : 'Flip vertically';
  static String get freeDelivery => _ar ? 'توصيل مجاني' : 'Free delivery';
  static String get freeDeliveryMinimum =>
      _ar ? 'الحد الأدنى للتوصيل المجاني' : 'Minimum for free delivery';
  static String get fulfillmentDelivery => _ar ? 'توصيل' : 'Delivery';
  static String get fulfillmentDineIn => _ar ? 'داخل الفرع' : 'Dine in';
  static String get fulfillmentFilter => _ar ? 'نوع الطلب' : 'Order type';
  static String get fulfillmentInfoTitle =>
      _ar ? 'طريقة الاستلام' : 'Fulfillment';
  static String get fulfillmentPickup => _ar ? 'استلام من الفرع' : 'Pickup';
  static String get grandTotal => _ar ? 'الإجمالي النهائي' : 'Grand total';
  static String get highlights => _ar ? 'أبرز المزايا' : 'Highlights';
  static String get hours => _ar ? 'الساعات' : 'Hours';
  static String get imageActionFailed => _ar
      ? 'تعذر تنفيذ العملية على الصورة. حاول مرة أخرى.'
      : 'The image action failed. Please try again.';
  static String get imageActionForbidden => _ar
      ? 'ليست لديك صلاحية تعديل الصورة.'
      : 'You do not have permission to change the image.';
  static String get imageAlignment => _ar ? 'محاذاة الصورة' : 'Image alignment';
  static String get imageCouldNotBeOpened =>
      _ar ? 'تعذر فتح الصورة.' : 'The image could not be opened.';
  static String get imageCouldNotBeSaved =>
      _ar ? 'تعذر حفظ الصورة.' : 'The image could not be saved.';
  static String get imageFit => _ar ? 'طريقة ملء الصورة' : 'Image fit';
  static String get imageScope => _ar ? 'نطاق التعديل' : 'Image scope';
  static String get imageSettings => _ar ? 'إعدادات الصورة' : 'Image settings';
  static String get imageSettingsMissing =>
      _ar ? 'إعدادات الصورة غير متاحة.' : 'Image settings are unavailable.';
  static String get imageSource => _ar ? 'مصدر الصورة' : 'Image source';
  static String get importExcel => _ar ? 'استيراد Excel' : 'Import Excel';
  static String get importing => _ar ? 'جارٍ الاستيراد' : 'Importing';
  static String get importSummary => _ar ? 'ملخص الاستيراد' : 'Import summary';
  static String get intensity => _ar ? 'الشدة' : 'Intensity';
  static String get invalidDeliveryZoneFields =>
      _ar ? 'تحقق من بيانات منطقة التوصيل.' : 'Check the delivery zone fields.';
  static String get invalidDiscountPercentage =>
      _ar ? 'نسبة الخصم غير صالحة.' : 'Enter a valid discount percentage.';
  static String get invalidDiscountRange => _ar
      ? 'تاريخ نهاية الخصم يجب أن يكون بعد تاريخ البداية.'
      : 'The discount end date must be after the start date.';
  static String get invalidExcelFile => _ar
      ? 'الملف المحدد غير صالح. استخدم ملف Excel النموذجي.'
      : 'The selected file is invalid. Use the Excel sample file.';
  static String get invalidPerKmFee =>
      _ar ? 'رسوم الكيلومتر غير صالحة.' : 'Enter a valid fee per kilometer.';
  static String get invalidPrepTime =>
      _ar ? 'وقت التحضير غير صالح.' : 'Enter a valid preparation time.';
  static String get invalidRows =>
      _ar ? 'صفوف تحتوي على أخطاء' : 'Rows with errors';
  static String get itemsTitle => _ar ? 'العناصر' : 'Items';
  static String get locationPermissionDenied => _ar
      ? 'تم رفض إذن الوصول إلى الموقع. فعّله من إعدادات المتصفح أو الجهاز.'
      : 'Location permission was denied. Enable it in the browser or device settings.';
  static String get manageBranchPricing =>
      _ar ? 'إدارة تسعير الفروع' : 'Manage branch pricing';
  static String get deliveryCenter => _ar ? 'مركز التوصيل' : 'Delivery center';
  static String get deliveryCenterDescription => _ar
      ? 'تابع طلبات التوصيل، عيّن المندوبين، وحدّث تقدم التسليم.'
      : 'Review delivery orders, assign representatives and update handoff progress.';
  static String get deliveryOrdersTab => _ar ? 'الطلبات' : 'Orders';
  static String get deliveryRepresentativesTab =>
      _ar ? 'المندوبون' : 'Representatives';
  static String get deliverySettings => _ar ? 'الإعدادات' : 'Settings';
  static String get deliveryAssignmentTiming =>
      _ar ? 'موعد التعيين' : 'Assignment timing';
  static String get deliveryAssignmentPolicyDescription => _ar
      ? 'اختر متى يبدأ التعيين التلقائي. إذا تعدد المندوبون المؤهلون، يبقى الطلب في قائمة الانتظار لاختيار الموظف.'
      : 'Choose when automatic assignment runs. If several representatives qualify, the order stays in the queue for staff selection.';
  static String get deliveryPolicyOnAccept =>
      _ar ? 'عند قبول الطلب' : 'When accepted';
  static String get deliveryPolicyOnPreparation =>
      _ar ? 'عند بدء التحضير' : 'When preparation starts';
  static String get deliveryPolicyOnReady =>
      _ar ? 'عند الجاهزية للاستلام' : 'When ready for pickup';
  static String get deliveryPolicyManual =>
      _ar ? 'تعيين يدوي فقط' : 'Manual assignment only';
  static String get deliveryUnassigned =>
      _ar ? 'طلبات بانتظار التعيين' : 'Awaiting assignment';
  static String get deliveryAssigned =>
      _ar ? 'الطلبات المعيّنة' : 'Assigned deliveries';
  static String get deliveryActive =>
      _ar ? 'توصيلات نشطة' : 'Active deliveries';
  static String get deliveryDelivered => _ar ? 'تم التسليم' : 'Delivered';
  static String get deliveryFailed =>
      _ar ? 'تعذر التسليم' : 'Failed deliveries';
  static String get deliveryAssignmentHistory =>
      _ar ? 'التعيينات السابقة' : 'Previously assigned';
  static String get deliveryQueueEmpty => _ar
      ? 'لا توجد طلبات توصيل بانتظار التعيين.'
      : 'No delivery orders are waiting for assignment.';
  static String get deliveryAssignedEmpty =>
      _ar ? 'لا توجد توصيلات معيّنة.' : 'No assigned deliveries yet.';
  static String get deliveryNoRepresentatives =>
      _ar ? 'لا يوجد مندوبون مسجلون.' : 'No representatives are configured.';
  static String get deliveryLoadFailed =>
      _ar ? 'تعذر تحميل مركز التوصيل.' : 'Could not load the delivery center.';
  static String get deliveryActionFailed => _ar
      ? 'تعذر تنفيذ الإجراء. حدّث البيانات وحاول مجددًا.'
      : 'The action failed. Refresh and try again.';
  static String get deliveryNoEligible => _ar
      ? 'لا يوجد مندوب متاح ومؤهل لهذا الفرع.'
      : 'No available, eligible representative for this branch.';
  static String get deliveryNoStaffCandidates => _ar
      ? 'لا يوجد موظفون نشطون بصلاحية لهذا الفرع.'
      : 'No active, branch-authorized staff are available.';
  static String get deliveryNoRepresentative =>
      _ar ? 'غير معيّن' : 'Unassigned';
  static String get addRepresentative =>
      _ar ? 'إضافة مندوب' : 'Add representative';
  static String get editRepresentative =>
      _ar ? 'تعديل المندوب' : 'Edit representative';
  static String get deliveryStaff =>
      _ar ? 'الموظف والفرع' : 'Staff member and branch';
  static String get deliveryAvailability => _ar ? 'التوفر' : 'Availability';
  static String get deliveryStatus => _ar ? 'حالة التوصيل' : 'Delivery status';
  static String get deliveryStatusAssigned => _ar ? 'تم التعيين' : 'Assigned';
  static String get deliveryStatusPickedUp => _ar ? 'تم الاستلام' : 'Picked up';
  static String get deliveryStatusOutForDelivery =>
      _ar ? 'في الطريق' : 'Out for delivery';
  static String get deliveryStatusDelivered => _ar ? 'تم التسليم' : 'Delivered';
  static String get deliveryStatusFailed => _ar ? 'تعذر التسليم' : 'Failed';
  static String get deliveryStatusCustomerUnavailable =>
      _ar ? 'العميل غير متاح' : 'Customer unavailable';
  static String get deliveryStatusCustomerRefused =>
      _ar ? 'العميل رفض الاستلام' : 'Customer refused delivery';
  static String get deliveryStatusInvalidAddress =>
      _ar ? 'العنوان غير صحيح' : 'Invalid address';
  static String get deliveryStatusReturningToBranch =>
      _ar ? 'إرجاع إلى الفرع' : 'Return to branch';
  static String get deliveryStatusReturnedToBranch =>
      _ar ? 'تم استلام المرتجع بالفرع' : 'Return received at branch';
  static String get deliveryCashCollection =>
      _ar ? 'تحصيل المبلغ النقدي' : 'Cash collection';
  static String get deliveryCashCollected => _ar ? 'تم التحصيل' : 'Collected';
  static String get deliveryCashShort =>
      _ar ? 'تحصيل أقل من المتوقع' : 'Short collection';
  static String get deliveryCashOver =>
      _ar ? 'تحصيل أعلى من المتوقع' : 'Over collection';
  static String get deliveryCashExpected =>
      _ar ? 'المبلغ المتوقع' : 'Expected amount';
  static String get deliveryCashActual =>
      _ar ? 'المبلغ المستلم' : 'Actual collected amount';
  static String get deliveryCashDiscrepancyReason =>
      _ar ? 'سبب الفرق (مطلوب)' : 'Discrepancy reason (required)';
  static String get deliveryCashConfirm =>
      _ar ? 'تأكيد التحصيل' : 'Confirm collection';
  static String get deliveryCashConfirmRecorded => _ar
      ? 'تم تسجيل تأكيد التحصيل.'
      : 'Cash collection confirmation recorded.';
  static String get deliveryCashConfirmFailed =>
      _ar ? 'تعذر تسجيل التحصيل.' : 'Could not record collection.';
  static String get deliveryCashExplicitOnly => _ar
      ? 'لا يسجل إكمال الطلب دفعة. يجب تأكيد التحصيل صراحةً.'
      : 'Completing delivery does not record payment. Confirm collection explicitly.';
  static String get deliveryCapacity =>
      _ar ? 'الحد الأقصى للتوصيلات المتزامنة' : 'Maximum concurrent deliveries';
  static String get deliveryNotes => _ar ? 'ملاحظات' : 'Notes';
  static String get deliveryRepresentativeActive =>
      _ar ? 'مندوب نشط' : 'Active representative';
  static String get deliveryInactive => _ar ? 'غير نشط' : 'Inactive';
  static String get deliveryAvailable => _ar ? 'متاح' : 'Available';
  static String get deliveryBusy => _ar ? 'مشغول' : 'Busy';
  static String get deliveryOnDelivery => _ar ? 'في مهمة توصيل' : 'On delivery';
  static String get deliveryOffline => _ar ? 'غير متصل' : 'Offline';
  static String get deliveryOnBreak => _ar ? 'استراحة' : 'On break';
  static String deliveryWorkloadCount(int count, int capacity) => _ar
      ? '$count من $capacity طلبات نشطة'
      : '$count of $capacity active orders';
  static String deliveryPaymentSummary(
    String method,
    String status,
    String total,
  ) => _ar
      ? 'الدفع: $method · $status · $total ر.س'
      : 'Payment: $method · $status · SAR $total';
  static String get deliveryAssign =>
      _ar ? 'تعيين مندوب' : 'Assign representative';
  static String get deliveryReassign => _ar ? 'إعادة التعيين' : 'Reassign';
  static String get deliveryReassignmentReason =>
      _ar ? 'سبب إعادة التعيين' : 'Reason for reassignment';
  static String get deliveryConfirmPickup =>
      _ar ? 'تأكيد الاستلام' : 'Confirm pickup';
  static String get deliveryOutForDelivery =>
      _ar ? 'بدء التوصيل' : 'Start delivery';
  static String get deliveryMarkDelivered =>
      _ar ? 'تأكيد التسليم' : 'Mark delivered';
  static String get deliveryMarkFailed => _ar ? 'تعذر التسليم' : 'Mark failed';
  static String get manageDelivery => _ar ? 'إدارة التوصيل' : 'Manage delivery';
  static String get maxDeliveryFee =>
      _ar ? 'أقصى رسوم توصيل' : 'Maximum delivery fee';
  static String get minimumOrder => _ar ? 'الحد الأدنى للطلب' : 'Minimum order';
  static String get minutes => _ar ? 'دقائق' : 'minutes';
  static String get noAddresses => _ar ? 'لا توجد عناوين' : 'No addresses';
  static String get noBranchDeliveryZones => _ar
      ? 'لا توجد مناطق توصيل لهذا الفرع.'
      : 'No delivery zones for this branch.';
  static String get noBranchesFound =>
      _ar ? 'لا توجد فروع مطابقة.' : 'No matching branches.';
  static String get noCartsFound =>
      _ar ? 'لا توجد سلال مطابقة.' : 'No matching carts.';
  static String get noCartsYet => _ar ? 'لا توجد سلال بعد.' : 'No carts yet.';
  static String get noCartItems =>
      _ar ? 'لا توجد عناصر في هذه السلة.' : 'This cart has no items.';
  static String get noDeliveryAddress =>
      _ar ? 'لم يُحدَّد عنوان للتوصيل' : 'No delivery address was provided';
  static String get noImagesYet => _ar ? 'لا توجد صور بعد.' : 'No images yet.';
  static String get noOrders => _ar ? 'لا توجد طلبات' : 'No orders';
  static String get noOrdersForFilter => _ar
      ? 'لا توجد طلبات تطابق عوامل التصفية.'
      : 'No orders match the selected filters.';
  static String get noOrderItems =>
      _ar ? 'لا توجد عناصر في هذا الطلب.' : 'This order has no items.';
  static String get noPaymentsFound =>
      _ar ? 'لا توجد مدفوعات مطابقة.' : 'No matching payments.';
  static String get noPaymentsYet =>
      _ar ? 'لا توجد مدفوعات بعد.' : 'No payments yet.';
  static String get noProductsYet =>
      _ar ? 'لا توجد منتجات بعد.' : 'No products yet.';
  static String get noSubscriptions =>
      _ar ? 'لا توجد اشتراكات' : 'No subscriptions';
  static String get opensAt => _ar ? 'وقت الفتح' : 'Opens at';
  static String get orderCannotBeEdited =>
      _ar ? 'لا يمكن تعديل هذا الطلب.' : 'This order can no longer be edited.';
  static String get orderPlacedAt => _ar ? 'تاريخ الطلب' : 'Order date';
  static String get paidAt => _ar ? 'تاريخ الدفع' : 'Paid at';
  static String get refundedAt => _ar ? 'تاريخ الاسترداد' : 'Refunded at';
  static String get reference => _ar ? 'المرجع' : 'Reference';
  static String get paymentCard => _ar ? 'بطاقة' : 'Card';
  static String get paymentInfoTitle =>
      _ar ? 'الدفع والإجماليات' : 'Payment and totals';
  static String get paymentMethod => _ar ? 'طريقة الدفع' : 'Payment method';
  static String get paymentMethodCash => _ar ? 'نقدًا' : 'Cash';
  static String get paymentStatusAuthorized => _ar ? 'مصرّح بها' : 'Authorized';
  static String get paymentStatusFailed => _ar ? 'فشل الدفع' : 'Payment failed';
  static String get paymentStatusFilter =>
      _ar ? 'حالة الدفع' : 'Payment status';
  static String get paymentStatusLabelTitle =>
      _ar ? 'حالة الدفع' : 'Payment status';
  static String get paymentStatusPaid => _ar ? 'مدفوع' : 'Paid';
  static String get paymentStatusPending =>
      _ar ? 'الدفع قيد الانتظار' : 'Payment pending';
  static String get paymentStatusRefunded => _ar ? 'مسترد' : 'Refunded';
  static String get paymentStatusUnpaid => _ar ? 'غير مدفوع' : 'Unpaid';
  static String get paymentStatusVoided => _ar ? 'ملغاة' : 'Voided';
  static String get prepTime => _ar ? 'وقت التحضير' : 'Preparation time';
  static String get prepUnit =>
      _ar ? 'وحدة وقت التحضير' : 'Preparation time unit';
  static String get prepValue =>
      _ar ? 'قيمة وقت التحضير' : 'Preparation time value';
  static String get priceAfterDiscount =>
      _ar ? 'السعر بعد الخصم' : 'Price after discount';
  static String get primary => _ar ? 'أساسية' : 'Primary';
  static String get productImages => _ar ? 'صور المنتج' : 'Product images';
  static String get productNeedsCategory =>
      _ar ? 'اختر تصنيفًا للمنتج.' : 'Choose a category for the product.';
  static String get productNeedsName =>
      _ar ? 'أدخل اسم المنتج.' : 'Enter a product name.';
  static String get productWasAdded =>
      _ar ? 'تمت إضافة المنتج.' : 'The product was added.';
  static String get provider => _ar ? 'مزوّد الخدمة' : 'Provider';
  static String get published => _ar ? 'منشور' : 'Published';
  static String get quantity => _ar ? 'الكمية' : 'Quantity';
  static String get redo => _ar ? 'إعادة' : 'Redo';
  static String get removeItem => _ar ? 'إزالة العنصر' : 'Remove item';
  static String get removeItemConfirm => _ar
      ? 'هل تريد إزالة هذا العنصر من الطلب؟'
      : 'Remove this item from the order?';
  static String get removeItemUnavailable =>
      _ar ? 'لا يمكن إزالة هذا العنصر.' : 'This item cannot be removed.';
  static String get replaceImage => _ar ? 'استبدال الصورة' : 'Replace image';
  static String get resetImage => _ar ? 'إعادة ضبط الصورة' : 'Reset image';
  static String get retry => _ar ? 'إعادة المحاولة' : 'Retry';
  static String get rowsCount => _ar ? 'عدد الصفوف' : 'Rows';
  static String get saturation => _ar ? 'التشبع' : 'Saturation';
  static String get saveProductFirst =>
      _ar ? 'احفظ المنتج أولًا.' : 'Save the product first.';
  static String get savingImage =>
      _ar ? 'جارٍ حفظ الصورة...' : 'Saving the image...';
  static String get seconds => _ar ? 'ثوانٍ' : 'seconds';
  static String get selectProduct => _ar ? 'اختر منتجًا' : 'Select a product';
  static String get setPrimaryImage =>
      _ar ? 'تعيين كصورة أساسية' : 'Set as primary image';
  static String get shadows => _ar ? 'الظلال' : 'Shadows';
  static String get sharpness => _ar ? 'الحدّة' : 'Sharpness';
  static String get statusFilter => _ar ? 'حالة الطلب' : 'Order status';
  static String get subtotal => _ar ? 'المجموع الفرعي' : 'Subtotal';
  static String get tax => _ar ? 'الضريبة' : 'Tax';
  static String get undo => _ar ? 'تراجع' : 'Undo';
  static String get unknownCustomer =>
      _ar ? 'عميل غير معروف' : 'Unknown customer';
  static String get browserPreview =>
      _ar ? 'معاينة المتصفح' : 'Browser preview';
  static String get androidEmulator =>
      _ar ? 'محاكي أندرويد' : 'Android emulator';
  static String autoRenewAndBonus(bool autoRenew, String bonus) => _ar
      ? 'التجديد التلقائي: ${autoRenew ? 'نعم' : 'لا'}  •  المكافأة: $bonus'
      : 'Auto renew: ${autoRenew ? 'Yes' : 'No'}  •  Bonus: $bonus';
  static String get updatedAt => _ar ? 'آخر تحديث' : 'Last updated';
  static String get updatedCategories =>
      _ar ? 'التصنيفات المحدّثة' : 'Categories updated';
  static String get updatedProducts =>
      _ar ? 'المنتجات المحدّثة' : 'Products updated';
  static String get uploadFromDevice =>
      _ar ? 'رفع من الجهاز' : 'Upload from device';
  static String get uploadingImage =>
      _ar ? 'جارٍ رفع الصورة...' : 'Uploading the image...';
  static String get useGeneralDiscount =>
      _ar ? 'استخدام الخصم العام' : 'Use the general discount';
  static String get useImageLink =>
      _ar ? 'استخدام رابط صورة' : 'Use an image link';
  static String get useTotal => _ar ? 'استخدام الإجمالي' : 'Use total';
  static String get verifiedByServer =>
      _ar ? 'تم التحقق بواسطة الخادم' : 'Verified by the server';
  static String get warmth => _ar ? 'الدفء' : 'Warmth';
  static String get zoneClearPoints =>
      _ar ? 'مسح كل النقاط' : 'Clear all points';
  static String zoneCornersCount(int count) =>
      _ar ? 'عدد النقاط: $count' : 'Corners: $count';
  static String get zoneDeleteBody => _ar
      ? 'ستُفصل المنطقة عن هذا الفرع. تُحذف نهائيًا إذا لم يعد لها فرع آخر ولا طلبات.'
      : 'The zone is unlinked from this branch. It is deleted for good only when no other branch uses it and no order references it.';
  static String get zoneDeleteTitle =>
      _ar ? 'حذف منطقة التوصيل؟' : 'Delete this delivery zone?';
  static String get zoneHasOrdersCannotDelete => _ar
      ? 'لا يمكن حذف هذه المنطقة لأن لها طلبات. عطّلها بدلًا من ذلك.'
      : 'This zone has orders, so it cannot be deleted. Disable it instead.';
  static String get zoneMapTapHint => _ar
      ? 'اضغط على الخريطة لإضافة نقاط المنطقة.'
      : 'Tap the map to add zone points.';
  static String get zonePolygonCrossing => _ar
      ? 'حواف المنطقة تتقاطع. أعد ترتيب النقاط.'
      : 'The zone edges cross. Reorder the points.';
  static String get zonePolygonRepeated => _ar
      ? 'نقطتان متتاليتان متطابقتان.'
      : 'Two consecutive points are identical.';
  static String get zonePolygonTooFew =>
      _ar ? 'حدد ثلاث نقاط على الأقل.' : 'Add at least three points.';
  static String get zonePolygonTooMany =>
      _ar ? 'عدد النقاط تجاوز الحد المسموح.' : 'The zone has too many points.';
  static String get zonePolygonZeroArea => _ar
      ? 'المنطقة بلا مساحة. حرّك النقاط.'
      : 'The zone has no area. Move the points apart.';
  static String get zonePriority =>
      _ar ? 'الأولوية (الأقل يُختار أولًا)' : 'Priority (lower wins first)';
  static String zonePriorityValue(int priority) =>
      _ar ? 'الأولوية $priority' : 'Priority $priority';
  static String get zoneShapePolygon => _ar ? 'منطقة مرسومة' : 'Drawn area';
  static String get zoneShapeRadius =>
      _ar ? 'دائرة حول نقطة' : 'Radius around a point';
  static String get zoneUndoPoint =>
      _ar ? 'تراجع عن آخر نقطة' : 'Undo last point';
  static String get zoneNameArabic =>
      _ar ? 'اسم المنطقة بالعربية' : 'Zone name (Arabic)';
  static String get zoneNameEnglish =>
      _ar ? 'اسم المنطقة بالإنجليزية' : 'Zone name (English)';
  static String get zoneSharedBranchNotice => _ar
      ? 'هذه المنطقة مشتركة مع فرع آخر.'
      : 'This zone is shared with another branch.';
  static String get zoomIn => _ar ? 'تكبير' : 'Zoom in';
  static String get zoomOut => _ar ? 'تصغير' : 'Zoom out';

  // ---------- Shared form labels ----------
  static String get title => _ar ? 'العنوان' : 'Title';
  static String get subtitle => _ar ? 'العنوان الفرعي' : 'Subtitle';
  static String get description => _ar ? 'الوصف' : 'Description';
  static String get ctaLabel => _ar ? 'نص زر الإجراء' : 'CTA label';
  static String get targetType => _ar ? 'نوع الهدف' : 'Target type';
  static String get targetProduct => _ar ? 'المنتج المستهدف' : 'Target product';
  static String get targetCategory =>
      _ar ? 'التصنيف المستهدف' : 'Target category';
  static String get targetUrl => _ar ? 'رابط الهدف' : 'Target URL';
  static String get productLabel => _ar ? 'منتج' : 'Product';
  static String get none => _ar ? 'بدون' : 'None';
  static String get url => _ar ? 'رابط' : 'URL';
  static String get targetBundle => _ar
      ? '\u0627\u0644\u0628\u0627\u0646\u062f\u0644 \u0627\u0644\u0645\u0631\u062a\u0628\u0637'
      : 'Target bundle';
  static String get titleRequired =>
      _ar ? 'العنوان مطلوب.' : 'Title is required.';
  static String get nameRequired => _ar ? 'الاسم مطلوب.' : 'Name is required.';
  static String get imageRequired =>
      _ar ? 'الصورة مطلوبة.' : 'Image is required.';
  static String get imageIsEmpty =>
      _ar ? 'الصورة فارغة.' : 'The image is empty.';
  static String get imageCouldNotBeRead =>
      _ar ? 'تعذر قراءة الصورة.' : 'The image could not be read.';
  static String couldNotDeleteCategory(String error) =>
      _ar ? 'تعذر حذف التصنيف: $error' : 'Could not delete category: $error';
  static String get categoryDeleteBlockedByProducts => _ar
      ? 'لا يمكن حذف التصنيف لاحتوائه على منتجات. انقل المنتجات إلى تصنيف آخر أو احذفها أولًا.'
      : 'This category still holds products. Move them to another category or delete them first.';
  static String get categoryNotFound => _ar
      ? 'التصنيف غير موجود أو تم حذفه بالفعل.'
      : 'The category no longer exists.';
  static String couldNotUpdateCategory(String error) =>
      _ar ? 'تعذر تحديث التصنيف: $error' : 'Could not update category: $error';
  static String get couldNotGetLocation => _ar
      ? 'تعذر تحديد الموقع. حاول مجددًا.'
      : 'Could not get location. Try again.';
  static String get addressLookupFailed => _ar
      ? 'تعذر جلب العنوان من الخريطة، اكتبه يدويًا.'
      : 'The address could not be read from the map. Type it manually.';
  static String get imageTooLarge =>
      _ar ? 'حجم الصورة أكبر من 5 ميجابايت.' : 'The image is bigger than 5 MB.';
  static String imageOptimizedSummary(String summary) => _ar
      ? 'تم تصغير الصورة: $summary. جارٍ الرفع…'
      : 'Image optimized: $summary. Uploading…';
  static String get imageMustBeFormat => _ar
      ? 'يجب أن تكون الصورة بصيغة JPG أو PNG أو WEBP.'
      : 'The image must be a JPG, a PNG or a WEBP file.';
  static String get imageUrlMissing =>
      _ar ? 'رابط الصورة مطلوب.' : 'The image needs a URL.';
  static String get imagePrimaryFailed => _ar
      ? 'تعذر تعيين الصورة كصورة أساسية.'
      : 'The image was not made the primary one.';
  static String get productNotSaved =>
      _ar ? 'لم يتم حفظ المنتج.' : 'The product was not saved.';
  static String get categoryNotCreated =>
      _ar ? 'لم يتم إنشاء التصنيف.' : 'The category was not created.';
  static String get categoryNotUpdated =>
      _ar ? 'لم يتم تحديث التصنيف.' : 'The category was not updated.';
  static String get categoryImageNotSaved =>
      _ar ? 'لم يتم حفظ صورة التصنيف.' : 'The category picture was not saved.';
  static String get noWorksheet =>
      _ar ? 'الملف لا يحتوي على ورقة عمل.' : 'The workbook has no worksheet.';
  static String missingExcelColumn(String column) => _ar
      ? 'الملف لا يحتوي على عمود "$column".'
      : 'The file is missing the "$column" column.';
  static String get excelArabicNameRequired =>
      _ar ? 'الاسم بالعربية مطلوب.' : 'Name (Arabic) is required.';
  static String get excelEnglishNameRequired =>
      _ar ? 'الاسم بالإنجليزية مطلوب.' : 'Name (English) is required.';
  static String get excelFile => _ar ? 'ملف Excel' : 'Excel file';
  static String get excelImport => _ar ? 'استيراد' : 'Import';
  static String get excelExport => _ar ? 'تصدير' : 'Export';
  static String get excelBasePriceRequired =>
      _ar ? 'السعر الأساسي مطلوب.' : 'Base Price is required.';
  static String get excelBasePriceNegative => _ar
      ? 'السعر الأساسي لا يمكن أن يكون سالبًا.'
      : 'Base Price cannot be negative.';
  static String excelCategoryNotFound(String category) => _ar
      ? 'التصنيف "$category" غير موجود.'
      : 'Category "$category" not found.';
  static String get duplicateSkuOrSlug =>
      _ar ? 'رمز SKU أو الرابط المختصر مكرر' : 'Duplicate SKU or slug';
  static String get notAllProductsLoaded => _ar
      ? 'تعذر تحميل جميع المنتجات المطابقة. حاول مرة أخرى.'
      : 'Not all matching products could be loaded. Please try again.';
  static String get catalogueUnreachable => _ar
      ? 'تعذر الوصول إلى الكتالوج. حاول مرة أخرى.'
      : 'The catalogue could not be reached. Please try again.';
  static String get duplicateCategoryName =>
      _ar ? 'اسم التصنيف مكرر' : 'Duplicate category name';
  // أسباب الرفض التي تُعرض بدل نص قاعدة البيانات الخام؛ يسمّيها
  // adminErrorMessage بشيفرة SQLSTATE وحدها.
  static String get actionFailedUnexpectedly => _ar
      ? 'تعذّر إتمام العملية. حاول مرة أخرى.'
      : 'The action could not be completed. Please try again.';
  static String get errorNoPermission => _ar
      ? 'لا تملك صلاحية لهذا الإجراء.'
      : 'You do not have permission for this action.';
  static String get errorSignInRequired => _ar
      ? 'انتهت الجلسة. سجّل الدخول من جديد.'
      : 'Your session ended. Please sign in again.';
  static String get errorAlreadyExists =>
      _ar ? 'هذا السجل موجود بالفعل.' : 'This record already exists.';
  static String get errorRejectedValues => _ar
      ? 'قاعدة البيانات ترفض هذه القيم. راجع الحقول وأعد المحاولة.'
      : 'The database rejected these values. Check the fields and try again.';
  static String get errorMissingRequiredField =>
      _ar ? 'أحد الحقول المطلوبة فارغ.' : 'A required field is empty.';
  static String get errorRecordInUse => _ar
      ? 'لا تتم العملية لأن هذا السجل مرتبط بسجلات أخرى.'
      : 'This cannot be done while other records still use it.';
  static String get errorRecordNotFound => _ar
      ? 'لم يُوجد هذا السجل. حدّث القائمة وأعد المحاولة.'
      : 'That record was not found. Refresh the list and try again.';
  static String get errorRecordChangedConcurrently => _ar
      ? 'تغيّر هذا السجل أثناء العملية. أعد المحاولة.'
      : 'This record changed while the action was running. Please try again.';
  static String get imageFormats =>
      _ar ? 'JPG أو PNG أو WEBP' : 'JPG, PNG or WEBP';
  static String get enterAddressManually =>
      _ar ? 'أدخل العنوان يدويًا' : 'Enter address manually';
  static String get reset => _ar ? 'إعادة الضبط' : 'Reset';
  static String get systemRole => _ar ? 'نظام' : 'System';
  static String get addAtLeastOneComponent =>
      _ar ? 'أضف مكوّنًا واحدًا على الأقل.' : 'Add at least one component.';
  static String get bundlePrice => _ar ? 'سعر الباقة' : 'Bundle price';
  static String get bundlePeriod =>
      _ar ? 'دورية الاشتراك' : 'Subscription period';
  static String get bundleAutoRenew =>
      _ar ? 'السماح بالتجديد التلقائي' : 'Allow auto renewal';
  static String get noRecurrence =>
      _ar ? 'بدون اشتراك دوري' : 'One-time purchase';
  static String get periodDaily => _ar ? 'يومي' : 'Daily';
  static String get periodWeekly => _ar ? 'أسبوعي' : 'Weekly';
  static String get periodMonthly => _ar ? 'شهري' : 'Monthly';
  static String get periodYearly => _ar ? 'سنوي' : 'Yearly';
  static String get bundlePriceHint => _ar
      ? 'اتركه فارغًا لاستخدام مجموع المكوّنات'
      : 'Leave empty for sum of components';
  static String get bundleComponents =>
      _ar ? 'مكوّنات الباقة' : 'Bundle components';
  static String get addComponent => _ar ? 'إضافة مكوّن' : 'Add component';
  static String get noComponentsAdded =>
      _ar ? 'لم تُضف مكوّنات بعد.' : 'No components added yet.';
  static String componentsTotal(String amount) =>
      _ar ? 'إجمالي المكوّنات: $amount' : 'Components total: $amount';
  static String get bundlePriceAutoHint => _ar
      ? 'السعر يتحدث تلقائيًا مع المنتجات والكميات. اكتب سعرًا مختلفًا للتعديل اليدوي.'
      : 'Price updates from products and quantities. Enter another value to set it manually.';
  static String get bundlePriceManualHint => _ar
      ? 'السعر مضبوط يدويًا ولن يتغير مع تعديل المكوّنات.'
      : 'Price is manual and will not change when components change.';
  static String get bundlePriceRequired => _ar
      ? 'اكتب السعر اليدوي أو استخدم إجمالي المكوّنات.'
      : 'Enter a manual price or use the component total.';
  static String get noBannersFound =>
      _ar ? 'لا توجد بانرات.' : 'No banners found.';
  static String get noBundlesFound =>
      _ar ? 'لا توجد باقات.' : 'No bundles found.';
  static String get noBundlesYet =>
      _ar ? 'لا توجد باقات بعد.' : 'No bundles yet.';
  static String get noRolesFound => _ar ? 'لا توجد أدوار.' : 'No roles found.';
  static String get noSubscriptionsFound =>
      _ar ? 'لا توجد اشتراكات.' : 'No subscriptions found.';

  static String kilometers(String value) => _ar ? '$value كم' : '$value km';
  static String perKilometer(String amount) =>
      _ar ? '$amount/كم' : '$amount/km';
  static String branchActiveZoneCount(int count) =>
      _ar ? 'مناطق التوصيل النشطة ($count)' : 'Active delivery zones ($count)';
  static String branchDeliverySettings(String branchName) =>
      _ar ? 'إعدادات توصيل $branchName' : 'Delivery settings for $branchName';
  static String branchPricingFor(String branchName) =>
      _ar ? 'تسعير $branchName' : 'Pricing for $branchName';
  static String branchesCount(int count) =>
      _ar ? '$count فرعًا' : '$count branches';
  static String branchesOrdersValue(int count) =>
      _ar ? '$count طلب' : '$count orders';
  static String branchesStaffValue(int count) =>
      _ar ? '$count موظف' : '$count staff';
  static String branchesZonesValue(int count) =>
      _ar ? '$count منطقة' : '$count zones';
  static String branchesMetricActiveCaption(int active, int total) =>
      _ar ? '$active من $total مفعل' : '$active of $total active';
  static String branchesMetricStaffCaption(int count) =>
      _ar ? 'الموظفون المسندون: $count' : 'Staff assigned: $count';
  static String branchesRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count فرعًا'
      : 'Showing $from–$to of $count branches';
  static String branchesNeedsSetupBanner(int count) => _ar
      ? '$count فرعًا يحتاج إعداد الموقع أو التغطية.'
      : '$count branches need a location or delivery coverage.';
  static String branchesFilterOption(String label, int count) =>
      '$label ($count)';
  static String branchDeactivateConfirm(String name) => _ar
      ? 'سيتم إيقاف "$name" ولن يستقبل طلبات جديدة. هل تريد المتابعة؟'
      : '"$name" will stop receiving new orders. Continue?';
  static String bundlesCount(int count) =>
      _ar ? '$count باقة' : '$count bundles';
  static String bundleComponentsCount(int count) => count == 1
      ? _ar
            ? 'مكوّن واحد'
            : '1 component'
      : _ar
      ? '$count مكوّنات'
      : '$count components';

  // مجموعات الأحجام والإضافات: النطاق في 224، وقراءة اللوحة لما عطّله في 225.
  static String get optionGroups =>
      _ar ? 'الأحجام والإضافات' : 'Sizes & extras';
  static String get addonsPageTitle => _ar ? 'الإضافات' : 'Add-ons';
  static String get addonsPageDescription => _ar
      ? 'أنشئ مجموعات الإضافات وحدد خياراتها وأسعارها، ثم اختر المنتجات التي تظهر فيها.'
      : 'Create add-on groups, set their choices and prices, then choose which products show them.';
  static String get optionGroupsMetric =>
      _ar ? 'مجموعات الإضافات' : 'Add-on groups';
  static String get activeOptionGroupsMetric =>
      _ar ? 'المجموعات النشطة' : 'Active groups';
  static String get optionChoicesMetric =>
      _ar ? 'الخيارات المتاحة' : 'Available choices';
  static String get activateOptionGroup =>
      _ar ? 'تفعيل المجموعة' : 'Activate group';
  static String get deactivateOptionGroup =>
      _ar ? 'إيقاف المجموعة' : 'Deactivate group';
  static String get requiredShortLabel => _ar ? 'إلزامي' : 'Required';
  static String get optionalShortLabel => _ar ? 'اختياري' : 'Optional';
  static String get showOptionGroupOnProduct =>
      _ar ? 'إظهار المجموعة لهذا المنتج' : 'Show this group for this product';
  static String get hideOptionGroupFromProduct => _ar
      ? 'إخفاء المجموعة عن هذا المنتج'
      : 'Hide this group from this product';
  static String get optionGroupValuesEmpty => _ar
      ? 'لا توجد خيارات نشطة في هذه المجموعة.'
      : 'This group has no active choices.';
  static String get productOptionPricingGuide => _ar
      ? 'السعر النهائي = سعر المنتج الأساسي + زيادة الخيار. اترك خانة سعر هذا المنتج فارغة لاستخدام زيادة المجموعة.'
      : 'Final price = product base price + option extra. Leave this product price blank to use the group extra.';
  static String get addAddonGroup => _ar ? 'إضافة جديدة' : 'Add an add-on';
  static String get productSizesSection => _ar ? 'الأحجام' : 'Sizes';
  static String get productAddonsSection => _ar ? 'الإضافات' : 'Add-ons';
  static String optionGroupsCount(int count) =>
      _ar ? '$count مجموعة' : '$count groups';
  static String get addOptionGroup => _ar ? 'إضافة مجموعة' : 'Add group';
  static String get editOptionGroup =>
      _ar ? 'تعديل مجموعة الإضافات' : 'Edit add-on group';
  static String get newOptionGroup =>
      _ar ? 'مجموعة إضافات جديدة' : 'New add-on group';
  static String get noOptionGroupsYet =>
      _ar ? 'لم تضف أي مجموعات إضافات بعد.' : 'No add-on groups yet.';
  static String get noOptionGroupsFound =>
      _ar ? 'لا توجد مجموعات مطابقة.' : 'No matching groups.';
  static String get searchOptionGroupsHint =>
      _ar ? 'ابحث في الأحجام والإضافات...' : 'Search sizes and extras...';
  static String get optionGroupIdentitySection =>
      _ar ? 'بيانات المجموعة' : 'Group details';
  static String optionValuesCount(int count) => count == 1
      ? _ar
            ? 'خيار واحد'
            : '1 choice'
      : _ar
      ? '$count خيارات'
      : '$count choices';
  static String get optionValuesSection =>
      _ar ? 'الخيارات وأسعارها' : 'Choices and their prices';
  static String get addOptionValue => _ar ? 'إضافة خيار' : 'Add choice';
  static String get noOptionValuesYet => _ar
      ? 'أضف خيارًا واحدًا على الأقل: صغير وكبير للحجم، أو حليب إضافي للإضافة.'
      : 'Add at least one choice: small and large for a size, extra milk for an add-on.';
  static String get optionValueNameHint =>
      _ar ? 'مثل: كبير، حليب لوز' : 'Such as: Large, almond milk';
  static String optionValueNeedsName(int number) =>
      _ar ? 'اسم الخيار رقم $number مطلوب.' : 'Choice $number needs a name.';
  static String get priceDeltaLabel =>
      _ar ? 'ما يُضاف إلى السعر' : 'Added to the price';
  static String get priceDeltaHint => _ar
      ? 'اتركه صفرًا إن كان الخيار بلا مقابل'
      : 'Leave zero when the choice costs nothing extra';
  static String get priceDeltaHelper => _ar
      ? 'لا يُخزَّن سعر مطلق للمنتج: السعر المعروض هو سعر المنتج في الفرع زائد هذا الرقم.'
      : 'No absolute price is stored: the customer sees the branch price plus this number.';
  static String get defaultChoiceLabel =>
      _ar ? 'المفتَّح تلقائيًا' : 'Pre-selected';
  static String get optionCodeLabel => _ar ? 'الرمز' : 'Code';
  static String get optionCodeHint => _ar
      ? 'حروف إنجليزية صغيرة وشرطة سفلية، مثل size'
      : 'Lowercase English letters and underscores, such as size';
  static String get invalidOptionCode => _ar
      ? 'الرمز يجب أن يكون حروفًا إنجليزية صغيرة وقد يحتوي على شرطة سفلية.'
      : 'The code must be lowercase English letters, with underscores allowed.';
  static String get duplicateOptionCode => _ar
      ? 'رمز واحد مكرر داخل المجموعة نفسها.'
      : 'Two choices in this group share one code.';
  static String get selectionTypeSection =>
      _ar ? 'كيف يختار العميل' : 'How the customer chooses';
  static String get singleChoiceLabel => _ar ? 'واحد فقط' : 'Only one';
  static String get multipleChoicesLabel => _ar ? 'أكثر من واحد' : 'Several';
  static String get requiredChoicesLabel => _ar ? 'أقل عدد' : 'At least';
  static String get requiredChoicesHelper => _ar
      ? 'مع الإلزام يُحفظ أقل عدد واحدًا.'
      : 'With required, the minimum is saved as one.';
  static String get maximumChoicesLabel => _ar ? 'أقصى عدد' : 'At most';
  static String get maximumChoicesHint =>
      _ar ? 'اتركه فارغًا بلا سقف' : 'Leave empty for no limit';
  static String get requiredGroupLabel =>
      _ar ? 'الاختيار منها إلزامي' : 'The customer must choose';
  static String get scopeSection =>
      _ar ? 'أين تظهر هذه المجموعة' : 'Where this group appears';
  static String get productAssignmentSection =>
      _ar ? 'ربط المجموعة بالمنتجات' : 'Assign this group to products';
  static String get scopeAllProducts => _ar ? 'كل المنتجات' : 'Every product';
  static String get scopeCategories => _ar ? 'فئات محددة' : 'Chosen categories';
  static String get scopeProducts => _ar ? 'منتجات محددة' : 'Chosen products';
  static String get unassignedOptionTemplate =>
      _ar ? 'قالب غير مربوط' : 'Unassigned template';
  static String get scopeHelper => _ar
      ? 'القاعدة هي التي تحلّ النطاق، فلا تختلف الشاشة عن طابِق نقاط البيع ولا عن سلّة العميل.'
      : 'The database resolves the scope, so the screen, the counter and the cart cannot disagree.';
  static String get pickCategoriesTitle =>
      _ar ? 'اختر الفئات' : 'Pick the categories';
  static String get pickProductsTitle =>
      _ar ? 'اختر المنتجات' : 'Pick the products';
  static String get excludedProductsTitle =>
      _ar ? 'منتجات مستثناة' : 'Excluded products';
  static String get excludedProductsHelper => _ar
      ? 'تظهر المجموعة لكل ما عدا هذه المنتجات.'
      : 'The group appears for everything except these products.';
  static String get scopeNeedsCategories => _ar
      ? 'اختر فئة واحدة على الأقل، وإلا لم تظهر المجموعة لأحد.'
      : 'Pick at least one category, or the group shows nowhere.';
  static String get scopeNeedsProducts => _ar
      ? 'اختر منتجًا واحدًا على الأقل، وإلا لم تظهر المجموعة لأحد.'
      : 'Pick at least one product, or the group shows nowhere.';
  static String get optionGroupProductAssignmentHelper => _ar
      ? 'اختر المنتجات التي تظهر عليها هذه المجموعة. يمكنك تعديل الربط لاحقًا.'
      : 'Choose which products show this group. You can update these links later.';
  static String get searchProductOptions =>
      _ar ? 'ابحث عن حجم أو إضافة' : 'Search sizes or add-ons';
  static String get noOptionsMatchSearch => _ar
      ? 'لا توجد أحجام أو إضافات تطابق البحث.'
      : 'No sizes or add-ons match your search.';
  static String scopeSelectedCount(int count) =>
      _ar ? 'المحدد: $count' : 'Selected: $count';
  static String get nothingMatchesSearch =>
      _ar ? 'لا شيء يطابق البحث.' : 'Nothing matches the search.';
  static String get nothingToChooseFrom => _ar
      ? 'لا توجد عناصر تُنتقى هنا بعد.'
      : 'Nothing to choose from here yet.';
  static String scopeExceptCount(int count) =>
      _ar ? 'ما عدا $count منتجًا' : 'except $count products';
  static String get deleteOptionGroupBlockedHint => _ar
      ? 'عطّل المجموعة بدل حذفها: إحدى قيمها ما زالت في سلّة لم تُطلب بعد.'
      : 'Deactivate the group instead — one of its values is still in an open cart.';
  static String get optionGroupSavedMessage =>
      _ar ? 'تم حفظ المجموعة.' : 'Group saved.';

  /// حوار «الأحجام والإضافات» الذي يُفتح من بطاقة المنتج نفسه.
  static String productOptionsTitle(String productName) =>
      _ar ? 'أحجام وإضافات $productName' : 'Sizes & extras — $productName';
  static String get productOptionsHelper => _ar
      ? 'اختر الأحجام والإضافات التي تناسب هذا المنتج. سعر كل اختيار هنا خاص به.'
      : 'Choose the sizes and add-ons for this product. Each price here is specific to it.';
  static String get appliesToThisProduct =>
      _ar ? 'يطبّق على هذا المشروب' : 'Applies to this drink';
  static String get groupDeltaLabel => _ar ? 'زيادة المجموعة' : 'Group add-on';
  static String get ownDeltaLabel => _ar ? 'سعر هذا المشروب' : 'This drink';
  static String get finalPriceLabel => _ar ? 'السعر النهائي' : 'Final price';
  static String get basePriceLabel => _ar ? 'السعر الأساسي' : 'Base price';
  static String get resetToGroupPrice =>
      _ar ? 'رجوع لسعر المجموعة' : 'Reset to group price';
  static String get productOptionsGroupsEmpty => _ar
      ? 'لا مجموعات أحجام أو إضافات بعد؛ أنشئها من صفحة الأحجام والإضافات.'
      : 'No size or extra groups yet; create them on the Sizes & extras page.';
  static String get productOptionsAttachedEmpty => _ar
      ? 'لا مجموعة مطبّقة على هذا المشروب؛ شغّل المفتاح لما تريد.'
      : 'No group applies to this drink yet; switch one on if you want it.';
  static String get productOptionsSavedMessage =>
      _ar ? 'تم حفظ الأسعار.' : 'Prices saved.';
  static String get productOptionsAttachedMessage => _ar
      ? 'تم تحديث ما ينطبق على هذا المشروب.'
      : 'This drink\'s groups updated.';
  static String cartItemsCount(int count) =>
      _ar ? '$count عنصرًا' : '$count items';
  static String cartStatusLabel(String code) =>
      _ar ? 'حالة سلة غير معروفة ($code)' : 'Unknown cart status ($code)';
  static String deleteProductsConfirm(int count) => _ar
      ? 'سيتم حذف $count منتجًا نهائيًا. هل تريد المتابعة؟'
      : 'This will permanently delete $count products. Continue?';
  static String ordersCount(int count) => _ar ? '$count طلب' : '$count orders';
  static String orderItemsCount(int count) =>
      _ar ? '$count عناصر' : '$count items';
  static String paymentStatusLabel(String status) => switch (status) {
    'unpaid' => paymentStatusUnpaid,
    'pending' => paymentStatusPending,
    'paid' || 'captured' => paymentStatusPaid,
    'authorized' => paymentStatusAuthorized,
    'failed' => paymentStatusFailed,
    'refunded' => paymentStatusRefunded,
    'voided' => paymentStatusVoided,
    _ => status,
  };
  static String productsDeleted(int count) =>
      _ar ? 'تم حذف $count منتجًا' : '$count products deleted';
  static String productsDeletePartial(int count) => _ar
      ? 'تعذر حذف $count منتجًا. بقيت محددة لتتمكن من المحاولة مجددًا.'
      : 'Could not delete $count products. They remain selected so you can retry.';
  static String selectAllProducts(int count) => _ar
      ? 'تحديد كل المنتجات المطابقة ($count)'
      : 'Select all matching products ($count)';
  static String selectedProductsCount(int count) =>
      _ar ? 'تم تحديد $count' : '$count selected';

  // ---------- Bulk actions ----------
  static String selectedCountLabel(int count) =>
      _ar ? 'تم تحديد $count' : '$count selected';
  static String get deleteSelectedCategories =>
      _ar ? 'حذف التصنيفات المحددة' : 'Delete selected categories';
  static String get deleteSelectedBundles =>
      _ar ? 'حذف الباقات المحددة' : 'Delete selected bundles';
  static String deleteCategoriesConfirm(int count) => _ar
      ? 'سيتم حذف $count تصنيفًا نهائيًا، وستصبح المنتجات المرتبطة بها بلا تصنيف. هل تريد المتابعة؟'
      : 'This will permanently delete $count categories and leave their products uncategorized. Continue?';
  static String deleteBundlesConfirm(int count) => _ar
      ? 'سيتم حذف $count باقة نهائيًا. هل تريد المتابعة؟'
      : 'This will permanently delete $count bundles. Continue?';
  static String categoriesDeleted(int count) =>
      _ar ? 'تم حذف $count تصنيفًا' : '$count categories deleted';
  static String bundlesDeleted(int count) =>
      _ar ? 'تم حذف $count باقة' : '$count bundles deleted';
  static String get bundleDeleteBlockedByReward => _ar
      ? 'لا يمكن حذف الباقة لأنها مرتبطة بعرض ولاء. احذف العرض أو غيّر هدفه أولًا.'
      : 'This bundle is used by a loyalty reward. Remove the reward or change its target first.';
  static String get bundleNotFound => _ar
      ? 'الباقة غير موجودة أو تم حذفها بالفعل.'
      : 'The bundle no longer exists.';
  static String categoriesDeletePartial(int count) => _ar
      ? 'تعذر حذف $count تصنيفًا. بقيت محددة لتتمكن من المحاولة مجددًا.'
      : 'Could not delete $count categories. They remain selected so you can retry.';
  static String bundlesDeletePartial(int count) => _ar
      ? 'تعذر حذف $count باقة. بقيت محددة لتتمكن من المحاولة مجددًا.'
      : 'Could not delete $count bundles. They remain selected so you can retry.';
  static String selectAllCategories(int count) => _ar
      ? 'تحديد كل التصنيفات المطابقة ($count)'
      : 'Select all matching categories ($count)';
  static String selectAllBundles(int count) => _ar
      ? 'تحديد كل الباقات المطابقة ($count)'
      : 'Select all matching bundles ($count)';

  static String get previewBranchNone =>
      _ar ? 'بلا فرع: الأسعار الأساسية' : 'No branch: base prices';

  /// الفرع الذي جاءت معه أسعار الكتالوج ولا اسم له في القائمة المقروءة: القائمة
  /// نفسها لم تصل، فيُقال السبب بدل أن تُطبع هوية ناقصة.
  static String get previewBranchUnknown => _ar
      ? 'فرع القراءة الحالية ليس في قائمة الفروع، أعد القراءة ليظهر اسمه.'
      : 'The branch of this read is not in the branch list; read again for its name.';
  static String get previewWeather =>
      _ar ? 'حرارة الفرع' : 'Branch temperature';
  static String get previewWeatherNoLocation => _ar
      ? 'الفرع بلا إحداثيات، فلا قراءة طقس'
      : 'The branch has no coordinates, so there is no weather read';

  /// المقاطع التي فشلت قراءتها: الشاشة تبقى كما هي والسبب يُقال هنا.
  static String get previewDegradedTitle =>
      _ar ? 'مقاطع لم تُقرأ' : 'Sections that did not load';

  // ---------- Customer preview strings (kept for other features) ----------

  // ---------- Visual Editor ----------
  static String get studioScreen => _ar ? 'شاشة التطبيق' : 'App screen';
  static String get studioFindScreen => _ar ? 'ابحث عن شاشة' : 'Find a screen';
  static String get studioFindLayer =>
      _ar ? 'ابحث في العناصر…' : 'Find a layer…';
  static String get studioAdd => _ar ? 'إضافة عنصر' : 'Add element';
  static String get studioAddInside => _ar ? 'إضافة بالداخل' : 'Add inside';
  static String get studioUp => _ar ? 'تحريك لأعلى' : 'Move up';
  static String get studioDown => _ar ? 'تحريك لأسفل' : 'Move down';
  static String get studioDevice => _ar ? 'جهاز المعاينة' : 'Preview device';
  static String get studioLocal => _ar ? 'معاينة محلية' : 'Local preview';
  static String get studioLive => _ar ? 'معاينة مباشرة' : 'Live preview';
  static String get studioSyncing =>
      _ar ? 'جارٍ تحديث المعاينة' : 'Updating preview';
  static String get studioConnecting => _ar ? 'جارٍ الاتصال' : 'Connecting';
  static String get studioPublishing =>
      _ar ? 'جارٍ نشر التصميم' : 'Publishing design';
  static String get studioNoPublish =>
      _ar ? 'تحتاج صلاحية نشر التصميم' : 'Publish permission required';
  static String get studioJson =>
      _ar ? 'تحرير ملف التصميم' : 'Edit design JSON';
  static String studioInvalidNumber(Object? min, Object? max) =>
      min != null && max != null
      ? (_ar ? 'أدخل رقمًا بين $min و$max' : 'Enter a number from $min to $max')
      : (_ar ? 'أدخل رقمًا صالحًا' : 'Enter a valid number');
  static String get studioSavedDraft => _ar ? 'تم حفظ المسودة' : 'Draft saved';
  static String get studioNoDraft => _ar
      ? 'لا توجد مسودة لهذا النطاق. عدّل الشاشة أو اختر نطاقًا آخر.'
      : 'No draft in this scope. Edit the screen or choose another scope.';
  static String get studioThemeScope => _ar
      ? 'تشمل عملية النشر هوية التطبيق المشتركة بين الشاشات.'
      : 'Publishing includes the app theme shared across screens.';
  static String get studioVersionsError => _ar
      ? 'تعذّر تحميل الإصدارات. حاول مرة أخرى.'
      : 'Could not load versions. Try again.';
  static String get studioUnchanged => _ar ? 'جاهز' : 'Ready';
  static String studioGroup(String label) => _ar
      ? label
      : switch (label) {
          'المحتوى' => 'Content',
          'التخطيط' => 'Layout',
          'المظهر' => 'Appearance',
          'الموضع' => 'Position',
          'الانتقال' => 'Navigation',
          'المسافات' => 'Spacing',
          'الصورة' => 'Image',
          'النص' => 'Text',
          'العنوان' => 'Title',
          'العنوان الفرعي' => 'Subtitle',
          'الوصف' => 'Description',
          'الرابط' => 'Link',
          'السلوك' => 'Behavior',
          'بانرات المعاينة' => 'Preview banners',
          _ => label,
        };
  static String studioName(String key, String arabic) => _ar || key.isEmpty
      ? arabic
      : switch (key) {
          'auth' => 'Sign in',
          'forget_password' => 'Forgot password',
          'favourites' => 'Favorites',
          'e_receipt' => 'E-receipt',
          'phone_auth' => 'Phone sign-in',
          'email_auth' => 'Email sign-in',
          'nativeLabel' => 'Page text',
          'nativeBody' => 'Page content',
          'welcomeCta' => 'Welcome button',
          'splashSettings' => 'Splash screen',
          'store' => 'Store',
          'start' => 'Welcome and sign-in',
          'payment' => 'Checkout and orders',
          'account' => 'Account and settings',
          'phoneSmall' => 'Small phone',
          'phoneLarge' => 'Large phone',
          'tabletPortrait' => 'Portrait tablet',
          'tabletLandscape' => 'Landscape tablet',
          _ =>
            key
                .replaceAll('_', ' ')
                .replaceAllMapped(
                  RegExp('[A-Z]'),
                  (m) => ' ${m[0]!.toLowerCase()}',
                )
                .replaceFirst(key[0], key[0].toUpperCase()),
        };
  static String get visualEditor => _ar ? 'المحرر المرئي' : 'Visual Editor';
  static String get visualEditorHint => _ar
      ? 'صمّم تطبيق العميل مباشرة بمعاينة حية وتحرير فوري'
      : 'Design the customer app with live preview and instant editing';
  static String get visualEditorNoSelection =>
      _ar ? 'لم يتم اختيار أي عنصر' : 'No element selected';
  static String get visualEditorSelectElement => _ar
      ? 'اختر عنصرًا من المعاينة أو شجرة المكونات'
      : 'Select an element from preview or component tree';

  // مفاتيح إضافية للمحرر المرئي
  static String get visualEditorSearchHint =>
      _ar ? 'ابحث في المحرر...' : 'Search the editor...';
  static String get visualEditorLayers => _ar ? 'الطبقات' : 'Layers';
  static String get visualEditorNoComponents =>
      _ar ? 'لا مكوّنات في هذه الصفحة' : 'No components on this page';
  static String get visualEditorHide => _ar ? 'إخفاء' : 'Hide';
  static String get visualEditorShow => _ar ? 'إظهار' : 'Show';
  static String get visualEditorDuplicate => _ar ? 'نسخ' : 'Duplicate';
  static String get visualEditorDelete => _ar ? 'حذف' : 'Delete';
  static String get visualEditorMoreActions =>
      _ar ? 'إجراءات أخرى' : 'More actions';
  static String get visualEditorDeleteComponentConfirm => _ar
      ? 'سيُحذف هذا العنصر وأبناؤه من التصميم. هل تريد المتابعة؟'
      : 'This component and its children will be removed from the design. Continue?';
  static String get visualEditorLibrary => _ar ? 'المكتبة' : 'Library';
  static String get visualEditorNoComponentsFound =>
      _ar ? 'لا مكوّنات مطابقة' : 'No matching components';
  static String get visualEditorSearchComponents =>
      _ar ? 'ابحث عن مكوّن...' : 'Search components...';
  static String get visualEditorAddComponent => _ar ? 'إضافة' : 'Add';
  static String get visualEditorCategoryLayout => _ar ? 'تخطيط' : 'Layout';
  static String get visualEditorCategoryContent => _ar ? 'محتوى' : 'Content';
  static String get visualEditorCategoryRestaurant =>
      _ar ? 'مطعم' : 'Restaurant';
  static String get visualEditorCategoryScreen => _ar ? 'شاشة' : 'Screen';
  static String get visualEditorCategoryNavigation =>
      _ar ? 'تنقّل' : 'Navigation';
  static String get visualEditorProperties => _ar ? 'الخصائص' : 'Properties';
  static String get visualEditorSelectHint => _ar
      ? 'اضغط على عنصر في الشجرة أو المعاينة'
      : 'Tap an element in the tree or preview';
  static String get visualEditorNoEditableProperties =>
      _ar ? 'لا خصائص قابلة للتحرير' : 'No editable properties';
  static String get visualEditorPickImage =>
      _ar ? 'اختيار صورة' : 'Choose image';
  static String get visualEditorImageLibrary =>
      _ar ? 'مكتبة صور التطبيق' : 'Customer app image library';
  static String get visualEditorImageLibraryTitle =>
      _ar ? 'صور تطبيق العميل' : 'Customer app images';
  static String get visualEditorImageLibrarySearch =>
      _ar ? 'ابحث باسم المنتج أو النوع' : 'Search by name or type';
  static String get visualEditorImageLibraryEmpty =>
      _ar ? 'لا توجد صور متاحة' : 'No images are available';
  static String get visualEditorImageLibraryLoadFailed =>
      _ar ? 'تعذر تحميل الصور' : 'Could not load images';
  static String get visualEditorImageManage =>
      _ar ? 'إدارة الصورة' : 'Manage image';
  static String visualEditorImageRemoveConfirm(String name) => _ar
      ? 'إزالة صورة "$name" من محتوى تطبيق العميل؟'
      : 'Remove "$name" from customer-facing content?';
  static String get visualEditorUploadingImage =>
      _ar ? 'جاري رفع الصورة…' : 'Uploading image…';
  static String get visualEditorRemoveImage =>
      _ar ? 'إزالة الصورة' : 'Remove image';
  static String get visualEditorRestoreOriginalImage =>
      _ar ? 'استعادة الصورة الأصلية' : 'Restore original image';
  static String get visualEditorSplashDefaultImage =>
      _ar ? 'الشعار الافتراضي' : 'Default logo';
  static String get visualEditorSplashImage =>
      _ar ? 'صورة الافتتاحية' : 'Splash image';
  static String get visualEditorSplashBackground =>
      _ar ? 'الخلفية' : 'Background';
  static String get visualEditorSplashText => _ar ? 'النص' : 'Text';
  static String get visualEditorSplashLayout =>
      _ar ? 'الموضع والمسافات' : 'Position and spacing';
  static String get visualEditorSaveBeforePublish => _ar
      ? 'سيتم حفظ تعديلاتك قبل نشر الصفحة المحددة.'
      : 'Your changes will be saved before publishing the selected page.';
  static String get visualEditorSplashImageSettings =>
      _ar ? 'إعدادات الصورة' : 'Image settings';
  static String get visualEditorSplashNavigationSettings =>
      _ar ? 'التنقل والوقت' : 'Navigation and timing';
  static String visualEditorSplashTransitionDuration(int milliseconds) => _ar
      ? 'مدة الانتقال: $milliseconds مللي ثانية'
      : 'Transition time: $milliseconds ms';
  static String get visualEditorSplashCustomImage =>
      _ar ? 'صورة مخصصة' : 'Custom image';
  static String get visualEditorSplashImageHidden =>
      _ar ? 'الصورة مخفية' : 'Image hidden';
  static String get visualEditorHideImage =>
      _ar ? 'إخفاء الصورة' : 'Hide image';
  static String get visualEditorShowImage =>
      _ar ? 'إظهار الصورة' : 'Show image';
  static String get visualEditorResetProperty =>
      _ar ? 'إعادة القيمة الافتراضية' : 'Reset to default';
  static String get inspectorVisible => _ar ? 'ظاهر' : 'Visible';
  static String get inspectorHidden => _ar ? 'مخفي' : 'Hidden';
  static String get inspectorSearchHint => _ar ? 'تلميح البحث' : 'Search hint';
  static String get inspectorContent => _ar ? 'المحتوى' : 'Content';
  static String get inspectorOptions =>
      _ar ? 'خيارات العرض' : 'Display options';
  static String get inspectorData =>
      _ar ? 'العناصر المعروضة' : 'Displayed items';
  static String get inspectorType => _ar ? 'تنسيق النص' : 'Typography';
  static String get inspectorSize =>
      _ar ? 'الحجم والمحاذاة' : 'Size and alignment';
  static String get inspectorSpacing =>
      _ar ? 'المسافات والهوامش' : 'Spacing and margins';
  static String get inspectorColors =>
      _ar ? 'الألوان والمظهر' : 'Colors and style';
  static String get inspectorBorder =>
      _ar ? 'الحدود والزوايا' : 'Borders and corners';
  static String get inspectorShadow => _ar ? 'الظل' : 'Shadow';
  static String get inspectorLimits => _ar ? 'حدود المقاس' : 'Size limits';
  static String get inspectorMore => _ar ? 'خصائص إضافية' : 'Other properties';
  static String get inspectorSameValue => _ar ? 'قيمة واحدة' : 'One value';
  static String get inspectorPerSide =>
      _ar ? 'كل جهة على حدة' : 'Edit each side';
  static String get inspectorPerCorner =>
      _ar ? 'كل زاوية على حدة' : 'Edit each corner';
  static String get inspectorMixed => _ar ? 'قيم مختلفة' : 'Mixed values';
  static String get inspectorTextFallback =>
      _ar ? 'النص الافتراضي للتطبيق' : 'Default app text';
  static String get inspectorIncrease =>
      _ar ? 'زيادة القيمة' : 'Increase value';
  static String get inspectorDecrease =>
      _ar ? 'تقليل القيمة' : 'Decrease value';
  static String get inspectorOpacity => _ar ? 'وضوح العنصر' : 'Opacity';
  static String inspectorOption(String token) {
    if (!_ar) {
      return switch (token) {
        'start' => 'Start',
        'rtl' => 'Right to left',
        'ltr' => 'Left to right',
        'semibold' => 'Semi-bold',
        'xs' => 'Extra small',
        'sm' => 'Small',
        'md' => 'Medium',
        'lg' => 'Large',
        'xl' => 'Extra large',
        'xxl' => 'Double extra large',
        'xxxl' => 'Triple extra large',
        _ => studioName(token, token),
      };
    }
    return switch (token) {
      'none' => 'بدون',
      'auto' => 'تلقائي',
      'rtl' => 'من اليمين لليسار',
      'ltr' => 'من اليسار لليمين',
      'light' => 'خفيف',
      'regular' || 'normal' => 'عادي',
      'medium' => 'متوسط',
      'semibold' => 'شبه عريض',
      'bold' => 'عريض',
      'brand' => 'خط الهوية',
      'start' => 'البداية',
      'end' => 'النهاية',
      'center' => 'الوسط',
      'justify' => 'ضبط الطرفين',
      'stretch' => 'تمديد',
      'top' || 'topCenter' => 'أعلى',
      'bottom' || 'bottomCenter' => 'أسفل',
      'centerLeft' => 'يسار',
      'centerRight' => 'يمين',
      'topLeft' => 'أعلى اليسار',
      'topRight' => 'أعلى اليمين',
      'bottomLeft' => 'أسفل اليسار',
      'bottomRight' => 'أسفل اليمين',
      'contain' => 'إظهار الصورة كاملة',
      'cover' => 'تغطية الإطار',
      'fill' => 'ملء الإطار',
      'fitWidth' => 'حسب العرض',
      'fitHeight' => 'حسب الارتفاع',
      'scaleDown' => 'تصغير عند الحاجة',
      'original' => 'الشكل الأصلي',
      'circle' => 'دائرة',
      'square' => 'مربع',
      'rounded' => 'زوايا مستديرة',
      'xs' => 'صغير جدًا',
      'sm' => 'صغير',
      'md' => 'متوسط',
      'lg' => 'كبير',
      'xl' => 'كبير جدًا',
      'xxl' => 'واسع',
      'xxxl' => 'واسع جدًا',
      'full' => 'استدارة كاملة',
      'ellipsis' => 'نقاط في النهاية',
      'clip' => 'قص الزائد',
      'visible' => 'إظهار الكل',
      'fade' => 'تلاشي',
      'fadeScale' => 'تلاشي مع تكبير',
      'hero' => 'أعلى الصفحة',
      'inline' => 'ضمن الصفحة',
      'marquee' => 'شريط متحرك',
      'tabs' => 'تبويبات',
      'primary' => 'أساسي',
      'secondary' => 'ثانوي',
      'outline' || 'outlined' => 'بإطار',
      'text' => 'نص فقط',
      'featured' => 'منتجات مميزة',
      'recommendations' => 'ترشيحات',
      'categoryProducts' => 'منتجات تصنيف',
      'searchResults' => 'نتائج البحث',
      'navigateHome' => 'الصفحة الرئيسية',
      'navigateCategories' => 'التصنيفات',
      'navigateSearch' => 'البحث',
      'navigateCart' => 'السلة',
      'navigateFavourites' => 'المفضلة',
      'navigateSettings' => 'الإعدادات',
      'openCategory' => 'فتح تصنيف',
      'openProduct' => 'فتح منتج',
      'seeAllProducts' => 'كل المنتجات',
      _ => token,
    };
  }

  static String get inspectorPadding =>
      _ar ? 'المسافة الداخلية' : 'Inner spacing';
  static String get inspectorMargin => _ar ? 'الهامش الخارجي' : 'Outer margin';
  static String get inspectorRadius =>
      _ar ? 'استدارة الزوايا' : 'Corner radius';
  static String inspectorSide(String suffix) => switch (suffix) {
    'Top' => _ar ? 'أعلى' : 'Top',
    'Bottom' => _ar ? 'أسفل' : 'Bottom',
    'Left' => _ar ? 'يسار' : 'Left',
    'Right' => _ar ? 'يمين' : 'Right',
    'TL' => _ar ? 'أعلى اليسار' : 'Top left',
    'TR' => _ar ? 'أعلى اليمين' : 'Top right',
    'BL' => _ar ? 'أسفل اليسار' : 'Bottom left',
    'BR' => _ar ? 'أسفل اليمين' : 'Bottom right',
    _ => suffix,
  };
  static String get visualEditorBilingualHint => _ar
      ? 'يُكتب للغتين معًا — العربي والإنجليزي بنفس النص'
      : 'Written for both languages — Arabic and English at once';
  static String get visualEditorBilingualBoth =>
      _ar ? 'استخدام نفس النص للغتين' : 'Use one text for both';
  static String get visualEditorBilingualSeparate =>
      _ar ? 'تحرير كل لغة على حدة' : 'Edit languages separately';
  static String get visualEditorBilingualArabicLabel =>
      _ar ? 'العربية' : 'Arabic';
  static String get visualEditorBilingualEnglishLabel =>
      _ar ? 'الإنجليزية' : 'English';
  static String get visualEditorOn => _ar ? 'مفعّل' : 'On';
  static String get visualEditorOff => _ar ? 'معطّل' : 'Off';
  static String get visualEditorZoomIn => _ar ? 'تكبير' : 'Zoom in';
  static String get visualEditorZoomOut => _ar ? 'تصغير' : 'Zoom out';
  static String get visualEditorZoomReset => _ar ? 'حجم طبيعي' : 'Reset zoom';
  static String get visualEditorSaveDraft => _ar ? 'حفظ مسودة' : 'Save draft';
  static String get visualEditorPreviewLanguage =>
      _ar ? 'لغة معاينة العميل' : 'Customer preview language';
  static String get visualEditorPreviewTheme =>
      _ar ? 'مظهر معاينة العميل' : 'Customer preview theme';
  static String get visualEditorPublish => _ar ? 'نشر' : 'Publish';
  static String get visualEditorPublishSuccess =>
      _ar ? 'تم النشر بنجاح' : 'Published successfully';
  static String get visualEditorPublishFailed =>
      _ar ? 'تعذّر النشر' : 'Publish failed';
  static String get visualEditorVersionNameRequired =>
      _ar ? 'اكتب اسمًا للإصدار' : 'Enter a version name';
  static String get visualEditorPublishTitle =>
      _ar ? 'تأكيد النشر' : 'Confirm publish';
  static String get visualEditorPublishConfirm => _ar
      ? 'سيظهر التصميم لجميع مستخدمي التطبيق فور النشر. هل أنت متأكد؟'
      : 'This design will be visible to all app users immediately. Are you sure?';

  // شجرة الطبقات المجمّعة لصفحات الشاشات المدمجة.
  static String get visualEditorOtherElements =>
      _ar ? 'عناصر أخرى' : 'Other elements';

  // نشر على مستوى الصفحة + تعارض مراجعة (عزل الصفحات).
  static String get visualEditorPublishCurrentPage => _ar
      ? 'الصفحة الحالية فقط (من آخر مسودة محفوظة)'
      : 'Current page only (from the last saved draft)';
  static String get visualEditorPublishAllPages => _ar
      ? 'كل الصفحات (من آخر مسودة محفوظة)'
      : 'All pages (from the last saved draft)';
  static String get visualEditorPublishWholePreview => _ar
      ? 'المعاينة الحالية كما هي (استبدال كل الصفحات)'
      : 'Current preview as-is (replaces every page)';
  static String get visualEditorPublishUnsavedWarning => _ar
      ? 'لديك تعديلات غير محفوظة على هذه الصفحة — النشر يعتمد آخر مسودة محفوظة؛ احفظ أولًا لتضمينها.'
      : 'You have unsaved edits on this page — publishing approves the last saved draft; save first to include them.';

  /// الصفحة التي سيُنشرها فعليًا النطاق الحالي — بلا اسمها يظن الموظف أن ما
  /// أمامه في المعاينة هو ما يُنشر، ويبقى تعديله مسودة.
  static String visualEditorPublishTarget(String page) =>
      _ar ? 'سيُنشر: «$page»' : 'Publishing: "$page"';
  static String visualEditorPublishOtherPagesPending(String pages) => _ar
      ? 'تعديلات على صفحات أخرى ستُحفظ ولا تُنشر مع هذا النشر: $pages'
      : 'Edits on other pages are saved but NOT published here: $pages';
  static String get visualEditorConflictTitle =>
      _ar ? 'تعارض في مراجعة الصفحة' : 'Page revision conflict';
  static String get visualEditorConflictLoadServer =>
      _ar ? 'تحميل نسخة القاعدة' : 'Load the server copy';
  static String get visualEditorConflictForceSave =>
      _ar ? 'إجبار الحفظ' : 'Force save';
  static String visualEditorConflictBody(
    String pageId,
    Object serverRevision,
    Object knownRevision,
  ) => _ar
      ? 'القاعدة تحمل مراجعة أحدث لصفحة «$pageId» (مراجعة $serverRevision) من مرجعك (مراجعة $knownRevision) — جلسة أخرى عدّلت هذه الصفحة بعد تحميلك. اختر:'
      : 'The server holds a newer revision of page “$pageId” (revision $serverRevision) than your copy (revision $knownRevision) — another session changed this page after you loaded it. Choose:';
  static String get visualEditorConflictOptions => _ar
      ? '• تحميل نسخة القاعدة: تفقد تعديلاتك المحلية على هذه الصفحة فقط، ولا تُلمس صفحات أخرى.\n• إجبار الحفظ: تكتب نسختك وتتجاوز ما كتبته الجلسة الأخرى على هذه الصفحة.'
      : '• Load the server copy: you lose your local edits to this page only; other pages are untouched.\n• Force save: writes your copy and overrides what the other session wrote to this page.';
  static String get visualEditorPreviewConnected =>
      _ar ? 'المعاينة متصلة' : 'Preview connected';
  static String get visualEditorPreviewDisconnected =>
      _ar ? 'المعاينة غير متصلة' : 'Preview disconnected';
  static String get visualEditorPreviewWebOnly =>
      _ar ? 'المعاينة متاحة على الويب فقط' : 'Preview is only available on web';
  static String get searchVisualEditorHint =>
      _ar ? 'ابحث في المحرر المرئي...' : 'Search visual editor...';
  static String get visualEditorUndo => _ar ? 'تراجع' : 'Undo';
  static String get visualEditorRedo => _ar ? 'إعادة' : 'Redo';
  static String get visualEditorVersions => _ar ? 'الإصدارات' : 'Versions';
  static String get visualEditorVersionsTitle =>
      _ar ? 'سجل الإصدارات المنشورة' : 'Published version history';
  static String get visualEditorNoVersions =>
      _ar ? 'لا إصدارات منشورة بعد' : 'No published versions yet';
  static String get visualEditorRestore => _ar ? 'استرجاع' : 'Restore';
  static String get visualEditorVersionName =>
      _ar ? 'اسم الإصدار' : 'Version name';
  static String get visualEditorVersionNote =>
      _ar ? 'ملاحظة الإصدار' : 'Version note';
  static String get visualEditorVersionNoteHint =>
      _ar ? 'اكتب ملاحظة لهذا الإصدار' : 'Add a note to this version';
  static String get visualEditorVersionDetailsSaved =>
      _ar ? 'تم حفظ بيانات الإصدار' : 'Version details saved';
  static String get visualEditorVersionNoteSaved =>
      _ar ? 'تم حفظ الملاحظة' : 'Note saved';
  static String get visualEditorDeleteVersion =>
      _ar ? 'حذف الإصدار' : 'Delete version';
  static String get visualEditorDeleteVersionConfirm => _ar
      ? 'سيُحذف هذا الإصدار من سجل الإصدارات ولن يمكن استعادته. الإصدار المنشور للمستخدمين لن يتغير. هل تريد المتابعة؟'
      : 'This version will be permanently removed from history and cannot be restored. The version currently live to users will not change. Continue?';
  static String get visualEditorVersionDeleted =>
      _ar ? 'تم حذف الإصدار' : 'Version deleted';
  static String get visualEditorVersionNoteFailed =>
      _ar ? 'تعذّر حفظ الملاحظة' : 'Could not save the note';
  static String get visualEditorVersionDeleteFailed =>
      _ar ? 'تعذّر حذف الإصدار' : 'Could not delete the version';
  static String get visualEditorVersionLabel => _ar ? 'الإصدار' : 'Version';
  static String get visualEditorVersionPreview =>
      _ar ? 'معاينة الإصدار' : 'Preview version';
  static String get visualEditorRestoreTitle =>
      _ar ? 'استرجاع إصدار' : 'Restore version';
  static String get visualEditorRestoreConfirm => _ar
      ? 'سيعود التصميم إلى هذا الإصدار ويُنشر كإصدار جديد في السجل. هل أنت متأكد؟'
      : 'The design will return to this version and be published as a new entry in the history. Are you sure?';
  static String get visualEditorVersionRestored => _ar
      ? 'استُعيد الإصدار ونُشر كنسخة جديدة.'
      : 'Version restored and published as a new entry.';
  static String get visualEditorVersionRestoreFailed => _ar
      ? 'تعذّر استرجاع الإصدار. لم يتغير التصميم المنشور.'
      : 'Could not restore this version. The published design was not changed.';

  // ---------- Visual Editor — التخلص والقوالب واستوديو الشكل ----------

  /// زر التخلص من المسودة في شريط الأدوات.
  static String get visualEditorDiscard =>
      _ar ? 'التخلص من المسودة' : 'Discard draft';

  static String get visualEditorDiscardTitle =>
      _ar ? 'تأكيد التخلص' : 'Confirm discard';

  static String get visualEditorDiscardConfirm => _ar
      ? 'ستُحذف المسودة المحفوظة وتعود اللوحة إلى «تصميم اليوم». ما يراه الزبون من التصميم المنشور لا يُلمس. هل أنت متأكد؟'
      : 'The saved draft will be deleted and the editor returns to the default design. What the customer sees of the published design is untouched. Are you sure?';

  static String get visualEditorDiscardDone =>
      _ar ? 'تخلّصت من المسودة' : 'Draft discarded';

  static String get visualEditorTemplates => _ar ? 'القوالب' : 'Templates';

  static String get visualEditorTemplatesTitle =>
      _ar ? 'معرض القوالب' : 'Templates gallery';

  static String get visualEditorNoTemplates =>
      _ar ? 'لا قوالب محفوظة بعد' : 'No saved templates yet';

  static String get visualEditorApplyTemplate => _ar ? 'تطبيق' : 'Apply';

  static String get visualEditorTemplateApplied =>
      _ar ? 'طُبّق القالب على المسودة' : 'Template applied to the draft';

  static String get visualEditorTemplateDeleted =>
      _ar ? 'حُذف القالب' : 'Template deleted';

  static String get visualEditorSaveTemplate =>
      _ar ? 'حفظ كقالب' : 'Save as template';

  static String get visualEditorTemplateNameLabel =>
      _ar ? 'اسم القالب' : 'Template name';

  static String get visualEditorTemplateNameHint =>
      _ar ? 'مثال: تصميم رمضان' : 'e.g. Ramadan design';

  static String get visualEditorTemplateSaved =>
      _ar ? 'حُفظ القالب' : 'Template saved';

  static String get visualEditorDeleteTemplate =>
      _ar ? 'حذف القالب' : 'Delete template';

  static String get visualEditorDeleteTemplateConfirm => _ar
      ? 'يُحذف القالب نهائيًا ولا يلمس مسودة أو منشورًا. هل أنت متأكد؟'
      : 'The template is deleted permanently; drafts and the published design are untouched. Are you sure?';

  static String get visualEditorThemeStudio =>
      _ar ? 'استوديو الشكل' : 'Theme Studio';

  static String get visualEditorThemeColors =>
      _ar ? 'ألوان الأدوار' : 'Role colors';

  static String get visualEditorThemePreset =>
      _ar ? 'مجموعة المظهر' : 'Theme preset';

  static String get visualEditorThemeCompatibility =>
      _ar ? 'توافق تطبيق العميل' : 'Customer app compatibility';

  static String visualEditorThemeSchema(int version) =>
      _ar ? 'مخطط التصميم: الإصدار $version' : 'Design schema: v$version';

  static String visualEditorThemeMinimumVersion(String version) => _ar
      ? 'الحد الأدنى لإصدار التطبيق: $version'
      : 'Minimum customer app version: $version';

  static String get visualEditorThemeNoMinimumVersion =>
      _ar ? 'لا يوجد حد أدنى لإصدار التطبيق' : 'No minimum app version is set';

  static String get visualEditorThemeLibrary =>
      _ar ? 'مكتبة المظاهر المحفوظة' : 'Saved theme library';

  static String get visualEditorThemeLibraryShared => _ar
      ? 'تُحفظ مركزيًا للموظفين المصرح لهم. تبقى المعاينة والتعديلات في المسودة حتى النشر المعتمد؛ ويمكن استعادة الإصدارات المنشورة من سجل الإصدارات.'
      : 'Shared centrally with authorized staff. Previews stay draft-only until an approved publish; published snapshots can be restored from Version history.';

  static String get visualEditorThemePresetName =>
      _ar ? 'اسم النسخة' : 'Preset name';

  static String get visualEditorThemePresetDuplicate =>
      _ar ? 'احفظ نسخة من المظهر الحالي' : 'Save a copy of the current theme';

  static String get visualEditorThemePresetApply =>
      _ar ? 'تطبيق النسخة على المسودة' : 'Apply preset to draft';

  static String get visualEditorThemePresetDelete =>
      _ar ? 'حذف النسخة المحفوظة' : 'Delete saved preset';

  static String get visualEditorThemePresetSaved => _ar
      ? 'حُفظت نسخة المظهر في المكتبة المشتركة'
      : 'Theme preset saved to the shared library';

  static String get visualEditorThemePresetNameInvalid => _ar
      ? 'أدخل اسمًا من حرف إلى 48 حرفًا.'
      : 'Enter a name between 1 and 48 characters.';

  static String get visualEditorThemeLibraryEmpty => _ar
      ? 'لا توجد نسخ محفوظة. اكتب اسمًا لحفظ نسخة من المظهر الحالي.'
      : 'No saved presets. Name a copy of the current theme to save one.';

  static String get visualEditorThemeLibraryLoading =>
      _ar ? 'جارٍ تحميل النسخ المحفوظة…' : 'Loading saved presets…';

  static String get visualEditorThemeLibraryUnavailable => _ar
      ? 'تعذّر الوصول إلى مكتبة المظاهر المشتركة.'
      : 'The shared theme library is unavailable.';

  static String get visualEditorScreenOverrides =>
      _ar ? 'تخصيص مظهر شاشة' : 'Screen appearance overrides';

  static String get visualEditorOverrideScreen => _ar ? 'الشاشة' : 'Screen';

  static String get visualEditorScreenPreset =>
      _ar ? 'مظهر الشاشة' : 'Screen preset';

  static String get visualEditorScreenPresetHint => _ar
      ? 'اتركها بلا اختيار لاستخدام المظهر العام.'
      : 'Leave unset to inherit the global preset.';

  static String get visualEditorModernApprovalRequired => _ar
      ? 'مظهر Modern للمعاينة فقط حتى يعتمد المالك مظهره صراحةً.'
      : 'Modern is preview-only until the owner explicitly approves its appearance.';

  static String get visualEditorModernApprovalNote =>
      _ar ? 'سبب اعتماد المظهر (إلزامي)' : 'Approval note (required)';

  static String get visualEditorModernApprovalSubmit =>
      _ar ? 'تسجيل اعتماد المالك' : 'Record owner approval';

  static String get visualEditorModernApprovalSaved => _ar
      ? 'سُجل اعتماد المالك. لم يُنشر المظهر.'
      : 'Owner approval recorded. The theme was not published.';

  static String get visualEditorModernApprovalFailed => _ar
      ? 'تعذر تسجيل الاعتماد. تحقق من صلاحية المالك واتصال قاعدة البيانات.'
      : 'Approval failed. Confirm owner access and database availability.';

  static String get visualEditorSpacingScale =>
      _ar ? 'مقياس المسافات' : 'Spacing scale';

  static String get visualEditorMotionPreset =>
      _ar ? 'حركة الواجهة' : 'Motion preset';

  static String get visualEditorComponentVariants =>
      _ar ? 'أنماط المكونات' : 'Component variants';

  static String get visualEditorProductCardVariant =>
      _ar ? 'بطاقة المنتج' : 'Product card';

  static String get visualEditorHomeHeaderVariant =>
      _ar ? 'ترويسة الرئيسية' : 'Home header';

  static String get visualEditorBottomNavigationVariant =>
      _ar ? 'التنقل السفلي' : 'Bottom navigation';

  static String get visualEditorBorderAndFieldText =>
      _ar ? 'لون الإطار ونص الحقول' : 'Border & input text';

  static String get visualEditorThemeScales => _ar ? 'المقاييس' : 'Scales';

  static String get studioNameAndLogo =>
      _ar ? 'الاسم والشعار' : 'Name and logo';
  static String get studioAppColors => _ar ? 'ألوان التطبيق' : 'App colors';
  static String get studioPresets => _ar ? 'المظاهر' : 'Presets';
  static String get screenPalette => _ar ? 'ألوان الشاشة' : 'Screen colors';
  static String get screenPaletteHint => _ar
      ? 'تُحفظ مع الصفحة. انشر هذه الشاشة لتطبيق ألوانها، أو أعد ضبطها لاستخدام ألوان الهوية.'
      : 'Saved with the page. Publish this screen to apply its colors or reset to inherit the brand colors.';
  static String get shortcutPreview =>
      _ar ? 'معاينة اختصار Android' : 'Android shortcut preview';
  static String get useLogoLink => _ar ? 'استخدام رابط' : 'Use a link';
  static String get hideLogoLink => _ar ? 'إخفاء الرابط' : 'Hide link';
  static String get brandShortcutHint => _ar
      ? 'يستخدم اختصار Android الاسم والشعار بعد النشر والمزامنة. يضيفه العميل مرة من الإعدادات. يُفضّل شعار مربع بصيغة PNG أو JPG. تظل أيقونة التطبيق المثبّت واسمه كما هما.'
      : 'The Android home shortcut syncs this name and logo after publishing. Customers add it once in Settings. A square PNG or JPG works best. The installed app icon and label stay unchanged.';
  static String get visualEditorBrand => _ar ? 'هوية التطبيق' : 'App brand';

  static String get visualEditorBrandNameAr =>
      _ar ? 'اسم التطبيق (عربي)' : 'App name (Arabic)';

  static String get visualEditorBrandNameEn =>
      _ar ? 'اسم التطبيق (إنجليزي)' : 'App name (English)';

  static String get visualEditorBrandLogoUrl =>
      _ar ? 'رابط اللوجو' : 'Logo URL';

  static String get visualEditorBrandHint => _ar
      ? 'الفارغ يعني هوية التطبيق الأصلية. اللوجو رابط http(s) فقط.'
      : 'Empty means the shipped brand. The logo must be an http(s) URL.';

  static String get visualEditorTextScale => _ar ? 'مقياس النص' : 'Text scale';

  static String get visualEditorRadiusScale =>
      _ar ? 'مقياس التقويس' : 'Radius scale';

  static String get visualEditorMinimumAppVersion =>
      _ar ? 'أقل إصدار لتطبيق العميل' : 'Minimum customer app version';

  static String get visualEditorMinimumAppVersionHint => _ar
      ? 'اختياري بصيغة major.minor.patch، مثل 1.2.0.'
      : 'Optional major.minor.patch version, for example 1.2.0.';

  static String get visualEditorMinimumAppVersionInvalid => _ar
      ? 'استخدم أرقامًا بصيغة major.minor.patch، مثل 1.2.0.'
      : 'Enter a numeric major.minor.patch version, for example 1.2.0.';

  static String get visualEditorThemeNone =>
      _ar ? 'بدون (أصل التطبيق)' : 'None (app default)';

  static String get visualEditorThemeApplied =>
      _ar ? 'طُبّقت طبقة الشكل' : 'Theme applied';

  static String get visualEditorThemeImport =>
      _ar ? 'استيراد JSON' : 'Import JSON';

  static String get visualEditorThemeExport => _ar ? 'نسخ JSON' : 'Copy JSON';

  static String get visualEditorThemeImported =>
      _ar ? 'استُوردت طبقة الشكل' : 'Theme imported';

  static String get visualEditorThemeExported =>
      _ar ? 'نُسخت طبقة الشكل إلى الحافظة' : 'Theme copied to clipboard';

  static String get visualEditorThemeImportInvalid => _ar
      ? 'تعذّر استيراد JSON. تحقق من الشكل وإصدار المخطط.'
      : 'Theme JSON is invalid or uses an unsupported schema.';

  static String get visualEditorThemeClipboardUnavailable =>
      _ar ? 'الحافظة غير متاحة.' : 'Clipboard is unavailable.';

  static String get visualEditorColorHint =>
      _ar ? '#RRGGBB مثل #2E7D32' : '#RRGGBB e.g. #2E7D32';

  static String get visualEditorAutoValue => _ar ? 'تلقائي' : 'Auto';

  static String get visualEditorColorInvalid =>
      _ar ? 'قيمة غير صالحة' : 'Invalid value';

  static String get visualEditorPickColor =>
      _ar ? 'اختيار اللون' : 'Choose color';

  static String get visualEditorColorConfirm => _ar ? 'موافق' : 'OK';

  static String get visualEditorCustomColor =>
      _ar ? 'لون مخصص' : 'Custom color';

  static String get visualEditorApplyColor =>
      _ar ? 'تطبيق اللون' : 'Apply color';

  static String get visualEditorHue => _ar ? 'درجة اللون' : 'Hue';

  static String get visualEditorSaturation => _ar ? 'التشبع' : 'Saturation';

  static String get visualEditorBrightness => _ar ? 'السطوع' : 'Brightness';

  // ---------- HR — sidebar ----------

  // إجراءات فرق الصندوق كما تسمّيها 212

  // الملف الوظيفي

  // الحضور

  // تصحيحات الحضور

  // جداول العمل

  // الإجازات

  // الأجور ودورات الرواتب

  // تسويات القسائم

  // السلف

  // التسويات المالية

  // عجز الصناديق

  // إعدادات الموارد البشرية

  // ---------- HR — stored vocabularies, counts and the reason field ----------

  /// عدّاد السطور في تذييل الترقيم، بنفس صيغة شاشة العملاء.
  static String hrRowsLabel(int from, int to, int count) => _ar
      ? 'عرض $from–$to من $count سجلًا'
      : 'Showing $from–$to of $count records';

  // ---------- HR — page subtitles ----------

  // ---------- HR — table columns and dialog fields ----------

  // ---------- HR — self-service clock surface ----------

  // ---------- HR — empty states, filters and dashboard tiles ----------

  // ---------- HR — forms and dialogs ----------

  // ---------- HR — employee file sections ----------

  // ---------- HR — settings surface ----------

  static String get emailDesign => _ar
      ? '\u{62a}\u{635}\u{645}\u{64a}\u{645} \u{627}\u{644}\u{628}\u{631}\u{64a}\u{62f}'
      : 'Email design';
  static String get searchEmailDesignHint => _ar
      ? '\u{627}\u{628}\u{62d}\u{62b} \u{641}\u{64a} \u{62a}\u{635}\u{645}\u{64a}\u{645} \u{627}\u{644}\u{628}\u{631}\u{64a}\u{62f}...'
      : 'Search email design...';
  static String get moyasarDateRange => _ar ? 'الفترة' : 'Date range';
  static String get moyasarAllDates => _ar ? 'كل التواريخ' : 'All dates';
  static String get moyasarBranchFilter => _ar ? 'الفرع' : 'Branch';
  static String get moyasarAllBranches => _ar ? 'كل الفروع' : 'All branches';
  static String get moyasarSettlementTotals =>
      _ar ? 'ملخص التسويات' : 'Settlement summary';
  static String get moyasarSettlementNet =>
      _ar ? 'صافي التحويل' : 'Transfer net';
  static String get moyasarSettlementFees => _ar ? 'الرسوم' : 'Fees';
  static String get moyasarSettlementVat => _ar ? 'ضريبة الرسوم' : 'Fee VAT';
  static String get moyasarSettlementDate =>
      _ar ? 'تاريخ التسوية' : 'Settlement date';
  static String get moyasarTransactionsCount =>
      _ar ? 'عدد العمليات' : 'Transactions';
}
