import 'package:flutter/material.dart';
import '../../widgets/common.dart';

/// كتالوج المهام. لا تُعرض مهمة بمكافأة نقدية إلا بعد اعتماد المزود
/// الحوافز النقدية بالعراق (انظر docs/PRODUCT_SPEC.md). لذلك القائمة هنا تمهيدية حتى يُفعّل أول مزود.
class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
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
                'تظهر هنا المهام والعروض من مزودين معتمدين. لا تُضاف أي مكافأة إلا بعد تأكيد المزود أنك أكملت المهمة، وقد تستغرق المراجعة بعض الوقت.',
                style: TextStyle(height: 1.6),
              ),
            ),
          ]),
        ),
        const SectionTitle('قريباً'),
        const _SoonTile(Icons.apps_rounded, 'العروض والمهام', 'تُفعّل بعد اعتماد المزودين في العراق'),
        const SizedBox(height: 10),
        const _SoonTile(Icons.fact_check_outlined, 'الاستبيانات', 'أجب عن أسئلة قصيرة من مزودين موثوقين'),
        const SizedBox(height: 18),
        Text(
          'لا نعرض مكافآت نقدية على مشاهدة الإعلانات.',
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
