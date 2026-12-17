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
  final int adRewardMicro;
  final int maxAdsPerDay;
  final int adsToday;
  final int usdToIqd;
  final int minWithdrawIqd;
  final String exchangeRateUpdatedAt;
  AppSettings(this.minWithdrawMicro, this.userSharePercent, this.adRewardMicro, this.maxAdsPerDay, this.adsToday,
      this.usdToIqd, this.minWithdrawIqd, this.exchangeRateUpdatedAt);
  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        (j['minWithdrawMicro'] as num).toInt(),
        (j['userSharePercent'] as num).toInt(),
        (j['adRewardMicro'] as num).toInt(),
        (j['maxAdsPerDay'] as num).toInt(),
        (j['adsToday'] as num).toInt(),
        (j['usdToIqd'] as num).toInt(),
        (j['minWithdrawIqd'] as num).toInt(),
        j['exchangeRateUpdatedAt'] as String,
      );
  int get adsLeft => (maxAdsPerDay - adsToday).clamp(0, maxAdsPerDay);
}
