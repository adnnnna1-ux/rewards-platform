# Rewards Server (MAKSAAB)

## التشغيل
1. `cp .env.example .env` وعبّي القيم (الأسرار بقيم عشوائية طويلة ومستقلة).
2. `docker compose up -d` ثم `psql "$DATABASE_URL" -f schema.sql`
3. `npm install && npm run build && npm start`

## Firebase (تسجيل الدخول بالهاتف)
فعّل Phone Auth، ونزّل Service Account JSON وحطه كسطر واحد بـ `FIREBASE_SERVICE_ACCOUNT`.

## مزودو العروض (Offerwalls / استبيانات)
- الرابط: `GET /postback/offerwall/<provider>` بالحقول `user_id, tx_id, revenue_usd, sig[, status]`.
- التوقيع HMAC-SHA256 على `user_id|tx_id|revenue_usd` بالسر `OFFERWALL_SECRET_<PROVIDER>`.
  عدّل أسماء الحقول وصيغة التوقيع داخل `src/postback.service.ts` حسب توثيق كل مزود.
- لا تضف مزوداً قبل توثيق موافقته الكتابية على الحوافز النقدية وتغطيته للعراق.
- لا يوجد مسار مكافأة نقدية من AdMob على هذا الخادم (انظر `docs/PRODUCT_SPEC.md`).

## الإعدادات المعروضة بالتطبيق
`GET /config` يرجع: الحد الأدنى للسحب، نسبة المستخدم، وسعر الصرف مع تاريخه (من `USD_IQD_RATE` و`USD_IQD_RATE_DATE`).

## الإدارة (تُرسل header: `x-admin-key`)
- `GET  /admin/withdrawals?status=pending`
- `POST /admin/withdrawals/:id/approve | paid | reject`
- `POST /admin/users/:id/block`

## مهم
- ضعه خلف HTTPS (Nginx/Caddy).
- نسخة احتياطية يومية لقاعدة البيانات.
- المبالغ كلها micro-USD (1,000,000 = 1$).
