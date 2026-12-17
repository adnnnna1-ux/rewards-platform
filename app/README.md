# تطبيق مهام وأرباح (Flutter)

## الإعداد (مرة واحدة)
1. `flutter create --org com.yourname --project-name rewards_app .`  (داخل هذا المجلد، يولّد مجلد android)
2. `flutter pub get`
3. **Firebase:** أنشئ مشروعاً، فعّل Phone Auth، أضف تطبيق Android، ونزّل `google-services.json` إلى `android/app/`.
   أضف SHA-1 و SHA-256 لمفتاح التوقيع (`./gradlew signingReport`) وإلا ما يوصل رمز SMS.
4. **AdMob:** أنشئ التطبيق ووحدة إعلان Rewarded، وفعّل Server-side verification برابط السيرفر.

## android/app/src/main/AndroidManifest.xml
داخل `<application>` أضف (المعرّف التالي للاختبار، بدّله بمعرّفك قبل النشر):
```xml
<meta-data
    android:name="com.google.android.gms.ads.APPLICATION_ID"
    android:value="ca-app-pub-3940256099942544~3347511713"/>
```
وقبل `<application>`: `<uses-permission android:name="android.permission.INTERNET"/>`

## android/app/build.gradle
- `minSdkVersion 23` (أو `minSdk = 23`)
- أضف إضافة `com.google.gms.google-services` حسب تعليمات Firebase.

## التشغيل
```
flutter run --dart-define=API_URL=https://api.yourdomain.com
```
## بناء النسخة النهائية
```
flutter build appbundle --release \
  --dart-define=API_URL=https://api.yourdomain.com \
  --dart-define=REWARDED_AD_UNIT=ca-app-pub-XXXX/YYYY
```
> استخدم معرّفات الاختبار أثناء التطوير. النقر على إعلانات حقيقية من حسابك قد يحظر حساب AdMob.
