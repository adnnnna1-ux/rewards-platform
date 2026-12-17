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
  await Firebase.initializeApp();
  await MobileAds.instance.initialize();
  final api = ApiClient();
  await api.loadTokens();

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthState(api)..init()),
      ChangeNotifierProvider(create: (_) => WalletState(api)),
      ChangeNotifierProvider(create: (_) => AdsState()),
    ],
    child: const RewardsApp(),
  ));
}
