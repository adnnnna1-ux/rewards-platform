import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/format.dart';
import '../core/theme.dart';

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Row(
          children: [
            Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
            if (action != null) action!,
          ],
        ),
      );
}

class StarPatternPainter extends CustomPainter {
  StarPatternPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const cell = 46.0;
    const half = 14.0;
    final r = Rect.fromCenter(center: Offset.zero, width: half * 2, height: half * 2);
    var row = 0;
    for (double y = 0; y < size.height + cell; y += cell, row++) {
      for (double x = 0; x < size.width + cell; x += cell) {
        final cx = x + (row.isEven ? 0 : cell / 2);
        canvas.save();
        canvas.translate(cx, y);
        canvas.drawRect(r, p);
        canvas.rotate(math.pi / 4);
        canvas.drawRect(r, p);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(StarPatternPainter old) => old.color != color;
}

/// العنصر المميز بالتطبيق: بطاقة الرصيد بنقش النجمة الثمانية.
class BalanceCard extends StatelessWidget {
  const BalanceCard({
    super.key,
    required this.balanceMicro,
    required this.minMicro,
    this.usdToIqd,
    this.rateDate,
    this.onWithdraw,
  });
  final int balanceMicro;
  final int minMicro;
  final double? usdToIqd;
  final String? rateDate;
  final VoidCallback? onWithdraw;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final reached = minMicro > 0 && balanceMicro >= minMicro;
    final progress = minMicro <= 0 ? 0.0 : (balanceMicro / minMicro).clamp(0.0, 1.0);
    final iqd = Fmt.iqd(balanceMicro, usdToIqd);
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Palette.azureDeep, Palette.azure]),
        ),
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: StarPatternPainter(Colors.white.withOpacity(0.07)))),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('رصيدك المتاح', style: text.bodyLarge?.copyWith(color: Colors.white70)),
                  const SizedBox(height: 6),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: balanceMicro.toDouble()),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => Text(
                      Fmt.usd(v.round()),
                      style: text.displaySmall?.copyWith(color: Palette.gold, fontWeight: FontWeight.w700, fontSize: 44),
                    ),
                  ),
                  if (iqd != null) Text('≈ $iqd', style: text.bodyMedium?.copyWith(color: Colors.white60)),
                  if (iqd != null && rateDate != null)
                    Text('سعر الصرف بتاريخ $rateDate', style: text.bodySmall?.copyWith(color: Colors.white38)),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: Colors.white.withOpacity(0.15),
                      valueColor: const AlwaysStoppedAnimation(Palette.gold),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    reached
                        ? 'وصلت للحد الأدنى. يمكنك طلب السحب الآن.'
                        : 'الحد الأدنى للسحب: ${Fmt.both(minMicro, usdToIqd)}',
                    style: text.bodySmall?.copyWith(color: Colors.white70),
                  ),
                  if (onWithdraw != null) ...[
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: reached ? onWithdraw : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: Palette.gold,
                        foregroundColor: Palette.darkBackground,
                        disabledBackgroundColor: Colors.white.withOpacity(0.12),
                        disabledForegroundColor: Colors.white38,
                      ),
                      child: const Text('اطلب السحب'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'pending' => ('قيد المراجعة', Palette.warn),
      'approved' => ('تمت الموافقة', Colors.lightBlue),
      'paid' => ('تم الدفع', Palette.ok),
      'rejected' => ('مرفوض', Palette.bad),
      _ => (status, Colors.grey),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.14), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.title, this.hint, {super.key});
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Column(
          children: [
            Icon(Icons.hourglass_empty_rounded, size: 38, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(hint, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          ],
        ),
      );
}

class LedgerTile extends StatelessWidget {
  const LedgerTile(this.amount, this.kind, this.date, {super.key});
  final int amount;
  final String kind;
  final String date;

  @override
  Widget build(BuildContext context) {
    final plus = amount >= 0;
    final c = plus ? Palette.ok : Palette.bad;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: CircleAvatar(
        backgroundColor: c.withOpacity(0.12),
        child: Icon(plus ? Icons.south_west_rounded : Icons.north_east_rounded, color: c, size: 20),
      ),
      title: Text(Fmt.kind(kind), style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(Fmt.date(date), textDirection: TextDirection.ltr, textAlign: TextAlign.right),
      trailing: Text(
        '${plus ? '+' : ''}${Fmt.usd(amount)}',
        textDirection: TextDirection.ltr,
        style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 15),
      ),
    );
  }
}
