import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'data/api_client.dart';
import 'state/ads_state.dart';
import 'state/auth_state.dart';
import 'state/wallet_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase and ads are external services. A missing project configuration
  // must not prevent the application shell from opening.
  try {
    await Firebase.initializeApp();
  } on FirebaseException catch (error) {
    debugPrint('Firebase initialization skipped: ${error.code} - ${error.message}');
  } catch (error) {
    debugPrint('Firebase initialization failed: $error');
  }

  try {
    await MobileAds.instance.initialize();
  } catch (error) {
    debugPrint('Mobile Ads initialization skipped: $error');
  }

  final api = ApiClient();
  try {
    await api.loadTokens();
  } catch (error) {
    debugPrint('Stored session could not be loaded: $error');
  }

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthState(api)..init()),
      ChangeNotifierProvider(create: (_) => WalletState(api)),
      ChangeNotifierProvider(create: (_) => AdsState()),
    ],
    child: const RewardsApp(),
  ));
}
