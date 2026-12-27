import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/offerwall.dart';
import '../../state/wallet_state.dart';
import '../../widgets/common.dart';
import 'direct_tasks_section.dart';

/// كتالوج المهام. المزودون يظهرون هنا تلقائياً بعد تفعيلهم من الخادم
/// (بعد موافقة كتابية على الحوافز النقدية بالعراق). لا مكافأة نقدية على الإعلانات.
class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  Future<void> _open(BuildContext c, Offerwall o) async {
    final uri = Uri.tryParse(o.url);
    var ok = false;
    if (uri != null && uri.scheme == 'https') {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    if (!ok && c.mounted) {
      ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('تعذّر فتح المهام. حاول لاحقاً.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final w = context.watch<WalletState>();
    return RefreshIndicator(
      onRefresh: w.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          Text('المهام', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 14),
          AppCard(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, color: cs.primary),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'تظهر هنا المهام من مزودين معتمدين. لا تُضاف أي مكافأة إلا بعد تأكيد المزود أنك أكملت المهمة، وقد تستغرق المراجعة بعض الوقت. بعد العودة من صفحة المزود يُحدّث رصيدك تلقائياً.',
                  style: TextStyle(height: 1.6),
                ),
              ),
            ]),
          ),
          const DirectTasksSection(),
          if (w.offerwalls.isNotEmpty) ...[
            const SectionTitle('متاح الآن'),
            for (final o in w.offerwalls)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  onTap: o.id == 'demo'
                      ? () => ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('هذه بطاقة معاينة فقط. المهام الفعلية ستتوفر بعد اعتماد مزود الخدمة.')),
                          )
                      : () => _open(context, o),
                  child: Row(children: [
                    Icon(Icons.task_alt_rounded, color: cs.primary),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        o.id == 'demo' ? 'عرض تجريبي (معاينة فقط - لا مكافآت حقيقية)' : o.name,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                    const Icon(Icons.open_in_new_rounded, size: 20),
                  ]),
                ),
              ),
          ] else ...[
            const SectionTitle('قريباً'),
            const _SoonTile(Icons.apps_rounded, 'العروض والمهام', 'تُفعّل بعد اعتماد المزودين في العراق'),
            const SizedBox(height: 10),
            const _SoonTile(Icons.fact_check_outlined, 'الاستبيانات', 'أجب عن أسئلة قصيرة من مزودين موثوقين'),
          ],
          const SizedBox(height: 18),
          Text(
            'لا نعرض مكافآت نقدية على مشاهدة الإعلانات.',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.outline, fontSize: 12),
          ),
        ],
      ),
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
