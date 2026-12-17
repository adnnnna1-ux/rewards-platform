import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

/// Cash-reward tasks remain unavailable until a provider is approved for Iraq
/// and its signed postback and commercial terms have been configured.
class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      children: [
        Text('مركز المهام', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text('مهام موثوقة ومكافآت مؤكدة', style: TextStyle(color: cs.outline)),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Palette.emeraldDeep, Palette.navy],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.verified_user_rounded, color: Palette.mint, size: 32),
              const SizedBox(height: 14),
              const Text(
                'نجهّز أولى المهام الموثوقة',
                style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'راح تظهر المهام هنا بعد ربط مزود يقبل المستخدمين من العراق ويسمح بالمكافآت النقدية، حتى نضمن أن كل مكافأة إلها مصدر تمويل حقيقي.',
                style: TextStyle(color: Colors.white.withOpacity(0.82), height: 1.55),
              ),
              const SizedBox(height: 16),
              Row(
                children: const [
                  Icon(Icons.lock_clock_rounded, color: Palette.mint, size: 18),
                  SizedBox(width: 8),
                  Text('الإطلاق التجريبي قيد التجهيز', style: TextStyle(color: Palette.mint, fontWeight: FontWeight.w700)),
                ],
              ),
            ],
          ),
        ),
        const SectionTitle('أنواع المهام المخطط لها'),
        const _TaskInfo(Icons.poll_rounded, 'استطلاعات الرأي', 'استبيانات من شركاء يسمحون بالمكافآت النقدية في العراق.'),
        const SizedBox(height: 10),
        const _TaskInfo(Icons.apps_rounded, 'تجربة التطبيقات', 'عروض تثبيت وتجربة وفق شروط المزود وبعد التحقق من الإنجاز.'),
        const SizedBox(height: 10),
        const _TaskInfo(Icons.assignment_turned_in_rounded, 'مهام الشركات', 'مهام مباشرة من معلنين وشركات بعقود واضحة.'),
        const SizedBox(height: 18),
        AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, color: cs.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'لن نعرض مكافأة نقدية قبل التأكد من شروط المزود وتوفر المهمة للعراق. مشاهدة إعلانات AdMob ليست مصدراً لمكافآت نقدية مباشرة.',
                  style: TextStyle(color: cs.outline, height: 1.5, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TaskInfo extends StatelessWidget {
  const _TaskInfo(this.icon, this.title, this.description);
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AppCard(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Palette.emerald.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: Palette.emerald),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(description, style: TextStyle(color: cs.outline, fontSize: 12, height: 1.4)),
              ],
            ),
          ),
          Icon(Icons.lock_outline_rounded, color: cs.outline, size: 18),
        ],
      ),
    );
  }
}
