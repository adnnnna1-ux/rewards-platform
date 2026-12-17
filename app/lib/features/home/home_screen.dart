import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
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
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          Row(children: [
            Container(
              width: 46, height: 46,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Palette.emeraldDeep, Palette.navy]),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Palette.emerald.withOpacity(0.45)),
              ),
              child: const Center(child: Text('M', style: TextStyle(color: Palette.mint, fontSize: 25, fontWeight: FontWeight.w900))),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('MAKSAAB', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, letterSpacing: 1.1)),
              Text('وقتك له قيمة', style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12)),
            ])),
            IconButton(tooltip: 'تحديث الرصيد', onPressed: w.load, icon: const Icon(Icons.refresh_rounded)),
          ]),
          const SizedBox(height: 22),
          Text('أهلاً بك في مكسب', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(Fmt.maskPhone(w.user!.phone), textDirection: TextDirection.ltr, textAlign: TextAlign.right,
              style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          const SizedBox(height: 18),
          BalanceCard(balanceMicro: w.balance, minMicro: s?.minWithdrawMicro ?? 0, onWithdraw: onWithdraw),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: _Stat('حركات الحساب', w.history.length.toString(), Icons.receipt_long_rounded)),
            const SizedBox(width: 10),
            Expanded(child: _Stat('طلبات السحب', w.withdrawals.length.toString(), Icons.account_balance_wallet_outlined)),
            const SizedBox(width: 10),
            Expanded(child: _Stat('نسبة المكافأة', (s?.userSharePercent ?? 30).toString() + '%', Icons.percent_rounded)),
          ]),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: onTasks, icon: const Icon(Icons.rocket_launch_rounded), label: const Text('استكشف المهام')),
          const SizedBox(height: 8),
          AppCard(child: Row(children: [
            const Icon(Icons.shield_moon_rounded, color: Palette.emerald, size: 25),
            const SizedBox(width: 12),
            Expanded(child: Text('في مكسب، لا تُضاف المكافآت إلا بعد تأكيد المهمة من المزود.',
                style: TextStyle(color: Theme.of(context).colorScheme.outline, height: 1.4, fontSize: 12))),
          ])),
          SectionTitle('آخر الحركات',
            action: w.history.isEmpty ? null : TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ActivityScreen())),
              child: const Text('عرض الكل'),
            )),
          if (w.history.isEmpty)
            const AppCard(child: Center(child: EmptyState('لا توجد حركات بعد', 'ستظهر هنا المكافآت المؤكدة وعمليات المحفظة.')))
          else
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(children: [for (final h in w.history.take(5)) LedgerTile(h.amountMicro, h.kind, h.createdAt)]),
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
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 21, color: cs.primary),
        const SizedBox(height: 10),
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, textDirection: TextDirection.ltr,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
        const SizedBox(height: 3),
        Text(label, style: TextStyle(color: cs.outline, fontSize: 11)),
      ]),
    );
  }
}
