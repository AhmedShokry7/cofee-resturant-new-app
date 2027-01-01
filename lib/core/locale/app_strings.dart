import 'package:new_coffee/core/locale/app_locale.dart';

/// Every user-visible string in one place.
///
/// Each getter reads the current [AppLocale] at build time, so toggling the
/// language rebuilds the whole tree (see `AnimatedBuilder` in `main.dart`)
/// and every label — including database-driven screens — flips together.
/// Database *content* (names, descriptions) stays in the models; everything
/// around it lives here.
class S {
  S._();
  static String get completeProfileTitle =>
      _ar ? 'أكمل ملفك الشخصي' : 'Complete your profile';
  static String get completeProfileSubtitle => _ar
      ? 'يمكنك إضافة هذه المعلومات الآن أو لاحقًا.'
      : 'Add these details now or whenever you need them.';
  static String get profileCompletionSkip => _ar ? 'لاحقًا' : 'Skip for now';
  static String get profileCompletionSave =>
      _ar ? 'حفظ ومتابعة' : 'Save and continue';
  static String get profileContactUnverified => _ar
      ? 'رقم التواصل غير موثّق ولا يُستخدم لتسجيل الدخول.'
      : 'Contact number is unverified and is not used to sign in.';
  static String get emailVerifiedLabel =>
      _ar ? 'البريد الإلكتروني موثّق' : 'Email verified';
  static String get emailUnverifiedLabel =>
      _ar ? 'بانتظار تأكيد البريد الإلكتروني' : 'Email confirmation pending';
  static String get paymentRecoveryChecking =>
      _ar ? 'جارٍ التحقق من المدفوعات السابقة…' : 'Checking previous payments…';
  static String get paymentContinueAuthentication =>
      _ar ? 'متابعة التحقق البنكي' : 'Continue bank authentication';
  static String get previousPaymentFailed => _ar
      ? 'لم تنجح عملية الدفع السابقة. أغلق النافذة واختر طريقة الدفع من جديد.'
      : 'The previous payment failed. Close this window and choose a payment method again.';
  static String get paymentRecoveryPending => _ar
      ? 'هناك عملية دفع لم تُحسم بعد. لا تبدأ دفعًا جديدًا حتى تظهر نتيجتها.'
      : 'A payment is still unresolved. Wait for its result before starting another charge.';
  static String get paymentRecoveryCompleted => _ar
      ? 'تم تأكيد طلب مدفوع سابق. يمكنك عرضه في طلباتي.'
      : 'A previous paid order was confirmed. View it in My Orders.';
  static String get paymentRecoveryUnavailable => _ar
      ? 'تعذر التحقق من عملية الدفع السابقة. لن نعتبرها فاشلة.'
      : 'Could not check the previous payment. Its outcome remains unknown.';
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

  static String get eventFormNameRequired =>
      _ar ? 'اكتب اسم المناسبة أولاً.' : 'Enter the occasion name first.';
  static String get eventFormInvalidTime => _ar
      ? 'اختر موعداً مستقبلياً ومدة بين 30 دقيقة و8 ساعات.'
      : 'Choose a future time and a duration between 30 minutes and 8 hours.';
  static String get eventFormSubmitted => _ar
      ? 'تم إرسال طلب المناسبة. سيظهر الحجز بعد قبول عرض الفرع.'
      : 'Request sent. Your booking will appear once you accept the branch offer.';
  static String get eventFormSubmitFailed => _ar
      ? 'تعذر إرسال الطلب. تحقق من البيانات وحاول مرة أخرى.'
      : 'Could not send the request. Check the details and try again.';
  static String get eventFormTitle =>
      _ar ? 'طلب مناسبة خاصة' : 'Private event request';
  static String get eventFormRetryBranches => _ar
      ? 'تعذر تحميل الفروع · إعادة المحاولة'
      : 'Could not load branches · Retry';
  static String get eventFormNoBranches => _ar
      ? 'لا توجد فروع متاحة لطلب المناسبة.'
      : 'No branches are available for event requests.';
  static String get eventFormDescription => _ar
      ? 'أرسل تفاصيل مناسبتك، وسيراجعها الفرع ويرسل لك السعر والمكان والموعد المقترح. لن يصبح الحجز مؤكداً إلا بعد موافقتك على العرض.'
      : 'Send the event details to get a proposed space, time and price from the branch. Your booking is confirmed when you accept the offer.';
  static String get eventFormBranch => _ar ? 'الفرع' : 'Branch';
  static String get eventFormOccasion => _ar ? 'نوع المناسبة' : 'Occasion type';
  static String get eventFormBirthday => _ar ? 'عيد ميلاد' : 'Birthday';
  static String get eventFormGraduation => _ar ? 'حفل تخرج' : 'Graduation';
  static String get eventFormFamily => _ar ? 'تجمع عائلي' : 'Family gathering';
  static String get eventFormOther => _ar ? 'مناسبة أخرى' : 'Other occasion';
  static String get eventFormOccasionName =>
      _ar ? 'اسم المناسبة' : 'Occasion name';
  static String get eventFormOccasionHint =>
      _ar ? 'مثال: حفل زفاف أو افتتاح' : 'For example, a wedding or opening';
  static String get eventFormSpace =>
      _ar ? 'المكان المطلوب' : 'Preferred space';
  static String get eventFormAny => _ar
      ? 'غرفة أو طاولة حسب المتاح'
      : 'Room or table, subject to availability';
  static String get eventFormRoom => _ar ? 'غرفة خاصة' : 'Private room';
  static String get eventFormTable => _ar ? 'طاولة' : 'Table';
  static String get eventFormReminder =>
      _ar ? 'ذكرني قبل المناسبة' : 'Remind me before the event';
  static String get eventFormHour => _ar ? 'بساعة' : '1 hour';
  static String get eventFormThreeHours => _ar ? 'بـ 3 ساعات' : '3 hours';
  static String get eventFormDay => _ar ? 'بيوم' : '1 day';
  static String get eventFormReminderHint => _ar
      ? 'سيصلك التذكير بعد تأكيد الحجز، ويظهر أيضًا في الصفحة الرئيسية.'
      : 'After confirmation, you will receive a reminder and see it on the home page.';
  static String get eventFormEventDate => _ar ? 'تاريخ المناسبة' : 'Event date';
  static String get eventFormFrom => _ar ? 'من' : 'From';
  static String get eventFormTo => _ar ? 'إلى' : 'To';
  static String get eventFormGuests => _ar ? 'عدد الضيوف' : 'Number of guests';
  static String eventFormGuestCount(int n) => _ar ? '$n ضيف' : '$n guests';
  static String get eventFormServices =>
      _ar ? 'الخدمات المطلوبة (اختياري)' : 'Requested services (optional)';
  static String get eventFormServicesHint => _ar
      ? 'مثل: تزيين، كيكة، تجهيزات خاصة'
      : 'For example, decorations or a cake';
  static String get eventFormNote =>
      _ar ? 'ملاحظات للفرع (اختياري)' : 'Notes for the branch (optional)';
  static String get eventFormSendRequest =>
      _ar ? 'إرسال طلب المناسبة' : 'Send event request';

  static bool get _ar => AppLocale.instance.isArabic;

  static String get brandShortcut =>
      _ar ? 'إضافة اختصار للشاشة الرئيسية' : 'Add home screen shortcut';
  static String get shortcutRequested => _ar
      ? 'تم إرسال طلب الاختصار إلى الجهاز'
      : 'Shortcut request sent to your device';
  static String get shortcutFailed => _ar
      ? 'تعذّر تحديث الاختصار. حاول لاحقًا.'
      : 'Could not update the shortcut. Try again later.';
  static String get appName => _ar ? 'غيم وسحب' : 'Ghem & Sohob';
  static String get productAllergens => _ar ? 'مسببات الحساسية' : 'Allergens';

  // ---------- Common ----------
  static String get retry => _ar ? 'إعادة المحاولة' : 'Retry';
  static String get startupConnecting =>
      _ar ? 'جارٍ إعداد التطبيق…' : 'Starting the app…';
  static String get startupOffline => _ar
      ? 'تعذر الاتصال بالخدمة. تحقق من الاتصال ثم أعد المحاولة.'
      : 'Could not connect to the service. Check your connection and try again.';
  static String get loadMore => _ar ? 'عرض المزيد' : 'Load more';
  static String get cancel => _ar ? 'إلغاء' : 'Cancel';
  static String get locationPermissionTitle =>
      _ar ? 'السماح بالوصول إلى الموقع' : 'Allow location access';
  static String get locationPermissionBody => _ar
      ? 'يمكن أن يحسّن الموقع دقة التوصيل والخدمات المرتبطة بالموقع. يمكنك المتابعة دون منح الإذن.'
      : 'Location can improve delivery and location-related features. You can continue without granting permission.';
  static String get enableLocation => _ar ? 'تفعيل الموقع' : 'Enable location';
  static String get notNow => _ar ? 'ليس الآن' : 'Not now';
  static String get locationPermissionDenied => _ar
      ? 'تم رفض الإذن. يمكنك تفعيله لاحقاً من الإعدادات.'
      : 'Permission denied. You can enable it later in settings.';
  static String get ok => _ar ? 'حسناً' : 'OK';
  static String get submit => _ar ? 'إرسال' : 'Submit';
  static String get save => _ar ? 'حفظ' : 'Save';
  static String get apply => _ar ? 'تطبيق' : 'Apply';
  static String get confirm => _ar ? 'تأكيد' : 'Confirm';
  static String get change => _ar ? 'تغيير' : 'Change';
  static String get back => _ar ? 'رجوع' : 'Back';
  static String get verify => _ar ? 'تحقق' : 'Verify';
  static String get total => _ar ? 'الإجمالي' : 'Total';
  static String get subtotal => _ar ? 'المجموع الفرعي' : 'Subtotal';
  static String get deliveryFee => _ar ? 'رسوم التوصيل' : 'Delivery Fee';
  static String deliveryFreeOverThreshold(String amount) => _ar
      ? 'مجاني لأن الطلب تجاوز حد التوصيل المجاني ($amount)'
      : 'Free because the order reached the free-delivery threshold ($amount)';
  static String get vat => _ar ? 'ضريبة القيمة المضافة' : 'VAT';
  static String get taxableAmount =>
      _ar ? 'المبلغ الخاضع للضريبة' : 'Taxable amount';
  static String get invoiceNumber => _ar ? 'رقم الفاتورة' : 'Invoice number';
  static String get invoiceStatus => _ar ? 'حالة الفاتورة' : 'Invoice status';
  static String get invoiceDeliveryHistory =>
      _ar ? 'سجل الوصول للمستند' : 'Document access history';
  static String get invoiceDeliveryView => _ar ? 'عرض' : 'View';
  static String get invoiceDeliveryDownload => _ar ? 'تنزيل' : 'Download';
  static String get invoiceDeliveryShare => _ar ? 'مشاركة' : 'Share';
  static String get invoiceDeliveryPrint => _ar ? 'طباعة' : 'Print';
  static String get invoiceDeliveryAuthorized =>
      _ar ? 'تم إصدار رابط وصول مؤقت' : 'Temporary access link issued';
  static String get invoicePrint => _ar ? 'طباعة الفاتورة' : 'Print invoice';
  static String get viewInvoiceDocument =>
      _ar ? 'عرض الفاتورة' : 'View invoice';
  static String get invoiceDownloadXml => _ar ? 'تنزيل XML' : 'Download XML';
  static String get invoiceCreditNote => _ar ? 'إشعار دائن' : 'Credit note';
  static String get invoiceDebitNote => _ar ? 'إشعار مدين' : 'Debit note';
  static String get invoiceAdjustments =>
      _ar ? 'الإشعارات المرتبطة' : 'Related adjustment notes';
  static String invoiceStateLabel(String value) =>
      switch (value.trim().toLowerCase()) {
        'issued' => _ar ? 'تم الإصدار' : 'Issued',
        'ready' || 'available' => _ar ? 'متاح' : 'Available',
        'pending' => _ar ? 'قيد الانتظار' : 'Pending',
        'processing' => _ar ? 'جارٍ التجهيز' : 'Processing',
        'failed' => _ar ? 'تعذّر التجهيز' : 'Failed',
        'rejected' => _ar ? 'مرفوض' : 'Rejected',
        'cancelled' => _ar ? 'ملغى' : 'Cancelled',
        _ => _ar ? 'غير متاح حالياً' : 'Currently unavailable',
      };
  static String get invoiceDocumentStatus =>
      _ar ? 'حالة الملف' : 'Document status';
  static String get invoiceIssueDate => _ar ? 'تاريخ الإصدار' : 'Issue date';
  static String get invoicePending => _ar
      ? 'الفاتورة لم تصدر بعد. سيظل إيصال الطلب متاحاً هنا.'
      : 'The invoice has not been issued yet. Your order receipt is still available here.';
  static String get invoiceUnavailable => _ar
      ? 'تعذّر تجهيز الفاتورة حالياً. حاول لاحقاً.'
      : 'The invoice is unavailable right now. Please try again later.';
  static String get invoiceDocumentUnavailable => _ar
      ? 'الفاتورة صادرة، لكن ملفها غير متاح للتنزيل حالياً.'
      : 'The invoice is issued, but its document is not available to download yet.';
  static String get downloadInvoice =>
      _ar ? 'تنزيل الفاتورة' : 'Download invoice';
  static String get invoiceDownloadFailed =>
      _ar ? 'تعذّر فتح ملف الفاتورة.' : 'Could not open the invoice document.';
  static String get invoiceLoadFailed => _ar
      ? 'تعذّر التحقق من حالة الفاتورة.'
      : 'Could not check the invoice status.';
  static String get vatIncluded => _ar
      ? 'أسعار المنتجات تشمل ضريبة القيمة المضافة'
      : 'Product prices include VAT';
  static String get discount => _ar ? 'الخصم' : 'Discount';
  static String get couponDiscount => _ar ? 'خصم الكوبون' : 'Coupon discount';

  /// The discount a promotion on the product itself applied.
  static String get productDiscount => _ar ? 'خصم المنتج' : 'Product discount';
  static String get required => _ar ? 'مطلوب' : 'Required';

  // ---------- Navigation ----------
  static String get navHome => _ar ? 'الرئيسية' : 'Home';
  static String get navCategories => _ar ? 'التصنيفات' : 'Categories';
  static String get navCart => _ar ? 'السلة' : 'Cart';
  static String get navFavorites => _ar ? 'المفضلة' : 'Favorites';
  static String get navSettings => _ar ? 'الإعدادات' : 'Settings';

  // ---------- Home ----------
  // نفس نص سؤال الترويسة في المستند المنشور الافتراضي حرفيًا، حتى
  // لا يتبدل السؤال بين شاشة التحميل والصفحة المحمّلة.
  static String get homeQuestion =>
      _ar ? 'ماذا تريد اليوم؟' : 'What would you like today?';

  /// Same label as the bottom-nav tab; defined once there.
  static String get categories => navCategories;

  /// The page "See all" opens: every main category, from the top of the tree.
  static String get allCategories => _ar ? 'كل الفئات' : 'All categories';
  static String get category => _ar ? 'التصنيف' : 'Category';
  static String get seeAll => _ar ? 'عرض الكل' : 'See all';
  static String get viewMore => _ar ? 'عرض المزيد' : 'View more';
  static String get popular => _ar ? 'الأكثر طلبًا' : 'Popular';
  static String get youMayLike => _ar ? 'قد يعجبك' : 'You may like';
  static String get recommendations => _ar ? 'ترشيحات لك' : 'Recommendations';
  static String get hotDayPicks =>
      _ar ? 'اختيارات منعشة ليوم حار' : 'Cool picks for a warm day';
  static String get coldDayPicks =>
      _ar ? 'اختيارات دافئة ليوم بارد' : 'Warm picks for a chilly day';
  static String get purchaseBasedPicks => _ar
      ? 'اختيارات على ذوقك من مشترياتك السابقة'
      : 'Picks based on your previous purchases';
  static String get purchaseAndWeatherPicks => _ar
      ? 'اختيارات على ذوقك ومناسبة لطقس اليوم'
      : 'Picks for your taste and today’s weather';
  static String get bundles => _ar ? 'الباقات' : 'Bundles';
  static String get startingFrom => _ar ? 'ابتداءً من' : 'Starting from';
  static String get productsCount => _ar ? 'عدد المنتجات' : 'Products';
  static String get periodLabel => _ar ? 'الدورية' : 'Period';
  static String get validFrom => _ar ? 'صالحة من' : 'Valid from';
  static String get validUntil => _ar ? 'صالحة حتى' : 'Valid until';
  static String get yes => _ar ? 'نعم' : 'Yes';
  static String get no => _ar ? 'لا' : 'No';
  static String get monthlyBundle => _ar ? 'باقة شهرية' : 'Monthly bundle';
  static String get weeklyBundle => _ar ? 'باقة أسبوعية' : 'Weekly bundle';
  static String get dailyBundle => _ar ? 'باقة يومية' : 'Daily bundle';
  static String get yearlyBundle => _ar ? 'باقة سنوية' : 'Yearly bundle';
  static String get yearly => _ar ? 'سنوي' : 'Yearly';
  static String get autoRenewAvailable =>
      _ar ? 'التجديد التلقائي متاح' : 'Auto renewal available';
  static String get goodMorning => _ar ? 'صباح الخير' : 'Good Morning';
  static String get goodAfternoon => _ar ? 'مساء الخير' : 'Good Afternoon';
  static String get goodEvening => _ar ? 'مساء الخير' : 'Good Evening';
  static String get homeLoadError =>
      _ar ? 'تعذر تحميل الصفحة الرئيسية' : 'Could not load the home page';

  /// What the home page says when some of its sections did not load. The
  /// section names stay in the cubit for the logs; the customer is told the
  /// outcome and how to act on it.
  static String get homeDegradedNotice => _ar
      ? 'بعض الأقسام لم تصل هذا المرة. اسحب لتحميلها مجددًا.'
      : 'Some sections did not load this time. Pull down to try again.';
  static String get noProductsFound =>
      _ar ? 'لا توجد منتجات' : 'No products found';
  static String get tryAgainLater => _ar ? 'حاول لاحقًا' : 'Try again later';

  // ---------- Search & filters ----------
  static String get search => _ar ? 'بحث' : 'Search';
  static String get searchHint =>
      _ar ? 'ابحث عن القهوة...' : 'Search coffee...';

  static String get searchPromptTitle =>
      _ar ? 'ابحث عن ما تريد' : 'Search for what you crave';
  static String get searchPromptHint => _ar
      ? 'اكتب اسم مشروب أو حلو… مثال: لاتيه، كابتشينو'
      : 'Type a drink or dessert… e.g. latte, cappuccino';
  static String get searchFailed => _ar ? 'تعذر البحث' : 'Search failed';
  static String get noResults => _ar ? 'لا توجد نتائج' : 'No results found';
  static String get tryDifferentKeyword =>
      _ar ? 'جرّب كلمة أو فلاتر مختلفة' : 'Try a different keyword or filters';
  static String get filters => _ar ? 'الفلاتر' : 'Filters';
  static String get sortBy => _ar ? 'ترتيب حسب' : 'Sort by';
  static String get sortRelevance => _ar ? 'الأكثر صلة' : 'Relevance';
  static String get sortPriceLow => _ar ? 'السعر: من الأقل' : 'Price: Low';
  static String get sortPriceHigh => _ar ? 'السعر: من الأعلى' : 'Price: High';
  static String get sortName => _ar ? 'الاسم' : 'Name';
  static String get priceRange => _ar ? 'نطاق السعر' : 'Price range';
  static String get all => _ar ? 'الكل' : 'All';
  static String get reset => _ar ? 'إعادة تعيين' : 'Reset';

  // ---------- Categories tab ----------
  static String get noCategories =>
      _ar ? 'لا توجد تصنيفات بعد' : 'No categories yet';
  static String get categoriesSoon => _ar
      ? 'ستظهر التصنيفات هنا عند إضافتها'
      : 'Categories will appear here once they are added';
  static String get noProductsYet =>
      _ar ? 'لا توجد منتجات بعد' : 'No products yet';
  static String get homeCatalogEmptyHint => _ar
      ? 'ستظهر المشروبات هنا عند جاهزية القائمة.'
      : 'Drinks will appear here once the menu is ready.';
  static String productsIn(String label) => _ar
      ? 'ستظهر المنتجات في $label هنا'
      : 'Products in $label will appear here';
  static String get couldNotLoadCategories =>
      _ar ? 'تعذر تحميل التصنيفات' : 'Could not load categories';
  static String get categoriesDataMayBeOutdated => _ar
      ? 'قد تكون معلومات التصنيفات قديمة. الأسعار والتوفر يحتاجان إلى تحديث من الخادم.'
      : 'Category information may be out of date. Prices and availability need a server refresh.';
  static String get couldNotLoadBranches =>
      _ar ? 'تعذر تحميل الفروع' : 'Could not load branches';

  /// A banner or a notification can name a category the catalogue no longer has -
  /// deleted or unpublished between the two reads. "No categories yet" would
  /// claim the shop has none, and the products themselves are not what is
  /// missing here.
  static String get categoryUnavailable => _ar
      ? 'هذا التصنيف غير متاح حالياً'
      : 'This category is not available right now';

