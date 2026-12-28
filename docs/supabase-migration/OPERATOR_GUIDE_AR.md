# دليل المشغّل: الاستعادة التجريبية والنقل إلى زيورخ

**الحالة في 26 ديسمبر 2026:** نُسخت بيانات المصدر `webzzasosevzymftgszn` احتياطياً وتحققت سلامة الملفات، لكن استعادة مشروع Supabase كامل لم تنجح بعد. لا تكتب إلى المصدر أو مشروع زيورخ ولا تنقل البيانات ولا تغيّر إعدادات التطبيق قبل الموافقة الصريحة المناسبة. المصدر يبقى عاملاً. النسخة الحالية ليست لقطة التجميد النهائية، لأن الإنتاج قابل للكتابة.

## 1. حفظ مفتاح الاسترداد خارج الجهاز

مجموعة الاسترداد النهائية في `%USERPROFILE%\.supabase-migration-backups\source-backup-set-20261226-v8` خارج Git. تتضمن `recovery\portable-key.enc` المشفر بـ AES-256-GCM، ولا تتضمن عبارة فكّه. نسخة العبارة المحلية محمية بحساب Windows عبر DPAPI؛ **لا تكفي وحدها إذا فُقد الحساب أو الجهاز**. جهّز وسيط USB خارجي مشفراً أو مدير كلمات مرور موثوقاً. في جلسة PowerShell خاصة، وبعد التأكد من أن مسار التصدير يقع على الوسيط المشفر، نفّذ:

```powershell
$external = 'E:\PrivateEncryptedDrive\supabase-recovery-passphrase.txt'
.\tools\supabase_migration\portable_key.ps1 -Action ExportPassphrase -ExportPath $external -IConfirmEncryptedExternalStorage
.\tools\supabase_migration\portable_key.ps1 -Action Verify -SealedPath "$env:USERPROFILE\.supabase-migration-backups\source-backup-set-20261226-v8\recovery\portable-key.enc" -PassphraseFile $external
```

لا تنفذ الأمر الأول على وسيط غير مشفر. اقرأ الملف من الوسيط بعد فصله وإعادة وصله، ثم كرر `Verify` مستخدماً النسخة المقروءة. احفظ نسخة احتياطية مستقلة في مدير كلمات المرور إن أمكن. لا ترسل العبارة في المحادثة أو تضعها بجوار الأرشيف أو في Git. حتى اكتمال قراءة النسخة الخارجية والتحقق منها، يبقى الاسترداد المستقل **غير مقبول**.

## 2. التحقق من المجموعة دون الاتصال بالمصدر

بعد تحميل عبارة الاسترداد من موقعها المستقل في نفس جلسة PowerShell، شغّل أدوات المجموعة نفسها. عند العمل على الجهاز الحالي يمكن اختبار الملف الخارجي هكذا؛ لا يطبع المفتاح:

```powershell
$set = "$env:USERPROFILE\.supabase-migration-backups\source-backup-set-20261226-v8"
.\tools\supabase_migration\portable_key.ps1 -Action UsePortable -SealedPath "$set\recovery\portable-key.enc" -PassphraseFile $external
$env:MIGRATION_BACKUP_SET_DIR = $set
node "$set\toolkit\backup_set.mjs" verify
node "$set\toolkit\stage_recovery_set.mjs" .tmp\supabase-migration\recovery-stage-for-rehearsal
```

النتيجة المتوقعة: تحقق جميع أعضاء المجموعة وقائمة الملفات الموقعة بـ HMAC، وفك تشفير الملفات المشفرة والتحقق من SHA-256 الداخلي، ثم تجهيز نسخ مشفرة في مجلد خاص جديد، دون الاتصال بأي مشروع. لا تُفسَّر النتيجة على أنها نجاح استعادة. لن تكتب أداة التجهيز فوق مجلد قائم؛ إذا انقطع النقل، يبقى `stage-manifest.json` غير مكتمل وتُستخدم وجهة تجهيز جديدة. يُراجع `manifest.json` الخاص بالمجموعة وملف `docs/supabase-migration/BACKUP_MANIFEST.json` العام. الحزم غير المكتملة موسومة `complete:false` ولا تُخلط ملفاتها مع اللقطة المقبولة.

