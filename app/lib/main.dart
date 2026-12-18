import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'data/api_client.dart';
import 'state/auth_state.dart';
import 'state/wallet_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  final api = ApiClient();
  await api.loadTokens();

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthState(api)..init()),
      ChangeNotifierProvider(create: (_) => WalletState(api)),
    ],
    child: const RewardsApp(),
  ));
}
