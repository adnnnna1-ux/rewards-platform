import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/config.dart';
import 'models.dart';
import 'offerwall.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

const _messages = {
  'insufficient balance': 'رصيدك غير كافٍ.',
  'task unavailable': 'هذه المهمة لم تعد متاحة.',
  'already submitted': 'أرسلت إثبات هذه المهمة من قبل.',
  'below minimum': 'المبلغ أقل من الحد الأدنى للسحب.',
  'account too new': 'الحساب جديد. يمكنك السحب بعد 24 ساعة من التسجيل.',
  'you already have an open request': 'لديك طلب سحب قيد المعالجة. انتظر حتى ينتهي.',
  'device already registered': 'هذا الجهاز مسجّل بحساب آخر.',
  'Iraqi numbers only': 'التطبيق متاح للأرقام العراقية فقط.',
  'account blocked': 'تم إيقاف هذا الحساب.',
  'bad destination': 'رقم أو بريد الاستلام غير صحيح.',
  'withdrawal method unavailable': 'طريقة السحب هذه غير متاحة حالياً.',
  'integrity token required': 'يلزم تحديث التطبيق من Google Play لإكمال الدخول.',
  'integrity check failed': 'تعذّر التحقق من سلامة التطبيق أو الجهاز.',
};

class ApiClient {
  ApiClient() {
    dio = Dio(BaseOptions(
      baseUrl: AppConfig.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
    ));
    _plain = Dio(BaseOptions(
      baseUrl: AppConfig.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
    ));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (o, h) {
        if (_access != null) o.headers['Authorization'] = 'Bearer $_access';
        h.next(o);
      },
      onError: (e, h) async {
        final req = e.requestOptions;
        final code = e.response?.statusCode;
        if (code == 401 && req.extra['retried'] != true) {
          if (await _refreshTokens()) {
            req.extra['retried'] = true;
            req.headers['Authorization'] = 'Bearer $_access';
            try {
              return h.resolve(await dio.fetch(req));
            } on DioException catch (e2) {
              return h.next(e2);
            }
          }
          onSessionExpired?.call();
        } else if (code == 403 && _extractMessage(e).contains('blocked')) {
          onSessionExpired?.call();
        }
        h.next(e);
      },
    ));
  }

  late final Dio dio;
  late final Dio _plain;
  final _storage = const FlutterSecureStorage();
  String? _access;
  String? _refresh;
  Future<bool>? _refreshing;
  void Function()? onSessionExpired;

  bool get hasSession => _refresh != null;

  Future<void> loadTokens() async {
    _access = await _storage.read(key: 'access');
    _refresh = await _storage.read(key: 'refresh');
  }

  Future<void> _save(String a, String r) async {
    _access = a;
    _refresh = r;
    await _storage.write(key: 'access', value: a);
    await _storage.write(key: 'refresh', value: r);
  }

  Future<void> clear() async {
    _access = null;
    _refresh = null;
    await _storage.deleteAll();
  }

  /// طلبات متزامنة تشترك بنفس عملية التجديد (التوكن يُستهلك مرة واحدة بالسيرفر).
  Future<bool> _refreshTokens() {
    if (_refresh == null) return Future.value(false);
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<bool> _doRefresh() async {
    try {
      final r = await _plain.post('/auth/refresh', data: {'refreshToken': _refresh});
      await _save(r.data['accessToken'], r.data['refreshToken']);
      return true;
    } catch (_) {
      return false;
    }
  }

  static String _extractMessage(DioException e) {
    final d = e.response?.data;
    if (d is Map && d['message'] != null) {
      final m = d['message'];
      return m is List ? m.join(' ') : m.toString();
    }
    return '';
  }

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        throw ApiException('تعذّر الاتصال. تحقق من الإنترنت وحاول مرة أخرى.');
      }
      if (e.response?.statusCode == 429) {
        throw ApiException('محاولات كثيرة. انتظر قليلاً ثم أعد المحاولة.');
      }
      throw ApiException(_messages[_extractMessage(e)] ?? 'حدث خطأ. حاول مرة أخرى.');
    }
  }

  // ---------- auth ----------
  Future<void> login(String idToken, String deviceId, {String? integrityToken}) => _call(() async {
        final payload = <String, dynamic>{'idToken': idToken, 'deviceId': deviceId};
        if (integrityToken != null && integrityToken.isNotEmpty) {
          payload['integrityToken'] = integrityToken;
        }
        final r = await _plain.post('/auth/login', data: payload);
        await _save(r.data['accessToken'], r.data['refreshToken']);
      });

  Future<String> integrityNonce(String deviceId) => _call(() async {
        final r = await _plain.post('/auth/integrity-nonce', data: {'deviceId': deviceId});
        return r.data['nonce'] as String;
      });

  // ---------- direct tasks ----------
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
  Future<(UserInfo, List<LedgerItem>)> getMe() => _call(() async {
        final r = await dio.get('/me');
        final user = UserInfo.fromJson(Map<String, dynamic>.from(r.data['user']));
        final hist = (r.data['history'] as List)
            .map((e) => LedgerItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        return (user, hist);
      });

  Future<AppSettings> getConfig() => _call(() async {
        final r = await dio.get('/config');
        return AppSettings.fromJson(Map<String, dynamic>.from(r.data));
      });

  Future<List<Withdrawal>> getWithdrawals() => _call(() async {
        final r = await dio.get('/withdrawals');
        return (r.data as List).map((e) => Withdrawal.fromJson(Map<String, dynamic>.from(e))).toList();
      });

  /// فشل جلب العروض لا يمنع باقي التطبيق من العمل.
  Future<List<Offerwall>> getOfferwalls() async {
    try {
      final r = await dio.get('/offerwalls');
      return (r.data as List).map((e) => Offerwall.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> createWithdrawal(int amountMicro, String method, String destination) => _call(() async {
        await dio.post('/withdrawals', data: {
          'amountMicro': amountMicro,
          'method': method,
          'destination': destination,
        });
      });
}
