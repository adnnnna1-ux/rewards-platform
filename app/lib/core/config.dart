class AppConfig {
  /// شغّل بـ: flutter run --dart-define=API_URL=https://api.example.com
  static const baseUrl = String.fromEnvironment('API_URL', defaultValue: 'https://YOUR_DOMAIN');

  /// المعرّف الافتراضي هو معرّف اختبار من غوغل. بدّله بمعرّفك قبل النشر.
  static const rewardedAdUnit = String.fromEnvironment(
    'REWARDED_AD_UNIT',
    defaultValue: 'ca-app-pub-3940256099942544/5224354917',
  );

  /// سعر تقريبي للعرض فقط
  static const usdToIqd = 1500;
}

class Methods {
  static const all = <String, MethodInfo>{
    'asiacell': MethodInfo('رصيد أسياسيل', MethodKind.phone),
    'zain': MethodInfo('رصيد زين', MethodKind.phone),
    'zaincash': MethodInfo('زين كاش', MethodKind.phone),
    'asiahawala': MethodInfo('آسيا حوالة', MethodKind.phone),
    'googleplay': MethodInfo('رصيد Google Play', MethodKind.email),
  };
}

enum MethodKind { phone, email }

class MethodInfo {
  final String label;
  final MethodKind kind;
  const MethodInfo(this.label, this.kind);
}