  // ---------- Product details ----------
  static String get productDetails => _ar ? 'تفاصيل المنتج' : 'Product Details';
  static String get totalPrice => _ar ? 'السعر الإجمالي' : 'Total Price';
  static String get addToCart => _ar ? 'أضف إلى السلة' : 'Add to Cart';
  static String get unavailable => _ar ? 'غير متوفر' : 'Unavailable';
  static String get quantity => _ar ? 'الكمية' : 'Quantity';
  static String get quantityIncrease =>
      _ar ? 'زيادة الكمية' : 'Increase quantity';
  static String get quantityDecrease =>
      _ar ? 'تقليل الكمية' : 'Decrease quantity';
  static String get clearSearch => _ar ? 'مسح البحث' : 'Clear search';
  static String caloriesValue(int value) =>
      _ar ? '$value سعرة حرارية' : '$value kcal';
  static String get caloriesUnavailable =>
      _ar ? 'السعرات الحرارية غير مسجلة' : 'Calories not provided';
  static String get goesWellWith => _ar ? 'يتماشى معه' : 'Goes well with';
  static String get addedToCart =>
      _ar ? 'تمت الإضافة إلى السلة' : 'Added to cart';
  static String get adding => _ar ? 'جارٍ الإضافة...' : 'Adding...';
  static String get added => _ar ? 'تمت الإضافة' : 'Added';
  static String get failedToAddToCart =>
      _ar ? 'تعذر الإضافة إلى السلة' : 'Could not add to cart';
  static String addedProductToCart(String name) =>
      _ar ? 'تمت إضافة $name إلى السلة' : '$name added to cart';
  static String get unavailableNow => _ar
      ? 'هذا الخيار غير متوفر حاليًا'
      : 'This combination is not available right now';
  static String chooseOption(String name) =>
      _ar ? 'يجب اختيار $name' : 'Please choose $name';
  static String maxOption(int max, String name) => _ar
      ? 'يمكنك اختيار $max فقط من $name'
      : 'You can pick at most $max for $name';

  // ---------- Cart ----------
  static String get cart => navCart;
  static String get cartEmpty => _ar ? 'سلتك فارغة' : 'Your cart is empty';
  static String get cartEmptyHint => _ar
      ? 'أضف قهوتك المفضلة من القائمة'
      : 'Add your favorite coffee from the menu';
  static String get browseMenu => _ar ? 'تصفح القائمة' : 'Browse menu';
  static String get subTotal => _ar ? 'المجموع الفرعي' : 'Sub-Total';
  static String get totalCost => _ar ? 'التكلفة الإجمالية' : 'Total Cost';
  static String get promoCode => _ar ? 'كود الخصم' : 'Promo Code';
  static String get clearPromoCode =>
      _ar ? 'مسح كود الخصم' : 'Clear promo code';
  static String get proceedToCheckout =>
      _ar ? 'إتمام الطلب' : 'Proceed to Checkout';
  static String removedFromCart(String name) =>
      _ar ? 'تمت إزالة $name' : 'Removed $name';
  static String get undo => _ar ? 'تراجع' : 'Undo';
  static String get cartSyncFailed => _ar
      ? 'تعذّر حفظ السلة على الخادم. سنعيد المحاولة تلقائيًا.'
      : 'The cart could not be saved on the server. We will retry automatically.';
  static String get couldNotLoadCart =>
      _ar ? 'تعذّر تحميل السلة' : 'The cart could not be loaded';

  /// The cart's line cap belongs to the cart's state layer; the sentence carries
  /// the number it was given so the two can never disagree.
  static String cartLineLimitReached(int limit) => _ar
      ? 'لا يمكن للسلة حمل أكثر من $limit صنفًا'
      : 'The cart cannot hold more than $limit lines';
  static String get favoritesSyncFailed => _ar
      ? 'تعذّر حفظ المفضلة على الخادم. سنعيد المحاولة تلقائيًا.'
      : 'The favorites could not be saved on the server. '
            'We will retry automatically.';

  // ---------- Checkout ----------
  static String get checkout => _ar ? 'الدفع' : 'Checkout';
  static String get pickupBranch => _ar ? 'فرع الاستلام' : 'Pickup Branch';
  static String get shippingAddress =>
      _ar ? 'عنوان التوصيل' : 'Shipping Address';
  static String get orderList => _ar ? 'قائمة الطلب' : 'Order List';
  static String get checkoutOrderSummary =>
      _ar ? 'ملخص الطلب' : 'Order summary';
  static String get continueToPayment =>
      _ar ? 'المتابعة للدفع' : 'Continue to Payment';
  static String get checkoutQuoteUnavailable => _ar
      ? 'تعذّر تحديث الأسعار من الخادم. أعد المحاولة قبل متابعة الدفع.'
      : 'Could not refresh prices from the server. Retry before continuing.';
  static String get checkoutEstimatedTotal =>
      _ar ? 'الإجمالي التقديري' : 'Estimated total';
  static String get checkoutPriceEstimatePending => _ar
      ? 'الأسعار تقديرية حتى يؤكدها الخادم.'
      : 'These are estimates until the server confirms your prices.';
  static String get confirmPayment => _ar ? 'تأكيد الدفع' : 'Confirm Payment';
  static String get confirmingOrder =>
      _ar ? 'جارٍ تأكيد الطلب...' : 'Confirming order...';
  static String get orderFailed => _ar
      ? 'تعذّر إتمام الطلب. حاول مرة أخرى.'
      : 'Could not place the order. Please try again.';
  static String get checkoutRequestTimedOut => _ar
      ? 'تأخر رد الخادم. أعد المحاولة بنفس السلة للتحقق من الطلب دون إنشاء طلب مكرر.'
      : 'The server response took too long. Retry with the same cart to check the order without creating a duplicate.';
  static String get checkoutPhoneUnverified => _ar
      ? 'يرجى توثيق رقم هاتفك من الملف الشخصي قبل إتمام الطلب.'
      : 'Verify your phone number in your profile before placing this order.';
  static String get checkoutContactPhoneRequired => _ar
      ? 'أضف رقم تواصل صالحًا إلى ملفك الشخصي لمتابعة الطلب.'
      : 'Add a valid contact number to your profile to continue checkout.';
  static String get checkoutAddContactPhone =>
      _ar ? 'إضافة رقم تواصل' : 'Add contact number';
  static String get checkoutCartChanged => _ar
      ? 'تغيّرت السلة أو الأسعار. حدّث ملخص الطلب ثم حاول مرة أخرى.'
      : 'Your cart or prices changed. Refresh the order summary and try again.';
  static String get addAddressName =>
      _ar ? 'من فضلك أدخل اسم العنوان' : 'Please enter an address name';
  static String get addAddressLocation =>
      _ar ? 'من فضلك أدخل موقعك' : 'Please enter your location';
  static String get enterLocation => _ar ? 'أدخل موقعك' : 'Enter your location';
  static String get eReceipt => _ar ? 'الإيصال' : 'E-Receipt';
  static String get noReceipt => _ar ? 'لا يوجد إيصال بعد' : 'No receipt yet';
  static String get receiptHint => _ar
      ? 'سيظهر إيصال طلبك الأخير هنا'
      : 'Your latest order receipt will appear here';
  static String get goToMain => _ar ? 'إلى الرئيسية' : 'Go to main page';
  static String get useCurrentLocation =>
      _ar ? 'استخدام موقعي الحالي' : 'Use my current location';
  static String get locationUnavailable => _ar
      ? 'تعذّر تحديد موقعك. تأكد من تفعيل خدمة الموقع أو حدّد المكان على الخريطة.'
      : "Couldn't get your location. Turn location services on, or pick a spot on the map.";

  /// Why a position could not be used.
  ///
  /// Each case needs a different action from the customer, so they are separate
  /// strings rather than one shared apology. Which case is showing is decided
  /// by the location feature (`LocationFailure.userMessage`), because core must
  /// not know that type; the wording always stays here.
  static String get locationServicesDisabled => _ar
      ? 'خدمة الموقع مغلقة. شغّلها ثم حاول مرة أخرى.'
      : 'Location is off. Turn it on and try again.';

  static String get locationPermissionNeeded => _ar
      ? 'التطبيق يحتاج صلاحية الموقع لتحديد عنوانك.'
      : 'The app needs location permission to find your address.';

  static String get locationPermissionPermanentlyDenied => _ar
      ? 'صلاحية الموقع مرفوضة نهائيًا. فعّلها من إعدادات التطبيق.'
      : 'Location permission is permanently denied. Enable it in app settings.';

  static String get locationTimeout => _ar
      ? 'ما قدرناش نحدد موقعك في الوقت المناسب. جرّب مكانًا مفتوحًا.'
      : "We couldn't fix your position in time. Try somewhere more open.";

  static String get locationNoFix => _ar
      ? 'تعذّر تحديد موقعك حاليًا. حدّد المكان على الخريطة يدويًا.'
      : 'Could not get your position. Pick a spot on the map.';

  /// Opens the app's settings page, for the one case that only Settings fixes.
  static String get openSettings => _ar ? 'فتح الإعدادات' : 'Open settings';
  static String get searchLocation =>
      _ar ? 'ابحث عن موقعك' : 'Search your location';
  static String get addressNameHint =>
      _ar ? 'اسم العنوان (مثال: المنزل)' : 'Address name (e.g. Home)';
  static String get totalToPay => _ar ? 'الإجمالي للدفع' : 'Total to pay';
  static String get orderReceivedAwaitingPayment => _ar
      ? 'تم استلام طلبك — الدفع عند الاستلام'
      : 'Order received — payment on delivery';
  static String get demoContactPhoneRequired => _ar
      ? 'أضف رقم جوال صالحًا إلى ملفك الشخصي كبيانات تواصل لإكمال العرض.'
      : 'Add a valid contact phone to your profile to continue this demo.';
  static String get demoModeNotice => _ar
      ? 'وضع عرض: لن يُنشأ طلب أو حجز حقيقي ولن تُجرى أي عملية دفع.'
      : 'Demo Mode: no real order, reservation, or payment will be created.';
  static String get demoPaymentCash =>
      _ar ? 'محاكاة الدفع عند الاستلام' : 'Simulated cash on delivery';
  static String get demoPaymentSandbox =>
      _ar ? 'محاكاة الدفع في بيئة الاختبار' : 'Sandbox payment simulation';
  static String get demoPaymentOptions =>
      _ar ? 'خيارات الدفع التجريبية' : 'Demo payment options';
  static String get demoCompletionTitle =>
      _ar ? 'اكتمل العرض التجريبي' : 'Demo completed';
  static String demoCompletionReference(String reference) =>
      _ar ? 'مرجع العرض: $reference' : 'Demo reference: $reference';
  static String get demoCompletionIsolation => _ar
      ? 'تم حفظه كسجل تجريبي معزول. لم يُنشأ طلب أو حجز أو إيصال حقيقي ولم يتم تحصيل أي مبلغ.'
      : 'Saved as an isolated demo record. No live order, booking, receipt, or charge was created.';
  static String get paymentSuccess =>
      _ar ? 'تم الدفع بنجاح!' : 'Payment Successful!';
  static String get thankYouPurchase =>
      _ar ? 'شكرًا لشرائك.' : 'Thank you for your purchase.';
  static String get viewEReceipt => _ar ? 'عرض الإيصال' : 'View E-Receipt';
  static String get fulfillmentMethod =>
      _ar ? 'طريقة الاستلام' : 'Fulfillment Method';
  static String get pickupMethod => _ar ? 'استلام من الفرع' : 'Pickup';
  static String get pickupImmediate =>
      _ar ? 'استلام فوري' : 'As soon as possible';
  static String get pickupSchedule =>
      _ar ? 'جدولة استلام اليوم' : 'Schedule today';
  static String get pickupNoSlots => _ar
      ? 'لا توجد مواعيد استلام متبقية اليوم'
      : 'No pickup times remaining today';
  static String get pickupNoDays => _ar
      ? 'لا توجد مواعيد استلام متبقية اليوم'
      : 'No pickup times remaining today';
  static String get pickupDaysLoadFailed => _ar
      ? 'تعذر تحميل مواعيد الاستلام. حاول مرة أخرى.'
      : 'Could not load pickup times. Try again.';
  static String get pickupScheduleRequired => _ar
      ? 'اختر موعد الاستلام المجدول أو اختر الاستلام الفوري'
      : 'Choose a scheduled pickup time or select immediate pickup';
  static String get pickupChooseTime =>
      _ar ? 'اختر وقت الاستلام' : 'Choose pickup time';
  static String get pickupClockHint => _ar
      ? 'حرّك عقارب الساعة لأي وقت يناسبك، وسنأخذ أقرب موعد متاح بعده اليوم'
      : 'Set the clock to any time that suits you; we will take the next available slot after it today';
  static String get pickupNoSlotsAfterTime => _ar
      ? 'لا توجد مواعيد متاحة بعد هذا الوقت اليوم، اختر وقتًا أبكر'
      : 'No slots are available after that time today — pick an earlier time';
  static String get reorderOptionsUnavailable => _ar
      ? 'بعض اختيارات المنتجات تغيرت أو لم تعد متاحة؛ لن نضيفها حتى تراجعها من صفحة المنتج.'
      : 'Some product options changed or are unavailable. Those items were skipped so you can review them on the product page.';
  static String get deleteAccountTitle => _ar ? 'حذف الحساب' : 'Delete account';
  static String get deleteAccountConfirmation => _ar
      ? 'سيتم حذف وصولك إلى الحساب وإخفاء بياناتك الشخصية فور تأكيد هويتك. ستبقى سجلات الطلبات والفواتير المطلوب الاحتفاظ بها محفوظة، ولا يمكن التراجع عن الحذف.'
      : 'After you verify your identity, account access will be removed and personal profile data anonymized immediately. Required order and invoice records will remain. This cannot be undone.';
  static String get deleteAccountDeleted =>
      _ar ? 'تم حذف الحساب' : 'Account deleted';
  static String get deleteAccountRequestFailed => _ar
      ? 'تعذر حذف الحساب الآن. حاول مرة أخرى.'
      : 'Could not delete the account now. Try again.';
  static String get deleteAccountPending =>
      _ar ? 'طلبك قيد الانتظار' : 'Request pending';
  static String get deleteAccountProcessing =>
      _ar ? 'جارٍ معالجة طلبك' : 'Request processing';
  static String get deleteAccountCompleted =>
      _ar ? 'اكتمل حذف الحساب' : 'Account deletion completed';
  static String get deleteAccountRejected => _ar
      ? 'تعذر حذف الحساب سابقًا. اضغط لمحاولة الحذف مجددًا.'
      : 'The previous attempt was not completed. Tap to try again.';
  static String get deleteAccountSubmitting =>
      _ar ? 'جارٍ حذف الحساب...' : 'Deleting account...';
  static String get deliveryMethod => _ar ? 'توصيل' : 'Delivery';
  static String get pickupSelectedFeeHint => _ar
      ? 'الاستلام من الفرع محدد. اختر التوصيل لإظهار العنوان واحتساب رسوم التوصيل.'
      : 'Branch pickup is selected. Choose delivery to show the address and calculate the delivery fee.';
  static String get deliveryZone => _ar ? 'منطقة التوصيل' : 'Delivery Zone';
  static String get selectDeliveryZone =>
      _ar ? 'اختر منطقة التوصيل' : 'Select a delivery zone';
  static String get deliveryUnavailable => _ar
      ? 'التوصيل غير متاح لهذا الفرع، اختر الاستلام أو غيّر الفرع.'
      : 'Delivery is unavailable for this branch. Choose pickup or another branch.';
  static String get deliveryNeedsBranch => _ar
      ? 'اختر الفرع أولاً لمعرفة هل التوصيل متاح.'
      : 'Choose a branch first to see whether delivery is available.';
  static String get deliveryAddressRequired => _ar
      ? 'أضف عنوان توصيل لإتمام الطلب.'
      : 'Add a delivery address to place the order.';
  static String get deliveryZoneRequired =>
      _ar ? 'اختر منطقة التوصيل.' : 'Select a delivery zone.';
  static String get deliveryMinimumNotMet => _ar
      ? 'قيمة السلة أقل من الحد الأدنى للتوصيل في هذه المنطقة.'
      : 'Your cart is below the delivery minimum for this zone.';
  static String get deliveryUnavailableError => _ar
      ? 'تعذر تحميل مناطق التوصيل. حاول مجددًا أو اختر الاستلام.'
      : "Couldn't load delivery zones. Try again or choose pickup.";
  static String get deliveryCheckingAvailability => _ar
      ? 'جارٍ التحقق من توفر التوصيل لهذا الفرع.'
      : 'Checking delivery availability for this branch.';
  static String get deliveryChoosePickup =>
      _ar ? 'اختر الاستلام لإتمام الطلب.' : 'Choose pickup to continue.';

  // ---------- Delivery areas ----------
  static String get deliveryOutOfZone => _ar
      ? 'منطقة التوصيل دي مش بنغطيها. اختر استلام من الفرع، أو غيّر عنوان التوصيل.'
      : "We don't deliver to this address. Choose pickup from the branch, or change your delivery address.";
  static String get deliveryOutOfZoneShort => _ar
      ? 'التوصيل غير متاح لهذا العنوان'
      : 'Delivery is not available for this address';
  static String get deliveryZoneFromAddress =>
      _ar ? 'المنطقة حسب عنوانك' : 'Area from your address';
  static String get deliveryChooseZoneManually =>
      _ar ? 'اختر منطقة التوصيل يدويًا' : 'Choose the delivery area manually';
  static String get deliveryZoneAutoUnavailable => _ar
      ? 'ما قدرناش نحدد منطقة موقعك. اخترها يدويًا.'
      : "We couldn't match your location to an area. Pick one manually.";
  static String get deliveryFreeOver =>
      _ar ? 'التوصيل مجاني للطلبات فوق' : 'Free delivery over';
  static String get deliveryPerKm => _ar ? 'حسب المسافة' : 'By distance';
  static String get deliveryFlatFee => _ar ? 'رسوم ثابتة' : 'Flat fee';
  static String get deliveryAlwaysFree =>
      _ar ? 'التوصيل مجاني' : 'Free delivery';
  static String deliveryDistanceAway(double km) =>
      _ar ? 'يبعد $km كم عن الفرع' : '$km km from the branch';
  static String get couponAppliesTo => _ar ? 'ينطبق على' : 'Applies to';
  static String get couponAppliesToAll =>
      _ar ? 'ينطبق على كل المنتجات' : 'Applies to everything in your cart';

  /// A scoped coupon discounts only the eligible items, so the figure is a
  /// percentage of those items and not of the whole basket.
  static String get couponScopeDiscountNote => _ar
      ? 'الخصم على المنتجات المؤهلة فقط، مش على كل السلة'
      : 'The discount applies to the eligible items only, not to your whole cart';

  /// The eligible-item caption with its counts written into the sentence.
  ///
  /// A widget that appended "(2/5)" after the Arabic label got the pair pushed
  /// to the other end of the line by the right-to-left run, so the numbers
  /// belong to the wording, not to the layout.
  static String couponEligibleInCartCount(int eligible, int total) => _ar
      ? '$eligible من $total منتجًا مؤهلًا في سلتك'
      : '$eligible of $total items in your cart are eligible';
  static String get couponDiscountBreakdown =>
      _ar ? 'تفصيل الخصم' : 'Discount breakdown';
  static String get subTotalDiscounted =>
      _ar ? 'إجمالي الخصم' : 'Total discount';
  static String get lineDiscount => _ar ? 'خصم هذا السطر' : 'Line discount';
  static String get originalPrice => _ar ? 'السعر الأصلي' : 'Original price';
  static String get discountedPrice =>
      _ar ? 'السعر بعد الخصم' : 'Price after discount';
  static String get couponBreakdown =>
      _ar ? 'تفصيل خصم الكوبون' : 'Coupon discount breakdown';

  /// The rule of a percentage coupon, e.g. `خصم 20% حتى 15.00` /
  /// `20% off up to 15.00`. [cappedAt] is the money already formatted.
  static String couponPercentOff(String percent, String? cappedAt) =>
      cappedAt == null
      ? (_ar ? 'خصم $percent%' : '$percent% off')
      : (_ar ? 'خصم $percent% حتى $cappedAt' : '$percent% off up to $cappedAt');

  /// The rule of a fixed-amount coupon, e.g. `خصم 10.00` / `10.00 off`.
  static String couponAmountOff(String amount) =>
      _ar ? 'خصم $amount' : '$amount off';
  static String get setDefaultCard =>
      _ar ? 'تعيين كافتراضية' : 'Set as default';
  static String get defaultCardBadge => _ar ? 'افتراضية' : 'Default';
  static String get payWithSavedCard =>
      _ar ? 'الدفع ببطاقة محفوظة' : 'Pay with a saved card';
  static String get chooseSavedCard => _ar ? 'اختر البطاقة' : 'Choose a card';
  static String get cardExpires => _ar ? 'تنتهي في' : 'Expires';
  static String get couponLineNotIncluded =>
      _ar ? 'مش من المنتجات المؤهلة' : 'Not an eligible item';
  static String get couponScopeCategories => _ar ? 'الأقسام' : 'categories';
  static String get couponScopeProducts => _ar ? 'المنتجات' : 'products';

  // ---------- Coupon rejection reasons ----------
  /// Why the server refused a coupon, named precisely.
  ///
  /// [scopeLabel] names what the coupon *would* have applied to, which is the
  /// part a customer actually needs: "this is an espresso coupon" explains
  /// itself, "does not apply to your items" does not. An empty label falls back
  /// to the generic wording.
  ///
  /// [legacyMessage] is the human-readable string older deployments return
  /// instead of a reason code, and is only consulted when [reasonCode] is
  /// absent or unrecognised.
  static String couponRejectedReason(
    String reasonCode,
    String scopeLabel, {
    String legacyMessage = '',
  }) => switch (reasonCode.trim()) {
    'not_found' => _ar ? 'كود الخصم غير صحيح' : 'That coupon code is not valid',
    'expired' => _ar ? 'انتهت صلاحية هذا الكود' : 'This coupon has expired',
    'min_order_not_met' =>
      _ar
          ? 'الطلب لم يصل للحد الأدنى المطلوب للكود'
          : "Your order is below this coupon's minimum",
    'fully_used' =>
      _ar ? 'تم استنفاد هذا الكود' : 'This coupon has been fully claimed',
    'user_limit_reached' =>
      _ar
          ? 'استخدمت هذا الكود بالحد المسموح لك'
          : 'You have already used this coupon the allowed number of times',
    'scope_category_no_match' =>
      scopeLabel.isEmpty
          ? _ar
                ? 'الكود مخصص لأقسام محددة مش في سلتك'
                : 'This coupon is limited to certain categories, none of which are in your cart'
          : _ar
          ? 'الكود مخصص لـ$scopeLabel، وده مش موجود في سلتك'
          : "This coupon is limited to $scopeLabel, which is not in your cart",
    'scope_product_no_match' =>
      scopeLabel.isEmpty
          ? _ar
                ? 'الكود مخصص لمنتجات محددة مش في سلتك'
                : 'This coupon is limited to certain products, none of which are in your cart'
          : _ar
          ? 'الكود مخصص لـ$scopeLabel، وده مش موجود في سلتك'
          : "This coupon is limited to $scopeLabel, which is not in your cart",
    // Legacy bridges and older deployments answer with a message rather than
    // a reason code; fall back to translating that.
    _ => couponRejected(
      legacyMessage.trim().isNotEmpty ? legacyMessage : reasonCode,
    ),
  };

