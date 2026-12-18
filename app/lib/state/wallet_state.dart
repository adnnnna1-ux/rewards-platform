import 'package:flutter/foundation.dart';
import '../data/api_client.dart';
import '../data/models.dart';
import '../data/offerwall.dart';

class WalletState extends ChangeNotifier {
  WalletState(this.api);
  final ApiClient api;

  UserInfo? user;
  List<LedgerItem> history = [];
  List<Withdrawal> withdrawals = [];
  List<Offerwall> offerwalls = [];
  AppSettings? settings;
  bool loading = false;
  String? error;

  int get balance => user?.balanceMicro ?? 0;
  double? get rate => settings?.usdToIqd;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await _fetch();
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> _fetch() async {
    final me = await api.getMe();
    user = me.$1;
    history = me.$2;
    settings = await api.getConfig();
    withdrawals = await api.getWithdrawals();
    await _fetchOfferwalls();
  }

  /// فشل جلب العروض لا يمنع باقي التطبيق من العمل.
  Future<void> _fetchOfferwalls() async {
    try {
      final r = await api.dio.get('/offerwalls');
      offerwalls = (r.data as List).map((e) => Offerwall.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      offerwalls = [];
    }
  }

  Future<void> withdraw(int amountMicro, String method, String destination) async {
    await api.createWithdrawal(amountMicro, method, destination);
    await _fetch();
    notifyListeners();
  }
}
