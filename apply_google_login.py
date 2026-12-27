#!/usr/bin/env python3
"""Adds Google sign-in as an alternative to phone sign-in. Run once from the repo root."""
from pathlib import Path

files = {}


def sub(path, old, new):
    text = files.get(path) or Path(path).read_text(encoding="utf-8")
    if text.count(old) != 1:
        raise SystemExit(f"{path}: expected exactly one match for {old!r}; nothing was changed")
    files[path] = text.replace(old, new)


A = "server/src/auth.service.ts"
sub(A, """    const phone = decoded.phone_number;
    if (!phone || !phone.startsWith('+964')) throw new ForbiddenException('Iraqi numbers only');
""", """    const phone = decoded.phone_number;
    const email = !phone && decoded.firebase?.sign_in_provider === 'google.com' && decoded.email_verified
      ? decoded.email?.toLowerCase()
      : undefined;
    if (!email && (!phone || !phone.startsWith('+964'))) throw new ForbiddenException('Iraqi numbers only');
    // اسم العمود ثابت من الكود وليس من المستخدم
    const column = email ? 'email' : 'phone';
    const identity = email ?? phone;
""")
sub(A, "this.db.query('select id, device_hash, status from users where phone=$1', [phone]);",
    "this.db.query(`select id, device_hash, status from users where ${column}=$1`, [identity]);")
sub(A, "this.db.query('insert into users(phone, device_hash) values ($1,$2) returning id', [phone, deviceHash]);",
    "this.db.query(`insert into users(${column}, device_hash) values ($1,$2) returning id`, [identity, deviceHash]);")

sub("server/src/wallet.service.ts", "'select id, phone, balance_micro from users where id=$1'",
    "'select id, coalesce(phone, email) as phone, balance_micro from users where id=$1'")

S = "server/schema.sql"
files[S] = Path(S).read_text(encoding="utf-8").rstrip("\n") + """

-- تسجيل الدخول بحساب Google: المستخدم قد لا يملك رقم هاتف.
alter table users alter column phone drop not null;
alter table users add column if not exists email text unique;
"""

L = "app/lib/features/auth/login_screen.dart"
sub(L, "import '../../core/format.dart';\n", "import '../../core/config.dart';\nimport '../../core/format.dart';\n")
sub(L, "  @override\n  Widget build(BuildContext context) {", """  Future<void> _google() async {
    final auth = context.read<AuthState>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final uc = await FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider());
      final token = await uc.user!.getIdToken();
      await auth.completeLogin(token!);
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _fbMessage(e));
    } on ApiException catch (e) {
      await FirebaseAuth.instance.signOut();
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {""")
sub(L, "            if (_otpStep) ...[\n              const SizedBox(height: 8),\n",
    """            if (!_otpStep && !AppConfig.demo) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy ? null : _google,
                icon: const Icon(Icons.account_circle_outlined),
                label: const Text('الدخول بحساب Google'),
              ),
            ],
            if (_otpStep) ...[
              const SizedBox(height: 8),
""")

for path, text in files.items():
    Path(path).write_text(text, encoding="utf-8", newline="\n")
    print("wrote", path)
