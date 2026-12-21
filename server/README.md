# Rewards Server (MAKSAAB)

## التشغيل
1. `cp .env.example .env` وعبّي القيم (الأسرار بقيم عشوائية طويلة ومستقلة).
2. `docker compose up -d` ثم `psql "$DATABASE_URL" -f schema.sql`
3. `npm install && npm run build && npm start`

## Firebase (تسجيل الدخول بالهاتف)
فعّل Phone Auth، ونزّل Service Account JSON وحطه كسطر واحد بـ `FIREBASE_SERVICE_ACCOUNT`.

## مزودو العروض والاستبيانات
يُضاف أي مزود بمتغيرات بيئة `OFFERWALL_<ID>_*` بدون تغيير الكود (انظر `.env.example`).

1. سجّل كناشر عند المزود واحصل على **موافقة كتابية** على: دعم العراق، السماح بالمكافآت النقدية، شروط الدفع لك.
2. ضع رابط الـ postback عنده: `https://YOUR_DOMAIN/postback/offerwall/<id>`
3. ضبط أسماء الحقول (`_PARAMS`) وطريقة التوقيع (`_SIG_MODE`) حسب توثيقه.
4. فعّل بـ `OFFERWALL_<ID>_ENABLED=true` فيظهر بالتطبيق تلقائياً (`GET /offerwalls`).

لا يوجد مسار مكافأة نقدية من AdMob على هذا الخادم (`docs/PRODUCT_SPEC.md`).

## النقاط العامة للتطبيق
- `POST /auth/login` و `POST /auth/refresh`
- `GET /me` و `GET /config` و `GET /offerwalls`
- `POST /withdrawals` و `GET /withdrawals`

## الإدارة (تُرسل header: `x-admin-key`)
- `GET  /admin/settings`
- `POST /admin/settings/exchange-rate` (جسم JSON: `{"usdToIqd":1300}`، القيمة عدد صحيح بين `500` و`10000`)
- `GET  /admin/withdrawals?status=pending`
- `POST /admin/withdrawals/:id/approve | paid | reject`
- `POST /admin/users/:id/block | unblock`

## مهم
- ضعه خلف HTTPS (Nginx/Caddy).
- نسخة احتياطية يومية لقاعدة البيانات.
- المبالغ كلها micro-USD (1,000,000 = 1$).
- النسبة الافتراضية للمستخدم `USER_SHARE_PERCENT=25` من صافي الإيراد القابل للتوزيع.
- سعر الصرف والحد الأدنى للسحب (`10,000` د.ع) يُقرآن أساساً من جدول `app_settings`، وتُستخدم متغيرات البيئة فقط كاحتياط إذا لم يوجد الصف.
- جميع طرق السحب معطّلة افتراضياً ما لم تُفعَّل صراحةً عبر `ENABLED_WITHDRAW_METHODS`.
- لتفعيل حماية Play Integrity في الإنتاج اضبط `PLAY_INTEGRITY_ENABLED=true` واتبع خطوات التفعيل في `../docs/PRIVACY_POLICY.md`.