  // ---------- Orders ----------
  static String get myOrders => _ar ? 'طلباتي' : 'My Orders';
  static String get orderDetails => _ar ? 'تفاصيل الطلب' : 'Order Details';
  static String get orderStatus => _ar ? 'حالة الطلب' : 'Order Status';
  static String get noOrders => _ar ? 'لا توجد طلبات هنا' : 'No orders here';
  static String get signInToSeeOrders =>
      _ar ? 'سجل الدخول لرؤية طلباتك' : 'Sign in to see your orders';
  static String get orderHistoryAccount =>
      _ar ? 'سجل الطلبات يخص حسابك' : 'Order history belongs to your account';
  static String get couldNotLoadOrders =>
      _ar ? 'تعذر تحميل الطلبات' : 'Could not load orders';
  static String get tryAgain => _ar ? 'حاول مجددًا' : 'Try again';
  static String get ordersEmptyHint => _ar
      ? 'ستظهر طلباتك بهذه الحالة هنا'
      : 'Your orders in this status will appear here';
  static String get cancelOrder => _ar ? 'إلغاء الطلب' : 'Cancel Order';
  static String get orderCancelled =>
      _ar ? 'تم إلغاء الطلب' : 'Order cancelled';
  static String get couldNotCancelOrder => _ar
      ? 'تعذر إلغاء الطلب. حاول مجددًا.'
      : 'Could not cancel the order. Try again.';
  static String get trackingId => _ar ? 'رقم التتبع' : 'Tracking ID';
  static String get reorderOrder => _ar ? 'اطلبه مرة أخرى' : 'Order again';
  static String get saveOrderAsList => _ar ? 'احفظ كقائمة' : 'Save as a list';
  static String get saveOrderAsListHint => _ar
      ? 'اكتب اسمًا يسهل تذكره مثل: طلبي الصباحي.'
      : 'Give it a memorable name, like “My morning order”.';
  static String get reorderReview => _ar
      ? 'راجع الأسعار والتوفر الحاليين قبل الإضافة إلى السلة.'
      : 'Review current prices and availability before adding to your cart.';
  static String get reorderFailed => _ar
      ? 'تعذر تحديث الأصناف والأسعار. حاول مرة أخرى.'
      : 'Could not refresh the items and prices. Please try again.';
  static String get reorderCartLoading => _ar
      ? 'السلة ما زالت تُحمّل. حاول بعد لحظة.'
      : 'Your cart is still loading. Please try again in a moment.';
  static String get reorderOptionsNote => _ar
      ? 'ملاحظات الأصناف محفوظة، لكن الاختيارات الإضافية القديمة تحتاج مراجعة في السلة.'
      : 'Item notes are kept, but old option selections need to be checked in the cart.';
  static String get reorderUnavailable =>
      _ar ? 'غير متاح حاليًا في القائمة' : 'No longer available in the menu';
  static String get reorderAddAvailable =>
      _ar ? 'أضف المتاح للسلة' : 'Add available items';
  static String reorderAdded(int added, int unavailable) => _ar
      ? 'أُضيف $added صنف إلى السلة، وتعذر إضافة $unavailable صنف غير متاح.'
      : 'Added $added items to your cart; $unavailable unavailable items were skipped.';

  /// The customer facing suffix of an order number. Database identifiers and
  /// payment references remain unchanged; only the label shown to the customer
  /// drops prefixes such as `ORD-2026-`.
  static String compactOrderNumber(String number) {
    final digits = number.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return number.trim();
    return digits.length > 6 ? digits.substring(digits.length - 6) : digits;
  }

  static String orderNumber(String number) {
    final displayNumber = compactOrderNumber(number);
    return _ar ? 'طلب رقم $displayNumber' : 'Order #$displayNumber';
  }

  static String get placed => _ar ? 'تم الطلب' : 'Placed';
  static String get itemsCount => _ar ? 'عدد الأصناف' : 'Items count';
  static String get trackOrder => _ar ? 'تتبع الطلب' : 'Track Order';

  /// The three buckets the order list groups by.
  static String get orderStatusActive => _ar ? 'قيد التنفيذ' : 'Active';
  static String get orderStatusCompleted => _ar ? 'مكتمل' : 'Completed';
  static String get orderStatusCancelled => _ar ? 'ملغي' : 'Cancelled';

  /// The tracking timeline, one label per server status.
  static String get trackingOrderPlaced =>
      _ar ? 'تم استلام الطلب' : 'Order placed';
  static String get trackingOrderConfirmed =>
      _ar ? 'تم تأكيد الطلب' : 'Order confirmed';
  static String get trackingPreparing => _ar ? 'قيد التحضير' : 'Preparing';
  static String get trackingReadyForDelivery =>
      _ar ? 'جاهز للتوصيل' : 'Ready for delivery';
  static String get trackingReadyForPickup =>
      _ar ? 'جاهز للاستلام' : 'Ready for pickup';
  static String get trackingOutForDelivery =>
      _ar ? 'خرج للتوصيل' : 'Out for delivery';
  static String get trackingCompleted => _ar ? 'مكتمل' : 'Completed';
  static String get estimatedDelivery =>
      _ar ? 'موعد الوصول التقديري' : 'Estimated arrival';
  static String get estimatedDeliveryNote => _ar
      ? 'موعد تقريبي حسب منطقة التوصيل، وقد يتغير حسب ضغط الطلبات.'
      : 'Approximate timing based on your delivery area; it may change with demand.';
  static String get leaveReview => _ar ? 'قيّم الطلب' : 'Leave Review';
  static String get addBundleToCart =>
      _ar ? 'أضف الباقة إلى السلة' : 'Add Bundle to Cart';
  static String redeemedReward(String name) =>
      _ar ? 'تم استبدال $name' : 'Redeemed $name';
  static String get howIsOrder => _ar ? 'كيف كان طلبك؟' : 'How is your order?';
  static String get overallRating =>
      _ar ? 'تقييمك العام' : 'Your overall rating';
  static String get addReview =>
      _ar ? 'أضف تقييمًا مفصلًا' : 'Add detailed review';
  static String get reviewHint =>
      _ar ? 'اكتب رأيك هنا...' : 'Write your review here...';
  static String get selectRating =>
      _ar ? 'من فضلك اختر تقييمًا' : 'Please select a rating';
  static String get reviewSubmitted =>
      _ar ? 'تم إرسال التقييم بنجاح' : 'Review submitted successfully';
  static String get reviewSubmitFailed => _ar
      ? 'لم يُرسل التقييم. تحقّق من اتصالك ثم حاول مجددًا'
      : 'The review was not sent. Check your connection and try again';
  static String rateStars(int stars) =>
      _ar ? 'تقييم $stars من 5' : 'Rate $stars of 5';
  static String get history => _ar ? 'السجل' : 'History';

  // ---------- Favorites ----------
  static String get favorites => navFavorites;
  static String get addToFavorites =>
      _ar ? 'إضافة إلى المفضلة' : 'Add to favorites';
  static String get removeFromFavorites =>
      _ar ? 'إزالة من المفضلة' : 'Remove from favorites';
  static String get noFavorites =>
      _ar ? 'لا توجد مفضلة بعد' : 'No favorites yet';
  static String get favoritesHint => _ar
      ? 'اضغط القلب على أي قهوة لحفظها هنا'
      : 'Tap the heart on any coffee to save it here';
  static String get couldNotLoadFavorites =>
      _ar ? 'تعذّر تحميل المفضلة' : 'The favorites could not be loaded';

  // ---------- Bundles ----------
  static String get noBundles => _ar ? 'لا توجد باقات بعد' : 'No bundles yet';
  static String get bundlesHint => _ar
      ? 'ستظهر الباقات هنا عند إضافتها'
      : 'Bundles will appear here once they are added';
  static String get bundlePrice => _ar ? 'سعر الباقة' : 'Bundle price';
  static String get originalTotal => _ar ? 'الإجمالي الأصلي' : 'Original total';
  static String get youSave => _ar ? 'وفّر' : 'Save';
  static String get whatsInside => _ar ? 'محتويات الباقة' : "What's inside";
  static String addedBundleToCart(String title) =>
      _ar ? 'تمت إضافة $title إلى السلة' : '$title added to cart';
  static String bundleNote(String title) =>
      _ar ? 'باقة: $title' : 'Bundle: $title';

  // ---------- Loyalty ----------
  static String get loyaltyPoints => _ar ? 'نقاط الولاء' : 'Loyalty Points';
  static String get couldNotLoadLoyalty => _ar
      ? 'تعذّر تحميل نقاط الولاء'
      : 'The loyalty wallet could not be loaded';
  static String points(int value) => _ar ? '$value نقطة' : '$value points';
  static String get pointsWord => _ar ? 'نقطة' : 'points';
  static String get redeem => _ar ? 'استبدال' : 'Redeem';
  static String get redeemingReward => _ar ? 'جارٍ الاستبدال' : 'Redeeming';
  static String get locked => _ar ? 'مغلق' : 'Locked';
  static String get keepCollectingToUnlock =>
      _ar ? 'واصل الجمع لفتح المكافآت' : 'Keep collecting to unlock rewards';
  static String get yourPointsUnlock =>
      _ar ? 'نقاطك تفتح' : 'Your points unlock';
  static String get keepCollecting => _ar ? 'واصل الجمع' : 'Keep collecting';
  static String loyaltyProductRewardsCount(int count) => _ar
      ? '$count منتجات متاحة للاستبدال'
      : '$count products available to redeem';
  static String loyaltyHistoryCount(int count) =>
      _ar ? '$count عملية' : '$count transactions';
  static String loyaltyShowMore(int count) =>
      _ar ? 'عرض المزيد ($count)' : 'Show more ($count)';
  static String get loyaltyShowAll => _ar ? 'عرض الكل' : 'View all';
  static String get loyaltyShowLess => _ar ? 'عرض أقل' : 'Show less';
  static String get loyaltyLoadMoreHistory =>
      _ar ? 'تحميل المزيد من السجل' : 'Load more history';
  static String get loyaltyAllRewards => _ar ? 'كل المكافآت' : 'All rewards';
  static String get loyaltyRedeemableProducts =>
      _ar ? 'المنتجات القابلة للاستبدال' : 'Redeemable products';
  static String get loyaltyRefreshCatalog =>
      _ar ? 'تحديث المكافآت' : 'Refresh rewards';
  static String loyaltyCatalogPointsBalance(int balance) => _ar
      ? 'رصيدك الحالي: $balance نقطة — استكشف المكافآت المتاحة والقادمة'
      : 'Your balance: $balance points — explore available and upcoming rewards';
  static String get loyaltyNoAvailableRewards => _ar
      ? 'لا توجد مكافآت يمكنك استبدالها الآن'
      : 'No rewards are redeemable yet';
  static String get loyaltyNoHistory =>
      _ar ? 'لا يوجد سجل نقاط حتى الآن' : 'No points activity yet';
  static String get loyaltyNoRewards => _ar
      ? 'لا توجد مكافآت متاحة حاليًا'
      : 'No rewards are available right now';
  static String get loyaltyBrowseMenu =>
      _ar ? 'استكشف القائمة' : 'Explore the menu';
  static String get yourBalance => _ar ? 'رصيدك' : 'Your Balance';
  static String get guestWalletDevice =>
      _ar ? 'محفظة الضيف على هذا الجهاز' : 'Guest wallet on this device';
  static String lifetimePoints(String tier, int points) =>
      _ar ? '$tier · $points نقطة تراكمية' : '$tier · $points lifetime points';
  static String get bestOffers =>
      _ar ? 'أفضل العروض لك' : 'Best offers for you';
  static String get loyaltyRewardNote => _ar ? 'مكافأة ولاء' : 'Loyalty reward';
  static String get notEnoughPoints =>
      _ar ? 'لا توجد نقاط كافية بعد' : 'Not enough points yet';
  static String earnRate(String formatted, String currencyCode) => _ar
      ? 'اكسب $formatted نقطة على كل $currencyCode في كل طلب'
      : 'Earn $formatted points for each $currencyCode on every order';
  static String get earnRateUnavailable =>
      _ar ? 'معدل الكسب غير متوفر' : 'Earn rate unavailable';
  static String loyaltyPointsUntilTier(int points, String tier) =>
      _ar ? 'تبقى $points نقطة للوصول إلى $tier' : '$points points to $tier';

  static String get authEmailNotConfirmed => _ar
      ? 'يرجى تأكيد بريدك الإلكتروني قبل تسجيل الدخول.'
      : 'Please confirm your email address before signing in.';
  static String get authTooManyRequests => _ar
      ? 'محاولات كثيرة جداً. يرجى الانتظار قليلاً والمحاولة مرة أخرى.'
      : 'Too many attempts. Please wait a moment and try again.';

  // ---------- Coupons ----------
  static String get coupon => _ar ? 'الكوبون' : 'Coupon';
  static String get copyCode => _ar ? 'نسخ الكود' : 'Copy Code';
  static String get noCoupons =>
      _ar ? 'لا توجد كوبونات حاليًا' : 'No coupons right now';

  /// What an empty offer list means, so it does not read as a failure.
  static String get noCouponsHint => _ar
      ? 'تظهر العروض الجديدة هنا عند توفرها.'
      : 'New offers appear here as soon as one is published.';
  static String get couldNotLoadCoupons =>
      _ar ? 'تعذر تحميل الكوبونات.' : 'Could not load the coupons.';
  static String get couponCheckFailed => _ar
      ? 'لم يتم التحقق من الكوبون للطلب الحالي. حدّث وحاول مرة أخرى.'
      : "Couldn't verify the coupon for the current cart. Refresh and try again.";
  static String get couponNotAppliedAtCheckout => _ar
      ? 'لم يُطبّق خصم الكوبون عند إتمام الطلب، وتم احتساب المبلغ بدون الخصم.'
      : 'The coupon discount could not be applied at checkout, so the order was placed without it.';
  static String get couponDiscountUpdated => _ar
      ? 'تم تحديث قيمة خصم الكوبون حسب الأسعار الحالية من الخادم.'
      : 'The coupon discount was updated using the server’s current prices.';
  static String codeCopied(String code) =>
      _ar ? 'تم نسخ الكود $code' : 'Code $code copied';

  /// The device refused the clipboard. The code stays readable, but the copy
  /// did not happen and the customer has to know before they leave the page.
  static String get couldNotCopyCode => _ar
      ? 'تعذر نسخ الكود على هذا الجهاز.'
      : 'The code could not be copied on this device.';

  /// The offers were re-read and failed: what is on screen may be old.
  static String get couponsOutdated => _ar
      ? 'تعذر تحديث العروض. قد تكون العروض المعروضة قديمة.'
      : 'The offers could not be refreshed. These offers may be out of date.';

  // ---------- Payment & cards ----------
  static String get payment => _ar ? 'الدفع' : 'Payment';
  static String get paymentSecureHeading =>
      _ar ? 'دفع آمن وسهل' : 'A secure, simple checkout';
  static String get paymentCardSubtitle => _ar
      ? 'أدخل بيانات البطاقة لإتمام طلبك بأمان'
      : 'Enter your card details to complete your order securely';
  static String get addCardSubtitle => _ar
      ? 'أضف بطاقة لاستخدامها في مشترياتك القادمة'
      : 'Save a card securely for your next purchase';
  static String get supportedCardNetworks =>
      _ar ? 'نقبل فيزا وماستركارد ومدى' : 'Visa, Mastercard and mada accepted';
  static String get madaCardNetworkOnly =>
      _ar ? 'بطاقات مدى فقط' : 'mada cards only';
  static String get shortCvvLabel => _ar ? 'رمز الأمان' : 'CVV';
  static String get cardSecurityHint => _ar
      ? 'بيانات البطاقة تُرسل بأمان لمعالج الدفع'
      : 'Card details are securely sent to the payment processor';
  static String get paymentMethod => _ar ? 'طريقة الدفع' : 'Payment Method';
  static String get paymentStatus => _ar ? 'حالة الدفع' : 'Payment status';
  static String get paymentPaid => _ar ? 'مدفوع' : 'Paid';
  static String get paymentAwaiting =>
      _ar ? 'بانتظار الدفع' : 'Awaiting payment';
  static String get shareReceipt => _ar ? 'مشاركة الإيصال' : 'Share receipt';
  static String get receiptPdfSaved =>
      _ar ? 'تم حفظ نسخة الإيصال الإلكترونية' : 'Receipt PDF copy saved';
  static String get invoicePdfSaved =>
      _ar ? 'تم حفظ نسخة الفاتورة الإلكترونية' : 'Invoice PDF copy saved';
  static String get receiptPdfSaveFailed =>
      _ar ? 'تعذر حفظ النسخة الإلكترونية' : 'Could not save the PDF copy';
  static String get receiptPdfShareFailed =>
      _ar ? 'تعذرت مشاركة نسخة الإيصال' : 'Could not share the receipt copy';
  static String get receiptQrCode =>
      _ar ? 'رمز QR لرقم الطلب' : 'QR code for the order number';
  static String get receiptCopyNotice => _ar
      ? 'نسخة إيصال للطلب وليست فاتورة ضريبية رسمية.'
      : 'Order receipt copy; this is not an official tax invoice.';
  static String get invoiceQrCode =>
      _ar ? 'رمز التحقق الإلكتروني للفاتورة' : 'Electronic invoice QR';
  static String get receiptCopied =>
      _ar ? 'تم نسخ نص الإيصال' : 'Receipt text copied';
  static String get couldNotCopyReceipt => _ar
      ? 'تعذر نسخ الإيصال على هذا الجهاز.'
      : 'The receipt could not be copied on this device.';
  static String get onlinePaymentUnavailable => _ar
      ? 'الدفع الإلكتروني غير متاح الآن. ارجع واختر طريقة دفع أخرى.'
      : 'Online payment is unavailable right now. Go back and choose another payment method.';
  static String get addCard => _ar ? 'إضافة بطاقة' : 'Add Card';
  static String get cardHolder => _ar ? 'اسم الحامل' : 'CARD HOLDER';
  static String get expires => _ar ? 'تنتهي في' : 'EXPIRES';
  static String get cardAdded =>
      _ar ? 'تمت إضافة البطاقة بنجاح' : 'Card added successfully';
  static String get creditDebitCard =>
      _ar ? 'بطاقة ائتمانية / مدى' : 'Credit & Debit Card';
  static String get morePaymentOptions =>
      _ar ? 'خيارات دفع أخرى' : 'More Payment Options';
  static String get noPaymentMethods => _ar
      ? 'لا توجد طريقة دفع متاحة الآن. حدّث القائمة أو تواصل مع الدعم.'
      : 'No payment methods are available right now. Refresh the list or contact support.';
  static String get onlinePaymentsBuildDisabled => _ar
      ? 'الدفع الإلكتروني غير متاح في هذه النسخة. يُرجى تحديث التطبيق أو التواصل مع الدعم.'
      : 'Online payments are unavailable in this version. Please update the app or contact support.';
  static String get noSavedCards =>
      _ar ? 'لا توجد بطاقات محفوظة بعد' : 'No saved cards yet';
  static String get couldNotLoadSavedCards => _ar
      ? 'تعذّر تحميل بطاقاتك المحفوظة'
      : 'Your saved cards could not be loaded';
  static String get couldNotLoadAccountDetails => _ar
      ? 'تعذّر تحميل بيانات حسابك'
      : 'Your account details could not be loaded';

  /// The first read of the checkout (its payment methods and zones) broke.
  static String get couldNotLoadCheckout => _ar
      ? 'تعذّر تحميل معلومات الدفع'
      : 'The payment information could not be loaded';

  /// A product page that never got its product.
  static String get couldNotLoadProduct =>
      _ar ? 'تعذّر تحميل هذا المنتج' : 'This product could not be loaded';
  static String get yourName => _ar ? 'اسمك' : 'YOUR NAME';
  static String get saveCard => _ar ? 'حفظ البطاقة' : 'Save Card';
  static String get paymentSucceededCardNotSaved => _ar
      ? 'تم الدفع، لكن لم يتم تأكيد حفظ البطاقة. راجع بطاقاتك المحفوظة.'
      : 'Payment succeeded, but saving the card was not confirmed. Check your saved cards.';
  static String get saveCardForFuture => _ar
      ? 'احفظ البطاقة لاستخدامها في المرات القادمة'
      : 'Save this card for future purchases';
  static String get cardHolderRequired =>
      _ar ? 'اسم حامل البطاقة مطلوب' : 'Card holder name is required';
  static String get validCardNumber =>
      _ar ? 'أدخل رقم بطاقة صحيحًا' : 'Enter a valid card number';
  static String get madaCardRequired =>
      _ar ? 'أدخل رقم بطاقة مدى صحيحًا' : 'Enter a valid mada card number';
  static String get invalidDate => _ar ? 'تاريخ غير صالح' : 'Invalid date';
  static String get cardBrandFallback => _ar ? 'بطاقة' : 'CARD';

