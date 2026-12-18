# تطبيق مكسب MAKSAAB (Flutter)

## الإعداد (مرة واحدة)
1. `flutter create --org com.yourname --project-name rewards_app .`  (داخل هذا المجلد، يولّد مجلد android)
2. `flutter pub get`
3. **Firebase:** أنشئ مشروعاً، فعّل Phone Auth، أضف تطبيق Android، ونزّل `google-services.json` إلى `android/app/`.
   أضف SHA-1 و SHA-256 لمفتاح التوقيع (`./gradlew signingReport`) وإلا لن يصل رمز SMS.
   أضف إضافة `com.google.gms.google-services` حسب تعليمات Firebase، واضبط `minSdk = 23`.
4. أضف إلى `android/app/src/main/AndroidManifest.xml` قبل `<application>`:
   `<uses-permission android:name="android.permission.INTERNET"/>`

## التشغيل
```
flutter run --dart-define=API_URL=https://api.yourdomain.com
```

## بناء النسخة النهائية
```
flutter build appbundle --release --dart-define=API_URL=https://api.yourdomain.com
```

## ملاحظات
- التطبيق لا يعرض مكافآت نقدية على الإعلانات، وقائمة المهام تمهيدية حتى اعتماد أول مزود (انظر `../docs/PRODUCT_SPEC.md`).
- سعر صرف الدينار يأتي من الخادم (`GET /config`) مع تاريخه؛ بدونه لا يُعرض مقابل بالدينار.
