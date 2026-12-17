import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../state/wallet_state.dart';
import '../../widgets/common.dart';
import 'activity_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onTasks, required this.onWithdraw});
  final VoidCallback onTasks;
  final VoidCallback onWithdraw;

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WalletState>();
    final s = w.settings;

    if (w.user == null) {
      return Center(
        child: w.error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.wifi_off_rounded, size: 44),
                  const SizedBox(height: 12),
                  Text(w.error!, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: w.load, child: const Text('إعادة المحاولة')),
                ]),
              )
            : const CircularProgressIndicator(),
      );
    }

    return RefreshIndicator(
      onRefresh: w.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          Text('أهلاً بك', style: Theme.of(context).textTheme.headlineSmall),
          Text(Fmt.maskPhone(w.user!.phone),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          const SizedBox(height: 16),
          BalanceCard(balanceMicro: w.balance, minMicro: s?.minWithdrawMicro ?? 0, onWithdraw: onWithdraw),
          const SizedBox(height: 14),
          if (s != null)
            Row(children: [
              Expanded(child: _Stat('إعلانات اليوم', '${s.adsToday}/${s.maxAdsPerDay}', Icons.play_circle_outline_rounded)),
              const SizedBox(width: 10),
              Expanded(child: _Stat('مكافأة الإعلان', Fmt.usd(s.adRewardMicro), Icons.monetization_on_outlined)),
              const SizedBox(width: 10),
              Expanded(child: _Stat('نسبتك', '${s.userSharePercent}%', Icons.pie_chart_outline_rounded)),
            ]),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: onTasks, icon: const Icon(Icons.play_arrow_rounded), label: const Text('ابدأ بجمع الأرباح')),
          SectionTitle(
            'آخر الحركات',
            action: w.history.isEmpty
                ? null
                : TextButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ActivityScreen())),
                    child: const Text('عرض الكل'),
                  ),
          ),
          if (w.history.isEmpty)
            const AppCard(child: Center(child: EmptyState('لا توجد حركات بعد', 'شاهد أول إعلان وسيظهر رصيدك هنا.')))
          else
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(children: [
                for (final h in w.history.take(5)) LedgerTile(h.amountMicro, h.kind, h.createdAt),
              ]),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.icon);
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 22, color: cs.primary),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(color: cs.outline, fontSize: 12)),
      ]),
    );
  }
}
