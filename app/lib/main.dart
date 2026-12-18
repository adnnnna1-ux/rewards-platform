import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'core/config.dart';
import 'data/api_client.dart';
import 'data/demo_api.dart';
import 'state/auth_state.dart';
import 'state/wallet_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Demo mode must show the app immediately and must never wait for Firebase
  // or secure storage. This makes the preview usable on a clean device.
  if (AppConfig.demo) {
    runApp(_buildApp(DemoApiClient()));
    return;
  }

  try {
    await Firebase.initializeApp();
    final api = ApiClient();
    await api.loadTokens();
    runApp(_buildApp(api));
  } catch (error, stackTrace) {
    debugPrint('MAKSAAB startup failed: $error');
    debugPrintStack(stackTrace: stackTrace);
    runApp(_StartupErrorApp(message: error.toString()));
  }
}

Widget _buildApp(ApiClient api) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthState(api)..init()),
      ChangeNotifierProvider(create: (_) => WalletState(api)),
    ],
    child: const RewardsApp(),
  );
}

class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: const Color(0xFFF3F8FF),
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, color: Color(0xFFB42318), size: 52),
                    const SizedBox(height: 16),
                    const Text(
                      'تعذّر تشغيل مكسب',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'حدث خطأ أثناء تهيئة التطبيق. أعد المحاولة بعد التحقق من الإعدادات والاتصال.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    SelectableText(message, textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
