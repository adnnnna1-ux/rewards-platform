import 'package:intl/intl.dart';

class Fmt {
  static String usd(num micro) {
    final v = micro / 1e6;
    final sign = v < 0 ? '-' : '';
    final a = v.abs();
    return '$sign\$${a < 1 ? a.toStringAsFixed(4) : a.toStringAsFixed(2)}';
  }

  /// المكافئ بالدينار بسعر صرف يأتي من الخادم. بدون سعر موثّق لا يُعرض شيء.
  static String? iqd(num micro, double? rate) {
    if (rate == null || rate <= 0) return null;
    final n = (micro / 1e6 * rate).round();
    return '${NumberFormat.decimalPattern('en').format(n)} د.ع';
  }

  /// "10,000 د.ع ($7.50)" أو "$7.50" إذا لا يوجد سعر صرف.
  static String both(num micro, double? rate) {
    final d = iqd(micro, rate);
    return d == null ? usd(micro) : '$d (${usd(micro)})';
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
