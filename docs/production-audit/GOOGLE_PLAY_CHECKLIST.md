> **تحديث المرحلة الثالثة — 2026-11-29:** الحالة الحالية ونتائج الاختبارات الحية والتعارضات موثقة في [FINAL_RELEASE_CANDIDATE_REPORT.md](FINAL_RELEASE_CANDIDATE_REPORT.md). ما يلي سجل تاريخي للمرحلتين السابقتين.
> **تحديث المرحلة الثانية — 2026-11-29:** اكتمل تشغيل لوحة الإدارة: 1505 ناجح، 0 فاشل، 5 متخطاة؛ العميل: 1463 ناجح، 1 فاشل، 43 متخطاة. نجح بناء Admin Web وفحص صحة Supabase TEST (HTTP 200)، لكن قراءة migration ledger والتكامل الحي بانتظار رمز صالح وحسابات TEST. القرار الحالي NO-GO. التفاصيل والأدلة في [REMEDIATION_REPORT.md](REMEDIATION_REPORT.md).

# قائمة Google Play

تمت مراجعة سياسة Target API الرسمية بتاريخ 2026-11-29: التطبيقات الجديدة والتحديثات تتطلب Android 16 / API 36 اعتبارًا من 31 أغسطس 2026. [المصدر الرسمي](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-en)

| المتطلب | الحالة | الدليل/المطلوب |
|---|---|---|
| target API 36+ | يحتاج تحقق من artifact | Gradle compileSdk=36؛ targetSdk يأتي من Flutter ولم يُفحص بعد في APK/AAB |
| Application ID تجاري | Blocked | الحالي `com.example.new_coffee`؛ اعتماد المالك قبل التسجيل وربط Firebase/OAuth |
| Signed AAB | Built; verification incomplete | AAB release محلي موجود؛ يلزم تحقق مستقل من التوقيع وmanifest/targetSdk قبل الاعتماد |
| Store listing / screenshots / content rating | Not Tested | بيانات Play Console وحساب المطور غير متاحة |
| Data Safety / privacy policy / حذف الحساب خارجيًا | Not Tested | السياسة تتطلب مسار حذف داخل التطبيق ورابط ويب خارجي؛ تحقق من التطبيق والـConsole |
| 16 KB page size / ABI / permissions | Not Tested | فحص artifacts والأجهزة الفعلية مطلوب |
| Play Console account access | Blocked | لم يتوفر الحساب؛ لا نشر في هذه الجولة |

لا يعد compileSdk=36 دليلًا كافيًا على targetSdk أو اجتياز Play review.
