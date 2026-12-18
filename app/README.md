# تطبيق مكسب MAKSAAB (Flutter)

## الإعداد (مرة واحدة)
1. `flutter create --org com.yourname --project-name rewards_app .`  (داخل هذا المجلد، يولّد مجلد android)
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

## بناء النسخة النهائية
```
flutter build appbundle --release --dart-define=API_URL=https://api.yourdomain.com
```

## ملاحظات
- لا مكافآت نقدية على الإعلانات (انظر `../docs/PRODUCT_SPEC.md`).
- صفحة المهام تُظهر المزودين المُفعّلين من الخادم تلقائياً (`GET /offerwalls`)، وتفتح الرابط في المتصفح.
- سعر صرف الدينار يأتي من الخادم (`GET /config`) مع تاريخه؛ بدونه لا يُعرض مقابل بالدينار.
