import 'package:flutter/services.dart';

const _channel = MethodChannel('iq.maksaab/play_integrity');

Future<String?> requestIntegrityToken(String nonce, int cloudProjectNumber) =>
    _channel.invokeMethod<String>('requestToken', {'nonce': nonce, 'project': cloudProjectNumber});
