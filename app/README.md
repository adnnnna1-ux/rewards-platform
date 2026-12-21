# تطبيق مكسب MAKSAAB (Flutter)

## الإعداد (مرة واحدة)
1. `flutter create --org iq.maksaab --project-name rewards_app --platforms android .`  (داخل هذا المجلد، يولّد مجلد android)
2. `flutter pub get`
3. **Firebase:** أنشئ مشروعاً، فعّل Phone Auth، أضف تطبيق Android، ونزّل `google-services.json` إلى `android/app/`.
   أضف SHA-1 و SHA-256 لمفتاح التوقيع (`./gradlew signingReport`) وإلا لن يصل رمز SMS.
   أضف إضافة `com.google.gms.google-services` حسب تعليمات Firebase، واضبط `minSdk = 23`.
4. في `android/app/src/main/AndroidManifest.xml` أضف قبل `<application>`:
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<queries>
  <intent>
    <action android:name="android.intent.action.VIEW"/>
    <data android:scheme="https"/>
  </intent>
</queries>
```

## التشغيل
```
flutter run --dart-define=API_URL=https://api.yourdomain.com
```
ولمعاينة الواجهة ببيانات وهمية بدون سيرفر أو Firebase:
```
flutter run --dart-define=DEMO=true
```

## بناء النسخة النهائية
```
flutter build appbundle --release --dart-define=API_URL=https://api.yourdomain.com
```

## ملاحظات
- لا مكافآت نقدية على الإعلانات (انظر `../docs/PRODUCT_SPEC.md`).
- صفحة المهام تُظهر المزودين المُفعّلين من الخادم تلقائياً (`GET /offerwalls`)، وتفتح الرابط في المتصفح.
- سعر صرف الدينار، والحد الأدنى للسحب (`10,000` د.ع)، وقائمة طرق السحب المفعّلة تأتي من الخادم (`GET /config`).
- التطبيق يعتمد خطوط النظام المدمجة في Android لتفادي تحميل الخطوط أثناء بدء التشغيل في وضع عدم الاتصال.