  /// The name printed on the card. "Card holder" reads as the role; "Card holder
  /// name" reads as a form field asking for something else.
  static String get cardHolderName => _ar ? 'حامل البطاقة' : 'Card Holder';
  static String get cardNumber => _ar ? 'رقم البطاقة' : 'Card Number';
  static String get expiryFormatHint => _ar ? 'شهر/سنة' : 'MM/YY';
  static String cvvHint(int digits) =>
      _ar ? 'الرمز ($digits أرقام)' : 'CVV ($digits digits)';
  static String invalidCvvLength(int digits) => _ar
      ? 'الرمز المكوّن من $digits أرقام مطلوب'
      : 'CVV must be $digits digits';
  static String get invalidCvv =>
      _ar ? 'أدخل رمز البطاقة بشكل صحيح' : 'Enter a valid CVV';
  static String get cardExpired =>
      _ar ? 'البطاقة منتهية الصلاحية' : 'This card has expired';
  static String get savingCard =>
      _ar ? 'جارٍ حفظ البطاقة...' : 'Saving card...';
  static String get saveCardFailed => _ar
      ? 'تعذّر حفظ البطاقة. حاول مرة أخرى.'
      : 'Could not save the card. Please try again.';
  static String get cardVerificationPending => _ar
      ? 'لم نتمكن من تأكيد حفظ البطاقة بعد. أعد فتح البطاقات المحفوظة للتحقق قبل المحاولة مجددًا.'
      : 'We could not confirm the card yet. Reopen saved cards to check before trying again.';
  static String get cardDeleteFailed => _ar
      ? 'تعذّر حذف البطاقة. ما زالت محفوظة.'
      : 'The card could not be removed. It is still saved.';

  /// The card the list still shows is not on the account any more.
  ///
  /// Distinct from [cardDeleteFailed]: nothing failed — the customer (or a
  /// second device) already removed it, and the row on screen is stale.
  static String get cardAlreadyRemoved => _ar
      ? 'هذه البطاقة لم تعد محفوظة لديك.'
      : 'This card is no longer saved to your account.';

  static String get deleteCard => _ar ? 'حذف البطاقة' : 'Delete card';

  /// Says what the customer is about to lose, not just "are you sure".
  static String get deleteCardConfirm => _ar
      ? 'سيتم حذف هذه البطاقة المحفوظة ولن تستطيع الدفع بها بعد ذلك.'
      : 'This saved card will be removed and cannot be used to pay again.';
  static String get cardDeclined => _ar
      ? 'لم يتم قبول البطاقة. تحقق من البيانات أو جرّب بطاقة أخرى.'
      : "Your card wasn't accepted. Check the details or try another card.";
  static String get cardSaveNotAllowed =>
      _ar ? 'سجّل الدخول لحفظ البطاقات.' : 'Sign in to save cards.';

  /// The card provider is not reachable at all — a build/deploy problem.
  ///
  /// Deliberately not "try again later": retrying cannot fix a function that
  /// was never deployed, and that wording is what hid this in the first place.
  static String get cardSavingNotConfigured => _ar
      ? 'حفظ البطاقات غير متاح حالياً. برجاء المحاولة لاحقاً أو التواصل معنا.'
      : 'Saving cards is unavailable right now. Please try again later or contact us.';
  static String get addNewCard =>
      _ar ? '+ إضافة بطاقة جديدة' : '+ Add new card';
  static String get paymentProcessing => _ar
      ? 'جارٍ تنفيذ الدفع. سنوافيك بالتحديث.'
      : 'Payment is being processed. We will update you soon.';
  static String get paymentFailed => _ar
      ? 'تعذّر إتمام الدفع. حاول مرة أخرى.'
      : 'Payment could not be completed. Please try again.';
  static String get invalidCardDetails =>
      _ar ? 'أدخل بيانات بطاقة صحيحة' : 'Please enter valid card details';
  static String get tokenizationFailed => _ar
      ? 'تعذّر حفظ بيانات البطاقة. حاول مرة أخرى.'
      : 'Could not save the card details. Please try again.';
  static String get paymentNotCompleted =>
      _ar ? 'لم يتم إتمام الدفع.' : 'Payment was not completed.';
  static String get paymentCardNotRecognized => _ar
      ? 'لم يتعرف مويسر على البطاقة. راجع بياناتها أو استخدم بطاقة أخرى.'
      : 'Moyasar did not recognize this card. Check its details or use another card.';
  static String get paymentSandboxCardNotRecognized => _ar
      ? 'هذه البطاقة غير مقبولة في الدفع التجريبي. استخدم بطاقة اختبار معتمدة من مويسر ثم حاول مجددًا.'
      : 'This card is not accepted in test payments. Use an approved Moyasar test card and try again.';
  static String get paymentSandboxNotice => _ar
      ? 'دفع تجريبي: استخدم بطاقة اختبار مويسر، وليس بطاقة حقيقية. لن يتم خصم أموال فعلية.'
      : 'Test payment: use a Moyasar test card instead of a real card. No real money will be charged.';
  static String get paymentVerificationFailed =>
      _ar ? 'فشل التحقق من الدفع.' : 'Payment verification failed.';
  static String get paymentRetryLater => _ar
      ? 'تعذّر إتمام الدفع. حاول مرة أخرى.'
      : 'Payment failed. Please try again.';
  static String get paymentPreparationUnavailable => _ar
      ? 'تعذّر فتح الدفع. حاول مرة أخرى.'
      : 'Could not open payment. Please try again.';
  static String get stcPaySecureFast =>
      _ar ? 'دفع سريع وآمن' : 'Fast, secure payment';
  static String get paymentAmountDue => _ar ? 'المبلغ المطلوب' : 'Amount due';
  static String get stcVerifyPhone =>
      _ar ? 'تحقق من رقمك' : 'Verify your number';
  static String get stcPayWithProvider =>
      _ar ? 'ادفع باستخدام إس تي سي باي' : 'Pay with STC Pay';
  static String get stcOtpInstruction => _ar
      ? 'أدخل رمز التحقق المرسل إلى رقم الجوال لإكمال الدفع.'
      : 'Enter the verification code sent to your phone to complete payment.';
  static String get stcPhoneInstruction => _ar
      ? 'أدخل رقم جوالك المسجل في إس تي سي باي وسنرسل لك رمز تحقق.'
      : 'Enter the mobile number registered with STC Pay to receive a verification code.';
  static String get invalidSaudiPhone => _ar
      ? 'أدخل رقم جوال سعودي صحيحًا يبدأ بـ 05.'
      : 'Enter a valid Saudi mobile number starting with 05.';
  static String get invalidVerificationCode => _ar
      ? 'أدخل رمز التحقق المكوّن من 6 أرقام.'
      : 'Enter the 6-digit verification code.';
  static String get sendVerificationCode =>
      _ar ? 'إرسال رمز التحقق' : 'Send verification code';
  static String confirmStcPayment(String amount) =>
      _ar ? 'تأكيد الدفع · $amount' : 'Confirm payment · $amount';
  static String get changePhoneNumber =>
      _ar ? 'تغيير رقم الجوال' : 'Change phone number';
  static String get securePaymentData => _ar
      ? 'بيانات الدفع محمية ومشفرة'
      : 'Payment details are protected and encrypted';
  static String get verifyingPaymentCode => _ar ? 'جارٍ التحقق…' : 'Verifying…';
  static String get invalidStcOtp => _ar
      ? 'رمز التحقق غير صحيح. راجعه وحاول مرة أخرى.'
      : 'That code is incorrect. Check it and try again.';
  static String get stcOtpVerificationFailed => _ar
      ? 'تعذّر تأكيد رمز التحقق. راجعه وحاول مرة أخرى.'
      : 'We could not verify the code. Check it and try again.';
  static String get stcPaymentStartFailed => _ar
      ? 'تعذّر بدء الدفع عبر إس تي سي باي. تحقق من رقم الجوال وحاول مرة أخرى.'
      : 'We could not start STC Pay. Check the mobile number and try again.';
  static String get stcConnectionFailed => _ar
      ? 'تعذّر الاتصال بخدمة الدفع. تحقق من اتصالك وحاول مرة أخرى.'
      : 'Could not reach the payment service. Check your connection and try again.';

  // ---------- Auth ----------
  static String get signIn => _ar ? 'تسجيل الدخول' : 'Sign In';
  static String get signUp => _ar ? 'إنشاء حساب' : 'Sign Up';
  static String get signInRequired =>
      _ar ? 'يلزم تسجيل الدخول' : 'Sign in required';
  static String get signInOrCreateAccount => _ar
      ? 'يرجى تسجيل الدخول أو إنشاء حساب للمتابعة.'
      : 'Please sign in or create an account to continue.';
  static String get createAccount => _ar ? 'إنشاء حساب' : 'Create Account';
  static String get bundleLoadFailed => _ar
      ? 'تعذر تحميل تفاصيل الباقة. حاول مرة أخرى لاحقًا.'
      : 'Could not load bundle details. Please try again later.';
  static String get orSignUpWith => _ar ? 'أو سجل عبر' : 'Or sign up with';
  static String get orSignInWith => _ar ? 'أو ادخل عبر' : 'Or sign in with';
  static String get dontHaveAccount =>
      _ar ? 'ليس لديك حساب؟ ' : "Don't have an account? ";
  static String get didntReceiveCode =>
      _ar ? 'لم يصلك الكود؟ ' : "Didn't receive the code? ";
  static String get resend => _ar ? 'إعادة إرسال' : 'Resend';
  static String get codeSent =>
      _ar ? 'تم إرسال كود جديد' : 'A new code has been sent';
  static String get resetPassword =>
      _ar ? 'إعادة تعيين كلمة المرور' : 'Reset Password';
  static String get sendCode => _ar ? 'إرسال الكود' : 'Send Code';
  static String get sendResetLink =>
      _ar ? 'إرسال رابط التعيين' : 'Send Reset Link';
  static String get letsGetStarted => _ar ? 'لنبدأ' : "Let's Get Started";
  static String get yourCoffee => _ar ? 'قهوتك' : 'Your Coffee';
  static String get yourMoment =>
      _ar ? 'لحظتك، على طريقتك' : 'Your Moment, Your Way';
  static String get welcomeDescription => _ar
      ? 'اكتشف قهوتك المفضلة واجعل كل لحظة أجمل، كوبًا بعد كوب.'
      : 'Discover your favorite coffee and make every moment a little more special, one cup at a time.';
  static String get continueWithPhone => _ar ? 'برقم الهاتف' : 'phone number';
  static String get continueWithGoogle => _ar ? 'جوجل' : 'Google';
  static String get continueWithFacebook => _ar ? 'فيسبوك' : 'Facebook';
  static String get continueWithApple => _ar ? 'أبل' : 'Apple';

  static String get identityMethodsTitle =>
      _ar ? 'طرق تسجيل الدخول' : 'Sign-in methods';
  static String get identityMethodsSubtitle => _ar
      ? 'اربط طريقة أخرى للوصول إلى الحساب نفسه دون نقل بياناته.'
      : 'Add another way to access this same account without moving its data.';
  static String get identityMethodsUnavailable => _ar
      ? 'إدارة طرق تسجيل الدخول غير مفعّلة لهذا الإصدار بعد.'
      : 'Sign-in method management is not enabled for this app version yet.';
  static String get identityMethodsConsent => _ar
      ? 'أوافق على ربط مزوّد تسجيل الدخول بالحساب الحالي.'
      : 'I agree to link this sign-in provider to my current account.';
  static String get identityMethodsConsentRequired => _ar
      ? 'وافق على ربط مزود تسجيل الدخول أولاً.'
      : 'Agree to link the sign-in provider first.';
  static String get identityMethodsProofNote => _ar
      ? 'أكّد ملكيتك لطريقة تسجيل دخول موثّقة. رقم التواصل لا يثبت ملكية الحساب.'
      : 'Prove access to a verified sign-in method. A contact number does not prove account ownership.';
  static String get identityMethodsSendCode =>
      _ar ? 'إرسال رمز التأكيد' : 'Send verification code';
  static String get identityMethodsEnterCode =>
      _ar ? 'رمز التأكيد' : 'Verification code';
  static String get identityMethodsContinue =>
      _ar ? 'تأكيد ومتابعة' : 'Verify and continue';
  static String get identityMethodsLinked =>
      _ar ? 'مرتبط بالحساب' : 'Linked to this account';
  static String get identityMethodsUpdated =>
      _ar ? 'تم تحديث طرق تسجيل الدخول.' : 'Sign-in methods updated.';
  static String get identityMethodsSessionRecovery => _ar
      ? 'تعذر استعادة جلسة تسجيل الدخول. سجّل الدخول مجددًا قبل تغيير الطرق.'
      : 'The sign-in session could not be recovered. Sign in again before changing methods.';
  static String get identityMethodEmailPassword =>
      _ar ? 'البريد الإلكتروني وكلمة المرور' : 'Email and password';
  static String get identityMethodsCodeSent => _ar
      ? 'أرسلنا رمزًا إلى طريقة تسجيل الدخول الموثّقة.'
      : 'We sent a code to your verified sign-in method.';
  static String get identityMethodsLink => _ar ? 'ربط' : 'Link';
  static String get identityMethodsUnlink => _ar ? 'إزالة' : 'Remove';
  static String get identityMethodsConfirmUnlink => _ar
      ? 'سيؤدي هذا إلى إزالة طريقة تسجيل الدخول من الحساب. هل تريد المتابعة؟'
      : 'This removes the sign-in method from this account. Continue?';
  static String get identityMethodsKeep => _ar ? 'إبقاء' : 'Keep';
  static String get identityMethodsUnlinkAction =>
      _ar ? 'إزالة الطريقة' : 'Remove method';
  static String get identityMethodsLoadFailed => _ar
      ? 'تعذر تحميل طرق تسجيل الدخول. حاول مجددًا.'
      : 'Could not load sign-in methods. Try again.';
  static String get identityMethodsProofUnavailable => _ar
      ? 'لا توجد طريقة تسجيل دخول موثّقة متاحة لإعادة التأكيد. أضف أو أكّد البريد الإلكتروني أولاً.'
      : 'No verified sign-in method is available for reauthentication. Add or verify email first.';
  static String get identityMethodsReauthRequired => _ar
      ? 'أكّد هويتك مجددًا قبل تغيير طرق تسجيل الدخول.'
      : 'Verify your identity again before changing sign-in methods.';
  static String get identityMethodsConflict => _ar
      ? 'طريقة تسجيل الدخول مرتبطة بحساب آخر. سجّل الدخول إلى ذلك الحساب لإدارته.'
      : 'That sign-in method belongs to another account. Sign into that account to manage it.';
  static String get identityMethodsProviderUnavailable => _ar
      ? 'مزود تسجيل الدخول غير مفعّل حاليًا.'
      : 'This identity provider is not enabled right now.';
  static String get identityMethodsWrongAccount => _ar
      ? 'تم إيقاف العملية لأن الحساب الحالي تغيّر. سجّل الدخول مجددًا.'
      : 'The operation stopped because the signed-in account changed. Sign in again.';
  static String get identityMethodsLastMethod => _ar
      ? 'لا يمكن إزالة آخر طريقة لتسجيل الدخول.'
      : 'You cannot remove the last sign-in method.';
  static String get identityMethodsOperationFailed => _ar
      ? 'تعذر تحديث طرق تسجيل الدخول. تحقق من الاتصال وحاول مجددًا.'
      : 'Could not update sign-in methods. Check your connection and try again.';
  static String get identityMethodsCodeInvalid => _ar
      ? 'رمز التأكيد غير صحيح أو انتهت صلاحيته.'
      : 'The verification code is invalid or expired.';

  static String get forgotPasswordQ =>
      _ar ? 'نسيت كلمة المرور؟' : 'Forget your password?';
  static String get emailRequired =>
      _ar ? 'البريد الإلكتروني مطلوب' : 'Email is required';
  static String get nameRequired => _ar ? 'الاسم مطلوب' : 'Name is required';
  static String get passwordRequired =>
      _ar ? 'كلمة المرور مطلوبة' : 'Password is required';
  static String get passwordsNoMatch =>
      _ar ? 'كلمتا المرور غير متطابقتين' : 'Passwords do not match';
  static String get createAccountSubtitle =>
      _ar ? 'أنشئ حسابك للبدء' : 'Create your account to get started';
  static String get emailHint => _ar ? 'البريد الإلكتروني' : 'Email';

  /// The sign-in identity is not a profile field: the server moves it only
  /// after the new address confirms.
  static String get emailNotEditableHere => _ar
      ? 'بريدك هو هويّة تسجيل الدخول، ولا يتغيّر من هذه الصفحة'
      : 'Your email is your sign-in identity and cannot be changed here';
  static String get nameHint => _ar ? 'الاسم' : 'Name';
  static String get passwordHint => _ar ? 'كلمة المرور' : 'Password';
  static String get confirmPasswordHint =>
      _ar ? 'تأكيد كلمة المرور' : 'Confirm Password';
  static String get newPasswordHint => _ar ? 'كلمة مرور جديدة' : 'New Password';
  static String get phoneHint => _ar ? 'رقم الهاتف' : 'Phone number';
  static String get alreadyHaveAccount =>
      _ar ? 'لديك حساب بالفعل؟ ' : 'Already have an account? ';
  static String get enterNewPassword => _ar
      ? 'أدخل كلمة المرور الجديدة بالأسفل'
      : 'Enter your new password below';
  static String get forgetPassword =>
      _ar ? 'نسيت كلمة المرور' : 'Forget Password';
  static String get signInWithPhone =>
      _ar ? 'تسجيل الدخول بالهاتف' : 'Sign In with Phone';
  static String get signInWithEmailCode =>
      _ar ? 'تسجيل الدخول بكود على البريد' : 'Sign in with an e-mail code';
  static String get emailAuthSubtitle => _ar
      ? 'أدخل بريدك الإلكتروني وسنرسل إليه كود تحقق مكونًا من 6 أرقام.'
      : 'Enter your e-mail address and we will send a 6-digit verification code to it.';
  static String get continueWithEmailCode => _ar
      ? 'المتابعة بكود على البريد الإلكتروني'
      : 'Continue with an e-mail code';
  static String emailOtpSentTo(String email) => _ar
      ? 'أرسلنا كود التحقق إلى $email'
      : 'We sent the verification code to $email';
  static String get rememberPasswordQ =>
      _ar ? 'تذكرت كلمة المرور؟ ' : 'Remember your password? ';
  static String get verificationCode =>
      _ar ? 'كود التحقق' : 'Verification Code';
  static String get enterSixDigitCode => _ar
      ? 'من فضلك أدخل الكود المكون من 6 أرقام'
      : 'Please enter the 6-digit code';
  static String get validPhoneNumber =>
      _ar ? 'أدخل رقم هاتف صحيحًا' : 'Enter a valid phone number';
  static String get phoneRequired =>
      _ar ? 'رقم الهاتف مطلوب' : 'Phone number is required';

  // ---------- Profile ----------
  static String get yourProfile => _ar ? 'حسابك' : 'Your Profile';
  static String get settingsSectionMyAccount => _ar ? 'حسابي' : 'My Account';
  static String get settingsSectionCoffeeLifestyle =>
      _ar ? 'القهوة ونمط الحياة' : 'Coffee & Lifestyle';
  static String get settingsSectionPreferencesSupport =>
      _ar ? 'التفضيلات والدعم' : 'Preferences & Support';
  static String get appearance => _ar ? 'المظهر' : 'Theme';
  static String get colorMode => _ar ? 'وضع الألوان' : 'Color mode';
  static String get font => _ar ? 'الخط' : 'Font';
  static String get fontDialogTitle => _ar ? 'نوع الخط' : 'Font family';
  static String get fontSample =>
      _ar ? 'أهلاً بك في قهوتنا المختصة' : 'Specialty coffee crafted daily';
  static String get lightTheme => _ar ? 'فاتح' : 'Light';
  static String get darkTheme => _ar ? 'داكن' : 'Dark';
  static String get settingsHintProfile =>
      _ar ? 'الاسم والصورة وبيانات التواصل' : 'Name, photo and contact details';
  static String get settingsHintIdentity => _ar
      ? 'طرق تسجيل الدخول المرتبطة بحسابك'
      : 'Sign-in methods linked to your account';
  static String get settingsHintAddresses =>
      _ar ? 'عناوين التوصيل المحفوظة' : 'Your saved delivery addresses';
  static String get settingsHintPayment =>
      _ar ? 'بطاقاتك المحفوظة للدفع السريع' : 'Saved cards for faster checkout';
  static String get settingsHintPlans => _ar
      ? 'باقات القهوة المتاحة للاشتراك'
      : 'Coffee plans available to subscribe to';
  static String get settingsHintMySubscription => _ar
      ? 'أكوابك المتبقية وسجل الاستهلاك'
      : 'Remaining cups and usage history';
  static String get settingsHintBundles => _ar
      ? 'باقاتك المجمعة الجاهزة لإعادة الطلب'
      : 'Your bundles, ready to reorder';
  static String get settingsHintReservations =>
      _ar ? 'حجوزات الطاولات والمناسبات' : 'Table and occasion reservations';
  static String get settingsHintNotifications => _ar
      ? 'تحكم في الإشعارات التي تصلك'
      : 'Control the notifications you receive';
  static String get settingsHintHelp =>
      _ar ? 'أسئلة شائعة وطريقة التواصل معنا' : 'FAQs and how to reach us';
  static String get settingsHintPrivacy =>
      _ar ? 'كيف نحمي بياناتك ونستخدمها' : 'How we protect and use your data';
  static String get settingsHintMemory =>
      _ar ? 'ما يتذكره المساعد عنك' : 'What the assistant remembers about you';
  static String get settingsSectionAccount => _ar ? 'الحساب' : 'Account';
  static String get settingsSectionActivity =>
      _ar ? 'طلباتك ومزاياك' : 'Orders & rewards';
  static String get settingsSectionPreferences =>
      _ar ? 'التفضيلات' : 'Preferences';
  static String get settingsSectionSupport =>
      _ar ? 'الدعم والخصوصية' : 'Support & privacy';
  static String get help => _ar ? 'المساعدة' : 'Help';
  static String get customerReviews =>
      _ar ? 'تقييمات العملاء' : 'Customer reviews';
  static String reviewsCount(int count) =>
      _ar ? '$count تقييم' : (count == 1 ? '1 review' : '$count reviews');
  static String averageOutOfFive(String average) =>
      _ar ? '$average من 5' : '$average out of 5';
  static String starRatingLabel(int stars) =>
      _ar ? 'تقييم $stars من 5 نجوم' : '$stars out of 5 stars';
  static String get noReviewsYet =>
      _ar ? 'لا توجد تقييمات بعد' : 'No reviews yet';
  static String get noReviewsHint => _ar
      ? 'التقييمات المنشورة من العملاء ستظهر هنا.'
      : 'Published customer reviews will appear here.';
  static String get verifiedPurchase =>
      _ar ? 'شراء موثّق' : 'Verified purchase';
  static String get reviewsLoadFailed =>
      _ar ? 'تعذر تحميل التقييمات.' : 'Could not load reviews.';
  static String get anonymousReviewer => _ar ? 'عميل' : 'Customer';

