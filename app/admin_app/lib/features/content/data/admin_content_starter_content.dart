import 'package:admin_app/features/content/domain/admin_content_record.dart';

/// The same starter copy the Customer app uses while CMS tables are empty.
abstract final class AdminContentStarterContent {
  static const privacyPolicy = LegalDocumentContent(
    slug: 'privacy',
    titleAr: 'سياسة الخصوصية',
    titleEn: 'Privacy policy',
    contentAr: '''آخر تحديث: 29 ديسمبر 2026

توضح هذه الصفحة أنواع البيانات التي يستخدمها تطبيق غيم وصُهُب عند تقديم خدماته.

البيانات التي تقدمها
قد نعالج بيانات الحساب والتواصل التي تدخلها، ومعلومات الطلبات والحجوزات، والرسائل أو الملاحظات التي ترسلها عبر التطبيق.

الموقع
لاستخدام اقتراح الفروع القريبة، قد يطلب التطبيق إذن الوصول إلى موقع الجهاز. يمكنك رفض الإذن واختيار الفرع يدويًا.

كيف تُستخدم البيانات
تُستخدم البيانات لتشغيل الحساب، وإرسال الطلبات والحجوزات ومتابعتها، والرد على استفساراتك، وإدارة التفضيلات التي تختارها داخل التطبيق.

الإشعارات
لا يرسل التطبيق إشعارات الهاتف إلا بعد سماح نظام الجهاز بها وتفعيل خيار الإشعارات في إعدادات التطبيق. ويمكنك تغيير الخيارين من إعدادات الجهاز والتطبيق.

المشاركة والحماية
قد تُعالج البيانات بواسطة الخدمات التقنية اللازمة لتشغيل التطبيق وتقديم الطلب الذي اخترته. تُطبق ضوابط وصول وحماية على البيانات بحسب الأنظمة والخدمات المستخدمة.

خياراتك
يمكنك تعديل بيانات الحساب والتفضيلات المتاحة من صفحات الحساب والإعدادات. للاستفسار عن بياناتك أو طلب المساعدة، تواصل مع فريق الدعم من داخل التطبيق.

قد تُحدّث هذه السياسة عند تغيير خدمات التطبيق أو متطلبات التشغيل. راجع هذه الصفحة للاطلاع على النسخة الحالية.''',
    contentEn: '''Last updated: 29 December 2026

This page describes the types of information used by Ghem & Sohob when providing the Customer app services.

Information you provide
We may process account and contact details you enter, order and reservation information, and messages or notes you send through the app.

Location
The app may request device location to suggest nearby branches. You can decline and choose a branch manually.

How information is used
Information is used to operate your account, submit and follow orders and reservations, respond to your requests, and apply the preferences you choose in the app.

Notifications
Phone notifications are sent only when allowed by your device and enabled in the app settings. You can change either choice in device and app settings.

Sharing and protection
Information may be processed by the technical services needed to operate the app and fulfill the service you request. Access and security controls depend on the systems and services in use.

Your choices
You can update available account details and preferences from the account and settings pages. Contact the support team in the app to ask about your information or request help.

This policy may be updated when app services or operating requirements change. Review this page for the current version.''',
    version: 'starter',
    isPublished: true,
  );

  static const faqItems = <FaqContent>[
    FaqContent(
      category: 'general',
      questionAr: 'كيف أحجز طاولة أو مساحة؟',
      questionEn: 'How do I reserve a table or space?',
      answerAr: 'افتح صفحة الحجوزات، اختر حجزًا جديدًا، ثم حدّد الفرع والمساحة والموعد وعدد الضيوف وأرسل الطلب. ستجد تحديثات الحالة في صفحة حجوزاتي.',
      answerEn: 'Open Reservations, choose a new reservation, select the branch, space, date, time and guest count, then send your request. You can follow its status in My Reservations.',
      sortOrder: 0,
      isActive: true,
    ),
    FaqContent(
      category: 'general',
      questionAr: 'كيف أتابع طلبي؟',
      questionEn: 'How can I follow my order?',
      answerAr: 'افتح صفحة طلباتي لعرض حالة الطلب وتفاصيله. تظهر الإشعارات داخل التطبيق، ويمكن تفعيل إشعارات الهاتف من الإعدادات.',
      answerEn: 'Open My Orders to see the order status and details. Updates appear in the app; phone notifications can be enabled in Settings.',
      sortOrder: 1,
      isActive: true,
    ),
    FaqContent(
      category: 'general',
      questionAr: 'هل أستطيع تغيير أو إلغاء الحجز؟',
      questionEn: 'Can I change or cancel a reservation?',
      answerAr: 'افتح الحجز من صفحة حجوزاتي. إذا كان الإلغاء متاحًا لحالته فسيظهر لك خيار الإلغاء. للتعديل، أرسل طلبًا جديدًا أو تواصل مع الفرع.',
      answerEn: 'Open the reservation in My Reservations. If cancellation is allowed for its current status, the cancel option will be available. To change details, send a new request or contact the branch.',
      sortOrder: 2,
      isActive: true,
    ),
    FaqContent(
      category: 'general',
      questionAr: 'كيف أختار الفرع؟',
      questionEn: 'How do I choose a branch?',
      answerAr: 'يمكنك اختيار الفرع يدويًا من التطبيق. لاستخدام موقعك في اقتراح فرع قريب، اسمح للتطبيق بالوصول إلى الموقع عند ظهور طلب الإذن.',
      answerEn: 'You can choose a branch manually in the app. To suggest a nearby branch using your location, allow location access when the permission prompt appears.',
      sortOrder: 3,
      isActive: true,
    ),
    FaqContent(
      category: 'general',
      questionAr: 'كيف أتواصل مع الفرع بخصوص طلبي؟',
      questionEn: 'How do I contact the branch about my request?',
      answerAr: 'استخدم بيانات التواصل المعروضة في صفحة الفرع أو تفاصيل الطلب، واذكر رقم الطلب أو الحجز لتسهيل المتابعة.',
      answerEn: 'Use the contact details shown on the branch or request details page, and include your order or reservation number so the team can help.',
      sortOrder: 4,
      isActive: true,
    ),
  ];
}
