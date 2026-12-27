import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/api_client.dart';
import '../../state/auth_state.dart';
import '../../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  bool _otpStep = false;
  bool _busy = false;
  String? _error;
  String? _verificationId;
  int? _resendToken;
  Timer? _timer;
  int _cooldown = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  String? _normalize(String raw) {
    var d = Fmt.toLatinDigits(raw).replaceAll(RegExp(r'[^0-9]'), '');
    if (d.startsWith('964')) d = d.substring(3);
    if (d.startsWith('0')) d = d.substring(1);
    return RegExp(r'^7[0-9]{9}$').hasMatch(d) ? '+964$d' : null;
  }

  void _startCooldown() {
    _cooldown = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  String _fbMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-phone-number':
        return 'رقم الهاتف غير صحيح.';
      case 'too-many-requests':
        return 'محاولات كثيرة. انتظر قليلاً ثم أعد المحاولة.';
      case 'invalid-verification-code':
        return 'الرمز غير صحيح. تأكد منه وأعد المحاولة.';
      case 'session-expired':
        return 'انتهت صلاحية الرمز. اطلب رمزاً جديداً.';
      case 'network-request-failed':
        return 'تعذّر الاتصال. تحقق من الإنترنت.';
      default:
        return 'تعذّر تسجيل الدخول. حاول مرة أخرى.';
    }
  }

  Future<void> _send() async {
    final phone = _normalize(_phone.text);
    if (phone == null) {
      setState(() => _error = 'اكتب رقماً عراقياً صحيحاً، مثل 7701234567');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phone,
      timeout: const Duration(seconds: 60),
      forceResendingToken: _resendToken,
      verificationCompleted: _signIn,
      verificationFailed: (e) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = _fbMessage(e);
        });
      },
      codeSent: (id, token) {
        if (!mounted) return;
        setState(() {
          _otpStep = true;
          _busy = false;
          _verificationId = id;
          _resendToken = token;
        });
        _startCooldown();
      },
      codeAutoRetrievalTimeout: (id) => _verificationId = id,
    );
  }

  Future<void> _verify() async {
    final code = Fmt.toLatinDigits(_code.text).trim();
    if (code.length != 6 || _verificationId == null) {
      setState(() => _error = 'اكتب الرمز المكوّن من 6 أرقام.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await _signIn(PhoneAuthProvider.credential(verificationId: _verificationId!, smsCode: code));
  }

  Future<void> _signIn(PhoneAuthCredential cred) async {
    final auth = context.read<AuthState>();
    try {
      final uc = await FirebaseAuth.instance.signInWithCredential(cred);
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

  Future<void> _google() async {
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
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Container(
                height: 190,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Palette.azureDeep, Palette.azure]),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: StarPatternPainter(Colors.white.withOpacity(0.08)))),
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مكسب', style: text.headlineMedium?.copyWith(color: Palette.gold, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Text('وقتك له قيمة. أكمل المهام المعتمدة واطلب سحب أرباحك.',
                              style: text.bodyMedium?.copyWith(color: Colors.white70)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            Text(_otpStep ? 'اكتب رمز التأكيد' : 'سجّل دخولك برقم هاتفك',
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              _otpStep ? 'أرسلنا رمزاً من 6 أرقام برسالة نصية إلى رقمك.' : 'التطبيق متاح للأرقام العراقية فقط.',
              style: text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.outline),
            ),
            const SizedBox(height: 18),
            if (!_otpStep)
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩+ ]')), LengthLimitingTextInputFormatter(16)],
                decoration: const InputDecoration(hintText: '7XX XXX XXXX', prefixText: '+964  ', prefixIcon: Icon(Icons.phone_iphone_rounded)),
                onSubmitted: (_) => _send(),
              )
            else
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                maxLength: 6,
                style: text.headlineSmall?.copyWith(letterSpacing: 10),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩]'))],
                decoration: const InputDecoration(counterText: '', hintText: '••••••'),
                onSubmitted: (_) => _verify(),
              ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Row(children: [
                const Icon(Icons.error_outline_rounded, size: 18, color: Palette.bad),
                const SizedBox(width: 8),
                Expanded(child: Text(_error!, style: const TextStyle(color: Palette.bad))),
              ]),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : (_otpStep ? _verify : _send),
              child: _busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : Text(_otpStep ? 'تأكيد ودخول' : 'إرسال الرمز'),
            ),
            if (!_otpStep && !AppConfig.demo) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy ? null : _google,
                icon: const Icon(Icons.account_circle_outlined),
                label: const Text('الدخول بحساب Google'),
              ),
            ],
            if (_otpStep) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: _busy || _cooldown > 0 ? null : _send,
                    child: Text(_cooldown > 0 ? 'إعادة الإرسال بعد $_cooldown ث' : 'إعادة إرسال الرمز'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _otpStep = false;
                              _error = null;
                              _code.clear();
                            }),
                    child: const Text('تغيير الرقم'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
