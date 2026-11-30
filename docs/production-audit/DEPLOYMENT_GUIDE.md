> **تحديث المرحلة الثالثة — 2026-11-29:** الحالة الحالية ونتائج الاختبارات الحية والتعارضات موثقة في [FINAL_RELEASE_CANDIDATE_REPORT.md](FINAL_RELEASE_CANDIDATE_REPORT.md). ما يلي سجل تاريخي للمرحلتين السابقتين.
> **تحديث المرحلة الثانية — 2026-11-29:** اكتمل تشغيل لوحة الإدارة: 1505 ناجح، 0 فاشل، 5 متخطاة؛ العميل: 1463 ناجح، 1 فاشل، 43 متخطاة. نجح بناء Admin Web وفحص صحة Supabase TEST (HTTP 200)، لكن قراءة migration ledger والتكامل الحي بانتظار رمز صالح وحسابات TEST. القرار الحالي NO-GO. التفاصيل والأدلة في [REMEDIATION_REPORT.md](REMEDIATION_REPORT.md).

# دليل النشر (مسودة مشروطة)

## الحالة الحالية — 2026-11-30: لا تنشر

أُنتجت حزم محلية جديدة. APK target API 36 وتوقيعه v2 صحيح، لكن application ID ما زال `com.example.new_coffee` وversion `1.0.0+1`. Admin Web build يحتوي `flutter.js.map` ولم يُختبر عبر hosting headers. لا تنشر/ترفع هذه artifacts. قبل أي إطلاق: حل migrations/backup، اعتمد commercial ID والتوقيع، أكمل UAT/أمن/مدفوعات، واختبر الاستعادة. iOS يتطلب runner macOS/Xcode وFirebase/APNs وprivacy manifest.

1. احصل على موافقة تغييرية/نسخة نظيفة من Git واحفظ تعديلات العميل الحالية.
2. اعتمد نطاقًا منفصلًا لـ TEST وProduction، وتحقق من `SUPABASE_URL` في إعداد build قبل تشغيله.
3. طابق كل migration مع سجل قاعدة TEST ثم نفّذ migrations المعتمدة على TEST فقط؛ لا تستخدم service-role key في العميل.
4. اختبر Edge Functions والأسرار وRLS وStorage على TEST. استخدم آلية rollback مكتوبة ونسخة احتياطية مستعادة التحقق.
5. جهز Admin Web من إعداداته الخاصة، ثم اختبر أدوار الموظفين قبل إتاحته.
6. ابنِ Android AAB بمعرف نهائي وشهادة release المعتمدة. لا تستبدل keystore.
7. ابنِ iOS Archive على macOS بعد إكمال Bundle ID وFirebase/APNs والخصوصية والتوقيع.
8. وزع TEST إلى UAT. بعد توقيع العميل ومراجعة المتاجر فقط، خطط نشر Production منفصلًا.

**الحالة:** بُني AAB release محليًا، وتعثر APK release عند مهمة Crashlytics بسبب DNS. لم يُنفّذ نشر/رفع أو ترحيل قاعدة. هذا الدليل لا يجيز إطلاق إصدار.
