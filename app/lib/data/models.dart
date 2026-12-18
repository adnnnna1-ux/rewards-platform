class UserInfo {
  final String id;
  final String phone;
  final int balanceMicro;
  UserInfo(this.id, this.phone, this.balanceMicro);
  factory UserInfo.fromJson(Map<String, dynamic> j) =>
      UserInfo(j['id'] as String, j['phone'] as String, (j['balance_micro'] as num).toInt());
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
  AppSettings(this.minWithdrawMicro, this.userSharePercent, this.usdToIqd, this.rateDate);
  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        (j['minWithdrawMicro'] as num).toInt(),
        (j['userSharePercent'] as num).toInt(),
        (j['usdToIqd'] as num?)?.toDouble(),
        j['rateDate'] as String?,
      );
}