## 3. الحد الأدنى من بيانات مشروع زيورخ

أنشئ بنفسك مشروعاً فارغاً تحت الحساب الجديد في `eu-central-2`. أعطنا **المعرّف العام والمنطقة والخطة وإصدار PostgreSQL** أولاً. تُحفظ التفاصيل الحساسة في ملف محلي مهمل من Git أو خزنة خاصة، وليس في المحادثة:

- اتصال PostgreSQL مباشر أو Session Pooler على المنفذ 5432: المضيف، المستخدم، قاعدة `postgres`، كلمة المرور، وSSL؛ يلزم التحقق من هوية المشروع الفعلية.
- رمز إدارة Supabase مخوّل لقراءة هوية المشروع وإعداداته والامتدادات؛ لاحقاً، بعد الموافقة على الكتابة، صلاحيات النشر/الإعداد اللازمة فقط.
- رابط المشروع، مفتاح publishable للتطبيقين، ومفتاح service role **للخادم فقط** للتحقق من Storage/Auth. لا تضع المفتاح الأخير في Flutter.
- إعدادات Auth/OAuth وSMTP/SMS وروابط الرجوع والقوالب، ومالك كل حساب مزوّد دفع/AI/Push/Webhook، وقيم الأسرار السبعة عشر غير المستردة عبر قناة آمنة. راجع `SECRETS_AND_CONFIGURATION_CHECKLIST.md`؛ لا تُدوّر أسرار المصدر.
- إعدادات الشبكة، النسخ الاحتياطي/PITR، الخطة والسعة، وإمكانية تعطيل `cron.launch_active_jobs` وpg_net وجميع المخارج أثناء البروفة.

## 4. فحص الوجهة بالقراءة فقط

املأ الملف الخاص `%USERPROFILE%/.supabase-migration-config/zurich-destination.env` خارج Git حسب `OPERATOR_HANDOFF.md`. انسخ مضيف الاتصال من نافذة Connect الفعلية وشهادة CA من إعدادات قاعدة البيانات؛ يتطلب الفحص `PGSSLMODE=verify-full`. حمّل المتغيرات محلياً دون طباعتها. استبدل `<REF>` بمعرّف زيورخ. لا تنفذ مراحل الكتابة بعد.

```powershell
.\tools\supabase_migration\destination_preflight.ps1 -DestinationProjectRef <REF>
node tools\supabase_migration\verify_destination_extensions.mjs .tmp\supabase-migration\source-extensions.json <REF>
.\tools\supabase_migration\destination_inventory.ps1 -DestinationProjectRef <REF> -SkipExactCounts
```

يجب التحقق من نسخ الامتدادات الثمانية حرفياً، بما في ذلك `pg_cron 1.6.4` و`pg_net 0.20.4` و`supabase_vault 0.3.1`، والتبعيات والـschemas وإعداد تعطيل الوظائف. لا تُنشئ امتداداً بديلاً أو تحذف عناصر مرتبطة به. فشل التوافق يوقف البروفة.

## 5. موافقة منفصلة على البروفة ذات الكتابة

قبل أي كتابة، أثبت فراغ الوجهة وعزلها: لا مستخدمين أو بيانات عمل حقيقية، لا jobs فعالة، لا عمال pg_net يعيدون طلبات تاريخية، لا webhooks ولا Edge outbound أو مزوّدين يدفعون/يرسلون، ولا عملاء متصلين. احصل على موافقة صريحة محددة لنقل بيانات المصدر وكتابتها في مشروع زيورخ. خذ نقطة رجوع للوجهة واحفظ الدليل. استعد الأدوار والعضويات أولاً مع ملكية المنح الصحيحة، ثم الامتدادات الرسمية المتوافقة، ثم الأرشيف الرئيسي داخل معاملة ذرية مع `ON_ERROR_STOP` و`--single-transaction` في قاعدة معزولة؛ لا تقبل نصف استعادة. استعد سجل الهجرة منفصلاً وفق إجراء Supabase، ثم بيانات pg_net في حجرة آمنة دون تشغيل الطلبات التاريخية. استعد مفتاح Vault الرسمي قبل اختبار تشفير Vault، مع التأكد من عدم وجود نصوص مشفرة سابقة في الوجهة. استعد Storage والوظائف والأسرار والإعدادات في مرحلة منفصلة وكل مخارجها معطلة.

