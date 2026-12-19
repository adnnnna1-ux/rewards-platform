import 'api_client.dart';
import 'models.dart';
import 'offerwall.dart';

/// واجهة تجريبية داخل الذاكرة: بيانات وهمية لمعاينة التصميم فقط (التطبيق يعرض شارة DEMO).
/// لا يتصل بأي خادم ولا تُنفّذ أي عملية حقيقية.
class DemoApiClient extends ApiClient {
  int _balance = 8500000; // 8.50$ وهمية
  final List<LedgerItem> _history = [
    LedgerItem(3300000, 'offer', _ago(1)),
    LedgerItem(5200000, 'offer', _ago(3)),
  ];
  final List<Withdrawal> _withdrawals = [];

  static String _ago(int days) =>
      DateTime.now().toUtc().subtract(Duration(days: days)).toIso8601String();

  @override
  bool get hasSession => true;

  @override
  Future<void> loadTokens() async {}

  @override
  Future<void> clear() async {}

  @override
  Future<(UserInfo, List<LedgerItem>)> getMe() async => (
        UserInfo('00000000-0000-4000-8000-000000000000', '+9647700000000', _balance),
        List<LedgerItem>.of(_history),
      );

  @override
  Future<AppSettings> getConfig() async => AppSettings(7633588, 25, 1310.0, '2026-12-19 (تجريبي)');

  @override
  Future<List<Withdrawal>> getWithdrawals() async => List<Withdrawal>.of(_withdrawals);

  @override
  Future<List<Offerwall>> getOfferwalls() async => [Offerwall('demo', 'عرض تجريبي (لا مكافآت حقيقية)', 'https://example.com/')];

  @override
  Future<void> createWithdrawal(int amountMicro, String method, String destination) async {
    if (amountMicro < 7633588) throw ApiException('المبلغ أقل من الحد الأدنى للسحب (10,000 د.ع).');
    if (amountMicro > _balance) throw ApiException('رصيدك غير كافٍ.');
    if (_withdrawals.any((w) => w.status == 'pending' || w.status == 'approved')) {
      throw ApiException('لديك طلب سحب قيد المعالجة. انتظر حتى ينتهي.');
    }
    final now = DateTime.now().toUtc().toIso8601String();
    _balance -= amountMicro;
    _history.insert(0, LedgerItem(-amountMicro, 'withdraw', now));
    _withdrawals.insert(0, Withdrawal('demo-${_withdrawals.length}', amountMicro, method, 'pending', now));
  }
}
