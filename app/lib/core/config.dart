class AppConfig {
  /// شغّل بـ: flutter run --dart-define=API_URL=https://api.example.com
  static const baseUrl = String.fromEnvironment('API_URL', defaultValue: 'https://YOUR_DOMAIN');

  /// نسخة تجريبية ببيانات وهمية بدون سيرفر أو Firebase: --dart-define=DEMO=true
  /// تظهر عليها شارة DEMO دائمة. لا تُنشر للمستخدمين.
  static const demo = bool.fromEnvironment('DEMO');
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
