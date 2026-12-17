import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/ads_state.dart';
import '../../state/wallet_state.dart';
import '../../widgets/common.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});
  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  bool _showing = false;
  bool _verifying = false;

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _watch() async {
    final wallet = context.read<WalletState>();
    final ads = context.read<AdsState>();
    final user = wallet.user;
    if (user == null) return;
    final before = wallet.balance;

    setState(() => _showing = true);
    final earned = await ads.show(user.id);
    if (!mounted) return;
    setState(() {
      _showing = false;
      _verifying = earned;
    });
    if (!earned) {
      _snack('لم تكتمل المشاهدة. شاهد الإعلان حتى النهاية لتحصل على المكافأة.');
      return;
    }
    final ok = await wallet.waitForCredit(before);
    if (!mounted) return;
    setState(() => _verifying = false);
    _snack(ok
        ? 'تمت إضافة ${Fmt.usd(wallet.balance - before)} إلى رصيدك'
        : 'جارٍ تأكيد المكافأة. ستظهر في رصيدك خلال لحظات.');
  }

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WalletState>();
    final ads = context.watch<AdsState>();
    final s = w.settings;
    final left = s?.adsLeft ?? 0;
    final capped = s != null && left == 0;
    final canWatch = ads.ready && !capped && !_showing && !_verifying && w.user != null;
    final cs = Theme.of(context).colorScheme;

    String label;
    if (_verifying) {
      label = 'جارٍ تأكيد المكافأة...';
    } else if (capped) {
      label = 'انتهى حد اليوم. عد غداً';
    } else if (!ads.ready) {
      label = 'جارٍ تحميل الإعلان...';
    } else {
      label = 'شاهد إعلاناً الآن';
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        Text('المهام', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Palette.gold.withOpacity(0.2), borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.smart_display_rounded, color: Palette.warn, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('شاهد إعلاناً واربح', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(s == null ? '' : 'تحصل على ${Fmt.usd(s.adRewardMicro)} عن كل إعلان',
                      style: TextStyle(color: cs.outline)),
                ]),
              ),
            ]),
            if (s != null) ...[
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: s.maxAdsPerDay == 0 ? 0 : s.adsToday / s.maxAdsPerDay, minHeight: 8),
              ),
              const SizedBox(height: 6),
              Text('المتبقي اليوم: $left من ${s.maxAdsPerDay}', style: TextStyle(color: cs.outline, fontSize: 12)),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: canWatch ? _watch : null,
              icon: (_showing || _verifying || (!ads.ready && !capped))
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
                  : const Icon(Icons.play_arrow_rounded),
              label: Text(label),
            ),
          ]),
        ),
        const SectionTitle('قريباً'),
        const _SoonTile(Icons.apps_rounded, 'تثبيت التطبيقات', 'أرباح أعلى مقابل تجربة تطبيقات جديدة'),
        const SizedBox(height: 10),
        const _SoonTile(Icons.fact_check_outlined, 'الاستبيانات', 'أجب عن أسئلة قصيرة واربح'),
        const SizedBox(height: 18),
        Text(
          'المكافآت تُضاف بعد تأكيد الإعلان من الخادم، ولا يمكن إضافتها من التطبيق نفسه.',
          textAlign: TextAlign.center,
          style: TextStyle(color: cs.outline, fontSize: 12),
        ),
      ],
    );
  }
}

class _SoonTile extends StatelessWidget {
  const _SoonTile(this.icon, this.title, this.sub);
  final IconData icon;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Opacity(
      opacity: 0.65,
      child: AppCard(
        child: Row(children: [
          Icon(icon, color: cs.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(sub, style: TextStyle(color: cs.outline, fontSize: 12)),
            ]),
          ),
          Icon(Icons.lock_clock_outlined, color: cs.outline, size: 20),
        ]),
      ),
    );
  }
}
