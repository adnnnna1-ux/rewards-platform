import 'package:flutter/services.dart';

/// Optional bridge to Google Play Integrity on Android.
/// Returns null on demo builds, emulators without Play Services,
/// or before the native MethodChannel handler is registered.
class IntegrityService {
  static const _channel = MethodChannel('iq.maksaab.rewards_app/integrity');

  static Future<String?> requestToken(String deviceId) async {
    try {
      final token = await _channel.invokeMethod<String>('requestToken', {'deviceId': deviceId});
      if (token == null || token.trim().isEmpty) return null;
      return token.trim();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
