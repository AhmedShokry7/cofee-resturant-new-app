> **تحديث المرحلة الثالثة — 2026-11-29:** الحالة الحالية ونتائج الاختبارات الحية والتعارضات موثقة في [FINAL_RELEASE_CANDIDATE_REPORT.md](FINAL_RELEASE_CANDIDATE_REPORT.md). ما يلي سجل تاريخي للمرحلتين السابقتين.
> **تحديث المرحلة الثانية — 2026-11-29:** اكتمل تشغيل لوحة الإدارة: 1505 ناجح، 0 فاشل، 5 متخطاة؛ العميل: 1463 ناجح، 1 فاشل، 43 متخطاة. نجح بناء Admin Web وفحص صحة Supabase TEST (HTTP 200)، لكن قراءة migration ledger والتكامل الحي بانتظار رمز صالح وحسابات TEST. القرار الحالي NO-GO. التفاصيل والأدلة في [REMEDIATION_REPORT.md](REMEDIATION_REPORT.md).

# سجل المشكلات

الحالة في 2026-11-29. بعض فشل الاختبارات قد يشترك في سبب جذري؛ الأعداد أدناه لم تُجمع كأن كل اختبار مشكلة منفصلة.

| ID | الأولوية | المجال | الدليل والحالة |
|---|---|---|---|
| AUD-001 | P0 | Migrations | اختبار السلسلة يكشف أرقامًا مكررة 222 و223 و262 و263. مفتوح؛ يلزم مطابقة ledger قبل أي إعادة ترقيم/نشر. |
| AUD-002 | P1 | تطبيق العميل | 36 فشلًا من 1504 (1425 نجاحًا، 43 skipped). مجموعات تشمل assistant cart/conversations، banners، home، notifications، subscription، repository. مفتوح؛ السجل `.tmp/customer-tests.log`. |
| AUD-003 | P1 | لوحة الإدارة | 28 فشلًا من 1510 (1478 نجاحًا، 4 skipped). تشمل layouts، invitations، notifications، access gating، products/reviews/POS. مفتوح؛ السجل `.tmp/admin-tests.log`. |
| AUD-004 | P1 | Backend/Database | اتصال Supabase غير متاح؛ المخطط وRLS وEdge Functions الحية غير متحققة. لم تحدث قراءة أو كتابة بيانات. |
| AUD-005 | P1 | هوية التطبيق/iOS | Android `com.example.new_coffee` وiOS `com.newcoffee.customer`؛ يلزم اعتماد معرفات تجارية، وملف Firebase iOS غائب. |
| AUD-006 | P2 | Android build | AAB release بُني؛ APK release تعثر عند `uploadCrashlyticsMappingFileRelease` بسبب DNS إلى Firebase. يلزم إعادة البناء والتحقق على CI متصل. |
| AUD-007 | P2 | بدء التشغيل | أضيفت بوابة اتصال ورسالة retry؛ الوحدة 3/3 وفحص المحاكي أظهر الحالة. يلزم اختبار regression بعد التعديل وعلى إصدار release. |

## إعادة إنتاج مختصرة

- العميل: `flutter test --no-pub --reporter expanded` من جذر المستودع.
- الإدارة: الأمر نفسه من `app/admin_app`.
- بوابة البدء: `flutter test --no-pub test/startup_gate_test.dart`.
- إعادة تشغيل الاختبارات الكاملة بعد التعديل لم تبدأ؛ تعذر Flutter عند تحديث ملف telemetry خارج مساحة العمل. لا تغلق البنود حتى إعادة الاختبار.
