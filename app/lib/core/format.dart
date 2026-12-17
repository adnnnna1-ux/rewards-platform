import 'package:intl/intl.dart';
import 'config.dart';

class Fmt {
  static String usd(num micro) {
    final v = micro / 1e6;
    final sign = v < 0 ? '-' : '';
    final a = v.abs();
    return '$sign\$${a < 1 ? a.toStringAsFixed(4) : a.toStringAsFixed(2)}';
  }

  static String iqd(num micro, {int? rate}) {
    final n = (micro / 1e6 * (rate ?? AppConfig.usdToIqd)).round();
    return '${NumberFormat.decimalPattern('en').format(n)} د.ع';
  }

  static String date(String iso) {
    try {
      return DateFormat('d/M/yyyy  h:mm a', 'en').format(DateTime.parse(iso).toLocal());
    } catch (_) {
      return '';
    }
  }

  static String maskPhone(String p) =>
      p.length >= 8 ? '${p.substring(0, 4)}•••••${p.substring(p.length - 3)}' : p;

  static String toLatinDigits(String s) {
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final b = StringBuffer();
    for (final c in s.split('')) {
      final i = ar.indexOf(c);
      b.write(i >= 0 ? '$i' : c);
    }
    return b.toString();
  }

  static String kind(String k) {
    switch (k) {
      case 'ad_reward':
        return 'مكافأة إعلان';
      case 'offer':
        return 'مهمة مكتملة';
      case 'offer_reversal':
        return 'إلغاء مهمة';
      case 'withdraw':
        return 'طلب سحب';
      case 'withdraw_refund':
        return 'إرجاع مبلغ السحب';
      default:
        return 'حركة';
    }
  }
}
