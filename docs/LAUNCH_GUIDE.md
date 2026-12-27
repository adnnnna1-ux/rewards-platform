# دليل التشغيل والإطلاق الكامل — مكسب (MAKSAAB)

كل ما يمكن برمجته وتجهيزه داخل المستودع تم إنجازه بالكامل. هذا الدليل يجمع **الخطوات الخارجية** المطلوبة لتشغيل المنصة وتحقيق الأرباح الحقيقية.

---

## 1. خريطة الملفات الجاهزة في المستودع
- **التطبيق:** `app/` (Flutter Android، حزمة `iq.maksaab.rewards_app`، يدعم `DEMO=true` للمعاينة).
- **الخادم:** `server/` (NestJS 10 + PostgreSQL 16 + `Dockerfile` + `docker-compose.prod.yml` + `Caddyfile`).
- **النسخ الاحتياطي:** `server/scripts/backup-db.sh`.
- **لوحة الإدارة الويب:** `admin/index.html` (تُقدَّم تلقائياً على `https://YOUR_DOMAIN/ops/`).
- **الصفحات القانونية الجاهزة للنشر:**
  - `docs/site/privacy.html` → `https://YOUR_DOMAIN/legal/privacy.html`
  - `docs/site/delete-account.html` → `https://YOUR_DOMAIN/legal/delete-account.html`
- **بناء النسخة الحقيقية:** `.github/workflows/build-release.yml`.

---

## 2. تشغيل الخادم + PostgreSQL + HTTPS + لوحة الإدارة (خلال دقائق)
1. احجز خادم VPS (Ubuntu 24.04) ووجّه دومينك (مثل `api.yourdomain.com`) إلى عنوان IP الخاص به.
2. استنسخ المستودع على الخادم وادخل إلى `server/`.
3. انسخ `.env.example` إلى `.env` وعبّئ القيم بأسرار طويلة وعشوائية مستقلة:
   - `DOMAIN=api.yourdomain.com`
   - `POSTGRES_USER`، `POSTGRES_PASSWORD`، `POSTGRES_DB`
   - `JWT_SECRET`، `DEVICE_PEPPER`، `ADMIN_API_KEY` (بطول ≥ 32 حرفاً)
   - `FIREBASE_SERVICE_ACCOUNT` (محتوى JSON في سطر واحد)
   - `USER_SHARE_PERCENT=25`
4. شغّل المنصة بالكامل:
   ```bash
   docker compose -f docker-compose.prod.yml up -d --build
   ```
5. تحقّق من عمل الخادم:
   - `https://YOUR_DOMAIN/health` → يعيد `{"status":"ok",...}`
   - `https://YOUR_DOMAIN/legal/privacy.html` → سياسة الخصوصية
   - `https://YOUR_DOMAIN/legal/delete-account.html` → صفحة حذف الحساب
   - `https://YOUR_DOMAIN/ops/` → لوحة الإدارة (أدخل `ADMIN_API_KEY` فقط عند الحاجة)
6. فعّل النسخ الاحتياطي اليومي عبر `cron`:
   ```cron
   0 3 * * * DB_CONTAINER=server-db-1 /path/to/server/scripts/backup-db.sh
   ```

---

## 3. تفعيل Firebase Phone Auth (الدخول برقم عراقي)
1. أنشئ مشروع Firebase وفعّل **Phone Auth**.
2. أضف تطبيق Android بمعرّف `iq.maksaab.rewards_app`.
3. أضف بصمات `SHA-1` و`SHA-256` لمفتاح التوقيع (`upload-keystore.jks` وPlay App Signing).
4. نزّل `google-services.json` (لبناء التطبيق) و**Service Account JSON** (لمتغير `FIREBASE_SERVICE_ACCOUNT` على الخادم).

---

## 4. ربط مزوّد عروض/استبيانات حقيقي (مصدر الربح)
1. سجّل كناشر عند مزوّد عروض أو استبيانات واحصل على **موافقة كتابية** على دعم العراق والحوافز النقدية.
2. اضبط رابط الـ postback لدى المزوّد:
   `https://YOUR_DOMAIN/postback/offerwall/<id>`
3. أضف متغيرات `OFFERWALL_<ID>_ENABLED=true`، `_SECRET`، `_NAME`، `_URL`، `_PARAMS`، `_SIG_MODE`، `_REVERSAL_VALUES` في `server/.env` ثم أعد تشغيل حاوية `api`:
   ```bash
   docker compose -f docker-compose.prod.yml up -d api
   ```
4. اختبر مهمة حقيقية وتأكد من ظهورها في `/ops/` → دفتر القيود، وعدم احتسابها مرتين.

---

## 5. تفعيل السحوبات وإدارة سعر الصرف
- لا تضف أي طريقة سحب إلى `ENABLED_WITHDRAW_METHODS` إلا بعد جاهزية التعاقد والتنفيذ الفعلي لها.
- القيم المسموحة: `asiacell,zain,zaincash,asiahawala,googleplay`.
- راجع الطلبات من لوحة الإدارة (`/ops/` → طلبات السحب): **موافقة** → بعد التحويل الفعلي **تم الدفع**، أو **رفض** ليعود الرصيد للمستخدم فوراً.
- حدّث سعر الصرف من `/ops/` → الإعدادات وسعر الصرف (الحد الأدنى `10,000` د.ع يُحسب تلقائياً).

---

## 6. بناء النسخة الحقيقية الموقَّعة من GitHub Actions
أضف هذه الأسرار في `GitHub Repo → Settings → Secrets and variables → Actions`:
- `API_URL` (مثل `https://api.yourdomain.com`)
- `GOOGLE_SERVICES_JSON_B64` (ناتج `base64 -w0 google-services.json`)
- `ANDROID_KEYSTORE_B64` (ناتج `base64 -w0 upload-keystore.jks`)
- `KEYSTORE_PASSWORD`، `KEY_ALIAS`، `KEY_PASSWORD`

ثم شغّل **Actions → Build release AAB → Run workflow** لتحصل على ملف `app-release.aab` موقّع لرفعه إلى Google Play Console.

---

## 7. النشر على Google Play Console
1. استبدل `[...]` في `docs/site/privacy.html` و`docs/site/delete-account.html` بمعلوماتك الرسمية.
2. املأ قسم **Data safety** وفق الملحق داخل `docs/PRIVACY_POLICY.md`.
3. أكمل متطلبات الاختبار المغلق في Play Console إن طُلبت لحسابك.
4. بعد ربط **Play Integrity API** وتجهيز معالج الـ `MethodChannel` (`iq.maksaab.rewards_app/integrity`) في Android، اضبط `PLAY_INTEGRITY_ENABLED=true` على الخادم.