  static String get privacyPolicy => _ar ? 'سياسة الخصوصية' : 'Privacy Policy';
  static String get defaultAddress => _ar ? 'افتراضي' : 'Default';
  static String get setDefaultAddress =>
      _ar ? 'تعيين كافتراضي' : 'Set as default';
  static String get editAddress => _ar ? 'تعديل العنوان' : 'Edit address';
  static String get logOut => _ar ? 'تسجيل الخروج' : 'Log Out';
  static String get confirmLogout => _ar ? 'نعم، تسجيل الخروج' : 'Yes, Logout';
  static String get logoutConfirm => _ar
      ? 'هل أنت متأكد من تسجيل الخروج؟'
      : 'Are you sure you want to log out ?';

  /// Shown when the client sign-out itself fails. The customer stays signed in
  /// and the sign-out can be retried.
  static String get logoutFailed => _ar
      ? 'تعذّر تسجيل الخروج. حاول مرة أخرى.'
      : 'Could not sign you out. Please try again.';
  static String get faqTitle =>
      _ar ? 'الأسئلة الشائعة' : 'Frequently asked questions';
  static String get profilePicture =>
      _ar ? 'الصورة الشخصية' : 'Profile Picture';
  static String get fullNameHint => _ar ? 'الاسم الكامل' : 'Full Name';
  static String get firstNameHint => _ar ? 'الاسم الأول' : 'First Name';
  static String get lastNameHint => _ar ? 'الاسم الأخير' : 'Last Name';
  static String get profileUpdateFailed =>
      _ar ? 'فشل تحديث الملف الشخصي' : 'Profile update failed';
  static String get profilePhoneChangeUnavailable => _ar
      ? 'تم حفظ الاسم، لكن لم يتغير رقم الهاتف لأن التحقق عبر الرسائل غير مفعّل.'
      : 'Name saved, but the phone number was not changed because SMS verification is disabled.';
  static String get phoneNumberHint => phoneHint;
  static String get profileUpdated =>
      _ar ? 'تم تحديث الحساب بنجاح' : 'Profile updated successfully';
  static String get changePassword =>
      _ar ? 'تغيير كلمة المرور' : 'Change password';
  static String get currentPasswordHint =>
      _ar ? 'كلمة المرور الحالية' : 'Current password';
  static String get passwordMinLength =>
      _ar ? '٨ أحرف على الأقل' : 'At least 8 characters';
  static String get passwordChanged =>
      _ar ? 'تم تغيير كلمة المرور' : 'Password changed';
  static String get passwordChangeFailed => _ar
      ? 'تعذر تغيير كلمة المرور، تحقق من كلمة المرور الحالية'
      : 'Could not change the password. Check the current one.';
  static String get consumeSubscription =>
      _ar ? 'استهلاك اشتراك' : 'Consume a subscription';
  static String get qrTokenLabel =>
      _ar ? 'رمز QR أو أرقام الاستلام' : 'QR code or collection numbers';
  static String get productIdLabel => _ar ? 'معرّف المنتج' : 'Product id';
  static String get deduct => _ar ? 'خصم' : 'Deduct';
  static String get invalidQuantity =>
      _ar ? 'أدخل عدد أكواب صحيحًا' : 'Enter a whole number of cups';
  static String cupsRemaining(int remaining) =>
      _ar ? 'الأكواب المتبقية: $remaining' : 'Cups remaining: $remaining';
  static String get chooseFromGallery =>
      _ar ? 'اختر من المعرض' : 'Choose from gallery';
  static String get takePhoto => _ar ? 'التقط صورة' : 'Take a photo';
  static String get imagePickerFailed =>
      _ar ? 'تعذر فتح اختيار الصور' : "Couldn't open the image picker";
  static String get photoUploadFailed => _ar
      ? 'تعذر حفظ الصورة. حاول مرة أخرى.'
      : "Couldn't save the photo. Please try again.";
  static String get photoFormatUnsupported => _ar
      ? 'صيغة الصورة غير مدعومة. اختر صورة بصيغة مدعومة.'
      : 'That image format is not supported. Choose a JPG, PNG or WebP image.';
  static String get photoSaveFailed => _ar
      ? 'تم رفع الصورة لكن تعذر ربطها بالحساب.'
      : 'The photo was uploaded but could not be linked to your account.';
  static String get photoLoadFailed =>
      _ar ? 'تعذر تحميل الصورة' : "Couldn't load the photo";
  static String get photoSignInRequired => _ar
      ? 'سجّل الدخول أولاً لحفظ صورة الملف الشخصي.'
      : 'Sign in first to save a profile photo.';
  static String get language => _ar ? 'اللغة' : 'Language';

  /// الوضع الداكن، كما يظهر في صفحة الإعدادات وقيمته الحالية.
  static String get darkMode => _ar ? 'الوضع الداكن' : 'Dark mode';
  static String get darkModeOn => _ar ? 'مُفعّل' : 'On';
  static String get darkModeOff => _ar ? 'مُعطّل' : 'Off';

  /// The selected language as the tile's own value line. The tile's label
  /// already says "Language", so the value repeats nothing: it is the name of
  /// the language the screen is drawn in.
  static String languageValue(bool arabic) =>
      arabic ? arabicLanguage : englishLanguage;
  static String get arabicLanguage => _ar ? 'العربية' : 'Arabic';
  static String get englishLanguage => _ar ? 'الإنجليزية' : 'English';
  static String get myAddresses => _ar ? 'عناويني' : 'My Addresses';
  static String get noAddresses =>
      _ar ? 'لا توجد عناوين محفوظة بعد' : 'No saved addresses yet';
  static String get addressesHint => _ar
      ? 'أضف عناوينك لإتمام طلبات التوصيل إليها بشكل أسرع'
      : 'Add your addresses to check out delivery faster';
  static String get delete => _ar ? 'حذف' : 'Delete';
  static String get deleteAddress => _ar ? 'حذف العنوان' : 'Delete address';
  static String get deleteAddressConfirm =>
      _ar ? 'هل تريد حذف هذا العنوان؟' : 'Do you want to delete this address?';
  static String get addressSaveFailed => _ar
      ? 'تعذر حفظ العنوان. حاول مرة أخرى.'
      : 'Could not save the address. Please try again.';
  static String get addressDeleteFailed => _ar
      ? 'تعذر حذف العنوان. حاول مرة أخرى.'
      : 'Could not delete the address. Please try again.';
  static String get couldNotLoadAddresses =>
      _ar ? 'تعذّر تحميل العناوين' : 'The saved addresses could not be loaded';

  // ---------- Help / FAQ / policy ----------
  static String get couldNotLoadFaqs =>
      _ar ? 'تعذر تحميل الأسئلة.' : 'Could not load the questions.';
  static String get noFaqs => _ar ? 'لا توجد أسئلة متاحة' : 'No FAQs available';
  static String get couldNotLoadPolicy =>
      _ar ? 'تعذر تحميل السياسة.' : 'Could not load the policy.';
  static String get policyUnavailable =>
      _ar ? 'سياسة الخصوصية غير متوفرة.' : 'Privacy policy unavailable.';

  // ---------- Notifications ----------
  static String get notifications => _ar ? 'الإشعارات' : 'Notifications';
  static String get newBadge => _ar ? 'جديد' : 'New';
  static String get signInForNotifications =>
      _ar ? 'سجل الدخول لرؤية الإشعارات' : 'Sign in to see notifications';
  static String get orderUpdatesAccount => _ar
      ? 'تحديثات الطلبات تصل إلى حسابك'
      : 'Order updates arrive in your account';
  static String get couldNotLoadNotifications =>
      _ar ? 'تعذر تحميل الإشعارات' : 'Could not load notifications';
  static String get noNotifications =>
      _ar ? 'لا توجد إشعارات بعد' : 'No notifications yet';
  static String get notificationsHint =>
      _ar ? 'ستظهر تحديثات الطلبات هنا' : 'Order updates will appear here';
  static String get turnOnNotifications =>
      _ar ? 'تفعيل الإشعارات' : 'Turn on notifications';
  static String get turnOffNotifications =>
      _ar ? 'إيقاف الإشعارات' : 'Turn off notifications';
  static String get notificationsTurnedOn =>
      _ar ? 'تم تفعيل الإشعارات' : 'Notifications are on';
  static String get notificationsTurnedOff =>
      _ar ? 'تم إيقاف الإشعارات' : 'Notifications are off';
  static String get notificationPermissionDenied => _ar
      ? 'لم يُسمح بالإشعارات. فعّلها من إعدادات الهاتف.'
      : 'Notifications are not allowed. Turn them on in the phone settings.';
  static String get notificationPreferences =>
      _ar ? 'إعدادات الإشعارات' : 'Notification settings';
  static String get notificationPreferencesHint => _ar
      ? 'هذه المفاتيح تحدد ما يصلك فورًا على الهاتف أو في بريدك. قائمة الإشعارات داخل التطبيق تصل كاملة مهما كان اختيارك.'
      : 'These switches decide what reaches your phone or your mailbox at once. The in-app list arrives complete whatever you choose.';
  static String get preferenceEmail =>
      _ar ? 'رسائل البريد الإلكتروني' : 'E-mail messages';
  static String get preferenceEmailHint => _ar
      ? 'تصل إلى البريد المسجّل في حسابك، منفصلة تمامًا عن إشعارات الهاتف'
      : 'They arrive at the address on your account, apart from phone notifications';
  static String get preferenceOrderStatus =>
      _ar ? 'تحديثات الطلبات' : 'Order updates';
  static String get preferenceOrderStatusHint => _ar
      ? 'تغيّر حالة طلب عند الطهي أو التوصيل'
      : 'When an order starts cooking or is out for delivery';
  static String get preferencePromo =>
      _ar ? 'العروض والخصومات' : 'Offers and discounts';
  static String get preferencePromoHint =>
      _ar ? 'حملات المتجر والكوبونات' : 'Store campaigns and coupons';
  static String get preferenceLoyalty => _ar ? 'نقاط الولاء' : 'Loyalty points';
  static String get preferenceLoyaltyHint =>
      _ar ? 'إيداع النقاط والمكافآت' : 'Points earned and rewards';
  static String get preferenceSystem => _ar ? 'رسائل المتجر' : 'Store messages';
  static String get preferenceSystemHint =>
      _ar ? 'إشعارات عامة من المتجر' : 'General messages from the store';
  static String get preferenceNotSaved => _ar
      ? 'لم يُحفظ التغيير. تحقّق من الاتصال وحاول مجددًا.'
      : 'The change was not saved. Check the connection and try again.';
  static String get pushMarketingConsentTitle => _ar
      ? 'موافقات التسويق عبر الإشعارات'
      : 'Marketing permission for push notifications';
  static String get pushMarketingConsentHint => _ar
      ? 'تحتاج العروض التسويقية وإعلانات الولاء إلى موافقة منفصلة. يمكنك سحبها في أي وقت.'
      : 'Offers and loyalty campaigns need separate permission. You can withdraw it at any time.';
  static String get pushMarketingPromotions =>
      _ar ? 'موافقة العروض التسويقية' : 'Marketing offers permission';
  static String get pushMarketingPromotionsHint => _ar
      ? 'السماح بإرسال العروض والكوبونات التسويقية إلى هاتفك'
      : 'Allow promotional offers and coupons to reach your phone';
  static String get pushMarketingLoyalty =>
      _ar ? 'موافقة حملات الولاء' : 'Loyalty campaign permission';
  static String get pushMarketingLoyaltyHint => _ar
      ? 'السماح بإرسال الحملات التسويقية المتعلقة بالولاء'
      : 'Allow marketing campaigns about the loyalty program';
  static String get pushMarketingConsentUnavailable => _ar
      ? 'تعذّر تحميل موافقات التسويق من حسابك.'
      : 'Could not load marketing permissions from your account.';
  static String get pushMarketingConsentRetry =>
      _ar ? 'إعادة المحاولة' : 'Try again';

  /// The bell in the app bar offers this when a row still waits.
  static String get notificationMarkAllRead =>
      _ar ? 'تعليم الكل كمقروء' : 'Mark all as read';

  static String get notificationDeleteFailed => _ar
      ? 'تعذّر حذف الإشعار. حاول مرة أخرى.'
      : 'Could not delete the notification. Please try again.';
  static String notificationSelectionCount(int count) =>
      _ar ? 'تم تحديد $count' : '$count selected';
  static String get notificationSelectAll => _ar ? 'تحديد الكل' : 'Select all';
  static String get notificationCancelSelection =>
      _ar ? 'إلغاء التحديد' : 'Cancel selection';
  static String get notificationDeleteSelected =>
      _ar ? 'حذف المحدد' : 'Delete selected';
  static String get notificationDeleteAll =>
      _ar ? 'حذف كل الإشعارات' : 'Delete all notifications';
  static String get notificationDeleteAllConfirm => _ar
      ? 'هل تريد حذف جميع الإشعارات؟ لا يمكن التراجع عن هذا الإجراء.'
      : 'Delete all notifications? This action cannot be undone.';
  static String get notificationPreferencesLoadFailed => _ar
      ? 'تعذّر تحميل إعدادات الإشعارات من حسابك.'
      : 'Could not load notification settings from your account.';
  static String get notificationPushNotSaved => _ar
      ? 'تعذّر تفعيل الإشعارات. تحقق من صلاحية الهاتف والاتصال.'
      : 'Could not turn notifications on. Check phone permission and connection.';
  static String notificationDeletedCount(int count) =>
      _ar ? 'تم حذف $count إشعار' : 'Deleted $count notifications';

  /// Rows the server holds beyond the ones on screen.
  static String get notificationShowMore => _ar ? 'عرض المزيد' : 'Show more';

  static String get notificationDayToday => _ar ? 'اليوم' : 'Today';
  static String get notificationDayYesterday => _ar ? 'أمس' : 'Yesterday';

  /// The list is silent about the phone channel while the customer has never
  /// chosen: the banner asks, it does not accuse.
  static String get notificationPushPausedTitle => _ar
      ? 'الإشعارات متوقفة على هذا الهاتف'
      : 'Notifications are off on this phone';
  static String get notificationPushPausedHint => _ar
      ? 'فعّلها لتصلك تحديثات الطلب والعروض فورًا.'
      : 'Turn them on so order updates and offers reach you right away.';

  /// An order named by a notification that this account never placed.
  static String get orderNotInAccount =>
      _ar ? 'هذا الطلب ليس في حسابك' : 'This order is not in your account';
  static String get orderNotInAccountHint => _ar
      ? 'رقم الطلب لا يوجد بين طلبات هذا الحساب. تحقّق من الحساب أو راجع قائمة طلباتك.'
      : 'That order is not among this account\'s orders. Check the account or open your order list.';

  static String get skip => _ar ? 'تخطي' : 'Skip';

  // ---------- Banners ----------
  static String enjoyReward(String name) =>
      _ar ? 'استمتع بـ $name!' : 'Enjoy your $name!';

  // ---------- Assistant ----------
  static String get askAnything => _ar ? 'اسألني أي شيء؟' : 'Ask me anything?';
  static String get assistantTitle => _ar ? 'مساعد القهوة' : 'Coffee Assistant';
  static String get assistantOpenAction =>
      _ar ? 'فتح مساعد القهوة' : 'Open coffee assistant';
  static String get assistantSendMessage =>
      _ar ? 'إرسال الرسالة' : 'Send message';
  static String get open => _ar ? 'فتح' : 'Open';

  /// Under an answer that was read from the shop's own documents. Each source
  /// is its own line, so the heading is read once per link by a screen reader.
  static String get assistantSourcesHeading => _ar ? 'المصادر' : 'Sources';

  // ---------- Assistant memory ----------
  static String get assistantMemoryTitle =>
      _ar ? 'ذاكرة المساعد' : 'Assistant memory';
  static String get assistantMemorySubtitle => _ar
      ? 'عند التفعيل، تُحفظ محادثاتك وتفضيلاتك في حسابك ليستخدمها المساعد في تخصيص ردوده. تقدر توقف الذاكرة وتحذف المحفوظ في أي وقت.'
      : 'When enabled, your chats and preferences are saved to your account to personalise replies. You can turn memory off and delete saved data at any time.';
  static String get assistantMemoryEnable =>
      _ar ? 'السماح بتذكّر محادثاتي' : 'Let the assistant remember me';
  static String get assistantMemoryEmpty =>
      _ar ? 'لا شيء محفوظة بعد.' : 'Nothing has been remembered yet.';

  /// A device that is not signed in has no island to open, which is a different
  /// fact from an empty one.
  static String get assistantMemorySignedOut => _ar
      ? 'الذاكرة مرتبطة بحسابك. سجّل الدخول لتراها.'
      : 'Memory belongs to your account. Sign in to see it.';
  static String get assistantMemoryPrivate =>
      _ar ? 'معلومة خاصة (مشفّرة)' : 'Private detail (encrypted)';

  /// How the assistant reads a memory it kept: a stated fact is not a
  /// preference, and neither of them is a guess it made.
  static String assistantMemoryKind(String kind) => switch (kind) {
    'fact' => _ar ? 'حقيقة' : 'Fact',
    'preference' => _ar ? 'تفضيل' : 'Preference',
    'opinion' => _ar ? 'رأي' : 'Opinion',
    _ => _ar ? 'تخمين' : 'Guess',
  };

  static String get assistantMemoryDelete => _ar ? 'حذف' : 'Delete';
  static String get assistantFeedbackPositive =>
      _ar ? 'إجابة مفيدة' : 'Helpful answer';
  static String get assistantFeedbackNegative =>
      _ar ? 'إجابة غير مفيدة' : 'Unhelpful answer';
  static String get assistantFeedbackDialogTitle =>
      _ar ? 'ما الذي يحتاج إلى تصحيح؟' : 'What should be corrected?';
  static String get assistantFeedbackDialogHint =>
      _ar ? 'اكتب التصحيح إن رغبت، أو تخطَّ' : 'Add a correction, or skip';
  static String get assistantFeedbackSkip => _ar ? 'تخطَّ' : 'Skip';
  static String get assistantFeedbackSubmit => _ar ? 'إرسال' : 'Send';
  static String get assistantThinking =>
      _ar ? 'المساعد يجهز رده' : 'Assistant is preparing a reply';
  static String get assistantMemoryDeleteAll =>
      _ar ? 'حذف كل ذاكرتي' : 'Delete all my memory';
  static String get assistantMemoryDeletedAll => _ar
      ? 'تم حذف كل ما كان المساعد يعرفه عنك.'
      : 'Everything the assistant knew about you has been deleted.';
  static String get assistantMemoryOffWarning => _ar
      ? 'إيقاف الذاكرة يحذف كل ما حفظه المساعد عنك. لا يمكن التراجع.'
      : 'Turning memory off deletes everything the assistant kept about you. This cannot be undone.';

  /// Letting the assistant read outside the shop. Separate from memory: a
  /// customer may want the bot to remember them and still not want it browsing.
  static String get assistantWebSearchEnable =>
      _ar ? 'السماح بالبحث في الإنترنت' : 'Let the assistant search the web';
  static String get assistantWebSearchNote => _ar
      ? 'يقرأ المساعد صفحات الإنترنت عند الحاجة ويذكر روابطها مع الرد. ما يقرأه لا يُستخدم لتدريبه.'
      : 'The assistant reads web pages when it needs to and lists them with the answer. What it reads is never used to train it.';

  // ---------- Assistant conversations ----------
  /// The drawer of chats the customer already had. Each row is the question
  /// they opened it with, in their own words.
  static String get assistantNewChat => _ar ? 'محادثة جديدة' : 'New chat';
  static String get assistantContinueTask =>
      _ar ? 'استكمال المهمة' : 'Resume task';
  static String get assistantCancelTask => _ar ? 'إلغاء المهمة' : 'Cancel task';
  static String get assistantContinueTaskPrompt => _ar
      ? 'استكمل المهمة السابقة من آخر نقطة محفوظة.'
      : 'Continue the previous task from its last saved checkpoint.';
  static String get assistantTaskRunning =>
      _ar ? 'المهمة تعمل' : 'Task is running';
  static String get assistantTaskWaiting =>
      _ar ? 'المهمة متوقفة مؤقتًا' : 'Task is waiting';
  static String get assistantChatsHeading =>
      _ar ? 'محادثاتك السابقة' : 'Your previous chats';
  static String get assistantChatsTooltip =>
      _ar ? 'المحادثات' : 'Conversations';
  static String get assistantChatDelete =>
      _ar ? 'حذف المحادثة' : 'Delete this conversation';
  static String get assistantChatDeleted =>
      _ar ? 'تم حذف المحادثة.' : 'Conversation deleted.';
  static String get assistantEmptyHistory => _ar
      ? 'لسه في محادثة واحدة مفتوحة. اللي قبلها هيظهروا هنا.'
      : 'Nothing here yet. Chats you have already had will be listed here.';
  static String get assistantConversationSavedNotice => _ar
      ? 'محادثاتك تُحفظ على هذا الجهاز لتقدر ترجع لها. تفعيل ذاكرة المساعد يحفظ تفضيلاتك في حسابك.'
      : 'Your chats are saved on this device so you can return to them. Turn on assistant memory to save your preferences to your account.';
  static String get assistantDismissNotice =>
      _ar ? 'إخفاء التنبيه' : 'Dismiss notice';

