import 'package:android_id/android_id.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../core/config.dart';
import '../data/api_client.dart';
import '../services/integrity_service.dart';

enum AuthStatus { unknown, signedOut, signedIn }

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
    final integrityToken = await IntegrityService.requestToken(deviceId);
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
