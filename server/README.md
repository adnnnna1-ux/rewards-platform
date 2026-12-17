# Rewards Server

## التشغيل
1. `cp .env.example .env` وعبّي القيم (JWT_SECRET وDEVICE_PEPPER وADMIN_API_KEY بقيم عشوائية طويلة).
2. `docker compose up -d` ثم `psql "$DATABASE_URL" -f schema.sql`
3. `npm install && npm run build && npm start`

## Firebase (تسجيل الدخول بالهاتف)
فعّل Phone Auth بمشروع Firebase، ونزّل Service Account JSON وحطه كسطر واحد بـ FIREBASE_SERVICE_ACCOUNT.

## AdMob (Rewarded)
- بالتطبيق: ServerSideVerificationOptions.userId = معرّف المستخدم (UUID) من /me.
- بلوحة AdMob فعّل Server-side verification وحط الرابط:
  `https://YOUR_DOMAIN/postback/admob`

## Offerwalls
الرابط: `https://YOUR_DOMAIN/postback/offerwall/<provider>`
عدّل أسماء الحقول وصيغة التوقيع داخل `src/postback.service.ts` حسب توثيق كل مزود.

## الإدارة (ترسل header: x-admin-key)
- GET  /admin/withdrawals?status=pending
- POST /admin/withdrawals/:id/approve | paid | reject
- POST /admin/users/:id/block

## مهم
- ضعه خلف HTTPS (Nginx/Caddy).
- خذ نسخة احتياطية يومية من قاعدة البيانات.
- المبالغ كلها micro-USD (1,000,000 = 1$).
