class UserInfo {
  final String id;
  final String phone;
  final int balanceMicro;
  final int pendingMicro;
  final int lifetimeEarnedMicro;
  UserInfo(
    this.id,
    this.phone,
    this.balanceMicro, {
    this.pendingMicro = 0,
    this.lifetimeEarnedMicro = 0,
  });
  factory UserInfo.fromJson(Map<String, dynamic> j) => UserInfo(
        j['id'] as String,
        j['phone'] as String,
        (j['balance_micro'] as num).toInt(),
        pendingMicro: (j['pending_micro'] as num?)?.toInt() ?? 0,
        lifetimeEarnedMicro: (j['lifetime_earned_micro'] as num?)?.toInt() ?? 0,
      );
}

class LedgerItem {
  final int amountMicro;
  final String kind;
  final String createdAt;
  LedgerItem(this.amountMicro, this.kind, this.createdAt);
  factory LedgerItem.fromJson(Map<String, dynamic> j) =>
      LedgerItem((j['amount_micro'] as num).toInt(), j['kind'] as String, j['created_at'] as String);
}

class Withdrawal {
  final String id;
  final int amountMicro;
  final String method;
  final String status;
  final String createdAt;
  Withdrawal(this.id, this.amountMicro, this.method, this.status, this.createdAt);
  factory Withdrawal.fromJson(Map<String, dynamic> j) => Withdrawal(
        j['id'] as String,
        (j['amount_micro'] as num).toInt(),
        j['method'] as String,
        j['status'] as String,
        j['created_at'] as String,
      );
}

class AppSettings {
  final int minWithdrawMicro;
  final int userSharePercent;
  final double? usdToIqd;
  final String? rateDate;
  final List<String> enabledWithdrawMethods;
  AppSettings(
    this.minWithdrawMicro,
    this.userSharePercent,
    this.usdToIqd,
    this.rateDate, {
    this.enabledWithdrawMethods = const [],
  });
  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        (j['minWithdrawMicro'] as num).toInt(),
        (j['userSharePercent'] as num).toInt(),
        (j['usdToIqd'] as num?)?.toDouble(),
        j['rateDate'] as String?,
        enabledWithdrawMethods: (j['enabledWithdrawMethods'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      );
}