  // ---------- Branch ----------
  static String get chooseBranch => _ar ? 'اختر الفرع' : 'Choose branch';

  // ---------- Onboarding ----------
  static String get noSlides =>
      _ar ? 'لا توجد شرائح تعريفية' : 'No onboarding slides';

  /// The three intro slides the first launch shows.
  static String get onBoardingCatalogTitle =>
      _ar ? 'كل ما تحب في مكان واحد' : 'Everything You Love, in One Place';
  static String get onBoardingCatalogBody => _ar
      ? 'اكتشف القهوة والمشروبات ومنتجاتك المفضلة بسهولة.'
      : 'Explore coffee, drinks, and your favorite products with ease.';
  static String get onBoardingPaymentTitle =>
      _ar ? 'ادفع بالطريقة التي تناسبك' : 'Pay Your Way';
  static String get onBoardingPaymentBody => _ar
      ? 'استمتع بتجربة دفع سهلة وآمنة لإكمال طلبك بكل راحة.'
      : 'Enjoy a smooth and secure payment experience every time you order.';
  static String get onBoardingAssistantTitle =>
      _ar ? 'مساعدك الذكي معك دائمًا' : 'Meet Your AI Assistant';
  static String get onBoardingAssistantBody => _ar
      ? 'احصل على اقتراحات ذكية واكتشف ما يناسب ذوقك بسهولة.'
      : 'Get smart recommendations and discover what matches your taste.';

  // ---------- Auth screens ----------
  static String get welcomeBackSubtitle =>
      _ar ? 'أهلًا بعودتك، كنا ننتظرك' : "Hi welcome back, you've been missed";
  static String get createAccountTitle => _ar ? 'حساب جديد' : 'Create Account';
  static String get forgotPasswordSubtitle => _ar
      ? 'أدخل بريدك الإلكتروني وسنرسل لك رابط إعادة التعيين'
      : "Enter your email and we'll send you a link to reset your password";
  static String get phoneAuthSubtitle => _ar
      ? 'أدخل رقم هاتفك وسنرسل لك كود تحقق'
      : "Enter your phone number and we'll send you a verification code";
  static String otpSentTo(String phone) => _ar
      ? 'أرسلنا كودًا مكونًا من 6 أرقام إلى $phone'
      : 'We sent a 6-digit code to $phone';

  // Auth failures. The provider's own English never reaches the customer.
  static String get authInvalidCredentials => _ar
      ? 'بيانات الدخول غير صحيحة، برجاء التحقق من الإيميل وكلمة المرور'
      : 'Wrong email or password. Please check and try again.';
  static String get authUserNotFound => _ar
      ? 'هذا الإيميل غير مسجل، برجاء إنشاء حساب أولًا'
      : 'This email is not registered. Please sign up first.';
  static String get authStaffAccount => _ar
      ? 'هذا الحساب خاص بالموظفين. برجاء تسجيل الدخول من تطبيق الإدارة.'
      : 'This is a staff account. Please sign in from the admin app.';
  static String get authUserDisabled => _ar
      ? 'هذا الحساب معطّل، برجاء التواصل مع الدعم'
      : 'This account is disabled. Please contact support.';
  static String get authEmailInUse => _ar
      ? 'هذا الإيميل مسجل بالفعل، برجاء تسجيل الدخول أو استخدام إيميل آخر'
      : 'This email is already registered. Sign in or use another email.';
  static String get authPhoneInUse => _ar
      ? 'رقم الهاتف مرتبط بحساب. سجّل الدخول أو استخدم استعادة الحساب.'
      : 'This phone is linked to an account. Sign in or recover your account.';
  static String get authWeakPassword => _ar
      ? 'كلمة المرور ضعيفة، برجاء استخدام كلمة مرور أطول وأكثر أمانًا'
      : 'Password is too weak. Please use a longer, stronger password.';
  static String get authInvalidEmail => _ar
      ? 'إيميل غير صحيح، برجاء إدخال إيميل صحيح'
      : 'Enter a valid email address.';
  static String get authEmailMustBeDeliverable => _ar
      ? 'استخدم بريدًا حقيقيًا يمكنك استقبال رسائل التحقق عليه.'
      : 'Use a real email inbox that can receive verification messages.';
  static String get authFailed => _ar
      ? 'حدث خطأ أثناء الدخول. حاول مرة أخرى.'
      : 'Something went wrong signing in. Please try again.';
  static String get authUnexpected => _ar
      ? 'حدث خطأ غير متوقع، برجاء المحاولة مرة أخرى.'
      : 'Something unexpected happened. Please try again.';

  /// Shown when Google Sign-In was refused because the OAuth client that
  /// matches this build's signing certificate is missing or misconfigured.
  static String get authGoogleUnavailable => _ar
      ? 'تعذّر تسجيل الدخول بحساب جوجل. برجاء المحاولة مرة أخرى.'
      : 'Google sign-in could not be completed. Please try again.';

  static String get authAppleUnavailable => _ar
      ? 'تسجيل الدخول عبر أبل غير متاح حاليًا. استخدم البريد الإلكتروني أو حاول لاحقًا.'
      : 'Apple sign-in is unavailable right now. Use email or try again later.';

  /// Shown when the service itself has no such sign-in method switched on, so
  /// the customer knows to use the door that is open rather than retrying.
  static String get authProviderNotEnabled => _ar
      ? 'هذه الطريقة لتسجيل الدخول غير مفعّلة حالياً. استخدم البريد الإلكتروني وكلمة المرور.'
      : 'This sign-in method is not available yet. Use your email and password instead.';

  static String get authPhoneOtpUnavailable => _ar
      ? 'تسجيل الدخول بالهاتف غير متاح حتى تفعيل خدمة الرسائل.'
      : 'Phone sign-in is unavailable until Taqnyat is active.';

  /// Shown when Google on the device refused the account — a certificate or
  /// client Google does not accept, or the account is signed out of the
  /// Google app. Distinct from [authGoogleUnavailable] because the customer
  /// cannot fix it by tapping again.
  static String get authGoogleRefused => _ar
      ? 'رفض جوجل هذا الحساب على الجهاز، ولم يتم التحقق منه. '
            'تأكد من أنك مسجّل الدخول في تطبيق جوجل، أو ادخل بالبريد الإلكتروني وكلمة المرور.'
      : 'Google could not verify this account on your device. '
            'Check that you are signed in to the Google app, or sign in with your email and password.';

  /// Shown when the phone holds no Google account at all, so the button can
  /// never work there — retrying is not the answer, adding an account is.
  static String get authGoogleNoAccount => _ar
      ? 'لا يوجد حساب جوجل مسجّل الدخول على هذا الجهاز. أضِف حسابًا من إعدادات جوجل، أو ادخل بالبريد الإلكتروني وكلمة المرور.'
      : 'There is no Google account signed in on this device. Add one in your Google settings, or sign in with your email and password.';

  /// Shown when the six-digit code no longer works: it went stale, or another
  /// code replaced it. Typing the same digits again cannot help, so the answer
  /// points at the button that can.
  static String get authOtpInvalid => _ar
      ? 'انتهت صلاحية هذا الكود أو كان غير صحيح. اطلب كودًا جديدًا.'
      : 'This code has expired or is not correct. Request a new one.';

  /// Shown when the message itself could not leave the backend — the provider
  /// refused, or its key is missing. The customer did nothing wrong and the
  /// number is not blocked, so the other door is named.
  static String get authSmsSendFailed => _ar
      ? 'تعذّر إرسال رسالة التحقق. حاول مرة أخرى بعد قليل '
            'أو سجّل الدخول بالبريد الإلكتروني وكلمة المرور.'
      : 'The verification message could not be sent. Try again in a moment, '
            'or sign in with your email and password.';

  /// تسليم البريد نفسه تعطل: الطلب وصل الخادم لكن رسالة التحقق لم تغادر
  /// لأن مزود البريد رفضها (Hook ‏502). العميل لم يخطئ ولا الكود فاسد،
  /// فلا تُقرأ كرفض دخول عام.
  static String get authEmailSendFailed => _ar
      ? 'تعذّر إرسال رسالة البريد حالياً. حاول مرة أخرى بعد قليل.'
      : 'The email could not be sent right now. Please try again in a moment.';

  /// Shown when the backend could not be reached at all. Distinct from
  /// [authFailed], which means the request itself was rejected.
  static String get authServiceUnavailable => _ar
      ? 'الخدمة غير متاحة حالياً. برجاء المحاولة لاحقاً.'
      : 'The service is unavailable right now. Please try again later.';
  static String get signUpEmailVerification => _ar
      ? 'تم إنشاء الحساب. يرجى التحقق من بريدك الإلكتروني لتأكيد حسابك.'
      : 'Account created. Please check your email to verify your account.';
  static String get passwordResetEmailSent => _ar
      ? 'إذا كان هذا البريد مسجلاً، فقد أرسلنا رابط إعادة تعيين كلمة المرور.'
      : 'If that email is registered, we sent a password reset link.';
  static String get passwordResetSuccess =>
      _ar ? 'تم تحديث كلمة المرور.' : 'Your password has been updated.';

  /// Shown when the reset screen is asked for a new password before the emailed
  /// link has ever been opened. The link, not this screen, authorises the
  /// change, so the customer needs to know which of the two they are missing.
  static String get authRecoveryLinkRequired => _ar
      ? 'افتح رابط إعادة التعيين الذي وصلك في بريدك أولاً، ثم أدخل كلمة المرور '
            'الجديدة. لا يمكن لهذه الشاشة تغيير كلمة المرور بدون الرابط.'
      : 'Open the reset link from your email first, then set the new password. '
            'This screen cannot change a password without that link.';

  // ---------- Coupons ----------
  static String get couponApplied =>
      _ar ? 'تم تطبيق كود الخصم' : 'Coupon applied';
  static String get checkingCoupon => _ar ? 'جارٍ التحقق...' : 'Checking...';
  static String get invalidCouponCode =>
      _ar ? 'كود الخصم غير صالح' : 'Invalid coupon code';

  /// Why the server refused a coupon.
  ///
  /// `validate_coupon` answers with fixed English codes. Showing those raw put
  /// English sentences — and no explanation — in an Arabic checkout, which read
  /// as the coupon silently vanishing.
  static String couponRejected(String code) => switch (code.trim()) {
    'code not valid' =>
      _ar ? 'كود الخصم غير صحيح' : 'That coupon code is not valid',
    'code expired' =>
      _ar ? 'انتهت صلاحية هذا الكود' : 'This coupon has expired',
    'minimum order not reached' =>
      _ar
          ? 'الطلب لم يصل للحد الأدنى المطلوب للكود'
          : 'Your order is below this coupon\'s minimum',
    'code fully used' =>
      _ar ? 'تم استنفاد هذا الكود' : 'This coupon has been fully claimed',
    'you already used this code' =>
      _ar
          ? 'استخدمت هذا الكود بالحد المسموح لك'
          : 'You have already used this coupon the allowed number of times',
    'code does not apply to your items' =>
      _ar
          ? 'هذا الكود لا ينطبق على المنتجات في سلتك'
          : 'This coupon does not apply to the items in your cart',
    _ => _ar ? 'كود الخصم غير صالح' : 'Invalid coupon code',
  };

  static String couponUsesLeft(int count) => _ar
      ? 'متبقي $count استخدام'
      : count == 1
      ? '1 use left'
      : '$count uses left';
  static String get couponNoUsesLeft =>
      _ar ? 'استخدمت هذا الكود بالحد المسموح' : 'You have used up this coupon';
  static String get couponAppliedBadge =>
      _ar ? 'مطبّق على طلبك' : 'Applied to your order';

  // ---------- Menu / product ----------
  static String get readMore => _ar ? 'اقرأ المزيد' : 'Read more';
  static String get readLess => _ar ? 'اقرأ أقل' : 'Read less';
  static String get productUnavailable =>
      _ar ? 'المنتج غير متاح' : 'Product unavailable';
  static String get productNoLongerAvailable =>
      _ar ? 'هذا المنتج لم يعد متاحًا' : 'This product is no longer available';

  // ---------- Orders ----------
  static String quantityLabel(int quantity) =>
      _ar ? 'الكمية: $quantity' : 'Qty: $quantity';
  static String get liveStatusFailed =>
      _ar ? 'تعذّر جلب حالة الطلب مباشرة' : 'Could not load live status';
  static String get removedProduct => _ar ? 'منتج محذوف' : 'Removed product';
  static String get addNewShippingAddress =>
      _ar ? '+ إضافة عنوان توصيل جديد' : '+ Add new shipping address';

  // ---------- Checkout ----------
  static String get selectBranchBeforePaying =>
      _ar ? 'اختر الفرع قبل الدفع.' : 'Select a branch before paying.';
  static String loyaltyPointsEarned(int points) => _ar
      ? 'لقد كسبت $points نقطة ولاء!'
      : 'You earned $points loyalty points!';

  // ---------- Loyalty ----------
  static String get selectBranchBeforeRedeeming => _ar
      ? 'اختر الفرع قبل استبدال هذه المكافأة.'
      : 'Select a branch before redeeming this reward.';
  static String get rewardRequiresAccount => _ar
      ? 'سجّل الدخول لاستبدال مكافآت الباقات والاشتراكات.'
      : 'Sign in to redeem bundle and subscription rewards.';
  static String rewardSubscriptionActivated(String name) =>
      _ar ? 'تم تفعيل اشتراك $name!' : 'Your $name subscription is active!';
  static String rewardOrderCreated(String name) => _ar
      ? 'تم إنشاء طلب مجاني لـ $name. تجده في طلباتك للاستلام من الفرع.'
      : 'A free order for $name was created. Find it in your orders for pickup at the branch.';
  static String get orderPurchaseLabel => _ar ? 'شراء طلب' : 'Order purchase';
  static String get rewardRedeemedLabel =>
      _ar ? 'تم استبدال المكافأة' : 'Reward redeemed';
  static String get pointsRefundedLabel =>
      _ar ? 'تم استرجاع النقاط' : 'Points refunded';
  static String get pointsExpiredLabel =>
      _ar ? 'انتهت صلاحية النقاط' : 'Points expired';
  static String get balanceAdjustmentLabel =>
      _ar ? 'تعديل في الرصيد' : 'Balance adjustment';
  static String get loyaltyActivityLabel =>
      _ar ? 'نشاط على النقاط' : 'Loyalty activity';

  /// The wallet was re-read and failed: the points on screen may be old.
  static String get couldNotRefreshWallet => _ar
      ? 'تعذر تحديث رصيدك. قد تكون النقاط المعروضة قديمة.'
      : 'Your wallet could not be refreshed. These points may be out of date.';

  /// A reward the server refused. Saying "not enough points" here would blame
  /// the customer for a failure that was on the network.
  static String get couldNotRedeemReward => _ar
      ? 'تعذر استبدال المكافأة. لم تُخصم نقاطك.'
      : 'The reward could not be redeemed. Your points were not spent.';

  /// The account tier, in the language the customer reads the app in.
  ///
  /// `user_points.tier` holds the column's own word; showing it raw printed
  /// `bronze` in an Arabic screen.
  static String tierLabel(String tier) => switch (tier) {
    'bronze' => _ar ? 'برونز' : 'Bronze',
    'silver' => _ar ? 'فضي' : 'Silver',
    'gold' => _ar ? 'ذهبي' : 'Gold',
    'platinum' => _ar ? 'بلاتيني' : 'Platinum',
    _ => tier,
  };

  // ---------- Subscriptions ----------
  static String get subscriptionPlans =>
      _ar ? 'باقات اشتراك القهوة' : 'Coffee subscription plans';
  static String get mySubscription => _ar ? 'اشتراكي' : 'My subscription';
  static String get allMySubscriptionsIntro =>
      _ar ? 'كل اشتراكاتك في مكان واحد' : 'All your subscriptions in one place';
  static String get reservationCancellationWindowClosed => _ar
      ? 'انتهت مهلة إلغاء الحجز، تواصل مع الفرع للمساعدة.'
      : 'The cancellation window has closed. Contact the branch for help.';
  static String get myBundles => _ar ? 'باقاتي الشخصية' : 'My Bundles';
  static String get createYourFirstPersonalBundle =>
      _ar ? 'أنشئ أول باقة شخصية' : 'Create your first personal bundle';
  static String get personalBundlesAreSavedLists => _ar
      ? 'اجمع منتجاتك المفضلة في قائمة واحدة وأضفها للسلة وقتما تريد.'
      : 'Save your favorite products together and add them to your cart anytime.';
  static String get personalBundleCurrentPriceNote => _ar
      ? 'هذه قائمة محفوظة وليست اشتراكًا. السعر تقديري حسب أسعار الفرع الحالية، ويظهر الإجمالي النهائي عند الدفع.'
      : 'This is a saved list, not a subscription. The estimate uses current branch prices; checkout shows the final total.';
  static String get personalBundleEditorPriceNote => _ar
      ? 'الباقة قائمة محفوظة وليست اشتراكًا. الأسعار الظاهرة تقديرية، والسعر النهائي يتحدد حسب الفرع عند الطلب.'
      : 'A personal bundle is a saved list, not a subscription. Prices are estimates; the branch sets the final price when you order.';
  static String get currentEstimate =>
      _ar ? 'السعر التقريبي' : 'Current estimate';
  static String get productBasePrice => _ar ? 'السعر الأساسي' : 'Base price';
  static String get addAtLeastOneBundleProduct => _ar
      ? 'أضف منتجًا واحدًا على الأقل للباقة.'
      : 'Add at least one product to the bundle.';
  static String get addBundleItemsToCart => _ar ? 'أضف للسلة' : 'Add to cart';
  static String get personalBundleProductsUnavailable => _ar
      ? 'بعض منتجات الباقة لم تعد متاحة في هذا الفرع.'
      : 'Some bundle products are no longer available at this branch.';
  static String get couldNotAddPersonalBundle => _ar
      ? 'تعذرت إضافة منتجات الباقة للسلة.'
      : 'Could not add the bundle items to your cart.';
  static String personalBundleAddedToCart(String name) => _ar
      ? 'تمت إضافة منتجات «$name» إلى السلة.'
      : 'Added "$name" to your cart.';
  static String get myReservations => _ar ? 'حجوزاتي' : 'My Reservations';
  static String get productSubscriptions =>
      _ar ? 'طلبات المنتجات المتكررة' : 'Recurring product orders';

  // ---------- Customer bundles ----------
  static String get bundleName => _ar ? 'اسم الباقة' : 'Bundle name';
  static String get bundleDescription => _ar ? 'وصف الباقة' : 'Description';
  static String get unnamedBundle => _ar ? 'باقة بدون اسم' : 'Untitled bundle';
  static String get bundleNameArabic => _ar
      ? 'اسم الباقة بالعربية (اختياري)'
      : 'Bundle name in Arabic (optional)';
  static String get bundleNameEnglish => _ar
      ? 'اسم الباقة بالإنجليزية (اختياري)'
      : 'Bundle name in English (optional)';
  static String get bundleDescriptionArabic => _ar
      ? 'وصف الباقة بالعربية (اختياري)'
      : 'Bundle description in Arabic (optional)';
  static String get bundleDescriptionEnglish => _ar
      ? 'وصف الباقة بالإنجليزية (اختياري)'
      : 'Bundle description in English (optional)';
  static String get bundleImageOptional =>
      _ar ? 'صورة الباقة (اختياري)' : 'Bundle image (optional)';
  static String get bundleImageHint => _ar
      ? 'اختاري صورة من جهازك لتظهر مع باقتك الشخصية.'
      : 'Choose an image from your device to show with your personal bundle.';
  static String get bundleChooseImage => _ar ? 'إضافة صورة' : 'Add image';
  static String get bundleChangeImage => _ar ? 'تغيير الصورة' : 'Change image';
  static String get bundleRemoveImage => _ar ? 'حذف الصورة' : 'Remove image';
  static String get bundleItems => _ar ? 'العناصر' : 'Items';
  static String get noBundleItems => _ar ? 'لا توجد عناصر بعد' : 'No items yet';
  static String get addItem => _ar ? 'إضافة عنصر' : 'Add item';
  static String get couldNotLoadBundles =>
      _ar ? 'تعذر تحميل الباقات' : 'Could not load bundles';
  static String get noBundlesYet => _ar ? 'لا توجد باقات' : 'No bundles yet';
  static String get deleteBundleConfirm =>
      _ar ? 'حذف الباقة؟' : 'Delete bundle?';
  static String get duplicate => _ar ? 'نسخ' : 'Duplicate';
  static String get bundleSaved => _ar ? 'تم حفظ الباقة' : 'Bundle saved';
  static String get couldNotSaveBundle =>
      _ar ? 'تعذر حفظ الباقة' : 'Could not save bundle';
  static String get createBundle => _ar ? 'إنشاء باقة' : 'Create bundle';
  static String get favorite => _ar ? 'مفضلة' : 'Favorite';
  static String get unfavorite => _ar ? 'إلغاء المفضلة' : 'Unfavorite';
  static String get edit => _ar ? 'تعديل' : 'Edit';

