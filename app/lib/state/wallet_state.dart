import 'package:flutter/foundation.dart';
import '../data/api_client.dart';
import '../data/models.dart';

class WalletState extends ChangeNotifier {
  WalletState(this.api);
  final ApiClient api;

  UserInfo? user;
  List<LedgerItem> history = [];
  List<Withdrawal> withdrawals = [];
  AppSettings? settings;
  bool loading = false;
  String? error;

  int get balance => user?.balanceMicro ?? 0;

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
  }

  /// بعد مشاهدة الإعلان، السيرفر يستلم التأكيد من غوغل خلال ثوانٍ. ننتظر ظهور الرصيد.
  Future<bool> waitForCredit(int before) async {
    for (var i = 0; i < 7; i++) {
      await Future.delayed(const Duration(seconds: 2));
      try {
        await _fetch();
        notifyListeners();
        if (balance > before) return true;
      } on ApiException {
        // نكمل المحاولة
      }
    }
    return false;
  }

  Future<void> withdraw(int amountMicro, String method, String destination) async {
    await api.createWithdrawal(amountMicro, method, destination);
    await _fetch();
    notifyListeners();
  }
}
