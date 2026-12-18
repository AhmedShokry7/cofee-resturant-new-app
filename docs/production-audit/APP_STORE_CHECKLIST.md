> **تحديث المرحلة الثالثة — 2026-11-29:** الحالة الحالية ونتائج الاختبارات الحية والتعارضات موثقة في [FINAL_RELEASE_CANDIDATE_REPORT.md](FINAL_RELEASE_CANDIDATE_REPORT.md). ما يلي سجل تاريخي للمرحلتين السابقتين.
> **تحديث المرحلة الثانية — 2026-11-29:** اكتمل تشغيل لوحة الإدارة: 1505 ناجح، 0 فاشل، 5 متخطاة؛ العميل: 1463 ناجح، 1 فاشل، 43 متخطاة. نجح بناء Admin Web وفحص صحة Supabase TEST (HTTP 200)، لكن قراءة migration ledger والتكامل الحي بانتظار رمز صالح وحسابات TEST. القرار الحالي NO-GO. التفاصيل والأدلة في [REMEDIATION_REPORT.md](REMEDIATION_REPORT.md).

# قائمة Apple App Store

| المتطلب | الحالة | الدليل/المطلوب |
|---|---|---|
| Bundle ID | موجود محليًا: `com.newcoffee.customer`؛ يحتاج اعتماد وتسجيل |
| Xcode Archive / TestFlight | Blocked | البيئة Windows ولا يوجد Xcode أو شهادة/ملف provisioning ظاهر |
| Firebase iOS / APNs | Blocked | `GoogleService-Info.plist` غير موجود |
| Privacy manifest | غير ظاهر في `ios/Runner`؛ يلزم تدقيق target وSDKs وفق Apple docs |
| Privacy policy / nutrition labels / بيانات المتجر | Not Tested | لا App Store Connect ولا إثبات تحليل فعلي لكل SDK |
| حذف الحساب داخل التطبيق | يحتاج UAT | سياسة Apple تفرض بدء الحذف من داخل التطبيق عند إنشاء الحساب |
| مراجعة الأجهزة وiOS | Not Tested | يلزم Xcode حديث وجهاز/TestFlight |

تتطلب Apple الخصوصية manifest للإفصاح عن فئات البيانات وRequired Reason APIs عند انطباقها، كما تتطلب حذف الحساب داخل التطبيق. [Privacy manifests](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files), [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