  // ---------- Customer reservations ----------
  static String get newReservation => _ar ? 'حجز جديد' : 'New reservation';
  static String get reservationType => _ar ? 'نوع الحجز' : 'Reservation type';
  static String get tableReservation => _ar ? 'حجز طاولة' : 'Table reservation';
  static String get roomReservation => _ar ? 'حجز غرفة' : 'Room reservation';
  static String get reservationSpace =>
      _ar ? 'الغرفة أو الطاولة' : 'Room or table';
  static String get reservationSpaceChoice =>
      _ar ? 'حجز طاولة أو غرفة' : 'Book a table or room';
  static String get reservationSpaceChoiceHint => _ar
      ? 'حجز عادي لموعد وعدد ضيوف محدد'
      : 'Reserve a table for a specific time and party size';
  static String get reservationSpaceSelectionTitle =>
      _ar ? 'اختيار غرفة أو طاولة' : 'Choose a room or table';
  static String get reservationSpaceSelectionHint => _ar
      ? 'اختر المكان الأنسب لحجزك'
      : 'Choose the best space for your booking';
  static String reservationSpaceCount(int count) {
    if (!_ar) return count == 1 ? '1 place' : '$count places';
    if (count == 1) return 'مكان واحد';
    if (count == 2) return 'مكانان';
    if (count >= 3 && count <= 10) return '$count أماكن';
    return '$count مكانًا';
  }

  static String reservationSpaceCapacity(String capacity) =>
      _ar ? 'سعة $capacity أشخاص' : 'Capacity: $capacity people';
  static String get reservationPreviousPage => _ar ? 'السابق' : 'Previous';
  static String get reservationNextPage => _ar ? 'التالي' : 'Next';
  static String get reservationCloseImage => _ar ? 'إغلاق' : 'Close';
  static String get reservationViewImage => _ar ? 'عرض الصورة' : 'View image';
  static String get reservationEventChoiceHint => _ar
      ? 'عيد ميلاد أو تخرج أو تجمع مع عرض سعر من الفرع'
      : 'Birthday, graduation, or gathering with a quote from the branch';
  static String get reservationCancelEventTitle =>
      _ar ? 'إلغاء طلب المناسبة؟' : 'Cancel event request?';
  static String get reservationCancelEventMessage => _ar
      ? 'لن يمكن استعادة الطلب بعد الإلغاء.'
      : 'You cannot restore this request after cancelling it.';
  static String get reservationDeclineOffer =>
      _ar ? 'رفض العرض' : 'Decline offer';
  static String get reservationAcceptOffer =>
      _ar ? 'قبول وتأكيد الحجز' : 'Accept and confirm booking';
  static String get reservationOfferDeclined =>
      _ar ? 'تم رفض العرض' : 'Offer declined';
  static String get noPreference => _ar ? 'بدون تفضيل' : 'No preference';
  static String get partySize => _ar ? 'عدد الأشخاص' : 'Party size';
  static String get reservationNote => _ar ? 'ملاحظة' : 'Note';
  static String get submitReservation => _ar ? 'إرسال الطلب' : 'Submit request';
  static String get couldNotLoadReservations =>
      _ar ? 'تعذر تحميل الحجوزات' : 'Could not load reservations';
  static String get noReservationsYet =>
      _ar ? 'لا توجد حجوزات' : 'No reservations yet';
  static String get noBranchesAvailable =>
      _ar ? 'لا توجد فروع متاحة' : 'No branches available';
  static String get reservationMustBeFuture =>
      _ar ? 'اختر موعدًا في المستقبل' : 'Choose a future reservation time';
  static String get reservationDurationInvalid => _ar
      ? 'مدة الحجز يجب أن تكون بين 30 دقيقة و8 ساعات'
      : 'Reservation duration must be between 30 minutes and 8 hours';
  static String get reservationsHint =>
      _ar ? 'احجز طاولة أو مساحة' : 'Book a table or space';
  static String get pending => _ar ? 'قيد الانتظار' : 'Pending';
  static String get confirmed => _ar ? 'تم التأكيد' : 'Confirmed';
  static String get approved => _ar ? 'مقبول' : 'Approved';
  static String get rejected => _ar ? 'مرفوض' : 'Rejected';
  static String get eventRejectionReason =>
      _ar ? 'سبب الرفض' : 'Reason for decline';
  static String get seated => _ar ? 'تم الجلوس' : 'Seated';
  static String get noShow => _ar ? 'لم يحضر' : 'No show';
  static String get completed => _ar ? 'مكتمل' : 'Completed';
  static String get cancelReservationConfirm =>
      _ar ? 'إلغاء الحجز؟' : 'Cancel reservation?';
  static String get reservationSubmitted =>
      _ar ? 'تم إرسال طلب الحجز' : 'Reservation submitted';
  static String get couldNotSubmitReservation =>
      _ar ? 'تعذر إرسال طلب الحجز' : 'Could not submit reservation';
  static String get branch => _ar ? 'الفرع' : 'Branch';
  static String get date => _ar ? 'التاريخ' : 'Date';
  static String get time => _ar ? 'الوقت' : 'Time';
  static String get eventRequests => _ar ? 'طلبات المناسبات' : 'Event requests';
  static String get noEventRequestsYet =>
      _ar ? 'لا توجد طلبات مناسبات' : 'No event requests yet';
  static String get noEventRequestsHint => _ar
      ? 'أي طلب مناسبة ترسله سيظهر هنا بشكل منفصل.'
      : 'Any event request you send will appear here separately.';
  static String get requestEventAction =>
      _ar ? 'طلب مناسبة' : 'Request an event';
  static String get privateEvent => _ar ? 'مناسبة خاصة' : 'Private event';
  static String get eventAwaitingBranchReview =>
      _ar ? 'بانتظار مراجعة الفرع' : 'Awaiting branch review';
  static String get eventQuoteAwaitingReply =>
      _ar ? 'عرض سعر بانتظار ردك' : 'Quote awaiting your reply';
  static String get eventOfferDeclinedByCustomer =>
      _ar ? 'رفضت العرض' : 'You declined the offer';
  static String get eventRequestNotAccepted =>
      _ar ? 'تعذر قبول الطلب' : 'Could not accept the request';
  static String get eventConfirmedLabel =>
      _ar ? 'تم تأكيد المناسبة' : 'Event confirmed';
  static String get reservationOfferExpired =>
      _ar ? 'انتهت صلاحية العرض' : 'Offer expired';
  static String get reservationExpired => _ar ? 'منتهي' : 'Expired';
  static String get reservationCheckedIn =>
      _ar ? 'تم تسجيل الوصول' : 'Checked in';
  static String get reservationInProgress =>
      _ar ? 'جاري التنفيذ' : 'In progress';
  static String get reservationUnderReview =>
      _ar ? 'قيد المراجعة' : 'Under review';
  static String get reservationStatusLabel => _ar ? 'الحالة' : 'Status';
  static String get reservationPlace => _ar ? 'المكان' : 'Place';
  static String get reservationDateTime => _ar ? 'الموعد' : 'Date & time';
  static String get yourNotes => _ar ? 'ملاحظاتك' : 'Your notes';
  static String get branchNote => _ar ? 'ملاحظة الفرع' : 'Branch note';
  static String get cancellationReason =>
      _ar ? 'سبب الإلغاء' : 'Cancellation reason';
  static String get requestDate => _ar ? 'تاريخ الطلب' : 'Request date';
  static String get reservationNumber =>
      _ar ? 'رقم الحجز' : 'Reservation number';
  static String reservationDetailsTitle(String name) =>
      _ar ? 'تفاصيل $name' : '$name details';
  static String get chooseSuitableSpace =>
      _ar ? 'اختر المكان المناسب لك' : 'Choose a suitable place';
  static String reservationServicesText(String services) =>
      _ar ? 'الخدمات: $services' : 'Services: $services';
  static String get branchOfferLabel => _ar ? 'عرض الفرع' : 'Branch offer';
  static String offerValidUntil(String value) =>
      _ar ? 'صالح حتى $value' : 'Valid until $value';
  static String get reservationsEmptyTitle =>
      _ar ? 'لا توجد حجوزات بعد' : 'No reservations yet';
  static String get reservationsEmptyHint => _ar
      ? 'احجز طاولة أو غرفة لتظهر تفاصيل الحجز هنا.'
      : 'Book a table or room and the booking details will appear here.';
  static String get viewDetails => _ar ? 'عرض التفاصيل' : 'View details';
  static String get allReservationsInOnePlace =>
      _ar ? 'كل حجوزاتك في مكان واحد' : 'All your reservations in one place';
  static String get trackBookingsHint => _ar
      ? 'تابع مواعيدك وعروض المناسبات بسهولة'
      : 'Track your appointments and event offers easily';
  static String get reservationsWord => _ar ? 'حجوزات' : 'Reservations';
  static String get spaceNameFallback => _ar ? 'مكان' : 'Space';
  static String capacityShort(String capacity) =>
      _ar ? 'سعة $capacity' : 'Capacity: $capacity';
  static String get quoteExpiredContactBranch => _ar
      ? 'انتهت صلاحية عرض السعر. اطلب عرضاً جديداً من الفرع.'
      : 'The quote has expired. Ask the branch for a new quote.';
  static String get spaceNoLongerAvailable => _ar
      ? 'لم يعد المكان متاحاً في هذا الوقت. تواصل مع الفرع لتعديل العرض.'
      : 'This place is no longer available at this time. Contact the branch to adjust the offer.';
  static String get spaceCapacityChangedMsg => _ar
      ? 'تغيرت سعة المكان، تواصل مع الفرع لتعديل العرض.'
      : 'The place capacity has changed. Contact the branch to adjust the offer.';
  static String get quoteResponseFailed => _ar
      ? 'تعذر تنفيذ ردك على العرض حالياً.'
      : 'Could not send your response to the offer right now.';
  static String get noSpacesForPartySize => _ar
      ? 'لا توجد أماكن متاحة لهذا العدد حاليًا.'
      : 'No places are available for this party size right now.';
  static String viewAllSpaces(int count) =>
      _ar ? 'عرض كل الأماكن ($count)' : 'View all places ($count)';
  static String eventReminderWithName(String name) =>
      _ar ? 'تذكير: $name' : 'Reminder: $name';
  static String get eventReminderUpcoming =>
      _ar ? 'تذكير بمناسبتك القادمة' : 'Reminder about your upcoming event';

  // ---------- Product subscriptions ----------
  static String get newProductSubscription =>
      _ar ? 'جدولة طلب متكرر' : 'Schedule a recurring order';
  static String get productSubscriptionsHint => _ar
      ? 'اختر المنتجات والموعد، وراجع كل طلب قبل إتمامه.'
      : 'Choose products and timing, then review each occurrence before checkout.';
  static String get productSubscriptionSetupHint => _ar
      ? 'هذا جدول لطلبات متكررة، وليس باقة مدفوعة مسبقًا. لن يتم إنشاء طلب أو خصم مبلغ تلقائيًا.'
      : 'This schedules recurring orders; it is not a prepaid package. No order or charge is created automatically.';
  static String get chooseProductsHint =>
      _ar ? 'اختر منتجًا واحدًا على الأقل' : 'Choose at least one product';
  static String get searchProducts => _ar ? 'ابحث عن منتج' : 'Search products';
  static String get productSubscriptionsDescription => _ar
      ? 'طلبات بجدول من اختيارك. راجع السعر والتوفر وأكّد كل مرة.'
      : 'Orders on your schedule. Review current prices and availability, then confirm each time.';
  static String get productSubscriptionsShortIntro => _ar
      ? 'طلباتك المتكررة، جاهزة للمراجعة عند موعدها.'
      : 'Your recurring orders, ready to review when due.';
  static String get productSubscriptionWaitingShort => _ar
      ? 'عند حلول الموعد، راجع المنتجات والسعر ثم أكّد الطلب. وأكمل الدفع بالطريقة المعتادة.'
      : 'When due, review the products and price, then confirm through the regular checkout.';
  static String get productSubscriptionReadyLabel =>
      _ar ? 'طلب مستحق للمراجعة الآن' : 'Order ready to review now';
  static String get planSubscriptionsTitle =>
      _ar ? 'اشتراكات الباقات' : 'Plan subscriptions';
  static String get subscriptionPlansTab => _ar ? 'الباقات' : 'Plans';
  static String get subscriptionProductsTab => _ar ? 'المنتجات' : 'Products';
  static String get subscriptionHistoryTab => _ar ? 'السابقة' : 'Previous';
  static String get noPreviousSubscriptions =>
      _ar ? 'لا توجد اشتراكات سابقة' : 'No previous subscriptions';
  static String get subscriptionDetailsAction =>
      _ar ? 'إدارة الجدول' : 'Manage schedule';
  static String get productSubscriptionUse => _ar
      ? 'هذا جدول طلبات متكررة وليس اشتراكًا مدفوعًا مسبقًا. عند الموعد راجع المنتجات والسعر الحالي، ثم أكمل الدفع بالطريقة المعتادة. لن يبدأ التحضير قبل تأكيدك.'
      : 'This is a recurring order schedule, not a prepaid subscription. At the scheduled time, review current products and prices, then pay through checkout. Preparation starts only after you confirm.';
  static String get productSubscriptionWaiting => _ar
      ? 'لا يوجد طلب مستحق للتأكيد الآن. عند الموعد القادم سيظهر هنا زر مراجعة وتأكيد الطلب.'
      : 'No order is due for confirmation yet. The review and confirm button appears here when the next order is due.';
  static String get productSubscriptionPausedHelp => _ar
      ? 'الاشتراك متوقف مؤقتًا. استأنفه لاستقبال الطلبات الدورية القادمة.'
      : 'This subscription is paused. Resume it to receive upcoming recurring orders.';
  static String get redeemAtBranch => _ar
      ? 'استلم منتجاتك من الفرع — عرض الرمز'
      : 'Collect at the branch — show code';
  static String get pickupRequestTitle =>
      _ar ? 'اطلب من اشتراكك' : 'Order from your subscription';
  static String get pickupRequestIntro => _ar
      ? 'اختر المنتجات والكميات للاستلام اليوم. يُحجز الرصيد عند الإرسال ويُخصم عند الاستلام، دون دفع جديد.'
      : 'Choose products and quantities for pickup today. Credits are reserved when sent and used at collection, with no new payment.';
  static String get pickupRequestToday => _ar
      ? 'الاستلام اليوم عند جاهزية الطلب'
      : 'Pickup today when your request is ready';
  static String get pickupRequestHistory =>
      _ar ? 'طلبات اشتراكك' : 'Your subscription requests';
  static String get pickupRequestSend =>
      _ar ? 'إرسال الطلب للكافيه' : 'Send request to the cafe';
  static String get pickupRequestNew =>
      _ar ? 'طلب جديد من الاشتراك' : 'New subscription request';
  static String get pickupRequestNote =>
      _ar ? 'ملاحظات التحضير (اختياري)' : 'Preparation notes (optional)';
  static String get pickupRequestPending =>
      _ar ? 'تم الإرسال للفرع' : 'Sent to the branch';
  static String get pickupRequestPreparing =>
      _ar ? 'جارٍ التحضير' : 'Preparing';
  static String get pickupRequestReady =>
      _ar ? 'جاهز للاستلام' : 'Ready for pickup';
  static String get pickupRequestCollected =>
      _ar ? 'تم الاستلام والخصم' : 'Collected and credits used';
  static String get pickupRequestCancelled =>
      _ar ? 'ملغى — تمت إعادة الرصيد' : 'Cancelled — credits released';
  static String? pickupRequestStatusNotification(
    String status,
    String? requestNumber,
  ) {
    final request = requestNumber?.trim().isNotEmpty == true
        ? (_ar
              ? 'طلب الاشتراك رقم $requestNumber'
              : 'Subscription pickup $requestNumber')
        : (_ar ? 'طلب الاشتراك' : 'Your subscription pickup');
    return switch (status) {
      'pending' =>
        _ar
            ? 'استلم الفرع $request وهو بانتظار التحضير.'
            : '$request was received by the branch and is waiting to be prepared.',
      'preparing' =>
        _ar
            ? 'بدأنا تحضير $request بعناية.'
            : 'The branch started preparing $request.',
      'ready' =>
        _ar
            ? 'بانتظارك في الفرع! $request جاهز للاستلام.'
            : '$request is ready for pickup.',
      'completed' =>
        _ar
            ? 'استلمت $request وخصمنا المنتجات من رصيدك. بالهناء والشفاء!'
            : '$request was collected and the items were deducted from your credits.',
      'cancelled' =>
        _ar
            ? 'أُلغي $request وأعدنا الرصيد المحجوز إلى اشتراكك.'
            : '$request was cancelled and the reserved credits were released.',
      _ => null,
    };
  }

  static String get pickupRequestCode => _ar
      ? 'كود الاستلام — أظهره للموظف عند الاستلام فقط'
      : 'Pickup code — show it to staff only at collection';
  static String get pickupRequestCovered => _ar
      ? 'مغطى من رصيد الاشتراك · لا يوجد دفع إضافي'
      : 'Covered by subscription credits · no extra payment';
  static String get pickupRequestUnknown => _ar
      ? 'لم يصل تأكيد الطلب. استكمل التحقق لإظهار نفس الطلب دون تكراره.'
      : 'Request confirmation has not arrived. Resume checking to recover the same request without duplicating it.';
  static String get pickupRequestError => _ar
      ? 'تعذّر تحديث طلب الاشتراك. حدّث الصفحة وحاول مجددًا.'
      : 'Could not update the subscription request. Refresh and try again.';
  static String get pickupRequestBalanceChanged => _ar
      ? 'الرصيد المتاح تغيّر. راجع الكميات ثم أرسل مجددًا.'
      : 'Available credits changed. Review quantities and send again.';
  static String get pickupRequestNoProducts => _ar
      ? 'لا توجد منتجات متاحة من باقتك في هذا الفرع الآن.'
      : 'No products from your plan are available at this branch right now.';
  static String get pickupRequestNoHistory =>
      _ar ? 'لا توجد طلبات من الاشتراك بعد' : 'No subscription requests yet';
  static String get pickupRequestCancelConfirm => _ar
      ? 'إلغاء طلب التجهيز وإعادة الكمية المحجوزة لرصيد اشتراكك؟'
      : 'Cancel this preparation request and release its reserved credits?';
  static String get pickupRequestCancelUnavailable => _ar
      ? 'بدأ الفرع تجهيز الطلب أو تغيّرت حالته، لذلك لم يتم إلغاؤه. تواصل مع الفرع للمساعدة.'
      : 'The branch has started preparing this request or its status changed, so it was not cancelled. Contact the branch for help.';
  static String pickupRequestBalance(int available, int reserved) => _ar
      ? 'المتاح: $available · المحجوز: $reserved'
      : 'Available: $available · Reserved: $reserved';
  static String pickupRequestSelection(int selected, int remaining) => _ar
      ? 'المحدد: $selected · المتبقي بعد الطلب: $remaining'
      : 'Selected: $selected · Remaining after request: $remaining';
  static String get noProductSubscriptionsYet =>
      _ar ? 'لا توجد جداول طلبات بعد' : 'No recurring schedules yet';
  static String get couldNotLoadProductSubscriptions =>
      _ar ? 'تعذر تحميل الاشتراكات' : 'Could not load subscriptions';
  static String get couldNotCreateProductSubscription =>
      _ar ? 'تعذر حفظ جدول الطلبات' : 'Could not save the order schedule';
  static String get productSubscriptionUpdateFailed => _ar
      ? 'تعذر تحديث الاشتراك. حاول مرة أخرى.'
      : 'Could not update subscription. Please try again.';
  static String get selectProductsFirst => _ar
      ? 'اختر المنتجات التي تريد تكرار طلبها'
      : 'Choose products for your recurring order';
  static String get selectBranchFirst =>
      _ar ? 'اختر الفرع أولًا' : 'Choose a branch first';
  static String get subscriptionName => _ar ? 'اسم الجدول' : 'Schedule name';
  static String get subscriptionSetup =>
      _ar ? 'تفاصيل الجدول' : 'Schedule details';
  static String get frequency => _ar ? 'التكرار' : 'Frequency';
  static String get repeatEvery => _ar ? 'التكرار كل' : 'Repeat every';
  static String repeatInterval(int count, String frequency) {
    if (_ar) {
      final unit = switch (frequency) {
        'daily' => 'يوم',
        'monthly' => 'شهر',
        _ => 'أسبوع',
      };
      return 'كل $count $unit';
    }
    final unit = switch (frequency) {
      'daily' => count == 1 ? 'day' : 'days',
      'monthly' => count == 1 ? 'month' : 'months',
      _ => count == 1 ? 'week' : 'weeks',
    };
    return 'Every $count $unit';
  }

