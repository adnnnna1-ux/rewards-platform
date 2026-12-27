import 'package:android_id/android_id.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:play_integrity/play_integrity.dart';
import '../core/config.dart';
import '../data/api_client.dart';

enum AuthStatus { unknown, signedOut, signedIn }

/// رقم مشروع Google Cloud. القيمة 0 تعني أن Play Integrity غير مفعّل في هذا البناء.
const _cloudProject = int.fromEnvironment('PLAY_CLOUD_PROJECT');

class AuthState extends ChangeNotifier {
  AuthState(this.api) {
    api.onSessionExpired = logout;
  }
  final ApiClient api;
  AuthStatus status = AuthStatus.unknown;

  void init() {
    status = api.hasSession ? AuthStatus.signedIn : AuthStatus.signedOut;
    notifyListeners();
  }

  Future<void> completeLogin(String firebaseIdToken) async {
    final deviceId = await const AndroidId().getId() ?? '';
    if (deviceId.length < 8) throw ApiException('تعذّر التعرف على الجهاز.');
    String? integrityToken;
    if (_cloudProject != 0) {
      final nonce = await api.integrityNonce(deviceId);
      try {
        integrityToken = await requestIntegrityToken(nonce, _cloudProject);
      } on PlatformException {
        throw ApiException('تعذّر التحقق من سلامة التطبيق أو الجهاز.');
      }
    }
    await api.login(firebaseIdToken, deviceId, integrityToken: integrityToken);
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  Future<void> logout() async {
    // النسخة التجريبية بلا تسجيل دخول حقيقي
    if (AppConfig.demo) return;
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    await api.clear();
    status = AuthStatus.signedOut;
    notifyListeners();
  }
}