بعدها شغّل جرد الوجهة الكامل والمقارنات التالية بالقراءة فقط وبمفتاح النسخة في الذاكرة؛ اضبط `DEST_SUPABASE_URL` و`DEST_SERVICE_ROLE_KEY` محلياً للتحقق من Storage:

```powershell
$db = '.tmp\supabase-migration\database-backup-accepted-20261226'
.\tools\supabase_migration\destination_inventory.ps1 -DestinationProjectRef <REF>
node tools\supabase_migration\verify_destination_roles.mjs $db <REF>
node tools\supabase_migration\verify_restored_counts.mjs $db <REF>
node tools\supabase_migration\archive_content_audit.mjs $db <REF>
node tools\supabase_migration\compare_catalog_inventory.mjs .tmp\supabase-migration\source-inventory\inventory.json .tmp\supabase-migration\destination-inventory\inventory.json <REF>
node tools\supabase_migration\verify_destination_storage.mjs <REF>
node tools\supabase_migration\verify_destination_edge.mjs <REF>
```

يُفحص كل سجل ومفتاح أساسي ومحتوى، 324 جدولاً جذرياً وسبعة أقسام بلا ازدواج، القيود والفهارس والدوال وRLS والمنح والتسلسلات، 594 سجل هجرة، المستخدمان وهوياتهما وتجزئتا كلمة المرور، 18 كائناً بايتاً ببايت، 23 وظيفة، أسرار Vault الخمسة، Realtime والجداول المنشورة. اختبر تسجيل دخول بكلمة المرور مع الحفاظ على UUID والتجزئة؛ قد تتطلب الجلسات القائمة إعادة تسجيل الدخول بسبب مفاتيح/نطاق JWT الجديد. اختبر الرفض الأمني والاستدعاءات RPC والعمليات التجارية دون آثار خارجية. أي فرق غير مفسر يوقف القبول؛ الاختلاف المقصود في مفاتيح مشروع الوجهة يحتاج موافقة وسجل تفسير.

## 6. المزامنة النهائية والتحويل والتراجع

قبل التحويل، جهّز استقبال webhook متيناً بمعرفات أحداث فريدة وإقرار بعد التخزين فقط. أغلق **كل** مسارات كتابة المصدر على الخادم، بما فيها العملاء القديمة وAuth وStorage وEdge والمهام، وانتظر المعاملات والرفع الجاري. خذ لقطة قاعدة جديدة متسقة ومشفرة مع عدّ Auth والتسلسلات وسجل الهجرة؛ احصر الملفات المُضافة والمعدلة والمحذوفة وبيانات الإعداد/الأسرار المتغيرة بعد النسخة الحالية. لا تعتمد على فرق `updated_at` وحده؛ احسب حذف السجلات والتغييرات غير المؤرخة، أو انقل لقطة مجمدة كاملة. لا تخلط النسختين. استعد وأعد مقارنة البيانات والمحتوى والإعدادات، ثم بدّل إعدادات التطبيقين/روابط OAuth وwebhooks بعد الموافقة الخاصة بالتحويل.

يبقى المصدر مُجمداً إلى أن تُثبت وحدة الكتابة الوحيدة. إذا فشل التحويل قبل فتح كتابة الوجهة، أعِد التوجيه إلى المصدر بعد تسوية webhook. إذا قبلت الوجهة معاملات جديدة، جمّدها أولاً ثم أثبت نقل **عكسي** لكل الإضافات والتعديلات والحذف وAuth وStorage والمدفوعات/الاستردادات وأرقام الأحداث؛ لا تُعد العملاء إلى لقطة مصدر قديمة. إن تعذر إثبات النقل العكسي، أصلح الوجهة للأمام وأبقِ المصدر مجمداً. خطوات التشغيل الرسمية في `CUTOVER_RUNBOOK.md` و`ROLLBACK_RUNBOOK.md`، والموافقة النهائية بعد نجاح البروفة والفحوص والأداء الفعلي فقط.
