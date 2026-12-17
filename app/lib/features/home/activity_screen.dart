import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../state/wallet_state.dart';
import '../../widgets/common.dart';

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.watch<WalletState>().history;
    return Scaffold(
      appBar: AppBar(title: const Text('سجل الحركات')),
      body: h.isEmpty
          ? const Center(child: EmptyState('لا توجد حركات', 'ستظهر هنا كل مكافآتك وعمليات السحب.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
              children: [
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Column(children: [for (final e in h) LedgerTile(e.amountMicro, e.kind, e.createdAt)]),
                ),
              ],
            ),
    );
  }
}
