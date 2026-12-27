#!/usr/bin/env python3
"""Run from the repo root, after apply_integrity_nonce.py.
Adds a small local Flutter plugin for Play Integrity (classic request) and uses it at login.
Writes nothing unless every expected snippet is found exactly once."""
from pathlib import Path

files = {}


def sub(path, old, new):
    text = files.get(path) or Path(path).read_text(encoding="utf-8")
    if text.count(old) != 1:
        raise SystemExit(f"{path}: expected exactly one match for {old!r}; nothing was changed")
    files[path] = text.replace(old, new)


P = "app/packages/play_integrity"
if Path(P).exists():
    raise SystemExit(f"{P} already exists; nothing was changed")

files[f"{P}/pubspec.yaml"] = """name: play_integrity
publish_to: none
version: 0.0.1

environment:
  sdk: '>=3.3.0 <4.0.0'

dependencies:
  flutter:
    sdk: flutter

flutter:
  plugin:
    platforms:
      android:
        package: iq.maksaab.play_integrity
        pluginClass: PlayIntegrityPlugin
"""

files[f"{P}/lib/play_integrity.dart"] = """import 'package:flutter/services.dart';

const _channel = MethodChannel('iq.maksaab/play_integrity');

Future<String?> requestIntegrityToken(String nonce, int cloudProjectNumber) =>
    _channel.invokeMethod<String>('requestToken', {'nonce': nonce, 'project': cloudProjectNumber});
"""

files[f"{P}/android/build.gradle"] = """group 'iq.maksaab.play_integrity'

apply plugin: 'com.android.library'
apply plugin: 'kotlin-android'

android {
    namespace 'iq.maksaab.play_integrity'
    compileSdk 35

    defaultConfig {
        minSdk 23
    }
    compileOptions {
        sourceCompatibility JavaVersion.VERSION_17
        targetCompatibility JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = '17'
    }
}

dependencies {
    implementation 'com.google.android.play:integrity:1.4.0'
}
"""

files[f"{P}/android/src/main/kotlin/iq/maksaab/play_integrity/PlayIntegrityPlugin.kt"] = """package iq.maksaab.play_integrity

import android.content.Context
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.IntegrityTokenRequest
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class PlayIntegrityPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "iq.maksaab/play_integrity")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "requestToken") return result.notImplemented()
        val nonce = call.argument<String>("nonce")
        val project = call.argument<Number>("project")?.toLong()
        if (nonce == null || project == null) return result.error("bad_args", "nonce and project required", null)
        val request = IntegrityTokenRequest.builder()
            .setNonce(nonce)
            .setCloudProjectNumber(project)
            .build()
        IntegrityManagerFactory.create(context)
            .requestIntegrityToken(request)
            .addOnSuccessListener { result.success(it.token()) }
            .addOnFailureListener { result.error("integrity_failed", it.message, null) }
    }
}
"""

sub("app/pubspec.yaml", "  url_launcher: ^6.3.0\n",
    "  url_launcher: ^6.3.0\n  play_integrity:\n    path: packages/play_integrity\n")

sub("app/lib/data/api_client.dart", "  // ---------- data ----------\n",
    """  Future<String> integrityNonce(String deviceId) => _call(() async {
        final r = await _plain.post('/auth/integrity-nonce', data: {'deviceId': deviceId});
        return r.data['nonce'] as String;
      });

  // ---------- data ----------
""")

A = "app/lib/state/auth_state.dart"
sub(A, "import 'package:flutter/foundation.dart';\n",
    "import 'package:flutter/foundation.dart';\nimport 'package:flutter/services.dart';\nimport 'package:play_integrity/play_integrity.dart';\n")
sub(A, "enum AuthStatus { unknown, signedOut, signedIn }\n", """enum AuthStatus { unknown, signedOut, signedIn }

/// رقم مشروع Google Cloud. القيمة 0 تعني أن Play Integrity غير مفعّل في هذا البناء.
const _cloudProject = int.fromEnvironment('PLAY_CLOUD_PROJECT');
""")
sub(A, "    await api.login(firebaseIdToken, deviceId);\n", """    String? integrityToken;
    if (_cloudProject != 0) {
      final nonce = await api.integrityNonce(deviceId);
      try {
        integrityToken = await requestIntegrityToken(nonce, _cloudProject);
      } on PlatformException {
        throw ApiException('تعذّر التحقق من سلامة التطبيق أو الجهاز.');
      }
    }
    await api.login(firebaseIdToken, deviceId, integrityToken: integrityToken);
""")

for path, text in files.items():
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_text(text, encoding="utf-8", newline="\n")
    print("wrote", path)
