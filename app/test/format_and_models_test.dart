import 'package:flutter_test/flutter_test.dart';
import 'package:rewards_app/core/format.dart';
import 'package:rewards_app/data/demo_api.dart';
import 'package:rewards_app/data/models.dart';

void main() {
  test('Fmt normalizes Arabic-Indic digits and formats USD/IQD', () {
    expect(Fmt.toLatinDigits('٠٧٧٠١٢٣٤٥٦٧'), '07701234567');
    expect(Fmt.usd(7633588), '\$7.63');
    expect(Fmt.iqd(7633588, 1310), '10,000 د.ع');
    expect(Fmt.iqd(7633588, null), isNull);
    expect(Fmt.both(7633588, 1310), '10,000 د.ع (\$7.63)');
  });

  test('Models parse optional fields safely for backward compatibility', () {
    final oldUser = UserInfo.fromJson({'id': 'u1', 'phone': '+9647700000000', 'balance_micro': 1000});
    expect(oldUser.pendingMicro, 0);
    expect(oldUser.lifetimeEarnedMicro, 0);

    final newUser = UserInfo.fromJson({
      'id': 'u1',
      'phone': '+9647700000000',
      'balance_micro': 1000,
      'pending_micro': 2000,
      'lifetime_earned_micro': 5000,
    });
    expect(newUser.pendingMicro, 2000);
    expect(newUser.lifetimeEarnedMicro, 5000);

    final oldSettings = AppSettings.fromJson({'minWithdrawMicro': 7692308, 'userSharePercent': 25});
    expect(oldSettings.enabledWithdrawMethods, isEmpty);

    final newSettings = AppSettings.fromJson({
      'minWithdrawMicro': 7692308,
      'userSharePercent': 25,
      'usdToIqd': 1300,
      'rateDate': '2026-12-21',
      'enabledWithdrawMethods': ['asiacell', 'zaincash'],
    });
    expect(newSettings.enabledWithdrawMethods, ['asiacell', 'zaincash']);
  });

  test('DemoApiClient aligns share, minimum withdrawal, pending and lifetime totals', () async {
    final api = DemoApiClient();
    final cfg = await api.getConfig();
    expect(cfg.userSharePercent, 25);
    expect(cfg.minWithdrawMicro, 7633588);
    expect(cfg.enabledWithdrawMethods, isNotEmpty);

    final (user0, _) = await api.getMe();
    expect(user0.pendingMicro, 0);
    expect(user0.lifetimeEarnedMicro, 8500000);

    await api.createWithdrawal(cfg.minWithdrawMicro, 'asiacell', '07701234567');
    final (user1, _) = await api.getMe();
    expect(user1.balanceMicro, 8500000 - cfg.minWithdrawMicro);
    expect(user1.pendingMicro, cfg.minWithdrawMicro);
    expect(user1.lifetimeEarnedMicro, 8500000);
  });
}
