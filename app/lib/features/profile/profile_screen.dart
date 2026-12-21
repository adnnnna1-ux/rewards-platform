import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../state/auth_state.dart';
import '../../state/wallet_state.dart';
import '../../widgets/common.dart';
import '../home/activity_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _info(BuildContext c, String title, String body) => showDialog(
        context: c,
        builder: (_) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('حسناً'))],
        ),
      );

  Future<void> _logout(BuildContext c) async {
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('هل تريد الخروج من حسابك؟ رصيدك محفوظ ويمكنك الدخول لاحقاً.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('خروج')),
        ],
      ),
    );
    if (ok == true && c.mounted) await c.read<AuthState>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WalletState>();
    final cs = Theme.of(context).colorScheme;
    final share = w.settings?.userSharePercent ?? 25;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        Text('حسابي', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 14),
        AppCard(
          child: Row(children: [
            CircleAvatar(radius: 26, backgroundColor: cs.primaryContainer, child: Icon(Icons.person_rounded, color: cs.primary, size: 28)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(w.user == null ? '' : Fmt.maskPhone(w.user!.phone), textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text('الرصيد ${Fmt.usd(w.balance)}', style: TextStyle(color: cs.outline)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('سجل الحركات'),
              trailing: const Icon(Icons.chevron_left_rounded),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ActivityScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.pie_chart_outline_rounded),
              title: const Text('كيف تُحسب أرباحي؟'),
              trailing: const Icon(Icons.chevron_left_rounded),
              onTap: () => _info(
                context,
                'كيف تُحسب أرباحي؟',
                'نسبة $share% هي هدف تجاري قابل للتعديل من صافي الإيراد القابل للتوزيع، وليست وعداً بعائد ثابت.\n\n'
                    'تُضاف المكافأة إلى رصيدك بعد تأكيد مزود المهمة، وقد تُلغى إذا ألغاها المزود.',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: const Text('الشروط والقواعد'),
              trailing: const Icon(Icons.chevron_left_rounded),
              onTap: () => _info(
                context,
                'الشروط والقواعد',
                '• حساب واحد لكل شخص وجهاز واحد.\n'
                    '• يُمنع استخدام البرامج الآلية أو تعدد الحسابات أو الشبكات الوهمية (VPN).\n'
                    '• أي نشاط مشبوه قد يؤدي إلى إيقاف الحساب.\n'
                    '• تُراجَع طلبات السحب يدوياً قبل التحويل.\n'
                    '• لا نمنح مكافآت نقدية على مشاهدة الإعلانات.',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('سياسة الخصوصية'),
              trailing: const Icon(Icons.chevron_left_rounded),
              onTap: () => _info(
                context,
                'سياسة الخصوصية',
                'نجمع الحد الأدنى اللازم لتشغيل الحساب وحمايته:\n'
                    '• رقم الهاتف للتحقق من الدخول عبر SMS.\n'
                    '• معرّف جهاز مُجزّأ (hashed) لمنع تعدد الحسابات.\n'
                    '• سجل المهام وطلبات السحب لحفظ الرصيد.\n\n'
                    'لا نبيع بياناتك الشخصية، وتُحفظ رموز الجلسة مشفّرة على جهازك. قبل النشر على Google Play يُنشر رابط السياسة الرسمية ووسيلة الدعم.',
              ),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: () => _logout(context),
          icon: const Icon(Icons.logout_rounded),
          label: const Text('تسجيل الخروج'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        ),
        const SizedBox(height: 16),
        Center(child: Text('الإصدار 1.0.0', style: TextStyle(color: cs.outline, fontSize: 12))),
      ],
    );
  }
}
