# ربط التطبيق بالقاعدة — دليل التشغيل

المرحلة: **طبقة المصادقة فقط**. الكتالوج والسلة والطلبات ما زالت على البيانات الثابتة.

---

## 1. حالة الربط الآن

| الجزء | الحالة |
|---|---|
| `supabase_flutter` مثبَّت | ✅ `2.18.3` |
| عميل Supabase يُبنى من `--dart-define` | ✅ |
| `SupabaseAuthRepository` ينفّذ واجهة `AuthRepository` القائمة | ✅ |
| ربطه في `app_providers.dart` | ✅ سطر واحد |
| دخول/تسجيل/استعادة كلمة مرور حقيقية | ✅ |
| فحص ثابت + اختبارات | ✅ 0 أخطاء |

**لم يتغير أي شاشة ولا أي Cubit.** واجهة `AuthRepository` كانت موجودة أصلًا، فكان الربط تغييرًا في التنفيذ لا في الاستهلاك.

---

## 2. ⚠️ خطوة واحدة يدوية — لا بديل لها بـSQL

> **Supabase Dashboard → Settings → API → Exposed schemas**
>
> أضف:
> ```
> identity, core, catalog, orders, inventory, payments, loyalty, marketing, engagement
> ```
> واترك `public` و`graphql_public`. **لا تضف `ai`** — مقيَّد عمدًا.

**جُرّب هذا وتأكد أن الاستعلام يعيد `0` صف ثم `1`:**

```sql
-- بعد الإعداد، هذا يجب أن يُرجع 10 صفوف
select count(*) from catalog.categories;
```

**لماذا لا يمكن عملها من SQL:** الإعداد يُحفظ في `pgrst.db_schemas` على مستوى المنصّة نفسها،
لا في قاعدة البيانات. جرّبنا `ALTER ROLE authenticator SET pgrst.db_schemas …` — يُحفظ فعلًا،
لكن PostgREST المُدار لا يقرأه، ويستمر بإرجاع `PGRST205`.

**قبل هذه الخطوة، التطبيق يتصل بالقاعدة بنجاح لكن لا يرى أي جدول.**

---

## 3. التشغيل والبناء

The root `.env` is the local development source. When it has a valid Moyasar
Sandbox publishable key, `MOYASAR_MODE=sandbox`, `USE_MOYASAR=true`, and both
`card,mada`, the generator emits those client-safe values to the ignored
`.env.flutter.json`; server keys are never copied. Missing or invalid payment
settings do not block app startup: Cash on Delivery remains available and
online methods stay disabled until a valid Sandbox configuration is supplied.
Development preparation never passes live Moyasar keys to Flutter.

```powershell
# Customer or Admin development run. The script regenerates the safe config.
.\tools\run_flutter.ps1
.\tools\run_admin_flutter.ps1 -d chrome

# Optional debug APK; this is the only APK script path that consumes .env.
.\tools\build_apk.ps1 -DebugBuild
```

The default VS Code F5 launch regenerates the file before launch. The Android
Studio Customer run configuration and development scripts pass the same file.
Standard `flutter run` and installed APKs still open if the file or payment
settings are absent; in that case COD works and online methods remain disabled.

Production builds read ignored `.env.production` files and emit
`.env.production.flutter.json` in the corresponding app directory. Neither
build reuses development settings or accepts Dart define overrides.
`tools/build_apk.ps1` (release default) requires the root production file
with production mode, a `pk_live_` key, Card and Mada.
`tools/build_admin_web.ps1` reads only the approved `SUPABASE_URL` and
`SUPABASE_PUBLISHABLE_KEY` from `app/admin_app/.env.production`. Admin
operates through server-side payment contracts. Do not pass server
secrets such as service-role keys, access tokens, database passwords, or
Moyasar secret keys to Flutter.

---

## 4. الاختبارات

```bash
# الافتراضي: 12 ناجح، 9 متخطاة (لا يحتاج إنترنت)
flutter test

# معCredentials — يثبت الاتصال والدخول الحقيقي
flutter test test/integration/supabase_integration_test.dart ^
  --dart-define=SUPABASE_URL=... ^
  --dart-define=SUPABASE_PUBLISHABLE_KEY=... ^
  --dart-define=TEST_USER_EMAIL=... ^
  --dart-define=TEST_USER_PASSWORD=...

# بعد خطوة الـDashboard فقط
flutter test test/integration/supabase_integration_test.dart ^
  ... ^
  --dart-define=SCHEMAS_EXPOSED=true
```

---

## 5. ما يُثبته كل مستوى

| المستوى | يثبت |
|---|---|
| بلا مفاتيح | التطبيق سليم، والتحليل نظيف، والبيانات الثابتة تعمل |
| + credentials | الاتصال ✅، الدخول الحقيقي ✅، `currentUser()` يعيد الجلسة الحقيقية ✅ (كان `null` دائمًا قبل) |
| + `SCHEMAS_EXPOSED` | الكتالوج يُقرأ، البحث العربي عبر RPC، عزل RLS فعلي من العميل |

---

## 6. ما تغيّر في السلوك — والأهم

| قبل | الآن |
|---|---|
| `signIn` يقبل أي بريد/كلمة مرور | **يتحقق من الخادم ويرفض الخطأ** |
| `currentUser()` يرجع `null` دائمًا | **يرجع المستخدم الحقيقي** |
| استعادة كلمة المرور بلا رمز | **تتطلب جلسة استرجاع من رابط البريد**، وإلا ترفض |
| الدخول الاجتماعي يعيد `AuthUser(id: "google")` | **يرمي استثناءً صريحًا** — لا يختلق هوية |
| الهاتف يقبل أي رمز | **مؤجل — يرمي استثناءً صريحًا** |

> **ملاحظة أمنية:** الشاشة تنقل من «نسيت كلمة المرور» إلى «تعيين كلمة المرور» مباشرة.
> مع Supabase لن ينجح التعيين **إلا بعد فتح رابط البريد**، والترميز الآن يرفض ذلك برسالة واضحة
> بدل أن يبدو كأنه يعمل. **الربط بـdeep link** يحتاج قرارًا منفصلًا.

---

## 7. الخطوة التالية

1. نفّذ خطوة الـ`Exposed schemas`.
2. أعد تشغيل الاختبار مع `SCHEMAS_EXPOSED=true`.
3. بعدها: `SupabaseProductRepository` خلف واجهة الكتالوج — نفس النمط بالضبط.