  static String get firstRunDate => _ar ? 'تاريخ أول طلب' : 'First order date';
  static String get firstRunTime => _ar ? 'وقت أول طلب' : 'First order time';
  static String get subscriptionManualConfirmation => _ar
      ? 'لن يُنشأ طلب أو يُخصم مبلغ تلقائيًا. السعر والتوفر تقدير حالي وسيُعاد التحقق منهما قبل إتمام الدفع.'
      : 'No order is created and no charge is made automatically. Prices and availability are estimates and are checked again before checkout.';
  static String get recurringEstimate =>
      _ar ? 'التقدير لكل مرة' : 'Estimate per occurrence';
  static String get recurringSubtotal => _ar ? 'المجموع الفرعي' : 'Subtotal';
  static String get recurringTax => _ar ? 'الضريبة' : 'Tax';
  static String get recurringEstimatedTotal =>
      _ar ? 'الإجمالي التقديري' : 'Estimated total';
  static String get recurringPriceUnavailable => _ar
      ? 'تعذر تحديث التقدير. تحقّق من اختيار المنتجات والفرع.'
      : 'Could not refresh the estimate. Check the selected products and branch.';
  static String get recurringProductUnavailable => _ar
      ? 'هذا المنتج غير متاح حاليًا في الفرع المحدد.'
      : 'This product is currently unavailable at the selected branch.';
  static String get recurringEstimateNote => _ar
      ? 'السعر والضريبة والتوصيل تقديرية، وقد تتغير قبل تأكيد الطلب.'
      : 'Price, tax, and delivery are estimates and may change before you confirm.';
  static String get editRecurringSchedule =>
      _ar ? 'تعديل الجدول' : 'Edit schedule';
  static String get saveRecurringSchedule =>
      _ar ? 'حفظ الجدول' : 'Save schedule';
  static String get recurringHistory =>
      _ar ? 'سجل المواعيد' : 'Occurrence history';
  static String get recurringConfirmed =>
      _ar ? 'تم تأكيد الطلب' : 'Order confirmed';
  static String get recurringSkipped => _ar ? 'تم التخطي' : 'Skipped';
  static String get recurringAwaitingConfirmation =>
      _ar ? 'بانتظار تأكيدك' : 'Awaiting your confirmation';
  static String get riyadhTimeZone => _ar ? 'بتوقيت السعودية' : 'Saudi time';
  static String get productSubscriptionOrderDue =>
      _ar ? 'موعد الطلب المتكرر' : 'Recurring order due';
  static String get reviewAndConfirmOrder =>
      _ar ? 'مراجعة الطلب وتأكيده' : 'Review and confirm order';
  static String get skipThisOccurrence =>
      _ar ? 'تخطي هذه المرة' : 'Skip this occurrence';
  static String get skipSubscriptionOccurrenceConfirm => _ar
      ? 'تخطي الطلب المستحق؟ سيُحدَّد الموعد التالي حسب جدول الاشتراك.'
      : 'Skip this due order? The next date will follow the subscription schedule.';
  static String get subscriptionOccurrenceSkipped =>
      _ar ? 'تم تخطي هذا الطلب' : 'Order occurrence skipped';
  static String get replaceCartForSubscription => _ar
      ? 'سيتم استبدال سلة التسوق الحالية بمنتجات هذا الاشتراك لمراجعتها وإكمال الطلب. هل تريد المتابعة؟'
      : 'Your current cart will be replaced with this subscription’s items for review and checkout. Continue?';
  static String get couldNotPrepareSubscriptionOrder => _ar
      ? 'تعذر تجهيز طلب الاشتراك. تحقّق من المنتجات والفرع والعنوان.'
      : 'Could not prepare the subscription order. Check its products, branch, and address.';
  static String get firstRunMustBeFuture => _ar
      ? 'اختر وقت أول طلب في المستقبل'
      : 'Choose a first order time in the future';
  static String get weekly => _ar ? 'أسبوعي' : 'Weekly';
  static String get monthly => _ar ? 'شهري' : 'Monthly';
  static String get daily => _ar ? 'يومي' : 'Daily';
  static String get noProductsAvailable =>
      _ar ? 'لا توجد منتجات متاحة' : 'No products available';
  static String get fulfillment => _ar ? 'الاستلام' : 'Fulfillment';
  static String get addDeliveryAddress =>
      _ar ? 'أضف عنوانًا لاستخدام التوصيل' : 'Add an address to use delivery';
  static String get productSubscriptionDeliveryAddress =>
      _ar ? 'عنوان التوصيل' : 'Delivery address';
  static String get pickup => _ar ? 'استلام' : 'Pickup';
  static String get delivery => _ar ? 'توصيل' : 'Delivery';
  static String get product => _ar ? 'المنتج' : 'Product';
  static String get createSubscription =>
      _ar ? 'حفظ جدول الطلبات' : 'Save order schedule';
  static String get pause => _ar ? 'إيقاف' : 'Pause';
  static String get resume => _ar ? 'استئناف' : 'Resume';
  static String get paused => _ar ? 'متوقف' : 'Paused';
  static String get activeStatus => _ar ? 'نشط' : 'Active';
  static String get cancelledStatus => _ar ? 'ملغى' : 'Cancelled';
  static String get nextRun => _ar ? 'موعد الطلب القادم' : 'Next order date';
  static String get cancelSubscription =>
      _ar ? 'إلغاء جدول الطلبات؟' : 'Cancel recurring schedule?';

  static String get noPlansAvailable =>
      _ar ? 'لا توجد باقات متاحة حالياً' : 'No plans available';
  static String get noSubscriptionYet =>
      _ar ? 'لا يوجد اشتراك حالياً' : 'No subscription yet';
  static String get browsePlans => _ar ? 'تصفح الباقات' : 'Browse plans';
  static String get planDetails => _ar ? 'تفاصيل الباقة' : 'Plan details';
  static String get planLabel => _ar ? 'الباقة' : 'Plan';
  static String get subscribeNow => _ar ? 'اشترك الآن' : 'Subscribe now';
  static String get renew => _ar ? 'تجديد' : 'Renew';
  static String get subscriptionStatus => _ar ? 'الحالة' : 'Status';
  static String get subscriptionPendingPayment =>
      _ar ? 'بانتظار تأكيد الدفع' : 'Pending payment';
  static String get subscriptionActive => _ar ? 'فعال' : 'Active';
  static String get subscriptionExpired => _ar ? 'منتهي' : 'Expired';
  static String get subscriptionCancelled => _ar ? 'ملغي' : 'Cancelled';
  static String get subscriptionStart => _ar ? 'البداية' : 'Start';
  static String get subscriptionEnd => _ar ? 'الانتهاء' : 'End';
  static String get availableCups => _ar ? 'الأكواب المتاحة' : 'Available cups';
  static String get cupsUsed => _ar ? 'المستخدم' : 'Used';
  static String get cupsCarriedOver => _ar ? 'المرحل' : 'Carried over';
  static String get extraCredit => _ar ? 'الرصيد الإضافي' : 'Extra credit';
  static String get creditExpires => _ar ? 'انتهاء الرصيد' : 'Credit expires';
  static String get autoRenew => _ar ? 'تلقائي' : 'Auto';
  static String get checkPaymentStatus =>
      _ar ? 'التحقق من حالة الدفع' : 'Check payment status';
  static String get showQrCode => _ar ? 'عرض رمز QR' : 'Show QR code';
  static String get mySubscriptionsIntro => _ar
      ? 'اختر اشتراكًا لعرض رصيد المنتجات وسجل الاستخدام وإدارته.'
      : 'Choose a subscription to view its product balance, usage, and options.';
  static String previousSubscriptions(int count) =>
      _ar ? 'الاشتراكات السابقة ($count)' : 'Previous subscriptions ($count)';
  static String get pendingSubscriptionPayment =>
      _ar ? 'اشتراك بانتظار الدفع' : 'Subscription awaiting payment';
  static String remainingSubscriptionProducts(int available, int total) => _ar
      ? 'المتبقي: $available من $total منتج'
      : 'Remaining: $available of $total products';
  static String get subscriptionRedeemInstructions => _ar
      ? 'لاستلام منتج مشمول، اضغط «عرض رمز QR» واعرضه للكاشير قبل استلام طلبك. سيُخصم المنتج من رصيد هذا الاشتراك.'
      : 'To redeem an included product, tap “Show QR code” and present it to the cashier before pickup. The product will be deducted from this subscription.';
  static String get subscriptionPreorderTitle =>
      _ar ? 'اطلب مسبقًا من اشتراكك' : 'Order ahead with your subscription';
  static String get mySubscriptionsBack =>
      _ar ? 'العودة إلى اشتراكاتي' : 'Back to my subscriptions';
  static String get subscriptionFiscalInvoices =>
      _ar ? 'فواتير الاشتراك والإشعارات' : 'Subscription invoices and notes';
  static String get subscriptionPreorderIntro => _ar
      ? 'اختر منتجات الباقة والفرع وموعد الاستلام. سيُحجز الرصيد عند تأكيد الطلب، ويُستهلك عند استلامه.'
      : 'Choose included products, a branch, and a pickup time. Balance is reserved when you place the order and consumed when you collect it.';
  static String get subscriptionPreorderBranch =>
      _ar ? 'فرع الاستلام' : 'Pickup branch';
  static String get subscriptionPreorderNoBranches => _ar
      ? 'لا توجد فروع مؤهلة لهذا الاشتراك حاليًا.'
      : 'No branches are currently eligible for this subscription.';
  static String get subscriptionPreorderProducts =>
      _ar ? 'منتجات الباقة' : 'Included products';
  static String get subscriptionPreorderNoProducts => _ar
      ? 'لا توجد منتجات مشمولة ومتاحة في هذا الفرع.'
      : 'No included products are available at this branch.';
  static String get subscriptionPreorderProductNeedsOptions => _ar
      ? 'هذا المنتج يحتاج اختيارات إضافية؛ لا يمكن طلبه من الاشتراك حاليًا.'
      : 'This product needs extra options and cannot be ordered from this subscription yet.';
  static String subscriptionPreorderBalance(int available, int reserved) => _ar
      ? 'المتاح $available كوب • المحجوز $reserved كوب'
      : '$available cups available • $reserved reserved';
  static String get subscriptionPreorderSelected =>
      _ar ? 'الكمية المختارة' : 'Selected quantity';
  static String get subscriptionPreorderAddOne =>
      _ar ? 'زيادة الكمية' : 'Increase quantity';
  static String get subscriptionPreorderRemoveOne =>
      _ar ? 'تقليل الكمية' : 'Decrease quantity';
  static String get subscriptionPreorderReview =>
      _ar ? 'مراجعة الطلب' : 'Review order';
  static String get subscriptionPreorderUsesBalance => _ar
      ? 'الطلب مشمول في الاشتراك ولا يتطلب دفع ثمن المنتجات مرة أخرى.'
      : 'Products are covered by your subscription; no second product payment is due.';
  static String get subscriptionPreorderSubmit =>
      _ar ? 'تأكيد الطلب المسبق' : 'Place preorder';
  static String get subscriptionPreorderFailed => _ar
      ? 'تعذر تأكيد الطلب. راجع الرصيد والموعد وحاول مرة أخرى.'
      : 'Could not place the order. Check the balance and pickup time, then retry.';
  static String get subscriptionPreorderSuccess =>
      _ar ? 'تم تأكيد طلبك المسبق' : 'Your preorder is confirmed';
  static String subscriptionPreorderNumber(String number) {
    final displayNumber = compactOrderNumber(number);
    return _ar ? 'رقم الطلب: $displayNumber' : 'Order number: $displayNumber';
  }

  static String get subscriptionPreorderHistory =>
      _ar ? 'طلبات الاشتراك المسبقة' : 'Subscription preorders';
  static String get couldNotLoadSubscriptionPreorders => _ar
      ? 'تعذر تحميل طلبات الاشتراك المسبقة'
      : 'Could not load subscription preorders.';
  static String get subscriptionPreorderReserved => _ar ? 'محجوز' : 'Reserved';
  static String get subscriptionPreorderConsumed => _ar ? 'مستهلك' : 'Consumed';
  static String get subscriptionPreorderReleased =>
      _ar ? 'مُعاد للرصيد' : 'Released';
  static String get qrSingleUseHint => _ar
      ? 'رمز QR (صالح 5 دقائق، لمرة واحدة):'
      : 'QR code (valid 5 minutes, single use):';
  static String get qrNumericCodeLabel =>
      _ar ? 'أرقام الاستلام' : 'Collection numbers';
  static String get qrNumericCodeHint => _ar
      ? 'أو قُل هذه الأرقام للموظف عند الاستلام من الفرع'
      : 'Or say these numbers to staff when collecting at the branch';
  static String get usageHistory => _ar ? 'سجل الاستخدام' : 'Usage history';
  static String get noUsageYet => _ar ? 'لا توجد عمليات' : 'No usage yet';
  static String get cupUnit => _ar ? 'كوب' : 'cup';
  static String get cupsLabel => _ar ? 'الأكواب' : 'Cups';
  static String get priceLabel => _ar ? 'السعر' : 'Price';
  static String get durationLabel => _ar ? 'المدة' : 'Duration';
  static String get cupsPerCycle =>
      _ar ? 'الأكواب في كل دورة' : 'Cups per cycle';
  static String get rolloverCap => _ar ? 'حد ترحيل الأكواب' : 'Rollover cap';
  static String get renewalLabel => _ar ? 'التجديد' : 'Renewal';
  static String get renewalAutomatic => _ar ? 'تلقائي' : 'Automatic';
  static String get renewalManual => _ar ? 'يدوي' : 'Manual';
  static String get branchLabel => _ar ? 'الفرع' : 'Branch';
  static String get allBranches => _ar ? 'جميع الفروع' : 'All branches';
  static String get selectedBranches =>
      _ar ? 'فروع محددة' : 'Selected branches';
  static String get productsLabel => _ar ? 'المنتجات' : 'Products';
  static String get allProducts => _ar ? 'جميع المنتجات' : 'All products';
  static String get selectedProducts =>
      _ar ? 'منتجات محددة' : 'Selected products';
  static String get includedProducts =>
      _ar ? 'المنتجات المشمولة' : 'Included products';
  static String get includedProductsAndQuota => _ar
      ? 'المنتجات المشمولة وحدود الاستهلاك'
      : 'Included products & allowance';
  static String get allowedConsumption => _ar ? 'المسموح' : 'Allowed';
  static String get consumedCount => _ar ? 'المستهلك' : 'Used';
  static String get remainingCount => _ar ? 'المتبقي' : 'Remaining';
  static String get totalAllowedLabel => _ar ? 'الإجمالي' : 'Total';
  static String get pickupProductExhausted =>
      _ar ? 'تم استهلاك الحصة بالكامل' : 'Quota reached';
  static String get allProductsCoveredHint => _ar
      ? 'تشمل هذه الباقة جميع المنتجات المتاحة ضمن رصيد الأكواب المتبقي.'
      : 'This plan covers all available products within your remaining cup balance.';

  static String get couldNotLoadSubscription =>
      _ar ? 'تعذر تحميل الاشتراك.' : 'Could not load the subscription.';
  static String get couldNotLoadPlans =>
      _ar ? 'تعذر تحميل الباقات.' : 'Could not load the plans.';
  static String get couldNotLoadUsage =>
      _ar ? 'تعذر تحميل سجل الاستخدام.' : 'Could not load the usage history.';
  static String get couldNotLoadPlanProducts => _ar
      ? 'تعذر تحميل منتجات الباقة.'
      : 'Could not load the products of this plan.';

  static String get couldNotStartSubscription => _ar
      ? 'تعذر بدء الاشتراك. حاول مرة أخرى.'
      : 'Could not start the subscription. Try again.';
  static String get couldNotRenewSubscription => _ar
      ? 'تعذر تجديد الاشتراك. حاول مرة أخرى.'
      : 'Could not renew the subscription. Try again.';
  static String get subscriptionInvoiceConfigurationPending => _ar
      ? 'إعداد الفاتورة والضريبة لهذا الاشتراك غير معتمد أو غير مفعّل بعد. لن يبدأ الدفع حتى يكتمل إعداد الفرع.'
      : 'Subscription invoice tax setup is not approved or active yet. Payment stays blocked until the branch setup is complete.';
  static String get subscriptionBuyerTitle =>
      _ar ? 'بيانات فاتورة الاشتراك' : 'Subscription invoice details';
  static String get subscriptionBuyerDescription => _ar
      ? 'اختر فاتورة فردية أو أدخل بيانات الشركة لإصدار فاتورة ضريبية باسمها.'
      : 'Choose an individual invoice or enter company details for a standard tax invoice.';
  static String get subscriptionBuyerIndividual =>
      _ar ? 'فاتورة فردية' : 'Individual invoice';
  static String get subscriptionBuyerBusiness =>
      _ar ? 'بيانات الشركة' : 'Company details';
  static String get subscriptionBuyerContinue =>
      _ar ? 'حفظ ومتابعة' : 'Save and continue';
  static String get subscriptionBuyerName =>
      _ar ? 'اسم الشركة' : 'Company name';
  static String get subscriptionBuyerVat =>
      _ar ? 'الرقم الضريبي' : 'VAT registration number';
  static String get subscriptionBuyerStreet => _ar ? 'الشارع' : 'Street';
  static String get subscriptionBuyerDistrict => _ar ? 'الحي' : 'District';
  static String get subscriptionBuyerCity => _ar ? 'المدينة' : 'City';
  static String get subscriptionBuyerBuilding =>
      _ar ? 'رقم المبنى (4 أرقام)' : 'Building number (4 digits)';
  static String get subscriptionBuyerAdditional =>
      _ar ? 'الرقم الإضافي (4 أرقام)' : 'Additional number (4 digits)';
  static String get subscriptionBuyerPostal =>
      _ar ? 'الرمز البريدي (5 أرقام)' : 'Postal code (5 digits)';
  static String get subscriptionBuyerRequired =>
      _ar ? 'هذا الحقل مطلوب.' : 'This field is required.';
  static String get subscriptionBuyerVatInvalid => _ar
      ? 'أدخل رقم تسجيل ضريبي سعودي صحيحاً من 15 رقماً.'
      : 'Enter a valid 15-digit Saudi VAT registration number.';
  static String get subscriptionBuyerAddressInvalid => _ar
      ? 'تحقق من عدد الأرقام في العنوان الوطني.'
      : 'Check the digit count in the national address field.';
  static String get couldNotCancelSubscription => _ar
      ? 'تعذر إلغاء الاشتراك. حاول مرة أخرى.'
      : 'Could not cancel the subscription. Try again.';

  static String get couldNotDeductCups => _ar
      ? 'تعذر خصم الكوب. حاول مرة أخرى.'
      : 'Could not deduct the cup. Try again.';
  static String get subscriptionQrInvalid => _ar
      ? 'رمز الاشتراك غير صالح أو منتهٍ أو تم استخدامه. اطلب من العميل إنشاء رمز جديد.'
      : 'Subscription code is invalid, expired or already used. Ask the customer to create a new code.';
  static String get verifySubscriptionQr =>
      _ar ? 'التحقق من الاشتراك' : 'Verify subscription';
  static String get loading => _ar ? 'جارٍ التحميل…' : 'Loading…';
  static String get customerName => _ar ? 'اسم العميل' : 'Customer';
  static String get subscriptionPlan => _ar ? 'الباقة' : 'Plan';
  static String get subscriptionQrVerified =>
      _ar ? 'اشتراك تم التحقق منه' : 'Subscription verified';
  static String get cashierConsumeHint => _ar
      ? 'الصق رمز QR من هاتف العميل أو اكتب أرقام الاستلام التي يقولها العميل، تحقق من الاشتراك والرصيد، ثم اختر المنتج والكمية واضغط خصم. يصل الخصم فورًا إلى سجل استخدام العميل ولوحة التحكم.'
      : 'Paste the QR code from the customer phone or type the collection numbers the customer says, verify the subscription and balance, then choose the product and quantity and deduct. The deduction reaches the customer usage history and the admin dashboard immediately.';
  static String get subscriptionRedeemInstructionsTitle =>
      _ar ? 'كيف تستخدم اشتراكك؟' : 'How to use your subscription?';
  static String get subscriptionStepShowQr => _ar
      ? 'اعرض رمز QR على الكاشير في الفرع'
      : 'Show the QR code to the cashier at the branch';
  static String get subscriptionStepCashierDeducts => _ar
      ? 'يتحقق الكاشير من الرصيد ويخصم الكمية من اشتراكك فورًا'
      : 'The cashier verifies your balance and deducts the quantity from your subscription right away';
  static String get subscriptionStepAppears => _ar
      ? 'يظهر الخصم في سجل الاستخدام هنا وفي لوحة تحكم الإدارة'
      : 'The deduction appears in the usage history here and in the admin dashboard';

  /// The subscription page could be re-read, so what is on screen may be old.
  ///
  /// The rows stay visible under this line: they are the customer's own facts,
  /// and a failed refresh is not a reason to throw away a cup balance.
  static String get subscriptionOutdated => _ar
      ? 'تعذر تحديث الاشتراك. قد تكون البيانات المعروضة قديمة.'
      : 'The subscription could not be refreshed. These details may be out of date.';

  static String get couldNotShowQr => _ar
      ? 'تعذر إنشاء رمز QR. حاول مرة أخرى.'
      : 'Could not create the QR code. Try again.';

  static String get couldNotSaveAutoRenew => _ar
      ? 'تعذر حفظ خيار التجديد التلقائي.'
      : 'Could not save the auto-renew choice.';

  /// A renewal was created but no payment was opened for it.
  ///
  /// The app only knows the price from the plan list, so a renewal whose plan
  /// is not in that list cannot be charged honestly and has to say so.
  static String get couldNotPriceRenewal => _ar
      ? 'تعذر معرفة سعر التجديد. حاول مرة أخرى.'
      : 'The renewal price could not be read. Try again.';

  /// How a cup left the subscription.
  ///
  /// The history table stores `'qr'` and `'cashier'`; the customer reads the
  /// counter, not the column value.
  static String get usageByQr => _ar ? 'برمز QR' : 'With a QR code';
  static String get usageByCashier => _ar ? 'من الموظف' : 'At the counter';
  static String get usageUnknownMethod => _ar ? 'عملية' : 'Redemption';

  static String cupsCount(int count) =>
      _ar ? '$count كوب' : '$count ${count == 1 ? 'cup' : 'cups'}';

  static String daysCount(int days) => _ar ? '$days يوم' : '$days days';

  // ---------- Shared widgets ----------
  static String get showPassword => _ar ? 'إظهار كلمة المرور' : 'Show password';
  static String get hidePassword => _ar ? 'إخفاء كلمة المرور' : 'Hide password';
  static String get saudiRiyal => _ar ? 'ريال سعودي' : 'Saudi Riyal';
  static String get pricePending => _ar ? 'جارٍ تحديث السعر' : 'Price updating';
  static String get bundleLabel => _ar ? 'باقة' : 'Bundle';
  static String get subscriptionLabel => _ar ? 'اشتراك' : 'Subscription';

  /// A build with no backend configured still has to explain itself in the
  /// language the customer is reading the app in.
  static String get configMissing => _ar
      ? 'إعدادات الخدمة غير مكتملة. راجع ضبط التطبيق.'
      : 'Service configuration is missing. Check the app configuration.';
}
