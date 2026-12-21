import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/api_client.dart';
import '../../state/wallet_state.dart';
import '../../widgets/common.dart';

class WithdrawScreen extends StatefulWidget {
  const WithdrawScreen({super.key});
  @override
  State<WithdrawScreen> createState() => _WithdrawScreenState();
}

class _WithdrawScreenState extends State<WithdrawScreen> {
  String _method = 'asiacell';
  final _dest = TextEditingController();
  final _amount = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _dest.dispose();
    _amount.dispose();
    super.dispose();
  }

  String? _normalizeDest() {
    final raw = Fmt.toLatinDigits(_dest.text).trim();
    if (Methods.all[_method]!.kind == MethodKind.email) {
      return RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$').hasMatch(raw) && raw.length <= 40 ? raw : null;
    }
    var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.startsWith('964')) d = d.substring(3);
    if (d.startsWith('0')) d = d.substring(1);
    return RegExp(r'^7[0-9]{9}$').hasMatch(d) ? '0$d' : null;
  }

  int? _amountMicro() {
    final v = double.tryParse(Fmt.toLatinDigits(_amount.text).replaceAll(',', '.').trim());
    if (v == null || v <= 0) return null;
    return (v * 1e6).round();
  }

  Future<void> _submit() async {
    final w = context.read<WalletState>();
    final enabled = w.settings?.enabledWithdrawMethods ?? const <String>[];
    final selectedMethod = enabled.contains(_method) ? _method : (enabled.isNotEmpty ? enabled.first : '');
    final min = w.settings?.minWithdrawMicro ?? 0;
    if (selectedMethod.isEmpty) {
      setState(() => _error = 'لا توجد طرق سحب مفعّلة حالياً.');
      return;
    }
    if (selectedMethod != _method) _method = selectedMethod;
    final dest = _normalizeDest();
    final amount = _amountMicro();

    String? err;
    if (min <= 0) {
      err = 'تعذّر تحميل الحد الأدنى للسحب. حدّث الصفحة وحاول مجدداً.';
    } else if (dest == null) {
      err = Methods.all[_method]!.kind == MethodKind.email
          ? 'اكتب بريداً إلكترونياً صحيحاً.'
          : 'اكتب رقم هاتف عراقياً صحيحاً، مثل 07701234567';
    } else if (amount == null) {
      err = 'اكتب المبلغ المراد سحبه.';
    } else if (amount < min) {
      err = 'الحد الأدنى للسحب ${Fmt.both(min, w.rate)}';
    } else if (amount > w.balance) {
      err = 'المبلغ أكبر من رصيدك (${Fmt.usd(w.balance)})';
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() => _error = null);

    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('تأكيد طلب السحب', style: Theme.of(c).textTheme.titleLarge),
          const SizedBox(height: 16),
          _Row('المبلغ', Fmt.both(amount!, w.rate)),
          _Row('الطريقة', Methods.all[_method]!.label),
          _Row('الاستلام', dest!),
          const SizedBox(height: 8),
          Text('سيُخصم المبلغ من رصيدك الآن، ويُراجَع الطلب يدوياً قبل التحويل. إذا رُفض يرجع المبلغ إلى رصيدك.',
              style: TextStyle(color: Theme.of(c).colorScheme.outline, fontSize: 13)),
          const SizedBox(height: 18),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('تأكيد الطلب')),
          const SizedBox(height: 8),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        ]),
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await w.withdraw(amount!, _method, dest!);
      if (!mounted) return;
      _amount.clear();
      _dest.clear();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إرسال طلب السحب وهو قيد المراجعة.')));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WalletState>();
    final min = w.settings?.minWithdrawMicro ?? 0;
    final enabledMethods = w.settings?.enabledWithdrawMethods ?? const <String>[];
    final activeMethod = enabledMethods.contains(_method)
        ? _method
        : (enabledMethods.isNotEmpty ? enabledMethods.first : _method);
    final hasEnabledMethod = enabledMethods.isNotEmpty;
    final cs = Theme.of(context).colorScheme;
    final isEmail = Methods.all[activeMethod]!.kind == MethodKind.email;
    final minChipText = ((min / 1e2).ceil() / 1e4).toStringAsFixed(4);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        Text('طلب سحب', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text('رصيدك ${Fmt.usd(w.balance)}  •  الحد الأدنى ${Fmt.both(min, w.rate)}', style: TextStyle(color: cs.outline)),
        const SectionTitle('اختر طريقة الاستلام'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in Methods.all.entries)
              ChoiceChip(
                label: Text(enabledMethods.contains(e.key) ? e.value.label : '${e.value.label} (قريباً)'),
                selected: hasEnabledMethod && activeMethod == e.key,
                onSelected: enabledMethods.contains(e.key)
                    ? (_) => setState(() {
                          _method = e.key;
                          _dest.clear();
                          _error = null;
                        })
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          hasEnabledMethod
              ? 'تُراجَع الطلبات يدوياً قبل التحويل، وقد لا تتوفر بعض الطرق في بداية التشغيل.'
              : 'جميع طرق السحب غير مفعّلة حالياً حتى اكتمال التعاقد والاختبار التشغيلي.',
          style: TextStyle(color: cs.outline, fontSize: 12),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _dest,
          enabled: hasEnabledMethod,
          keyboardType: isEmail ? TextInputType.emailAddress : TextInputType.phone,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            labelText: isEmail ? 'بريد حساب Google Play' : 'رقم الهاتف المستلم',
            hintText: isEmail ? 'name@gmail.com' : '07XXXXXXXXX',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amount,
          enabled: hasEnabledMethod,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textDirection: TextDirection.ltr,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩.,]'))],
          decoration: const InputDecoration(labelText: 'المبلغ بالدولار', prefixText: '\$  '),
        ),
        const SizedBox(height: 8),
        Row(children: [
          ActionChip(
            label: const Text('الحد الأدنى'),
            onPressed: hasEnabledMethod && min > 0 ? () => _amount.text = minChipText : null,
          ),
          const SizedBox(width: 8),
          ActionChip(
            label: const Text('كل الرصيد'),
            onPressed: hasEnabledMethod && w.balance > 0 ? () => _amount.text = (w.balance / 1e6).toStringAsFixed(4) : null,
          ),
        ]),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Row(children: [
            const Icon(Icons.error_outline_rounded, size: 18, color: Palette.bad),
            const SizedBox(width: 8),
            Expanded(child: Text(_error!, style: const TextStyle(color: Palette.bad))),
          ]),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy || w.user == null || !hasEnabledMethod ? null : _submit,
          child: _busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
              : const Text('إرسال طلب السحب'),
        ),
        const SectionTitle('طلباتك السابقة'),
        if (w.withdrawals.isEmpty)
          const AppCard(child: Center(child: EmptyState('لا توجد طلبات', 'عند وصولك للحد الأدنى يمكنك طلب أول سحب.')))
        else
          for (final x in w.withdrawals)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(Fmt.usd(x.amountMicro), textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text('${Methods.all[x.method]?.label ?? x.method}  •  ${Fmt.date(x.createdAt)}',
                          style: TextStyle(color: cs.outline, fontSize: 12)),
                      if (x.status == 'rejected')
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text('تم إرجاع المبلغ إلى رصيدك', style: TextStyle(fontSize: 12, color: Palette.ok)),
                        ),
                    ]),
                  ),
                  StatusPill(x.status),
                ]),
              ),
            ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.k, this.v);
  final String k;
  final String v;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Text(k, style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          const Spacer(),
          Flexible(child: Text(v, textDirection: TextDirection.ltr, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
      );
}
