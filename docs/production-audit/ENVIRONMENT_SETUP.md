> **تحديث المرحلة الثالثة — 2026-11-29:** الحالة الحالية ونتائج الاختبارات الحية والتعارضات موثقة في [FINAL_RELEASE_CANDIDATE_REPORT.md](FINAL_RELEASE_CANDIDATE_REPORT.md). ما يلي سجل تاريخي للمرحلتين السابقتين.
> **تحديث المرحلة الثانية — 2026-11-29:** اكتمل تشغيل لوحة الإدارة: 1505 ناجح، 0 فاشل، 5 متخطاة؛ العميل: 1463 ناجح، 1 فاشل، 43 متخطاة. نجح بناء Admin Web وفحص صحة Supabase TEST (HTTP 200)، لكن قراءة migration ledger والتكامل الحي بانتظار رمز صالح وحسابات TEST. القرار الحالي NO-GO. التفاصيل والأدلة في [REMEDIATION_REPORT.md](REMEDIATION_REPORT.md).

# إعداد البيئة

## متغيرات العميل

الأسماء الموجودة في `.env`: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_ACCESS_TOKEN`, `GOOGLE_SERVER_CLIENT_ID`, `RESEND_API_KEY`, `MOYASAR_PUBLISHABLE_KEY`, ورايات Moyasar. لم تُنسخ قيمها هنا.

- يسمح للعميل فقط بعنوان Supabase ومفتاح publishable وفق سياسة RLS.
- `SUPABASE_SERVICE_ROLE_KEY` و`SUPABASE_ACCESS_TOKEN` وResend/Moyasar secrets خادمية؛ لا تمررها إلى Flutter أو repo أو logs.
- ملف `.env.flutter.json` إعداد build محلي، راجع محتواه محليًا ولا ترفعه. تأكد من استهداف TEST أو Production عمدًا قبل build.
- ملف `app/admin_app/.env` مستقل؛ قارن الإعدادات دون طباعة القيم.
- لم تتوفر `SUPABASE_DB_PASSWORD`، ولم تتوفر أدوات psql/supabase على PATH.

لا تدوّر المفاتيح لمجرد وجودها؛ إن ظهرت في Git أو logs، ألغها من مزودها واستبدلها وفق خطة تدوير أسرار.

## ملاحظات تدقيق 2026-11-30

- Flutter SDK 3.51.0-1.0.pre-28 وDart 3.14.0 استخدما في التحقق المحلي. Android release builds completed offline with compile/target API 36.
- بناء Admin Web السابق نجح؛ محاولة إعادة البناء بعد إصلاح attribution/overflow stalled and was interrupted, so rebuild before release.
- لم يتم تثبيت التطبيق على المحاكي أو التحقق من launch: أوامر ADB الخاصة بالتثبيت وuiautomator علقت وتم إيقافها.
- نتائج DB التاريخية ليست استعلامًا حيًا. لم تُنفذ كتابة أو migration أو دفع. لا يوجد دليل Phase 5 على dump قابل للاستعادة أو restore drill.
