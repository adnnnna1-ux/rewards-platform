#!/usr/bin/env python3
"""Run from the repo root, after apply_direct_tasks_server.py.
Adds merchant-paid tasks to the app's tasks screen.
Writes nothing unless every expected snippet is found exactly once."""
from pathlib import Path

files = {}


def sub(path, old, new):
    text = files.get(path) or Path(path).read_text(encoding="utf-8")
    if text.count(old) != 1:
        raise SystemExit(f"{path}: expected exactly one match for {old!r}; nothing was changed")
    files[path] = text.replace(old, new)


NEW = "app/lib/features/tasks/direct_tasks_section.dart"
if Path(NEW).exists():
    raise SystemExit(f"{NEW} already exists; nothing was changed")

files[NEW] = r"""import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/api_client.dart';
import '../../state/auth_state.dart';
import '../../widgets/common.dart';

/// مهام مباشرة يدفع ثمنها المعلن. المكافأة تُضاف بعد مراجعة الإثبات.
class DirectTasksSection extends StatefulWidget {
  const DirectTasksSection({super.key});

  @override
  State<DirectTasksSection> createState() => _DirectTasksSectionState();
}

class _DirectTasksSectionState extends State<DirectTasksSection> {
  List<Map<String, dynamic>> _tasks = [];

  ApiClient get _api => context.read<AuthState>().api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final tasks = await _api.getDirectTasks();
    if (mounted) setState(() => _tasks = tasks);
  }

  void _say(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    var ok = false;
    if (uri != null && uri.scheme == 'https') {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    if (!ok) _say('تعذّر فتح المهمة.');
  }

  Future<void> _submit(String id) async {
    var proof = '';
    final send = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('إثبات التنفيذ'),
        content: TextFormField(
          maxLength: 500,
          maxLines: 3,
          onChanged: (v) => proof = v,
          decoration: const InputDecoration(hintText: 'مثلاً: رمز الإتمام أو رقم الطلب'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إرسال')),
        ],
      ),
    );
    if (send != true) return;
    if (proof.trim().length < 3) return _say('اكتب إثبات التنفيذ أولاً.');
    try {
      await _api.submitTask(id, proof.trim());
      _say('وصل الإثبات وهو قيد المراجعة.');
      await _load();
    } on ApiException catch (e) {
      _say(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_tasks.isEmpty) return const SizedBox.shrink();
    const labels = {'pending': 'قيد المراجعة', 'approved': 'تمت الموافقة', 'rejected': 'مرفوضة'};
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(child: SectionTitle('مهام مكسب')),
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
      ]),
      for (final t in _tasks)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['title'] as String, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text('المكافأة التقريبية: ${t['rewardIqd']} د.ع'),
              const SizedBox(height: 8),
              if (t['status'] != null)
                Text(labels[t['status']] ?? '')
              else
                Wrap(spacing: 8, children: [
                  OutlinedButton(onPressed: () => _open(t['url'] as String), child: const Text('فتح المهمة')),
                  FilledButton(onPressed: () => _submit(t['id'] as String), child: const Text('أرسل الإثبات')),
                ]),
            ]),
          ),
        ),
    ]);
  }
}
"""

A = "app/lib/data/api_client.dart"
sub(A, "  // ---------- data ----------\n", """  // ---------- direct tasks ----------
  Future<List<Map<String, dynamic>>> getDirectTasks() async {
    if (AppConfig.demo) return [];
    try {
      final r = await dio.get('/tasks');
      return (r.data as List).map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> submitTask(String id, String proof) => _call(() async {
        await dio.post('/tasks/$id/submit', data: {'proof': proof});
      });

  // ---------- data ----------
""")
sub(A, "  'insufficient balance': 'رصيدك غير كافٍ.',\n",
    "  'insufficient balance': 'رصيدك غير كافٍ.',\n  'task unavailable': 'هذه المهمة لم تعد متاحة.',\n  'already submitted': 'أرسلت إثبات هذه المهمة من قبل.',\n")

T = "app/lib/features/tasks/tasks_screen.dart"
sub(T, "import '../../widgets/common.dart';\n",
    "import '../../widgets/common.dart';\nimport 'direct_tasks_section.dart';\n")
sub(T, "          if (w.offerwalls.isNotEmpty) ...[\n",
    "          const DirectTasksSection(),\n          if (w.offerwalls.isNotEmpty) ...[\n")

for path, text in files.items():
    Path(path).write_text(text, encoding="utf-8", newline="\n")
    print("wrote", path)
